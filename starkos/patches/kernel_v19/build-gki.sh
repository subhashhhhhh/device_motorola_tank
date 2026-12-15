#!/bin/bash
# StarkOS kernel step 1: rebuild the exact stock GKI kernel from source (no changes).
# Stock: 5.10.237-android12-9-00032-g50679896b9b2-ab15938402 = tag android12-5.10-2025-06_r7.
# Same KMI -> stock vendor modules load unchanged. Runs on the GCP build VM.
set -euo pipefail
TAG=${TAG:-android12-5.10-2025-06_r7}
W=/work/kernel
mkdir -p $W && cd $W
if [ ! -d .repo ]; then
  repo init -q -u https://android.googlesource.com/kernel/manifest -b common-android12-5.10 --depth=1
fi
repo sync -q -c -j16 --no-tags --optimized-fetch
cd common
git fetch -q --depth=1 https://android.googlesource.com/kernel/common refs/tags/$TAG:refs/tags/$TAG
git checkout -q -f $TAG
rm -f localversion-starkos
[ -n "${STARK_LOCALVERSION:-}" ] && echo "$STARK_LOCALVERSION" > localversion-starkos
echo "@@ common at $(git rev-parse --short=12 HEAD) $(grep -E '^SUBLEVEL' Makefile) localversion=${STARK_LOCALVERSION:-none}"
# KernelSU-Next built into the kernel (not a boot.img patch). KSU=<tag>, e.g. KSU=v3.4.2. Full clone on purpose:
# its Kbuild derives the version from `git rev-list --count`, and the manager rejects a wrong version.
rm -f drivers/kernelsu
if [ -n "${KSU:-}" ]; then
  [ -d $W/KernelSU-Next/.git ] || git clone -q https://github.com/KernelSU-Next/KernelSU-Next $W/KernelSU-Next
  git -C $W/KernelSU-Next fetch -q --tags origin
  git -C $W/KernelSU-Next checkout -q -f "$KSU"
  ln -s ../../KernelSU-Next/kernel drivers/kernelsu
  printf '\nobj-$(CONFIG_KSU) += kernelsu/\n' >> drivers/Makefile
  sed -i '/^endmenu/i source "drivers/kernelsu/Kconfig"' drivers/Kconfig
  echo "@@ KernelSU-Next $KSU at $(git -C $W/KernelSU-Next rev-parse --short=12 HEAD) count=$(git -C $W/KernelSU-Next rev-list --count HEAD)"
fi
# Optional: apply StarkOS kernel patches (git-format diffs) on top of the tag. PATCH_DIR=<dir with *.patch>
if [ -n "${PATCH_DIR:-}" ]; then
  for p in $PATCH_DIR/*.patch; do
    git -C $W/common apply "$p" || { echo "FATAL: patch $p failed"; exit 5; }
    echo "@@ applied $(basename $p)"
  done
fi
cd $W
grep -E CLANG_PREBUILT_BIN common/build.config.common
ls -d prebuilts-master/clang/host/linux-x86/clang-r416183b >/dev/null || { echo "FATAL: clang-r416183b missing"; exit 3; }
O=out/$TAG${OUT_SUFFIX:-}
rm -rf $O
BUILD_CONFIG=common/build.config.gki.aarch64 OUT_DIR=$O LTO=full SKIP_MRPROPER=0 \
  build/build.sh -j32 2>&1 | tail -40
D=$O/dist
grep -E "^CONFIG_KSU=|^CONFIG_KPROBES=" $O/common/.config || true
if [ -n "${KSU:-}" ]; then
  grep -q "^CONFIG_KSU=y" $O/common/.config || { echo "FATAL: CONFIG_KSU=y not in .config"; exit 4; }
  [ "$(grep -c ksu_ $D/System.map 2>/dev/null || grep -c ksu_ $O/common/System.map)" -gt 0 ] || { echo "FATAL: no ksu_ symbols in System.map"; exit 4; }
  echo "@@ KSU symbols: $(grep -c ksu_ $D/System.map 2>/dev/null || grep -c ksu_ $O/common/System.map)"
fi
ls -la $D/Image $D/Image.lz4 $D/vmlinux 2>&1
S=$(strings -n 20 $D/Image); grep -m1 -E '^5\.10\.[0-9]+' <<<"$S"   # no pipe into grep -m1 (pipefail SIGPIPE = exit 141)
echo KERNEL_OK
