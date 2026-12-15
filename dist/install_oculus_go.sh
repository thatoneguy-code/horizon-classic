#!/usr/bin/env bash
# Oculus Go Dot Launcher — installer (macOS / Linux)
#
# Usage:
#   ./install_oculus_go.sh
#   ./install_oculus_go.sh home
#   ./install_oculus_go.sh status
#   ./install_oculus_go.sh restore-home
#   ./install_oculus_go.sh install /path/to/oculusgodotlauncher.apk
#   REBOOT=1 ./install_oculus_go.sh home

set -euo pipefail

ACTION="${1:-install}"
APK_ARG="${2:-}"
PACKAGE="aaa.oculusgodotlauncher.app"
ACTIVITY="com.godot.game.GodotApp"
COMPONENT="${PACKAGE}/${ACTIVITY}"
APK_NAME="oculusgodotlauncher.apk"
DEFAULT_SLUG="jonathanhecl/OculusGo-dot-Launcher"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REBOOT="${REBOOT:-0}"

info() { printf '[INFO]  %s\n' "$*"; }
ok()   { printf '[OK]    %s\n' "$*"; }
warn() { printf '[WARN]  %s\n' "$*"; }
err()  { printf '[ERROR] %s\n' "$*" >&2; }

find_adb() {
  if command -v adb >/dev/null 2>&1; then
    command -v adb
    return
  fi
  for c in \
    "${ANDROID_HOME:-}/platform-tools/adb" \
    "${ANDROID_SDK_ROOT:-}/platform-tools/adb" \
    "$HOME/Library/Android/sdk/platform-tools/adb" \
    "$HOME/Android/Sdk/platform-tools/adb"
  do
    if [[ -n "$c" && -x "$c" ]]; then
      echo "$c"
      return
    fi
  done
  return 1
}

repo_slug() {
  local remote
  if remote="$(git -C "$SCRIPT_DIR/.." remote get-url origin 2>/dev/null)"; then
    if [[ "$remote" =~ github.com[:/](.+)/(.+)(\.git)?$ ]]; then
      echo "${BASH_REMATCH[1]}/${BASH_REMATCH[2]%.git}"
      return
    fi
  fi
  echo "$DEFAULT_SLUG"
}

resolve_apk() {
  if [[ -n "$APK_ARG" && -f "$APK_ARG" ]]; then
    echo "$(cd "$(dirname "$APK_ARG")" && pwd)/$(basename "$APK_ARG")"
    return
  fi
  local local_apk="$SCRIPT_DIR/$APK_NAME"
  if [[ -f "$local_apk" ]]; then
    echo "$local_apk"
    return
  fi
  local bin_apk="$SCRIPT_DIR/../bin/$APK_NAME"
  if [[ -f "$bin_apk" ]]; then
    echo "$(cd "$(dirname "$bin_apk")" && pwd)/$(basename "$bin_apk")"
    return
  fi

  local slug url
  slug="$(repo_slug)"
  url="${RELEASE_URL:-https://github.com/${slug}/releases/latest/download/${APK_NAME}}"

  info "Local APK not found. Downloading from Release:"
  echo "  $url"
  if command -v curl >/dev/null 2>&1; then
    curl -fL --progress-bar -o "$local_apk" "$url" || {
      err "Failed to download the APK."
      echo "Download it manually from the Releases page and place it in dist/"
      exit 1
    }
  elif command -v wget >/dev/null 2>&1; then
    wget -O "$local_apk" "$url" || {
      err "Failed to download the APK."
      exit 1
    }
  else
    err "Need curl or wget to download the APK."
    echo "Options:"
    echo "  1) Copy the APK into dist/ and run again"
    echo "  2) Install curl/wget"
    echo "  3) Run: ./install_oculus_go.sh install /path/to/apk"
    exit 1
  fi

  if [[ ! -f "$local_apk" ]] || [[ "$(wc -c < "$local_apk")" -lt 1000000 ]]; then
    err "Download does not look like a valid APK."
    exit 1
  fi
  ok "APK downloaded: $local_apk"
  echo "$local_apk"
}

assert_device() {
  local out
  out="$("$ADB" devices 2>&1)"
  echo "$out"
  if ! echo "$out" | grep -E $'\tdevice$' >/dev/null; then
    err "No Oculus Go found in 'device' state."
    echo ""
    echo "Checklist:"
    echo "  1) Enable Developer Mode in the Oculus mobile app"
    echo "  2) Connect USB and accept 'Allow USB debugging' on the headset"
    echo "  3) Run: adb devices   (must say 'device', not 'unauthorized')"
    exit 1
  fi
}

echo ""
echo "=== Oculus Go Dot Launcher — installer ==="
echo ""

case "$ACTION" in
  install|home|status|restore-home) ;;
  *)
    err "Unknown action: $ACTION"
    echo "Usage: $0 [install|home|status|restore-home] [apk_path]"
    exit 1
    ;;
esac

if ! ADB="$(find_adb)"; then
  err "Could not find 'adb' (Android Debug Bridge)."
  echo ""
  echo "Install it:"
  echo "  - Android SDK Platform-Tools"
  echo "    https://developer.android.com/tools/releases/platform-tools"
  echo "  - Or add platform-tools to your PATH"
  echo ""
  echo "Then open a new terminal and run this script again."
  exit 1
fi
ok "adb: $ADB"
assert_device

OCULUS_HOME_CANDIDATES=(
  "com.oculus.vrshell/com.oculus.vrshell.MainActivity"
  "com.oculus.vrshell.home/com.oculus.vrshell.home.MainActivity"
  "com.oculus.vrshell.home/com.unity3d.player.UnityPlayerActivity"
)

if [[ "$ACTION" == "status" ]]; then
  info "Device / HOME status"
  "$ADB" shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME || true
  "$ADB" shell pm path "$PACKAGE" || true
  exit 0
fi

if [[ "$ACTION" == "restore-home" ]]; then
  info "Restoring Oculus Home (VrShell stays enabled)..."
  "$ADB" shell pm enable com.oculus.vrshell >/dev/null 2>&1 || true
  "$ADB" shell pm enable com.oculus.vrshell.home >/dev/null 2>&1 || true
  ok_home=0
  for home in "${OCULUS_HOME_CANDIDATES[@]}"; do
    if "$ADB" shell cmd package set-home-activity "$home" >/dev/null 2>&1; then
      ok "HOME restored -> $home"
      ok_home=1
      break
    fi
  done
  if [[ "$ok_home" -eq 0 ]]; then
    warn "Could not set a known HOME component; reboot the headset."
  fi
  if [[ "$REBOOT" == "1" ]]; then
    info "Rebooting headset..."
    "$ADB" reboot
  fi
  exit 0
fi

APK="$(resolve_apk)"
SIZE_MB="$(du -h "$APK" | awk '{print $1}')"
info "Installing: $APK ($SIZE_MB)"
"$ADB" install -r "$APK"
ok "APK installed ($PACKAGE)"

"$ADB" shell pm grant "$PACKAGE" android.permission.READ_EXTERNAL_STORAGE >/dev/null 2>&1 || true
"$ADB" shell pm grant "$PACKAGE" android.permission.WRITE_EXTERNAL_STORAGE >/dev/null 2>&1 || true

if [[ "$ACTION" == "home" ]]; then
  info "Registering as HOME (VrShell is NOT disabled)..."
  if "$ADB" shell cmd package set-home-activity "$COMPONENT"; then
    ok "HOME -> $COMPONENT"
  else
    warn "set-home-activity failed (may vary by firmware)."
  fi
fi

info "Launching the launcher..."
"$ADB" shell monkey -p "$PACKAGE" -c android.intent.category.LAUNCHER 1 >/dev/null
ok "Done. Put on the headset."
echo ""
echo "Without controller: look at a button ~1s (highlight) + ~3s (bar) = click."
echo "Optional HOME mode: ./install_oculus_go.sh home"
echo ""

if [[ "$REBOOT" == "1" ]]; then
  info "Rebooting headset..."
  "$ADB" reboot
fi
