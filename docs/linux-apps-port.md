# Linux apps on gbOS86: port of CapivaOS's containers (plan, 2026-12-12)

Goal: Linux distributions in containers with a terminal (phase 1), then Linux GUI apps as Android windows
(phase 2), from CapivaOS (mateusseiboth, Apache-2.0), rebranded "gbOS Linux". Google's own Linux Terminal (AVF VM)
stays in the image; this runs beside it.

## Sources

| Part | Upstream | Commit | What |
|---|---|---|---|
| Daemon | android_packages_apps_PcTerminal `containerd/` | a206240 (2026-12-12) | `pc-containerd`, root service in C (~9 k lines): rootfs install, namespaces, cgroups, ptys, backups (zstd) |
| Terminal app | android_packages_apps_PcTerminal `src/`, `core/`, `res/` | a206240 | Compose app (~6.8 k lines Kotlin): VT emulator, tabs, install/manage pages |
| Compositor | android_packages_apps_PcWayland | 0467925 (2026-12-10) | Wayland compositor app: Linux windows as Android windows (phase 2) |
| Reference | android_device_pc_x86_64 | 68bcb3c | rc, sepolicy, framework patches they carry |

Upstream host tests at a206240: 15 of 17 daemon test programs pass; `test_runtime` and `test_server` fail upstream
(environment-count checks), before any change here. Python tests pass.

## What differs on Google's image

| CapivaOS assumes | gbOS86 |
|---|---|
| App signed with the platform key, `sharedUserId android.uid.system` | Google's platform key is not ours: the app gets its own uid. The daemon trusts root, the system uid, and the uids of named client packages (`--client-package`, from `/data/system/packages.list`) |
| Daemon in `/system_ext/bin`, rc from the image, own sepolicy domain | Daemon in `gbos/linux/` on GBOSSYS, rc service added by `hook.sh` (`seclabel u:r:shell:s0`, SELinux is permissive) |
| Only platform-signed apps can be clients | A package name proves nothing, so `gbos_linuxd` is `disabled` until `linux/linux_check.sh` (boot_completed) finds the installed `org.gbos86.linux` byte for byte equal to the stick's APK; Android refuses an update signed with another key, so that holds until the app is uninstalled. This matters: `android_shell` gives the client an adb-level shell (uid shell, not root) |
| libzstd from the platform | zstd 1.5.7 built into the binary (NDK r27, static) |
| Soong build with AOSP's prebuilt androidx | Gradle build of the same sources (downloads Gradle, Kotlin, Compose from Google Maven / Maven Central) |
| Privileged app (`MOUNT_UNMOUNT_FILESYSTEMS`, hidden `VolumeInfo`) for USB drive hand-off | Phase 1 leaves drive hand-off out of the app; later through the root daemon (`sm unmount/mount`) |
| Installed in the image | `gbos/apps/gbos-linux.apk`, installed by `apps_install.sh` like the other bundled apps |

Rebrand (what a person or the system sees): package `org.gbos86.linux`, label "gbOS Linux", daemon `gbos-linuxd`,
socket `/dev/socket/gbos-linuxd`, `/data/misc/gbos-wayland`, permission `org.gbos86.linux.permission.RUN`. Kept as
upstream so later fixes merge: the Kotlin packages (`org.lineageos.pcterminal`), the protocol, and the paths inside a
container (`/run/pc-wayland`, which phase 2's compositor shares). Credits and the Apache-2.0 licence: `linux/NOTICE`.

## Building

| What | Command | Output | Checks |
|---|---|---|---|
| Daemon | `linux/build_daemon.sh [--test]` | `usb/linux/gbos-linuxd` (800 KB, reproducible) | host tests in `linux/containerd/tests` |
| App | `linux/build_app.sh` | `usb/apps/gbos-linux.apk` (2.3 MB) | `gradle testDebugUnitTest` in `linux/terminal-app` (132 core tests) |
| Wiring | `tools/test_linux_rc.sh`, `tools/test_linux_check.sh` | | |

Downloads (once, into `build/capiva-deps/`, not in git): zstd 1.5.7 source (2.4 MB, sha256 eb33e51f...), Gradle 8.11.1
(137 MB, sha256 f397b287...), and Gradle's plugins and libraries from Google Maven / Maven Central (`gradle-home/`).
The app's signing key is `~/.config/gbos86/linux-app.p12` (password in `linux-app.pass`), never in the repository; every
build must use it, or the laptop refuses the update until the app is uninstalled.

Left out in phase 1: handing a USB drive to a container (needs the hidden StorageManager API; `DiskHandoff.kt` is a stub).

## Phases

1. Daemon: vendor `containerd/` into `linux/containerd/`, client-package trust, rename; NDK build; host tests.
2. Terminal app: vendor into `linux/terminal-app/`, rebrand, drop the platform-only parts, Gradle build.
3. `hook.sh`: `LINUX_APPS` switch, rc service + socket + `/data/linux`, the boot check, APK into `gbos/apps/`. QEMU boot test.
4. Lab update; on the laptop: install Debian, open a shell (network, home folder = Android storage).
5. PcWayland (GUI apps), same pattern.

Phase 2 (PcWayland, 0467925) needs, beyond the phase 1 pattern: libwayland-server, libffi and libxkbcommon built with
the NDK (more source downloads); `vndk/hardware_buffer.h` / `AHardwareBuffer_getNativeHandle` and `cutils/native_handle.h`,
which an app's linker namespace does not offer (the dmabuf of a Linux window has to reach a SurfaceControl another
way); hidden Java APIs (`ScreenCaptureInternal`, `InputManager` internals) that only a platform app reaches. About 9.3 k
lines Kotlin and 3.4 k lines C. Plan it after phase 1 works on the laptop.

Open questions for the laptop: container network on Google's netd (uids from 2,000,000,000), cgroup v2 layout,
`/dev/fuse` permissions (CapivaOS sets 0666 in ueventd).
