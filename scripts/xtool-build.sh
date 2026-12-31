#!/usr/bin/env bash
# Unsigned IPA on Linux/WSL with xtool. Needs `xtool sdk` installed (same setup as costco-tracker).
# Usage: bash scripts/xtool-build.sh
set -euo pipefail
cd "$(dirname "$0")/../ios"
xtool dev build --configuration release --ipa
echo "$PWD/xtool/RowerApp.ipa"
