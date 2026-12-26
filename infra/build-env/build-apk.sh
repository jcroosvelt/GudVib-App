#!/usr/bin/env bash
# Builds the unsigned arm64 release APK into apk/unsigned/.
# Needs Flutter 3.50.4 and an Android SDK (ANDROID_HOME).
# Usage: API_BASE_URL=https://api.example.com infra/build-env/build-apk.sh
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root/apps/mobile"

"$root/infra/build-env/build-crypto.sh" android
flutter pub get --enforce-lockfile
flutter build apk --release --target-platform android-arm64 \
  ${API_BASE_URL:+--dart-define=API_BASE_URL="$API_BASE_URL"}

version=$(sed -n 's/^version: *\([0-9.]*\)+\([0-9]*\).*/\1-\2/p' pubspec.yaml)
apk=$(find build/app/outputs -name '*release*.apk' -newer pubspec.yaml | head -1)
mkdir -p "$root/apk/unsigned"
cp "$apk" "$root/apk/unsigned/gudvib-$version.apk"
echo "apk/unsigned/gudvib-$version.apk"
