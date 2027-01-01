/*
 * Copyright (c) 2026 University of Washington
 * SPDX-License-Identifier: Apache-2.0
 */

/* Writing to a hart's finish register ends the simulation: 0 passes, 1 fails */

#include <zephyr/arch/cpu.h>
#include <zephyr/devicetree.h>
#include <zephyr/fatal.h>
#include <zephyr/irq.h>
#include <zephyr/sys/poweroff.h>
#include <zephyr/sys/sys_io.h>

static FUNC_NORETURN void finish(uint8_t code)
{
	(void)arch_irq_lock();
	sys_write8(code, DT_REG_ADDR(DT_NODELABEL(host)) + 8 * arch_proc_id());

	for (;;) {
	}
}

#ifdef CONFIG_POWEROFF
void z_sys_poweroff(void)
{
	finish(0);
}
#endif

/* Fatal errors end up here (Zephyr's own version only spins) */
FUNC_NORETURN void arch_system_halt(unsigned int reason)
{
	ARG_UNUSED(reason);
	finish(1);
}
