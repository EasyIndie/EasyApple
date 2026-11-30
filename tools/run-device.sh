#!/usr/bin/env bash
# tools/run-device.sh — 真机冒烟:自动发现 Xcode 自动签名 profile → 构建/签名 → devicectl 安装/启动/截图。
#
# 前置:
#   - 设备已配对、Developer Mode 已开；
#   - Xcode 对 Bundle ID 做过一次 Automatic Signing（生成 wildcard/development profile）；
#   - profile 里有目标设备 UDID。可用 --profile 显式指定，profile 不入库。
#
# 用法:
#   tools/run-device.sh --app OrzMusic --udid <UDID> --screenshot /tmp/real.png
#   tools/run-device.sh --app OrzMusic --udid <UDID> --profile ~/Library/MobileDevice/Provisioning\ Profiles/xxx.mobileprovision
#   tools/run-device.sh --app OrzMusic  # 自动挑一台 physical iPhone
#   tools/run-device.sh --app OrzMusic --udid <UDID> --launch-arg -OrzAutoPlayFormat --launch-arg mod
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

APP_NAME=""
UDID=""
PROFILE="${IOS_DEVICE_PROFILE:-}"
IDENTITY="${IOS_DEVICE_IDENTITY:-}"
CONFIG="debug"
SHOT=""
WAIT=8
LAUNCH_ARGS=()

while [ $# -gt 0 ]; do
  case "$1" in
    --app)        APP_NAME="$2"; shift 2 ;;
    --udid)       UDID="$2"; shift 2 ;;
    --profile)    PROFILE="$2"; shift 2 ;;
    --identity)   IDENTITY="$2"; shift 2 ;;
    --config)     CONFIG="$2"; shift 2 ;;
    --screenshot) SHOT="$2"; shift 2 ;;
    --wait)       WAIT="$2"; shift 2 ;;
    --launch-arg) LAUNCH_ARGS+=("$2"); shift 2 ;;
    *) die "未知参数: $1" ;;
  esac
done

[ -n "$APP_NAME" ] || APP_NAME="$(default_app)"
APP_DIR="$REPO_ROOT/apps/$APP_NAME"
[ -d "$APP_DIR" ] || die "找不到 app 目录: $APP_DIR"
BUNDLE_ID="$(bundle_id_for_app "$APP_NAME")"

# 1) 自动挑 physical iPhone（不指定 UDID 时）
if [ -z "$UDID" ]; then
  UDID="$(python3 - "$BUNDLE_ID" <<'PY'
import json, subprocess, sys, tempfile
path = tempfile.mktemp(suffix='.json')
subprocess.run(['xcrun','devicectl','list','devices','--json-output',path], check=True, capture_output=True)
data = json.load(open(path))
items = []
for d in data['result']['devices']:
    hw = d.get('hardwareProperties') or {}
    if hw.get('reality') != 'physical':
        continue
    cp = d.get('connectionProperties') or {}
    if cp.get('pairingState') != 'paired':
        continue
    items.append((hw.get('deviceType') == 'iPhone', hw.get('marketingName',''), hw.get('udid')))
items.sort(reverse=True)
print(items[0][2] if items else '')
PY
)"
  [ -n "$UDID" ] || die "没有已配对的 physical iPhone；用 --udid 指定"
fi
note "真机: $UDID"

# 2) 没给 profile 时，按 UDID + Bundle ID 找有效的 development profile
if [ -z "$PROFILE" ]; then
  PROFILE="$(python3 - "$UDID" "$BUNDLE_ID" <<'PY'
import glob, os, plistlib, subprocess, sys, time
udid, bundle_id = sys.argv[1], sys.argv[2]
best = None
for path in glob.glob(os.path.expanduser('~/Library/MobileDevice/Provisioning Profiles/*.mobileprovision')):
    try:
        data = plistlib.loads(subprocess.run(
            ['security','cms','-D','-i',path], check=True, capture_output=True
        ).stdout)
    except Exception:
        continue
    if data.get('ExpirationDate') and data['ExpirationDate'].timestamp() < time.time():
        continue
    devices = data.get('ProvisionedDevices') or []
    if udid not in devices:
        continue
    team = (data.get('TeamIdentifier') or [''])[0]
    app_id = (data.get('Entitlements') or {}).get('application-identifier','')
    if not team:
        continue
    if app_id not in (f'{team}.*', f'{team}.{bundle_id}'):
        continue
    score = (data.get('ExpirationDate') or 0, path)
    if best is None or score > best[0]:
        best = (score, path)
print(best[1] if best else '')
PY
)"
  [ -n "$PROFILE" ] || die "找不到包含 $UDID 且匹配 $BUNDLE_ID 的有效 profile；先用 Xcode Automatic Signing 生成"
fi
note "profile: $(basename "$PROFILE")"

# 3) 构建 + 签名（bundle.sh 只接受命令行 profile，不读取/保存凭据）
BUNDLE_ARGS=(--app "$APP_NAME" --platform iOSDevice --config "$CONFIG" --profile "$PROFILE")
[ -n "$IDENTITY" ] && BUNDLE_ARGS+=(--identity "$IDENTITY")
"$REPO_ROOT/tools/bundle.sh" "${BUNDLE_ARGS[@]}"

BUNDLE="$APP_DIR/.build/bundle/$APP_NAME.app"

# 4) 安装 / 启动
note "安装 $APP_NAME.app → $UDID"
xcrun devicectl device install app --device "$UDID" "$BUNDLE" >/dev/null

note "启动 $BUNDLE_ID"
if [ ${#LAUNCH_ARGS[@]} -gt 0 ]; then
  xcrun devicectl device process launch --terminate-existing --device "$UDID" "$BUNDLE_ID" -- "${LAUNCH_ARGS[@]}" \
    || warn "devicectl launch 未返回 PID（应用可能已启动；继续截图）"
else
  xcrun devicectl device process launch --terminate-existing --device "$UDID" "$BUNDLE_ID" \
    || warn "devicectl launch 未返回 PID（应用可能已启动；继续截图）"
fi

sleep "$WAIT"

if [ -n "$SHOT" ]; then
  mkdir -p "$(dirname "$SHOT")"
  xcrun devicectl device capture screenshot --device "$UDID" --destination "$SHOT" >/dev/null
  ok "截图: $SHOT"
fi

ok "真机冒烟完成: $APP_NAME @ $UDID"
