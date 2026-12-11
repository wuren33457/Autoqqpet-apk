#!/usr/bin/env bash
# CI 构建：解源码 → 装 Android SDK(API 37，必要时试 canary 通道) → assembleRelease
set -euo pipefail
cd "$GITHUB_WORKSPACE"
echo "== 解包源码 =="
tar xzf slim.tgz
cd Autoqqpet-slim
echo "cwd=$(pwd) files=$(find . -type f | wc -l)"

export ANDROID_SDK_ROOT="$HOME/android-sdk"
export ANDROID_HOME="$ANDROID_SDK_ROOT"
if [ ! -x "$ANDROID_SDK_ROOT/cmdline-tools/latest/bin/sdkmanager" ]; then
  mkdir -p "$ANDROID_SDK_ROOT"; cd "$ANDROID_SDK_ROOT"
  curl -sSLo ct.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
  unzip -q ct.zip -d tmpct; mkdir -p cmdline-tools
  if [ -d tmpct/cmdline-tools ]; then mv tmpct/cmdline-tools cmdline-tools/latest; else mv tmpct cmdline-tools/latest; fi
  cd "$GITHUB_WORKSPACE/Autoqqpet-slim"
fi
export PATH="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$PATH"
yes | sdkmanager --licenses >/dev/null 2>&1 || true
sdkmanager --install "platform-tools" >/dev/null 2>&1 || true

echo "== 找 API 37（stable → beta → dev → canary 依次试）=="
got37=0
for ch in "" "--channel=1" "--channel=2" "--channel=3"; do
  echo "  try: sdkmanager $ch platforms;android-37"
  if sdkmanager $ch --install "platforms;android-37" >/dev/null 2>&1; then
    if [ -d "$ANDROID_SDK_ROOT/platforms/android-37" ]; then got37=1; break; fi
  fi
done
if [ "$got37" = "0" ]; then
  echo "37 拿不到，列出可用平台："
  sdkmanager --list 2>/dev/null | grep -E "platforms;android-3[5-9]" | head -10 || true
  echo "→ 回落到 36，并把 compose 钉到与 36 兼容的版本"
  sed -i 's/compileSdk 37/compileSdk 36/' app/build.gradle
  sdkmanager --install "platforms;android-36" >/dev/null
  # Compose 1.12.x 要求 compileSdk 37；钉回 1.11.x 才能在 36 上编译
  sed -i 's/compose-bom:2026\.[0-9.]*/compose-bom:2025.09.00/' app/build.gradle || true
  sed -i 's/compose-bom:2025\.[0-9.]*[0-9]/compose-bom:2025.09.00/' app/build.gradle || true
  grep -n "compose-bom" app/build.gradle || true
fi
sdkmanager --install "build-tools;36.0.0" >/dev/null 2>&1 || true
echo "sdk.dir=$ANDROID_SDK_ROOT" > local.properties

echo "== Gradle =="
chmod +x gradlew
./gradlew --no-daemon assembleRelease

echo "== 收产物 =="
mkdir -p "$GITHUB_WORKSPACE/out"
cp app/build/outputs/apk/release/*.apk "$GITHUB_WORKSPACE/out/" 2>/dev/null || true
ls -l "$GITHUB_WORKSPACE/out" || true
sha256sum "$GITHUB_WORKSPACE"/out/*.apk 2>/dev/null || true