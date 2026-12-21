inherit update-alternatives

ALTERNATIVE:${PN} = "cuda"
ALTERNATIVE_LINK_NAME[cuda] = "${prefix}/local/cuda"
ALTERNATIVE_TARGET[cuda] = "${prefix}/local/cuda-${CUDA_VERSION}"
ALTERNATIVE_PRIORITY[cuda] = "114"

# Generate /etc/profile.d/cuda.sh which applies environment settings which
# allow for building CUDA code on the device.
do_install:append:class-target() {
    install -d ${D}${sysconfdir}/profile.d
    cat > ${D}${sysconfdir}/profile.d/cuda.sh <<'EOF'
# Put nvcc and the other CUDA tools on the PATH.
case ":$PATH:" in
    *:${prefix}/local/cuda-${CUDA_VERSION}/bin:*) ;;
    *) PATH="${prefix}/local/cuda-${CUDA_VERSION}/bin:$PATH" ;;
esac
export PATH

if [ -d /usr/include/cuda-compat-workarounds ]; then
    case " $CUDAFLAGS " in
        *" -isystem=/usr/include/cuda-compat-workarounds "*) ;;
        *) CUDAFLAGS="-Xcompiler -isystem=/usr/include/cuda-compat-workarounds${CUDAFLAGS:+ $CUDAFLAGS}" ;;
    esac
    export CUDAFLAGS
fi
EOF
    chmod 0644 ${D}${sysconfdir}/profile.d/cuda.sh
}

FILES:${PN}:append:class-target = " ${sysconfdir}/profile.d/cuda.sh"
RDEPENDS:${PN}:append:class-target = " cuda-compatibility-workarounds"
