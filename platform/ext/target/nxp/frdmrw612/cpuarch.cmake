#-------------------------------------------------------------------------------
# Copyright (c) 2020, Arm Limited. All rights reserved.
# Copyright 2023-2024, 2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
#
#-------------------------------------------------------------------------------

# cpuarch.cmake is used to set things that related to the platform that are both
# immutable and global, which is to say they should apply to any kind of project
# that uses this platform. In practise this is normally compiler definitions and
# variables related to hardware.

# Set architecture and CPU
set(TFM_SYSTEM_PROCESSOR cortex-m33)
set(TFM_SYSTEM_ARCHITECTURE armv8-m.main)
set(TFM_SYSTEM_DSP 0)

# Set processor type for NXP MCUx SDK
add_definitions(-DCPU_RW612ETA2I)

# Define serial port ID
add_definitions(-DSERIAL_PORT_TYPE_UART=1)

# els_pkc is a pre-built hard-float library required by BL2 platform sources
# (board.c, Driver_Flash_iap_frdmrw612_iped.c use mcuxClEls for IPED/flash).
# BL2 must be compiled and linked with the same float ABI as this library.
# The ROM bootloader initializes the FPU before jumping to BL2 on RW61x,
# so hard-float in BL2 is safe on this platform.
set(PLATFORM_BL2_FLOAT_ABI "hard" CACHE STRING
    "BL2 float ABI override for platforms with hard-float pre-built libraries")