;/*
; * SPDX-FileCopyrightText: Copyright The TrustedFirmware-M Contributors
; * Copyright (c) 2022-2024 Cypress Semiconductor Corporation (an Infineon company)
; * or an affiliate of Cypress Semiconductor Corporation. All rights reserved.
; *
; * Licensed under the Apache License, Version 2.0 (the "License");
; * you may not use this file except in compliance with the License.
; * You may obtain a copy of the License at
; *
; *     http://www.apache.org/licenses/LICENSE-2.0
; *
; * Unless required by applicable law or agreed to in writing, software
; * distributed under the License is distributed on an "AS IS" BASIS,
; * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
; * See the License for the specific language governing permissions and
; * limitations under the License.
; *
; *
; * This file is derivative of CMSIS V5.00 gcc_arm.ld
; */

/* Linker script to configure memory regions. */
/* This file will be run through the pre-processor. */

#include "region_defs.h"

/* Include file with definitions for section alignments.
 * Note: it should be included after region_defs.h to let platform define
 * default values if needed. */
#include "tfm_s_linker_alignments.h"

MEMORY
{
/* NXP: Block is added to place flash Config at specified start address of the executable */
#if defined(M_BOOT_FLASH_CONF_START) && !defined(BL2)          //NXP
/* Flash configuration block(FCB) is used to configure the FlexSPI interface during the boot process. */
  m_flash_config        (RX)  : ORIGIN = M_BOOT_FLASH_CONF_START, LENGTH = M_BOOT_FLASH_CONF_SIZE     //NXP
#endif
  FLASH    (rx)  : ORIGIN = S_CODE_START, LENGTH = S_CODE_SIZE
  RAM      (rw)  : ORIGIN = S_DATA_START, LENGTH = S_DATA_SIZE
#if defined(S_RAM_CODE_START)
#if defined(VENEER_PLACE_IN_SRAM) && (VENEER_PLACE_IN_SRAM == 1)
  CODE_RAM     (rwx) : ORIGIN = S_RAM_CODE_START,    LENGTH = RAM_VENEER_OFFSET
  CODE_RAM_NSC (rwx) : ORIGIN = NSC_VENEER_START,    LENGTH = NSC_VENEER_SLOT_SIZE
#else
  CODE_RAM     (rwx) : ORIGIN = S_RAM_CODE_START,    LENGTH = S_RAM_CODE_SIZE
#endif
#endif

#ifdef TFM_NCACHE_REGION_ENABLE
  m_ncache (rw) : ORIGIN = 0x30200000, LENGTH = 0x00200000 //NXP
#endif

}

/* For Cortex-M0+ VTOR: 256-byte vector table is at the offset 0x00 of the image.
 * To keep that table in one block, the image base must be a multiple of 0x100.
 * For reference: https://developer.arm.com/documentation/ddi0419/latest/
 */
#if defined(__ARM_ARCH_6M__)
CHECK_ALIGNMENT_256(S_CODE_START)
#endif

#ifndef TFM_LINKER_VENEERS_START
#define TFM_LINKER_VENEERS_START ALIGN(TFM_LINKER_VENEERS_ALIGNMENT)
#endif

#ifndef TFM_LINKER_VENEERS_END
#define TFM_LINKER_VENEERS_END ALIGN(TFM_LINKER_VENEERS_ALIGNMENT)
#endif

#if defined(VENEER_PLACE_IN_SRAM) && (VENEER_PLACE_IN_SRAM == 1)

#define VENEERS() \
/* \
 * RT700 workaround: place CMSE veneers at the non-secure RAM alias. \
 * \
 * GCC/ld note: .gnu.sgstubs branches to the real cmse_nonsecure_entry \
 * function body. Therefore the function body from psa_api_veneers_v80m.o \
 * must be placed close to .gnu.sgstubs, otherwise ld reports: \
 * "CMSE stub too far from destination". \
 */ \
__veneer_flash_lma = .; \
.gnu.sgstubs NSC_VENEER_START : AT(__veneer_flash_lma) \
{ \
    . = ALIGN(TFM_LINKER_VENEERS_ALIGNMENT); \
    *(.gnu.sgstubs*) \
    . = ALIGN(4); \
    KEEP(*psa_api_veneers_v80m.*(.text*))\
    KEEP(*psa_api_veneers_v80m.*(.rodata*))\
    KEEP(*psa_api_veneers_common.*(.text*))\
    KEEP(*psa_api_veneers_common.*(.rodata*))\
    . = ALIGN(TFM_LINKER_VENEERS_ALIGNMENT); \
} > CODE_RAM_NSC \
/* Marker used by TF-M SAU/MPU configuration. */ \
.sgstubs_end (NOLOAD) : \
{ \
    . = ALIGN(TFM_LINKER_VENEERS_ALIGNMENT); \
} > CODE_RAM_NSC \
/* Restore FLASH location counter after veneer load image. */ \
. = __veneer_flash_lma + SIZEOF(.gnu.sgstubs); \
. = ALIGN(4);

#else

#define VENEERS() \
/* \
 * Place the CMSE Veneers (containing the SG instruction) after the code, in \
 * a separate at least 32 bytes aligned region so that the SAU can \
 * programmed to just set this region as Non-Secure Callable. \
 */ \
.gnu.sgstubs TFM_LINKER_VENEERS_START : \
{ \
    *(.gnu.sgstubs*) \
} > FLASH \
/* GCC always places veneers at the end of .gnu.sgstubs section, so the only \
 * way to align the end of .gnu.sgstubs section is to align start of the \
 * next section */ \
.sgstubs_end : TFM_LINKER_VENEERS_END \
{ \
} > FLASH

#endif

__msp_stack_size__ = S_MSP_STACK_SIZE;

ENTRY(Reset_Handler)

SECTIONS
{
// --------- NXP --------------
#if defined(M_BOOT_FLASH_CONF_START) && !defined(BL2)
    .flash_config :
    {
      . = ALIGN(4);
      __FLASH_BASE = .;
      KEEP(* (.flash_conf))     /* flash config section */
      . = ALIGN(4);
    } > m_flash_config
#endif
// --------- NXP end --------------

    /* Start address of the code. */
    Image$$PT_RO_START$$Base = ADDR(.TFM_VECTORS);

    .TFM_VECTORS : ALIGN(4)
    {
        __vectors_start__ = .;
        KEEP(*(.vectors))
        . = ALIGN(4);
        __vectors_end__ = .;
    } > FLASH

    ASSERT(__vectors_start__ != __vectors_end__, ".vectors should not be empty")

#if defined(S_CODE_VECTOR_TABLE_SIZE)
    ASSERT(. <= ADDR(.TFM_VECTORS) + S_CODE_VECTOR_TABLE_SIZE, ".TFM_VECTORS section size overflow.")
    . = ADDR(.TFM_VECTORS) + S_CODE_VECTOR_TABLE_SIZE;
#endif

#if defined(CONFIG_TFM_USE_TRUSTZONE) && !defined(TFM_LINKER_VENEERS_LOCATION_END)
    VENEERS()
#endif

    /**** Section for holding partition RO load data */
    /*
     * Sort the partition info by priority to guarantee the initing order.
     * The first loaded partition will be inited at last in SFN model.
     */
    .TFM_SP_LOAD_LIST ALIGN(4) :
    {
       KEEP(*(.part_load))
    } > FLASH
    Image$$TFM_SP_LOAD_LIST$$RO$$Base = ADDR(.TFM_SP_LOAD_LIST);
    Image$$TFM_SP_LOAD_LIST$$RO$$Limit = ADDR(.TFM_SP_LOAD_LIST) + SIZEOF(.TFM_SP_LOAD_LIST);

    /**** PSA RoT RO part (CODE + RODATA) start here */
    . = ALIGN(TFM_LINKER_PSA_ROT_LINKER_CODE_ALIGNMENT);
    Image$$TFM_PSA_CODE_START$$Base = .;

    .TFM_PSA_ROT_LINKER ALIGN(TFM_LINKER_PSA_ROT_LINKER_CODE_ALIGNMENT) :
    {
        *tfm_psa_rot_partition*:(SORT_BY_ALIGNMENT(.text*))
        *tfm_psa_rot_partition*:(SORT_BY_ALIGNMENT(.rodata*))
        *tfm_*partition_its.*:(SORT_BY_ALIGNMENT(.text*))
        *tfm_*partition_its.*:(SORT_BY_ALIGNMENT(.rodata*))
        *(TFM_SP_ITS_PSA-ROT_ATTR_FN)
        *tfm_*partition_crypto.*:(SORT_BY_ALIGNMENT(.text*))
        *tfm_*partition_crypto.*:(SORT_BY_ALIGNMENT(.rodata*))
        *tfpsacrypto.*:(SORT_BY_ALIGNMENT(.text*))
        *tfpsacrypto.*:(SORT_BY_ALIGNMENT(.rodata*))
        *tfpsacrypto*acceleration.*:(SORT_BY_ALIGNMENT(.text*))
        *tfpsacrypto*acceleration.*:(SORT_BY_ALIGNMENT(.rodata*))
        *(TFM_SP_CRYPTO_PSA-ROT_ATTR_FN)
        *tfm_*partition_platform.*:(SORT_BY_ALIGNMENT(.text*))
        *tfm_*partition_platform.*:(SORT_BY_ALIGNMENT(.rodata*))
        *(TFM_SP_PLATFORM_PSA-ROT_ATTR_FN)
        *tfm_*partition_lds.*:(SORT_BY_ALIGNMENT(.text*))
        *tfm_*partition_lds.*:(SORT_BY_ALIGNMENT(.rodata*))
        *(TFM_SP_LDS_PSA-ROT_ATTR_FN)
        *tfm_*partition_secure_client_service.*:(SORT_BY_ALIGNMENT(.text*))
        *tfm_*partition_secure_client_service.*:(SORT_BY_ALIGNMENT(.rodata*))
        *(TFM_SP_SECURE_TEST_PARTITION_PSA-ROT_ATTR_FN)
        *tfm_*partition_ipc_service.*:(SORT_BY_ALIGNMENT(.text*))
        *tfm_*partition_ipc_service.*:(SORT_BY_ALIGNMENT(.rodata*))
        *(TFM_SP_IPC_SERVICE_TEST_PSA-ROT_ATTR_FN)
        *tfm_*partition_ps_test.*:(SORT_BY_ALIGNMENT(.text*))
        *tfm_*partition_ps_test.*:(SORT_BY_ALIGNMENT(.rodata*))
        *(TFM_SP_PS_TEST_PSA-ROT_ATTR_FN)
        *(TFM_*_PSA-ROT_ATTR_FN)
        . = ALIGN(TFM_LINKER_PSA_ROT_LINKER_CODE_ALIGNMENT);
    } > FLASH

    Image$$TFM_PSA_ROT_LINKER$$RO$$Base = ADDR(.TFM_PSA_ROT_LINKER);
    Image$$TFM_PSA_ROT_LINKER$$RO$$Limit = ADDR(.TFM_PSA_ROT_LINKER) + SIZEOF(.TFM_PSA_ROT_LINKER);
    Image$$TFM_PSA_ROT_LINKER$$Base = ADDR(.TFM_PSA_ROT_LINKER);
    Image$$TFM_PSA_ROT_LINKER$$Limit = ADDR(.TFM_PSA_ROT_LINKER) + SIZEOF(.TFM_PSA_ROT_LINKER);

    /**** PSA RoT RO part (CODE + RODATA) end here */
    Image$$TFM_PSA_CODE_END$$Base = .;

    /**** APPLICATION RoT RO part (CODE + RODATA) start here */
    Image$$TFM_APP_CODE_START$$Base = .;

    .TFM_APP_ROT_LINKER ALIGN(TFM_LINKER_APP_ROT_LINKER_CODE_ALIGNMENT) :
    {
        *tfm_app_rot_partition*:(SORT_BY_ALIGNMENT(.text*))
        *tfm_app_rot_partition*:(SORT_BY_ALIGNMENT(.rodata*))
        *tfm_*partition_ps.*:(SORT_BY_ALIGNMENT(.text*))
        *tfm_*partition_ps.*:(SORT_BY_ALIGNMENT(.rodata*))
        *(TFM_SP_PS_APP-ROT_ATTR_FN)
// --------- NXP --------------
// #ifdef TFM_PARTITION_PROTECTED_STORAGE
        *tfm_ps_req_mngr.*(.text*)
        *tfm_ps_req_mngr.*(.rodata*)
        *tfm_protected_storage.*(.text*)
        *tfm_protected_storage.*(.rodata*)
        *ps_object_system.*(.text*)
        *ps_object_system.*(.rodata*)
        *ps_object_table.*(.text*)
        *ps_object_table.*(.rodata*)
        *ps_utils.*(.text*)
        *ps_utils.*(.rodata*)
        *ps_crypto_interface.*(.text*)
        *ps_crypto_interface.*(.rodata*)
        *ps_encrypted_object.*(.text*)
        *ps_encrypted_object.*(.rodata*)
        *ps_nv_counters.*(.text*)
        *ps_nv_counters.*(.rodata*)
        *ps_filesystem_interface.*(.text*)
        *ps_filesystem_interface.*(.rodata*)
        *tfm_internal_trusted_storage.*(.text*)
        *tfm_internal_trusted_storage.*(.rodata*)
        *its_utils.*(.text*)
        *its_utils.*(.rodata*)
        *its_flash.*(.text*)
        *its_flash.*(.rodata*)
        *its_flash_nand.*(.text*)
        *its_flash_nand.*(.rodata*)
        *its_flash_nor.*(.text*)
        *its_flash_nor.*(.rodata*)
        *its_flash_ram.*(.text*)
        *its_flash_ram.*(.rodata*)
        *its_flash_fs.*(.text*)
        *its_flash_fs.*(.rodata*)
        *its_flash_fs_dblock.*(.text*)
        *its_flash_fs_dblock.*(.rodata*)
        *its_flash_fs_mblock.*(.text*)
        *its_flash_fs_mblock.*(.rodata*)
        *intermedia_tfm_protected_storage.*(.text*)
        *intermedia_tfm_protected_storage.*(.rodata*)
        *load_info_tfm_protected_storage.*(.text*)
        *load_info_tfm_protected_storage.*(.rodata*)
        *(TFM_SP_PS_ATTR_FN)

// #ifdef TFM_PARTITION_IPC_TEST
        *tfm_ipc_client_test.*(.text*)
        *tfm_ipc_client_test.*(.rodata*)
        *intermedia_tfm_ipc_client_test.*(.text*)
        *intermedia_tfm_ipc_client_test.*(.rodata*)
        *load_info_tfm_ipc_client_test.*(.text*)
        *load_info_tfm_ipc_client_test.*(.rodata*)
        *(TFM_SP_IPC_CLIENT_TEST_ATTR_FN)

        *tfm_secure_client_2.*(.text*)
        *tfm_secure_client_2.*(.rodata*)
        *intermedia_tfm_secure_client_2.*(.text*)
        *intermedia_tfm_secure_client_2.*(.rodata*)
        *load_info_tfm_secure_client_2.*(.text*)
        *load_info_tfm_secure_client_2.*(.rodata*)
        *tfm_secure_client_2_api.*(.text*)
        *tfm_secure_client_2_api.*(.rodata*)
        *tfm_secure_client_2_api.*(.text*)
        *tfm_secure_client_2_api.*(.rodata*)
        *(TFM_SP_SECURE_CLIENT_2_ATTR_FN)

// #ifdef TFM_PARTITION_SLIH_TEST
        *tfm_slih_test_service.*(.text*)
        *tfm_slih_test_service.*(.rodata*)
        *intermedia_tfm_slih_test_service.*(.text*)
        *intermedia_tfm_slih_test_service.*(.rodata*)
        *load_info_tfm_slih_test_service.*(.text*)
        *load_info_tfm_slih_test_service.*(.rodata*)
        *(TFM_SP_SLIH_TEST_ATTR_FN)

// #ifdef TFM_PARTITION_FLIH_TEST
        *tfm_flih_test_service.*(.text*)
        *tfm_flih_test_service.*(.rodata*)
        *intermedia_tfm_flih_test_service.*(.text*)
        *intermedia_tfm_flih_test_service.*(.rodata*)
        *load_info_tfm_flih_test_service.*(.text*)
        *load_info_tfm_flih_test_service.*(.rodata*)
        *(TFM_SP_FLIH_TEST_ATTR_FN)

// #ifdef TFM_PARTITION_FPU_TEST
        *tfm_fpu_service_test.*(.text*)
        *tfm_fpu_service_test.*(.rodata*)
        *intermedia_tfm_fpu_service_test.*(.text*)
        *intermedia_tfm_fpu_service_test.*(.rodata*)
        *load_info_tfm_fpu_service_test.*(.text*)
        *load_info_tfm_fpu_service_test.*(.rodata*)
        *(TFM_SP_FPU_SERVICE_TEST_ATTR_FN)

// #ifdef TFM_PARTITION_SFN_BACKEND_TEST
        *sfn_backend_test_partition.*(.text*)
        *sfn_backend_test_partition.*(.rodata*)
        *client_api_test_service.*(.text*)
        *client_api_test_service.*(.rodata*)
        *tfm_mmiovec_test_service.*(.text*)
        *tfm_mmiovec_test_service.*(.rodata*)
        *intermedia_sfn_backend_test_partition.*(.text*)
        *intermedia_sfn_backend_test_partition.*(.rodata*)
        *load_info_sfn_backend_test_partition.*(.text*)
        *load_info_sfn_backend_test_partition.*(.rodata*)
        *(TFM_SFN_PARTITION1_ATTR_FN)

// --------- NXP end --------------
        *(TFM_*_APP-ROT_ATTR_FN)
        . = ALIGN(TFM_LINKER_APP_ROT_LINKER_CODE_ALIGNMENT);
    } > FLASH

    Image$$TFM_APP_ROT_LINKER$$RO$$Base = ADDR(.TFM_APP_ROT_LINKER);
    Image$$TFM_APP_ROT_LINKER$$RO$$Limit = ADDR(.TFM_APP_ROT_LINKER) + SIZEOF(.TFM_APP_ROT_LINKER);
    Image$$TFM_APP_ROT_LINKER$$Base = ADDR(.TFM_APP_ROT_LINKER);
    Image$$TFM_APP_ROT_LINKER$$Limit = ADDR(.TFM_APP_ROT_LINKER) + SIZEOF(.TFM_APP_ROT_LINKER);

    /**** APPLICATION RoT RO part (CODE + RODATA) end here */
    Image$$TFM_APP_CODE_END$$Base = .;

#if defined(S_RAM_CODE_START)
    /* Flash drivers code that gets copied from Flash */
    .ER_CODE_SRAM ALIGN(S_RAM_CODE_START, 4) :
    {
        *libflash_drivers*:(SORT_BY_ALIGNMENT(.text*))
        *libflash_drivers*:(SORT_BY_ALIGNMENT(.rodata*))
        KEEP(*(.ramfunc))
#if defined(S_RAM_CODE_EXTRA_SECTION_NAME)
        KEEP(*(S_RAM_CODE_EXTRA_SECTION_NAME))
#endif
        . = ALIGN(4); /* This alignment is needed to make the section size 4 bytes aligned */
    } > CODE_RAM AT > FLASH

    ASSERT(S_RAM_CODE_START % 4 == 0, "S_RAM_CODE_START must be divisible by 4")

#if defined(VENEER_PLACE_IN_SRAM) && (VENEER_PLACE_IN_SRAM == 1)
    ASSERT(SIZEOF(.ER_CODE_SRAM) <= RAM_VENEER_OFFSET,
           "ER_CODE_SRAM overlaps reserved CMSE veneer slot")
#endif

    Image$$ER_CODE_SRAM$$RO$$Base = ADDR(.ER_CODE_SRAM);
    Image$$ER_CODE_SRAM$$RO$$Limit = ADDR(.ER_CODE_SRAM) + SIZEOF(.ER_CODE_SRAM);
    Image$$ER_CODE_SRAM$$Base = ADDR(.ER_CODE_SRAM);
    Image$$ER_CODE_SRAM$$Limit = ADDR(.ER_CODE_SRAM) + SIZEOF(.ER_CODE_SRAM);
#endif

    .ARM.extab :
    {
        *(.ARM.extab* .gnu.linkonce.armextab.*)
    } > FLASH

    __exidx_start = .;
    .ARM.exidx :
    {
        *(.ARM.exidx* .gnu.linkonce.armexidx.*)
    } > FLASH
    __exidx_end = .;

    .ER_TFM_CODE ALIGN(4) (READONLY) :
    {
        . = ALIGN(4);
        /* preinit data */
        PROVIDE_HIDDEN (__preinit_array_start = .);
        KEEP(*(.preinit_array))
        PROVIDE_HIDDEN (__preinit_array_end = .);

        . = ALIGN(4);
        /* init data */
        PROVIDE_HIDDEN (__init_array_start = .);
        KEEP(*(SORT(.init_array.*)))
        KEEP(*(.init_array))
        PROVIDE_HIDDEN (__init_array_end = .);

        . = ALIGN(4);
        /* finit data */
        PROVIDE_HIDDEN (__fini_array_start = .);
        KEEP(*(SORT(.fini_array.*)))
        KEEP(*(.fini_array))
        PROVIDE_HIDDEN (__fini_array_end = .);

        /* .copy.table */
        . = ALIGN(4);
        __copy_table_start__ = .;
#ifdef RAM_VECTORS_SUPPORT
        /* Copy interrupt vectors from flash to RAM */
        LONG (__vectors_start__)                            /* From */
        LONG (__ram_vectors_start__)                        /* To   */
        LONG ((__vectors_end__ - __vectors_start__) / 4)    /* Size, aligment checked after the section */
#endif
        LONG (LOADADDR(.TFM_DATA))
        LONG (ADDR(.TFM_DATA))
        LONG (SIZEOF(.TFM_DATA) / 4)    /* Aligment checked after the section */

        LONG (LOADADDR(.TFM_PSA_ROT_LINKER_DATA))
        LONG (ADDR(.TFM_PSA_ROT_LINKER_DATA))
        LONG (SIZEOF(.TFM_PSA_ROT_LINKER_DATA) / 4)    /* Aligment checked after the section */

        LONG (LOADADDR(.TFM_APP_ROT_LINKER_DATA))
        LONG (ADDR(.TFM_APP_ROT_LINKER_DATA))
        LONG (SIZEOF(.TFM_APP_ROT_LINKER_DATA) / 4)    /* Aligment checked after the section */

#if defined (S_RAM_CODE_START)
        LONG (LOADADDR(.ER_CODE_SRAM))
        LONG (ADDR(.ER_CODE_SRAM))
        LONG (SIZEOF(.ER_CODE_SRAM) / 4)    /* Aligment checked after the section */
#endif
#if defined(CONFIG_TFM_USE_TRUSTZONE) && defined(VENEER_PLACE_IN_SRAM) && (VENEER_PLACE_IN_SRAM == 1)
        LONG (LOADADDR(.gnu.sgstubs))
        LONG (ADDR(.gnu.sgstubs))
        LONG (SIZEOF(.gnu.sgstubs) / 4)
#endif
        __copy_table_end__ = .;

        /* .zero.table */
        . = ALIGN(4);
        __zero_table_start__ = .;
        LONG (ADDR(.TFM_PSA_ROT_LINKER_BSS))
        LONG (SIZEOF(.TFM_PSA_ROT_LINKER_BSS) / 4)    /* Aligment checked after the section */

        LONG (ADDR(.TFM_APP_ROT_LINKER_BSS))
        LONG (SIZEOF(.TFM_APP_ROT_LINKER_BSS) / 4)    /* Aligment checked after the section */
#if defined(CONFIG_TFM_PARTITION_META)
        LONG (ADDR(.TFM_SP_META_PTR))
        LONG (SIZEOF(.TFM_SP_META_PTR) / 4)    /* Aligment checked after the section */
#endif
        __zero_table_end__ = .;

        *startup*(.text*)
        *libplatform_s*:(SORT_BY_ALIGNMENT(.text*))
        *libtfm_spm*:(SORT_BY_ALIGNMENT(.text*))

        *libplatform_s*:*(.rodata*)
        *libtfm_spm*:*(.rodata*)
    } > FLASH

#ifdef RAM_VECTORS_SUPPORT
    CHECK_ALIGNMENT_4(__vectors_end__ - __vectors_start__)
#endif
    CHECK_ALIGNMENT_4(SIZEOF(.TFM_DATA))
    CHECK_ALIGNMENT_4(SIZEOF(.TFM_PSA_ROT_LINKER_DATA))
    CHECK_ALIGNMENT_4(SIZEOF(.TFM_APP_ROT_LINKER_DATA))
#if defined (S_RAM_CODE_START)
    CHECK_ALIGNMENT_4(SIZEOF(.ER_CODE_SRAM))
#endif
    CHECK_ALIGNMENT_4(SIZEOF(.TFM_PSA_ROT_LINKER_BSS))
    CHECK_ALIGNMENT_4(SIZEOF(.TFM_APP_ROT_LINKER_BSS))
#if defined(CONFIG_TFM_PARTITION_META)
    CHECK_ALIGNMENT_4(SIZEOF(.TFM_SP_META_PTR))
#endif

    .TFM_UNPRIV_CODE ALIGN(TFM_LINKER_UNPRIV_CODE_ALIGNMENT) :
    {
        *(SORT_BY_ALIGNMENT(.text*))

        KEEP(*(.init))
        KEEP(*(.fini))

        /* .ctors */
        *crtbegin.o(.ctors)
        *crtbegin?.o(.ctors)
        *(EXCLUDE_FILE(*crtend?.o *crtend.o) .ctors)
        *(SORT(.ctors.*))
        *(.ctors)

        /* .dtors */
         *crtbegin.o(.dtors)
         *crtbegin?.o(.dtors)
         *(EXCLUDE_FILE(*crtend?.o *crtend.o) .dtors)
         *(SORT(.dtors.*))
         *(.dtors)

        *(SORT_BY_ALIGNMENT(.rodata*))

        KEEP(*(.eh_frame*))
        . = ALIGN(TFM_LINKER_UNPRIV_CODE_ALIGNMENT);
    } > FLASH
    Image$$TFM_UNPRIV_CODE_START$$RO$$Base = ADDR(.TFM_UNPRIV_CODE);
    Image$$TFM_UNPRIV_CODE_END$$RO$$Limit = ADDR(.TFM_UNPRIV_CODE) + SIZEOF(.TFM_UNPRIV_CODE);

#if defined(CONFIG_TFM_USE_TRUSTZONE) && defined(TFM_LINKER_VENEERS_LOCATION_END)
    VENEERS()
#endif

    /* Position tag */
    . = ALIGN(TFM_LINKER_PT_RO_ALIGNMENT);
    Image$$PT_RO_END$$Base = .;

    /**** Base address of secure data area */
    .tfm_secure_data_start :
    {
        /* Relocate current position to RAM */
        . = ALIGN(4);
    } > RAM

    /*
     * MPU on Armv6-M/v7-M core in multi-core topology may require more strict
     * alignment that MPU region base address must align with the MPU region
     * size.
     * As a result, on Armv6-M/v7-M cores, to save memory resource and MPU
     * regions, unprivileged data sections and privileged data sections are
     * separated and gathered in unprivileged/privileged data area respectively.
     * Keep BL2 shared data and MSP stack at the beginning of the secure data
     * area on Armv8-M cores, while move the two areas to the beginning of
     * privileged data region on Armv6-M/v7-M cores.
     */
#if defined(__ARM_ARCH_8M_MAIN__) || defined(__ARM_ARCH_8M_BASE__) || \
    defined(__ARM_ARCH_8_1M_MAIN__)
#ifdef CODE_SHARING
    /* The code sharing between bootloader and runtime requires to share the
     * global variables.
     */
    .TFM_SHARED_SYMBOLS ALIGN(TFM_LINKER_SHARED_SYMBOLS_ALIGNMENT) :
    {
        . += SHARED_SYMBOL_AREA_SIZE;
    } > RAM
#endif

    /* shared_data and msp_stack are overlapping on purpose when
     * msp_stack is extended until the beginning of RAM, when shared_date
     * was read out by partitions
     */
#ifdef BOOT_TFM_SHARED_DATA_SIZE
    .tfm_bl2_shared_data ALIGN(TFM_LINKER_BL2_SHARED_DATA_ALIGNMENT) :
    {
        . += BOOT_TFM_SHARED_DATA_SIZE;
    } > RAM
#endif

    .msp_stack ALIGN(TFM_LINKER_MSP_STACK_ALIGNMENT) :
    {
        . += __msp_stack_size__ - 0x8;
    } > RAM
    Image$$ARM_LIB_STACK$$ZI$$Base = ADDR(.msp_stack);
    Image$$ARM_LIB_STACK$$ZI$$Limit = ADDR(.msp_stack) + SIZEOF(.msp_stack);

    .msp_stack_seal_res :
    {
        . += 0x8;
    } > RAM
    __StackSeal = ADDR(.msp_stack_seal_res);

#endif /* defined(__ARM_ARCH_8M_MAIN__) || defined(__ARM_ARCH_8M_BASE__) || \
        * defined(__ARM_ARCH_8_1M_MAIN__) */

#if defined(ENABLE_HEAP)
    __heap_size__ = S_HEAP_SIZE;
    .heap ALIGN(8) :
    {
        __end__ = .;
        PROVIDE(end = .);
        __HeapBase = .;
        . += __heap_size__;
        __HeapLimit = .;
        __heap_limit = .; /* Add for _sbrk */
    } > RAM
#endif

#if defined(CONFIG_TFM_PARTITION_META)
    .TFM_SP_META_PTR ALIGN(TFM_LINKER_SP_META_PTR_ALIGNMENT) (NOLOAD):
    {
        *(.bss.SP_META_PTR_SPRTL_INST)
        . = ALIGN(TFM_LINKER_SP_META_PTR_ALIGNMENT);
    } > RAM
    Image$$TFM_SP_META_PTR$$ZI$$Base = ADDR(.TFM_SP_META_PTR);
    Image$$TFM_SP_META_PTR$$ZI$$Limit = ADDR(.TFM_SP_META_PTR) + SIZEOF(.TFM_SP_META_PTR);
    /* This is needed for the uniform configuration of MPU region. */
    Image$$TFM_SP_META_PTR_END$$ZI$$Limit = Image$$TFM_SP_META_PTR$$ZI$$Limit;
#endif

    /**** APPLICATION RoT DATA start here */
    . = ALIGN(TFM_LINKER_APP_ROT_LINKER_DATA_ALIGNMENT);
    Image$$TFM_APP_RW_STACK_START$$Base = .;

    .TFM_APP_ROT_LINKER_DATA ALIGN(TFM_LINKER_APP_ROT_LINKER_DATA_ALIGNMENT) :
    {
        *tfm_app_rot_partition*:(SORT_BY_ALIGNMENT(.data*))
        *tfm_*partition_ps.*:(SORT_BY_ALIGNMENT(.data*))
        *(TFM_SP_PS_APP-ROT_ATTR_RW)
// --------- NXP --------------
// #ifdef TFM_PARTITION_PROTECTED_STORAGE
        *tfm_ps_req_mngr.*(.data*)
        *tfm_protected_storage.*(.data*)
        *ps_object_system.*(.data*)
        *ps_object_table.*(.data*)
        *ps_utils.*(.data*)
        *ps_crypto_interface.*(.data*)
        *ps_encrypted_object.*(.data*)
        *ps_nv_counters.*(.data*)
        *ps_filesystem_interface.*(.data*)
        *tfm_internal_trusted_storage.*(.data*)
        *its_utils.*(.data*)
        *its_flash.*(.data*)
        *its_flash_nand.*(.data*)
        *its_flash_nor.*(.data*)
        *its_flash_ram.*(.data*)
        *its_flash_fs.*(.data*)
        *its_flash_fs_dblock.*(.data*)
        *its_flash_fs_mblock.*(.data*)
        *intermedia_tfm_protected_storage.*(.data*)
        *load_info_tfm_protected_storage.*(.data*)
        *(TFM_SP_PS_ATTR_RW)

// #ifdef TFM_PARTITION_IPC_TEST
        *tfm_ipc_client_test.*(.data*)
        *intermedia_tfm_ipc_client_test.*(.data*)
        *load_info_tfm_ipc_client_test.*(.data*)
        *(TFM_SP_IPC_CLIENT_TEST_ATTR_RW)

        *tfm_secure_client_2.*(.data*)
        *intermedia_tfm_secure_client_2.*(.data*)
        *load_info_tfm_secure_client_2.*(.data*)
        *tfm_secure_client_2_api.*(.data*)
        *tfm_secure_client_2_api.*(.data*)
        *(TFM_SP_SECURE_CLIENT_2_ATTR_RW)

// #ifdef TFM_PARTITION_SLIH_TEST
        *tfm_slih_test_service.*(.data*)
        *intermedia_tfm_slih_test_service.*(.data*)
        *load_info_tfm_slih_test_service.*(.data*)
        *(TFM_SP_SLIH_TEST_ATTR_RW)

// #ifdef TFM_PARTITION_FLIH_TEST
        *tfm_flih_test_service.*(.data*)
        *intermedia_tfm_flih_test_service.*(.data*)
        *load_info_tfm_flih_test_service.*(.data*)
        *(TFM_SP_FLIH_TEST_ATTR_RW)

// #ifdef TFM_PARTITION_FPU_TEST
        *tfm_fpu_service_test.*(.data*)
        *intermedia_tfm_fpu_service_test.*(.data*)
        *load_info_tfm_fpu_service_test.*(.data*)
        *(TFM_SP_FPU_SERVICE_TEST_ATTR_RW)

// #ifdef TFM_PARTITION_SFN_BACKEND_TEST
        *sfn_backend_test_partition.*(.data*)
        *client_api_test_service.*(.data*)
        *tfm_mmiovec_test_service.*(.data*)
        *intermedia_sfn_backend_test_partition.*(.data*)
        *load_info_sfn_backend_test_partition.*(.data*)
        *(TFM_SFN_PARTITION1_ATTR_RW)

// --------- NXP end --------------
        *(TFM_*_APP-ROT_ATTR_RW)
        . = ALIGN(4);
    } > RAM AT> FLASH
    Image$$TFM_APP_ROT_LINKER_DATA$$RW$$Base = ADDR(.TFM_APP_ROT_LINKER_DATA);
    Image$$TFM_APP_ROT_LINKER_DATA$$RW$$Limit = ADDR(.TFM_APP_ROT_LINKER_DATA) + SIZEOF(.TFM_APP_ROT_LINKER_DATA);

    .TFM_APP_ROT_LINKER_BSS ALIGN(4) (NOLOAD) :
    {
        start_of_TFM_APP_ROT_LINKER = .;
        *tfm_app_rot_partition*:(SORT_BY_ALIGNMENT(.bss*))
        *tfm_app_rot_partition*:*(COMMON)
        *tfm_*partition_ps.*:(SORT_BY_ALIGNMENT(.bss*))
        *tfm_*partition_ps.*:*(COMMON)
        *(TFM_SP_PS_APP-ROT_ATTR_ZI)
// --------- NXP --------------
// #ifdef TFM_PARTITION_PROTECTED_STORAGE
        *tfm_ps_req_mngr.*(.bss*)
        *tfm_ps_req_mngr.*(COMMON)
        *tfm_protected_storage.*(.bss)
        *tfm_protected_storage.*(COMMON)
        *ps_object_system.*(.bss*)
        *ps_object_system.*(COMMON)
        *ps_object_table.*(.bss*)
        *ps_object_table.*(COMMON)
        *ps_utils.*(.bss*)
        *ps_utils.*(COMMON)
        *ps_crypto_interface.*(.bss*)
        *ps_crypto_interface.*(COMMON)
        *ps_encrypted_object.*(.bss*)
        *ps_encrypted_object.*(COMMON)
        *ps_nv_counters.*(.bss*)
        *ps_nv_counters.*(COMMON)
        *ps_filesystem_interface.*(.bss*)
        *ps_filesystem_interface.*(COMMON)
        *tfm_internal_trusted_storage.*(.bss)
        *tfm_internal_trusted_storage.*(COMMON)
        *its_utils.*(.bss*)
        *its_utils.*(COMMON)
        *its_flash.*(.bss*)
        *its_flash.*(COMMON)
        *its_flash_nand.*(.bss*)
        *its_flash_nand.*(COMMON)
        *its_flash_nor.*(.bss*)
        *its_flash_nor.*(COMMON)
        *its_flash_ram.*(.bss*)
        *its_flash_ram.*(COMMON)
        *its_flash_fs.*(.bss*)
        *its_flash_fs.*(COMMON)
        *its_flash_fs_dblock.*(.bss*)
        *its_flash_fs_dblock.*(COMMON)
        *its_flash_fs_mblock.*(.bss*)
        *its_flash_fs_mblock.*(COMMON)
        *intermedia_tfm_protected_storage.*(.bss*)
        *intermedia_tfm_protected_storage.*(COMMON)
        *load_info_tfm_protected_storage.*(.bss)
        *load_info_tfm_protected_storage.*(COMMON)
        *(TFM_SP_PS_ATTR_ZI)

// #ifdef TFM_PARTITION_IPC_TEST
        *tfm_ipc_client_test.*(.bss)
        *tfm_ipc_client_test.*(COMMON)
        *intermedia_tfm_ipc_client_test.*(.bss*)
        *intermedia_tfm_ipc_client_test.*(COMMON)
        *load_info_tfm_ipc_client_test.*(.bss)
        *load_info_tfm_ipc_client_test.*(COMMON)
        *(TFM_SP_IPC_CLIENT_TEST_ATTR_ZI)

        *tfm_secure_client_2.*(.bss)
        *tfm_secure_client_2.*(COMMON)
        *intermedia_tfm_secure_client_2.*(.bss*)
        *intermedia_tfm_secure_client_2.*(COMMON)
        *load_info_tfm_secure_client_2.*(.bss)
        *load_info_tfm_secure_client_2.*(COMMON)
        *tfm_secure_client_2_api.*(.bss*)
        *tfm_secure_client_2_api.*(COMMON)
        *tfm_secure_client_2_api.*(.bss*)
        *tfm_secure_client_2_api.*(COMMON)
        *(TFM_SP_SECURE_CLIENT_2_ATTR_ZI)

// #ifdef TFM_PARTITION_SLIH_TEST
        *tfm_slih_test_service.*(.bss)
        *tfm_slih_test_service.*(COMMON)
        *intermedia_tfm_slih_test_service.*(.bss*)
        *intermedia_tfm_slih_test_service.*(COMMON)
        *load_info_tfm_slih_test_service.*(.bss)
        *load_info_tfm_slih_test_service.*(COMMON)
        *(TFM_SP_SLIH_TEST_ATTR_ZI)

// #ifdef TFM_PARTITION_FLIH_TEST
        *tfm_flih_test_service.*(.bss)
        *tfm_flih_test_service.*(COMMON)
        *intermedia_tfm_flih_test_service.*(.bss*)
        *intermedia_tfm_flih_test_service.*(COMMON)
        *load_info_tfm_flih_test_service.*(.bss)
        *load_info_tfm_flih_test_service.*(COMMON)
        *(TFM_SP_FLIH_TEST_ATTR_ZI)

// #ifdef TFM_PARTITION_FPU_TEST
        *tfm_fpu_service_test.*(.bss)
        *tfm_fpu_service_test.*(COMMON)
        *intermedia_tfm_fpu_service_test.*(.bss*)
        *intermedia_tfm_fpu_service_test.*(COMMON)
        *load_info_tfm_fpu_service_test.*(.bss)
        *load_info_tfm_fpu_service_test.*(COMMON)
        *(TFM_SP_FPU_SERVICE_TEST_ATTR_ZI)

// #ifdef TFM_PARTITION_SFN_BACKEND_TEST
        *sfn_backend_test_partition.*(.bss)
        *sfn_backend_test_partition.*(COMMON)
        *client_api_test_service.*(.bss*)
        *client_api_test_service.*(COMMON)
        *tfm_mmiovec_test_service.*(.bss*)
        *tfm_mmiovec_test_service.*(COMMON)
        *intermedia_sfn_backend_test_partition.*(.bss*)
        *intermedia_sfn_backend_test_partition.*(COMMON)
        *load_info_sfn_backend_test_partition.*(.bss)
        *load_info_sfn_backend_test_partition.*(COMMON)
        *(TFM_SFN_PARTITION1_ATTR_ZI)

// --------- NXP end --------------
        *(TFM_*_APP-ROT_ATTR_ZI)
        . += (. - start_of_TFM_APP_ROT_LINKER) ? 0 : 4;
        . = ALIGN(TFM_LINKER_APP_ROT_LINKER_DATA_ALIGNMENT);
    } > RAM AT> RAM
    Image$$TFM_APP_ROT_LINKER_DATA$$ZI$$Base = ADDR(.TFM_APP_ROT_LINKER_BSS);
    Image$$TFM_APP_ROT_LINKER_DATA$$ZI$$Limit = ADDR(.TFM_APP_ROT_LINKER_BSS) + SIZEOF(.TFM_APP_ROT_LINKER_BSS);

    /**** APPLICATION RoT DATA end here */
    Image$$TFM_APP_RW_STACK_END$$Base = .;

#if defined(__ARM_ARCH_6M__) || defined(__ARM_ARCH_7M__) || \
    defined(__ARM_ARCH_7EM__)
#ifdef S_DATA_PRIV_START
    /**** Privileged data area base address specified by Armv6-M/v7-M platform */
    .tfm_secure_priv_data_boundary :
    {
        . = ABSOLUTE(S_DATA_PRIV_START) ;
    } > RAM
#endif

    /*
     * Move BL2 shared area and MSP stack to the beginning of privileged data
     * area on Armv6-M/v7-M platforms.
     */

    /* shared_data and msp_stack are overlapping on purpose when
     * msp_stack is extended until the beginning of RAM, when shared_date
     * was read out by partitions
     */
#ifdef BOOT_TFM_SHARED_DATA_SIZE
    .tfm_bl2_shared_data ALIGN(TFM_LINKER_BL2_SHARED_DATA_ALIGNMENT) :
    {
        . += BOOT_TFM_SHARED_DATA_SIZE;
    } > RAM AT> RAM
#endif

    .msp_stack ALIGN(TFM_LINKER_MSP_STACK_ALIGNMENT) :
    {
        . += __msp_stack_size__;
    } > RAM
    Image$$ARM_LIB_STACK$$ZI$$Base = ADDR(.msp_stack);
    Image$$ARM_LIB_STACK$$ZI$$Limit = ADDR(.msp_stack) + SIZEOF(.msp_stack);
#endif /* defined(__ARM_ARCH_6M__) || defined(__ARM_ARCH_7M__) || \
        * defined(__ARM_ARCH_7EM__) */

    /**** PSA RoT DATA start here */

    Image$$TFM_PSA_RW_STACK_START$$Base = .;

    .TFM_PSA_ROT_LINKER_DATA ALIGN(TFM_LINKER_PSA_ROT_LINKER_DATA_ALIGNMENT) :
    {
        *tfm_psa_rot_partition*:(SORT_BY_ALIGNMENT(.data*))
        *tfm_*partition_its.*:(SORT_BY_ALIGNMENT(.data*))
        *(TFM_SP_ITS_PSA-ROT_ATTR_RW)
        *tfm_*partition_crypto.*:(SORT_BY_ALIGNMENT(.data*))
        *tfpsacrypto.*:(SORT_BY_ALIGNMENT(.data*))
        *tfpsacrypto*acceleration.*:(SORT_BY_ALIGNMENT(.data*))
        *(TFM_SP_CRYPTO_PSA-ROT_ATTR_RW)
        *tfm_*partition_platform.*:(SORT_BY_ALIGNMENT(.data*))
        *(TFM_SP_PLATFORM_PSA-ROT_ATTR_RW)
        *tfm_*partition_lds.*:(SORT_BY_ALIGNMENT(.data*))
        *(TFM_SP_LDS_PSA-ROT_ATTR_RW)
        *tfm_*partition_secure_client_service.*:(SORT_BY_ALIGNMENT(.data*))
        *(TFM_SP_SECURE_TEST_PARTITION_PSA-ROT_ATTR_RW)
        *tfm_*partition_ipc_service.*:(SORT_BY_ALIGNMENT(.data*))
        *(TFM_SP_IPC_SERVICE_TEST_PSA-ROT_ATTR_RW)
        *tfm_*partition_ps_test.*:(SORT_BY_ALIGNMENT(.data*))
        *(TFM_SP_PS_TEST_PSA-ROT_ATTR_RW)
        *(TFM_*_PSA-ROT_ATTR_RW)
        . = ALIGN(4);
    } > RAM AT> FLASH
    Image$$TFM_PSA_ROT_LINKER_DATA$$RW$$Base = ADDR(.TFM_PSA_ROT_LINKER_DATA);
    Image$$TFM_PSA_ROT_LINKER_DATA$$RW$$Limit = ADDR(.TFM_PSA_ROT_LINKER_DATA) + SIZEOF(.TFM_PSA_ROT_LINKER_DATA);

    .TFM_PSA_ROT_LINKER_BSS ALIGN(4) (NOLOAD) :
    {
        start_of_TFM_PSA_ROT_LINKER = .;
        *tfm_psa_rot_partition*:(SORT_BY_ALIGNMENT(.bss*))
        *tfm_psa_rot_partition*:*(COMMON)
        *tfm_*partition_its.*:(SORT_BY_ALIGNMENT(.bss*))
        *tfm_*partition_its.*:*(COMMON)
        *(TFM_SP_ITS_PSA-ROT_ATTR_ZI)
        *tfm_*partition_crypto.*:(SORT_BY_ALIGNMENT(.bss*))
        *tfm_*partition_crypto.*:*(COMMON)
        *tfpsacrypto.*:(SORT_BY_ALIGNMENT(.bss*))
        *tfpsacrypto.*:*(COMMON)
        *tfpsacrypto*acceleration.*:(SORT_BY_ALIGNMENT(.bss*))
        *tfpsacrypto*acceleration.*:*(COMMON)
        *(TFM_SP_CRYPTO_PSA-ROT_ATTR_ZI)
        *tfm_*partition_platform.*:(SORT_BY_ALIGNMENT(.bss*))
        *tfm_*partition_platform.*:*(COMMON)
        *(TFM_SP_PLATFORM_PSA-ROT_ATTR_ZI)
        *tfm_*partition_lds.*:(SORT_BY_ALIGNMENT(.bss*))
        *tfm_*partition_lds.*:*(COMMON)
        *(TFM_SP_LDS_PSA-ROT_ATTR_ZI)
        *tfm_*partition_secure_client_service.*:(SORT_BY_ALIGNMENT(.bss*))
        *tfm_*partition_secure_client_service.*:*(COMMON)
        *(TFM_SP_SECURE_TEST_PARTITION_PSA-ROT_ATTR_ZI)
        *tfm_*partition_ipc_service.*:(SORT_BY_ALIGNMENT(.bss*))
        *tfm_*partition_ipc_service.*:*(COMMON)
        *(TFM_SP_IPC_SERVICE_TEST_PSA-ROT_ATTR_ZI)
        *tfm_*partition_ps_test.*:(SORT_BY_ALIGNMENT(.bss*))
        *tfm_*partition_ps_test.*:*(COMMON)
        *(TFM_SP_PS_TEST_PSA-ROT_ATTR_ZI)
        *(TFM_*_PSA-ROT_ATTR_ZI)
        . += (. - start_of_TFM_PSA_ROT_LINKER) ? 0 : 4;
        . = ALIGN(TFM_LINKER_PSA_ROT_LINKER_DATA_ALIGNMENT);
    } > RAM AT> RAM
    Image$$TFM_PSA_ROT_LINKER_DATA$$ZI$$Base = ADDR(.TFM_PSA_ROT_LINKER_BSS);
    Image$$TFM_PSA_ROT_LINKER_DATA$$ZI$$Limit = ADDR(.TFM_PSA_ROT_LINKER_BSS) + SIZEOF(.TFM_PSA_ROT_LINKER_BSS);

    /**** PSA RoT DATA end here */
    Image$$TFM_PSA_RW_STACK_END$$Base = .;

#ifdef RAM_VECTORS_SUPPORT
    .ramVectors ALIGN(TFM_LINKER_RAM_VECTORS_ALIGNMENT) (NOLOAD) :
    {
        __ram_vectors_start__ = .;
        KEEP(*(.ram_vectors))
        __ram_vectors_end__   = .;
    } > RAM
    .TFM_DATA __ram_vectors_end__ :
#else

    .TFM_DATA ALIGN(4) :
#endif
    {
        *(SORT_BY_ALIGNMENT(CodeQuickAccess))       /* CodeQuickAccess sections */ //NXP
        *(SORT_BY_ALIGNMENT(DataQuickAccess))       /* DataQuickAccess sections */ //NXP
        *(SORT_BY_ALIGNMENT(.data*))

        KEEP(*(.jcr*))
        . = ALIGN(4);

    } > RAM AT> FLASH
    Image$$ER_TFM_DATA$$RW$$Base = ADDR(.TFM_DATA);
    Image$$ER_TFM_DATA$$RW$$Limit = ADDR(.TFM_DATA) + SIZEOF(.TFM_DATA);

    .TFM_BSS ALIGN(4) (NOLOAD) :
    {
        __bss_start__ = .;

        /* The runtime partition placed order is same as load partition */
        __partition_runtime_start__ = .;
        KEEP(*(.bss.part_runtime))
        __partition_runtime_end__ = .;
        . = ALIGN(4);

        /* The runtime service placed order is same as load partition */
        __service_runtime_start__ = .;
        KEEP(*(.bss.serv_runtime))
        __service_runtime_end__ = .;

        *(SORT_BY_ALIGNMENT(.bss*))
        *(COMMON)
        . = ALIGN(4);
        __bss_end__ = .;
    } > RAM AT> RAM
    Image$$ER_TFM_DATA$$ZI$$Base = ADDR(.TFM_BSS);
    Image$$ER_TFM_DATA$$ZI$$Limit = ADDR(.TFM_BSS) + SIZEOF(.TFM_BSS);
    Image$$ER_PART_RT_POOL$$ZI$$Base = __partition_runtime_start__;
    Image$$ER_PART_RT_POOL$$ZI$$Limit = __partition_runtime_end__;
    Image$$ER_SERV_RT_POOL$$ZI$$Base = __service_runtime_start__;
    Image$$ER_SERV_RT_POOL$$ZI$$Limit = __service_runtime_end__;

    Image$$ER_TFM_DATA$$Base = ADDR(.TFM_DATA);
    Image$$ER_TFM_DATA$$Limit = ADDR(.TFM_DATA) + SIZEOF(.TFM_DATA) + SIZEOF(.TFM_BSS);

#if defined(CONFIG_TFM_USE_TRUSTZONE)
    Image$$ER_VENEER$$Base = ADDR(.gnu.sgstubs);
    Image$$VENEER_ALIGN$$Limit = ADDR(.sgstubs_end);

#if defined(TFM_LINKER_VENEERS_SIZE)
    ASSERT ((Image$$VENEER_ALIGN$$Limit - Image$$ER_VENEER$$Base) <= TFM_LINKER_VENEERS_SIZE, "Veneer region overflowed")
#endif

#if defined(VENEER_PLACE_IN_SRAM) && (VENEER_PLACE_IN_SRAM == 1)
    ASSERT (Image$$ER_VENEER$$Base == NSC_VENEER_START,
            "CMSE veneer base is not at NSC_VENEER_START")
    ASSERT ((Image$$VENEER_ALIGN$$Limit - Image$$ER_VENEER$$Base) <= NSC_VENEER_SLOT_SIZE,
            "CMSE veneer region exceeds NSC veneer slot")
#endif
#endif

    Load$$LR$$LR_NS_PARTITION$$Base = NS_PARTITION_START;

#ifdef BL2
    Load$$LR$$LR_SECONDARY_PARTITION$$Base = SECONDARY_PARTITION_START;
#endif /* BL2 */
// --------- NXP --------------
#ifdef TFM_WIFI_FLASH_REGION
    /* Reserved region for connectivity firmware, made accessible to NS application. */
    Load$$LR$$LR_WIFI_FLASH_REGION$$Base = WIFI_FLASH_REGION_START;
#endif /* TFM_WIFI_FLASH_REGION */

#ifdef TFM_EL2GO_DATA_IMPORT_REGION
    /* Reserved region for EL2GO offline-provisioned blobs, made accessible to NS application. */
    Load$$LR$$LR_EL2GO_DATA_IMPORT_REGION$$Base = EL2GO_DATA_IMPORT_REGION_START;
#endif /* TFM_EL2GO_DATA_IMPORT_REGION */

#ifdef TFM_EL2GO_CMPA_REGION
    /* CMPA region for EL2GO apps, made accessible to NS application. */
    Load$$LR$$LR_EL2GO_CMPA_REGION$$Base = EL2GO_CMPA_REGION_START;
#endif /* TFM_EL2GO_CMPA_REGION */

/* ncache is a non-cacheable memory region intended for data that must bypass cache operations, such as DMA buffers or shared memory with peripherals. */
#ifdef TFM_NCACHE_REGION_ENABLE
  /* Non-cacheable data section */
  __NCACHE_REGION_START = 0x30200000;
  __NCACHE_REGION_SIZE  = 0x00200000;
  __base_NCACHE_REGION = __NCACHE_REGION_START;
  __top_NCACHE_REGION  = __NCACHE_REGION_SIZE;
  .ncache.init : 
  {
    __noncachedata_start__ = .;   /* create a global symbol at ncache data start */
    *(NonCacheable.init)
    . = ALIGN(4);
    __noncachedata_init_end__ = .;   /* create a global symbol at initialized ncache data end */
  } > m_ncache
  . = __noncachedata_init_end__;
  .ncache :
  {
    *(NonCacheable)
    . = ALIGN(4);
    __noncachedata_end__ = .;     /* define a global symbol at ncache data end */
  } > m_ncache
#endif /* TFM_NCACHE_REGION_ENABLE */
// --------- NXP end --------------
    PROVIDE(__stack = Image$$ARM_LIB_STACK$$ZI$$Limit);
}