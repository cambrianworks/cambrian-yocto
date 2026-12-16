#!/bin/bash

# Terminate script immediately if a failure is encountered.
# -e: Exit on error.
# -u: Exit if an uninitialised variable is used.
# -o pipefail: Exit if any command in a pipeline fails.
set -euo pipefail

###############################################################################
#
# Executes a series of test scripts which verify the health of use-cases
# specific to the GigCompute/GigRouter (e.g., UARTs, docker, GPU traffic
# control, etc).
#
# Usage:
#    sudo cw-self-test.sh
#
###############################################################################

# Execution steps
readonly do_validate_uarts=y
readonly do_validate_docker_gpu=y
readonly do_validate_pps_inputs=y
readonly do_validate_traffic_control=y

###############################################################################
# Execute script
###############################################################################

if [ $do_validate_uarts = "y" ]; then
    cw-validate-UARTs.sh
fi

if [ $do_validate_docker_gpu = "y" ]; then
    cw-validate-docker-gpu.sh
fi

if [ $do_validate_pps_inputs = "y" ]; then
    cw-validate-pps-inputs.sh
fi

if [ $do_validate_traffic_control = "y" ]; then
    cw-validate-traffic-control.sh
fi

exit 0

##############################################################################
# End execution
##############################################################################
