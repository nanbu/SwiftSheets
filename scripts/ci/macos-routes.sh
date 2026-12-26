#!/bin/bash
# macOS: the suite again over zlib, then over Foundation's XML parser (.github/workflows/ci.yml explains why).
set -euo pipefail
swift test -Xswiftc -DSWIFTSHEETS_ZLIB
swift test -Xswiftc -DSWIFTSHEETS_FOUNDATION_XML
