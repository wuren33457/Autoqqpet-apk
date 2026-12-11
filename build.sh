#!/usr/bin/env bash
# CI 构建：解源码 → 装 Android SDK(API 37，注意平台包名是 android-37.0/37.1/37.2) → assembleRelease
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

echo "== 装 API 37（平台包名带小版本号）=="
for p in "platforms;android-37.0" "platforms;android-37.1" "platforms;android-37.2"; do
  echo "  install $p"
  sdkmanager --install "$p" >/dev/null 2>&1 && echo "  ok $p" || echo "  skip $p"
done
# AGP 找的是 platforms/android-37：用最小可用的小版本做符号链接
if [ ! -d "$ANDROID_SDK_ROOT/platforms/android-37" ]; then
  for d in android-37.0 android-37.1 android-37.2; do
    if [ -d "$ANDROID_SDK_ROOT/platforms/$d" ]; then
      ln -s "$d" "$ANDROID_SDK_ROOT/platforms/android-37" && echo "  symlink android-37 -> $d" && break
    fi
  done
fi
ls "$ANDROID_SDK_ROOT/platforms" || true

for bt in "build-tools;37.0.0" "build-tools;36.0.0"; do
  sdkmanager --install "$bt" >/dev/null 2>&1 && echo "  build-tools ok: $bt" && break
done

echo "sdk.dir=$ANDROID_SDK_ROOT" > local.properties
echo "compileSdk 行：$(grep -n 'compileSdk' app/build.gradle | head -2)"
echo "compose-bom：$(grep -n 'compose-bom' app/build.gradle | head -2)"

echo "== Gradle =="
chmod +x gradlew
./gradlew --no-daemon assembleRelease

echo "== 收产物 =="
mkdir -p "$GITHUB_WORKSPACE/out"
cp app/build/outputs/apk/release/*.apk "$GITHUB_WORKSPACE/out/" 2>/dev/null || true
ls -l "$GITHUB_WORKSPACE/out" || true
sha256sum "$GITHUB_WORKSPACE"/out/*.apk 2>/dev/null || true