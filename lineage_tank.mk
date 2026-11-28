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

# Inherit some common Lineage stuff.
$(call inherit-product, vendor/lineage/config/common_full_phone.mk)

# Integrated MindTheGapps 16.0 (arm64, optional if vendor/mindthegapps is present)
$(call inherit-product-if-exists, vendor/mindthegapps/mindthegapps.mk)

PRODUCT_NAME := lineage_tank
PRODUCT_DEVICE := tank
PRODUCT_MANUFACTURER := motorola
PRODUCT_BRAND := motorola
PRODUCT_MODEL := motorola edge 50

PRODUCT_GMS_CLIENTID_BASE := android-motorola

PRODUCT_BUILD_PROP_OVERRIDES += \
    DeviceProduct="tank_g" \
    BuildDesc="tank_g-user 16 W1UWS36H.76-48-7 6c5ba5-526d3f release-keys" \
    BuildFingerprint="motorola/tank_g/tank:16/W1UWS36H.76-48-7/6c5ba5-526d3f:user/release-keys"
