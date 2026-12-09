# riscv-arch-test configuration for BlackParrot

`make build.riscv-arch` builds [riscv-arch-test](https://github.com/riscv-non-isa/riscv-arch-test)
(the ACT4 framework, its `act4` branch) with the configuration here. The submodule is upstream's,
unmodified; BlackParrot's machine configuration lives in this directory instead.

- `blackparrot-rv64gcb/`: the ACT4 configuration for the default unicore (`e_bp_unicore_cfg`):
  RV64IMAFDCB_Zicsr_Zifencei_Zicntr_Zihpm with Sv39, M, S and U modes. It started as a copy of
  upstream's `config/cores/blackparrot/blackparrot-rv64gcb` (without `run_cmd.txt`, which runs the
  ELFs in upstream's CI).
  - `test_config.yaml`: the framework configuration (compiler, Sail, the files below)
  - `blackparrot-rv64gcb.yaml`: the UDB configuration: extensions and parameter values
  - `rvmodel_macros.h`: boot, halt (BlackParrot host's finish register), console (putchar) and
    interrupt (CLINT) macros
  - `link.ld`: the test image at DRAM (0x8000_0000)
  - `sail.json`: the Sail reference model's configuration
- `exclude.txt`: test groups that can't be built for BlackParrot, with the reasons.

Each ELF runs on its own, compares its results with those Sail computed when it was built, prints
`RVCP-SUMMARY: TEST PASSED` or `TEST FAILED`, and writes 0 (pass) or 1 (fail) to the host's finish
register, as BlackParrot's other test programs do.

When a configuration file changes, the next `make build.riscv-arch` rebuilds the tests (the files
here are part of its build key). Changes that aren't BlackParrot-specific are worth sending
upstream too.
