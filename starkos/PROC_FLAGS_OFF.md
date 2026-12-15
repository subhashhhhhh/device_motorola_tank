# StarkOS v20: proc_flags_off escape hatch

Background: v19 sends per-process kernel `grapheneos_flags` (DENY_EXECMEM, DENY_EXECUTE_APPDOMAIN_TMPFS, ...)
to every app via `--gos-selinux-flags=HEX` (ProcessList.makeStartArgs -> zygote -> libselinux).

If a process ever breaks because of those flags, turn them off for all NEW processes:

    adb shell setprop persist.starkos.proc_flags_off 1   # survives reboot
    adb shell setprop sys.starkos.proc_flags_off 1       # until next reboot
    adb reboot                                           # or force-stop the app

Value `1` only. Anything else (unset, 0, empty) = flags are sent as usual. To undo: set it to 0.
Read by SELinuxFlags.isProcFlagsDisabled() (system_server, ProcessList.makeStartArgs and toZygoteArg).
Property context: `shell_prop` (private/property_contexts), so `adb shell` (no root needed) and root can set it;
system_server reads it through `get_prop(system_server, shell_prop)` (private/system_server.te).
Tradeoff: anyone with an authorized adb session can disable the exploit-protection flags.

Gate: `starkos/check-procflags.sh [out/target/product/tank | signed-target_files.zip]` (called by build.sh).
