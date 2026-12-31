## Builds a Yocto Linux image for BlackParrot, on a Linux host. See README.md.
## It builds the same from here and with `make build.yocto` in the SDK's top
## directory, which sets these:

SHELL  := /bin/bash

BP_DIR       ?= $(abspath $(CURDIR)/..)
BP_RISCV_DIR ?= $(BP_DIR)/riscv
wrkdir       := $(if $(BP_WORK_DIR),$(BP_WORK_DIR)/yocto,$(CURDIR)/work)

# Downloads and built packages, kept when the work directory is cleaned: a
# rebuild from them takes minutes rather than hours
CACHE_DIR     ?= $(CURDIR)/cache
export DL_DIR     ?= $(CACHE_DIR)/downloads
export SSTATE_DIR ?= $(CACHE_DIR)/sstate

# Harts, memory in MiB, and the script run at the end of the boot (see README.md)
export OPENSBI_NCPUS ?= 1
export MEM_SIZE      ?= 256
export BP_WITH_SHELL ?= $(CURDIR)/meta-blackparrot/recipes-core/images/files/poweroff.sh

export BP_LINUX_DIR                 := $(BP_DIR)/linux
export BB_ENV_PASSTHROUGH_ADDITIONS := DL_DIR SSTATE_DIR OPENSBI_NCPUS MEM_SIZE BP_WITH_SHELL BP_LINUX_DIR
export TEMPLATECONF                 := $(CURDIR)/meta-blackparrot/conf/templates/default

builddir := $(wrkdir)/build
# Sets up $(builddir) the first time, and runs a command in it
oe_env    = mkdir -p $(wrkdir) && source openembedded-core/oe-init-build-env $(builddir) > /dev/null

all: yocto.riscv

# Has the SDK's Makefile check out the upstream sources (and patch OpenSBI) the
# first time. After that they're left alone, so they can be edited.
prepared = $(and $(wildcard $(1)/.git),$(wildcard $(shell git -C $(1) rev-parse --absolute-git-dir)/bp-sdk-patched))
sources:
ifeq ($(and $(wildcard bitbake/.git),$(wildcard openembedded-core/.git),$(call prepared,$(BP_LINUX_DIR)/opensbi)),)
	$(MAKE) -C $(BP_DIR) checkout.yocto
endif

# BitBake works out what to rebuild
yocto.riscv: sources
	$(oe_env) && bitbake opensbi
	cp $(builddir)/tmp/deploy/images/blackparrot/fw_payload.elf $@

install: all ## copies the program to the SDK's riscv/yocto
	mkdir -p $(BP_RISCV_DIR)/yocto
	cp yocto.riscv $(BP_RISCV_DIR)/yocto

shell: sources ## opens a shell to run bitbake in
	$(oe_env) && exec bash -i

clean:
	rm -rf $(wrkdir) yocto.riscv

clean_cache:
	rm -rf $(CACHE_DIR)

.PHONY: all install sources yocto.riscv shell clean clean_cache
