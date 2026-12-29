SUMMARY = "Mount the EFI partition of the booted drive at /boot/efi."
DESCRIPTION = "Installs a systemd generator which mounts the esp partition on the same drive as the root file system, which with more than one boot drive the stock mount does not always pick."
LICENSE = "Apache-2.0"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/Apache-2.0;md5=89aea4e17d99a7cacdbeed46a0096b10"
SECTION = "Custom"
PR = "r0"

FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI = " \
    file://cw-esp-mount-generator \
"

S = "${UNPACKDIR}"

do_install() {
    install -D -m 0755 ${S}/cw-esp-mount-generator ${D}${nonarch_libdir}/systemd/system-generators/cw-esp-mount-generator
}

FILES:${PN} += "${nonarch_libdir}/systemd/system-generators/cw-esp-mount-generator"
