#!/usr/bin/env bash
# Only for the disposable hosted runner. Never change a developer's SDK.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted && $(uname -sm) == 'Linux x86_64' ]]
: "${ANDROID_HOME:?}" "${RUNNER_TEMP:?}" "${GITHUB_ENV:?}" "${GITHUB_PATH:?}"

download() {
  curl --fail --location --silent --show-error --proto '=https' --retry 3 "$1" -o "$2"
  echo "$3  $2" | sha256sum --check -
}

export JAVA_HOME="$RUNNER_TEMP/jdk"
mkdir "$JAVA_HOME"
download 'https://github.com/adoptium/temurin21-binaries/releases/download/jdk-21.0.13.1%2B2/OpenJDK21U-jdk_x64_linux_hotspot_21.0.13.1_2.tar.gz' \
  "$RUNNER_TEMP/java.tar.gz" bb8a93f9ae6e7a693b2b721e85dbeff26ae1a77447985a8d7afcdd9c7cf6222e
tar -xzf "$RUNNER_TEMP/java.tar.gz" --strip-components=1 -C "$JAVA_HOME"
export PATH="$JAVA_HOME/bin:$RUNNER_TEMP/flutter/bin:$PATH"
java -version 2>&1 | grep -F '21.0.13.1+2'
echo "JAVA_HOME=$JAVA_HOME" >> "$GITHUB_ENV"
echo "$JAVA_HOME/bin" >> "$GITHUB_PATH"

download https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.50.0-stable.tar.xz \
  "$RUNNER_TEMP/flutter.tar.xz" 6ea2d806fd57269ae783e6788e2a81fc26eaad782f1e0d0ff38623bb765ff9f5
tar -xJf "$RUNNER_TEMP/flutter.tar.xz" -C "$RUNNER_TEMP"
echo "$RUNNER_TEMP/flutter/bin" >> "$GITHUB_PATH"
flutter --version --machine | jq -e '
  .frameworkVersion == "3.50.0" and .dartSdkVersion == "3.14.0" and
  .frameworkRevision == "ab2912035e160d9cad6306df307576da6128ebdb"'
flutter config --jdk-dir "$JAVA_HOME" --android-sdk "$ANDROID_HOME"

# sdkmanager bootstraps the exact packages on the hosted image.
sdk="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
"$sdk" --install 'cmdline-tools;24.0'
"$ANDROID_HOME/cmdline-tools/24.0/bin/sdkmanager" --install \
  'platforms;android-36' 'build-tools;36.0.0' 'ndk;28.2.13676358'
grep -Fx 'Pkg.Revision=24.0' "$ANDROID_HOME/cmdline-tools/24.0/source.properties"
grep -Fx 'AndroidVersion.ApiLevel=36' "$ANDROID_HOME/platforms/android-36/source.properties"
grep -Fx 'Pkg.Revision=2' "$ANDROID_HOME/platforms/android-36/source.properties"
grep -Fx 'Pkg.Revision=36.0.0' "$ANDROID_HOME/build-tools/36.0.0/source.properties"
grep -Ex 'Pkg.Revision *= *28\.2\.13676358' "$ANDROID_HOME/ndk/28.2.13676358/source.properties"

# Flutter supplies ignored wrapper scripts from its verified distribution.
wrapper=android/gradle/wrapper/gradle-wrapper.properties
grep -Fx 'distributionUrl=https\://services.gradle.org/distributions/gradle-9.5.0-all.zip' "$wrapper"
echo 'distributionSha256Sum=a3c4ba4aca8f0075688b9c5b18939fd28e8cb4357c227da5c1d9f38343791439' >> "$wrapper"
grep -F 'id("com.android.application") version "9.3.1"' android/settings.gradle.kts
grep -F 'id("org.jetbrains.kotlin.android") version "2.4.20"' android/settings.gradle.kts
