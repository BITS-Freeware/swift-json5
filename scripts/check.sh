#!/bin/sh
# Runs exactly what CI runs: build the package, run the tests.
# CI (ubuntu-latest and macos-latest) runs this script.
set -eu

cd "$(dirname "$0")/.."

swift build
swift test
