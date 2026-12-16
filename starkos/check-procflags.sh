#!/bin/bash
# StarkOS v20/v21 publish gate: refuse a build that lacks the boot-brick fix (v19: all apps aborted at fork in
# art::jit::JitCodeCache::PostForkChildAction) or the proc_flags_off escape hatch, or the v21 WebView jitless fix
# (v20: every WebView renderer crashed, V8 CodeRange OOM) / v21 duress finger reboot.
# Usage (run on the build VM, from /work/src):
#   check-procflags.sh [OUT_PRODUCT_DIR | signed-target_files.zip]
# Default: out/target/product/tank. Exit 0 = ok, 3 = FAIL (do not publish).
set -uo pipefail
SRC=${SRC:-/work/src}
IN=${1:-$SRC/out/target/product/tank}
DEAPEXER=${DEAPEXER:-$SRC/out/host/linux-x86/bin/deapexer}
DEBUGFS=${DEBUGFS:-$SRC/out/host/linux-x86/bin/debugfs_static}
W=$(mktemp -d "${TMPDIR:-/tmp}/procflags.XXXXXX"); trap 'rm -rf "$W"' EXIT
FAIL=0
fail() { echo "FAIL: $*"; FAIL=1; }
ok()   { echo "ok:   $*"; }

# --- stage the needed files into $W/{apex,framework.jar,services.jar,plat_property_contexts,plat_sepolicy.cil}
if [ -d "$IN" ]; then
  S=$IN/system
  cp "$S/apex/com.android.art.capex" "$W/art.capex" 2>/dev/null || cp "$S/apex/com.android.art.apex" "$W/art.capex" 2>/dev/null
  cp "$S/framework/framework.jar" "$W/framework.jar"; cp "$S/framework/services.jar" "$W/services.jar"
  cp "$S/etc/selinux/plat_property_contexts" "$W/plat_property_contexts"; cp "$S/etc/selinux/plat_sepolicy.cil" "$W/plat_sepolicy.cil"
elif [ -f "$IN" ]; then
  for pair in "SYSTEM/apex/com.android.art.capex:art.capex" "SYSTEM/apex/com.android.art.apex:art.capex" \
              "SYSTEM/framework/framework.jar:framework.jar" "SYSTEM/framework/services.jar:services.jar" \
              "SYSTEM/etc/selinux/plat_property_contexts:plat_property_contexts" "SYSTEM/etc/selinux/plat_sepolicy.cil:plat_sepolicy.cil"; do
    unzip -p "$IN" "${pair%%:*}" > "$W/${pair##*:}.tmp" 2>/dev/null && [ -s "$W/${pair##*:}.tmp" ] && mv "$W/${pair##*:}.tmp" "$W/${pair##*:}"
  done
else
  echo "FAIL: $IN is neither a directory nor a zip"; exit 3
fi
for f in art.capex framework.jar services.jar plat_property_contexts plat_sepolicy.cil; do
  [ -s "$W/$f" ] || { echo "FAIL: $f not found in $IN"; exit 3; }
done

# --- 1) libart.so inside the com.android.art APEX must carry the ART fix strings
mkdir -p "$W/apex"
if unzip -p "$W/art.capex" original_apex > "$W/art.apex" 2>/dev/null && [ -s "$W/art.apex" ]; then :; else cp "$W/art.capex" "$W/art.apex"; fi
export ANDROID_HOST_OUT=${ANDROID_HOST_OUT:-$SRC/out/host/linux-x86}
"$DEAPEXER" --debugfs_path "$DEBUGFS" extract "$W/art.apex" "$W/apex" >"$W/deapexer.log" 2>&1 || tail -3 "$W/deapexer.log"
LIBART=$(ls "$W"/apex/lib64/libart.so 2>/dev/null)
[ -n "$LIBART" ] || { echo "FAIL: could not extract lib64/libart.so from the com.android.art APEX"; exit 3; }
LS=$(strings -n 8 "$LIBART")
grep -qF 'StarkOS v20: kernel grapheneos_flags deny executable memory' <<<"$LS" && ok "libart.so (com.android.art apex) has the code cache guard" || fail "libart.so lacks the v20 code cache guard (RX memfd JIT cache would abort apps at fork)"
grep -qF 'StarkOS v20: could not create private JIT region' <<<"$LS" && ok "libart.so has the non-fatal region fallback" || fail "libart.so lacks the non-fatal private region fallback"
grep -qF 'Could not create private region after zygote fork' <<<"$LS" && ok "system_server keeps the hard failure message" || fail "unexpected libart: fatal message gone entirely"

# --- 2) framework/services dex: escape hatch
dexstr() { unzip -p "$1" 'classes*.dex' | strings -n 6; }
FW=$(dexstr "$W/framework.jar"); SV=$(dexstr "$W/services.jar")
grep -qF 'persist.starkos.proc_flags_off' <<<"$FW" && grep -qF 'sys.starkos.proc_flags_off' <<<"$FW" && ok "framework.jar has both proc_flags_off props" || fail "framework.jar lacks the proc_flags_off props"
grep -qF 'isProcFlagsDisabled' <<<"$SV" && ok "services.jar (ProcessList) calls isProcFlagsDisabled" || fail "services.jar ProcessList does not call isProcFlagsDisabled"

# v21: WebView renderer flags from the client app + jitless signal, duress finger reboot
grep -qF 'StarkOS v21: WebView renderer ' <<<"$SV" && grep -qF 'not setting DENY_EXECMEM (fail open)' <<<"$SV" \
  && ok "services.jar has the v21 WebView client resolution + fail-open" || fail "services.jar lacks the v21 WebView renderer flags fix (WebView renderers would crash with V8 CodeRange OOM)"
grep -qF 'getWebViewProcessFlags' <<<"$SV" && ok "services.jar ProcessList has getWebViewProcessFlags" || fail "services.jar ProcessList lacks getWebViewProcessFlags"
grep -qF 'webViewProviderStartsRenderersJitless' <<<"$FW" && grep -qF 'isWebViewJitlessSignalled' <<<"$FW" && grep -qF 'app.vanadium.webview' <<<"$FW" \
  && ok "framework.jar SELinuxFlags has the jitless provider guard" || fail "framework.jar SELinuxFlags lacks the v21 jitless provider guard"
grep -qF 'isWebViewDclRestricted' <<<"$FW" && grep -qF 'isExecmemBlocked' <<<"$FW" \
  && ok "framework.jar Environment has isWebViewDclRestricted + isExecmemBlocked (Vanadium jitless API)" || fail "framework.jar Environment lacks the Vanadium jitless API (isWebViewDclRestricted/isExecmemBlocked)"
grep -qF 'system_browser_package_names' <<<"$FW" && ok "framework.jar has BrowserUtils (system browser JIT in isolated processes only)" || fail "framework.jar lacks system_browser_package_names"
grep -qF 'StarkOS v21: duress finger: rebooting after lockdown' <<<"$SV" && grep -qF 'starkos_duress' <<<"$SV" && grep -qF 'triggerLockdownThenReboot' <<<"$SV" \
  && ok "services.jar duress finger reboots after lockdown" || fail "services.jar lacks the v21 duress finger reboot"

# --- 3) sepolicy: contexts + system_server read
grep -qE '^persist\.starkos\.proc_flags_off +u:object_r:shell_prop:s0' "$W/plat_property_contexts" && grep -qE '^sys\.starkos\.proc_flags_off +u:object_r:shell_prop:s0' "$W/plat_property_contexts" \
  && ok "plat_property_contexts maps both props to shell_prop" || fail "plat_property_contexts lacks proc_flags_off entries"
grep -qE '^\(allow system_server shell_prop \(file \([^)]*read' "$W/plat_sepolicy.cil" && ok "sepolicy: system_server can read shell_prop" || fail "sepolicy: system_server cannot read shell_prop"

[ "$FAIL" = 0 ] && { echo "PROCFLAGS GATE OK"; exit 0; }
echo "PROCFLAGS GATE FAILED: do not publish"; exit 3
