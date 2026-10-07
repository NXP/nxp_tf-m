/*
 * Copyright (c) 2018-2022, Arm Limited. All rights reserved.
 * Copyright 2023-2026 NXP
 *
 * SPDX-License-Identifier: BSD-3-Clause
 *
 */

/* NOTE: For the security of the protected storage system, the bootloader
 * rollback protection, and the protection of cryptographic material it is
 * CRITICAL to use an internal (in-die) persistent memory for the implementation
 * of the OTP_NV_COUNTERS flash area (see flash_otp_nv_layout.c).
 */

#include "tfm_plat_nv_counters.h"
#include "fsl_romapi_otp.h"

#include <string.h>
#include "psa_manifest/pid.h"

/* ---------------------------------------------------------------------------
 * RAM emulation of OCOTP fuses.
 *
 * Define OCOTP_NV_COUNTERS_RAM_EMULATION to use a RAM array instead of real
 * OTP fuses. This is the default for development/testing. Remove the define
 * (or set to 0) only when real OTP writes are intentional - see the #error
 * guard in the real-fuse path below.
 * --------------------------------------------------------------------------*/
//#define OCOTP_NV_COUNTERS_RAM_EMULATION

#ifdef OCOTP_NV_COUNTERS_RAM_EMULATION

/* Number of fuses (each holding 16 usable bits) allocated per counter type. */
#define OTP_NV_COUNTER_PS_FUSE_COUNT    (32u)  /* 32 fuses * 16 bits = 512 count max */
#define OTP_NV_COUNTER_ITS_FUSE_COUNT   (16u)  /* 16 fuses * 16 bits = 256 count max */
#define OTP_NV_COUNTER_BL2_FUSE_COUNT   (16u)  /* 16 fuses * 16 bits = 256 count max */

/* In RAM emulation the fuse array size is derived from the counter definitions.
 * In real HW it is the other way around: HW offers a fixed number of fuses
 * which are then distributed among counters. */
#define OTP_NV_COUNTER_FUSES_START_INDEX (0u)
#define OTP_NV_COUNTER_FUSES_COUNT       (3u * OTP_NV_COUNTER_PS_FUSE_COUNT  + \
                                          2u * OTP_NV_COUNTER_ITS_FUSE_COUNT + \
                                          4u * OTP_NV_COUNTER_BL2_FUSE_COUNT)

#else /* OCOTP_NV_COUNTERS_RAM_EMULATION */

/* Real OCOTP fuse layout for RW61x.
 * Fuses start at index 404, 16 fuses total available. */
#define OTP_NV_COUNTER_FUSES_START_INDEX (404u)
#define OTP_NV_COUNTER_FUSES_COUNT       (16u)

/* 3 PS counters * 4 fuses = 12 fuses used for PS. */
#define OTP_NV_COUNTER_PS_FUSE_COUNT    (4u)
/* 2 ITS counters * 2 fuses = 4 fuses used for ITS. */
#define OTP_NV_COUNTER_ITS_FUSE_COUNT   (2u)
/* BL2 not supported on real fuses in this layout - see #error below. */

#endif /* OCOTP_NV_COUNTERS_RAM_EMULATION */

/* ---------------------------------------------------------------------------
 * Fuse index layout - derived from start index and per-counter fuse counts.
 * Order: PS_0, PS_1, PS_2, ITS_0, ITS_1, BL2_0, BL2_1, BL2_2, BL2_3
 * --------------------------------------------------------------------------*/
#define OTP_NV_COUNTER_PS_0_FUSE_START  (OTP_NV_COUNTER_FUSES_START_INDEX)
#define OTP_NV_COUNTER_PS_0_FUSE_COUNT  OTP_NV_COUNTER_PS_FUSE_COUNT
#define OTP_NV_COUNTER_PS_1_FUSE_START  (OTP_NV_COUNTER_PS_0_FUSE_START + OTP_NV_COUNTER_PS_0_FUSE_COUNT)
#define OTP_NV_COUNTER_PS_1_FUSE_COUNT  OTP_NV_COUNTER_PS_FUSE_COUNT
#define OTP_NV_COUNTER_PS_2_FUSE_START  (OTP_NV_COUNTER_PS_1_FUSE_START + OTP_NV_COUNTER_PS_1_FUSE_COUNT)
#define OTP_NV_COUNTER_PS_2_FUSE_COUNT  OTP_NV_COUNTER_PS_FUSE_COUNT

#define OTP_NV_COUNTER_ITS_0_FUSE_START (OTP_NV_COUNTER_PS_2_FUSE_START + OTP_NV_COUNTER_PS_2_FUSE_COUNT)
#define OTP_NV_COUNTER_ITS_0_FUSE_COUNT OTP_NV_COUNTER_ITS_FUSE_COUNT
#define OTP_NV_COUNTER_ITS_1_FUSE_START (OTP_NV_COUNTER_ITS_0_FUSE_START + OTP_NV_COUNTER_ITS_0_FUSE_COUNT)
#define OTP_NV_COUNTER_ITS_1_FUSE_COUNT OTP_NV_COUNTER_ITS_FUSE_COUNT

#if defined(BL2)
#define OTP_NV_COUNTER_BL2_0_FUSE_START (OTP_NV_COUNTER_ITS_1_FUSE_START + OTP_NV_COUNTER_ITS_1_FUSE_COUNT)
#define OTP_NV_COUNTER_BL2_0_FUSE_COUNT OTP_NV_COUNTER_BL2_FUSE_COUNT
#define OTP_NV_COUNTER_BL2_1_FUSE_START (OTP_NV_COUNTER_BL2_0_FUSE_START + OTP_NV_COUNTER_BL2_0_FUSE_COUNT)
#define OTP_NV_COUNTER_BL2_1_FUSE_COUNT OTP_NV_COUNTER_BL2_FUSE_COUNT
#define OTP_NV_COUNTER_BL2_2_FUSE_START (OTP_NV_COUNTER_BL2_1_FUSE_START + OTP_NV_COUNTER_BL2_1_FUSE_COUNT)
#define OTP_NV_COUNTER_BL2_2_FUSE_COUNT OTP_NV_COUNTER_BL2_FUSE_COUNT
#define OTP_NV_COUNTER_BL2_3_FUSE_START (OTP_NV_COUNTER_BL2_2_FUSE_START + OTP_NV_COUNTER_BL2_2_FUSE_COUNT)
#define OTP_NV_COUNTER_BL2_3_FUSE_COUNT OTP_NV_COUNTER_BL2_FUSE_COUNT
#endif /* BL2 */

#define OTP_COUNTER_MAX_SIZE 128u
#define NV_COUNTER_SIZE      4u

/* ---------------------------------------------------------------------------
 * Fuse read/write abstraction
 * --------------------------------------------------------------------------*/
#ifdef OCOTP_NV_COUNTERS_RAM_EMULATION

static uint32_t emulated_fuses[OTP_NV_COUNTER_FUSES_COUNT] = {0};

static status_t read_fuse(uint32_t fuse_idx, uint32_t *fuse_value)
{
    uint32_t offset = fuse_idx - OTP_NV_COUNTER_FUSES_START_INDEX;
    *fuse_value     = emulated_fuses[offset];
    return kStatus_Success;
}

static status_t write_fuse(uint32_t fuse_idx, uint32_t fuse_value)
{
    uint32_t offset         = fuse_idx - OTP_NV_COUNTER_FUSES_START_INDEX;
    emulated_fuses[offset] |= fuse_value; /* OTP semantics: bits can only be set, never cleared */
    return kStatus_Success;
}

#else /* OCOTP_NV_COUNTERS_RAM_EMULATION */

#error "THIS WILL ENABLE REAL OTP WRITES - remove this error only if you intend to burn fuses!"

static status_t read_fuse(uint32_t fuse_idx, uint32_t *fuse_value)
{
    return otp_fuse_read(fuse_idx, fuse_value);
}

static status_t write_fuse(uint32_t fuse_idx, uint32_t fuse_value)
{
    return otp_fuse_program(fuse_idx, fuse_value);
}

#endif /* OCOTP_NV_COUNTERS_RAM_EMULATION */

/* ---------------------------------------------------------------------------
 * Internal helpers
 * --------------------------------------------------------------------------*/

/**
 * @brief Map a TFM NV counter ID to its fuse start index and fuse count.
 */
static enum tfm_plat_err_t get_fuses_for_nv_counter(uint32_t id,
                                                     uint32_t *start_fuse,
                                                     uint32_t *fuse_count)
{
    assert(start_fuse != NULL);
    assert(fuse_count != NULL);

    switch (id)
    {
#ifdef TFM_PARTITION_PROTECTED_STORAGE
        case PLAT_NV_COUNTER_PS_0:
            *start_fuse = OTP_NV_COUNTER_PS_0_FUSE_START;
            *fuse_count = OTP_NV_COUNTER_PS_0_FUSE_COUNT;
            break;
        case PLAT_NV_COUNTER_PS_1:
            *start_fuse = OTP_NV_COUNTER_PS_1_FUSE_START;
            *fuse_count = OTP_NV_COUNTER_PS_1_FUSE_COUNT;
            break;
        case PLAT_NV_COUNTER_PS_2:
            *start_fuse = OTP_NV_COUNTER_PS_2_FUSE_START;
            *fuse_count = OTP_NV_COUNTER_PS_2_FUSE_COUNT;
            break;
#endif /* TFM_PARTITION_PROTECTED_STORAGE */

#if defined(TFM_PARTITION_INTERNAL_TRUSTED_STORAGE) && !defined(PLATFORM_DEFAULT_NV_COUNTERS)
        case PLAT_NV_COUNTER_ITS_0:
            *start_fuse = OTP_NV_COUNTER_ITS_0_FUSE_START;
            *fuse_count = OTP_NV_COUNTER_ITS_0_FUSE_COUNT;
            break;
        case PLAT_NV_COUNTER_ITS_1:
            *start_fuse = OTP_NV_COUNTER_ITS_1_FUSE_START;
            *fuse_count = OTP_NV_COUNTER_ITS_1_FUSE_COUNT;
            break;
#endif /* TFM_PARTITION_INTERNAL_TRUSTED_STORAGE && !PLATFORM_DEFAULT_NV_COUNTERS */

#if defined(BL2)
        case PLAT_NV_COUNTER_BL2_0:
            *start_fuse = OTP_NV_COUNTER_BL2_0_FUSE_START;
            *fuse_count = OTP_NV_COUNTER_BL2_0_FUSE_COUNT;
            break;
        case PLAT_NV_COUNTER_BL2_1:
            *start_fuse = OTP_NV_COUNTER_BL2_1_FUSE_START;
            *fuse_count = OTP_NV_COUNTER_BL2_1_FUSE_COUNT;
            break;
        case PLAT_NV_COUNTER_BL2_2:
            *start_fuse = OTP_NV_COUNTER_BL2_2_FUSE_START;
            *fuse_count = OTP_NV_COUNTER_BL2_2_FUSE_COUNT;
            break;
        case PLAT_NV_COUNTER_BL2_3:
            *start_fuse = OTP_NV_COUNTER_BL2_3_FUSE_START;
            *fuse_count = OTP_NV_COUNTER_BL2_3_FUSE_COUNT;
            break;
#endif /* BL2 */

        default:
            return TFM_PLAT_ERR_INVALID_INPUT;
    }
    return TFM_PLAT_ERR_SUCCESS;
}

/**
 * @brief Count the number of set bits (from LSB) in the fuse range.
 *        Counting stops at the first zero bit - this implements the
 *        monotonic counter semantic (once a bit is set it stays set).
 */
static enum tfm_plat_err_t count_set_fuse_bits(uint32_t start_fuse,
                                               uint32_t fuse_count,
                                               uint32_t *val)
{
    uint32_t end_fuse = start_fuse + fuse_count;

#ifndef OCOTP_NV_COUNTERS_RAM_EMULATION
    status_t otp_status = otp_init(DEFAULT_SYSTEM_CLOCK);
    if (kStatus_Success != otp_status)
    {
        return TFM_PLAT_ERR_SYSTEM_ERR;
    }
#endif

    *val = 0u;
    for (uint32_t fuse_idx = start_fuse; fuse_idx < end_fuse; fuse_idx++)
    {
        uint32_t fuse_value = 0u;
        status_t status     = read_fuse(fuse_idx, &fuse_value);
        if (kStatus_Success != status)
        {
            return TFM_PLAT_ERR_SYSTEM_ERR;
        }

        for (uint32_t bit_idx = 0u; bit_idx < 16u; bit_idx++)
        {
            if ((fuse_value & (1u << bit_idx)) == 0u)
            {
                /* First zero bit found - counter value is the number of set bits so far. */
                return TFM_PLAT_ERR_SUCCESS;
            }
            *val += 1u;
        }
    }
    return TFM_PLAT_ERR_SUCCESS;
}

/**
 * @brief Write fuse bits to represent the given counter value.
 *        Sets bits from LSB upward across fuses until 'val' bits are set.
 */
static enum tfm_plat_err_t set_counter_fuse_bits(uint32_t start_fuse,
                                                 uint32_t fuse_count,
                                                 uint32_t val)
{
    /* Each OCOTP fuse word has 16 usable bits. */
    if (val > (fuse_count * 16u))
    {
        return TFM_PLAT_ERR_INVALID_INPUT;
    }

#ifndef OCOTP_NV_COUNTERS_RAM_EMULATION
    status_t otp_status = otp_init(DEFAULT_SYSTEM_CLOCK);
    if (kStatus_Success != otp_status)
    {
        return TFM_PLAT_ERR_SYSTEM_ERR;
    }
#endif

    uint32_t end_fuse        = start_fuse + fuse_count;
    uint32_t overall_bit_idx = 0u;

    for (uint32_t fuse_idx = start_fuse; fuse_idx < end_fuse; fuse_idx++)
    {
        uint32_t fuse_value_to_write = 0u;
        for (uint32_t bit_idx = 0u; (bit_idx < 16u) && (val > overall_bit_idx); bit_idx++)
        {
            fuse_value_to_write |= (1u << bit_idx);
            overall_bit_idx++;
        }

        uint32_t read_fuse_value = 0u;
        status_t status          = read_fuse(fuse_idx, &read_fuse_value);
        if (kStatus_Success != status)
        {
            return TFM_PLAT_ERR_SYSTEM_ERR;
        }

        /* Only write if the fuse word needs updating. */
        if (read_fuse_value != fuse_value_to_write)
        {
            status = write_fuse(fuse_idx, fuse_value_to_write);
            if (kStatus_Success != status)
            {
                return TFM_PLAT_ERR_SYSTEM_ERR;
            }
        }
    }
    return TFM_PLAT_ERR_SUCCESS;
}

static enum tfm_plat_err_t read_nv_counter_otp(uint32_t id,
                                               uint32_t size,
                                               uint8_t *val)
{
    assert(size >= sizeof(uint32_t));
    assert(val != NULL);

    uint32_t start_fuse = 0u;
    uint32_t fuse_count = 0u;

    enum tfm_plat_err_t err = get_fuses_for_nv_counter(id, &start_fuse, &fuse_count);
    if (err != TFM_PLAT_ERR_SUCCESS)
    {
        return err;
    }

    return count_set_fuse_bits(start_fuse, fuse_count, (uint32_t *)val);
}

static enum tfm_plat_err_t set_nv_counter_otp(uint32_t id, uint32_t value)
{
    uint32_t original_value = 0u;

    enum tfm_plat_err_t err = read_nv_counter_otp(id, sizeof(original_value),
                                                   (uint8_t *)&original_value);
    if (err != TFM_PLAT_ERR_SUCCESS)
    {
        return err;
    }

    if (original_value > value)
    {
        return TFM_PLAT_ERR_INVALID_INPUT;
    }
    if (original_value == value)
    {
        return TFM_PLAT_ERR_SUCCESS; /* Already at target value, nothing to do. */
    }

    uint32_t start_fuse = 0u;
    uint32_t fuse_count = 0u;
    err = get_fuses_for_nv_counter(id, &start_fuse, &fuse_count);
    if (err != TFM_PLAT_ERR_SUCCESS)
    {
        return err;
    }

    status_t status = set_counter_fuse_bits(start_fuse, fuse_count, value);
    if (kStatus_Success != status)
    {
        return TFM_PLAT_ERR_SYSTEM_ERR;
    }

    return TFM_PLAT_ERR_SUCCESS;
}

/* ---------------------------------------------------------------------------
 * Public TFM platform NV counter API
 * --------------------------------------------------------------------------*/

enum tfm_plat_err_t tfm_plat_init_nv_counter(void)
{
    return TFM_PLAT_ERR_SUCCESS;
}

enum tfm_plat_err_t tfm_plat_read_nv_counter(enum tfm_nv_counter_t counter_id,
                                             uint32_t size,
                                             uint8_t *val)
{
    if (size != NV_COUNTER_SIZE)
    {
        return TFM_PLAT_ERR_SYSTEM_ERR;
    }

    switch ((uint32_t)counter_id)
    {
#ifdef TFM_PARTITION_PROTECTED_STORAGE
        case PLAT_NV_COUNTER_PS_0:
            return read_nv_counter_otp(PLAT_NV_COUNTER_PS_0, size, val);
        case PLAT_NV_COUNTER_PS_1:
            return read_nv_counter_otp(PLAT_NV_COUNTER_PS_1, size, val);
        case PLAT_NV_COUNTER_PS_2:
            return read_nv_counter_otp(PLAT_NV_COUNTER_PS_2, size, val);
#endif /* TFM_PARTITION_PROTECTED_STORAGE */

#if defined(TFM_PARTITION_INTERNAL_TRUSTED_STORAGE) && !defined(PLATFORM_DEFAULT_NV_COUNTERS)
        case PLAT_NV_COUNTER_ITS_0:
            return read_nv_counter_otp(PLAT_NV_COUNTER_ITS_0, size, val);
        case PLAT_NV_COUNTER_ITS_1:
            return read_nv_counter_otp(PLAT_NV_COUNTER_ITS_1, size, val);
#endif /* TFM_PARTITION_INTERNAL_TRUSTED_STORAGE && !PLATFORM_DEFAULT_NV_COUNTERS */

#if defined(BL2)
        case PLAT_NV_COUNTER_BL2_0:
            return read_nv_counter_otp(PLAT_NV_COUNTER_BL2_0, size, val);
        case PLAT_NV_COUNTER_BL2_1:
            return read_nv_counter_otp(PLAT_NV_COUNTER_BL2_1, size, val);
        case PLAT_NV_COUNTER_BL2_2:
            return read_nv_counter_otp(PLAT_NV_COUNTER_BL2_2, size, val);
        case PLAT_NV_COUNTER_BL2_3:
            return read_nv_counter_otp(PLAT_NV_COUNTER_BL2_3, size, val);
#endif /* BL2 */

#if defined(BL1) && defined(PLATFORM_DEFAULT_BL1)
#error "BL1 NV counter not supported on RW61x"
#endif

#if (PLATFORM_NS_NV_COUNTERS > 0)
#error "NS NV counters not supported on RW61x"
#endif

        default:
            return TFM_PLAT_ERR_UNSUPPORTED;
    }
}

enum tfm_plat_err_t tfm_plat_set_nv_counter(enum tfm_nv_counter_t counter_id,
                                            uint32_t value)
{
    uint32_t new_value = 0u;
    enum tfm_plat_err_t err;

    switch ((uint32_t)counter_id)
    {
#ifdef TFM_PARTITION_PROTECTED_STORAGE
        case PLAT_NV_COUNTER_PS_0:
            err = set_nv_counter_otp(PLAT_NV_COUNTER_PS_0, value);
            break;
        case PLAT_NV_COUNTER_PS_1:
            err = set_nv_counter_otp(PLAT_NV_COUNTER_PS_1, value);
            break;
        case PLAT_NV_COUNTER_PS_2:
            err = set_nv_counter_otp(PLAT_NV_COUNTER_PS_2, value);
            break;
#endif /* TFM_PARTITION_PROTECTED_STORAGE */

#if defined(TFM_PARTITION_INTERNAL_TRUSTED_STORAGE) && !defined(PLATFORM_DEFAULT_NV_COUNTERS)
        case PLAT_NV_COUNTER_ITS_0:
            err = set_nv_counter_otp(PLAT_NV_COUNTER_ITS_0, value);
            break;
        case PLAT_NV_COUNTER_ITS_1:
            err = set_nv_counter_otp(PLAT_NV_COUNTER_ITS_1, value);
            break;
#endif /* TFM_PARTITION_INTERNAL_TRUSTED_STORAGE && !PLATFORM_DEFAULT_NV_COUNTERS */

#if defined(BL2)
        case PLAT_NV_COUNTER_BL2_0:
            err = set_nv_counter_otp(PLAT_NV_COUNTER_BL2_0, value);
            break;
        case PLAT_NV_COUNTER_BL2_1:
            err = set_nv_counter_otp(PLAT_NV_COUNTER_BL2_1, value);
            break;
        case PLAT_NV_COUNTER_BL2_2:
            err = set_nv_counter_otp(PLAT_NV_COUNTER_BL2_2, value);
            break;
        case PLAT_NV_COUNTER_BL2_3:
            err = set_nv_counter_otp(PLAT_NV_COUNTER_BL2_3, value);
            break;
#endif /* BL2 */

        default:
            return TFM_PLAT_ERR_UNSUPPORTED;
    }

    if (err != TFM_PLAT_ERR_SUCCESS)
    {
        return err;
    }

    /* Readback verification - confirm the write took effect. */
    err = tfm_plat_read_nv_counter(counter_id, sizeof(new_value), (uint8_t *)&new_value);
    if (err != TFM_PLAT_ERR_SUCCESS)
    {
        return err;
    }

    if (new_value != value)
    {
        return TFM_PLAT_ERR_SYSTEM_ERR;
    }

    return TFM_PLAT_ERR_SUCCESS;
}

enum tfm_plat_err_t tfm_plat_increment_nv_counter(enum tfm_nv_counter_t counter_id)
{
    uint32_t security_cnt;
    enum tfm_plat_err_t err;

    err = tfm_plat_read_nv_counter(counter_id, sizeof(security_cnt),
                                   (uint8_t *)&security_cnt);
    if (err != TFM_PLAT_ERR_SUCCESS)
    {
        return err;
    }

    if (security_cnt == UINT32_MAX)
    {
        return TFM_PLAT_ERR_MAX_VALUE;
    }

    return tfm_plat_set_nv_counter(counter_id, security_cnt + 1u);
}

/* ---------------------------------------------------------------------------
 * TF-M 2.3.1 new API: permissions check and NS counter index mapping
 * --------------------------------------------------------------------------*/

enum tfm_plat_err_t tfm_plat_nv_counter_permissions_check(int32_t client_id,
                                                          enum tfm_nv_counter_t nv_counter_no,
                                                          bool is_read)
{
    (void)is_read;

    switch (nv_counter_no)
    {
#ifdef TFM_PARTITION_PROTECTED_STORAGE
        case PLAT_NV_COUNTER_PS_0:
        case PLAT_NV_COUNTER_PS_1:
        case PLAT_NV_COUNTER_PS_2:
            if (client_id == TFM_SP_PS)
            {
                return TFM_PLAT_ERR_SUCCESS;
            }
            return TFM_PLAT_ERR_UNSUPPORTED;
#endif /* TFM_PARTITION_PROTECTED_STORAGE */

#if defined(TFM_PARTITION_INTERNAL_TRUSTED_STORAGE) && !defined(PLATFORM_DEFAULT_NV_COUNTERS)
        case PLAT_NV_COUNTER_ITS_0:
        case PLAT_NV_COUNTER_ITS_1:
            if (client_id == TFM_SP_ITS)
            {
                return TFM_PLAT_ERR_SUCCESS;
            }
            return TFM_PLAT_ERR_UNSUPPORTED;
#endif /* TFM_PARTITION_INTERNAL_TRUSTED_STORAGE && !PLATFORM_DEFAULT_NV_COUNTERS */

        case PLAT_NV_COUNTER_NS_0:
        case PLAT_NV_COUNTER_NS_1:
        case PLAT_NV_COUNTER_NS_2:
            if (client_id < 0)
            {
                return TFM_PLAT_ERR_SUCCESS;
            }
            return TFM_PLAT_ERR_UNSUPPORTED;

        default:
            return TFM_PLAT_ERR_UNSUPPORTED;
    }
}

enum tfm_plat_err_t tfm_plat_ns_counter_idx_to_nv_counter(uint32_t ns_counter_idx,
                                                          enum tfm_nv_counter_t *counter_id)
{
    if ((ns_counter_idx > 2u) || (counter_id == NULL))
    {
        return TFM_PLAT_ERR_INVALID_INPUT;
    }

    *counter_id = (enum tfm_nv_counter_t)(PLAT_NV_COUNTER_NS_0 + ns_counter_idx);

    return TFM_PLAT_ERR_SUCCESS;
}