#!/usr/bin/env python3
"""StarkOS source patches on top of VoltageOS 17. Run from the source root (/work/src).
Idempotent: every edit checks whether it is already applied. Fails loudly if an anchor is missing.
  1. Cut Voltage's spoofing hooks (PIF/props, Photos, GameProps, TrickyStore keystore, GMS signature).
  2. About screen: StarkOS logo, "StarkOS version", no Build status row.
  3. Boot animation: ours instead of Voltage's.
  4. Powerhub: Spoofing entry -> Hidden apps only.
"""
import glob, os, re, shutil, sys

DT = 'device/motorola/tank/starkos'
done = []


def edit(path, fn, label):
    s = open(path).read()
    n = fn(s)
    if n is None:
        done.append(f'= {label} (already)')
        return
    if n == s:
        sys.exit(f'FATAL: {label}: anchor not found in {path}')
    open(path, 'w').write(n)
    done.append(f'+ {label}')


def sub_once(pat, rep, flags=re.S):
    def f(s):
        n, k = re.subn(pat, rep, s, count=1, flags=flags)
        return n if k else s
    return f


def guard(marker, inner):
    def f(s):
        return None if marker in s else inner(s)
    return f


FB = 'frameworks/base'
M = '/* StarkOS: spoofing removed */'
KEEP_HOOKS = os.environ.get('SPOOF_HOOKS') == 'keep'  # diagnostic (Dec 12 vold/GMS freeze bisect)
_real_edit = edit
if KEEP_HOOKS:
    def edit(path, fn, label):  # noqa: F811 - skip section 1 only
        if path.startswith(FB):
            done.append(f'- {label} (SKIPPED: SPOOF_HOOKS=keep)')
            return
        _real_edit(path, fn, label)

# 1a. App startup hooks (GameProps + Play Integrity + Photos) in ActivityThread.handleBindApplication
edit(f'{FB}/core/java/android/app/ActivityThread.java', guard(M, sub_once(
    r'\n        GamePropsSpoofService gamePropsService = GamePropsSpoofService\.getInstance\(\);.*?'
    r'pifService\.spoofPhotosProps\(\);\n            \}\n        \}\n',
    '\n        ' + M + '\n')), 'ActivityThread spoof hooks')

# 1b. Photos hasSystemFeature spoof
edit(f'{FB}/core/java/android/app/ApplicationPackageManager.java', guard(M, sub_once(
    r'        if \(PlayIntegritySpoofService\.isPhotosPackage\(ActivityThread\.currentPackageName\(\)\)\) \{\n'
    r'.*?return spoofedResult;\n            \}\n        \}\n',
    '        ' + M + '\n')), 'ApplicationPackageManager Photos feature spoof')

# 1c. Platform signature spoof towards GMS
edit(f'{FB}/services/core/java/com/android/server/pm/ComputerEngine.java', guard(M, sub_once(
    r'if \(isGms\) \{', 'if (false && isGms) { ' + M)), 'ComputerEngine GMS signature spoof')

# 1d. TrickyStore: keystore attestation chain hacks
edit(f'{FB}/keystore/java/android/security/keystore2/AndroidKeyStoreSpi.java', guard(M, sub_once(
    r'(private static Certificate\[\] hackCertificateChainIfNeeded\(\s*String alias, Certificate\[\] chain\) \{\n)',
    r'\1        if (true) return chain; ' + M + '\n')), 'AndroidKeyStoreSpi TrickyStore chain hack')
edit(f'{FB}/keystore/java/android/security/keystore2/AndroidKeyStoreKeyPairGeneratorSpi.java', guard(M, sub_once(
    r'if \(service\.hasKeyboxes\(\)\) \{', 'if (false && service.hasKeyboxes()) { ' + M)),
    'KeyPairGeneratorSpi TrickyStore keygen hack')
# 1e. v22: the cut above left a bare TrickyStoreService.getInstance(), which still boots the dead
# service (reads spoof_* settings, parses the keybox, logs) inside every app that generates a key.
edit(f'{FB}/keystore/java/android/security/keystore2/AndroidKeyStoreKeyPairGeneratorSpi.java',
    guard('StarkOS: no TrickyStore init', sub_once(
        r'TrickyStoreService service = TrickyStoreService\.getInstance\(\);',
        'TrickyStoreService service = null; /* StarkOS: no TrickyStore init */')),
    'KeyPairGeneratorSpi TrickyStore init')

# 2. About screen
edit = _real_edit
S = 'packages/apps/Settings'
edit(f'{S}/src/com/android/settings/deviceinfo/firmwareversion/FirmwareVersionScreen.kt',
     guard('// StarkOS: no Build status', sub_once(r'\n(\s*)\+VoltageMaintainerPreference\(\)\n',
                                              r'\n\1// StarkOS: no Build status\n')), 'About: drop Build status')
edit(f'{S}/res/values/voltage_strings.xml',
     guard('>StarkOS version<', sub_once(r'(<string name="voltage_version">)[^<]*(</string>)', r'\1StarkOS version\2')),
     'About: "StarkOS version" title')
for xml in glob.glob(f'{S}/res/values-*/voltage_strings.xml'):
    s = open(xml).read()
    n = re.sub(r'(<string name="voltage_version">)[^<]*(</string>)', r'\1StarkOS version\2', s)
    if n != s:
        open(xml, 'w').write(n)
# logo: our PNG replaces the Voltage vector; layout widened for a wide logo
if os.path.exists(f'{S}/res/drawable/voltage_logo.xml'):
    os.remove(f'{S}/res/drawable/voltage_logo.xml')
os.makedirs(f'{S}/res/drawable-nodpi', exist_ok=True)
shutil.copyfile(f'{DT}/settings/voltage_logo.png', f'{S}/res/drawable-nodpi/voltage_logo.png')
done.append('+ About: StarkOS logo png')
edit(f'{S}/res/layout/voltage_logo_layout.xml', guard('StarkOS', sub_once(
    r'android:layout_width="200dp"\s*android:layout_height="200dp"\s*',
    'android:layout_width="300dp"\n        android:layout_height="wrap_content"\n'
    '        android:contentDescription="StarkOS"\n        android:layout_marginVertical="24dp"\n        ')),
    'About: logo layout')

# version value: org.voltage.version (read by Settings) = StarkOS version from env
edit('vendor/voltage/config/version.mk', guard('STARK_VERSION', sub_once(
    r'org\.voltage\.version=\$\(VOLTAGEVERSION\)', 'org.voltage.version=$(or $(STARK_VERSION),$(VOLTAGEVERSION))')),
    'version.mk: org.voltage.version <- STARK_VERSION')

# 3. Boot animation (all resolutions point at ours)
for z in glob.glob('vendor/voltage/bootanimation/*.zip'):
    shutil.copyfile(f'{DT}/bootanimation/bootanimation.zip', z)
done.append('+ bootanimation zips replaced')

# 4. Powerhub: Spoofing entry -> Hidden apps (HideAppListSettings) only
P = 'packages/apps/Powerhub'
edit(f'{P}/res/xml/powerhub_misc.xml', guard('fragments.HideAppListSettings', sub_once(
    r'android:fragment="com\.power\.hub\.fragments\.Spoofing"',
    'android:fragment="com.power.hub.fragments.HideAppListSettings"')), 'Powerhub: spoofing -> hidden apps')
for xml in glob.glob(f'{P}/res/values*/powerhub_strings.xml'):
    s = open(xml).read()
    n = re.sub(r'(<string name="spoof_screen_title">)[^<]*(</string>)', r'\1Hidden apps\2', s)
    n = re.sub(r'(<string name="spoof_screen_summary">)[^<]*(</string>)', r'\1Hide installed apps from other apps\2', n)
    if n != s:
        open(xml, 'w').write(n)
done.append('+ Powerhub strings')

# 5. logd: AOSP ignores every log size property except on debuggable automotive/desktop (b/196856709).
#    Honor them on StarkOS so Developer options "Logger buffer size" and ro.logd.size work.
edit('system/logging/logd/LogSize.cpp', guard('StarkOS: honor', sub_once(
    r'(size_t GetBufferSizeFromProperties\(log_id_t log_id\) \{\n)',
    r'\1    if (auto size = GetBufferSizePropertyOverride(log_id)) return *size;  // StarkOS: honor size props\n')),
    'logd: honor log size properties')

print('\n'.join(done))
