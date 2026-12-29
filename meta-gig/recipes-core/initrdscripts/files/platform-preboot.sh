# Find the root file system on the drive UEFI booted from.
#
# Replaces meta-tegra's platform-preboot.sh. init-boot.sh sources this file when the kernel
# command line gives no root=, or gives one that names nothing present (see
# 0001-init-boot.patch). The boot configuration built here gives no root=, so the same
# image, and the same signed extlinux.conf, fits any drive and either slot.
#
# How: read which boot entry UEFI used (BootCurrent), find the drive that entry points at,
# and take the partition labeled APP (slot A) or APP_b (slot B) on that drive. The slot is
# the one the boot loader reports in BootChainOsCurrent.
#
# If any step fails, rootdev stays empty and meta-tegra's logic below applies unchanged:
# the same slot rule, on the drive fixed at build time.
#
# What differs from meta-tegra's platform-preboot.sh
# (recipes-core/initrdscripts/tegra-minimal-init, 58 lines; compared at wrynose feab7664):
#   1. Added: everything from here down to the line "if [ -z "$rootdev" ]; then".
#   2. The stock script follows, complete and in its original order, inside that "if",
#      so it runs only when the part above found no root. Its lines are indented four
#      spaces and are otherwise unchanged.
#   3. Nothing of the stock script was removed.
# To check: take the lines between that "if" and its closing "fi", remove four leading
# spaces, and diff against meta-tegra's file; there is no difference.
cw_vars=/sys/firmware/efi/efivars
cw_global=8be4df61-93ca-11d2-aa0d-00e098032b8c

# The whole-disk name (mmcblk0, nvme1n1) of the drive the current boot entry points at.
cw_booted_disk() {
    # A variable file is 4 attribute bytes, then the value. It cannot be seeked, so read
    # it whole and drop the first 8 hex digits.
    cur=$(cat "$cw_vars/BootCurrent-$cw_global" 2> /dev/null | hexdump -v -e '1/1 "%02X"')
    cur="${cur:10:2}${cur:8:2}"
    [ "${#cur}" = 4 ] || return 1
    hex=$(cat "$cw_vars/Boot$cur-$cw_global" 2> /dev/null | hexdump -v -e '1/1 "%02x"')
    hex="${hex:8}"
    [ -n "$hex" ] || return 1
    # Load option: attributes (4 bytes), path length (2), description (UTF-16, ends 0000), path.
    plen=$((0x${hex:10:2}${hex:8:2}))
    i=12
    while [ "$i" -lt "${#hex}" ] && [ "${hex:$i:4}" != "0000" ]; do i=$((i + 4)); done
    i=$((i + 4))
    end=$((i + plen * 2))
    while [ "$i" -lt "$end" ] && [ "$i" -lt "${#hex}" ]; do
        node="${hex:$i:4}"
        nlen=$((0x${hex:$((i + 6)):2}${hex:$((i + 4)):2}))
        [ "$nlen" -ge 4 ] || return 1
        case "$node" in
            0317)   # NVMe namespace: id (4 bytes), then the drive's EUI-64
                eui="${hex:$((i + 16)):16}"
                rev=$(echo "$eui" | sed 's/\(..\)\(..\)\(..\)\(..\)\(..\)\(..\)\(..\)\(..\)/\8\7\6\5\4\3\2\1/')
                for w in /sys/block/nvme*/wwid; do
                    [ -r "$w" ] || continue
                    id=$(cat "$w")
                    if [ "$id" = "eui.$eui" ] || [ "$id" = "eui.$rev" ]; then basename "$(dirname "$w")"; return 0; fi
                done
                # No match (a drive may report a longer id there): the partition node
                # that follows names the drive too.
                ;;
            031d)   # eMMC
                for b in /sys/block/mmcblk[0-9]; do [ -d "$b" ] && { basename "$b"; return 0; }; done
                return 1 ;;
            0401)   # Partition: number (4), start (8), size (8), then its GPT id (16)
                g="${hex:$((i + 48)):32}"
                id="${g:6:2}${g:4:2}${g:2:2}${g:0:2}-${g:10:2}${g:8:2}-${g:14:2}${g:12:2}-${g:16:4}-${g:20:12}"
                p=$(blkid -c /dev/null -l -o device -t "PARTUUID=$id" 2> /dev/null)
                [ -b "$p" ] || return 1
                basename "$(readlink -f "/sys/class/block/${p#/dev/}/..")"
                return 0 ;;
            7fff) return 1 ;;
        esac
        i=$((i + nlen * 2))
    done
    return 1
}

cw_root() {
    sfx=""
    bc=$(cat "$cw_vars"/BootChainOsCurrent-781e084c-a330-417c-b678-38e696380cb9 2> /dev/null | hexdump -v -e '1/1 "%02x"')
    [ "${bc:8:2}" != "01" ] || sfx="_b"
    for try in $(seq 1 20); do
        disk=$(cw_booted_disk) && break
        disk=""
        sleep 0.5
    done
    [ -n "$disk" ] || { echo "preboot: cannot tell which drive was booted" > /dev/ttyTCU0; return 1; }
    for u in /sys/class/block/"$disk"/*/uevent; do
        [ -r "$u" ] || continue
        if grep -qx "PARTNAME=APP$sfx" "$u"; then
            rootdev="/dev/$(sed -n 's/^DEVNAME=//p' "$u")"
            echo "preboot: booted drive $disk, slot ${sfx:-_a}: root $rootdev" > /dev/ttyTCU0
            return 0
        fi
    done
    echo "preboot: no APP$sfx partition on $disk" > /dev/ttyTCU0
    return 1
}
cw_root

# These apply to the root found above as well; the logic below reads them only when it
# looks for the root itself.
for bootarg in `cat /proc/cmdline`; do
    case "$bootarg" in
        ro) opt="ro" ;;
        rootwait) wait="yes" ;;
        rootfstype=*) fstype="${bootarg##rootfstype=}" ;;
    esac
done

if [ -z "$rootdev" ]; then
    slotsfx=""
    mayberoot=""
    foundslotsfx="no"
    bootdrive=@@BOOTDRIVE@@
    for bootarg in `cat /proc/cmdline`; do
        case "$bootarg" in
            boot.slot_suffix=*) slotsfx="${bootarg##boot.slot_suffix=}"; foundslotsfx="yes" ;;
            root=*) mayberoot="${bootarg##root=}" ;;
            ro) opt="ro" ;;
            rootwait) wait="yes" ;;
            rootfstype=*) fstype="${bootarg##rootfstype=}" ;;
        esac
    done

    if [ "$foundslotsfx" != "yes" ]; then
        # This variable file contains a type (should be 6) followed by the value (should be 0 or 1)
        bcdata=$(echo $(hexdump -n 8 -e '2/4 " %u"' /sys/firmware/efi/efivars/BootChainOsCurrent-781e084c-a330-417c-b678-38e696380cb9 2>/dev/null))
        if [ "$(echo "$bcdata" | cut -d' ' -f1)" = "6" ]; then
            slotnum=$(echo "$bcdata" | cut -d' ' -f2)
            [ "$slotnum" != "1" ] || slotsfx="_b"
        fi

        message="Waiting for APP$slotsfx partition..."
        for count in $(seq 1 10); do
            blkid --probe 2>/dev/null
            rootdev=`blkid -t PARTLABEL=APP$slotsfx | grep "^$bootdrive" | cut -d: -f1`
            if [ -n "$rootdev" ]; then
                echo "[OK: $rootdev]"
                break
            fi
            echo -n "$message"
            message="."
            sleep 0.5
        done
    fi

    if [ -z "$rootdev" ]; then
        echo "[FAIL]"
        if [ -n "$mayberoot" ]; then
            if [ "`echo $mayberoot | cut -c1-5`" = "UUID=" ]; then
                rootuuid=`echo $mayberoot | cut -c6-`
                rootdev="`blkid -t UUID=$rootuuid -l | awk -F: '{ print $1 }'`"
            elif [ "`echo $mayberoot | cut -c1-9`" = "PARTUUID=" ]; then
                rootpartuuid=`echo $mayberoot | cut -c10-`
                rootdev="`blkid -t PARTUUID=$rootpartuuid -l | awk -F: '{ print $1 }'`"
            elif [ "`echo $mayberoot | cut -c1-10`" = "PARTLABEL=" ]; then
                rootpartlabel=`echo $mayberoot | cut -c11-`
                rootdev="`blkid -t PARTLABEL=$rootpartlabel -l | awk -F: '{ print $1 }'`"
            elif [ "`echo $mayberoot | cut -c1-6`" = "LABEL=" ]; then
                rootlabel=`echo $mayberoot | cut -c7-`
                rootdev="`blkid -t LABEL=$rootlabel -l | awk -F: '{ print $1 }'`"
            else
                rootdev="$mayberoot"
            fi
        else
            rootdev="/dev/@@TNSPEC_BOOTDEV@@"
        fi
    fi
fi
