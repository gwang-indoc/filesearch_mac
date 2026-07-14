#!/bin/bash
# 一键打包：Release 编译 → .app 组装 → 签名 → DMG
# 用法: ./scripts/build_dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="FileSearch"
VERSION="1.0.0"
DIST="dist"
APP="$DIST/$APP_NAME.app"

echo "==> 编译 Release（Apple Silicon + Intel 通用二进制）"
if swift build -c release --arch arm64 --arch x86_64 2>/dev/null; then
    BIN=".build/apple/Products/Release/$APP_NAME"
else
    echo "    通用二进制编译失败，回退到本机架构"
    swift build -c release
    BIN=".build/release/$APP_NAME"
fi

echo "==> 生成应用图标"
ICON_TMP="$(mktemp -d)"
ICONSET="$ICON_TMP/AppIcon.iconset"
swift scripts/make_icon.swift "$ICONSET"
mkdir -p Resources
iconutil -c icns "$ICONSET" -o "Resources/AppIcon.icns"
rm -rf "$ICON_TMP"

echo "==> 组装 $APP_NAME.app"
rm -rf "$DIST"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp "Resources/Info.plist" "$APP/Contents/Info.plist"
cp "Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "==> 代码签名（ad-hoc）"
codesign --force --sign - "$APP"

echo "==> 打包 DMG"
STAGING="$(mktemp -d)/$APP_NAME"
mkdir -p "$STAGING"
cp -R "$APP" "$STAGING/"
ln -s /Applications "$STAGING/Applications"
DMG="$DIST/$APP_NAME-$VERSION.dmg"
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGING" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$(dirname "$STAGING")"

echo ""
echo "完成 ✅"
echo "  应用: $APP"
echo "  安装包: $DMG"
