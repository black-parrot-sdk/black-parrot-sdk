# Linux on BlackParrot
This directory builds a RISC-V Linux binary for BlackParrot.
We use Buildroot to generate a BusyBox root filesystem and we use OpenSBI as the machine-mode firmware.
Both are upstream sources (submodules `buildroot` and `opensbi`), patched by [patches/linux](../patches/linux); everything else BlackParrot needs is here.

`make build.linux` in the SDK's top directory builds Linux for 1, 2, 4 and 32 cores into `riscv/linux/`.
The following commands are run within this directory. They need an x86-64 Linux host and the SDK's Linux toolchain (`make build.gnulinux` in the top directory), and check out the sources the first time.
The SDK's toolchain builds OpenSBI. Buildroot builds the kernel and root file system with a GCC 13 toolchain from Bootlin, which it downloads: it doesn't support the SDK's newer GCC, and Bootlin has none for other hosts.
Build files go to `work/`, or to `$BP_WORK_DIR/linux` if `BP_WORK_DIR` is set.

## Build
```
make linux.riscv [WITH_SHELL=<path_to_sh_script>] [OPENSBI_NCPUS=<n>] [MEM_SIZE=<s>]
```
* OPENSBI\_NCPUS: Number of harts that boot linux (default: 1)
* WITH\_SHELL: shell script run at the end of the boot (default: `scripts/test_shutdown.sh`, which powers off). Set it to nothing for a BusyBox shell.
* MEM\_SIZE: size in MB of memory (default: 64), sets memory size in device tree; current BP max is 2048

**default login:** user="root", password=""

### Build Steps
The build order is [Buildroot -> Linux -> OpenSBI], so each step can be done seperately in the following order:
```
make buildroot
make sysroot [WITH_SHELL=<path_to_sh_script>]
make vmlinux
make opensbi [OPENSBI_NCPUS=<n>]
```

## Adding Executables
To add your custom binaries and files to the root filesystem:
- First, generate the work/sysroot directory by running `make sysroot`.
- Next, add the binaries to the work/sysroot directory.
- Finally, proceed with the linux and opensbi build by running `make linux.riscv`.

**Example:** Adding custom binaries to a quad-core SMP Linux with user terminal:
```
make sysroot
cp <binaries> work/sysroot/bin/.
make linux.riscv OPENSBI_NCPUS=4
```

## Clean
The following commands can be used to clean the work directory. Cleaning each step also wipes the next steps.
```
make clean
make clean_buildroot
make clean_sysroot
make clean_vmlinux
make clean_opensbi
```

Each OPENSBI\_NCPUS value has its own OpenSBI build, so changing it needs no clean. To rebuild for a different MEM\_SIZE, wipe the OpenSBI build:
```
make clean_opensbi
make linux.riscv MEM_SIZE=<new_s>
```

Or to change the initial shell script, you can wipe the sysroot folder and regenerate it with the new script:
```
make clean_sysroot
make linux.riscv WITH_SHELL=<new_shell>
```
