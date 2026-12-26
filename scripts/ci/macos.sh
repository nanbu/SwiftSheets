#!/bin/bash
# macOS: the checks of the test job in .github/workflows/ci.yml, which explains each of them.
# The two alternative routes are in macos-routes.sh.
set -euo pipefail
xcodebuild -version
swift --version
python3 scripts/build-spec-feature-matrix.py --check
python3 scripts/build-performance-page.py --check
python3 scripts/build-cookbook.py --check
python3 scripts/build-interoperability-page.py --check
python3 scripts/check-public-docs.py --self-test
python3 scripts/check-public-docs.py
python3 scripts/check-public-fixtures.py --self-test
python3 scripts/check-public-fixtures.py
python3 Tests/OpenpyxlParity/check.py --quiet
swift build --build-tests
swift build --package-path Benchmarks
swift build --package-path Examples
swift run --package-path Examples swiftsheets-examples all .build/cookbook
python3 scripts/check-write-result-api.py
python3 scripts/check-preservation-api.py
python3 scripts/check-codec-api.py
python3 scripts/check-streaming-api.py
scripts/check-no-crypto.sh
swift test --skip-build
