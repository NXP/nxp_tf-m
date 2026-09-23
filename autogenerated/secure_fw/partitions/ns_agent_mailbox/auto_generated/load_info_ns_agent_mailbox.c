/*
 * SPDX-FileCopyrightText: Copyright The TrustedFirmware-M Contributors
 * Copyright (c) 2021-2023 Cypress Semiconductor Corporation (an Infineon
 * company) or an affiliate of Cypress Semiconductor Corporation. All rights
 * reserved.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 *
 */

/***********  WARNING: This is an auto-generated file. Do not edit!  ***********/

#include <stdint.h>
#include <stddef.h>
#include "config_tfm.h"
#include "region.h"
#include "region_defs.h"
#include "spm.h"
#include "load/interrupt_defs.h"
#include "load/partition_defs.h"
#include "load/service_defs.h"
#include "load/asset_defs.h"
#include "ns_mailbox_client_id.h"
#include "tfm_peripherals_def.h"
#include "psa_manifest/pid.h"
#include "psa_manifest/sid.h"
#include "psa_manifest/ns_agent_mailbox.h"

#define TFM_NS_MAILBOX_AGENT_NDEPS                              (0)
#define TFM_NS_MAILBOX_AGENT_NSERVS                             (1)
#if TFM_ISOLATION_LEVEL == 3
#define TFM_NS_MAILBOX_AGENT_NASSETS                            (0 + 1)
#else
#define TFM_NS_MAILBOX_AGENT_NASSETS                            (0)
#endif
#define TFM_NS_MAILBOX_AGENT_NIRQS                              (1)

/* Memory region declaration */
#if TFM_ISOLATION_LEVEL == 3
REGION_DECLARE(Image$$, PT_TFM_NS_MAILBOX_AGENT_PRIVATE, _DATA_START$$Base);
REGION_DECLARE(Image$$, PT_TFM_NS_MAILBOX_AGENT_PRIVATE, _DATA_END$$Base);
#endif

extern uint8_t tfm_ns_mailbox_agent_stack[];

/* Entrypoint function declaration */
extern void ns_agent_mailbox_entry(void);

/* Interrupt init functions */
extern enum tfm_hal_status_t mailbox_irq_init(void *p_pt,
                                                            const struct irq_load_info_t *p_ildi);

/* partition load info type definition */
struct partition_tfm_ns_mailbox_agent_load_info_t {
    /* common length load data */
    struct partition_load_info_t    load_info;
    /* per-partition variable length load data */
    uintptr_t                       stack_addr;
    uintptr_t                       heap_addr;
    struct service_load_info_t      services[TFM_NS_MAILBOX_AGENT_NSERVS];
#if TFM_ISOLATION_LEVEL == 3
    struct asset_desc_t             assets[TFM_NS_MAILBOX_AGENT_NASSETS];
#else
#endif
    struct irq_load_info_t          irqs[TFM_NS_MAILBOX_AGENT_NIRQS];
} __attribute__((aligned(4)));

/* Partition load, deps, service load data. Put to a dedicated section. */
#if defined(__ICCARM__)
#pragma location = ".part_load"
__root
#endif /* __ICCARM__ */
const struct partition_tfm_ns_mailbox_agent_load_info_t tfm_ns_mailbox_agent_load
    __attribute__((used, section(".part_load"))) = {
    .load_info = {
        .psa_ff_ver                 = 0x0101 | PARTITION_INFO_MAGIC,
        .pid                        = TFM_NS_MAILBOX_AGENT,
        .flags                      = 0
                                    | PARTITION_MODEL_IPC
                                    | PARTITION_MODEL_PSA_ROT
                                    | PARTITION_NS_AGENT_MB
                                    | PARTITION_PRI_LOW,
        .entry                      = ENTRY_TO_POSITION(ns_agent_mailbox_entry),
        .stack_size                 = NS_AGENT_MAILBOX_STACK_SIZE,
        .heap_size                  = 0,
        .ndeps                      = TFM_NS_MAILBOX_AGENT_NDEPS,
        .nservices                  = TFM_NS_MAILBOX_AGENT_NSERVS,
        .nassets                    = TFM_NS_MAILBOX_AGENT_NASSETS,
        .nirqs                      = TFM_NS_MAILBOX_AGENT_NIRQS,
        .client_id_base             = -0x0400ffff,
        .client_id_limit            = -0x04000000,
        .load_order                 = 32513,
    },
    .stack_addr                     = (uintptr_t)tfm_ns_mailbox_agent_stack,
    .heap_addr                      = 0,
    .services = {
        {
            .name_strid             = STRING_PTR_TO_STRID("NS_AGENT_MBOX_PROCESS_NEW_MSG"),
            .sfn                    = 0,
            .signal                 = NS_AGENT_MBOX_PROCESS_NEW_MSG_SIGNAL,

            .sid                    = 0x0000F901,
            .flags                  = 0
                                    | SERVICE_FLAG_NS_ACCESSIBLE
                                    | SERVICE_FLAG_STATELESS | 0x1d
                                    | SERVICE_VERSION_POLICY_STRICT,
            .version                = 1,
        },
    },
#if TFM_ISOLATION_LEVEL == 3
    .assets                         = {
        {
            .mem.start              = (uintptr_t)&REGION_NAME(Image$$, PT_TFM_NS_MAILBOX_AGENT_PRIVATE, _DATA_START$$Base),
            .mem.limit              = (uintptr_t)&REGION_NAME(Image$$, PT_TFM_NS_MAILBOX_AGENT_PRIVATE, _DATA_END$$Base),
            .attr                   = ASSET_ATTR_READ_WRITE,
        },
    },
#else
#endif
    .irqs = {
        {
            .init = mailbox_irq_init,
            .flih_func = 0,
            .pid = TFM_NS_MAILBOX_AGENT,
            .source = MAILBOX_IRQ,
            .signal = MAILBOX_INTERRUPT_SIGNAL,
            .client_id_base = MAILBOX_IRQ_CLIENT_ID_BASE,
            .client_id_limit = MAILBOX_IRQ_CLIENT_ID_LIMIT,
            .mbox_flags = MBOX_IRQ_FLAGS_NONE,
        },
    },
};

/* Placeholder for partition and service runtime space. Do not reference it. */
#if defined(__ICCARM__)
#pragma location=".bss.part_runtime"
__root
#endif /* __ICCARM__ */
static struct partition_t tfm_ns_mailbox_agent_partition_runtime_item
    __attribute__((used, section(".bss.part_runtime")));
#if defined(__ICCARM__)
#pragma location = ".bss.serv_runtime"
__root
#endif /* __ICCARM__ */
static struct service_t tfm_ns_mailbox_agent_service_runtime_item[TFM_NS_MAILBOX_AGENT_NSERVS]
    __attribute__((used, section(".bss.serv_runtime")));


