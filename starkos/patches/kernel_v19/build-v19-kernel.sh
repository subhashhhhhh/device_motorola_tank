#!/bin/bash
# StarkOS v19 kernel: 5.10.269 GKI + KernelSU-Next v3.4.2 + GrapheneOS-style selinux_flags backport
# (CONFIG_STARKOS_PROC_FLAGS, Kconfig default y, so no defconfig change). Runs on the GCP build VM.
# Output: /work/kernel/out/android12-5.10-2026-10_r2-ksu-v19/dist/Image  (shipped KSU kernel untouched)
# Usage on VM: bash /work/build-v19-kernel.sh > /work/kernel-v19.log 2>&1; echo EXIT=$? >> /work/kernel-v19.log
# Patches come from /work/kernel_v19_patches (copy of device_motorola_tank/starkos/patches/kernel_v19).
set -uo pipefail
export TAG=android12-5.10-2026-10_r2 KSU=v3.4.2 STARK_LOCALVERSION=-starkos OUT_SUFFIX=-ksu-v19
export PATCH_DIR=${PATCH_DIR:-/work/kernel_v19_patches}
bash /work/build-gki.sh || exit $?
D=/work/kernel/out/$TAG$OUT_SUFFIX
grep -E "^CONFIG_STARKOS_PROC_FLAGS=y" $D/common/.config || { echo "FATAL: CONFIG_STARKOS_PROC_FLAGS not y"; exit 6; }
bash /work/check-abi.sh
