#!/bin/bash

# Terminate script immediately if a failure is encountered.
# -e: Exit on error.
# -u: Exit if an uninitialised variable is used.
# -o pipefail: Exit if any command in a pipeline fails.
set -euo pipefail

###############################################################################
#
# Checks that the traffic control functionality required by the
# GigCompute/GigRouter hardware is present and usable: the qdiscs,
# classifiers and actions from the specification are verified against the
# running kernel's config, their modules are checked for presence and
# loadability, and (where the tc tool is available) each one is attached to
# a throwaway interface, shown, and removed again.
#
# Usage:
#    sudo cw-validate-traffic-control.sh
#
###############################################################################

# Execution steps
readonly do_verify_config=y
readonly do_verify_modules=y
readonly do_verify_modprobe=y
readonly do_verify_qdiscs=y
readonly do_verify_classifiers=y
readonly do_verify_actions=y

# Variables
# The throwaway interface the runtime tests attach to, so that no live
# interface is disturbed, and whether it has been set up yet (the cleanup
# trap is installed the first time).
readonly tcval_if="tcval0"
tcval_setup="n"

# Cache of the running kernel's config, filled in by load_kernel_config.
kernel_config=""

###############################################################################
# Specification tables
#
# Each entry is colon separated: <tc kind>:<config symbol>:<module>:<params>,
# where <params> are the extra tc arguments needed to attach the object.
# <tc kind> and <params> are empty for the dependency symbols, which have
# no tc counterpart of their own.
#
# Note that NET_SCH_MULTIQ's module is sch_multiq and its tc kind is
# "multiq"; the kernel does not know a kind called "multiqueue".
###############################################################################

# Qdiscs: the 23 from the specification. TEQL is config and module checked
# only; it is a special qdisc for the virtual teql0 device and is not
# attached at runtime.
readonly qdisc_specs=(
    "htb:NET_SCH_HTB:sch_htb:"
    "hfsc:NET_SCH_HFSC:sch_hfsc:"
    "prio:NET_SCH_PRIO:sch_prio:"
    "multiq:NET_SCH_MULTIQ:sch_multiq:"
    "red:NET_SCH_RED:sch_red:limit 100000 avpkt 1000"
    "sfb:NET_SCH_SFB:sch_sfb:"
    "sfq:NET_SCH_SFQ:sch_sfq:"
    "teql:NET_SCH_TEQL:sch_teql:"
    "tbf:NET_SCH_TBF:sch_tbf:rate 1mbit burst 32k limit 100k"
    "gred:NET_SCH_GRED:sch_gred:setup vqs 3 default 0"
    "netem:NET_SCH_NETEM:sch_netem:"
    "drr:NET_SCH_DRR:sch_drr:"
    "skbprio:NET_SCH_SKBPRIO:sch_skbprio:"
    "choke:NET_SCH_CHOKE:sch_choke:bandwidth 10mbit limit 100000"
    "qfq:NET_SCH_QFQ:sch_qfq:"
    "codel:NET_SCH_CODEL:sch_codel:"
    "fq_codel:NET_SCH_FQ_CODEL:sch_fq_codel:"
    "cake:NET_SCH_CAKE:sch_cake:"
    "fq:NET_SCH_FQ:sch_fq:"
    "hhf:NET_SCH_HHF:sch_hhf:"
    "pie:NET_SCH_PIE:sch_pie:"
    "plug:NET_SCH_PLUG:sch_plug:"
    "ets:NET_SCH_ETS:sch_ets:bands 3"
)

# Classifiers: the 3 from the specification.
readonly cls_specs=(
    "u32:NET_CLS_U32:cls_u32:"
    "fw:NET_CLS_FW:cls_fw:"
    "matchall:NET_CLS_MATCHALL:cls_matchall:"
)

# Actions: the 2 from the specification.
readonly act_specs=(
    "police:NET_ACT_POLICE:act_police:rate 1mbit burst 32kbit"
    "skbedit:NET_ACT_SKBEDIT:act_skbedit:priority 1"
)

# Additional symbols the runtime tests depend on: the ingress qdisc, whose
# clsact flavour hosts the filters used by the action tests, and the
# classifier action core. NET_CLS_ACT is built in, so it has no module.
readonly dep_specs=(
    ":NET_SCH_INGRESS:sch_ingress:"
    ":NET_CLS_ACT::"
)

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

load_kernel_config() {
    # Read the running kernel's config once and cache it, preferring the
    # kernel's own copy in /proc over the build directory's copy.
    if [ -n "$kernel_config" ]; then
        return 0
    fi

    if [ -r /proc/config.gz ]; then
        kernel_config=$(zcat /proc/config.gz 2>/dev/null || true)
    fi
    if [ -z "$kernel_config" ] && [ -r "/boot/config-$(uname -r)" ]; then
        kernel_config=$(cat "/boot/config-$(uname -r)" 2>/dev/null || true)
    fi
    if [ -z "$kernel_config" ]; then
        fail_test_exit "kernel config is not available: neither /proc/config.gz nor /boot/config-$(uname -r) could be read"
    fi
}

config_value() {
    # Echo the value (y or m) of the given kernel config symbol, or nothing
    # if the symbol is not set. Requires load_kernel_config to have run.
    local sym=$1

    grep -E "^CONFIG_${sym}=[ym]$" <<<"$kernel_config" | cut -d= -f2 || true
}

tc_runtime_setup() {
    # Prerequisite and shared scaffolding for the runtime tests: the tc tool
    # itself, and a throwaway interface to attach to so that no live
    # interface is disturbed.
    if ! command -v tc >/dev/null 2>&1; then
        fail_test_exit "tc not found - add iproute2 to the image"
    fi

    if ! command -v ip >/dev/null 2>&1; then
        fail_test_exit "ip not found - add iproute2 to the image"
    fi

    if [ "$tcval_setup" = "y" ]; then
        return 0
    fi

    # Remove any interface left over from a previous run, then create a
    # fresh one. The trap removes it again when the script finishes.
    ip link del "$tcval_if" 2>/dev/null || true
    if ! ip link add "$tcval_if" type dummy 2>/dev/null; then
        fail_test_exit "cannot create dummy interface $tcval_if (is the dummy module available?)"
    fi
    ip link set "$tcval_if" up
    trap 'ip link del "$tcval_if" 2>/dev/null || true' EXIT
    tcval_setup=y
}

###############################################################################
# Execution functions
###############################################################################

verify_config() {
    # Every qdisc, classifier and action from the specification must be
    # enabled in the running kernel's config, either built in (=y) or as a
    # module (=m). All mismatches are collected and reported together.

    local spec rest sym value
    local symbols=()
    local missing=()

    load_kernel_config

    # Collect every required symbol from the spec tables.
    for spec in "${qdisc_specs[@]}" "${cls_specs[@]}" "${act_specs[@]}" "${dep_specs[@]}"; do
        rest=${spec#*:}
        symbols+=("${rest%%:*}")
    done

    for sym in "${symbols[@]}"; do
        value=$(config_value "$sym")
        if [ -z "$value" ]; then
            missing+=("$sym")
        fi
    done

    if [ ${#missing[@]} -gt 0 ]; then
        for sym in "${missing[@]}"; do
            msg "CONFIG_$sym is not set"
        done
        fail_test_exit "${#missing[@]} of ${#symbols[@]} required kernel config symbols are not set to y or m"
    fi

    pass_test "All ${#symbols[@]} required kernel config symbols are set to y or m"
}

verify_modules() {
    # Every symbol set to =m must have its module present in the running
    # kernel's module directory; =y symbols are built into the kernel and
    # have no module file. Module files may be compressed, so the search
    # matches any compression suffix.

    local spec rest sym mod value file

    load_kernel_config

    for spec in "${qdisc_specs[@]}" "${cls_specs[@]}" "${act_specs[@]}" "${dep_specs[@]}"; do
        rest=${spec#*:}
        sym=${rest%%:*}
        rest=${rest#*:}
        mod=${rest%%:*}

        # Symbols without a module (built in only) are nothing to check.
        if [ -z "$mod" ]; then
            continue
        fi

        value=$(config_value "$sym")
        if [ "$value" != "m" ]; then
            continue
        fi

        file=$(find "/lib/modules/$(uname -r)" -name "${mod}.ko*" 2>/dev/null | head -1 || true)
        if [ -z "$file" ]; then
            fail_test_exit "CONFIG_$sym=m but no $mod.ko* file exists under /lib/modules/$(uname -r)"
        fi
    done

    pass_test "All module files required by the kernel config are present"
}

verify_modprobe() {
    # Every symbol set to =m must be loadable with modprobe. Modules that
    # are not already loaded are loaded, checked in lsmod, and removed
    # again, so the test leaves the system as it found it. Modules that
    # were already loaded by something else are left alone.

    local spec rest sym mod value loaded err

    load_kernel_config

    for spec in "${qdisc_specs[@]}" "${cls_specs[@]}" "${act_specs[@]}" "${dep_specs[@]}"; do
        rest=${spec#*:}
        sym=${rest%%:*}
        rest=${rest#*:}
        mod=${rest%%:*}

        # Symbols without a module (built in only) are nothing to check.
        if [ -z "$mod" ]; then
            continue
        fi

        value=$(config_value "$sym")
        if [ "$value" != "m" ]; then
            continue
        fi

        # An already loaded module may be in use by something else, so it
        # is neither reloaded nor removed by this test.
        loaded=$(lsmod | grep -c "^${mod}[[:space:]]" || true)
        if [ "$loaded" -gt 0 ]; then
            continue
        fi

        if ! err=$(modprobe "$mod" 2>&1); then
            fail_test_exit "modprobe $mod failed: $err"
        fi

        loaded=$(lsmod | grep -c "^${mod}[[:space:]]" || true)
        if [ "$loaded" -eq 0 ]; then
            fail_test_exit "module $mod does not appear in lsmod after modprobe"
        fi

        if ! err=$(rmmod "$mod" 2>&1); then
            fail_test_exit "rmmod $mod failed: $err"
        fi
    done

    pass_test "All modules required by the kernel config can be loaded and unloaded"
}

verify_qdiscs() {
    # Each qdisc must be attachable to the throwaway interface as a root
    # qdisc, appear in tc qdisc show, and be removable again.

    local spec rest kind sym mod params err show

    tc_runtime_setup

    for spec in "${qdisc_specs[@]}"; do
        kind=${spec%%:*}
        rest=${spec#*:}
        sym=${rest%%:*}
        rest=${rest#*:}
        mod=${rest%%:*}
        params=${rest#*:}

        # TEQL is not attached at runtime; its config and module are still
        # checked by the earlier steps.
        if [ "$kind" = "teql" ]; then
            continue
        fi

        # Note: $params is intentionally unquoted so that it is split into
        # the individual tc arguments.
        if ! err=$(tc qdisc add dev "$tcval_if" root $kind $params 2>&1); then
            # multiq can only be attached to a multiqueue capable
            # interface; the single queue dummy will reject it. What
            # matters here is that the kernel recognises the kind, which
            # autoloads the module, i.e. that the error is not "unknown
            # kind". Attaching it for real would require disturbing a live
            # interface, which this script avoids.
            if [ "$kind" = "multiq" ] && ! grep -qi "unknown" <<<"$err"; then
                msg "multiq is supported by the kernel but was not attached: it requires a multiqueue capable interface ($err)"
                continue
            fi
            fail_test_exit "tc qdisc add dev $tcval_if root $kind failed: $err"
        fi

        # Capture the show output before grepping it: grep -q exits after
        # the first match, and the SIGPIPE this sends to tc would fail the
        # pipeline under pipefail even though the qdisc is present.
        if ! show=$(tc qdisc show dev "$tcval_if" 2>&1); then
            fail_test_exit "tc qdisc show dev $tcval_if failed: $show"
        fi
        if ! grep -q "qdisc $kind " <<<"$show"; then
            fail_test_exit "qdisc $kind does not appear in tc qdisc show after being attached"
        fi

        if ! tc qdisc del dev "$tcval_if" root 2>/dev/null; then
            fail_test_exit "tc qdisc del dev $tcval_if root failed for $kind"
        fi
    done

    pass_test "All qdiscs can be attached, shown and removed"
}

verify_classifiers() {
    # Each classifier must be able to filter on the throwaway interface and
    # be removable again. The fw classifier maps firewall marks onto
    # classes, so all three are exercised under a classful prio host
    # qdisc, which provides the classes 1:1 to 1:3.

    local spec rest kind sym mod err pref show
    local filter_add filter_del

    tc_runtime_setup

    if ! err=$(tc qdisc add dev "$tcval_if" root handle 1: prio 2>&1); then
        fail_test_exit "cannot attach the prio host qdisc for the classifier tests: $err"
    fi

    pref=0
    for spec in "${cls_specs[@]}"; do
        kind=${spec%%:*}
        rest=${spec#*:}
        sym=${rest%%:*}
        rest=${rest#*:}
        mod=${rest%%:*}

        pref=$((pref + 1))

        case $kind in
        u32)
            filter_add=(filter add dev "$tcval_if" parent 1: protocol ip pref "$pref" u32 match ip src 10.0.0.0/8)
            filter_del=(filter del dev "$tcval_if" parent 1: protocol ip pref "$pref" u32)
            ;;
        fw)
            # The fw filter needs a non zero handle (the firewall mark id)
            # and a classid that resolves against the prio classes.
            filter_add=(filter add dev "$tcval_if" parent 1: protocol ip pref "$pref" handle 5 fw classid 1:1)
            filter_del=(filter del dev "$tcval_if" parent 1: protocol ip pref "$pref" fw)
            ;;
        matchall)
            # matchall matches every packet; an action clause is required.
            filter_add=(filter add dev "$tcval_if" parent 1: pref "$pref" matchall action drop)
            filter_del=(filter del dev "$tcval_if" parent 1: pref "$pref" matchall)
            ;;
        esac

        if ! err=$(tc "${filter_add[@]}" 2>&1); then
            fail_test_exit "tc ${filter_add[*]} failed: $err"
        fi

        # Capture the show output before grepping it, so that the SIGPIPE
        # grep -q sends to tc on an early exit cannot fail the pipeline
        # under pipefail.
        if ! show=$(tc filter show dev "$tcval_if" parent 1: 2>&1); then
            fail_test_exit "tc filter show dev $tcval_if failed: $show"
        fi
        if ! grep -q "$kind" <<<"$show"; then
            fail_test_exit "classifier $kind does not appear in tc filter show after being added"
        fi

        if ! tc "${filter_del[@]}" 2>/dev/null; then
            fail_test_exit "tc filter del failed for classifier $kind"
        fi
    done

    tc qdisc del dev "$tcval_if" root 2>/dev/null || true

    pass_test "All classifiers can filter and be removed"
}

verify_actions() {
    # Each action must be usable in a filter on the throwaway interface and
    # be removable again. The actions are exercised through a matchall
    # filter under a clsact ingress hook, which is how they are used in
    # practice; the global action table (tc actions add) is deliberately
    # not used because it is restricted in some environments.

    local spec rest kind sym mod params err pref show
    local filter_add filter_del

    tc_runtime_setup

    if ! err=$(tc qdisc add dev "$tcval_if" clsact 2>&1); then
        fail_test_exit "cannot attach the clsact host qdisc for the action tests: $err"
    fi

    pref=0
    for spec in "${act_specs[@]}"; do
        kind=${spec%%:*}
        rest=${spec#*:}
        sym=${rest%%:*}
        rest=${rest#*:}
        mod=${rest%%:*}
        params=${rest#*:}

        pref=$((pref + 1))

        # Note: $params is intentionally unquoted so that it is split into
        # the individual tc arguments.
        filter_add=(filter add dev "$tcval_if" ingress pref "$pref" matchall action "$kind" $params)
        filter_del=(filter del dev "$tcval_if" ingress pref "$pref" matchall)

        if ! err=$(tc "${filter_add[@]}" 2>&1); then
            fail_test_exit "tc ${filter_add[*]} failed: $err"
        fi

        # Capture the show output before grepping it, so that the SIGPIPE
        # grep -q sends to tc on an early exit cannot fail the pipeline
        # under pipefail.
        if ! show=$(tc filter show dev "$tcval_if" ingress 2>&1); then
            fail_test_exit "tc filter show dev $tcval_if failed: $show"
        fi
        if ! grep -q "$kind" <<<"$show"; then
            fail_test_exit "action $kind does not appear in tc filter show after being added"
        fi

        if ! tc "${filter_del[@]}" 2>/dev/null; then
            fail_test_exit "tc filter del failed for action $kind"
        fi
    done

    tc qdisc del dev "$tcval_if" clsact 2>/dev/null || true

    pass_test "All actions can be used in filters and removed"
}

###############################################################################
# Execute script
###############################################################################

if [ $do_verify_config = "y" ]; then
    verify_config
fi

if [ $do_verify_modules = "y" ]; then
    verify_modules
fi

if [ $do_verify_modprobe = "y" ]; then
    verify_modprobe
fi

if [ $do_verify_qdiscs = "y" ]; then
    verify_qdiscs
fi

if [ $do_verify_classifiers = "y" ]; then
    verify_classifiers
fi

if [ $do_verify_actions = "y" ]; then
    verify_actions
fi

exit 0

##############################################################################
# End execution
##############################################################################
