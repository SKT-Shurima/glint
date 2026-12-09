#!/bin/bash
# 构建同时包含 Apple 芯片与 Intel 架构的原生应用包。
# 两个架构使用同一最低系统版本，缓存和图标中间产物必须保存在项目之外。
set -euo pipefail

if [[ $# -ne 1 || "$1" != /* ]]; then
    printf '用法：%s /绝对路径/输出目录\n' "$0" >&2
    exit 2
fi

project_root="$(cd "$(dirname "$0")/.." && pwd -P)"
output_dir="$1"
build_root="${GLINT_BUILD_ROOT:-${TMPDIR:-/tmp}/glint-swift-build}"
case "$output_dir/" in "$project_root/"*) printf '输出目录必须位于项目之外。\n' >&2; exit 2 ;; esac
case "$build_root/" in "$project_root/"*) printf '构建缓存必须位于项目之外。\n' >&2; exit 2 ;; esac

mkdir -p "$output_dir" "$build_root"
sdk_path="$(xcrun --show-sdk-path)"
minimum_macos="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$project_root/Resources/Info.plist")"
architectures=(arm64 x86_64)
binaries=()

# 各架构的模块和对象分别保存，防止编译第二个架构时误用第一个架构的模块。
# 合并后的同一可执行文件由 macOS 自动选择匹配切片，不要求用户选择下载版本。
for architecture in "${architectures[@]}"; do
    architecture_root="$build_root/$architecture"
    target="$architecture-apple-macosx$minimum_macos"
    mkdir -p "$architecture_root"
    xcrun swiftc -O -parse-as-library -emit-module -emit-object -whole-module-optimization \
        -module-name GlintCore -sdk "$sdk_path" -target "$target" \
        "$project_root"/Sources/GlintCore/*.swift \
        -emit-module-path "$architecture_root/GlintCore.swiftmodule" -o "$architecture_root/GlintCore.o"
    xcrun swiftc -O -module-name Glint -sdk "$sdk_path" -target "$target" \
        -I "$architecture_root" "$project_root"/Sources/Glint/*.swift \
        "$architecture_root/GlintCore.o" -o "$architecture_root/Glint"
    binaries+=("$architecture_root/Glint")
done
lipo -create "${binaries[@]}" -output "$build_root/Glint"
lipo "$build_root/Glint" -verify_arch "${architectures[@]}"
application_path="$output_dir/Glint.app"
mkdir -p "$application_path/Contents/MacOS" "$application_path/Contents/Resources"
install -m 755 "$build_root/Glint" "$application_path/Contents/MacOS/Glint"
cp "$project_root/Resources/Info.plist" "$application_path/Contents/Info.plist"
mkdir -p "$application_path/Contents/Resources/Assets"
cp "$project_root/Sources/Glint/Assets/SpiralMark.png" "$application_path/Contents/Resources/Assets/SpiralMark.png"
xcrun swiftc -parse-as-library "$project_root/Sources/Glint/BrandAssets.swift" "$project_root/scripts/render-icon.swift" -o "$build_root/render-icon"
"$build_root/render-icon" "$build_root/Glint.iconset" "$project_root/Sources/Glint/Assets/SpiralMark.png" "$build_root/SpiralColor.png"
iconutil -c icns "$build_root/Glint.iconset" -o "$application_path/Contents/Resources/Glint.icns"
codesign --force --sign - "$application_path"
codesign --verify --strict "$application_path"
printf '已构建：%s（arm64 + x86_64，macOS %s 起）\n' "$application_path" "$minimum_macos"
