#!/usr/bin/env bash
set -euo pipefail

# Shelf Life — Reproducible Android APK & AAB Build Script
# Uses Godot 4.6.3-stable + Gradle custom build template + GPGS v3.4.0 plugin.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

GODOT_BIN="${GODOT_BIN:-$HOME/.local/bin/godot}"
if [ ! -x "$GODOT_BIN" ]; then
  GODOT_BIN="$(command -v godot)"
fi

GODOT_VER="4.6.3.stable"
ANDROID_HOME="${ANDROID_HOME:-$HOME/tools/android-sdk}"
JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}"
export ANDROID_HOME JAVA_HOME
export PATH="$HOME/.local/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"

TEMPLATE_DIR="$HOME/.local/share/godot/export_templates/${GODOT_VER}"
OUT_DIR="$REPO_ROOT/build/android"
VERSION="${APP_VERSION:-1.0.0}"
BUILD_MODE="${1:-all}" # debug | release | aab | all

mkdir -p "$OUT_DIR"

echo "==> Installing Godot Android build template into android/build/..."
if [ ! -f "$TEMPLATE_DIR/android_source.zip" ]; then
  echo "ERROR: Missing $TEMPLATE_DIR/android_source.zip. Run tools/setup_env.sh first." >&2
  exit 1
fi
rm -rf "$REPO_ROOT/android/build"
mkdir -p "$REPO_ROOT/android/build"
unzip -qo "$TEMPLATE_DIR/android_source.zip" -d "$REPO_ROOT/android/build"
echo -n "$GODOT_VER" > "$REPO_ROOT/android/.build_version"
touch "$REPO_ROOT/android/.gdignore"
find "$REPO_ROOT/android/build/res" -name '*.import' -delete 2>/dev/null || true

# Ensure Google Play Games APP_ID resource exists so AAPT2 manifest linking succeeds
# even before Google Play Console IDs are configured.
GPGS_GAME_ID="${GPGS_GAME_ID:-000000000000}"
if [ -f "$REPO_ROOT/config/gpgs_config.json" ] && command -v jq >/dev/null 2>&1; then
  CFG_ID="$(jq -r '.game_id // "000000000000"' "$REPO_ROOT/config/gpgs_config.json")"
  if [ -n "$CFG_ID" ] && [ "$CFG_ID" != "null" ]; then
    GPGS_GAME_ID="$CFG_ID"
  fi
fi
mkdir -p "$REPO_ROOT/android/build/res/values"
cat > "$REPO_ROOT/android/build/res/values/strings.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string translatable="false" name="game_services_project_id">${GPGS_GAME_ID}</string>
</resources>
EOF
echo "==> Configured game_services_project_id=${GPGS_GAME_ID}"

# Ensure Godot editor settings match local SDK paths if not already present
if [ ! -f "$HOME/.config/godot/editor_settings-4.6.tres" ]; then
  mkdir -p "$HOME/.config/godot"
  cat > "$HOME/.config/godot/editor_settings-4.6.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "${JAVA_HOME}"
export/android/android_sdk_path = "${ANDROID_HOME}"
export/android/debug_keystore = "${HOME}/.android/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF
fi

echo "==> Running Godot headless import..."
"$GODOT_BIN" --headless --path "$REPO_ROOT" --import

if [ "$BUILD_MODE" = "debug" ] || [ "$BUILD_MODE" = "all" ]; then
  echo "==> Exporting debug APK..."
  "$GODOT_BIN" --headless --path "$REPO_ROOT" --export-debug "Android APK" "$OUT_DIR/ShelfLife-v${VERSION}-debug.apk"
fi

if [ "$BUILD_MODE" = "release" ] || [ "$BUILD_MODE" = "all" ]; then
  echo "==> Exporting release APK..."
  # Uses GODOT_ANDROID_KEYSTORE_RELEASE_* env vars if provided; otherwise exports unsigned release or debug-signed installable APK.
  if [ -n "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ] && [ -f "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH}" ]; then
    "$GODOT_BIN" --headless --path "$REPO_ROOT" --export-release "Android APK" "$OUT_DIR/ShelfLife-v${VERSION}.apk"
  else
    echo "==> No release keystore env set; signing installable release APK with debug keystore fallback for device sideloading."
    "$GODOT_BIN" --headless --path "$REPO_ROOT" --export-debug "Android APK" "$OUT_DIR/ShelfLife-v${VERSION}.apk"
  fi
fi

if [ "$BUILD_MODE" = "aab" ] || [ "$BUILD_MODE" = "all" ]; then
  echo "==> Exporting Android App Bundle (AAB)..."
  if [ -n "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ] && [ -f "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH}" ]; then
    "$GODOT_BIN" --headless --path "$REPO_ROOT" --export-release "Android AAB" "$OUT_DIR/ShelfLife-v${VERSION}.aab"
  else
    "$GODOT_BIN" --headless --path "$REPO_ROOT" --export-debug "Android AAB" "$OUT_DIR/ShelfLife-v${VERSION}.aab"
  fi
fi

echo "==> Build outputs:"
ls -lh "$OUT_DIR"
