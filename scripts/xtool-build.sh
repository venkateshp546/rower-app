#!/usr/bin/env bash
# Local IPA build on Ubuntu/WSL. Needs xtool, its iOS SDK and: rustup target add aarch64-apple-ios
set -euo pipefail
cd "$(dirname "$0")/.."
(cd core && IPHONEOS_DEPLOYMENT_TARGET=17.0 cargo build --release --target aarch64-apple-ios)
cd ios
xtool dev build --configuration release --ipa
echo "$PWD/xtool/RowerApp.ipa"
