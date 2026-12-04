#!/usr/bin/env bash
# 在 macOS 上把 ios/ 编译成未签名的 ipa，产物：out/SimpleAuth-unsigned.ipa
# 用法：bash build-ipa.sh
set -euo pipefail
cd "$(dirname "$0")"

PROJ="ios/SimpleAuth.xcodeproj"
APP="build/Build/Products/Release-iphoneos/SimpleAuth.app"

echo "==> Xcode 版本"
xcodebuild -version

echo "==> 编译 Release（不签名）"
xcodebuild \
  -project "$PROJ" \
  -scheme SimpleAuth \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

echo "==> 打包 ipa"
test -d "$APP" || { echo "找不到 $APP"; exit 1; }
rm -rf out && mkdir -p out/Payload
cp -R "$APP" out/Payload/
( cd out && zip -qry SimpleAuth-unsigned.ipa Payload )

echo "==> 完成：$(pwd)/out/SimpleAuth-unsigned.ipa"
unzip -l out/SimpleAuth-unsigned.ipa | tail -5
