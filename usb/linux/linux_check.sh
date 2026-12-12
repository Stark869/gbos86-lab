#!/system/bin/sh
# gbOS Linux boot check (hook.sh's gbos_linux_check service, at boot_completed, root, shell domain).
# gbos-linuxd trusts the app installed as org.gbos86.linux by its package name (Google's platform key is not ours),
# so it is started only when that app is byte for byte the stick's gbos/apps/gbos-linux.apk: Android copies an
# installed APK unchanged, and refuses an update signed with another key, so an app of someone else under the
# name never matches. Waits for apps_install.sh first (it installs or updates the APK at the same moment).
# Writes logs/boot-N/linux.txt.
#   linux_check.sh [G] [BOOTN]
# Tests: tools/test_linux_check.sh (LX_ROOT = a fake / for packages.list and the socket, LX_WAIT = polls).

G=${1:-/postinstall/gbos}
N=${2:-0}
R=${LX_ROOT:-}
WAIT=${LX_WAIT:-120}
PKG=org.gbos86.linux
APK=$G/apps/gbos-linux.apk
LOG=$G/logs/boot-$N/linux.txt

say() { echo "$*" >> "$LOG" 2>/dev/null; }
hash_of() { sha256sum "$1" 2>/dev/null | cut -c1-64; }

mkdir -p "$G/logs/boot-$N" 2>/dev/null
say "linux_check: $(date 2>/dev/null) boot $N"

# apps_install.sh: wait until it has run (at most WAIT polls of 2 s).
i=0
state=$(getprop init.svc.gbos_apps_install)
while [ "$state" = running ] && [ "$i" -lt "$WAIT" ]; do
  sleep 2
  i=$((i + 1))
  state=$(getprop init.svc.gbos_apps_install)
done
say "apps install: ${state:-not run} (after $i polls)"

want=$(hash_of "$APK")
path=$(pm path "$PKG" 2>/dev/null | sed -n 's/^package://p' | head -n 1)
have=
[ -n "$path" ] && have=$(hash_of "$path")
say "stick APK $want"
say "installed $PKG: ${path:-none} ${have:-}"

if [ "$state" = running ]; then
  say "gbos-linuxd NOT started: the apps install is still running after $i polls"
elif [ -z "$path" ]; then
  say "gbos-linuxd NOT started: $PKG is not installed (see apps-install.txt)"
elif [ -z "$want" ] || [ "$have" != "$want" ]; then
  say "gbos-linuxd NOT started: the installed $PKG differs from the stick's APK (another app under the name, or an install that failed)"
else
  setprop sys.gbos86.linux start
  say "gbos-linuxd start requested"
fi

sleep 5
say "--- state"
say "packages.list: $(grep "^$PKG " "$R/data/system/packages.list" 2>/dev/null | cut -d' ' -f1-2)"
say "init.svc.gbos_linuxd: $(getprop init.svc.gbos_linuxd)"
pid=$(pidof gbos-linuxd 2>/dev/null)
say "gbos-linuxd pid ${pid:-none}"
say "socket: $(ls -l "$R/dev/socket/gbos-linuxd" 2>&1)"
say "containers: $(ls "$R/data/linux" 2>&1 | tr '\n' ' ')"
say "--- kmsg (gbos-linuxd)"
dmesg 2>/dev/null | grep 'gbos-linuxd' | tail -n 40 >> "$LOG" 2>/dev/null
say "--- logcat (the app's crashes)"
logcat -d -b crash -b main -b system -v threadtime 2>/dev/null | grep -E "(AndroidRuntime|FATAL|Process .* has died|ANR in).*$PKG|gbos-linuxd" | grep -v 'avc: ' | tail -n 60 >> "$LOG" 2>/dev/null
exit 0
