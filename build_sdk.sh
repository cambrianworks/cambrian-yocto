#!/bin/bash

# Terminate script immediately if a failure is encountered.
# -e: Exit on error.
# -u: Exit if an uninitialised variable is used.
# -o pipefail: Exit if any command in a pipeline fails.
set -euo pipefail

###############################################################################
#
# Usage:
# ./build_sdk.sh -t <target>
#
# Generates an SDK for the designated target.
#
###############################################################################

readonly KAS_DIRECTORY=kas
readonly TARGET_CONFIGS_PATH=config/target_configs.json

get_target_config_file() {
    targetFound=$(jq -r --arg key "$1" 'any(.targets[]; has($key))' $TARGET_CONFIGS_PATH)
    if [ "$targetFound" != "true" ]; then
        msg "Failed to locate target $1 in $TARGET_CONFIGS_PATH"
        exit 1
    fi
    configFile=$(jq -r --arg key "$1" '.targets[] | select(has($key))[$key].config' $TARGET_CONFIGS_PATH)
    if [ -n "$configFile" ] && [ "$configFile" != "null" ]; then
        echo $configFile
    else
        msg "Invalid config file value for target $1: $configFile"
        exit 1
    fi
}

msg() {
    echo "[$(date +%Y-%m-%dT%H:%M:%S%z)]: $@" >&2
}

print_targets() {
    msg "Hardware targets supported by configuration:"
    echo "-----------------------------------------------"
    jq -r '.targets[] | to_entries[] | "\(.key)\t\(.value.description)"' $TARGET_CONFIGS_PATH |
        while IFS=$'\t' read key description; do
            echo "Target:       $key"
            echo "Description:  $description"
            echo "-----------------------------------------------"
        done
}

usage() {
    msg "
    Usage:
    ./build_sdk.sh <--target | --help>
        -t|--target - Specifies which hardware configuration to 
                      build an SDK for.

        -l|--list   - Lists the target hardware specified in
                      the targets configuration.

        -h|--help   - Display help information"
}

validate_config() {
    msg "Validating $TARGET_CONFIGS_PATH"
    if jq -e 'has("targets")' $TARGET_CONFIGS_PATH >/dev/null; then
        if jq -e '.targets | type != "array"' $TARGET_CONFIGS_PATH >/dev/null; then
            msg "Invalid type for 'targets' key"
            exit 1
        fi
        if jq -e '.targets | length == 0' $TARGET_CONFIGS_PATH >/dev/null; then
            msg "Content of 'targets' is empty"
            exit 1
        fi
        msg "Targets config validated"
    else
        msg "targets key absent in $TARGET_CONFIGS_PATH"
        exit 1
    fi
}

###############################################################################
# Execute script
###############################################################################

if [ "$#" -lt 1 ]; then
    usage
    exit 1
fi

target=""
while [[ $# -gt 0 ]]; do
    case $1 in
    -l | --list)
        print_targets
        exit 0
        ;;
    -t | --target)
        target=$2
        shift 2
        ;;
    -h | --help)
        usage
        exit 0
        ;;
    *)
        shift 1
        ;;
    esac
done

if [[ -z "$target" ]]; then
    msg "Target not specified"
    exit 1
fi

if [ ! -f "$TARGET_CONFIGS_PATH" ]; then
    msg "Failed to locate target configs: $TARGET_CONFIGS_PATH"
    exit 1
fi
validate_config
configFile=$KAS_DIRECTORY/$(get_target_config_file $target)

msg "SDK target configuration: $configFile"

python -m venv venv
source venv/bin/activate
pip install -r requirements.txt
kas-container build --task populate_sdk $configFile

exit 0

###############################################################################
# End execution
###############################################################################
