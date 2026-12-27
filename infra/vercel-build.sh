#!/usr/bin/env bash
# Builds the web application on Vercel, which does not provide Flutter.
set -euo pipefail

# Where Vercel expects the site. Its build may start in a subfolder of the
# repository, depending on the "Root Directory" of the project.
OUT=$1
cd "$(dirname "$0")/.."

VERSION=3.50.4
SDK="$HOME/flutter-$VERSION"

command -v unzip >/dev/null || dnf install -y unzip xz
[ -x "$SDK/bin/flutter" ] ||
  git clone --depth 1 --branch "$VERSION" https://github.com/flutter/flutter.git "$SDK"
export PATH="$SDK/bin:$PATH"
git config --global --add safe.directory "$SDK"

cd apps/mobile
flutter config --no-analytics >/dev/null
flutter pub get --enforce-lockfile
# The engine is served by the site itself: no request to a third party.
# API_BASE_URL stays empty until the API is hosted; sign-in is then shown as off.
flutter build web --release --no-web-resources-cdn \
  --dart-define=API_BASE_URL="${API_BASE_URL:-}"

rm -rf "$OUT"
cp -r build/web "$OUT"
