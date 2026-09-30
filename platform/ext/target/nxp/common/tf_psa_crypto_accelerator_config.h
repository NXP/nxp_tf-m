/*
 * SPDX-FileCopyrightText: Copyright The TrustedFirmware-M Contributors
 * Copyright 2023, 2026 NXP.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 *
 */

#ifndef CRYPTO_ACCELERATOR_CONF_H
#define CRYPTO_ACCELERATOR_CONF_H

#ifdef __cplusplus
extern "C" {
#endif /* __cplusplus */


/****************************************************************/
/* Require built-in implementations based on PSA requirements */
/****************************************************************/


#ifdef CRYPTO_HW_ACCELERATOR
#include "platform_psa_hw_accel.h"

/* Make sure NV seed is not used when HW accelerator/TRNG path is selected. */
#ifdef MBEDTLS_ENTROPY_NV_SEED
#undef MBEDTLS_ENTROPY_NV_SEED
#endif

#ifndef PSA_WANT_ALG_ECB_NO_PADDING
#define PSA_WANT_ALG_ECB_NO_PADDING 1
#endif

#ifdef MBEDTLS_PSA_BUILTIN_GET_ENTROPY
#undef MBEDTLS_PSA_BUILTIN_GET_ENTROPY
#endif

#ifndef MBEDTLS_PSA_DRIVER_GET_ENTROPY
#define MBEDTLS_PSA_DRIVER_GET_ENTROPY
#endif

/*todo remove it*/
#ifndef MBEDTLS_PSA_DRIVER_GET_ENTROPY
#define MBEDTLS_MCUX_USE_TRNG_AS_ENTROPY_SEED
#endif

#endif

#ifdef __cplusplus
}
#endif /* __cplusplus */

#endif /* CRYPTO_ACCELERATOR_CONF_H */
