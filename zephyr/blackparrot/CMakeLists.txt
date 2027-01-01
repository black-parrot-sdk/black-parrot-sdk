# Copyright (c) 2024 University of Washington
# SPDX-License-Identifier: Apache-2.0

if(CONFIG_UART_BLACKPARROT)
  zephyr_library()
  zephyr_library_sources(drivers/uart_blackparrot.c)
endif()
