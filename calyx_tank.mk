#
# SPDX-FileCopyrightText: The CalyxOS Project
# SPDX-License-Identifier: Apache-2.0
#

# Inherit the Lineage-style device product, then CalyxOS phone config.
$(call inherit-product, device/motorola/tank/lineage_tank.mk)
$(call inherit-product, vendor/calyx/config/common_phone.mk)

PRODUCT_NAME := calyx_tank
