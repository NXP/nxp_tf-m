#-------------------------------------------------------------------------------
# SPDX-FileCopyrightText: Copyright The TrustedFirmware-M Contributors
# Copyright 2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
#-------------------------------------------------------------------------------

if (TFM_PLATFORM_NXP_HAL_FILE_PATH STREQUAL "LOCAL")
    set(NXP_HAL_FILE_PATH "${PLATFORM_DIR}/ext/target/nxp")
else()
    set(NXP_HAL_FILE_PATH "${TFM_PLATFORM_NXP_HAL_FILE_PATH}")
endif()

get_filename_component(NXP_HW_ACCEL_ELS_PKC_PATH
    "${TF_PSA_CRYPTO_PATH}/.."
    REALPATH
)

############################ Crypto Service ####################################
if(TFM_PARTITION_CRYPTO)

    # Include ELS/PKC and PSA crypto driver libraries
    add_subdirectory("${NXP_HW_ACCEL_ELS_PKC_PATH}/els_pkc" els_pkc)
    add_subdirectory("${NXP_HW_ACCEL_ELS_PKC_PATH}/psa_crypto_driver" psa_crypto_driver)

    target_sources(crypto_service_crypto_hw
        PRIVATE
            "${PLATFORM_DIR}/ext/target/${TFM_PLATFORM}/accelerator/dummy.c"
    )

    # Expose psa_crypto_driver_els_pkc headers to internal consumers
    target_include_directories(crypto_service_crypto_hw
        PUBLIC
            "$<TARGET_PROPERTY:McuxPsaCryptoDriverElsPkc,INTERFACE_INCLUDE_DIRECTORIES>"
    )

    target_include_directories(crypto_service_tfpsacrypto
        PUBLIC
            "$<TARGET_PROPERTY:McuxPsaCryptoDriverElsPkc,INTERFACE_INCLUDE_DIRECTORIES>"
    )

    # Provide ELS-PKC headers to crypto_service_builtin so the PSA_CRYPTO_DRIVER_ELS_PKC
    # define (set in platform/ext/accelerator/nxp/CMakeLists.txt) can be resolved and
    # psa_hash_operation_t union size matches crypto_service_tfpsacrypto.
    target_include_directories(crypto_service_builtin
        PUBLIC
            "$<TARGET_PROPERTY:McuxPsaCryptoDriverElsPkc,INTERFACE_INCLUDE_DIRECTORIES>"
    )

    target_include_directories(tfm_psa_rot_partition_crypto
        PUBLIC
            "$<TARGET_PROPERTY:McuxPsaCryptoDriverElsPkc,INTERFACE_INCLUDE_DIRECTORIES>"
    )

    target_sources(platform_crypto_keys
        PRIVATE
            "${CMAKE_CURRENT_LIST_DIR}/../crypto_keys.c"
    )

    target_compile_options(platform_crypto_keys
        PRIVATE
            ${COMPILER_CMSE_FLAG}
    )

    target_compile_definitions(platform_crypto_keys
        PRIVATE
            $<$<BOOL:${USE_ELS_PKC_HUK}>:USE_ELS_PKC_HUK>
            $<$<BOOL:${USE_ELS_PKC_IAK}>:USE_ELS_PKC_IAK>
    )

    target_include_directories(platform_crypto_keys
        PUBLIC
            "${CMAKE_CURRENT_LIST_DIR}/../Device/Include"
            "${PLATFORM_DIR}/ext/target/nxp/common/Device/Config"
            "${PLATFORM_DIR}/ext/target/nxp/common/Device/Include"
            "${NXP_HAL_FILE_PATH}/frdmrw612/Native_Driver"
            "$<TARGET_PROPERTY:McuxElsPkc,INTERFACE_INCLUDE_DIRECTORIES>"
            "$<TARGET_PROPERTY:McuxPsaCryptoDriverElsPkc,INTERFACE_INCLUDE_DIRECTORIES>"
    )

    target_link_libraries(platform_crypto_keys
        PRIVATE
            cmsis
            McuxElsPkc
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

    target_include_directories(McuxElsPkc
        PUBLIC
            ${CMSIS_INCLUDES}
            ${TFM_NXP_PLATFORM_INCLUDES}
    )

    target_include_directories(McuxPsaCryptoDriverElsPkc
        PUBLIC
            ${TFM_CONFIG_INCLUDES}
            ${PLAT_COMMON_INCLUDES}
    )

    target_compile_definitions(McuxPsaCryptoDriverElsPkc
        PRIVATE
            TFM_SPM_LOG_LEVEL=${TFM_SPM_LOG_LEVEL}
    )

    target_link_libraries(crypto_service_crypto_hw
        PRIVATE
            crypto_service_tfpsacrypto
            cmsis
            McuxElsPkc
            McuxPsaCryptoDriverElsPkc
        PUBLIC
            platform_s
        INTERFACE
            tfm_config
    )

    if(BL2)
        target_link_libraries(platform_bl2
            PRIVATE
                McuxElsPkc
        )
    endif()

endif()