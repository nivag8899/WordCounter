#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p build/previews
swiftc -D SNAPSHOTS -swift-version 5 -target "$(uname -m)-apple-macosx13.0" \
    Sources/{LiquidGlass,FrogSystem,MilkFrogView,PinyinEstimator,TextDeltaAnalyzer,StatsStore,ShareCardView,PopoverView}.swift \
    Scripts/render_previews.swift -o build/render
build/render build/previews
