# StarkOS v19 kernel: grapheneos_flags (backport of GrapheneOS kernel_gs selinux flags)

Kernel: 5.10.269 GKI (android12-5.10-2026-10_r2) + KernelSU-Next v3.4.2 + 0001. CONFIG_STARKOS_PROC_FLAGS (Kconfig, default y, no defconfig change).
Build: build-v19-kernel.sh (uses build-gki.sh with PATCH_DIR hook). KMI: flags live in the SELinux cred blob (task_security_struct), no task_struct/cred change.

## Interface
- File: /proc/self/task/<tid>/attr/grapheneos_flags (same name as GrapheneOS 6.1/6.6 and gos/17 libselinux; the 2023 GOS code called it selinux_flags).
- Write: lowercase hex string WITH trailing NUL (size >= 2, str[size-1] == 0), e.g. "100\0". Read: hex string, no NUL, no newline.
- Only callable from SELinux domain zygote, zygote_next or webview_zygote (needs `process setcurrent` on self, already in policy). app_zygote is refused (EPERM). Must be written BEFORE selinux_android_setcon() into the app domain.
- Bits (SELinuxFlags.java in GOS frameworks): 0 DENY_EXECMEM, 1 DENY_EXECMOD, 2 DENY_EXECUTE_APPDOMAIN_TMPFS, 3 DENY_EXECUTE_APP_DATA_FILE, 4 DENY_EXECUTE_NO_TRANS_APP_DATA_FILE, 5 DENY_EXECUTE_ASHMEM_DEVICE, 6 DENY_EXECUTE_ASHMEM_LIBCUTILS_DEVICE, 7 DENY_EXECUTE_PRIVAPP_DATA_FILE, 8 DENY_PROCESS_PTRACE. Bits 9,10 accepted and ignored. Anything else: EINVAL.
- Flags are per cred, inherited by fork/clone/exec. Denials audit as type=1499 (AUDIT_SELINUX_TSEC_FLAG_DENIAL) "TSEC_FLAG_..: op denied, uid, pid, top_pid_with_same_uid".
- Ptrace: flagged task cannot ptrace_access_check (non-READ) or PTRACE_TRACEME (EPERM); crash_dump domain exempt.
- Policy load resolves types app_data_file appdomain_tmpfs ashmem_device ashmem_libcutils_device crash_dump privapp_data_file webview_zygote zygote zygote_next; a missing type just disables that check (never fails the load).
