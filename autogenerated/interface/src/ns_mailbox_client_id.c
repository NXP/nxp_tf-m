/*
 * Copyright (c) 2024, Arm Limited. All rights reserved.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 *
 */
/***********  WARNING: This is an auto-generated file. Do not edit!  ***********/
#include <stddef.h>
#include "ns_mailbox_client_id.h"
#include "tfm_peripherals_def.h"

/* Non-secure client ID range for Mailbox NS Agent IRQs */
const struct tfm_ns_mailbox_client_id_info ns_mailbox_client_id_info[] = {
    /******** TFM_NS_MAILBOX_AGENT ********/
    {
        .source =            MAILBOX_IRQ,
        .client_id_base =    MAILBOX_IRQ_CLIENT_ID_BASE,
        .client_id_limit =   MAILBOX_IRQ_CLIENT_ID_LIMIT,
    },
};

/*
 * List of owners of non-secure client ID ranges.
 * Each element in ns_mailbox_client_id_range_owner[] is the owner of the
 * corresponding element in ns_mailbox_client_id_info[].
 */
void *ns_mailbox_client_id_range_owner[1] = {NULL};
