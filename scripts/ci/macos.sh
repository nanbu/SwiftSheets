#!/bin/bash
# macOS: build and test. The suite over the two alternative routes is in macos-routes.sh.
set -euo pipefail

# Printed so a failing run says which toolchain it was, without anyone having to guess.
xcodebuild -version
swift --version

# docs/spec-feature-matrix.{html,yaml} are generated from scripts/spec-feature-matrix.json. Checking here means the
# promise "the table is regenerated, never hand-edited" is enforced rather than remembered. Standard library only.
python3 scripts/build-spec-feature-matrix.py --check
python3 scripts/build-performance-page.py --check
python3 scripts/build-cookbook.py --check
python3 scripts/build-interoperability-page.py --check
python3 scripts/check-public-docs.py --self-test
python3 scripts/check-public-docs.py
python3 scripts/check-public-fixtures.py --self-test
python3 scripts/check-public-fixtures.py
python3 Tests/OpenpyxlParity/check.py --quiet
# This job and macos-routes.sh run at the same time and share the Mac's one Numbers.app: the lock between them.
python3 Tests/NumbersParity/numbers_app.py --self-test

swift build --build-tests

# The measuring bench is a package of its own, so a narrowing of the public surface can leave it uncompilable
# without anything noticing — which is what happened between 0.20.0 and Appendix B.51.
swift build --package-path Benchmarks

# The cookbook's code is a package too (docs/cookbook.md is generated from it). Building it proves every recipe
# compiles against the public surface; running it proves each one still does what the page says.
swift build --package-path Examples
swift run --package-path Examples swiftsheets-examples all .build/cookbook

python3 scripts/check-write-result-api.py

# `package` is invisible to the tests, which live in the same package, so what an outside client can reach is proved
# from an outside client: a throwaway SwiftPM package that depends on this checkout, calls the public preservation
# API, and must fail to compile for every name that moved (spec B.46).
python3 scripts/check-preservation-api.py

# And the other boundary: an outside client names formats by Codec value, and reaches no codec itself.
python3 scripts/check-codec-api.py

# A row-by-row write answers with the save it made, and the parts that save is built from stay inside the package
# (spec Appendix B.51).
python3 scripts/check-streaming-api.py

# What the README promises about encryption code is read off symbol tables, not remembered: the plain products link no
# cipher, SheetDecrypt nothing that encrypts (spec Appendix B.39.9). A positive control keeps the check honest.
scripts/check-no-crypto.sh

# The suites that need LibreOffice, Numbers.app, or a Python with openpyxl / numbers-parser skip themselves when
# those are absent (`.enabled(if:)`), so a bare machine is enough.
swift test --skip-build
