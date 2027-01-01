## Builds Linux for BlackParrot: a kernel and BusyBox root file system from
## Buildroot, in an OpenSBI image. See README.md. It builds the same from here
## and with `make build.linux` in the SDK's top directory, which sets these:

BP_DIR         ?= $(abspath $(CURDIR)/..)
BP_INSTALL_DIR ?= $(BP_DIR)/install
wrkdir         := $(if $(BP_WORK_DIR),$(BP_WORK_DIR)/linux,$(CURDIR)/work)

export LINUX_TARGET  ?= riscv64-unknown-linux-gnu
export CROSS_COMPILE ?= $(LINUX_TARGET)-
# the toolchain, for cfg/buildroot_defconfig
export RISCV         ?= $(BP_INSTALL_DIR)
export PATH          := $(BP_INSTALL_DIR)/bin:$(PATH)
# CMake 4 rejects cmake_minimum_required < 3.5, which some Buildroot host
# packages (hiredis) still declare
export CMAKE_POLICY_VERSION_MINIMUM := 3.5

PYTHON ?= python3
DTC    ?= dtc

SCRIPT_DIR    ?= $(CURDIR)/scripts
OPENSBI_NCPUS ?= 1
# memory size in MiB
MEM_SIZE      ?= 64
GENDTS_PY     ?= $(CURDIR)/gendts.py
WITH_SHELL    ?= $(SCRIPT_DIR)/test_shutdown.sh

opensbi_srcdir   := $(CURDIR)/opensbi
buildroot_srcdir := $(CURDIR)/buildroot

buildroot_wrkdir        := $(wrkdir)/buildroot
# the root file system overlay, for cfg/buildroot_defconfig
export buildroot_sysroot := $(wrkdir)/sysroot
buildroot_cfg           := $(buildroot_wrkdir)/.config
buildroot_defconfig     := $(CURDIR)/cfg/buildroot_defconfig

vmlinux          := $(buildroot_wrkdir)/images/vmlinux
vmlinux_stripped := $(buildroot_wrkdir)/images/vmlinux-stripped
vmlinux_binary   := $(buildroot_wrkdir)/images/vmlinux.bin

opensbi_wrkdir   := $(wrkdir)/opensbi-$(OPENSBI_NCPUS)
fw_payload       := $(opensbi_wrkdir)/platform/generic/blackparrot/firmware/fw_payload.elf
bp_dts           := $(opensbi_wrkdir)/platform/generic/blackparrot/blackparrot.dts
bp_dtb           := $(opensbi_wrkdir)/platform/generic/blackparrot/blackparrot.dtb

all: linux.riscv

# Has the SDK's Makefile check out and patch the upstream sources the first
# time. After that they're left alone, so they can be edited.
prepared = $(and $(wildcard $(1)/.git),$(wildcard $(shell git -C $(1) rev-parse --absolute-git-dir)/bp-sdk-patched))
sources:
ifeq ($(and $(call prepared,$(buildroot_srcdir)),$(call prepared,$(opensbi_srcdir))),)
	$(MAKE) -C $(BP_DIR) checkout.linux
endif

$(buildroot_cfg): $(buildroot_defconfig) | sources
	mkdir -p $(dir $@)
	$(MAKE) -C $(buildroot_srcdir) O=$(buildroot_wrkdir) defconfig BR2_DEFCONFIG=$(buildroot_defconfig)

# Only made when missing, so it keeps the files added to it
$(buildroot_sysroot):
	mkdir -p $(@D)
	cp -r $(CURDIR)/rootfs $(buildroot_sysroot)
	cp $(SCRIPT_DIR)/test_info.sh $(buildroot_sysroot)/etc/init.d/S100test_info.sh
ifneq ($(WITH_SHELL),)
	cp $(WITH_SHELL) $(buildroot_sysroot)/etc/init.d/S200$(notdir $(WITH_SHELL))
endif

$(vmlinux): $(buildroot_cfg) $(buildroot_sysroot)
	$(MAKE) -C $(buildroot_srcdir) RISCV=$(RISCV) PATH=$(PATH) O=$(buildroot_wrkdir)

$(vmlinux_stripped): $(vmlinux)
	$(LINUX_TARGET)-strip -o $@ $<

$(vmlinux_binary): $(vmlinux_stripped)
	$(LINUX_TARGET)-objcopy -O binary $< $@

$(bp_dts):
	mkdir -p $(@D)
	$(PYTHON) $(GENDTS_PY) --ncpus=$(OPENSBI_NCPUS) --mem-size=$(MEM_SIZE) > $(bp_dts)

$(bp_dtb): $(bp_dts)
	mkdir -p $(@D)
	$(DTC) -O dtb -o $(bp_dtb) $<

$(fw_payload): $(vmlinux_binary) $(bp_dtb) | sources
	$(MAKE) -C $(opensbi_srcdir) O=$(opensbi_wrkdir) \
		PLATFORM=generic/blackparrot \
		PLATFORM_FDT_PATH=$(bp_dtb) \
		PLATFORM_ADDITIONAL_CFLAGS="-std=gnu17 -DPLATFORM_HART_COUNT=$(OPENSBI_NCPUS)" \
		FW_PAYLOAD=y \
		PAYLOAD_PATH=$(vmlinux_binary)

linux-$(OPENSBI_NCPUS).riscv: $(fw_payload)
	cp $< $@
linux.riscv: linux-$(OPENSBI_NCPUS).riscv
	cp $< $@

buildroot: $(buildroot_cfg)
sysroot: $(buildroot_sysroot)
vmlinux: $(vmlinux_stripped)
opensbi: $(fw_payload)

clean: clean_buildroot
	rm -rf linux.riscv
	rm -rf linux-*.riscv

clean_opensbi:
	rm -rf $(wrkdir)/opensbi-*

clean_vmlinux: clean_opensbi
	rm -rf $(buildroot_wrkdir)/build/linux-[0-9]* $(buildroot_wrkdir)/images

clean_sysroot: clean_vmlinux
	rm -rf $(buildroot_sysroot)

clean_buildroot:
	rm -rf $(wrkdir)

.PHONY: all sources buildroot sysroot vmlinux opensbi clean clean_opensbi clean_vmlinux clean_sysroot clean_buildroot
