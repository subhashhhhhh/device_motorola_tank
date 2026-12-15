#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

DEVICE_PATH := device/motorola/tank

# Inherit from motorola sm7450-common
include device/motorola/sm7450-common/BoardConfigCommon.mk

# Bootloader
TARGET_BOOTLOADER_BOARD_NAME := tank

# Partitions (exact values from tank gpt.bin)
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 134217728
BOARD_MOT_DP_GROUP_SIZE := 11165237248 # ( BOARD_SUPER_PARTITION_SIZE - 4MB )
BOARD_SUPER_PARTITION_SIZE := 11169431552
BOARD_PRODUCTIMAGE_PARTITION_RESERVED_SIZE := 104857600

# Properties
TARGET_PRODUCT_PROP += $(DEVICE_PATH)/product.prop
TARGET_SYSTEM_EXT_PROP += $(DEVICE_PATH)/system_ext.prop
TARGET_VENDOR_PROP += $(DEVICE_PATH)/vendor.prop

# Recovery
TARGET_RECOVERY_UI_MARGIN_HEIGHT := 90

# Security
BOOT_SECURITY_PATCH := 2026-10-01
VENDOR_SECURITY_PATCH := $(BOOT_SECURITY_PATCH)

# Verified Boot
BOARD_AVB_ROLLBACK_INDEX := 29
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX := $(PLATFORM_SECURITY_PATCH_TIMESTAMP)

# Inherit from the proprietary version
include vendor/motorola/tank/BoardConfigVendor.mk

# Previous-boot kernel log copy (pstore), readable by shell
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/pstore

# USB-C port control (init writes the UDC soft_connect and usbcore authorized_default)
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/usbport
BOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/usbport-vendor
