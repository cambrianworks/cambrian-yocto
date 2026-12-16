# Cambrian Works Self Test

Cambrian Works Self Test is a collection of smalll scripts to validate that software and configuration which are necessary for use-cases particular to the GigRouter or GigCompute hardware are present and functional.

## Scripts

* cw-validate-docker-gpu.sh: Ensures that containers run by Docker can access the GPU for accelerated work loads.
* cw-validate-pps-inputs.sh: Checks that GPIO pins which are assigned as PPS inputs are configured for PPS input and the driver has enumerated them.
* cw-validate-traffic-control.sh: Verifies that traffic control modules (disciplines, queues etc) are present and can be applied to Ethernet devices.
* cw-validate-UARTs.sg: Validates that pins and UART hardware blocks are enabled and that the hsuart driver has enumerated them.
