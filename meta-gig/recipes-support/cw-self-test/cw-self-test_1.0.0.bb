SUMMARY = "Provide test scripts for validating hardware."
DESCRIPTION = "Installs scripts which test software and configuration particular to GigRouter and GigCompute hardware."
LICENSE = "Apache-2.0"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/Apache-2.0;md5=89aea4e17d99a7cacdbeed46a0096b10"
SECTION = "Custom"
PR = "r0"

FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI = " \
    file://cw-self-test.sh \
    file://cw-validate-docker-gpu.sh \
    file://cw-validate-pps-inputs.sh \
    file://cw-validate-traffic-control.sh \
    file://cw-validate-UARTs.sh \
"

S = "${UNPACKDIR}"

do_install() {
    install -d ${D}${sbindir}
    install -m 0755 ${S}/cw-self-test.sh ${D}${sbindir}/cw-self-test.sh
    install -m 0755 ${S}/cw-validate-docker-gpu.sh ${D}${sbindir}/cw-validate-docker-gpu.sh
    install -m 0755 ${S}/cw-validate-pps-inputs.sh ${D}${sbindir}/cw-validate-pps-inputs.sh
    install -m 0755 ${S}/cw-validate-traffic-control.sh ${D}${sbindir}/cw-validate-traffic-control.sh
    install -m 0755 ${S}/cw-validate-UARTs.sh ${D}${sbindir}/cw-validate-UARTs.sh
}

FILES:${PN} += "${sbindir}/cw-self-test.sh"
FILES:${PN} += "${sbindir}/cw-validate-docker-gpu.sh"
FILES:${PN} += "${sbindir}/cw-validate-pps-inputs.sh"
FILES:${PN} += "${sbindir}/cw-validate-traffic-control.sh"
FILES:${PN} += "${sbindir}/cw-validate-UARTs.sh"

RDEPENDS:${PN} += "bash coreutils"
