## CI targets, included by the top-level Makefile (run them from the repo root):
## a smoke test for each tool, sim.<suite> to run a suite of built programs on
## Dromajo or Spike, the submodule bump and version targets, and the
## BlackParrot canary.

SMOKE_DIR := $(BP_WORK_DIR)/smoke
CI_DIR    := $(TOP)/ci

##########################################################
## Tool smoke tests. CI runs each one right after building the tool; the
## programs below (sim.<suite>) exercise the tools much further.
##########################################################

SMOKE_TOOLS := dromajo spike gnudramfs gnulinux

.PHONY: $(addprefix smoke.,$(SMOKE_TOOLS))

# The help text is captured first: dromajo --help exits 1, and under the
# Makefile's pipefail a pipe into grep -q would fail on that (or on SIGPIPE)
smoke.dromajo: ## checks that dromajo runs
	help=$$($(BP_BIN_DIR)/dromajo --help 2>&1 || true); grep -qi usage <<< "$$help"

smoke.spike: ## checks that spike runs
	help=$$($(BP_BIN_DIR)/spike --help 2>&1 || true); grep -qi usage <<< "$$help"

# Compile and link against newlib, PanicRoom (libgloss-dramfs) and libperch
# (perch.c is the one that needs libperch's functions)
smoke.gnudramfs: ## compiles and links bare-metal programs
	mkdir -p $(SMOKE_DIR)
	for p in hello perch; do \
		$(BP_BIN_DIR)/$(PLATFORM_TRIPLE)-gcc -march=$(PLATFORM_MARCH) -mabi=$(PLATFORM_MABI) \
			--specs=dramfs.specs --specs=perch.specs -o $(SMOKE_DIR)/$$p-elf.riscv $(CI_DIR)/$$p.c; \
		$(BP_BIN_DIR)/$(PLATFORM_TRIPLE)-readelf -h $(SMOKE_DIR)/$$p-elf.riscv | grep -q RISC-V; \
	done

smoke.gnulinux: ## compiles and links a static Linux program
	mkdir -p $(SMOKE_DIR)
	$(BP_BIN_DIR)/riscv64-unknown-linux-gnu-gcc -static -o $(SMOKE_DIR)/hello-linux.riscv $(CI_DIR)/hello.c
	$(BP_BIN_DIR)/riscv64-unknown-linux-gnu-readelf -h $(SMOKE_DIR)/hello-linux.riscv | grep -q RISC-V

##########################################################
## Program suites: sim.<suite> runs every program in ci/<suite>.list on
## SIM (dromajo or spike) and checks that each one passes.
##########################################################

SIM_SUITES := $(patsubst $(CI_DIR)/%.list,%,$(wildcard $(CI_DIR)/*.list))
SIM ?= dromajo

.PHONY: $(addprefix sim.,$(SIM_SUITES))

$(addprefix sim.,$(SIM_SUITES)): sim.%: ## runs the programs in ci/<suite>.list on SIM (dromajo or spike)
	PATH=$(BP_BIN_DIR):$$PATH $(CI_DIR)/sim.sh $(SIM) $(CI_DIR)/$*.list $(BP_RISCV_DIR) $(SMOKE_DIR)/$(SIM)-$*

##########################################################
## Versions and bumps: bump.<submodule> moves a submodule to its newest
## upstream release, or to the head of its branch for repos that don't tag
## releases (and for the BlackParrot repos, which follow master). The Bump
## workflow runs one per submodule and opens a PR for each that moved.
##########################################################

SUBMODULES := $(shell git -C $(TOP) config -f .gitmodules --get-regexp '\.path$$' | cut -d' ' -f2)

# release tags for the submodules that follow them (the rest follow their
# branch): newest by version sort, no -rc, -dev, ...
tags.riscv-gnu-toolchain := ^[0-9]{4}\.[0-9]{2}\.[0-9]{2}$$
tags.wolfssl             := ^v[0-9]+(\.[0-9]+)+-stable$$
tags.lwip                := ^STABLE-[0-9]+(_[0-9]+)+_RELEASE$$
tags.linux/buildroot     := ^[0-9]{4}\.[0-9]{2}(\.[0-9]+)?$$
tags.linux/opensbi       := ^v[0-9]+(\.[0-9]+)+$$
tags.zephyr/zephyr       := ^v[0-9]+(\.[0-9]+)+$$

# Submodules CI doesn't build (SPEC needs licensed sources, Yocto takes hours;
# the rest aren't in CI yet): their bump PRs need a manual check, so they never auto-merge
UNTESTED := wolfssl lwip spec2000 spec2006 spec2017 yocto/bitbake yocto/openembedded-core

.PHONY: versions bump-list $(foreach s,$(SUBMODULES),bump.$(s) bump-untested.$(s))

versions: ## prints the release tag (or commit and date) each submodule is pinned to
	@cd $(TOP) && for d in $(SUBMODULES); do \
		sha=$$(git ls-files -s $$d | cut -d' ' -f2); \
		v=$$(git -C $$d describe --tags --exact-match $$sha 2>/dev/null || \
			git -C $$d log -1 --format='%h (%cs)' $$sha 2>/dev/null || echo $$sha); \
		printf '%-24s %s\n' $$d "$$v"; \
	done

# For the Bump workflow: the submodules as a JSON array, and which are untested
bump-list:
	@printf '%s\n' $(SUBMODULES) | jq -R . | jq -sc .

# (static pattern rules: an implicit one doesn't match names with a slash)
$(addprefix bump-untested.,$(SUBMODULES)): bump-untested.%:
	@echo $(if $(filter $*,$(UNTESTED)),true,false)

# Stages the new submodule commit (see ci/bump.sh); never moves backwards
$(addprefix bump.,$(SUBMODULES)): bump.%: ## moves a submodule to its newest release (or branch head)
	@$(CI_DIR)/bump.sh $* '$(tags.$*)'

##########################################################
## Canary: build BlackParrot with Verilator and Dromajo cosimulation against
## the installed SDK, and run a few of the built programs. CI runs it with the
## packaged tools and programs and the latest black-parrot-tools release
## (BP_TOOLS_INSTALL_DIR). BP_REF picks the BlackParrot ref.
##########################################################

BP_URL  ?= https://github.com/black-parrot/black-parrot.git
BP_REF  ?= master
BP_TOOLS_INSTALL_DIR ?= $(BP_WORK_DIR)/bp-tools
CANARY_DIR   := $(BP_WORK_DIR)/canary
CANARY_PROGS ?= bp-tests/hello_world bp-tests/paging bp-tests/fp_precision bp-tests/cache_hammer bp-demos/sample

# BlackParrot uses the same BP_* variable names; pass only what it should see
canary_make = env -u MAKEFLAGS -u MAKELEVEL -u BP_DIR -u BP_WORK_DIR -u BP_INSTALL_DIR \
	BP_TOOLS_INSTALL_DIR=$(BP_TOOLS_INSTALL_DIR) BP_SDK_INSTALL_DIR=$(BP_INSTALL_DIR) \
	BP_RISCV_DIR=$(BP_RISCV_DIR) make

.PHONY: canary
canary: ## builds BlackParrot (BP_REF) against the SDK and runs CANARY_PROGS with Dromajo cosim
	test -x $(BP_TOOLS_INSTALL_DIR)/bin/verilator
	rm -rf $(CANARY_DIR)
	git clone -q --depth 1 --branch $(BP_REF) $(BP_URL) $(CANARY_DIR)
	$(canary_make) -C $(CANARY_DIR) checkout
	$(canary_make) -C $(CANARY_DIR) libs_lite
	$(canary_make) -C $(CANARY_DIR)/bp_top/verilator build.verilator DROMAJO_COSIM=1
	for p in $(CANARY_PROGS); do \
		$(canary_make) -C $(CANARY_DIR)/bp_top/verilator sim.verilator DROMAJO_COSIM=1 \
			SUITE=$${p%/*} PROG=$${p#*/} 2>&1 | tee $(CANARY_DIR)/$${p//\//_}.log; \
		grep -q "\[BSG-PASS\]" $(CANARY_DIR)/$${p//\//_}.log || { echo "canary: $$p failed"; exit 1; }; \
	done
