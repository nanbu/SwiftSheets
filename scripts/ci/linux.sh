#!/bin/bash
# Linux, on the oldest and newest supported Swift: the judge for the half of the library that is not Apple's.
# Foundation is a different implementation here, and DEFLATE comes from the system zlib rather than Apple's
# Compression framework. A green macOS run says nothing about either.
# image: swift:6.2-noble swift:6.4-noble
set -euo pipefail
swift --version

# zlib is what `Deflate` folds bytes with here, and a build needs its header. nm (binutils) reads the symbol tables,
# and the image carries no Python at all.
apt-get -qq update
apt-get -qq install -y --no-install-recommends zlib1g-dev binutils python3 >/dev/null

# The same checks as macos.sh, which explains each of them, on the other toolchain and linker.
swift build --build-tests
swift build --package-path Examples
python3 scripts/check-write-result-api.py
python3 scripts/check-preservation-api.py
python3 scripts/check-codec-api.py
python3 scripts/check-streaming-api.py
scripts/check-no-crypto.sh

# Nothing is excluded, the fuzz suite included, and nothing here is expected to crash (Appendix B.38). A trap in the
# fuzz suite leaves the mutant that trapped in .build/fuzz-mutants (FuzzTests.keeping), so the next one is diagnosed
# from the bytes and not from a backtrace alone.
SWIFTSHEETS_FUZZ_KEEP_DIR="$PWD/.build/fuzz-mutants" swift test --skip-build
