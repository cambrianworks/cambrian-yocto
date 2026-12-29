# Cambrian Yocto Changelog

All notable changes to Cambrian Yocto are documented in this file.

The format is based on [Keep a changelog](https://keepachangelog.com/en/1.0.0/).

## [Unreleased]

### Added

- **[linuxptp]** - Userland utilities for PTP (e.g., ptp4l, phc2sys, etc).
- **[linuxptp-configs]** - Example configurations for PTP roles.
- **[tzdata-core]** - Include for timezone offset files.
- **[build_sdk.sh]** - Script for generating a native SDK catered to the current build output.
- **[tools-debug]** - Runtime debugging tools such as gdb and gdbserve.
- **[cmake]** - C/C++ build tool.
- **[meson]** - Build automation tool.
- **[ninja]** - Build automation tool.
- **[valgrind]** - Runtime tool for analysing memory usage and safety.
- **[clang]** - Alternative compiler option for C/C++.
- **[cw-self-test]** - Scripts for testing system and device tree configurations to help spot regressions.
- **[DevKit machine conf]** - For builds which target the AGX DevKit direct initrd-flash to write to 
NVMe, rather than eMMC, and only provide one rootfs which is allowed to subsume available space.
- **[linux-noble-nvidia-tegra]** - Probe drive synchronously so drives enumerate in a predictable order.

### Changed

- **[chrony]** - Append installation with step creating configuration directories.
- **[cw-drive-setup]** - `-y|--yes` runs the script unattended; mounted partitions of the target drive are unmounted before it is wiped.
- **[tegra-minimal-init]** - The initramfs finds the root file system on the drive UEFI booted from (partition `APP` or `APP_b` by boot slot). A `root=` on the kernel command line is still used first when present.
- **[extlinux.conf]** - No longer carries `root=/dev/mmcblk0p1`, so one image fits the eMMC and the SSD, slot A and slot B.
- **[cw-drive-setup]** - The step that rewrites `root=` in each root's `extlinux.conf` is switched off (`do_update_extlinux_conf=n`); the code is kept.

## 2026.12.01 2.2.2

### Added

- **[tcpdump]** - Added to image for network debugging.
- **[iproute2-tc]** - Added to allow for traffic control.
- **[run_build_shell]** - Script to drop into build container bitbake environment.

### Changed

- **[linux-noble-nvidia-tegra]** - Include loadable modules for traffic control (queue disciplines, traffic policing etc).

### Fixed

- **[nvidia-kernel-oot]** - Remove GPIO H.4 association from device tree so that pin can be used as UART4 RX.

## 2026.11.23 2.2.1

### Changed

- **[nvidia-kernel-oot]** - Relabel PPS inputs to reflect their GPIO pin.
- **[KAS base configuration]** - Advance from scarthgap branch to wrynose.
- **[nvidia-kernel-oot]** - Updated PCIe MSI handling patch to match updated kernel source.
- **[nvidia-kernel-oot]** - Updated patches to include Upstream-Status (now mandatory).
- **[KAS base configuration]** - Fetch bitbake tooling directly since poky has been deprecated.
- **[README]** - Updated flashing instructions.
- **[linux-noble-nvidia-tegra]** - Updated patches to include Upstream-Status (now mandatory).
- **[Yocto recipes]** - Update ${WORKDIR} to ${UNPACKDIR} in all recipes to match updated Yocto syntax.
- **[Machine configurations]** - TNSPEC_BOOTDEV set to eMMC so that initrd-flash will target eMMC, rather than SSDs.

### Removed

- **[cuda-nvvm]** - Intermediate representation compiler tool. Functionality moved into cuda-toolkit and libnvvm.
- **[libcudla]** - Deep Learning Accelerator library. Functionality moved into cuda-toolkit or cuda-libraries.
- **[libnvvpi3]** - Vision Programming Interface. Bumped to libnvvpi4.
- **[nvidia-docker]**- Deprecated in favour of standard docker packages.
- **[tegra-libraries-dla-compiler]** - DLA (Deep Learning Accelerator) offline compiler. Moved into TensorRT.
- **[tegra-nvphs, tegra-nvphs-base]** - NVIDIA Power Hinting Service. Deprecated.
- **[tegra-nvs-base, tegra-nvs-service]** - NVIDIA embedded sensor HAL daemon. Deprecated.
- **[tensorrt-core]** - Refactored to choice of either tensorrt-lean or tensorrt (full). Including tensorrt as replacement.
- **[cuda-compat]** - Not required since Yocto generates an SDK with the same version of CUDA.

### Added

- **[nvidia-kernel-oot]** - Add patch to ensure correct reporting of tx_bytes for eth3i.
- **[cw-flash-emmc]** - Flashing script to replace functionality of deprecated doflash.sh script.
- **[libnvvm]** - NVIDIA virtual machine compiler libraries.
- **[tegra-container-passthrough]** - Container runtime configurations for Yocto filesystems.
- **[tegra-cmake-overrides]** - CMake compatibility fixes.
- **[tegra-eeprom-tool]** - Jetson EEPROM inspection tool.
- **[tegra-libraries-adaruntime]** - CUDA and Tensor runtime for ADA. Equivalent to nvidia-l4t-adaruntime package.
- **[tegra-libraries-gbm-backend]** - NVIDIA Generic Buffer Management (GBM) API.
- **[tegra-libraries-openwfd]** - NVIDIA implementation of Khronos OpenWFD (Open Windowing Foundation Display) standard.
- **[tegra-libraries-vulkan]** - NVIDIA implementation a Vulkan compatible driver.
- **[tegra-libraries-vulkan-sc]** - NVIDIA implementation safety-critical Vulkan API.
- **[tegra-libraries-vulkan-sc-core]** - NVIDIA implementation safety-critical Vulkan API.
- **[tegra-nvsci-headers]** - NVIDIA’s NvSci (NVIDIA Software Communication Interface).
- **[zstd]** - lossless data compression utility.

## 2026.10.29 2.1.8

### Fixed

- nvidia-kernel-oot - Trigger PPS inputs on rising, rather than falling edge.

### Added

- nvidia-kernel-oot - Enable UARTs 2, 4, and 5.

## 2026.09.29 2.1.7

### Fixed

- **[linux-jammy-nvidia-tegra]** - Backport keyring related fix.
- **[machine.conf]** - Remove audit logs from debug serial console.

### Added

- **[linux-jammy-nvidia-tegra]** - Include IGC driver.
- **[build.sh]** - Add support for nvidia DevKit as hardware target.
- **[nvidia-kernel-oot]** - Enable GPIO8 as PPS.
- **[build.sh]** - Remove hardcoded targets in build script in favour of JSON based configuration. Include
signing keys in repository in encrypted form.
- **[tegra-binaries]** - Set the default power profile for GigRouter to ID=3 (50W with emphasis on GPUs).

## [2026.06.12] 2.1.6

### Fixed
- **[nvidia-kernel-oot]** - Set PCIe interface to Gen2 speeds.

## [2026.06.03] 2.1.5

### Fixed
- **[gpu-burn]** - Include pre-compiled compare.ptx file for Orin GPU compatibility.

## [2026.05.27] 2.1.4

### Fixed

- **[nvidia-kernel-oot]** - Update DTS overlay to resolve malformed output on secondary serial port (ttyTHS1).

### Added

- **[wireguard]** - Wireguard VPN utilities.
- **[chrony]** - chrony utility and service.

## [2026.05.04] 2.1.3

### Added
- **[gpu-burn]** - Recipe to download and build gpu-burn utility to include in rootfs.
- **[Power profile]** - Added 60W power profile (only for GigCompute).

### Changed
- **[KAS base configuration]** - Updated gig-base-kas-config.yml to remove commit hash for meta-tega repository. This allows builds off latest which includes a JetPack update to R36.5.
- **[linux-jammy-nvidia-tegra]** - Update kernel patch file for R36.5 which enables Message-Signal-Interrupt (MSI) handling of PCIe interface interrupts. Result is the external 10G Ethernet interfaces can run at full speed.
- **[nvidia-kernel-oot]** - Update device tree patch file for R36.5 which enables Message-Signal-Interrupt (MSI) handling of PCIe interface interrupts. Result is the external 10G Ethernet interfaces can run at full speed.
- **[cambrian-image]** - Remove packages deprecated by R36.5 and add new packages related to tensor and CUDA.
- **[README]** - Update README links to external R36.5 documentation.

### Fixed
- **[cw-interactive-serial]**- cw-interactive-serial wasn't being included in final build image without manual rebuilding. Resolved by fixing incorrect variable naming and having the recipe inherit from systemd package.
