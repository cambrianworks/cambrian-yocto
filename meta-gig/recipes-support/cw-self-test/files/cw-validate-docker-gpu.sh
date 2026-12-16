#!/bin/bash

# Terminate script immediately if a failure is encountered.
# -e: Exit on error.
# -u: Exit if an unitialised variable is used.
# -o pipefail: Exit if any command in a pipeline fails.
set -euo pipefail

###############################################################################
#
# Downloads a small docker container and attempts to execute a GPU accelerated
# action to ensure that docker containers have access to the GPU hardware.
#
# Usage:
#    ./cw-validate-docker-gpu.sh
#
###############################################################################

# Execution steps
readonly do_execute_gpu_test=y
readonly do_print_cuda_version=y
readonly do_print_gpu_driver_version=y
readonly do_verify_docker_nvidia_runtime=y

# Variables
readonly IMAGE="nvcr.io/nvidia/pytorch:24.12-py3-igpu"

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

execute_gpu_test() {
    if ! command -v docker >/dev/null 2>&1; then
        fail_test_exit "docker not found in PATH"
    fi
    local rc=0
    docker run --rm -i --runtime=nvidia --ipc=host --ulimit memlock=-1 --ulimit stack=67108864 "${IMAGE}" python3 - <<'PYEOF' || rc=$?
import sys

import torch

if not torch.cuda.is_available():
    sys.exit("CUDA is not available inside the container")

print("Device:", torch.cuda.get_device_name(0))
a = torch.rand(10, device="cuda")
b = torch.rand(10, device="cuda")
print("torch.add(a, b) =", torch.add(a, b))
PYEOF
    if [[ $rc -ne 0 ]]; then
        fail_test_exit "GPU container test failed"
    fi
    pass_test "GPU container test passed"
}

print_cuda_version() {
    if [[ ! -x /usr/local/cuda/bin/nvcc ]]; then
        fail_test_exit "nvcc not found at /usr/local/cuda/bin/"
    fi
    CUDA_VERSION=$(/usr/local/cuda/bin/nvcc --version | sed -n 's/.*release \([0-9.]*\).*/\1/p' || true)
    if [[ -z "$CUDA_VERSION" ]]; then
        fail_test_exit "Failed to read CUDA version"
    fi
    pass_test "Detected CUDA version: $CUDA_VERSION"
}

print_gpu_driver_version() {
    GPU_DRIVER_VERSION=""
    if [[ ! -x /usr/sbin/nvidia-smi ]]; then
        fail_test_exit "nvidia-smi not found at /usr/sbin/"
    fi
    if command -v nvidia-smi >/dev/null 2>&1; then
        GPU_DRIVER_VERSION=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -n 1 || true)
        if [[ -z "$GPU_DRIVER_VERSION" || "$GPU_DRIVER_VERSION" == "N/A" ]]; then
            GPU_DRIVER_VERSION=$(nvidia-smi 2>/dev/null | sed -n 's/.*Driver Version: \([0-9][0-9.]*\).*/\1/p' | head -n 1 || true)
        fi
    fi

    if [[ -z "$GPU_DRIVER_VERSION" ]]; then
        fail_test_exit "Failed to read GPU driver version"
    fi
    pass_test "Detected GPU driver version: $GPU_DRIVER_VERSION"
}

verify_docker_nvidia_runtime() {
    if ! command -v docker >/dev/null 2>&1; then
        fail_test_exit "docker not found in PATH"
    fi
    DOCKER_DEFAULT_RUNTIME=$(docker info 2>/dev/null | sed -n 's/^[[:space:]]*Default Runtime:[[:space:]]*//p' | head -n 1 || true)
    if [[ -z "$DOCKER_DEFAULT_RUNTIME" ]]; then
        fail_test_exit "Failed to read docker default runtime"
    fi
    if [[ "$DOCKER_DEFAULT_RUNTIME" != "nvidia" ]]; then
        fail_test_exit "Docker default runtime is '$DOCKER_DEFAULT_RUNTIME', expected 'nvidia'"
    fi
    pass_test "Docker default runtime is nvidia"
}

###############################################################################
# Execute script
###############################################################################

if [ $do_print_cuda_version = "y" ]; then
    print_cuda_version
fi

if [ $do_print_gpu_driver_version = "y" ]; then
    print_gpu_driver_version
fi

if [ $do_verify_docker_nvidia_runtime = "y" ]; then
    verify_docker_nvidia_runtime
fi

if [ $do_execute_gpu_test = "y" ]; then
    execute_gpu_test
fi

exit 0

##############################################################################
# End execution
##############################################################################
