#!/bin/bash
set -euo pipefail

# FrogAssetLoader resolves the standalone executable's resources from the project root.
cd "$(dirname "$0")/.."
test_dir="$(mktemp -d "${TMPDIR:-/tmp}/WordCounterTests.XXXXXXXX")"
trap 'rm -rf -- "$test_dir"' EXIT
export TMPDIR="$test_dir/"

swiftc -swift-version 5 -target "$(uname -m)-apple-macosx13.0" \
    -module-cache-path "$test_dir/ModuleCache" \
    Sources/FrogSystem.swift \
    Sources/MilkFrogView.swift \
    Sources/PinyinEstimator.swift \
    Sources/TextDeltaAnalyzer.swift \
    Sources/StatsStore.swift \
    Tests/run_tests.swift \
    -o "$test_dir/run_tests"

"$test_dir/run_tests"
