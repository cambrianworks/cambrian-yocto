# Cambrian yocto

![Cambrian Works logo](./images/CambrianWorksLogo_Blue_sm.png)

## Description

Cambrian-yocto is a parent repository which allows for checking out, configuring and building a Yocto-derived Linux image for Cambrian Works hardware products suitable to use as a target for Cambrian Works applications.

## License

This software is licensed under the [Apache 2.0 license](./LICENSE.md).

## Supported platforms

Supported hardware target platforms are:

* The Cambrian Works GigRouter.
* The Cambrian Works GigCompute.

See [Cambrian Works products](https://cambrianworks.com/products/).

---

## Setup and build
### Automated script

Executing the `build.sh` script will automatically checkout the artifacts required to setup a build environment and produce an image. Usage is:

```
    ./build.sh <--target | --list | --clean | --help>
        -t|--target - Hardware platform to target build.

        -c|--clean  - Exit venv shell (if running) and delete
                      build artifacts.

        -l|--list   - Lists the target hardware specified in
                      the targets configuration.

        -h|--help   - Display help information"
```

For example:

```
./build.sh -t gigrouter-oss
```

### Manual procedures

Alternatively, a build can be produced manually with the following steps:

1. Setup environment.

```
python -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

2. Checkout meta layers.

```
kas checkout
```

3. Build image.

```
kas-container build
```

4. Opening a shell (for example, using bitbake to build a specific package).

```
kas-container shell kas/gigrouter-kas-config.yml
bitbake -c build tegra-binaries
```

5. Using shell commands as argument.

```
kas-container shell kas/gigrouter-kas-config.yml -c "bitbake -c cleansstate tegra-binaries"
```

---

## Flashing

The output image is found within the `build` directory under: `./build/tmp/deploy/images/gigrouter/cambrian-image-gigrouter.rootfs-[timestamp].tegraflash-tar.zst

1. Extract to a host machine connected to the target hardware.

2. Power on the target hardware in *Recovery Mode*. When the target is in recovery mode the result of `lsusb` will include:

```
Bus 003 Device 022: ID 0955:7523 NVIDIA Corp. APX
```

3. Initiate flashing by executing `initrd-flash` included in the image archive:

```
sudo ./initrd-flash
```

*N.B.,* if flashing is slow ensure the `bmaptool` utility it installed on the host system (e.g., `sudo apt-get install bmap-tools`) to allow for block writes over USB.

---

## Special considerations

### Hostname

When a system has been freshly flashed it will execute a script to apply a hostname of the format: gc-XXXX, for GigCompute, or gr-XXXX, for GigRouter, where XXXX are the last four digits of the system's unique SOC serial number. The script is only executed once on first boot so the hostname can be updated afterwards if desired.

### Serial port usage

The secondary serial port, labeled as "Serial Data" and enumerated as `/dev/ttyTHS1`, may be used either as a raw data port or an interactive console. By default, no processes will attach themselves so it can be utilised for data. To enable as an interactive console execute: `sudo touch /etc/cw-interactive-ttyTHS1` and reboot.

### Drive provisioning

On systems with additional storage devices, such as NVMe SSD, the cambrian-yocto distribution provides tooling for provisioning drives as a bootable system option. See the [cw-drive-setup recipe](./meta-gig/recipes-support/cw-drive-setup/README.md) for more information.

---

## Application development

cambrian-yocto provides an SDK for building applications and runtime debugging tools are included in the target build. See [DEVELOPMENT.md](./DEVELOPMENT.md) for more information.

---

## Contributing

Please see [CONTRIBUTING.md](./CONTRIBUTING.md) document.

---

## Further reading

[nvidia Jetson developer guide](https://docs.nvidia.com/jetson/archives/r39.2.1/DeveloperGuide/index.html)

