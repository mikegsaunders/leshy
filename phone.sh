#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/android"

export ANDROID_HOME=${ANDROID_HOME:-$HOME/Android/Sdk}
export PATH=$PATH:$ANDROID_HOME/platform-tools
if ! command -v java > /dev/null && [ -d "$HOME/Android/jdk" ]; then
  export JAVA_HOME=$HOME/Android/jdk
fi

[ -f local.properties ] || echo "sdk.dir=$ANDROID_HOME" > local.properties
./gradlew -q testDebugUnitTest assembleRelease
apk=app/build/outputs/apk/release/app-release.apk
if [ "$(adb get-state 2>/dev/null)" = device ]; then
  adb install -r "$apk"
else
  echo "no phone connected, but the app is ready: android/$apk"
fi
