#!/bin/bash

# Terminate script immediately if a failure is encountered.
# -e: Exit on error.
# -u: Exit if an uninitialised variable is used.
# -o pipefail: Exit if any command in a pipeline fails.
set -euo pipefail

###############################################################################
#
# Performs validation to check that PPS inputs are enabled.
#
# Usage:
#    sudo cw-validate-pps-inputs.sh
#
###############################################################################

# Execution steps
readonly do_verify_pgios=y
readonly do_verify_dt=y
readonly do_verify_pps_devices=y
readonly do_verify_irqs=y

###############################################################################
# Utility functions
###############################################################################

fail_test_exit() {
    msg "\e[31m[FAIL]\e[0m $@"
    exit 1
}

msg() {
    echo -e "[$(date +%Y-%m-%dT%H:%M:%S%z)]: $*" >&1
}

pass_test() {
    msg "\033[0;32m[PASS]\033[0m $@"
}

resolve_pps_dev() {
    # Echo the /dev/ppsN character device enumerated for the given PPS source
    # name, e.g. "pps-gpio-9". The numbering is not fixed: it depends on the
    # registration order and on the other PPS sources present (ktimer, the ptp
    # clocks), so the mapping must be looked up in sysfs rather than assumed.
    # The sysfs name carries a source id suffix (e.g. "pps-gpio-9.-1"), so the
    # match is by prefix.
    local source=$1
    local dir name

    for dir in /sys/class/pps/pps*; do
        [ -d "$dir" ] || continue
        name=$(cat "$dir/name" 2>/dev/null || true)
        if [[ "$name" == "$source"* ]]; then
            echo "/dev/pps${dir##*/pps}"
            return 0
        fi
    done

    return 1
}

###############################################################################
# Execution functions
###############################################################################

verify_pgios() {
    # The PPS input pins must be claimed by the pps-gpio driver, otherwise
    # the PPS signal will not be delivered. This check ensures that each pin
    # is assigned to the expected pps-gpio consumer.
    #
    # A correctly assigned pin is listed with its consumer after the pin name,
    # separated by a pipe, e.g.:
    #     gpio-684 (PBB.00              |pps-gpio-9          ) in  hi IRQ

    # Expected assignments of GPIO pin to pps-gpio consumer.
    local pins=("PBB.00:pps-gpio-9" "PBB.01:pps-gpio-8")
    local assignment pin consumer line assigned
    local gpio_debug

    gpio_debug=$(cat /sys/kernel/debug/gpio | grep -E "PBB\.00|PBB\.01" || true)

    for assignment in "${pins[@]}"; do
        pin=${assignment%%:*}
        consumer=${assignment##*:}

        line=$(grep -F "$pin" <<<"$gpio_debug" || true)

        if [ -z "$line" ]; then
            fail_test_exit "GPIO pin $pin is not listed in /sys/kernel/debug/gpio"
        fi

        # Extract the text inside the parentheses and strip whitespace. For a
        # correctly assigned pin this must be "<pin>|<consumer>"; anything
        # else (including no consumer at all) is a failure.
        assigned=$(sed -E 's/^[[:space:]]*gpio-[0-9]+ \(([^)]*)\).*/\1/' <<<"$line" | tr -d '[:space:]')

        if [ "$assigned" != "$pin|$consumer" ]; then
            fail_test_exit "GPIO pin $pin is not assigned to $consumer: $line"
        fi
    done

    pass_test "All PPS input pins are assigned to their expected pps-gpio consumers"
}

verify_dt() {
    # The PPS inputs must be described in the device tree and left enabled,
    # otherwise the pps-gpio driver will never bind to them.

    local sources=("pps-gpio-9" "pps-gpio-8")
    local source compatible status

    for source in "${sources[@]}"; do
        local node="/proc/device-tree/$source"

        if [ ! -d "$node" ]; then
            fail_test_exit "device tree node $node does not exist"
        fi

        # Device tree properties are NUL terminated.
        compatible=$(cat "$node/compatible" 2>/dev/null | tr -d '\0' || true)
        if [ "$compatible" != "pps-gpio" ]; then
            fail_test_exit "device tree node $source is not a pps-gpio node (compatible='$compatible')"
        fi

        if [ ! -f "$node/gpios" ]; then
            fail_test_exit "device tree node $source has no gpios property"
        fi

        # An absent status property defaults to "okay".
        status=$(cat "$node/status" 2>/dev/null | tr -d '\0' || true)
        if [ -n "$status" ] && [ "$status" != "okay" ]; then
            fail_test_exit "device tree node $source is disabled (status='$status')"
        fi
    done

    pass_test "Device tree describes both PPS inputs as enabled pps-gpio nodes"
}

verify_pps_devices() {
    # The pps-gpio driver registers each input as a PPS source with the pps
    # core, which enumerates a corresponding /dev/ppsN character device.

    local sources=("pps-gpio-9" "pps-gpio-8")
    local source dev

    for source in "${sources[@]}"; do
        dev=$(resolve_pps_dev "$source" || true)

        if [ -z "$dev" ]; then
            fail_test_exit "no PPS device is registered for source $source"
        fi

        if [ ! -c "$dev" ]; then
            fail_test_exit "$dev is not a character device"
        fi
    done

    pass_test "PPS devices are enumerated for both PPS inputs"
}

verify_irqs() {
    # The pps-gpio driver must register an interrupt for each input so that
    # signal edges are captured.

    local sources=("pps-gpio-9" "pps-gpio-8")
    local source line

    for source in "${sources[@]}"; do
        line=$(grep -F "$source" /proc/interrupts || true)

        if [ -z "$line" ]; then
            fail_test_exit "no interrupt is registered for $source"
        fi

        if ! grep -q "Edge" <<<"$line"; then
            fail_test_exit "interrupt for $source is not edge triggered: $line"
        fi
    done

    pass_test "Edge triggered interrupts are registered for both PPS inputs"
}

###############################################################################
# Execute script
###############################################################################

if [ $do_verify_pgios = "y" ]; then
    verify_pgios
fi

if [ $do_verify_dt = "y" ]; then
    verify_dt
fi

if [ $do_verify_pps_devices = "y" ]; then
    verify_pps_devices
fi

if [ $do_verify_irqs = "y" ]; then
    verify_irqs
fi

exit 0

##############################################################################
# End execution
##############################################################################
