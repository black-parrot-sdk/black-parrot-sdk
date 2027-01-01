# Copyright (c) 2024 University of Washington
# SPDX-License-Identifier: Apache-2.0

zephyr_sources(finish.c)

set(SOC_LINKER_SCRIPT ${ZEPHYR_BASE}/include/zephyr/arch/riscv/common/linker.ld CACHE INTERNAL "")
