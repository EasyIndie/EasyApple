#!/usr/bin/env bash
# tools/bundle.sh — 原生打包:把 SwiftPM executable 拼成 .app(macOS / iOS 模拟器)
#
# 用法:
#   tools/bundle.sh                        # 打包默认应用(macOS,release)
#   tools/bundle.sh --platform iOSSimulator
#   tools/bundle.sh --config debug
#   tools/bundle.sh --app MyApp            # 指定应用(apps/ 下多个应用时必填)
#   tools/bundle.sh --platform iOSDevice --profile <path>   # 真机(需 devicectl 安装)
#
# 产物:apps/<App>/.build/bundle/<App>.app
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

PLATFORM="macOS"
CONFIG="release"
APP_NAME=""
DEVICE_PROFILE=""
DEVICE_IDENTITY=""

while [ $# -gt 0 ]; do
  case "$1" in
    --platform) PLATFORM="$2"; shift 2 ;;
    --config)   CONFIG="$2"; shift 2 ;;
    --app)      APP_NAME="$2"; shift 2 ;;
    --profile)  DEVICE_PROFILE="$2"; shift 2 ;;
    --identity) DEVICE_IDENTITY="$2"; shift 2 ;;
    *) die "未知参数: $1" ;;
  esac
done

# 未指定应用:仅有一个应用时自动用它,多个则报错要求 --app
[ -n "$APP_NAME" ] || APP_NAME="$(default_app)"

APP_DIR="$REPO_ROOT/apps/$APP_NAME"
[ -d "$APP_DIR" ] || die "找不到 app 目录: $APP_DIR"
cd "$APP_DIR"

BUNDLE_ID="$(bundle_id_for_app "$APP_NAME")"
VERSION="$(version_from_props)"
BUNDLE_VERSION="$(bundle_version_from_props)"

# 1) 构建 + 定位可执行文件
case "$PLATFORM" in
  macOS)
    note "构建 macOS($CONFIG)"
    xcrun swift build -c "$CONFIG"
    EXEC="$(xcrun swift build -c "$CONFIG" --show-bin-path)/$APP_NAME"
    ;;
  iOSSimulator|ios-simulator)
    SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"
    note "构建 iOS 模拟器($CONFIG,triple=arm64-apple-ios-simulator)"
    xcrun swift build -c "$CONFIG" --triple arm64-apple-ios-simulator --sdk "$SDK"
    EXEC="$(xcrun swift build -c "$CONFIG" --triple arm64-apple-ios-simulator --sdk "$SDK" --show-bin-path)/$APP_NAME"
    ;;
  iOSDevice|ios-device)
    SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
    note "构建 iOS 真机($CONFIG,triple=arm64-apple-ios)"
    xcrun swift build -c "$CONFIG" --triple arm64-apple-ios --sdk "$SDK"
    EXEC="$(xcrun swift build -c "$CONFIG" --triple arm64-apple-ios --sdk "$SDK" --show-bin-path)/$APP_NAME"
    ;;
  *) die "不支持的平台: $PLATFORM(支持 macOS / iOSSimulator / iOSDevice)" ;;
esac
[ -x "$EXEC" ] || die "找不到可执行文件: $EXEC"

# 2) 拼 .app
BUNDLE="$APP_DIR/.build/bundle/$APP_NAME.app"
rm -rf "$BUNDLE"

case "$PLATFORM" in
  macOS)
    mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"
    cp "$EXEC" "$BUNDLE/Contents/MacOS/$APP_NAME"
    INFO="$BUNDLE/Contents/Info.plist"
    ;;
  iOSSimulator|ios-simulator|iOSDevice|ios-device)
    mkdir -p "$BUNDLE"
    cp "$EXEC" "$BUNDLE/$APP_NAME"
    INFO="$BUNDLE/Info.plist"
    ;;
esac

# 3) 写 Info.plist
note "写 Info.plist(版本 $VERSION / CFBundleVersion $BUNDLE_VERSION)"
{
  cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key>
	<string>$BUNDLE_ID</string>
	<key>CFBundleName</key>
	<string>$APP_NAME</string>
	<key>CFBundleExecutable</key>
	<string>$APP_NAME</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>$VERSION</string>
	<key>CFBundleVersion</key>
	<string>$BUNDLE_VERSION</string>
EOF
  case "$PLATFORM" in
    macOS)
      cat <<EOF
	<key>LSMinimumSystemVersion</key>
	<string>14.0</string>
	<key>NSPrincipalClass</key>
	<string>NSApplication</string>
	<key>NSHighResolutionCapable</key>
	<true/>
EOF
      ;;
    iOSSimulator|ios-simulator|iOSDevice|ios-device)
      cat <<EOF
	<key>MinimumOSVersion</key>
	<string>26.0</string>
	<key>UIDeviceFamily</key>
	<array>
		<integer>1</integer>
		<integer>2</integer>
	</array>
	<key>UILaunchScreen</key>
	<dict/>
	<key>UIBackgroundModes</key>
	<array>
		<string>audio</string>
	</array>
EOF
      ;;
  esac
  cat <<EOF
	<key>NSAppTransportSecurity</key>
	<dict>
		<key>NSAllowsLocalNetworking</key>
		<true/>
	</dict>
</dict>
</plist>
EOF
} > "$INFO"

# 4) 校验 plist + 签名
plutil -lint "$INFO" >/dev/null || die "Info.plist 语法错误"

case "$PLATFORM" in
  iOSDevice|ios-device)
    [ -n "$DEVICE_PROFILE" ] && [ -f "$DEVICE_PROFILE" ] \
      || die "iOSDevice 需要 --profile <mobileprovision>（不要提交到仓库）"
    if [ -z "$DEVICE_IDENTITY" ]; then
      DEVICE_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
        | sed -n 's/^[[:space:]]*[0-9]*) [A-F0-9]* "\(Apple Development:.*\)"/\1/p' \
        | head -1)"
    fi
    [ -n "$DEVICE_IDENTITY" ] || die "找不到 Apple Development 签名身份"

    cp "$DEVICE_PROFILE" "$BUNDLE/embedded.mobileprovision"
    ENTITLEMENTS="$APP_DIR/.build/bundle/entitlements.plist"
    python3 - "$DEVICE_PROFILE" "$BUNDLE_ID" "$ENTITLEMENTS" <<'PY'
import plistlib
import subprocess
import sys

profile, bundle_id, output = sys.argv[1], sys.argv[2], sys.argv[3]
data = plistlib.loads(subprocess.run(
    ["security", "cms", "-D", "-i", profile],
    check=True, capture_output=True
).stdout)
team = data["TeamIdentifier"][0]
entitlements = dict(data.get("Entitlements") or {})
entitlements["application-identifier"] = f"{team}.{bundle_id}"
if "keychain-access-groups" in entitlements:
    entitlements["keychain-access-groups"] = [f"{team}.{bundle_id}"]
with open(output, "wb") as handle:
    plistlib.dump(entitlements, handle)
PY
    note "签名 iOS 真机（profile: $(basename "$DEVICE_PROFILE")）"
    codesign --force --sign "$DEVICE_IDENTITY" --entitlements "$ENTITLEMENTS" \
      --timestamp=none --generate-entitlement-der "$BUNDLE" >/dev/null 2>&1 \
      || die "codesign 失败（检查 profile / 证书 / bundle id）"
    codesign --verify --deep --strict "$BUNDLE" >/dev/null 2>&1 \
      || die "codesign 验证失败"
    ;;
  *)
    codesign --force --sign - "$BUNDLE" >/dev/null 2>&1 || die "codesign 失败"
    ;;
esac

ok "打包完成: $BUNDLE"
