/*
 * Copyright (c) 2024, Arm Limited. All rights reserved.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 *
 */
/***********  WARNING: This is an auto-generated file. Do not edit!  ***********/

#ifndef __NS_AGENT_MAILBOX_SIGNAL_UTILS_H__
#define __NS_AGENT_MAILBOX_SIGNAL_UTILS_H__

#include <stdbool.h>
#include <stdint.h>
#include "psa_manifest/ns_agent_mailbox.h"
#include "psa/service.h"

#ifdef __cplusplus
extern "C" {
#endif

/**********************************************************************/
/* Defines the handling of NS Agent Mailbox signals                   */
/**********************************************************************/

#define DUMMY_SIGNAL        (psa_signal_t)0x0
#define MAILBOX_SIGNALS     ( \
                             MAILBOX_INTERRUPT_SIGNAL | \
                             DUMMY_SIGNAL)

static inline void mailbox_enable_interrupts(void)
{
    psa_irq_enable(MAILBOX_INTERRUPT_SIGNAL);
}

static inline bool mailbox_signal_is_active(psa_signal_t signals)
{
    if (signals & MAILBOX_SIGNALS) {
        return true;
    }

    return false;
}

static psa_signal_t mailbox_signal_get_active(psa_signal_t signals)
{
    if (signals & MAILBOX_INTERRUPT_SIGNAL) {
        return MAILBOX_INTERRUPT_SIGNAL;
    }

    return DUMMY_SIGNAL;
}

#ifdef __cplusplus
}
#endif

#endif /* NS_AGENT_MAILBOX_SIGNAL_UTILS_H__ */
