#!/bin/bash
# Builds the game's Android libraries (addons/<plugin>/android) into addons/<plugin>/bin: phone notifications and Google Play.
# Needs JDK 17, the Android SDK (ANDROID_HOME) and network access to Google's and Maven's repositories.
# GRADLE=<gradle 8.7 or later, 8.x>; default: the wrapper of Godot's installed Android build template.
set -euo pipefail
cd "$(dirname "$0")/.."
GRADLE="${GRADLE:-$PWD/android/build/gradlew}"
for NAMES in local_notification:LocalNotification play_store:PlayStore; do
  P=addons/${NAMES%%:*}; N=${NAMES##*:}
  "$GRADLE" -p "$P/android" --no-daemon assembleRelease
  mkdir -p "$P/bin"
  cp "$P/android/build/outputs/aar/$N-release.aar" "$P/bin/$N.aar"
  ls -la "$P/bin"
done
