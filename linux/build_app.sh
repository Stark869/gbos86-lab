#!/bin/sh
# Build the gbOS Linux terminal app (linux/terminal-app, CapivaOS's PcTerminal) into usb/apps/gbos-linux.apk, which
# apps_install.sh installs at boot. Gradle build, release, R8.
#
# Needs (nothing is downloaded by this script itself; Gradle fetches its plugins and libraries from Google Maven and
# Maven Central into $GRADLE_USER_HOME on the first build):
#   GRADLE (default build/capiva-deps/gradle-8.11.1/bin/gradle, from services.gradle.org, sha256 f397b287...)
#   ~/Android/Sdk with platforms/android-35 and build-tools/35.0.0, a JDK 17
#   signing key GBOS_LINUX_KEYSTORE (default ~/.config/gbos86/linux-app.p12, alias gbos-linux) and its password in
#   GBOS_LINUX_KEYSTORE_PASS or the file next to it (linux-app.pass). Never inside the repository. The same key must
#   sign every build, or the laptop refuses the update until the app is uninstalled.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
APP=$ROOT/linux/terminal-app
DEPS=${CAPIVA_DEPS:-$(cd "$ROOT/../../.." 2>/dev/null && pwd)/build/capiva-deps}
[ -d "$DEPS" ] || DEPS=$ROOT/build/capiva-deps
GRADLE=${GRADLE:-$DEPS/gradle-8.11.1/bin/gradle}
export GRADLE_USER_HOME=${GRADLE_USER_HOME:-$DEPS/gradle-home}
KS=${GBOS_LINUX_KEYSTORE:-$HOME/.config/gbos86/linux-app.p12}
case "$KS" in "$ROOT"/*) echo "the keystore must not be inside the repository" >&2; exit 1 ;; esac
[ -f "$KS" ] || { echo "no keystore $KS" >&2; exit 1; }
PASS=${GBOS_LINUX_KEYSTORE_PASS:-$(cat "${KS%.p12}.pass" 2>/dev/null || true)}
[ -n "$PASS" ] || { echo "no keystore password" >&2; exit 1; }
VERSION_CODE=${VERSION_CODE:-$(( $(git -C "$ROOT" rev-list --count HEAD -- linux/terminal-app) + 1 ))}
OUT=$ROOT/usb/apps/gbos-linux.apk

[ -f "$APP/local.properties" ] || printf 'sdk.dir=%s\n' "${ANDROID_HOME:-$HOME/Android/Sdk}" > "$APP/local.properties"
(cd "$APP" && "$GRADLE" --no-daemon -q assembleRelease \
  -PgbosKeystore="$KS" -PgbosKeystorePass="$PASS" -PgbosVersionCode="$VERSION_CODE" -PgbosVersionName="1.$VERSION_CODE")
cp "$APP/build/outputs/apk/release/gbos-linux-release.apk" "$OUT.part"
mv -f "$OUT.part" "$OUT"
echo "built $OUT ($(wc -c < "$OUT") bytes, version $VERSION_CODE)"
