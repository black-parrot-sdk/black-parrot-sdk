# BlackParrot builds the OpenSBI in the SDK's linux directory, which has its
# platform patched in, and links in a device tree from the same generator
inherit ${@'externalsrc' if d.getVar('MACHINE') == 'blackparrot' else ''}

EXTERNALSRC:blackparrot = "${BP_LINUX_DIR}/opensbi"
EXTERNALSRC_BUILD:blackparrot = "${WORKDIR}/build"
EXTERNALSRC_SYMLINKS:blackparrot = ""

DEPENDS:append:blackparrot = " dtc-native"
PACKAGE_ARCH:blackparrot = "${MACHINE_ARCH}"

# OpenSBI takes no flags from the environment, and its debug information must
# not name the build directories
BP_PREFIX_MAP = "-ffile-prefix-map=${S}=. -ffile-prefix-map=${B}=."

# The device tree goes above the kernel, which is too big for the platform's
# default address
# The platform's own ISA string leaves out the extensions that newer compilers
# want named
EXTRA_OEMAKE:append:blackparrot = " \
    -C ${S} O=${B} \
    FW_PAYLOAD=y \
    PLATFORM_FDT_PATH=${B}/blackparrot.dtb \
    FW_PAYLOAD_FDT_ADDR=0x88000000 \
    PLATFORM_RISCV_ISA=rv64imafdc_zicsr_zifencei \
    PLATFORM_ADDITIONAL_CFLAGS='-std=gnu17 -DPLATFORM_HART_COUNT=${OPENSBI_NCPUS} ${BP_PREFIX_MAP}' \
    PLATFORM_ADDITIONAL_ASFLAGS='${BP_PREFIX_MAP}' \
"

do_compile:prepend:blackparrot() {
	python3 ${BP_LINUX_DIR}/gendts.py --ncpus=${OPENSBI_NCPUS} --mem-size=${MEM_SIZE} > ${B}/blackparrot.dts
	dtc -O dtb -o ${B}/blackparrot.dtb ${B}/blackparrot.dts
}
# OpenSBI's make doesn't notice changed flags, so start afresh. Only this
# machine has a build directory apart from the source.
do_compile[cleandirs] += "${@d.getVar('EXTERNALSRC_BUILD') or ''}"
do_compile[file-checksums] += "${@d.getVar('BP_LINUX_DIR') + '/gendts.py:True' if d.getVar('BP_LINUX_DIR') else ''}"

# The BlackParrot platform only builds fw_payload
do_deploy:blackparrot() {
	install -m 755 ${D}/share/opensbi/*/${RISCV_SBI_PLAT}/firmware/fw_payload.* ${DEPLOYDIR}/
}
