#!/bin/bash

# Terminate script immediately if a failure is encountered.
# -e: Exit on error.
# -u: Exit if an unitialised variable is used.
# -o pipefail: Exit if any command in a pipeline fails.
set -euo pipefail

###############################################################################
#
# Checks various attributes of the system relating to the UART devices which
# are enabled on the GigCompute/GigRouter hardware.
#
# Usage:
#    sudo cw-validate-UARTs.sh
#
###############################################################################

# Execution steps
readonly do_verify_gpios=y
readonly do_verify_mmios=y
readonly do_verify_nodes=y
readonly do_verify_ports=y
readonly do_verify_dt=y

###############################################################################
# Utility functions
###############################################################################

fail_test_exit() {
    msg "\e[31m[FAIL]\e[0m $@"
    exit 1
}

msg() {
    echo -e "[$(date +%Y-%m-%dT%H:%M:%S%z)]: $*" >&2
}

pass_test() {
    msg "\033[0;32m[PASS]\033[0m $@"
}

###############################################################################
# Execution functions
###############################################################################

verify_gpios() {
    # If another function has been assigned to a pin required by the UART block,
    # either by pinmux or device tree, then the UART won't function. This check
    # ensures that nothing else is associated with the specified GPIO pin.
    #
    # A free pin is listed with nothing but its name (whitespace padded) inside
    # the parentheses, e.g.:
    #     gpio-558 (PH.03               )
    # If another driver has claimed the pin, the consumer name is listed after
    # the pin name, e.g.:
    #     gpio-559 (PH.04  some-consumer)

    local pins=("PY.07" "PZ.00" "PH.03" "PH.04" "PH.05" "PH.06")
    local pin line consumer
    local gpio_debug

    gpio_debug=$(cat /sys/kernel/debug/gpio | grep -E "PY\.07|PZ.00|PH\.03|PH\.04|PH\.05|PH\.06" || true)

    for pin in "${pins[@]}"; do
        line=$(grep -F "$pin" <<<"$gpio_debug" || true)

        if [ -z "$line" ]; then
            fail_test_exit "GPIO pin $pin is not listed in /sys/kernel/debug/gpio"
        fi

        consumer=$(sed -E 's/^[[:space:]]*gpio-[0-9]+ \(([^)]*)\).*/\1/' <<<"$line" | tr -d '[:space:]')

        if [ "$consumer" != "$pin" ]; then
            fail_test_exit "GPIO pin $pin has another assignment: $line"
        fi
    done

    pass_test "All UART GPIO pins are unassigned"

}

verify_mmios() {
    # Each UART hardware block is memory mapped. This check ensures that
    # the MMIO for each UART shows up in the syslog as part of the serial
    # logging namespace, assigned to the expected ttyTHS device, e.g.:
    #   3130000.serial: ttyTHS3 at MMIO 0x3130000 (irq = 132, base_baud = 0) is a TEGRA_UART

    # Expected assignments of MMIO address to ttyTHS device.
    local mappings=("0x3100000:ttyTHS1" "0x3110000:ttyTHS2" "0x3130000:ttyTHS3" "0x3140000:ttyTHS4")
    local mapping mmio tty line

    local syslog
    syslog=$(dmesg 2>/dev/null || true)
    if [ -z "$syslog" ] && [ -r /var/log/syslog ]; then
        syslog=$(cat /var/log/syslog /var/log/syslog-* 2>/dev/null || true)
    fi

    for mapping in "${mappings[@]}"; do
        mmio=${mapping%%:*}
        tty=${mapping##*:}

        line=$(grep -F "$tty at MMIO $mmio" <<<"$syslog" || true)
        if [ -z "$line" ]; then
            fail_test_exit "$tty is not assigned to MMIO $mmio in the system log"
        fi
    done

    pass_test "All UART MMIOs are assigned to their expected ttyTHS devices"
}

verify_nodes() {
    # The hsuart driver must enumerate a device node for each UART, otherwise
    # userspace cannot open the port.

    local ttys=("ttyTHS1" "ttyTHS2" "ttyTHS3" "ttyTHS4")
    local tty node

    for tty in "${ttys[@]}"; do
        node="/dev/$tty"

        if [ ! -c "$node" ]; then
            fail_test_exit "$node does not exist or is not a character device"
        fi
    done

    pass_test "Device nodes are enumerated for all UARTs"
}

verify_ports() {
    # The hsuart driver must register each UART with the tty layer. This check
    # reads the driver's own port table, which lists the MMIO address and IRQ
    # of every registered port, e.g.:
    #   1: uart:TEGRA_UART mmio:0x03100000 irq:133 tx:0 rx:0 CTS
    # Unlike /proc/interrupts this table is stable for the lifetime of the
    # driver.

    # Expected ttyTHS port number to MMIO address.
    local ports=("1:0x3100000" "2:0x3110000" "3:0x3130000" "4:0x3140000")
    local port expected mmio line

    local proc="/proc/tty/driver/tegra_hsuart"

    if [ ! -r "$proc" ]; then
        fail_test_exit "$proc does not exist; the hsuart driver is not registered"
    fi

    for port in "${ports[@]}"; do
        expected=${port##*:}
        port=${port%%:*}

        line=$(grep -E "^${port}:" "$proc" || true)

        if [ -z "$line" ]; then
            fail_test_exit "UART port $port is not registered with the hsuart driver"
        fi

        # Extract the MMIO address and normalise leading zeros so that it
        # compares equal to the expected value, e.g. 0x03100000 == 0x3100000.
        mmio=$(sed -E 's/^[0-9]+:.*mmio:(0x[0-9a-fA-F]+).*/\1/' <<<"$line")
        mmio=$(sed -E 's/^0x0*/0x/' <<<"$mmio")

        if [ "$mmio" != "$expected" ]; then
            fail_test_exit "UART port $port is registered at unexpected MMIO $mmio (expected $expected): $line"
        fi
    done

    pass_test "All UART ports are registered with the hsuart driver at the expected MMIO addresses"
}

verify_dt() {
    # Each UART controller must be described in the device tree and left
    # enabled, otherwise the hsuart driver will never probe it.

    local nodes=("serial@3100000" "serial@3110000" "serial@3130000" "serial@3140000")
    local node compatible status

    for node in "${nodes[@]}"; do
        local path="/proc/device-tree/bus@0/$node"

        if [ ! -d "$path" ]; then
            fail_test_exit "device tree node $path does not exist"
        fi

        # Device tree properties are NUL terminated.
        compatible=$(cat "$path/compatible" 2>/dev/null | tr -d '\0' || true)
        if [ "$compatible" != "nvidia,tegra194-hsuart" ]; then
            fail_test_exit "device tree node $node has unexpected compatible='$compatible'"
        fi

        # An absent status property defaults to "okay".
        status=$(cat "$path/status" 2>/dev/null | tr -d '\0' || true)
        if [ -n "$status" ] && [ "$status" != "okay" ]; then
            fail_test_exit "device tree node $node is disabled (status='$status')"
        fi
    done

    pass_test "Device tree describes all UART controllers as enabled hsuart nodes"
}

###############################################################################
# Execute script
###############################################################################

if [ $do_verify_gpios = "y" ]; then
    verify_gpios
fi

if [ $do_verify_mmios = "y" ]; then
    verify_mmios
fi

if [ $do_verify_nodes = "y" ]; then
    verify_nodes
fi

if [ $do_verify_ports = "y" ]; then
    verify_ports
fi

if [ $do_verify_dt = "y" ]; then
    verify_dt
fi

exit 0

##############################################################################
# End execution
##############################################################################
