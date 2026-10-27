/*
 * Copyright 2026 NXP
 *
 * SPDX-License-Identifier: BSD-3-Clause
 *
 */

#ifndef PLATFORM_PSA_HW_ACCEL_H
#define PLATFORM_PSA_HW_ACCEL_H

#ifdef __cplusplus
extern "C" {
#endif /* __cplusplus */


/***********************************************************************/
/* Handling Algorithums */
/***********************************************************************/
#ifndef PSA_WANT_ALG_ECB_NO_PADDING
#define PSA_WANT_ALG_ECB_NO_PADDING 1
#endif

#ifndef PSA_WANT_ALG_SP800_108_COUNTER_CMAC
#define PSA_WANT_ALG_SP800_108_COUNTER_CMAC     1
#endif

#ifndef PSA_WANT_ALG_OFB
#define PSA_WANT_ALG_OFB                        1
#endif

#ifndef PSA_WANT_ALG_PBKDF2_HMAC
#define PSA_WANT_ALG_PBKDF2_HMAC                1
#endif

#ifndef PSA_WANT_ALG_SHA_512_224
#define PSA_WANT_ALG_SHA_512_224                1
#endif

#ifndef PSA_WANT_ALG_SHA_512_256
#define PSA_WANT_ALG_SHA_512_256                1
#endif

#ifndef PSA_WANT_ECC_MONTGOMERY_255
#define PSA_WANT_ECC_MONTGOMERY_255             1
#endif

#ifndef PSA_WANT_ECC_MONTGOMERY_448
#define PSA_WANT_ECC_MONTGOMERY_448             1
#endif

/* Not supported in Mbedtls4x*/
// #ifndef PSA_WANT_ECC_SECP_R1_192
// #define PSA_WANT_ECC_SECP_R1_192                1
// #endif

// #ifndef PSA_WANT_ECC_SECP_R1_224
// #define PSA_WANT_ECC_SECP_R1_224                1
// #endif

#ifndef PSA_WANT_ECC_SECP_R1_521
#define PSA_WANT_ECC_SECP_R1_521                1
#endif

/* To enable MBEDTLS_PK_C as 
PSA_WANT_KEY_TYPE_RSA_PUBLIC_KEY or/and
PSA_WANT_KEY_TYPE_ECC_PUBLIC_KEY is enabled. 
It needs to be fixed in upstream for MDK
*/
#ifndef MBEDTLS_PK_C
#define MBEDTLS_PK_C
#endif

#ifdef __cplusplus
}
#endif /* __cplusplus */

#endif /* PLATFORM_PSA_HW_ACCEL_H */