![BlackParrot Logo](docs/bp_logo.png)
# BlackParrot SDK: Bare-Metal and OS Development Kits for the BlackParrot RISC-V Multicore [![License](https://img.shields.io/badge/License-BSD%203--Clause-blue.svg)](https://opensource.org/licenses/BSD-3-Clause) [![CI](https://github.com/black-parrot-sdk/black-parrot-sdk/actions/workflows/ci.yml/badge.svg?branch=master)](https://github.com/black-parrot-sdk/black-parrot-sdk/actions/workflows/ci.yml?query=branch%3Amaster) [![Contributers](https://img.shields.io/github/contributors/black-parrot-sdk/black-parrot-sdk.svg?style=flat)]()

The BlackParrot SDK is a collection of tools and example benchmark suites to demonstrate how to
develop for [BlackParrot](https://github.com/black-parrot/black-parrot) which implements a standard RV64IMAFDCB + MSU ISA and so is
capable of running just about any program on top of Linux.
However, due to the simulation overheads of running Linux, it's often useful to run programs baremetal.
We provide a variety of convenient features for bare-metal programs, with and without accelerators attached.

Generally, this repo is included as part of a complete simulation environment.
However, the tools can be built directly here as well.
See each submodule for tips on any suite-specific configuration.


For most users, the following makefile targets will be the most useful:


    make tools_lite;         # minimal set of host tools
    make tools;              # standard host tools
    make tools_bsg;          # additional host tools for BSG users

    make prog_lite;          # minimal benchmark set
    make prog;               # standard benchmark set
    make prog_bsg;           # additional benchmark sets for BSG users


There are also common Makefile targets to maintain the repository:


    make checkout;       # checks out every submodule (builds check out what they need anyway)
    make clean;          # removes the work directory
    make help;           # lists the targets

In a clone from before linux, zephyr and yocto became part of this repo, remove their old submodules before pulling (this discards changes in them):

    git submodule deinit -f linux zephyr yocto


Each tool and program suite also has its own targets.
For example, for [Dromajo](https://github.com/ChipsAlliance/dromajo):

    make build.dromajo;    # builds Dromajo, if its submodule or patches changed since the last build
    make rebuild.dromajo;  # forces a rebuild
    make checkout.dromajo; # checks out its submodule at the pinned commit and applies its patches
    make reset.dromajo;    # discards the patches (and any other edits) in its patched files
    make clean.dromajo;    # removes its work directory and build stamp

A build is stamped with its submodule commit and a hash of its patches, so bumping a submodule or editing a patch rebuilds it.
Patches (patches/<submodule>/, with nested directories for nested submodules) are applied in place, in the submodule checkouts.
[linux](linux), [zephyr](zephyr) and [yocto](yocto) are directories of this repo rather than submodules: they hold BlackParrot's port and build, and only the upstream sources in them are submodules. Editing a file in them rebuilds them too. They can also be built with `make` in their own directory; see their READMEs.
When a component's commit or patches change, its patched files are reset and patched again, unless they hold edits the Makefile didn't make: then the build stops and asks you to commit, stash or `make reset.<component>` them.


## Repository Structure


    +---black-parrot-sdk
        |---.github
            |---workflows
                |---ci.yml          # [r] GitHub Actions: images, tool builds, program builds, simulations, canary
                |---bump.yml        # [r] weekly submodule bump PRs
                |---release.yml     # [r] publishes each passing master commit as a release
                |---alert.yml       # [r] opens/closes ci-alert issues for unattended failures
                |---dependabot-automerge.yml  # [r] auto-merges safe Dependabot PRs
                |---macos.yml       # [r] best-effort native macOS tool builds
            |---dependabot.yml      # [r] Dependabot: actions, base images, Python packages
        |---Makefile                # [r] settings and every build target
        |---linux                   # [w] Linux: Buildroot, kernel and OpenSBI configuration
        |---zephyr                  # [w] Zephyr: BlackParrot SoC, board and drivers
        |---yocto                   # [w] Yocto: BlackParrot layer
        |---patches
            |---<submodule>         # [w] patches applied to each submodule (nested directories for nested submodules)
        |---docker
            |---Dockerfile.ubuntu26.04  # [r] CI image for Ubuntu 26.04
            |---Dockerfile.rhel10       # [r] CI image for RHEL 10 (AlmaLinux)
            |---Makefile                # [r] targets to build and run the images
            |---requirements.txt        # [r] python requirements for the images
            |---Brewfile                # [r] Homebrew packages for native macOS builds
        |---ci
            |---ci.mk               # [r] CI targets: smoke.<tool>, sim.<suite>, bump.<submodule>, versions, canary
            |---sim.sh              # [x] runs a program list on Dromajo or Spike
            |---bump.sh             # [x] moves a submodule to its newest release or branch head
            |---<suite>.list        # [w] programs each simulation suite runs


## Important Flags

Most variables have sensible defaults.
However, you may find these useful to override.

    BP_DIR          ?= $(TOP)             ; # root, nominally black-parrot-sdk/
    BP_WORK_DIR     ?= $(BP_DIR)/work     ; # intermediate build directory
    BP_INSTALL_DIR  ?= $(BP_DIR)/install  ; # final installation directory for toolchains
    BP_RISCV_DIR    ?= $(BP_DIR)/riscv    ; # final installation directory for RISC-V binaries
    PLATFORM        ?= dromajo_cosim      ; # the system programs are built for: dromajo_cosim, zynqparrot or vcu128

## Docker Containerization

We provide Dockerfiles in docker/ for the platforms CI builds on (Ubuntu 26.04 and RHEL 10).
For performance, it is best to run natively if possible.
However, these are considered "self-documenting" examples of how to build these environments from scratch.
The repo is mounted at its own path and the container runs as your uid/gid, so files it creates are yours.


    make -C docker build PLATFORM=ubuntu26.04;         # builds the image locally
    make -C docker pull PLATFORM=ubuntu26.04;          # or pulls the one CI publishes
    make -C docker shell PLATFORM=ubuntu26.04;         # interactive shell in the image
    make -C docker run CMD="make tools_lite";          # runs one command in the image


## macOS (Homebrew)

docker/Brewfile is the macOS counterpart of the Dockerfiles: it lists the Homebrew packages the tools need to build natively on macOS (Apple Silicon).
On macOS, the Makefile puts GNU coreutils, sed, bison and flex first on the search path, and builds binutils against the system zlib (its bundled copy doesn't compile with the newer macOS SDKs).
Use `gmake`, Homebrew's GNU make; Apple's make (3.81) is too old.
Dromajo, Spike and the bare-metal toolchain (gnudramfs) build on macOS.
The Linux toolchain (gnulinux) doesn't, because glibc can't build on macOS's case-insensitive file system.
CI builds and smoke tests these on every PR (.github/workflows/macos.yml) as a best-effort check that doesn't block merging, and releases include a `tools-macos-arm64` package when it passes.
The RISC-V programs don't depend on the host, so use the release's `riscv` package, or build them with the macOS toolchain.

    brew bundle --file docker/Brewfile;              # installs the dependencies
    gmake tools_lite;                                # builds dromajo and gnudramfs natively


## Adding a test

To add a new test to BlackParrot using our libraries is simple. Using our framework
  - add the new test C file in bp-demos/src
  - add the test to the test\_list in bp-demos/Makefile.frag
  - execute make build.bp-demos at the sdk root directory
This should build and install the test program to riscv/bp-demos/foobar.riscv

If you want to use your own build structure, put install/bin on your PATH.
To build a program, use the following flags:
  - riscv64-unknown-elf-gcc (for PanicRoom), riscv64-unknown-linux-gnu-gcc (for Linux)
  - --specs=dramfs.specs
  - -I$(BP\_INCLUDE\_DIR)
  - -L$(BP\_LIB\_DIR) -lperch
  - -T$(BP\_LINKER\_DIR)/riscv.ld

When you're done building your program, copy it into ./riscv/custom/foobar.riscv or your favorite
SUITE/PROG combination

## Testing your test

RTL waveform debugging is hard.
That's why, before we run new programs on BlackParrot, we want to run them in Dromajo to verify that the software is working.
The version of Dromajo built by the SDK has been modified to behave exactly as BlackParrot: https://github.com/bsg-external/dromajo
There is further documentation on Dromajo in that repo.

    ./install/bin/dromajo [--ncpus=1] [--trace=N] ./riscv/custom/foobar.riscv

will run your program.
Once Dromajo passes your test, you're ready to run on BlackParrot!

## Debugging your test

Dromajo supports tracing.
This option is enabled by adding --trace=0 to the dromajo invocation (0 indicates to start the trace after 0 instructions).
The trace format is:


    0 3 0x0000000080000108 (0x06f00113) x 2 0x000000000000006f
    core_id priv_level pc (instruction) writeback_reg writeback_data


## libperch

libperch is the BlackParrot firmware library.
It includes sample linker scripts for supported SoC platforms, start code for running bare-metal tests, emulation code for missing instructions and firmware routines for printing, serial input and output and program termination.

libperch is automatically compiled as part of the toolchain build (`make tools_lite`).
It is automatically installed to install/lib/. Users should link this library when compiling a new bare-metal program for BlackParrot.

## PanicRoom (aka libgloss-dramfs)

PanicRoom is a port of newlib which packages a DRAM-based filesystem (LittleFS) along with a minimal C library.
By only implementing a few platform level operations, PanicRoom provides an operational filesystem, eliminating the need for a complex host interface.
It is automatically included with the standard toolchain build as riscv64-unknown-elf-, allowing benchmarks such as SPEC to run with minimal host overhead.
For an example of how to use PanicRoom, see lfs\_demo in bp-demos.

A utility called dramfs\_mklfs allows you to convert a set of text files into the LitteFS filesystem.

    Usage: dramfs_mklfs <block_size> <block_count> [input file(s)/dir(s)]
    Example dramfs_mklfs 128 64 hello.txt > lfs.c

From there, you can simply compile the lfs.c along with your main program and you will have access to the filesystem using normal calls:


    int main() {
        // Initialize LFS
        // called by crt0.S
        // dramfs_fs_init();

        // Read from a file
        FILE *hello = fopen("hello.txt", "r");
        if(hello == NULL)
          return -1;

        char c;
        while((c = fgetc(hello)) != '\n') {
          putc(c);
        }
        putc('\n');

        fclose(hello);

        return 0;
        // Deinitialize LFS
        // called by crt0.S
        // dramfs_exit(0);
    }


PanicRoom is also used for stdio operations like `printf`.
To use these functions you still need to generate a LittleFS configuration file (lfs.c) without any input files.

## Issues

For maintenance tractability we provide very limited support for this repository.
Please triage build problems to see if they are with this repo or the tools themselves.
Most often, issues with building individual tools should be reported in their respective upstream repository.
Any issues reported with this repo should be reproducible by at least one of the provided Docker containers.
Issue categories we appreciate:
  - Makefile bugs / incompatibilities
  - Dockerfile bugs / incompatibilities
  - OS-specific build tweaks
  - Upstream links breaking

## PRs

We will gratefully accept PRs for:
  - Tool version bumps
  - New OS support through Dockerfiles (along with necessary Makefile changes)
  - CI enhancements

## CI Packaging

Each CI run on GitHub Actions publishes its builds as run artifacts: `tools-<platform>` (host tools for each image) and `riscv` (the RISC-V programs).
Each master commit that passes CI is also published as a [release](https://github.com/black-parrot-sdk/black-parrot-sdk/releases) with the same packages.
The newest complete release is always at `https://github.com/black-parrot-sdk/black-parrot-sdk/releases/latest/download/<package>.tar.gz`, for example:

    mkdir -p install riscv
    curl -L https://github.com/black-parrot-sdk/black-parrot-sdk/releases/latest/download/tools-ubuntu26.04.tar.gz | tar -C install -xz
    curl -L https://github.com/black-parrot-sdk/black-parrot-sdk/releases/latest/download/riscv.tar.gz | tar -C riscv -xz

Releases keep the newest 10 (plus Latest).
These packages are highly experimental and there is no guarantee they will work on your machine, especially if there are OS differences.

When a run nobody is watching fails, the Alert workflow opens an issue labeled `ci-alert`. That covers CI, Release and Bump submodules on master, and CI on a `bump/*` branch. The issue closes itself when the next run passes.
Dependabot keeps the GitHub Actions versions, the images' base image digests and the pinned Python packages (docker/requirements.txt) current. Actions updates, digest updates and Python patch updates auto-merge once `ci-ok` passes.

CI caches each tool's build, keyed on its submodule commit, its patches, the build makefiles and the image's Dockerfile, so a run only rebuilds the tools whose inputs changed (and every tool at least monthly).
To force a full rebuild, run the CI workflow manually with `rebuild_tools` checked.

CI also runs a BlackParrot canary (`make canary`): it builds BlackParrot master with Verilator and Dromajo cosimulation against the SDK and runs a few programs (`CANARY_PROGS` in ci/ci.mk).
BlackParrot's own tools come from the latest [black-parrot-tools](https://github.com/black-parrot/black-parrot-tools) release, and the canary runs in that repo's image.

## Version Bumps

Every Monday, the Bump submodules workflow runs `make bump.<submodule>` for each submodule and opens a PR (branch `bump/<submodule>`) for each one that moved; CI on that PR checks it.
- riscv-gnu-toolchain, wolfssl, lwip, linux/buildroot, linux/opensbi and zephyr/zephyr follow their release tags (`tags.<submodule>` in ci/ci.mk).
- yocto/bitbake and yocto/openembedded-core follow the branches of one Yocto release (`branch` in .gitmodules). To move to the next release, change both, and `LAYERSERIES_COMPAT` in the layer.
- The other upstream repos, which don't tag releases, follow their branch head.
- The BlackParrot repos (bedrock, bp-tests, ...) follow master.

A bump never moves a submodule backwards.
`make versions` prints what each submodule is pinned to.
CI doesn't build some submodules (`UNTESTED` in ci/ci.mk: SPEC, Yocto, wolfssl, lwip), so their bump PRs say so and need a manual check.
Set the repository variable `BUMP_AUTOMERGE=true` to auto-merge the others once `ci-ok` passes.
