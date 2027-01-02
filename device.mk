#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

# Boot animation
TARGET_SCREEN_HEIGHT := 2712
TARGET_SCREEN_WIDTH := 1220

# Screen
TARGET_SCREEN_DENSITY := 450

# AAPT
PRODUCT_AAPT_CONFIG := normal
PRODUCT_AAPT_PREF_CONFIG := 450dpi
PRODUCT_AAPT_PREBUILT_DPI := xxxhdpi xxhdpi xhdpi hdpi

BOARD_SHIPPING_API_LEVEL := 31
PRODUCT_SHIPPING_API_LEVEL := 31

# Inherit from motorola sm7450-common
$(call inherit-product, device/motorola/sm7450-common/sm7450.mk)

# Prebuilt GKI kernel and DTB
PRODUCT_COPY_FILES += \
    device/motorola/tank-kernel/Image:kernel \
    device/motorola/tank-kernel/dtb.img:dtb.img

# Overlay
PRODUCT_PACKAGES += \
    FrameworksResDevice \
    LineageSystemUIDevice \
    SystemUIResDevice \
    UpdaterResDevice

# Audio (sku_diwali from tank stock ROM)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/audio/sku_diwali/audio_effects.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_diwali/audio_effects.xml \
    $(LOCAL_PATH)/configs/audio/sku_diwali/audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_diwali/audio_policy_configuration.xml \
    $(LOCAL_PATH)/configs/audio/sku_diwali/mixer_paths_diwali_qrd.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_diwali/mixer_paths_diwali_qrd.xml \
    $(LOCAL_PATH)/configs/audio/sku_diwali/resourcemanager_diwali_qrd.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_diwali/resourcemanager_diwali_qrd.xml \
    $(LOCAL_PATH)/configs/audio/sku_diwali_qssi/audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_diwali_qssi/audio_policy_configuration.xml \
    $(LOCAL_PATH)/configs/audio/audio_policy_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_volumes.xml \
    $(LOCAL_PATH)/configs/audio/audio_ext_spkr.conf:$(TARGET_COPY_OUT_VENDOR)/etc/audio_ext_spkr.conf \
    $(LOCAL_PATH)/configs/audio/default_volume_tables.xml:$(TARGET_COPY_OUT_VENDOR)/etc/default_volume_tables.xml \
    $(LOCAL_PATH)/configs/audio/microphone_characteristics.xml:$(TARGET_COPY_OUT_VENDOR)/etc/microphone_characteristics.xml \
    $(LOCAL_PATH)/configs/audio/usecaseKvManager.xml:$(TARGET_COPY_OUT_VENDOR)/etc/usecaseKvManager.xml

# Media profiles (all 6 cameras 0-5 with 4K 2160p H.264, in product/etc for highest search priority)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/media/media_profiles_V1_0.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/media_profiles_V1_0.xml \
    $(LOCAL_PATH)/configs/media/media_profiles_V1_0.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/media_profiles_diwali_v0.xml \
    $(LOCAL_PATH)/configs/media/media_profiles_V1_0.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/media_profiles_diwali_v1.xml \
    $(LOCAL_PATH)/configs/media/media_profiles_V1_0.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/media_profiles_diwali_v2.xml

# Fingerprint
PRODUCT_PACKAGES += \
    android.hardware.biometrics.fingerprint@2.3-service.moto_sm7450_fod

# Init
PRODUCT_PACKAGES += \
    init.mmi.overlay.rc \
    init.vendor.st21nfc.rc

# NFC
PRODUCT_PACKAGES += \
    android.hardware.nfc-service.st \
    com.android.nfc_extras \
    Tag

# PowerShare
PRODUCT_PACKAGES += \
    vendor.lineage.powershare-service.default

$(call soong_config_set,lineage_powershare,powershare_path,/sys/class/power_supply/wireless/device/tx_mode)

# SecureElement
PRODUCT_PACKAGES += \
    android.hardware.secure_element@1.2-service-gto

# Soong namespaces
PRODUCT_SOONG_NAMESPACES += $(LOCAL_PATH)

# Vibrator
$(call soong_config_set,qti_vibrator,effect_lib,libqtivibratoreffect.moto_sm7450-richtap)
$(call soong_config_set_bool,qti_vibrator,use_effect_stream,true)

# VINTF
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE += device/motorola/tank/vintf/framework_compatibility_matrix.xml
DEVICE_MANIFEST_FILE += device/motorola/tank/vintf/manifest.xml
PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false

# Inherit from vendor blobs
$(call inherit-product, vendor/motorola/tank/tank-vendor.mk)

# World APN list (LineageOS vendor/apn)
PRODUCT_PACKAGES += apns-conf.xml

# Previous-boot kernel log copy (pstore)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/starkos/init/pstore-last.rc:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/init/pstore-last.rc \
    $(LOCAL_PATH)/starkos/init/starkos-hardening.rc:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/init/starkos-hardening.rc \
    $(LOCAL_PATH)/starkos/init/starkos-usb-port.rc:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/init/starkos-usb-port.rc

# Vanadium browser + system WebView + config (GrapheneOS-signed, store-updatable). Replaces Jellyfish.
PRODUCT_PACKAGES += \
    VanadiumBrowser \
    VanadiumWebView \
    VanadiumConfig

# v22: StarkCamera replaces Aperture (build.sh checks and copies the APK, see starkos/camera/Android.bp)
PRODUCT_PACKAGES += \
    StarkCamera

# v23: Personalise, wallpaper effects and earbud support. The lock screen clocks are inside SystemUI from v25.
# Sources: vendor/starkos, sent by start-build.sh. Module definitions are in those repos.
PRODUCT_PACKAGES += \
    AxThemePicker \
    AxWallpaperEffects \
    StarkBuds

# v27: the internet part of the home screen's search and feed. The launcher itself has no internet access.
PRODUCT_PACKAGES += \
    StarkFind

# v25: 40 fingerprint icons and 36 animations, chosen in Personalise (VoltageOS leaves them out by default)
PRODUCT_PACKAGES += \
    UdfpsIcons \
    UdfpsAnimations

# Bigger log buffers (debugging: 256K lost the Dec 12 vold hang)
# persist.logd.size from build.prop is ignored at logd start; ro.logd.size is read at boot
PRODUCT_PRODUCT_PROPERTIES += ro.logd.size=16M
# v12: mirror the kernel log into logd (logcat -b kernel), readable by shell. Default is off on user builds.
PRODUCT_PRODUCT_PROPERTIES += ro.logd.kernel=true
