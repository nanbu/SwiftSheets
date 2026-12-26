#!/bin/bash
# Linux: the checks of the linux job in .github/workflows/ci.yml, which explains each of them,
# on the oldest and newest supported Swift.
# image: swift:6.2-noble swift:6.4-noble
set -euo pipefail
swift --version
apt-get -qq update
apt-get -qq install -y --no-install-recommends zlib1g-dev binutils python3 >/dev/null
swift build --build-tests
swift build --package-path Examples
python3 scripts/check-write-result-api.py
python3 scripts/check-preservation-api.py
python3 scripts/check-codec-api.py
python3 scripts/check-streaming-api.py
scripts/check-no-crypto.sh
SWIFTSHEETS_FUZZ_KEEP_DIR="$PWD/.build/fuzz-mutants" swift test --skip-build
