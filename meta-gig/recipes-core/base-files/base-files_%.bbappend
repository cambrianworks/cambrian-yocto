do_install:append() {
    # When an image is produced it includes a rootfs of ~30GB which fills the entirety of
    # APP and APP_b paritions. When the machine is a DevKit it's written to NVMe SSD which
    # may be arbitarily large so grow the filesystem to fill the available parition.
    if [ "${MACHINE}" = "gigcompute-devkit" ] || [ "${MACHINE}" = "gigrouter-devkit" ]; then
        sed -i '/^\/dev\/root[[:space:]]/s/defaults/defaults,x-systemd.growfs/' ${D}${sysconfdir}/fstab
    fi
}
