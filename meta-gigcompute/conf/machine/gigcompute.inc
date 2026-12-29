TEGRA_BOARDSKU ?= "0008"
TEGRA_BUPGEN_SPECS ?= "fab=500;boardsku=0008;boardrev=;chipsku=00:00:00:90;bup_type=bl \
                       fab=500;boardsku=0008;boardrev=;bup_type=kernel"

ROOTFSPART_SIZE_DEFAULT ?= "59055800320"
EMC_BCT ?= "tegra234-p3701-0008-sdram-l4t.dts"
PARTITION_LAYOUT_TEMPLATE_DEFAULT ?= "flash_t234_qspi_sdmmc_industrial.xml"
TEGRA_AUDIO_DEVICE ?= "tegra-ape"
TNSPEC_BOOTDEV = "mmcblk0p1"

# Needed to disable 10g PHY on built-in ethernet
TEGRA_FLASHVAR_ODMDATA = "gbe-uphy-config-0,hsstp-lane-map-3,hsio-uphy-config-16,nvhs-uphy-config-0"

TEGRA_FLASHVAR_PINMUX_CONFIG = "tegra234-gigrouter-mb1-bct-pinmux-p3701-0000-a04.dtsi"
TEGRA_FLASHVAR_BPFDTB_FILE = "tegra234-bpmp-3701-0008-3737-0000.dtb"
TEGRA_FLASHVAR_BPF_FILE = "bpmp_t234-TE992M-A1_prod.bin"
TEGRA_FLASHVAR_CHIP_SKU ?= "00:00:00:90"
TEGRA_FLASHVAR_MB2BCT_CFG = "tegra234-mb2-bct-misc-p3701-0008.dts"
TEGRA_FLASHVAR_MISC_CONFIG = "tegra234-mb1-bct-misc-p3701-0008-flash.dts"
TEGRA_FLASHVAR_PMIC_CONFIG = "tegra234-mb1-bct-pmic-p3701-0000.dts"
TEGRA_FLASHVAR_WB0SDRAM_BCT = "tegra234-p3701-0008-wb0sdram-l4t.dts"

# N.b., this is the stock DTB for Orin. However, prior to compilation
# meta-gig/recipes-kernel/nvidia-kernel-oot/nvidia-kernel-oot_%.bbappend
# applies platform-specific patches to enable additional hardware.
DTBFILE = "tegra234-p3737-0000+p3701-0008-nv.dtb"
KERNEL_DEVICETREE = "${DTBFILE}"

TEGRA_PLUGIN_MANAGER_OVERLAYS = "tegra234-p3737-0000+p3701-0000-dynamic.dtbo tegra234-carveouts.dtbo tegra234-p3701-0008-gr002007.dtbo"

PREFERRED_PROVIDER_virtual/sh = "bash"
PREFERRED_PROVIDER_base-utils = "coreutils"
VIRTUAL-RUNTIME_base-utils = "coreutils"

# Write an extlinux.conf to /boot/extlinux which allows for
# providing arguments to the kernel at startup. For very early
# stage debugging (e.g., before device probe) add:
# earlycon=uart8250,mmio32,0xc280000
# No root= here: the initramfs finds the root on the drive that was booted
# (meta-gig/recipes-core/initrdscripts/files/platform-preboot.sh).
UBOOT_EXTLINUX = "1"
UBOOT_EXTLINUX_KERNEL_ARGS = "rw rootwait rootfstype=ext4 mminit_loglevel=4 console=ttyTCU0,115200 \
console=tty0 firmware_class.path=/etc/firmware fbcon=map:0 net.ifnames=0 nospectre_bhb audit=0"

MACHINE_EXTRA_RRECOMMENDS:append = " kernel-modules"

MACHINEOVERRIDES =. "gig:"

require conf/machine/include/agx-orin.inc
