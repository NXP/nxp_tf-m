#-------------------------------------------------------------------------------
# SPDX-FileCopyrightText: Copyright The TrustedFirmware-M Contributors
# Copyright 2023-2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
#
#-------------------------------------------------------------------------------

################################## Dependencies ################################
#set(TFM_PLATFORM_NXP_HAL_FILE_PATH      "DOWNLOAD"      CACHE STRING    "Path to the NXP SDK hal (or DOWNLOAD to fetch automatically)")
#set(NXP_SDK_GIT_TAG                     "MCUX_2.15.0"   CACHE STRING    "The version of the NXP MCUXpresso SDK")

############################ Platform ##########################################
#set(PLATFORM_DEFAULT_ATTEST_HAL       OFF         CACHE BOOL      "Use default attest hal implementation.")
set(PLATFORM_DEFAULT_CRYPTO_KEYS       OFF         CACHE BOOL      "Use default crypto keys implementation")

if(BL2)
############################ BL2 ########################################
set(BL2_S_IMAGE_START                  "0x20000"   CACHE STRING    "Base address of the secure image in configuration with BL2")
set(BL2_NS_IMAGE_START                 "0xC0000"   CACHE STRING    "Base address of the non secure image in configuration with BL2")
set(MCUBOOT_IMAGE_NUMBER                2          CACHE STRING    "Whether to combine S and NS into either 1 image, or sign each separately")
set(BL2_HEADER_SIZE     0x400)
set(BL2_TRAILER_SIZE    0x400)
endif()

################################## Platform specific features ################################
set(CONFIG_TFM_USE_TRUSTZONE           ON           CACHE BOOL      "Enable use of TrustZone to transition between NSPE and SPE")
set(TFM_MULTI_CORE_TOPOLOGY            OFF          CACHE BOOL      "Whether to build for a dual-cpu architecture")
set(USE_TFM_EL2GO_DATA_IMPORT_REGION   OFF          CACHE BOOL      "")
set(USE_TFM_WIFI_FLASH_REGION          OFF          CACHE BOOL      "")
set(TFM_RW61X_PM_SUPPORT               OFF          CACHE BOOL      "Enable PM1/PM2/PM3 power management support via platform IOCTL")
set(USE_HARDENED_PLATFORM_INIT         ON           CACHE BOOL      "Use hardening macros for RW61x platform")
set(TFM_RW61X_PM_SUPPORT               ON           CACHE BOOL      "Enable PM1/PM2/PM3 power management support via platform IOCTL")

############################ HW accelerator configurations #########################
set(CRYPTO_HW_ACCELERATOR              ON          CACHE BOOL        "Enable crypto hardware accelerator")

# HW acceleration related configs managed below
if(CRYPTO_HW_ACCELERATOR)
set(CRYPTO_HW_ACCELERATOR_TYPE                "nxp"       CACHE STRING    "The hardware accelerator platform")
set(CONFIG_BUILD_WITH_TFM                     ON         CACHE BOOL      "Introduced configuration flag to be used in HW accel libs cmake")
set(USE_ELS_PKC_HUK                           ON          CACHE BOOL      "Use HUK for RW61x platform via els_pkc")
set(USE_ELS_PKC_IAK                           ON          CACHE BOOL      "Use IAK for RW61x platform via els_pkc")
set(CONFIG_MCUX_PSA_CRYPTO_DRIVER_ELS_PKC     ON          CACHE BOOL      "Use psa-crypto-driver to use HW acceleration via driver wrappers for RW61x platform")
if(CONFIG_MCUX_PSA_CRYPTO_DRIVER_ELS_PKC)
set(CONFIG_EXPORT_MCUX_ELS_PKC_TARGETS        ON          CACHE BOOL      "Enables the export of els_pkc libs during build")
endif()
set(CONFIG_SOC_SERIES_RW6XX                   ON          CACHE BOOL      "Use Configure the RW612 SOC series during tfm builds")
endif()

############################ tf_psa_crypto configurations #########################
##set(TFM_TF_PSA_CRYPTO_PLATFORM_EXTRA_CONFIG_PATH ${CMAKE_CURRENT_LIST_DIR}/accelerator/tfm_psa_crypto_extra_config.h CACHE FILEPATH "Config to append to standard TF-PSA-Crypto config, used by platforms to configure feature support")

############################ Storage configurations #########################

############################ TF-M Profile #########################
set(TFM_PROFILE                        "profile_large"    CACHE STRING "The TF-M profile")
set(TFM_ISOLATION_LEVEL                    2     CACHE STRING "Isolation level")

################################## Adding Platform Specific Partition ################################
set(TFM_EXTRA_MANIFEST_LIST_FILES "${CMAKE_CURRENT_SOURCE_DIR}/platform/ext/target/nxp/frdmrw612/partitions/tfm_manifest_list.yaml;"  CACHE PATH "Path to extra generated file list. Appended to stardard TFM generated file list." FORCE)
set(TFM_EXTRA_PARTITION_PATHS "${CMAKE_CURRENT_SOURCE_DIR}/platform/ext/target/nxp/frdmrw612/partitions/loader_service;"  CACHE PATH "Path to extra generated file list. Appended to stardard TFM generated file list." FORCE)
set(TFM_PARTITION_LOADER_SERVICE       ON          CACHE BOOL      "Enable secure partition for wifi/ble fw loader service")

############################ IPED #########################
set(CONFIG_FLASH_IPED   OFF          CACHE BOOL      "")