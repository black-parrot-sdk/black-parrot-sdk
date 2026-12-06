## Runs the CI images locally. The repo is mounted at its own path and the
## container runs as you, so files it writes are yours and absolute paths
## (install dirs, build stamps) match inside and outside the container.
##
##   make -C docker shell                       # interactive shell
##   make -C docker run CMD="make tools_lite"   # one command
##   make -C docker shell PLATFORM=rhel10
##   make -C docker build                       # build the image from Dockerfile.$(PLATFORM)

TOP := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)

PLATFORMS := $(patsubst Dockerfile.%,%,$(notdir $(wildcard $(TOP)/docker/Dockerfile.*)))
PLATFORM  ?= ubuntu26.04
ifeq (,$(filter $(PLATFORM),$(PLATFORMS)))
$(error PLATFORM "$(PLATFORM)" is not one of: $(PLATFORMS))
endif

# CI publishes ghcr.io/black-parrot-sdk/black-parrot-sdk:<platform> from master.
# `make build` tags a local build with the same name, so run/shell use it.
IMAGE ?= ghcr.io/black-parrot-sdk/black-parrot-sdk:$(PLATFORM)

# docker or podman
DOCKER ?= docker

# Extra `docker run` arguments, e.g. DOCKER_ARGS="-v /gro/cad:/cad"
DOCKER_ARGS ?=

CMD ?= bash

# When this repo is a submodule, mount the meta-repo: installs go there
SUPERPROJECT := $(shell git -C $(TOP) rev-parse --show-superproject-working-tree 2>/dev/null)
MOUNT := $(or $(SUPERPROJECT),$(TOP))

# Run as the calling user. Rootless podman maps your uid itself.
ifneq (,$(findstring podman,$(DOCKER)))
USER_ARGS := --userns=keep-id
else
USER_ARGS := --user $(shell id -u):$(shell id -g)
endif

# Docker's default open-file limit (2^31) makes gawk try to allocate 32 GB
# for its pipe table, which breaks glibc's build
ULIMIT_ARGS := --ulimit nofile=1024:524288

RUN_ARGS = --rm $(if $(shell [ -t 0 ] && echo tty),-it,-i) $(USER_ARGS) $(ULIMIT_ARGS) \
	-v $(MOUNT):$(MOUNT) -w $(TOP) $(DOCKER_ARGS) $(IMAGE)

.PHONY: help shell run build pull

help: ## lists targets
	@grep -hE '^[a-z]+:.*## ' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*## "}; {printf "  \033[36m%-8s\033[0m %s\n", $$1, $$2}'

shell: ## opens a shell in the image
	$(DOCKER) run $(RUN_ARGS) bash

run: ## runs CMD in the image
	$(DOCKER) run $(RUN_ARGS) bash -c '$(value CMD)'

build: ## builds the image from Dockerfile.$(PLATFORM)
	$(DOCKER) build -t $(IMAGE) -f $(TOP)/docker/Dockerfile.$(PLATFORM) $(TOP)/docker

pull: ## pulls the image CI published from master
	$(DOCKER) pull $(IMAGE)
