#!/usr/bin/env bash
# Builds the encryption library.
# Usage: build-crypto.sh host      (tests on this machine)
#        build-crypto.sh android   (arm64, into the app; needs ANDROID_HOME)
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root/packages/crypto"

case "${1:-host}" in
  host)
    cargo build --release --locked
    ;;
  android)
    rustup target add aarch64-linux-android
    ndk=$(ls -d "$ANDROID_HOME"/ndk/* | sort -V | tail -1)
    clang="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android24-clang"
    CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$clang" CC_aarch64_linux_android="$clang" \
      RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384" \
      cargo build --release --locked --target aarch64-linux-android
    out="$root/apps/mobile/android/app/src/main/jniLibs/arm64-v8a"
    mkdir -p "$out"
    cp target/aarch64-linux-android/release/libgudvib_crypto.so "$out/"
    ;;
  *)
    echo "usage: $0 host|android" >&2
    exit 2
    ;;
esac
