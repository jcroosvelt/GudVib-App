#!/usr/bin/env bash
# Builds the encryption library.
# Usage: build-crypto.sh host      (tests on this machine)
#        build-crypto.sh android   (into the app; needs ANDROID_HOME)
#        build-crypto.sh web       (WebAssembly, into the app's web folder)
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root/packages/crypto"

case "${1:-host}" in
  host)
    cargo build --release --locked
    ;;
  android)
    ndk=$(ls -d "$ANDROID_HOME"/ndk/* | sort -V | tail -1)
    bin="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
    # Every processor of the universal APK: Rust target, Android ABI, compiler.
    for abi in "aarch64-linux-android arm64-v8a aarch64-linux-android24-clang" \
      "armv7-linux-androideabi armeabi-v7a armv7a-linux-androideabi24-clang" \
      "x86_64-linux-android x86_64 x86_64-linux-android24-clang"; do
      read -r target folder clang <<<"$abi"
      rustup target add "$target"
      upper=$(tr 'a-z-' 'A-Z_' <<<"$target")
      env "CARGO_TARGET_${upper}_LINKER=$bin/$clang" "CC_${target//-/_}=$bin/$clang" \
        RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384" \
        cargo build --release --locked --target "$target"
      out="$root/apps/mobile/android/app/src/main/jniLibs/$folder"
      mkdir -p "$out"
      cp "target/$target/release/libgudvib_crypto.so" "$out/"
    done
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
