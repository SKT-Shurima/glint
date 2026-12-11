#!/bin/bash
# 将已完成构建和签名校验的 Glint 制作为拖放安装 DMG，同时保留便携 ZIP。
# 安装镜像只包含应用和指向系统应用程序目录的入口，不写入本机偏好或扩展属性。
set -euo pipefail
if [[ $# -ne 2 || "$1" != /* || "$2" != /* ]]; then
    printf '用法：%s /绝对路径/Glint.app /绝对路径/发布目录\n' "$0" >&2
    exit 2
fi
project_root="$(cd "$(dirname "$0")/.." && pwd -P)"
application_path="$1"
output_dir="$2"
case "$output_dir/" in "$project_root/"*) printf '发布目录必须位于项目之外。\n' >&2; exit 2 ;; esac
test -d "$application_path"
codesign --verify --all-architectures --deep --strict "$application_path"
lipo "$application_path/Contents/MacOS/Glint" -verify_arch arm64 x86_64
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$application_path/Contents/Info.plist")"
mkdir -p "$output_dir"
staging="$(mktemp -d "${TMPDIR:-/tmp}/glint-installer.XXXXXX")"
trap 'rm -rf "$staging"' EXIT
ditto --norsrc --noextattr "$application_path" "$staging/Glint.app"
ln -s /Applications "$staging/Applications"
cp "$project_root/Resources/InstallerLayout.dsstore" "$staging/.DS_Store"
hdiutil create -quiet -format UDZO -fs HFS+ -volname Glint \
    -srcfolder "$staging" "$output_dir/Glint-$version-macOS15-universal.dmg"
ditto -c -k --norsrc --noextattr --keepParent "$staging/Glint.app" \
    "$output_dir/Glint-$version-macOS15-universal.zip"
printf '已生成 DMG 和 ZIP：%s\n' "$output_dir"
