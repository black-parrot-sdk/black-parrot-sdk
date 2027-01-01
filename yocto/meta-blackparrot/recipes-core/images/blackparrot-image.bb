SUMMARY = "Small root file system for BlackParrot, carried in the kernel image"

require recipes-core/images/core-image-minimal.bb

IMAGE_FSTYPES = "${INITRAMFS_FSTYPES}"
IMAGE_NAME_SUFFIX = ""
# It goes into the kernel, so it can't hold it
PACKAGE_EXCLUDE = "kernel-image-*"

ROOTFS_POSTPROCESS_COMMAND += "bp_init"
bp_init() {
	install -m 0755 ${THISDIR}/files/init.sh ${IMAGE_ROOTFS}/init
}
do_rootfs[file-checksums] += "${THISDIR}/files/init.sh:True"

# Runs a script at the end of the boot (by default, one that powers off, which
# ends the simulation). Set it to "" for a login prompt.
BP_WITH_SHELL ?= "${THISDIR}/files/poweroff.sh"
ROOTFS_POSTPROCESS_COMMAND += "${@'bp_with_shell' if d.getVar('BP_WITH_SHELL') else ''}"
bp_with_shell() {
	install -d ${IMAGE_ROOTFS}${sysconfdir}/init.d ${IMAGE_ROOTFS}${sysconfdir}/rc5.d
	install -m 0755 ${BP_WITH_SHELL} ${IMAGE_ROOTFS}${sysconfdir}/init.d/bp-with-shell
	ln -sf ../init.d/bp-with-shell ${IMAGE_ROOTFS}${sysconfdir}/rc5.d/S99bp-with-shell
}
do_rootfs[file-checksums] += "${@d.getVar('BP_WITH_SHELL') + ':True' if d.getVar('BP_WITH_SHELL') else ''}"
