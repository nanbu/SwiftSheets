#!/bin/bash
# macOS: the suite again over the two alternative routes.
set -euo pipefail

# The other DEFLATE. macOS has both toolboxes, so the zlib route can be put under every round trip here — the Linux
# job would catch a break in it too, but this one fails for one reason only.
swift test -Xswiftc -DSWIFTSHEETS_ZLIB

# Foundation's XML parser instead of the byte scanner (spec Appendix B.39.6). The scanner is the default; the old path
# stays so that every reader is proven to give the same answer either way, and so that a scanner fault has a
# known-good route to compare against.
swift test -Xswiftc -DSWIFTSHEETS_FOUNDATION_XML
