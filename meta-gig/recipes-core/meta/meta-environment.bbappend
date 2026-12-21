# Add variables to the native SDK environment script to allow using clang as a cross-compiler.
# CC and CXX remain directed at gcc and g++.
toolchain_shared_env_script:append () {
	echo 'export CLANGCC="${TARGET_PREFIX}clang ${TARGET_CC_ARCH} --sysroot=$SDKTARGETSYSROOT"' >> $script
	echo 'export CLANGCXX="${TARGET_PREFIX}clang++ ${TARGET_CC_ARCH} --sysroot=$SDKTARGETSYSROOT"' >> $script
	echo 'export CLANGCPP="${TARGET_PREFIX}clang -E ${TARGET_CC_ARCH} --sysroot=$SDKTARGETSYSROOT"' >> $script
}
