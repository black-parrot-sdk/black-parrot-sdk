## black-parrot-sdk: builds the BlackParrot host tools (simulators and RISC-V
## toolchains) and RISC-V programs (tests, benchmarks, Linux).
##
## Each component builds from a submodule, or (linux, zephyr, yocto) from a
## directory of this repo and the upstream submodules in it. A build is stamped
## with its submodule SHAs and hashes of their patches
## (patches/<submodule>/**/*.patch) and of its files in this repo, so bumping a
## submodule or editing a patch or a file rebuilds it. Patches are applied in
## place, in the submodule checkouts (see `prepare` below).

# Apple's /usr/bin/make is GNU make 3.81; Homebrew's make installs as gmake
ifeq ($(filter 4.% 5.%,$(MAKE_VERSION)),)
$(error GNU make 4 or newer is required (this is $(MAKE_VERSION)); on macOS, run gmake)
endif

SHELL         := /bin/bash
.SHELLFLAGS   := -eo pipefail -c
.DEFAULT_GOAL := help

TOP := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))

##########################################################
## Platform: the system the RISC-V programs are built for
##########################################################

# dromajo_cosim, zynqparrot or vcu128
PLATFORM ?= dromajo_cosim

ifeq ($(PLATFORM),dromajo_cosim)
PLATFORM_DRAM_BASE  ?= 0x80000000
PLATFORM_STACK_SIZE ?= 24K
PLATFORM_HEAP_SIZE  ?= 128K
PLATFORM_BOOT_HART  ?= 0
PLATFORM_NCPUS      ?= 1
endif
ifeq ($(PLATFORM),zynqparrot)
PLATFORM_DRAM_BASE  ?= 0x80000000
PLATFORM_STACK_SIZE ?= 0x00040000
PLATFORM_HEAP_SIZE  ?= 0x00400000
PLATFORM_BOOT_HART  ?= 0x0
PLATFORM_NCPUS      ?= 1
endif
ifeq ($(PLATFORM),vcu128)
PLATFORM_DRAM_BASE  ?= 0x80000000
PLATFORM_STACK_SIZE ?= 0x01000000
PLATFORM_HEAP_SIZE  ?= 0x10000000
PLATFORM_BOOT_HART  ?= 0x0
PLATFORM_NCPUS      ?= 1
endif

ifeq ($(PLATFORM_DRAM_BASE),)
$(error PLATFORM "$(PLATFORM)" is not one of: dromajo_cosim zynqparrot vcu128)
endif

PLATFORM_MARCH  ?= rv64gc
PLATFORM_MABI   ?= lp64d
PLATFORM_TRIPLE ?= riscv64-unknown-elf

##########################################################
## Directories
##########################################################

export BP_DIR         ?= $(TOP)
export BP_WORK_DIR    ?= $(BP_DIR)/work
export BP_INSTALL_DIR ?= $(BP_DIR)/install
export BP_RISCV_DIR   ?= $(BP_DIR)/riscv

BP_PATCH_DIR   := $(BP_DIR)/patches
BP_BIN_DIR     := $(BP_INSTALL_DIR)/bin
BP_LIB_DIR     := $(BP_INSTALL_DIR)/lib
BP_INCLUDE_DIR := $(BP_INSTALL_DIR)/include
# Build stamps: tools under the install, programs under riscv/
BP_TOUCH_DIR       := $(BP_INSTALL_DIR)/touchfiles
BP_RISCV_TOUCH_DIR := $(BP_RISCV_DIR)/touchfiles

export PATH := $(BP_BIN_DIR):$(PATH)

PYTHON     ?= $(if $(shell command -v python3),python3,python)
SHA1       := $(if $(shell command -v sha1sum),sha1sum,shasum)

ifeq ($(shell uname -s),Darwin)
# Linker flags for release builds (Apple's linker has its own spelling)
LINK_STRIP ?= -Wl,-dead_strip

# macOS: dependencies come from docker/Brewfile. The GNU toolchain's build
# needs GNU sed, and libgloss-dramfs and libperch install with GNU install
# (coreutils). GCC builds its own GMP, MPFR, MPC and isl (riscv-gnu-toolchain
# downloads them when the host has none on its default paths). glibc can't
# build on macOS's case-insensitive file system, so gnulinux is Linux-only.
# The zlib bundled with binutils doesn't compile against the newer macOS SDKs'
# stdio.h, so binutils uses the system's (GCC already does by default).
BINUTILS_HOST_FLAGS := --with-system-zlib
HOMEBREW_PREFIX ?= $(shell brew --prefix 2>/dev/null)
ifneq ($(HOMEBREW_PREFIX),)
brew_opt := $(HOMEBREW_PREFIX)/opt
export PATH := $(brew_opt)/coreutils/libexec/gnubin:$(brew_opt)/gnu-sed/libexec/gnubin:$(brew_opt)/bison/bin:$(brew_opt)/flex/bin:$(PATH)
endif
else
LINK_STRIP ?= -s -Wl,--gc-sections
endif

##########################################################
## Components
##########################################################

TOOLS := dromajo spike gnudramfs gnulinux libgloss libperch
PROGS := bedrock bootrom lwip wolfssllib bp-demos bp-tests riscv-tests beebs coremark \
	spec2000 spec2006 spec2017 riscv-arch riscv-dv linux yocto zephyr wolfssl

# directory each component builds from: a submodule, unless subs.<component>
# below lists the submodules
dir.dromajo     := dromajo
dir.spike       := riscv-isa-sim
dir.gnudramfs   := riscv-gnu-toolchain
dir.gnulinux    := riscv-gnu-toolchain
dir.libgloss    := libgloss-dramfs
dir.libperch    := libperch
dir.bedrock     := bedrock
dir.bootrom     := bootrom
dir.lwip        := lwip
dir.wolfssllib  := wolfssl
dir.bp-demos    := bp-demos
dir.bp-tests    := bp-tests
dir.riscv-tests := riscv-tests
dir.beebs       := beebs
dir.coremark    := coremark
dir.spec2000    := spec2000
dir.spec2006    := spec2006
dir.spec2017    := spec2017
dir.riscv-arch  := riscv-arch-test
dir.riscv-dv    := riscv-dv
dir.linux       := linux
dir.yocto       := yocto
dir.zephyr      := zephyr
dir.wolfssl     := wolfssl

# components whose directory is part of this repo: the upstream submodules they
# build, and any files they use from outside that directory
subs.linux  := linux/buildroot linux/opensbi
subs.zephyr := zephyr/zephyr
subs.yocto  := yocto/bitbake yocto/openembedded-core linux/opensbi
uses.yocto  := linux/gendts.py
subs = $(or $(subs.$(1)),$(dir.$(1)))

# components built first
deps.bootrom := bedrock

# nested submodules not checked out (riscv-gnu-toolchain checks out the ones
# a build needs itself)
skip.riscv-gnu-toolchain := dejagnu newlib pk qemu musl spike llvm uclibc-ng

# patches for a submodule (nested directories hold patches for nested
# submodules), and the directories they apply in
sub_patches = $(sort $(shell find $(BP_PATCH_DIR)/$(1) -name '*.patch' 2>/dev/null))
patch_dirs  = $(sort $(patsubst $(BP_PATCH_DIR)/%/,%,$(dir $(call sub_patches,$(1)))))

# submodule key: <submodule sha in the index>[-<patch hash>]
sha     = $(shell git -C $(TOP) ls-files -s $(1) | cut -d' ' -f2)
sub_key = $(call sha,$(1))$(if $(call sub_patches,$(1)),-$(shell cat $(call sub_patches,$(1)) | $(SHA1) | cut -c1-12))
# hash of a component's files in this repo as they are now, committed or not
own_key = $(shell cd $(TOP) && git ls-files -co --exclude-standard -- $(dir.$(1)) $(uses.$(1)) \
	| while read -r f; do [ ! -f "$$f" ] || { echo "$$f"; cat "$$f"; }; done | $(SHA1) | cut -c1-12)
# build stamp key: the submodule's key, or a hash of the component's files and
# one of its submodules' keys
key   = $(if $(subs.$(1)),$(call own_key,$(1))-$(shell echo $(foreach s,$(subs.$(1)),$(call sub_key,$(s))) | $(SHA1) | cut -c1-12),$(call sub_key,$(dir.$(1))))
stamp = $(if $(filter $(1),$(TOOLS)),$(BP_TOUCH_DIR),$(BP_RISCV_TOUCH_DIR))/$(1).build.$(call key,$(1))

src = $(TOP)/$(dir.$(1))
wrk = $(BP_WORK_DIR)/$(1)
out = $(BP_RISCV_DIR)/$(1)

##########################################################
## Top-level targets
##########################################################

.PHONY: help tools_lite tools tools_bsg prog_lite prog prog_bsg checkout clean

help: ## lists targets
	@grep -hE '^[^#[:space:]].*:.*## ' $(MAKEFILE_LIST) \
		| sed -E 's/^\$$\(addprefix ([a-z]+)\.,[^:]*\): [a-z]+\.%/\1.%/; s/^sim\.%/sim.<suite>/; s/^bump\.%/bump.<submodule>/; s/^([a-z]+)\.%/\1.<component>/' \
		| awk 'BEGIN {FS = ":.*## "}; {printf "  \033[36m%-22s\033[0m %s\n", $$1, $$2}'

# Components build one at a time: several build in their submodule
# checkouts, and each build runs its own steps in parallel under -j
tools_lite: ## builds the minimal tools (dromajo, gnudramfs)
	$(MAKE) build.dromajo
	$(MAKE) build.gnudramfs

tools: ## builds the standard tools (tools_lite, spike, gnulinux)
tools: tools_lite
	$(MAKE) build.spike
	$(MAKE) build.gnulinux

tools_bsg: ## builds the tools for BSG users (same as tools)
tools_bsg: tools

prog_lite: ## builds the minimal programs
	$(MAKE) -j1 build.bootrom
	$(MAKE) -j1 build.bp-demos
	$(MAKE) -j1 build.bp-tests
	$(MAKE) -j1 build.riscv-tests

prog: ## builds the standard programs (prog_lite, coremark, beebs)
prog: prog_lite
	$(MAKE) -j1 build.coremark
	$(MAKE) -j1 build.beebs

prog_bsg: ## builds the programs for BSG users (prog, riscv-dv, riscv-arch, SPEC, Linux)
prog_bsg: prog
	@# Builds its own Verilator (slow)
	$(MAKE) -j1 build.riscv-dv
	$(MAKE) -j1 build.riscv-arch
	@# Need access to SPEC
	$(MAKE) -j1 build.spec2000
	$(MAKE) -j1 build.spec2006
	$(MAKE) -j1 build.spec2017
	$(MAKE) -j1 build.linux

# Patched submodules are left alone here: build.<component> brings them to
# their pinned commit and patches
checkout: ## checks out every submodule (building also checks out what it needs)
	mkdir -p $(BP_WORK_DIR) $(BP_INSTALL_DIR) $(BP_RISCV_DIR)
	cd $(TOP) && git submodule -q init && git submodule -q sync && \
	for d in $$(git config -f .gitmodules --get-regexp '\.path$$' | cut -d' ' -f2); do \
		if [ -e $$d/.git ] && [ -f "$$(git -C $$d rev-parse --absolute-git-dir)/bp-sdk-patched" ]; then \
			echo "$$d: patched in place, updated when built"; \
		else \
			git submodule update -- $$d; \
		fi; \
	done

clean: ## removes the work directory (keeps installed tools and programs)
	rm -rf $(BP_WORK_DIR)

##########################################################
## Per-component targets
##########################################################

.PHONY: $(foreach c,$(TOOLS) $(PROGS),checkout.$(c) build.$(c) rebuild.$(c) clean.$(c) reset.$(c))

$(addprefix checkout.,$(TOOLS) $(PROGS)): checkout.%: ## checks out and patches a component's submodules
	$(call prepare,$*)

$(addprefix build.,$(TOOLS) $(PROGS)): build.%: ## builds a component if its submodules, patches or files changed
	$(foreach d,$(deps.$*),$(MAKE) build.$(d);)
	@$(MAKE) $(call stamp,$*)

$(addprefix rebuild.,$(TOOLS) $(PROGS)): rebuild.%: ## forces a rebuild of a component
	@$(MAKE) clean.$*
	@$(MAKE) build.$*

$(addprefix clean.,$(TOOLS) $(PROGS)): clean.%: ## removes a component's work directory and build stamp
	rm -rf $(call wrk,$*) $(BP_TOUCH_DIR)/$*.build.* $(BP_RISCV_TOUCH_DIR)/$*.build.*

$(addprefix reset.,$(TOOLS) $(PROGS)): reset.%: ## discards the patches (and any other edits) in a component's patched files
	cd $(TOP); $(foreach s,$(call subs,$*),$(call reset_patched,$(s)); \
	[ ! -e $(s)/.git ] || rm -f "$$(git -C $(s) rev-parse --absolute-git-dir)/bp-sdk-patched";)

$(BP_TOUCH_DIR)/% $(BP_RISCV_TOUCH_DIR)/%:
	$(eval c := $(firstword $(subst .build., ,$*)))
	$(call prepare,$(c))
	rm -rf $(call wrk,$(c)) $(@D)/$(c).build.*
	mkdir -p $(call wrk,$(c)) $(@D)
	$(MAKE) _build.$(c)
	touch $@

APPLY_FLAGS := --ignore-whitespace --ignore-space-change

# Shell, run from $(TOP): resets a submodule's patched directories to their
# HEAD and removes the files its patches created
define reset_patched
	for f in $(call sub_patches,$(1)); do r=$${f#$(BP_PATCH_DIR)/}; p=$${r%/*}; \
		[ ! -e $$p/.git ] || git -C $$p apply --summary $$f | sed -n 's/^ create mode [0-7]* //p' \
			| while read -r n; do rm -f "$$p/$$n"; done; \
	done; \
	for p in $(call patch_dirs,$(1)); do [ ! -e $$p/.git ] || git -C $$p reset -q --hard; done
endef

# Prepares each of a component's submodules
define prepare
$(foreach s,$(call subs,$(1)),$(call prepare_sub,$(s),$(1))
)
endef

# Brings submodule $(1) (of component $(2)) to the commit pinned in the index,
# with its nested submodules (minus skip.<submodule>) and its patches applied
# in place.
#
# The patches leave the checkout modified, so after patching the key and a
# hash of the modified tracked files (their git tree ids, which unlike diff
# text don't depend on git config) are recorded in the submodule's git dir
# (bp-sdk-patched). When the key changes (a bump or a patch edit), the
# patched directories are reset only if their modifications are still the
# recorded ones (or, with no record, e.g. in a checkout patched by the
# previous Makefile, exactly the current patches plus the `configure` it
# regenerated with autoconf). Otherwise the checkout has edits this Makefile
# didn't make, and it stops rather than discard them.
define prepare_sub
	@cd $(TOP); d=$(1); key=$(call sub_key,$(1)); \
	pdirs="$(call patch_dirs,$(1))"; patches="$(call sub_patches,$(1))"; \
	skip=" $(skip.$(1)) "; \
	mods() { for p in $$pdirs; do \
			[ -e $$p/.git ] || continue; idx=$$(mktemp); \
			GIT_INDEX_FILE=$$idx git -C $$p read-tree HEAD; GIT_INDEX_FILE=$$idx git -C $$p add -u; \
			GIT_INDEX_FILE=$$idx git -C $$p write-tree; rm -f $$idx; \
		done | $(SHA1) | cut -c1-40; }; \
	dirty() { for p in $$pdirs; do [ ! -e $$p/.git ] || git -C $$p diff --quiet --ignore-submodules=all HEAD || return 0; done; return 1; }; \
	is_patched() { \
		for p in $$pdirs; do \
			[ -e $$p/.git ] || continue; idx=$$(mktemp); \
			GIT_INDEX_FILE=$$idx git -C $$p read-tree HEAD; \
			for f in $$patches; do r=$${f#$(BP_PATCH_DIR)/}; [ "$${r%/*}" = $$p ] || continue; \
				GIT_INDEX_FILE=$$idx git -C $$p apply --cached $(APPLY_FLAGS) $$f 2>/dev/null || { rm -f $$idx; return 1; }; \
			done; \
			GIT_INDEX_FILE=$$idx git -C $$p diff --quiet --ignore-submodules=all -- . ':(exclude)configure' \
				|| { rm -f $$idx; return 1; }; \
			rm -f $$idx; \
		done; }; \
	rec=; [ ! -e $$d/.git ] || rec=$$(git -C $$d rev-parse --absolute-git-dir)/bp-sdk-patched; \
	if [ -n "$$pdirs" ] && [ -f "$$rec" ] && [ "$$(cat $$rec)" = "$$key $$(mods)" ]; then \
		echo "$$d: at $$key"; exit 0; \
	fi; \
	if dirty; then \
		if { [ -f "$$rec" ] && [ "$$(cut -d' ' -f2 $$rec)" = "$$(mods)" ]; } || { [ ! -f "$$rec" ] && is_patched; }; then \
			echo "$$d: resetting patched files"; \
			$(call reset_patched,$(1)); \
		else \
			echo "error: $$d has edits this Makefile didn't make, in: $$pdirs"; \
			echo "  Commit or stash them, or run 'make reset.$(2)' to discard them."; \
			exit 1; \
		fi; \
	fi; \
	for try in 1 2 3; do \
		git submodule update --init -- $$d && break; \
		[ $$try != 3 ] || exit 1; echo "retrying $$d"; sleep 30; \
	done; \
	if [ -f $$d/.gitmodules ]; then \
		for s in $$(git -C $$d config -f .gitmodules --get-regexp '\.path$$' | cut -d' ' -f2); do \
			case $$skip in *" $$s "*) continue ;; esac; \
			for try in 1 2 3; do \
				git -C $$d submodule update --init --recursive --depth 1 -- $$s && break; \
				[ $$try != 3 ] || exit 1; echo "retrying $$d/$$s"; sleep 30; \
			done; \
		done; \
	fi; \
	for f in $$patches; do r=$${f#$(BP_PATCH_DIR)/}; \
		echo "applying $$r"; git -C $${r%/*} apply $(APPLY_FLAGS) $$f; \
	done; \
	[ -z "$$pdirs" ] || echo "$$key $$(mods)" > $$(git -C $$d rev-parse --absolute-git-dir)/bp-sdk-patched
endef

##########################################################
## Recipe helpers
##########################################################

# configure in the work dir: $(1) component, $(2) flags
define configure
	cd $(call wrk,$(1)) && LDFLAGS="$(LINK_STRIP) $(LDFLAGS)" \
		$(call src,$(1))/configure --prefix=$(BP_INSTALL_DIR) $(2)
endef

# copies the programs under $(2) (default: the submodule) to riscv/<component>
define install_progs
	mkdir -p $(call out,$(1))
	find $(or $(2),$(call src,$(1))) -name "*.riscv" -exec cp {} $(call out,$(1)) \;
endef

define strip_install
	find $(BP_INSTALL_DIR) -type f -exec sh -c 'for f; do \
		file "$$f" | grep -qE "ELF (.* )?(executable|shared)" && strip "$$f" 2>/dev/null; \
	done; true' sh {} +
endef

.PHONY: $(addprefix _build.,$(TOOLS) $(PROGS))

##########################################################
## Tools
##########################################################

_build.dromajo:
	cmake -B $(call wrk,dromajo) -S $(call src,dromajo) \
		-DCMAKE_INSTALL_PREFIX=$(BP_INSTALL_DIR) \
		-DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_EXE_LINKER_FLAGS="$(LINK_STRIP) $(LDFLAGS)"
	$(MAKE) -C $(call wrk,dromajo)
	mkdir -p $(BP_BIN_DIR) $(BP_LIB_DIR) $(BP_INCLUDE_DIR)
	cp $(call wrk,dromajo)/dromajo $(BP_BIN_DIR)
	cp $(call wrk,dromajo)/libdromajo_cosim.a $(BP_LIB_DIR)
	cp $(call src,dromajo)/include/* $(BP_INCLUDE_DIR)
	$(strip_install)

_build.spike:
	$(call configure,spike,--without-boost --without-boost-asio --without-boost-regex)
	$(MAKE) -C $(call wrk,spike) install
	$(strip_install)

DISABLE_MULTILIB ?=
ifeq ($(DISABLE_MULTILIB),)
GNU_CONFIGURE_FLAGS += --enable-multilib
GNU_CONFIGURE_FLAGS += --with-multilib-generator="rv64g-lp64d--;rv64gc-lp64d--"
else
GNU_CONFIGURE_FLAGS += --with-arch=rv64gc --with-abi=lp64d
endif
GNU_CONFIGURE_FLAGS += --disable-gdb --disable-qemu-system --with-sim=spike
GNU_CONFIGURE_FLAGS += --with-isa-spec=2.2 --with-cmodel=medany
GNU_CONFIGURE_FLAGS += --with-target-cflags="-O2 -mstrict-align -mcmodel=medany -falign-functions=8"
GNU_CONFIGURE_FLAGS += --with-target-cxxflags="-O2 -mstrict-align -mcmodel=medany -falign-functions=8"

_build.gnulinux _build.gnudramfs: export ENABLED_LANGUAGES := "c,c++,fortran"
_build.gnulinux _build.gnudramfs: export NEWLIB_TARGET_FLAGS := --enable-newlib-global-atexit
# binutils' gprofng profiler doesn't build against newer glibc, and nothing
# here uses it
_build.gnulinux _build.gnudramfs: export BINUTILS_TARGET_FLAGS_EXTRA := --disable-gprofng $(BINUTILS_HOST_FLAGS)

_build.gnulinux:
	$(call configure,gnulinux,$(GNU_CONFIGURE_FLAGS) --enable-linux)
	$(MAKE) -C $(call wrk,gnulinux) linux
	$(MAKE) -C $(call wrk,gnulinux) install
	$(strip_install)

# newlib with PanicRoom (libgloss-dramfs) and libperch
_build.gnudramfs:
	$(call configure,gnudramfs,$(GNU_CONFIGURE_FLAGS) --disable-linux)
	$(MAKE) -C $(call wrk,gnudramfs) newlib
	$(MAKE) -C $(call wrk,gnudramfs) install
	$(MAKE) build.libgloss
	$(MAKE) build.libperch
	$(strip_install)

_build.libgloss:
	cd $(call wrk,libgloss) && $(call src,libgloss)/configure \
		--prefix=$(BP_INSTALL_DIR)/$(PLATFORM_TRIPLE) --host=$(PLATFORM_TRIPLE)
	$(MAKE) -j1 -C $(call wrk,libgloss) all install

_build.libperch: export WITH_PREFIX     := $(BP_INSTALL_DIR)
_build.libperch: export WITH_TRIPLE     := $(PLATFORM_TRIPLE)
_build.libperch: export WITH_MARCH      := $(PLATFORM_MARCH)
_build.libperch: export WITH_MABI       := $(PLATFORM_MABI)
_build.libperch: export WITH_DRAM_BASE  := $(PLATFORM_DRAM_BASE)
_build.libperch: export WITH_STACK_SIZE := $(PLATFORM_STACK_SIZE)
_build.libperch: export WITH_HEAP_SIZE  := $(PLATFORM_HEAP_SIZE)
_build.libperch: export WITH_BOOT_HART  := $(PLATFORM_BOOT_HART)
# Builds in place, so clean first: perch.specs and the objects depend on the
# platform. The host's ar would do on Linux, but macOS's leaves out RISC-V objects.
_build.libperch:
	$(MAKE) -C $(call src,libperch) clean
	$(MAKE) -j1 -C $(call src,libperch) AR=$(PLATFORM_TRIPLE)-ar all install

##########################################################
## Programs
##
## `clean` and the build targets run as separate makes throughout: in one
## make under -j they run concurrently and clean deletes what the build makes
##########################################################

# BedRock microcode
_build.bedrock:
	$(MAKE) -C $(call src,bedrock) dirs
	$(MAKE) -C $(call src,bedrock) as
	$(MAKE) -C $(call src,bedrock) bins
	mkdir -p $(call out,bedrock)
	cp $(call src,bedrock)/roms/*.bin $(call src,bedrock)/roms/*.addr \
		$(call src,bedrock)/roms/*.mem $(call out,bedrock)

_build.bootrom: export CROSS_COMPILE    := riscv64-unknown-elf-
_build.bootrom: export WITH_MARCH       := $(PLATFORM_MARCH)
_build.bootrom: export WITH_MABI        := $(PLATFORM_MABI)
_build.bootrom: export BP_SDK_UCODE_DIR := $(BP_RISCV_DIR)/bedrock
_build.bootrom:
	$(MAKE) -C $(call src,bootrom) clean
	$(MAKE) -C $(call src,bootrom) all
	$(call install_progs,bootrom)

_build.lwip: export CROSS_COMPILE := riscv64-unknown-elf-
_build.lwip: export CC            := riscv64-unknown-elf-gcc
_build.lwip: export AR            := riscv64-unknown-elf-ar
_build.lwip: export RANLIB        := riscv64-unknown-elf-ranlib
_build.lwip:
	$(MAKE) -C $(call src,lwip) BP_RISCV_DIR=$(BP_RISCV_DIR) install

_build.wolfssllib: export CROSS_COMPILE := riscv64-unknown-elf-
_build.wolfssllib:
	$(MAKE) -C $(call src,wolfssllib) -f bp_makefile BP_RISCV_DIR=$(BP_RISCV_DIR) all

_build.wolfssl: export CROSS_COMPILE := $(PLATFORM_TRIPLE)-
_build.wolfssl:
	$(MAKE) -C $(call src,wolfssl) -f bp_makefile BP_RISCV_DIR=$(BP_RISCV_DIR) all
	$(MAKE) -C $(call src,wolfssl) -f bp_makefile BP_RISCV_DIR=$(BP_RISCV_DIR) build_wolfssl_test_benchmark
	$(call install_progs,wolfssl)

_build.bp-demos _build.bp-tests: export CROSS_COMPILE := $(PLATFORM_TRIPLE)-
_build.bp-demos _build.bp-tests: export WITH_MARCH    := $(PLATFORM_MARCH)
_build.bp-demos _build.bp-tests: export WITH_MABI     := $(PLATFORM_MABI)

_build.bp-demos:
	$(MAKE) -C $(call src,bp-demos) clean
	$(MAKE) -C $(call src,bp-demos) all
	$(call install_progs,bp-demos)

_build.bp-tests:
	$(MAKE) -C $(call src,bp-tests) clean
	$(MAKE) -C $(call src,bp-tests) all
	$(call install_progs,bp-tests)

_build.riscv-tests: export RISCV_PREFIX := $(PLATFORM_TRIPLE)-
_build.riscv-tests:
	cd $(call wrk,riscv-tests) && $(call src,riscv-tests)/configure
	$(MAKE) -C $(call wrk,riscv-tests) isa
	$(MAKE) -C $(call wrk,riscv-tests) benchmarks
	$(call install_progs,riscv-tests,$(call wrk,riscv-tests))

# VPATH finds the toolchain's libraries, a hack inspired by
# https://patchwork.ozlabs.org/project/buildroot/patch/1539902241-10211-1-git-send-email-sergio.prado@e-labworks.com/
# The benchmarks build in place, as extensionless executables under src/.
_build.beebs:
	cd $(call src,beebs) && ./configure --host=riscv64 --with-board=none \
		--with-chip=generic --with-gnu-ld --with-pic
	$(MAKE) -C $(call src,beebs) all VPATH=$(BP_INSTALL_DIR)/$(PLATFORM_TRIPLE)/lib/
	mkdir -p $(call out,beebs)
	find $(call src,beebs)/src -type f -executable -not -name '*.*' \
		-exec sh -c 'mv "$$1" $(call out,beebs)/$$(basename "$$1").riscv' sh {} \;

_build.coremark: export PORT_CC       := $(PLATFORM_TRIPLE)-gcc
_build.coremark: export PORT_LD_FLAGS :=
_build.coremark: export PORT_CFLAGS   :=
_build.coremark:
	$(MAKE) -C $(call src,coremark)/barebones -f core_portme.mak clean
	$(MAKE) -C $(call src,coremark)/barebones -f core_portme.mak coremark.riscv
	$(call install_progs,coremark,$(call src,coremark)/barebones)

_build.spec2000 _build.spec2006 _build.spec2017: export CROSS_COMPILE := $(PLATFORM_TRIPLE)-
_build.spec2000 _build.spec2006 _build.spec2017: _build.%:
	$(MAKE) -C $(call src,$*)
	$(call install_progs,$*)

# riscv-arch-test (ACT4) generates its tests, compiles them for BlackParrot's
# configuration (upstream's config/cores/blackparrot), runs each on the Sail
# reference model and compiles the expected results in: self-checking ELFs
# that end through the BlackParrot host's finish register. It needs Ruby and
# Bundler (UDB gems), uv and Sail, which the images (docker/Dockerfile.*) have.
ARCH_CONFIG  := $(call src,riscv-arch)/config/cores/blackparrot/blackparrot-rv64gcb
# Test groups that can't be built for BlackParrot: they don't assemble for its
# memory map (see their entry in riscv-arch-test's config/cores/blackparrot/ci.yaml).
# The groups that ci.yaml also skips because they fail on BlackParrot are built,
# so a fix shows up as a pass. After changing this, make rebuild.riscv-arch.
ARCH_EXCLUDE := Sv_ExceptionsSm_sv39_exceptions,Sv_ExceptionsZaamoSm_sv39_exceptions,Sv_ExceptionsZaamo_sv39_exceptions,Sv_ExceptionsZalrscSm_sv39_exceptions,Sv_ExceptionsZalrsc_sv39_exceptions,Sv_Exceptions_sv39_exceptions
# The Sail version riscv-arch-test pins in its own Dockerfile; the images'
# SAIL_VERSION must match it
ARCH_SAIL     = $(shell sed -n 's/^ARG SAIL_VERSION=//p' $(call src,riscv-arch)/Dockerfile)
_build.riscv-arch: export LC_ALL      := C.UTF-8
_build.riscv-arch: export LANG        := C.UTF-8
_build.riscv-arch: export BUNDLE_PATH := $(call wrk,riscv-arch)/bundle
_build.riscv-arch: export UV_PROJECT_ENVIRONMENT := $(call wrk,riscv-arch)/venv
# The image's Python, not .python-version's newer one, which some of the
# framework's packages have no wheels for yet
_build.riscv-arch: export UV_PYTHON   := $(PYTHON)
_build.riscv-arch:
	@v=$$(sail_riscv_sim --version 2>/dev/null || true); [ -n "$(ARCH_SAIL)" ] && [ "$$v" = "$(ARCH_SAIL)" ] || \
		{ echo "riscv-arch needs Sail $(ARCH_SAIL) (sail_riscv_sim) on PATH, found: $${v:-none}." \
		"Update SAIL_VERSION in docker/Dockerfile.* to match riscv-arch-test's Dockerfile."; exit 1; }
	$(MAKE) -C $(call src,riscv-arch) MISE= CLEAN_INTERMEDIATES=True \
		CONFIG_FILES=$(ARCH_CONFIG)/test_config.yaml WORKDIR=$(call wrk,riscv-arch)/work \
		EXCLUDE_EXTENSIONS=$(ARCH_EXCLUDE)
	mkdir -p $(call out,riscv-arch)
	find $(call wrk,riscv-arch)/work/$(notdir $(ARCH_CONFIG))/elfs -name '*.elf' \
		-exec sh -c 'cp "$$1" $(call out,riscv-arch)/$$(basename "$$1" .elf).riscv' sh {} \;

# riscv-dv's generator is a UVM testbench, compiled with Verilator. It needs
# Verilator features that only riscv-dv's Verilator branch has, so build the
# Verilator and UVM that riscv-dv's own CI uses: their repos and commits are
# read from its workflows, so they move with riscv-dv bumps.
riscv_dv_wf   = $(call src,riscv-dv)/.github/workflows/$(1)
riscv_dv_pin  = $(shell sed -n 's/^ *$(2): *//p' $(call riscv_dv_wf,$(1)) | head -n1)
riscv_dv_repo = $(shell grep -o 'git clone https://github.com/[^ ]*$(2)' $(call riscv_dv_wf,$(1)) | head -n1 | cut -d' ' -f3)
_build.riscv-dv: export UVM_HOME       := $(call wrk,riscv-dv)/uvm
_build.riscv-dv: export PYTHON         := $(PYTHON)
_build.riscv-dv: export RISCV_GCC      := $(PLATFORM_TRIPLE)-gcc
_build.riscv-dv: export RISCV_OBJCOPY  := $(PLATFORM_TRIPLE)-objcopy
_build.riscv-dv: export RISCV_GCC_OPTS := -march=rv64imafdc -mabi=lp64d -specs=dramfs.specs -specs=perch.specs
_build.riscv-dv:
	$(eval w := $(call wrk,riscv-dv))
	$(eval VL_REPO := $(call riscv_dv_repo,build-verilator.yml,verilator))
	$(eval VL_REV := $(call riscv_dv_pin,build-verilator.yml,TOOL_VERSION))
	$(eval UVM_REPO := $(call riscv_dv_repo,run-tests.yml,uvm-verilator))
	$(eval UVM_REV := $(call riscv_dv_pin,run-tests.yml,UVM_VERSION))
	@echo "riscv-dv generator: Verilator $(VL_REPO)@$(VL_REV), UVM $(UVM_REPO)@$(UVM_REV)"
	@test -n "$(VL_REPO)" -a -n "$(VL_REV)" -a -n "$(UVM_REPO)" -a -n "$(UVM_REV)"
	git clone -q --filter=blob:none $(VL_REPO) $(w)/verilator-src
	git -C $(w)/verilator-src checkout -q $(VL_REV)
	cd $(w)/verilator-src && autoconf && ./configure -q --prefix=$(w)/verilator
	$(MAKE) -C $(w)/verilator-src -s
	$(MAKE) -C $(w)/verilator-src -s install
	git clone -q --filter=blob:none $(UVM_REPO) $(w)/uvm
	git -C $(w)/uvm checkout -q $(UVM_REV)
	PATH=$(w)/verilator/bin:$$PATH $(MAKE) -C $(call src,riscv-dv)
	$(call install_progs,riscv-dv)

# Linux for 1, 2, 4 and 32 cores, which by default shuts down right after booting
# (linux/README.md has the options)
_build.linux:
	$(foreach n,1 2 4 32,$(MAKE) -C $(call src,linux) OPENSBI_NCPUS=$(n) linux-$(n).riscv;)
	mkdir -p $(call out,linux)
	cp $(foreach n,1 2 4 32,$(call src,linux)/linux-$(n).riscv) $(call out,linux)

_build.zephyr _build.yocto: _build.%:
	$(MAKE) -C $(call src,$*) install

##########################################################
## Program utilities
##########################################################

%.riscv:
	find $(BP_RISCV_DIR) -name $(@F) -exec cp {} $@ \;

%.dromajo.trace: %.riscv
	dromajo --trace 0 $< &> $@

%.spike.trace: %.riscv
	spike -l --log-commits $< &> $@

%.dump: %.riscv
	$(PLATFORM_TRIPLE)-objdump -DS --visualize-jumps $< > $@

# CI targets: smoke.<tool>, sim.<suite>, bump.<submodule>, versions, canary
include $(TOP)/ci/ci.mk
