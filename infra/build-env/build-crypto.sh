#!/usr/bin/env bash
# Builds the encryption library.
# Usage: build-crypto.sh host      (tests on this machine)
#        build-crypto.sh android   (arm64, into the app; needs ANDROID_HOME)
#        build-crypto.sh web       (WebAssembly, into the app's web folder)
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
  web)
    version=0.2.131 # the wasm-bindgen version of Cargo.toml
    rustup target add wasm32-unknown-unknown
    if [ "$(wasm-bindgen --version 2>/dev/null)" != "wasm-bindgen $version" ]; then
      cargo install --locked wasm-bindgen-cli --version "$version"
    fi
    cargo build --release --locked --target wasm32-unknown-unknown
    wasm-bindgen --target web --no-typescript \
      --out-dir "$root/apps/mobile/web/crypto" \
      target/wasm32-unknown-unknown/release/gudvib_crypto.wasm
    ;;
  *)
    echo "usage: $0 host|android|web" >&2
    exit 2
    ;;
esac
