#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

# Inherit from those products. Most specific first.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
TARGET_SUPPORTS_OMX_SERVICE := false
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)

# Inherit from tank device
$(call inherit-product, device/motorola/tank/device.mk)

# Inherit some common Voltage stuff.
$(call inherit-product, vendor/voltage/config/common_full_phone.mk)


PRODUCT_NAME := voltage_tank
PRODUCT_DEVICE := tank
PRODUCT_MANUFACTURER := motorola
PRODUCT_BRAND := motorola
PRODUCT_MODEL := motorola edge 50

PRODUCT_GMS_CLIENTID_BASE := android-motorola

# StarkOS: honest identity (no stock Moto disguise). Values come from build.sh:
# STARK_FINGERPRINT=stark/tank/tank:17/<BUILD_ID>/<job>:user/release-keys
ifneq ($(STARK_FINGERPRINT),)
PRODUCT_BUILD_PROP_OVERRIDES += \
    DeviceProduct="$(or $(STARK_PRODUCT),tank)" \
    BuildDesc="$(STARK_DESC)" \
    BuildFingerprint="$(STARK_FINGERPRINT)"
endif

# OTA updater (Voltage only adds it for OFFICIAL builds). Server URL is pointed at our R2 by build.sh.
PRODUCT_PACKAGES += \
    Updater
