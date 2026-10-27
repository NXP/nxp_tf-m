/*
 * Copyright 2026 NXP
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

#ifndef TFM_NS_TEST_COMPAT_H
#define TFM_NS_TEST_COMPAT_H

#include "tfm_log_raw.h"

/*
 * The default non-secure test application expects LOG_MSG(), but another
 * test_log.h can be selected first because of overlapping include paths.
 */
#ifndef LOG_MSG
#define LOG_MSG(...) tfm_log_printf(__VA_ARGS__)
#endif

#endif /* TFM_NS_TEST_COMPAT_H */