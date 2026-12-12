#!/bin/sh
# Shell unit test of gbOS Linux's wiring in usb/hook.sh (gbos_linux_select, between "# --- gbos linux" markers): when
# gbos-linuxd is queued, its gbos.rc block (socket, data folders, client packages, seclabel, no "$"), LINUX_APPS=0, and
# the file lists that put linux/ and the app on the stick. Prints LINUX_RC_TEST_PASS.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); U=$HERE/../usb
T=$(mktemp -d "${TMPDIR:-/tmp}/linuxrc.XXXXXX"); trap 'rm -rf "$T"' EXIT
n=0; fails=0
ok()  { n=$((n+1)); echo "ok   $1"; }
bad() { n=$((n+1)); fails=$((fails+1)); echo "FAIL $1"; }
sed -n '/^# --- gbos linux/,/^# --- end gbos linux ---/p' "$U/hook.sh" > "$T/f.sh"; [ -s "$T/f.sh" ] || { echo "FAIL: no gbos linux block"; exit 1; }
. "$T/f.sh"
log() { echo "$*" >> "$T/log"; }
G=$T/g; mkdir -p "$G/linux" "$G/apps"; printf '#!/bin/sh\n' > "$G/linux/gbos-linuxd"; chmod +x "$G/linux/gbos-linuxd"
echo "#" > "$G/linux/linux_check.sh"; echo apk > "$G/apps/gbos-linux.apk"; N=7

unset LINUX_APPS; : > "$T/log"; gbos_linux_select
printf '%s\n' "$GBOS_LINUX_RC" > "$T/rc"
grep -q '^service gbos_linuxd /postinstall/gbos/linux/gbos-linuxd --client-package org.gbos86.linux --compositor-package org.gbos86.wayland$' "$T/rc" \
  && ok "no compositor APK: daemon trusts the terminal only" || bad "service line: $(grep '^service' "$T/rc")"
echo apk > "$G/apps/gbos-wayland.apk"; gbos_linux_select; printf '%s\n' "$GBOS_LINUX_RC" > "$T/rc2"
grep -q '^service gbos_linuxd /postinstall/gbos/linux/gbos-linuxd --client-package org.gbos86.linux --client-package org.gbos86.wayland --compositor-package org.gbos86.wayland$' "$T/rc2" \
  && ok "compositor APK on the stick: daemon trusts it too" || bad "service line with compositor: $(grep '^service gbos_linuxd' "$T/rc2")"
rm -f "$G/apps/gbos-wayland.apk"
grep -q '^    socket gbos-linuxd stream 0666 root system$' "$T/rc" && ok "init makes /dev/socket/gbos-linuxd (0666: the daemon checks the uid)" || bad "socket"
grep -q '^    seclabel u:r:shell:s0$' "$T/rc" && ok "explicit seclabel" || bad "seclabel"
grep -q '^    user root$' "$T/rc" && ok "daemon runs as root" || bad "user"
# The daemon trusts a package name, so it starts only once linux_check.sh found the stick's own APK installed under it.
sed -n '/^service gbos_linuxd /,/^[^ ]/p' "$T/rc" | grep -q '^    disabled$' && ! grep -q '^    class main$' "$T/rc" \
  && ok "daemon is disabled until the check starts it" || bad "daemon not gated"
grep -q '^on property:sys.gbos86.linux=start$' "$T/rc" && sed -n '/^on property:sys.gbos86.linux=start$/,/^[^ ]/p' "$T/rc" | grep -q '^    start gbos_linuxd$' \
  && ok "sys.gbos86.linux=start starts it" || bad "start trigger"
grep -q '^service gbos_linux_check /postinstall/busybox sh /postinstall/gbos/linux/linux_check.sh /postinstall/gbos [0-9]*$' "$T/rc" \
  && sed -n '/^service gbos_linux_check /,/^[^ ]/p' "$T/rc" | grep -q '^    seclabel u:r:shell:s0$' \
  && sed -n '/^service gbos_linux_check /,/^[^ ]/p' "$T/rc" | grep -q '^    oneshot$' \
  && ok "check service (busybox sh, shell seclabel, oneshot)" || bad "check service"
sed -n '/^on property:sys.boot_completed=1$/,/^[^ ]/p' "$T/rc" | grep -q '^    start gbos_linux_check$' && ok "check starts at boot_completed" || bad "check start"
grep -q '^    stdio_to_kmsg$' "$T/rc" && ok "daemon messages go to kmsg.log" || bad "stdio_to_kmsg"
grep -q '^    mkdir /data/linux 0711 root root$' "$T/rc" && grep -q '^    mkdir /data/misc/gbos-wayland 0711 root root$' "$T/rc" \
  && ok "post-fs-data makes /data/linux and /data/misc/gbos-wayland" || bad "data folders"
grep -q '\$' "$T/rc" && bad "a \$ in the rc block (init reads it as a property)" || ok "no \$ in the rc block"
grep -q 'gbos-linuxd queued' "$T/log" && ok "logged" || bad "log: $(cat "$T/log")"

LINUX_APPS=0; : > "$T/log"; gbos_linux_select
[ -z "$GBOS_LINUX_RC" ] && grep -q 'LINUX_APPS=0' "$T/log" && ok "LINUX_APPS=0: no service, logged" || bad "LINUX_APPS=0"
unset LINUX_APPS; rm "$G/apps/gbos-linux.apk"; : > "$T/log"; gbos_linux_select
[ -z "$GBOS_LINUX_RC" ] && grep -q 'missing' "$T/log" && ok "app missing: no service, logged" || bad "missing app"
echo apk > "$G/apps/gbos-linux.apk"; rm "$G/linux/gbos-linuxd"; : > "$T/log"; gbos_linux_select
[ -z "$GBOS_LINUX_RC" ] && grep -q 'missing' "$T/log" && ok "binary missing: no service, logged" || bad "missing binary"

grep -q 'gbos_linux_select' "$U/hook.sh" && [ "$(grep -c '^\$GBOS_LINUX_RC$' "$U/hook.sh")" = 1 ] && ok "hook.sh calls it and emits the block once" || bad "hook.sh wiring"
for f in "$U/install.sh" "$HERE/deploy_stick.sh" "$HERE/make_gbos86_image.sh" "$HERE/install_dualboot.sh"; do
  grep -E '^for d in .* linux( |;)' "$f" >/dev/null && ok "${f##*/} copies linux/" || bad "${f##*/} does not copy linux/"
done
[ -f "$U/linux/linux_check.sh" ] && ok "usb/linux/linux_check.sh is there" || bad "usb/linux/linux_check.sh"
[ -x "$U/linux/gbos-linuxd" ] && ok "usb/linux/gbos-linuxd is there, executable" || bad "usb/linux/gbos-linuxd"
[ -s "$U/apps/gbos-linux.apk" ] && ok "usb/apps/gbos-linux.apk is there" || bad "usb/apps/gbos-linux.apk"
[ -s "$U/apps/gbos-wayland.apk" ] && ok "usb/apps/gbos-wayland.apk is there" || bad "usb/apps/gbos-wayland.apk"
grep -q '^#LINUX_APPS=0' "$U/gbos.cfg" && ok "gbos.cfg documents LINUX_APPS" || bad "gbos.cfg"

[ "$fails" = 0 ] && echo "LINUX_RC_TEST_PASS ($n checks)" || { echo "LINUX_RC_TEST_FAIL ($fails of $n)"; exit 1; }
