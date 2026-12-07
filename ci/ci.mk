## CI targets, included by the top-level Makefile (run them from the repo root):
## a smoke test for each tool, and sim.<suite> to run a suite of built programs
## on Dromajo or Spike.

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
smoke.gnudramfs: ## compiles and links a bare-metal program
	mkdir -p $(SMOKE_DIR)
	$(BP_BIN_DIR)/$(PLATFORM_TRIPLE)-gcc -march=$(PLATFORM_MARCH) -mabi=$(PLATFORM_MABI) \
		--specs=dramfs.specs --specs=perch.specs -o $(SMOKE_DIR)/hello-elf.riscv $(CI_DIR)/hello.c
	$(BP_BIN_DIR)/$(PLATFORM_TRIPLE)-readelf -h $(SMOKE_DIR)/hello-elf.riscv | grep -q RISC-V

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
