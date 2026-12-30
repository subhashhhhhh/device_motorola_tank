#!/usr/bin/env python3
"""Every privileged permission a priv-app asks for must be in its privapp allowlist, or the phone does not boot.
Usage: check-privperms.py <framework core/res AndroidManifest.xml> <manifest>=<allowlist> ..."""
import sys, xml.etree.ElementTree as E
A = '{http://schemas.android.com/apk/res/android}'
prot = {e.get(A + 'name'): e.get(A + 'protectionLevel', 'normal') for e in E.parse(sys.argv[1]).iter('permission')}
bad = 0
for pair in sys.argv[2:]:
    m, w = pair.split('=')
    pkg = E.parse(m).getroot().get('package')
    asked = {e.get(A + 'name') for e in E.parse(m).iter('uses-permission')}
    listed = {p.get('name') for x in E.parse(w).iter('privapp-permissions') if x.get('package') == pkg for p in x.iter('permission')}
    need = {p for p in asked if 'privileged' in prot.get(p, '')}
    print(pkg, 'asks', len(asked), 'privileged', len(need), 'allowlisted', len(listed))
    for p in sorted(need - listed): print('  MISSING', p, prot[p]); bad += 1
    for p in sorted(listed - asked): print('  listed but not asked:', p)
    for p in sorted(asked - set(prot)): print('  not a platform permission:', p)
print('PRIVPERMS OK' if not bad else 'PRIVPERMS BAD'); sys.exit(bool(bad))
