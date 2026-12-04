#!/bin/sh
# Runs exactly what CI runs: build the package, run the tests.
# CI (ubuntu-latest and macos-latest) runs this script.
set -eu

cd "$(dirname "$0")/.."

swift build
swift test

# Quick performance benchmark: parse and write a small generated document.
# The full 10 MB run is recorded in docs/PERF.md.
swift run json5-bench 1
