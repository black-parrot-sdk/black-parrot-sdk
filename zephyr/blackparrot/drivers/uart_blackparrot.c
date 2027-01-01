/*
 * Copyright (c) 2026 University of Washington
 * SPDX-License-Identifier: Apache-2.0
 */

/* Console on the BlackParrot host's getchar and putchar registers */

#include <zephyr/arch/cpu.h>
#include <zephyr/device.h>
#include <zephyr/devicetree.h>
#include <zephyr/drivers/uart.h>
#include <zephyr/sys/sys_io.h>

#define DT_DRV_COMPAT blackparrot_uart

struct uart_blackparrot_config {
	mm_reg_t getchar;
	mm_reg_t putchar;
};

static int uart_blackparrot_poll_in(const struct device *dev, unsigned char *c)
{
	const struct uart_blackparrot_config *config = dev->config;
	int ch = (int)sys_read32(config->getchar);

	/* -1 when there is no input */
	if (ch < 0) {
		return -1;
	}
	*c = ch;
	return 0;
}

static void uart_blackparrot_poll_out(const struct device *dev, unsigned char c)
{
	const struct uart_blackparrot_config *config = dev->config;

	sys_write8(c, config->putchar);
}

static DEVICE_API(uart, uart_blackparrot_api) = {
	.poll_in = uart_blackparrot_poll_in,
	.poll_out = uart_blackparrot_poll_out,
};

#define UART_BLACKPARROT(n)                                                                        \
	static const struct uart_blackparrot_config uart_blackparrot_config_##n = {                \
		.getchar = DT_INST_REG_ADDR_BY_NAME(n, getchar),                                   \
		.putchar = DT_INST_REG_ADDR_BY_NAME(n, putchar),                                   \
	};                                                                                         \
	DEVICE_DT_INST_DEFINE(n, NULL, NULL, NULL, &uart_blackparrot_config_##n, PRE_KERNEL_1,     \
			      CONFIG_SERIAL_INIT_PRIORITY, &uart_blackparrot_api);

DT_INST_FOREACH_STATUS_OKAY(UART_BLACKPARROT)
