#!/usr/bin/env bash
# CI 里跑的构建脚本：解源码 → 装 Android SDK → assembleRelease
set -euo pipefail
cd "$GITHUB_WORKSPACE"
echo "== 解包源码 =="
tar xzf slim.tgz
cd Autoqqpet-slim
echo "cwd=$(pwd)  files=$(find . -type f | wc -l)"

echo "== Android SDK =="
export ANDROID_SDK_ROOT="$HOME/android-sdk"
export ANDROID_HOME="$ANDROID_SDK_ROOT"
if [ ! -x "$ANDROID_SDK_ROOT/cmdline-tools/latest/bin/sdkmanager" ]; then
  mkdir -p "$ANDROID_SDK_ROOT"
  cd "$ANDROID_SDK_ROOT"
  curl -sSLo ct.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
  unzip -q ct.zip -d tmpct
  mkdir -p cmdline-tools
  if [ -d tmpct/cmdline-tools ]; then mv tmpct/cmdline-tools cmdline-tools/latest; else mv tmpct cmdline-tools/latest; fi
  cd "$GITHUB_WORKSPACE/Autoqqpet-slim"
fi
export PATH="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$PATH"
yes | sdkmanager --licenses >/dev/null 2>&1 || true
sdkmanager --install "platform-tools" >/dev/null
if ! sdkmanager --install "platforms;android-37" >/dev/null 2>&1; then
  echo "android-37 拿不到，回落 36"
  sed -i 's/compileSdk 37/compileSdk 36/' app/build.gradle
  sdkmanager --install "platforms;android-36" >/dev/null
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