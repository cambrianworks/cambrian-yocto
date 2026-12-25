do_install:append() {
    # Create directories where chrony will check for configuration
    install -d ${D}${sysconfdir}/chrony/conf.d
    install -d ${D}${sysconfdir}/chrony/sources.d
}
