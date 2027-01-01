FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

COMPATIBLE_MACHINE:blackparrot = "^blackparrot$"

# Start from the kernel configuration for QEMU's RISC-V machine
KMACHINE:blackparrot = "qemuriscv64"
KERNEL_EXTRA_FEATURES:blackparrot = ""
SRC_URI:append:blackparrot = " file://blackparrot.cfg"
