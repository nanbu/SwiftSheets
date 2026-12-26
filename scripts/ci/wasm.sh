#!/bin/bash
# WebAssembly: every product builds for WASI, as the Swift Package Index builds it. The README names WebAssembly, so a
# change that stops it compiling has to fail somewhere (spec Appendix B.97) — SheetEncrypt once went ten days without
# compiling for WASI because nothing built it. Xcode's Swift has no WebAssembly backend, and a Wasm SDK serves only the
# Swift version it was made for, so this is the swift.org Linux image and the SDK of that same version; raise the image,
# the URL and the checksum together. Behaviour is not judged here: the suite does not run under a WASI runtime, and the
# test targets are not built (some start processes, which WASI lacks).
# image: swift:6.3.3-noble
set -euo pipefail
swift --version

# The checksum swift.org publishes beside the SDK; the install refuses a bundle that does not match it.
swift sdk install \
    https://download.swift.org/swift-6.3.3-release/wasm-sdk/swift-6.3.3-RELEASE/swift-6.3.3-RELEASE_wasm.artifactbundle.tar.gz \
    --checksum cabfa08b73bb8ac783927ecd15fa386e99d0c139c5f232445067bcf58379cae7
swift sdk list
swift build --swift-sdk swift-6.3.3-RELEASE_wasm
