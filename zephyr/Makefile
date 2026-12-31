## Builds Zephyr applications for BlackParrot. See README.md. It builds the
## same from here and with `make build.zephyr` in the SDK's top directory,
## which sets these:

BP_DIR         ?= $(abspath $(CURDIR)/..)
BP_INSTALL_DIR ?= $(BP_DIR)/install
BP_RISCV_DIR   ?= $(BP_DIR)/riscv
wrkdir         := $(if $(BP_WORK_DIR),$(BP_WORK_DIR)/zephyr,$(CURDIR)/work)

CROSS_COMPILE ?= riscv64-unknown-elf-
PYTHON        ?= python3
BOARD         ?= blackparrot

# Directories of the applications to build; APPS=<directory> builds another,
# into zephyr-<its name>.riscv
APPS ?= app/hello zephyr/samples/philosophers

export PATH := $(BP_INSTALL_DIR)/bin:$(PATH)

# Zephyr builds with plain CMake: no west workspace, and the SDK's toolchain
# (which it wants the path of) rather than Zephyr's
export ZEPHYR_BASE := $(CURDIR)/zephyr
CROSS_PATH = $(patsubst %gcc,%,$(shell PATH="$(PATH)" command -v $(CROSS_COMPILE)gcc))
GENERATOR ?= $(if $(shell command -v ninja),Ninja,Unix Makefiles)

progs := $(foreach a,$(APPS),zephyr-$(notdir $(a)).riscv)
venv  := $(wrkdir)/venv

all: $(progs)

# Has the SDK's Makefile check out Zephyr if it isn't yet
$(ZEPHYR_BASE)/scripts/requirements-base.txt:
	$(MAKE) -C $(BP_DIR) checkout.zephyr

# The Python packages Zephyr's build scripts import
$(venv)/.installed: $(ZEPHYR_BASE)/scripts/requirements-base.txt
	$(PYTHON) -m venv $(venv)
	$(venv)/bin/pip install -q -r $<
	touch $@

# CMake and Ninja work out what to rebuild
$(progs): zephyr-%.riscv: $(venv)/.installed FORCE
	@[ -n "$(CROSS_PATH)" ] || { echo "$(CROSS_COMPILE)gcc not found: build it with 'make build.gnudramfs' in $(BP_DIR)"; exit 1; }
	cmake -G "$(GENERATOR)" -B $(wrkdir)/$* -S $(filter %/$*,$(APPS)) \
		-DZEPHYR_MODULES=$(CURDIR)/blackparrot -DBOARD=$(BOARD) \
		-DZEPHYR_TOOLCHAIN_VARIANT=cross-compile -DCROSS_COMPILE=$(CROSS_PATH) \
		-DPython3_EXECUTABLE=$(venv)/bin/python -DWEST_PYTHON=$(venv)/bin/python \
		-DUSER_CACHE_DIR=$(wrkdir)/cache
	cmake --build $(wrkdir)/$*
	cp $(wrkdir)/$*/zephyr/zephyr.elf $@

install: all ## copies the programs to the SDK's riscv/zephyr
	mkdir -p $(BP_RISCV_DIR)/zephyr
	cp $(progs) $(BP_RISCV_DIR)/zephyr

clean:
	rm -rf $(wrkdir) *.riscv

.PHONY: all install clean FORCE
