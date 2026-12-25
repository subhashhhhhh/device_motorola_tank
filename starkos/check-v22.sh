#!/bin/bash
# StarkOS v22 publish gate (run on the build VM from /work/src): the v22 changes must really be inside the image.
# Usage: check-v22.sh [signed-target_files.zip | OUT_PRODUCT_DIR]   (default: out/target/product/tank)
# Optional env: CAM_CERT (sha256 of the camera signer, default: read from /work/prebuilt/camera/Camera.apk),
#               PWR_SHA  (sha256 of the power key module, default: PWRKEY_KO or /work/kernel/out/v22-pwrkey/pm8941-pwrkey.ko).
# Exit 0 = ok, 3 = FAIL (do not publish).
set -uo pipefail
SRC=${SRC:-/work/src}
IN=${1:-$SRC/out/target/product/tank}
HOST=${ANDROID_HOST_OUT:-$SRC/out/host/linux-x86}
DEAPEXER=${DEAPEXER:-$HOST/bin/deapexer}; DEBUGFS=${DEBUGFS:-$HOST/bin/debugfs_static}
AAPT2=${AAPT2:-$HOST/bin/aapt2}; APKSIGNER=${APKSIGNER:-$HOST/bin/apksigner}
export PATH="$SRC/$(cd $SRC && ls -d prebuilts/jdk/jdk*/linux-x86/bin | sort -V | tail -1):$PATH"
W=$(mktemp -d "${TMPDIR:-/tmp}/v22gate.XXXXXX"); trap 'rm -rf "$W"' EXIT
FAIL=0
fail() { echo "FAIL: $*"; FAIL=1; }
ok()   { echo "ok:   $*"; }

# stage: name:path-in-zip-or-product-dir
stage() {
  local name=$1 zpath=$2
  if [ -d "$IN" ]; then
    local d; d=$(echo "$zpath" | sed 's#^SYSTEM_EXT/#system_ext/#; s#^SYSTEM/#system/#; s#^PRODUCT/#product/#; s#^VENDOR_DLKM/#vendor_dlkm/#')
    cp "$IN/$d" "$W/$name" 2>/dev/null
  else
    unzip -p "$IN" "$zpath" > "$W/$name.tmp" 2>/dev/null && [ -s "$W/$name.tmp" ] && mv "$W/$name.tmp" "$W/$name"
  fi
  [ -s "$W/$name" ] || { echo "FAIL: $zpath not found in $IN"; FAIL=1; return 1; }
}
stage services.jar SYSTEM/framework/services.jar
stage framework.jar SYSTEM/framework/framework.jar
stage framework-res.apk SYSTEM/framework/framework-res.apk
stage carrierconfig.apk SYSTEM_EXT/priv-app/CarrierConfig/CarrierConfig.apk
stage camera.apk PRODUCT/app/StarkCamera/StarkCamera.apk
if [ -f "$W/services.jar" ]; then
  stage art.capex SYSTEM/apex/com.android.art.capex || stage art.capex SYSTEM/apex/com.android.art.apex
fi
[ "$FAIL" = 0 ] || { echo "V22 GATE FAILED (missing files): do not publish"; exit 3; }

dexstr() { unzip -p "$1" 'classes*.dex' | strings -n 6; }
SV=$(dexstr "$W/services.jar"); FW=$(dexstr "$W/framework.jar")

# (1) CpuTracker: backoff string only exists in the v22 AppProfiler
grep -qF 'StarkOS v22: CpuTracker delay <= 0 repeatedly' <<<"$SV" && ok "services.jar AppProfiler has the CpuTracker spin backoff" || fail "services.jar lacks the v22 CpuTracker fix"
# (2) USB port lock
grep -qF 'port security holds the gadget disconnected, deferring the restore of the default functions' <<<"$SV" && ok "services.jar UsbDeviceManager defers the restore while the gadget is held disconnected" || fail "services.jar lacks the v22 UsbDeviceManager guard"
grep -qF 'port security hold ended, restoring the default USB functions' <<<"$SV" && grep -qF 'timed out waiting for the deferred USB function restore' <<<"$SV" && grep -qF 'deferred restore of the default functions failed' <<<"$SV" \
  && ok "services.jar applies the deferred default functions when the hold ends" || fail "services.jar lacks the v22 deferred USB function restore"
grep -qF 'isPortSecuritySupported' <<<"$FW" && ok "framework.jar UsbManager lets enable reach the hooks" || fail "framework.jar lacks the v22 UsbManager change"
grep -qF 'isGadgetHeldDisconnected failed' <<<"$SV" && ok "services.jar has UsbPortSecurityHooks.isGadgetHeldDisconnected callers" || fail "services.jar lacks isGadgetHeldDisconnected guard"
# (4) Optimizing apps notification: framework strings + channels, services UI, ART hooks
ARSC=$( (unzip -p "$W/framework-res.apk" resources.arsc | strings -n 8; unzip -p "$W/framework-res.apk" resources.arsc | strings -el -n 8) )
grep -qF 'Optimizing apps (%1$d of %2$d)' <<<"$ARSC" && grep -qF 'Tap to restart' <<<"$ARSC" && ok "framework-res has 'Optimizing apps (X of N)' and 'Tap to restart'" || fail "framework-res lacks the v22 dexopt notification strings"
grep -qF 'BACKGROUND_DEXOPT_COMPLETED' <<<"$FW" && ok "framework.jar has the dexopt notification channels" || fail "framework.jar lacks the dexopt notification channels"
grep -qF 'onBgDexoptProgressUpdate failed' <<<"$SV" && grep -qF 'imperceptible-after-bg-dexopt' <<<"$SV" && grep -qF 'bg-dexopt-completed' <<<"$SV" && ok "services.jar has BgDexoptUi (guarded)" || fail "services.jar lacks BgDexoptUi"
export ANDROID_HOST_OUT=$HOST
mkdir -p "$W/apex"
if unzip -p "$W/art.capex" original_apex > "$W/art.apex" 2>/dev/null && [ -s "$W/art.apex" ]; then :; else cp "$W/art.capex" "$W/art.apex"; fi
"$DEAPEXER" --debugfs_path "$DEBUGFS" extract "$W/art.apex" "$W/apex" >"$W/deapexer.log" 2>&1 || tail -3 "$W/deapexer.log"
SART=$(ls "$W"/apex/javalib/service-art.jar 2>/dev/null)
if [ -n "$SART" ]; then
  AS=$(dexstr "$SART")
  grep -qF 'progress UI update failed' <<<"$AS" && grep -qF 'Failed to start the boot-time dexopt job' <<<"$AS" && ok "service-art.jar (com.android.art apex) has the dexopt progress hooks (guarded)" || fail "service-art.jar lacks the v22 dexopt progress hooks"
else
  fail "could not extract javalib/service-art.jar from the com.android.art APEX ($(ls $W/apex 2>/dev/null | tr '\n' ' '))"
fi
# (3) 5G bars: vendor.xml in CarrierConfig.apk has the thresholds for Jio and Airtel, nothing about VoNR
VX=$("$AAPT2" dump xmltree --file res/xml/vendor.xml "$W/carrierconfig.apk" 2>&1)
[ "$(grep -c '5g_nr_ssrsrp_thresholds_int_array' <<<"$VX")" -ge 40 ] && ok "CarrierConfig vendor.xml has $(grep -c '5g_nr_ssrsrp_thresholds_int_array' <<<"$VX") SS-RSRP arrays" || fail "CarrierConfig vendor.xml lacks the SS-RSRP arrays"
for v in -115 -105 -95 -85; do grep -qE "value=\"?$v\"? " <<<"$VX" || grep -qE "value=$v|\"$v\"" <<<"$VX" || fail "vendor.xml lacks threshold $v"; done
grep -qE '"2018"|=2018' <<<"$VX" && grep -qE '"1961"|=1961' <<<"$VX" && ok "vendor.xml filters: Jio cid 2018, Airtel cid 1961" || fail "vendor.xml lacks the Jio/Airtel carrier id filters"
grep -qiE 'vonr|volte' <<<"$VX" && fail "vendor.xml mentions VoNR/VoLTE keys (v22 must not touch them)" || ok "vendor.xml does not touch VoNR/VoLTE"
# (6) StarkCamera: package, presigned signature identical to the source APK, intents; Aperture gone
BAD=$("$AAPT2" dump badging "$W/camera.apk" 2>/dev/null)
grep -q "^package: name='com.stark.camera'" <<<"$BAD" && ok "StarkCamera package is com.stark.camera" || fail "StarkCamera package name wrong"
MF=$("$AAPT2" dump xmltree --file AndroidManifest.xml "$W/camera.apk" 2>/dev/null)
for act in android.media.action.IMAGE_CAPTURE android.media.action.VIDEO_CAPTURE android.media.action.STILL_IMAGE_CAMERA_SECURE; do
  grep -qF "\"$act\"" <<<"$MF" && ok "StarkCamera declares $act" || fail "StarkCamera lacks $act"
done
CC=$("$APKSIGNER" verify --print-certs "$W/camera.apk" 2>/dev/null | sed -n 's/^.*certificate SHA-256 digest: \([0-9a-fA-F]\{64\}\).*$/\1/p'); CC=${CC%%$'\n'*}
EXP_CAM=${CAM_CERT:-}
[ -n "$EXP_CAM" ] || EXP_CAM=$("$APKSIGNER" verify --print-certs /work/prebuilt/camera/Camera.apk 2>/dev/null | sed -n 's/^.*certificate SHA-256 digest: \([0-9a-fA-F]\{64\}\).*$/\1/p'); EXP_CAM=${EXP_CAM%%$'\n'*}
[ -n "$CC" ] && [ "$CC" = "$EXP_CAM" ] && ok "StarkCamera keeps its own signature ($CC)" || fail "StarkCamera signer '$CC' != source APK signer '$EXP_CAM'"
if [ -f "$IN" ]; then
  AP=$(unzip -l "$IN" | grep -cE 'Aperture(/|\.apk)|LineageApertureAppCommon')
else
  AP=$(find "$IN" -iname '*aperture*' 2>/dev/null | wc -l)
fi
[ "$AP" = 0 ] && ok "no Aperture in the image" || fail "Aperture still in the image ($AP entries)"
# (7) power key module: both packaged copies are the v22 module
EXP_PWR=${PWR_SHA:-}
[ -n "$EXP_PWR" ] || EXP_PWR=$(sha256sum "${PWRKEY_KO:-/work/kernel/out/v22-pwrkey/pm8941-pwrkey.ko}" 2>/dev/null | cut -d' ' -f1)
if [ -f "$IN" ]; then
  for z in VENDOR_DLKM/lib/modules/pm8941-pwrkey.ko VENDOR_BOOT/RAMDISK/lib/modules/pm8941-pwrkey.ko; do
    G=$(unzip -p "$IN" "$z" 2>/dev/null | sha256sum | cut -d' ' -f1)
    [ -n "$EXP_PWR" ] && [ "$G" = "$EXP_PWR" ] && ok "$z is the v22 power key module" || fail "$z sha256 $G != expected '$EXP_PWR'"
  done
  [ "$(unzip -l "$IN" | grep -c 'pm8941-pwrkey.ko')" = 2 ] && ok "exactly two pm8941-pwrkey.ko copies in the image" || fail "unexpected number of pm8941-pwrkey.ko copies"
else
  for f in $(find "$IN" -name pm8941-pwrkey.ko); do
    [ "$(sha256sum "$f" | cut -d' ' -f1)" = "$EXP_PWR" ] && ok "$f is the v22 module" || fail "$f is not the v22 module"
  done
fi

[ "$FAIL" = 0 ] && { echo "V22 GATE OK"; exit 0; }
echo "V22 GATE FAILED: do not publish"; exit 3
