# Device Tree for Motorola Edge 50 (`tank` / XT2407-2)

LineageOS 23.2 (Android 16) device configuration for the **Motorola Edge 50** (`tank`, Snapdragon 7 Gen 1 Accelerated Edition / SM7450-AB).

## Device Specifications

| Spec | Details |
| :--- | :--- |
| **SoC** | Qualcomm Snapdragon 7 Gen 1 Accelerated Edition (`SM7450`, `taro`/`diwali`) |
| **Display** | 6.7" pOLED, 1220 × 2712, 120 Hz (Tianma NT37706) |
| **Fingerprint** | Goodix optical UDFPS with hardware DRM LHBM |
| **Rear Cameras** | 50 MP IMX896 (OIS) + 10 MP S5K3K1 Telephoto (OIS) + 13 MP GC13A2 Ultrawide |
| **Front Camera** | 32 MP S5KJD1 |
| **Connectivity** | 5G, Dual SIM + eSIM, Wi-Fi 6E (`qca6750`), Bluetooth, NFC (`st21nfc`) |
| **Audio** | Stereo speakers (`aw882xx`) |
| **SELinux** | Enforcing |

## What Works
- Boot, 120 Hz display, touch, Lineage Recovery (with touch)
- 5G / LTE / VoLTE / IMS, physical SIM + eSIM management
- Wi-Fi 6E, Bluetooth, NFC
- Stereo speakers & volume control, microphone
- All 4 cameras (photo + 4K video recording)
- Goodix optical UDFPS fingerprint sensor (with DRM LHBM)
- Vibration (RichTap), sensors, wired charging

## Local Manifest (`lineage-23.2`)

Save as `.repo/local_manifests/tank.xml`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<manifest>
  <!-- Device & Kernel -->
  <project name="viquitukings/android_device_motorola_tank" path="device/motorola/tank" remote="github" revision="lineage-23.2" />
  <project name="viquitukings/android_device_motorola_sm7450-common" path="device/motorola/sm7450-common" remote="github" revision="lineage-23.2" />
  <project name="viquitukings/android_device_motorola_tank-kernel" path="device/motorola/tank-kernel" remote="github" revision="lineage-23.2" />

  <!-- Proprietary Vendor Blobs -->
  <project name="viquitukings/proprietary_vendor_motorola_tank" path="vendor/motorola/tank" remote="github" revision="lineage-23.2" />
  <project name="viquitukings/proprietary_vendor_motorola_sm7450-common" path="vendor/motorola/sm7450-common" remote="github" revision="lineage-23.2" />
</manifest>
```

## Building

```bash
source build/envsetup.sh
lunch lineage_tank-bp4a-user
m bacon
```

> **Note:** If you want MindTheGapps 16.0 integrated into the build, place it at `vendor/mindthegapps/mindthegapps.mk` (included automatically via `inherit-product-if-exists`). Otherwise, a clean Vanilla build is produced.

## Kernel Source (GPLv2)
Based on Motorola's official SM7450 (`tank`) kernel source (`MotorolaMobilityLLC/kernel-msm`).
