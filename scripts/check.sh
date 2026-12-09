#!/bin/bash
# 在仅有 Command Line Tools 的机器上执行项目规则测试。
# 可选架构用于 Intel 本机或已有 Rosetta 的环境，不自动安装系统组件。
# 测试产物必须保存在项目之外，不修改用户菜单栏或应用偏好。
set -euo pipefail
if [[ $# -lt 1 || $# -gt 2 || "$1" != /* ]]; then
    printf '用法：%s /绝对路径/测试缓存目录 [arm64|x86_64]\n' "$0" >&2
    exit 2
fi
project_root="$(cd "$(dirname "$0")/.." && pwd -P)"
build_root="$1"
architecture="${2:-$(uname -m)}"
case "$architecture" in arm64|x86_64) ;; *) printf '不支持的测试架构：%s\n' "$architecture" >&2; exit 2 ;; esac
case "$build_root/" in "$project_root/"*) printf '测试缓存必须位于项目之外。\n' >&2; exit 2 ;; esac
mkdir -p "$build_root"
sdk_path="$(xcrun --show-sdk-path)"
minimum_macos="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$project_root/Resources/Info.plist")"
target="$architecture-apple-macosx$minimum_macos"
xcrun swiftc -enable-testing -parse-as-library -emit-module -emit-object -whole-module-optimization \
    -module-name GlintCore -sdk "$sdk_path" -target "$target" "$project_root"/Sources/GlintCore/*.swift \
    -emit-module-path "$build_root/GlintCore.swiftmodule" -o "$build_root/GlintCore.o"
xcrun swiftc -parse-as-library -I "$build_root" -sdk "$sdk_path" -target "$target" \
    "$project_root"/Tests/GlintCoreTests/*.swift "$build_root/GlintCore.o" -o "$build_root/GlintChecks"
"$build_root/GlintChecks"
