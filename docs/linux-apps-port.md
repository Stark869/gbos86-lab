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
| libzstd from the platform | zstd 1.5.7 built into the binary (NDK r27, static) |
| Soong build with AOSP's prebuilt androidx | Gradle build of the same sources (downloads Gradle, Kotlin, Compose from Google Maven / Maven Central) |
| Privileged app (`MOUNT_UNMOUNT_FILESYSTEMS`, hidden `VolumeInfo`) for USB drive hand-off | Phase 1 leaves drive hand-off out of the app; later through the root daemon (`sm unmount/mount`) |
| Installed in the image | `gbos/apps/gbos-linux.apk`, installed by `apps_install.sh` like the other bundled apps |

Rebrand: package `org.gbos86.linux`, label "gbOS Linux", daemon `gbos-linuxd`, socket `/dev/socket/gbos-linuxd`.
Credits and the Apache-2.0 licence stay with the copied files (`linux/NOTICE`).

## Phases

1. Daemon: vendor `containerd/` into `linux/containerd/`, client-package trust, rename; NDK build; host tests.
2. Terminal app: vendor into `linux/terminal-app/`, rebrand, drop the platform-only parts, Gradle build.
3. `hook.sh`: `LINUX_APPS` switch, rc service + socket + `/data/linux`, APK into `gbos/apps/`. QEMU boot test.
4. Lab update; on the laptop: install Debian, open a shell (network, home folder = Android storage).
5. PcWayland (GUI apps), same pattern.

Open questions for the laptop: container network on Google's netd (uids from 2,000,000,000), cgroup v2 layout,
`/dev/fuse` permissions (CapivaOS sets 0666 in ueventd).
