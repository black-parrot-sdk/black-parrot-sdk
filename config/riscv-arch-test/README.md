# riscv-arch-test configuration for BlackParrot

`make build.riscv-arch` builds [riscv-arch-test](https://github.com/riscv-non-isa/riscv-arch-test)
(the ACT4 framework, its `act4` branch) for the default unicore (`e_bp_unicore_cfg`). The machine
configuration is upstream's own, `config/cores/blackparrot/blackparrot-rv64gcb` in the submodule,
used unmodified: changes to it go upstream, and a submodule bump picks them up.

- `exclude.txt`: test groups that can't be built for BlackParrot, with the reasons.

Each ELF runs on its own, compares its results with those Sail computed when it was built, prints
`RVCP-SUMMARY: TEST PASSED` or `TEST FAILED`, and writes 0 (pass) or 1 (fail) to the host's finish
register, as BlackParrot's other test programs do.

The next `make build.riscv-arch` rebuilds the tests when the submodule or `exclude.txt` changes.
