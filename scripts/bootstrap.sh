#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo_root"
carthage bootstrap --no-build

build_framework() {
  # 显式选择 macOS scheme，避免 Carthage 在新 Xcode 中误选可运行于 Mac 的 iOS scheme。
  xcodebuild -project "$repo_root/Carthage/Checkouts/$1" -scheme "$2" \
    -configuration Release -sdk macosx -destination 'generic/platform=macOS' \
    -derivedDataPath "$repo_root/build/dependencies/$2" \
    -xcconfig "$repo_root/scripts/carthage.xcconfig" \
    CONFIGURATION_BUILD_DIR="$repo_root/Carthage/Build/Mac" \
    "FRAMEWORK_SEARCH_PATHS=\$(inherited) \"$repo_root/Carthage/Build/Mac\"" build
}

mkdir -p Carthage/Build/Mac
# OCHamcrest 是 OCMockito 的依赖，构建顺序必须保留。
build_framework OCHamcrest/Source/OCHamcrest.xcodeproj OCHamcrest
build_framework OCMockito/Source/OCMockito.xcodeproj OCMockito
build_framework expecta/Expecta.xcodeproj Expecta
build_framework specta/Specta/Specta.xcodeproj Specta
build_framework Sparkle/Sparkle.xcodeproj Sparkle
