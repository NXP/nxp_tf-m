#-------------------------------------------------------------------------------
# SPDX-FileCopyrightText: Copyright The TrustedFirmware-M Contributors
# Copyright 2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
#-------------------------------------------------------------------------------

if (TFM_PLATFORM_NXP_HAL_FILE_PATH STREQUAL "LOCAL")
    set(NXP_HAL_FILE_PATH ${PLATFORM_DIR}/ext/target/nxp)
else()
    set(NXP_HAL_FILE_PATH ${TFM_PLATFORM_NXP_HAL_FILE_PATH})
endif()

# select the NXP HE accelerator source path. currently hardcoded for zephyr use
#if (TFM_PLATFORM_NXP_HW_ACCEL_SOURCE_PATH STREQUAL "LOCAL")
#    set(NXP_HAL_FILE_PATH ${PLATFORM_DIR}/ext/target/nxp)
#else()
    set(NXP_HW_ACCEL_SGI_PKC_PATH ${TF_PSA_CRYPTO_PATH}/../)
#endif()

get_filename_component(NXP_HW_ACCEL_ELS_PKC_PATH
    "${TF_PSA_CRYPTO_PATH}/.."
    REALPATH
)
############################ Crypto Service ####################################
if(TFM_PARTITION_CRYPTO)

    # include sgi_pkc and psa_crypto_driver libraries. 
    add_subdirectory(${NXP_HW_ACCEL_SGI_PKC_PATH}sgi_pkc/cmake sgi_pkc)
    add_subdirectory(${NXP_HW_ACCEL_SGI_PKC_PATH}psa_crypto_driver psa_crypto_driver)
        
    target_sources(crypto_service_crypto_hw
        PRIVATE
            ${PLATFORM_DIR}/ext/target/${TFM_PLATFORM}/accelerator/dummy.c
    )
    
	# expose psa_crypto_driver_sgi_pkc headers
    target_include_directories(crypto_service_crypto_hw
        PUBLIC
            # crypto_service_tfpsacrypto does not link against PsaCryptoDriverSgiPkc directly, but we need to include it's
            # header files to have the function declarations, typedefs and defines available.
            # Those directories are declared in the included library cmake file and can be used here:
            "$<TARGET_PROPERTY:McuxPsaCryptoDriverSgiPkc,INTERFACE_INCLUDE_DIRECTORIES>"
    )
    
    target_include_directories(crypto_service_tfpsacrypto
        PUBLIC
            # crypto_service_tfpsacrypto does not link against PsaCryptoDriverSgiPkc directly, but we need to include it's
            # header files to have the function declarations, typedefs and defines available.
            # Those directories are declared in the included library cmake file and can be used here:
            "$<TARGET_PROPERTY:McuxPsaCryptoDriverSgiPkc,INTERFACE_INCLUDE_DIRECTORIES>"
    )

    target_include_directories(tfm_psa_rot_partition_crypto
        PUBLIC
            "$<TARGET_PROPERTY:McuxPsaCryptoDriverSgiPkc,INTERFACE_INCLUDE_DIRECTORIES>"
    )

    target_sources(platform_crypto_keys
        PRIVATE
            "${CMAKE_CURRENT_LIST_DIR}/../../common/crypto_key/sgi_based/crypto_keys.c"
    )

    target_compile_options(platform_crypto_keys
        PRIVATE
            ${COMPILER_CMSE_FLAG}
    )

    target_compile_definitions(platform_crypto_keys
        PRIVATE
            $<$<BOOL:${USE_SGI_HUK}>:USE_SGI_HUK>
    )

    target_include_directories(platform_crypto_keys
        PUBLIC
            "${CMAKE_CURRENT_LIST_DIR}/../Device/Include"
            #"${PLATFORM_DIR}/../interface/include/crypto_keys"
            #"${PLATFORM_DIR}/../secure_fw/partitions/crypto/psa_driver_api"
            "${PLATFORM_DIR}/ext/target/nxp/common/Device/Config"
            "${PLATFORM_DIR}/ext/target/nxp/common/Device/Include"
            "${NXP_HAL_FILE_PATH}/frdmmcxw70/Native_Driver"
            "$<TARGET_PROPERTY:McuxSgiPkc,INTERFACE_INCLUDE_DIRECTORIES>"
            "$<TARGET_PROPERTY:McuxPsaCryptoDriverSgiPkc,INTERFACE_INCLUDE_DIRECTORIES>"
    )

    target_link_libraries(platform_crypto_keys
        PRIVATE
            cmsis
            McuxSgiPkc
    )

    target_include_directories(psa_crypto_config
        INTERFACE
            $<BUILD_INTERFACE:${PLATFORM_DIR}/ext/target/${TFM_PLATFORM}/accelerator>
    )

    # TF-M config files need access to crypto accelerator configuration
    target_include_directories(psa_crypto_library_config
        INTERFACE
            "${PLATFORM_DIR}/ext/target/nxp/common"
            "${PLATFORM_DIR}/ext/target/${TFM_PLATFORM}"
    )

    # IMPORTANT:
    # Keep manual include propagation for exported targets instead of PUBLIC linking,
    # otherwise CMake export() fails because TF-M internal targets are not in the export set.
    get_target_property(CMSIS_INCLUDES cmsis INTERFACE_INCLUDE_DIRECTORIES)
    get_target_property(TFM_CONFIG_INCLUDES tfm_config INTERFACE_INCLUDE_DIRECTORIES)
    get_target_property(PLAT_COMMON_INCLUDES platform_common_interface INTERFACE_INCLUDE_DIRECTORIES)
    get_target_property(TFM_NXP_PLATFORM_INCLUDES platform_s INTERFACE_INCLUDE_DIRECTORIES)
    
    target_include_directories(McuxSgiPkc
        PUBLIC
            ${CMSIS_INCLUDES}
            ${TFM_NXP_PLATFORM_INCLUDES}
    )

    target_include_directories(McuxPsaCryptoDriverSgiPkc
        PUBLIC
            ${TFM_CONFIG_INCLUDES}
            ${PLAT_COMMON_INCLUDES}
    )
    
    target_compile_definitions(McuxPsaCryptoDriverSgiPkc
        PRIVATE
            TFM_SPM_LOG_LEVEL=${TFM_SPM_LOG_LEVEL}
    )

    # building drivers as part of psa-crypto-driver lib due to shi-pkc-init file usage
    target_sources(McuxSgiPkc
      PRIVATE
        #${NXP_HAL_FILE_PATH}/common/Native_Driver/drivers/trng/fsl_trng.c
        #${NXP_HAL_FILE_PATH}/common/Native_Driver/drivers/glikey/fsl_glikey.c
        ${NXP_HAL_FILE_PATH}/common/Native_Driver/drivers/crc/fsl_crc.c
    )

    # building drivers as part of psa-crypto-driver lib due to shi-pkc-init file usage
    target_sources(McuxPsaCryptoDriverSgiPkc
      PRIVATE
        ${NXP_HAL_FILE_PATH}/common/Native_Driver/drivers/trng/fsl_trng.c
        ${NXP_HAL_FILE_PATH}/common/Native_Driver/drivers/glikey/fsl_glikey.c
        ${NXP_HAL_FILE_PATH}/common/Native_Driver/drivers/crc/fsl_crc.c
    )
    target_link_libraries(crypto_service_crypto_hw
        PRIVATE
            crypto_service_tfpsacrypto
            cmsis
            McuxSgiPkc
            McuxPsaCryptoDriverSgiPkc
        PUBLIC
            platform_s
        INTERFACE
            tfm_config
    )

    if(BL2)
        target_link_libraries(platform_bl2
            PRIVATE
                McuxSgiPkc
        )
    endif()

endif()
