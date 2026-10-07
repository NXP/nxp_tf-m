/*
 * Copyright (c) 2022-2024, Arm Limited. All rights reserved.
 * Copyright 2025 NXP
 *
 * SPDX-License-Identifier: BSD-3-Clause
 *
 */

#include "app.h"
#include "uart_stdout.h"
#include "Driver_USART.h"
#include "cmsis.h"

int32_t tfm_ns_platform_init (void)
{
    BOARD_InitHardware();
	
    stdio_init();

    return ARM_DRIVER_OK;
}

__WEAK int32_t tfm_ns_cp_init(void)
{
#if (CONFIG_TFM_FLOAT_ABI >= 1)
#ifdef __GNUC__
    /* Enable NSPE privileged and unprivilged access to the FP Extension */
    SCB->CPACR |= (3U << 10U*2U)     /* enable CP10 full access */
                  | (3U << 11U*2U);  /* enable CP11 full access */
#endif
#endif
    return ARM_DRIVER_OK;
}