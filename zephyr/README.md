# Zephyr on BlackParrot

This directory builds [Zephyr](https://zephyrproject.org) applications for BlackParrot.
Zephyr itself is upstream, unmodified (submodule `zephyr`); the BlackParrot port is the Zephyr module in `blackparrot/`:
- `soc/`, `boards/`: BlackParrot's SoC and board. `boards/blackparrot/blackparrot.dts` describes one core, 64 MiB of memory, the machine timer and the host.
- `drivers/`, `dts/bindings/`: the console on the host's getchar and putchar registers.
- `soc/blackparrot/finish.c`: `sys_poweroff()` ends the simulation with a pass, and a fatal error ends it with a failure.

## Build

`make build.zephyr` in the SDK's top directory builds the default applications into `riscv/zephyr/`.
In this directory:
```
make                                              # app/hello and Zephyr's philosophers sample
make APPS=<application directory>                 # another application, as zephyr-<its name>.riscv
make APPS=zephyr/samples/basic/minimal            # e.g. another of Zephyr's samples
make clean
```
It needs the SDK's bare-metal toolchain (`make build.gnudramfs` in the top directory), CMake, Python 3.12 or newer and dtc.
It doesn't use west or the Zephyr SDK. It checks out Zephyr the first time, and installs the Python packages Zephyr's build needs in a venv.
Build files go to `work/`, or to `$BP_WORK_DIR/zephyr` if `BP_WORK_DIR` is set.

## Run
```
dromajo zephyr-hello.riscv
```
`app/hello` checks threads, the FPU, a mutex and the timer, then powers off; CI runs it.
The philosophers sample runs forever.
