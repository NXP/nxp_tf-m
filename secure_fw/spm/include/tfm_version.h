/*
 * SPDX-FileCopyrightText: Copyright The TrustedFirmware-M Contributors
 *
 * SPDX-License-Identifier: BSD-3-Clause
 *
 */

#ifndef __TFM_VERSION_H__
#define __TFM_VERSION_H__

/*
 * Defines for TFM version.
 */
#define TFM_VERSION        2.3.1
#define TFM_VERSION_FULL   v2.3.1

#define VERSTR(x)          #x
#define VERCON(x)          VERSTR(x)

#define VERSION_STR        VERCON(TFM_VERSION)
#define VERSION_FULLSTR    VERCON(TFM_VERSION_FULL)

/*
* Build timestamp.
*
* NXP SDK does not generate this header during the build, so use a
* configurable fallback value.
*/
#ifndef BUILD_TIMESTAMP
#define BUILD_TIMESTAMP __DATE__ " " __TIME__
#endif

#endif /* __TFM_VERSION_H__ */
