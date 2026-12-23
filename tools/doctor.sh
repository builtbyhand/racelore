#!/usr/bin/env bash
set -u

OS_NAME="$(uname -s)"
echo "=== Racelore Build Doctor (${OS_NAME}) ==="

# 1. Godot
if command -v godot >/dev/null 2>&1; then
  echo "[OK] Godot: $(godot --version 2>&1 | head -n 1)"
else
  echo "[MISSING] Godot 4.7.2 not found in PATH"
  echo "  Fix: Install Godot 4.7.2 stable and ensure 'godot' is on PATH."
fi

# 2. Export templates
if [ "${OS_NAME}" = "Darwin" ]; then
  TPL_DIR="${HOME}/Library/Application Support/Godot/export_templates/4.7.2.stable"
else
  TPL_DIR="${HOME}/.local/share/godot/export_templates/4.7.2.stable"
fi
if [ -d "${TPL_DIR}" ] && [ -f "${TPL_DIR}/linux_release.x86_64" -o -f "${TPL_DIR}/android_debug.apk" -o -f "${TPL_DIR}/ios.zip" ]; then
  echo "[OK] Export templates: ${TPL_DIR}"
else
  echo "[MISSING] Godot 4.7.2 export templates at ${TPL_DIR}"
  echo "  Fix: Open Godot Editor -> Editor -> Manage Export Templates -> Download 4.7.2.stable"
fi

# 3. Java 17 (required for Android Gradle builds)
if command -v java >/dev/null 2>&1; then
  JVER="$(java -version 2>&1 | head -n 1)"
  if echo "${JVER}" | grep -qE '"17\.'; then
    echo "[OK] Java 17: ${JVER}"
  else
    echo "[WARN] Java found (${JVER}), but Android export requires Java 17"
    echo "  Fix (Ubuntu/Debian): sudo apt install openjdk-17-jdk"
  fi
else
  echo "[MISSING] Java 17 not found"
  echo "  Fix (Ubuntu/Debian): sudo apt install openjdk-17-jdk"
fi

# 4. Android SDK & adb
SDK_DIR="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-${HOME}/Android/Sdk}}"
if [ -d "${SDK_DIR}/platforms" ]; then
  echo "[OK] Android SDK: ${SDK_DIR}"
else
  echo "[MISSING] Android SDK not found (checked ANDROID_HOME, ANDROID_SDK_ROOT, ~/Android/Sdk)"
  echo "  Fix: Install Android Studio / cmdline-tools and sdkmanager 'platform-tools' 'platforms;android-34' 'build-tools;34.0.0'"
fi

if command -v adb >/dev/null 2>&1; then
  echo "[OK] adb: $(command -v adb)"
else
  echo "[MISSING] adb not found in PATH"
  echo "  Fix: Add \${ANDROID_HOME}/platform-tools to PATH (or sudo apt install adb)"
fi

# 5. Xcode (macOS only)
if [ "${OS_NAME}" = "Darwin" ]; then
  if command -v xcodebuild >/dev/null 2>&1; then
    echo "[OK] Xcode: $(xcodebuild -version | head -n 1)"
  else
    echo "[MISSING] Xcode / xcodebuild not found"
    echo "  Fix: Install Xcode from App Store and run: sudo xcode-select -s /Applications/Xcode.app"
  fi
else
  echo "[INFO] iOS builds skipped on ${OS_NAME} (Xcode on macOS required)"
fi
