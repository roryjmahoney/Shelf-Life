#!/usr/bin/env bash
set -euo pipefail

# Shelf Life — Reproducible Linux Cloud / Workstation Environment Setup
# Installs Godot 4.6.3-stable, export templates, Android SDK 36, and debug keystore.

GODOT_VERSION="4.6.3"
GODOT_TAG="4.6.3-stable"
TOOLS_DIR="${TOOLS_DIR:-$HOME/tools}"
ANDROID_HOME="${ANDROID_HOME:-$TOOLS_DIR/android-sdk}"
JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}"
CMDLINE_ZIP="commandlinetools-linux-11076708_latest.zip"
GPGS_TAG="v3.4.0"

echo "==> Setting up Shelf Life build environment..."
mkdir -p "$TOOLS_DIR/downloads" "$TOOLS_DIR/godot" "$HOME/.local/bin" \
         "$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable" \
         "$HOME/.config/godot" "$HOME/.android" "$ANDROID_HOME/cmdline-tools"

if command -v apt-get >/dev/null 2>&1; then
  sudo apt-get update -qq
  sudo apt-get install -y -qq openjdk-17-jdk python3-cairo python3-pil python3-numpy \
    python3-scipy imagemagick ffmpeg xvfb unzip zip jq curl
fi

# 1. Godot binary
if [ ! -x "$TOOLS_DIR/godot/Godot_v${GODOT_TAG}_linux.x86_64" ]; then
  echo "==> Downloading Godot ${GODOT_TAG}..."
  curl -fsSL -o "$TOOLS_DIR/downloads/godot-${GODOT_VERSION}.zip" \
    "https://github.com/godotengine/godot/releases/download/${GODOT_TAG}/Godot_v${GODOT_TAG}_linux.x86_64.zip"
  unzip -qo "$TOOLS_DIR/downloads/godot-${GODOT_VERSION}.zip" -d "$TOOLS_DIR/godot"
  chmod +x "$TOOLS_DIR/godot/Godot_v${GODOT_TAG}_linux.x86_64"
fi
ln -sf "$TOOLS_DIR/godot/Godot_v${GODOT_TAG}_linux.x86_64" "$HOME/.local/bin/godot"

# 2. Godot export templates
if [ ! -f "$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable/android_source.zip" ]; then
  echo "==> Downloading Godot ${GODOT_TAG} export templates..."
  curl -fsSL -o "$TOOLS_DIR/downloads/godot-${GODOT_VERSION}-templates.tpz" \
    "https://github.com/godotengine/godot/releases/download/${GODOT_TAG}/Godot_v${GODOT_TAG}_export_templates.tpz"
  TMP_TPL="$(mktemp -d)"
  unzip -qo "$TOOLS_DIR/downloads/godot-${GODOT_VERSION}-templates.tpz" -d "$TMP_TPL"
  mv "$TMP_TPL"/templates/* "$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable/"
  rm -rf "$TMP_TPL"
fi

# 3. Android SDK
if [ ! -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]; then
  echo "==> Downloading Android command-line tools..."
  curl -fsSL -o "$TOOLS_DIR/downloads/cmdline-tools.zip" \
    "https://dl.google.com/android/repository/${CMDLINE_ZIP}"
  unzip -qo "$TOOLS_DIR/downloads/cmdline-tools.zip" -d "$ANDROID_HOME/cmdline-tools"
  rm -rf "$ANDROID_HOME/cmdline-tools/latest"
  mv "$ANDROID_HOME/cmdline-tools/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
fi

export JAVA_HOME ANDROID_HOME
export PATH="$HOME/.local/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"

yes | sdkmanager --licenses >/dev/null || true
sdkmanager "platform-tools" "platforms;android-36" "platforms;android-35" "build-tools;36.1.0"

# 4. Debug keystore (local only, never committed)
if [ ! -f "$HOME/.android/debug.keystore" ]; then
  keytool -genkeypair -v -keystore "$HOME/.android/debug.keystore" \
    -storepass android -alias androiddebugkey -keypass android \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US"
fi

# 5. Godot editor settings for Android export
cat > "$HOME/.config/godot/editor_settings-4.6.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "${JAVA_HOME}"
export/android/android_sdk_path = "${ANDROID_HOME}"
export/android/debug_keystore = "${HOME}/.android/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF

# 6. GPGS plugin (if missing inside repo)
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [ ! -d "$REPO_ROOT/addons/GodotPlayGameServices" ]; then
  echo "==> Installing GodotPlayGameServices ${GPGS_TAG}..."
  curl -fsSL -o "$TOOLS_DIR/downloads/gpgs-${GPGS_TAG}.zip" \
    "https://github.com/godot-sdk-integrations/godot-play-game-services/releases/download/${GPGS_TAG}/addons.zip"
  unzip -qo "$TOOLS_DIR/downloads/gpgs-${GPGS_TAG}.zip" -d "$REPO_ROOT"
fi

echo "==> Setup complete!"
"$HOME/.local/bin/godot" --headless --version
