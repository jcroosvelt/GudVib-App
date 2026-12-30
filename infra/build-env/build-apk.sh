#!/usr/bin/env bash
# Builds the unsigned universal release APK (arm64, arm, x86_64) into apk/unsigned/.
# Needs Flutter 3.50.4 and an Android SDK (ANDROID_HOME).
# Usage: infra/build-env/build-apk.sh (API_BASE_URL and GOOGLE_SERVER_CLIENT_ID
# override the public values below).
set -euo pipefail
API_BASE_URL=${API_BASE_URL:-https://gud-vib-app.vercel.app}
GOOGLE_SERVER_CLIENT_ID=${GOOGLE_SERVER_CLIENT_ID:-342262148791-a4qhfssj1bujs5i7s689m2rs84o2se52.apps.googleusercontent.com}
root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root/apps/mobile"

"$root/infra/build-env/build-crypto.sh" android
flutter pub get --enforce-lockfile
# Debug symbols are kept out of the APK to make it lighter.
flutter build apk --release \
  --split-debug-info=build/symbols \
  --obfuscate \
  --dart-define=API_BASE_URL="$API_BASE_URL" \
  --dart-define=GOOGLE_SERVER_CLIENT_ID="$GOOGLE_SERVER_CLIENT_ID"

version=$(sed -n 's/^version: *\([0-9.]*\)+\([0-9]*\).*/\1-\2/p' pubspec.yaml)
apk=$(find build/app/outputs -name '*release*.apk' -newer pubspec.yaml | head -1)
mkdir -p "$root/apk/unsigned"
cp "$apk" "$root/apk/unsigned/gudvib-$version.apk"
echo "apk/unsigned/gudvib-$version.apk"
