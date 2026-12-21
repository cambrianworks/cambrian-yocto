# Development

cambrian-yocto provides an SDK which can be used for cross-compiling applications for the Cambrian Works hardware targets (e.g., the GigCompute, GigRouter).

## Installation

The SDK is generated for a given hardware target using the `build_sdk.sh` script:

```
    ./build_sdk.sh -t gigrouter-oss
```

`./build_sdk.sh -l` lists the supported hardware targets. The resulting SDK installer is written to the output directory `build/tmp/deploy/sdk` with the filename format:

```
    cambrian-distro-glibc-x86_64-cambrian-image-aarch64-<machine>-toolchain-<version>.sh
```

Execute the installer and accept the default installation directory (`/opt/cambrian-distro/<version>`) or specify an alternate location. Once installed, source the environment script:

```
    source /opt/cambrian-distro/<version>/environment-setup-aarch64-oe4t-linux
```

Sourcing the environment script sets environment variables for `CC` and `CXX` which point at the cross gcc and g++ compilers, together with the appropriate target architecture flags and sysroot. Environment variables `CLANGCC`, `CLANGCXX` and `CLANGCPP` are also provided for building with clang. Applications can then be cross-compiled, for example:

```
    $CC -o hello hello.c
```

The SDK includes the development packages required for cross-compiled linkage against the target libraries.

## Tooling

### Native SDK

The native SDK, which runs on the build host, includes the GNU gcc and g++ cross-compilers and the glibc-based target sysroot, as well as clang and the clang tools (e.g., clang-tidy, clang-format and clang-tools). In addition, the native SDK provides common build tooling such as CMake, Ninja, Meson, autoconf, automake and libtool, and the native CUDA compiler (nvcc) for cross-compiling CUDA code.

### On target

Builds for target include tools for runtime debugging such as gdb, gdbserver and valgrind. The image also provides lldb, cuda-gdb and the CUDA sanitizer tooling for debugging GPU-accelerated applications, and strace for system call tracing. Development packages are installed on the target so applications may be built directly on the device.

## Compiler support

The following table lists the compiler and runtime versions provided by the SDK, along with the language standards they support:

| Component       | Version  | C standards                              | C++ standards                                                        |
| --------------- | -------- | ---------------------------------------- | -------------------------------------------------------------------- |
| GCC             | 15.3.0   | C90, C99, C11, C17 (default), C23        | C++98, C++11, C++14, C++17 (default), C++20, C++23, C++26 (partial)  |
| glibc           | 2.43     | —                                        | —                                                                    |
| clang           | 22.1.8   | C90, C99, C11, C17, C23                  | C++98, C++11, C++14, C++17, C++20, C++23, C++26 (partial)            |
| nvcc (native)   | 13.2.86  | —                                        | C++03, C++11, C++14, C++17, C++20                                    |
| CUDA            | 13.2     | —                                        | —                                                                    |

*N.B.,* the GNU toolchain (gcc/g++) is the default cross-compiler selected by the SDK environment; clang is available via the `CLANGCC`/`CLANGCXX` variables described above.
