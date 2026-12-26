#!/bin/bash
# WebAssembly: every product builds for WASI. The SDK serves only the Swift version it was made for, so
# raise the image, the URL and the checksum together, here and in .github/workflows/ci.yml.
# image: swift:6.3.3-noble
set -euo pipefail
swift --version
swift sdk install \
    https://download.swift.org/swift-6.3.3-release/wasm-sdk/swift-6.3.3-RELEASE/swift-6.3.3-RELEASE_wasm.artifactbundle.tar.gz \
    --checksum cabfa08b73bb8ac783927ecd15fa386e99d0c139c5f232445067bcf58379cae7
swift build --swift-sdk swift-6.3.3-RELEASE_wasm
