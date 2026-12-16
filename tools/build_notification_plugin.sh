#!/bin/bash
# Builds the LocalNotification Android library (addons/local_notification/android) into addons/local_notification/bin.
# Needs JDK 17, the Android SDK (ANDROID_HOME) and network access to Google's and Maven's repositories.
# GRADLE=<gradle 8.x launcher>; default: the wrapper of Godot's installed Android build template.
set -euo pipefail
cd "$(dirname "$0")/.."
GRADLE="${GRADLE:-$PWD/android/build/gradlew}"
P=addons/local_notification
"$GRADLE" -p "$P/android" --no-daemon assembleRelease
mkdir -p "$P/bin"
cp "$P/android/build/outputs/aar/LocalNotification-release.aar" "$P/bin/LocalNotification.aar"
ls -la "$P/bin"
