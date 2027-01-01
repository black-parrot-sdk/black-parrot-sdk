# Yocto on BlackParrot

This directory builds a Linux image for BlackParrot with the [Yocto Project](https://www.yoctoproject.org).
`bitbake` and `openembedded-core` are the upstream repos (submodules, on the branches of the Yocto 6.0 "wrynose" LTS release).
BlackParrot's part is the layer `meta-blackparrot/`:
- `conf/machine/blackparrot.conf`: the machine.
- `conf/distro/blackparrot.conf`: a small distribution, with BusyBox as init.
- `recipes-core/images/blackparrot-image.bb`: the root file system, OE's `core-image-minimal`.
- `recipes-kernel/linux/`: kernel options, added to those of OE's `linux-yocto` for QEMU's RISC-V machine.
- `recipes-bsp/opensbi/`: builds the OpenSBI in [`linux/opensbi`](../linux) (patched with the BlackParrot platform) and a device tree from `linux/gendts.py`, the same ones the SDK's `linux` uses.

There is no disk: the kernel carries the root file system, and OpenSBI carries the kernel and the device tree, all in `yocto.riscv`.

## Build

It needs a Linux host with [Yocto's host packages](https://docs.yoctoproject.org/ref-manual/system-requirements.html), such as the SDK's Ubuntu image (`make -C docker shell` in the top directory).
BitBake refuses to run as root. It builds its own toolchain, so the SDK's isn't needed.

`make build.yocto` in the SDK's top directory builds `riscv/yocto/yocto.riscv`. In this directory:
```
make [OPENSBI_NCPUS=<n>] [MEM_SIZE=<s>] [BP_WITH_SHELL=<path_to_sh_script>]
make shell         # a shell to run bitbake in
make clean         # removes the build
make clean_cache   # removes the downloads and built packages
```
* OPENSBI\_NCPUS: number of harts (default: 1)
* MEM\_SIZE: memory in MiB (default: 256, at least 192)
* BP\_WITH\_SHELL: script run at the end of the boot (default: one that powers off). Set it to nothing for a login prompt (user `root`; log in without a password needs `EXTRA_IMAGE_FEATURES = "empty-root-password allow-empty-password allow-root-login"` in `local.conf`).

The first build takes hours and tens of GB. Downloads and built packages are kept in `cache/`, also when the build is cleaned, so later ones are quick.
Build files go to `work/build/`, or to `$BP_WORK_DIR/yocto/build` if `BP_WORK_DIR` is set; `conf/local.conf` in there holds local settings.

## Run
```
dromajo yocto.riscv
```

## Changing things

In `make shell`:
- `bitbake opensbi` builds everything; the image is `tmp/deploy/images/blackparrot/fw_payload.elf`.
- `bitbake virtual/kernel` builds just the kernel, `bitbake -c menuconfig virtual/kernel` configures it.
- To add packages, set `CORE_IMAGE_EXTRA_INSTALL` in `conf/local.conf`.
- `bitbake -c cleansstate <recipe>` forgets everything built for a recipe.
