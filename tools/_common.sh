#!/usr/bin/env bash
# tools/_common.sh — 所有脚本共用的基座(被 source,不要直接执行)
#
# 约定:
#   - 平台固定 macOS(arm64),无跨平台分支
#   - 工具统一用 `xcrun swift` / `xcrun xcodebuild` / `xcrun simctl`(规避 swiftly PATH 坑)
#   - 输出函数:note / ok / skip / die

set -u

# 仓库根目录(本文件在 tools/ 下)
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Xcode 开发者目录(默认取 xcode-select;可用环境变量覆盖)
if [ -z "${DEVELOPER_DIR:-}" ]; then
  DEVELOPER_DIR="$(xcode-select -p 2>/dev/null || true)"
fi
export DEVELOPER_DIR

note() { printf '\033[1;34m[note]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ ok ]\033[0m %s\n' "$*"; }
skip() { printf '\033[1;33m[skip]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[die ]\033[0m %s\n' "$*" >&2; exit 1; }

# 可移植超时:优先 GNU timeout,其次 perl alarm,都没有就直接跑。
# 用途:CI 上 simctl / Vision OCR 偶发挂起,必须有上界,不能把 job 拖到 60 分钟超时。
run_timeout() {
  local secs="$1"; shift
  if command -v timeout >/dev/null 2>&1; then
    timeout "$secs" "$@"
  elif command -v perl >/dev/null 2>&1; then
    perl -e 'alarm shift; exec @ARGV' "$secs" "$@"
  else
    "$@"
  fi
}

# 从 version.properties 读版本(唯一来源)
version_from_props() {
  local v
  v="$(grep -E '^version=' "$REPO_ROOT/version.properties" 2>/dev/null | head -1 | cut -d= -f2 | tr -d '[:space:]')"
  [ -n "$v" ] || die "version.properties 里没有 version= 行"
  printf '%s' "$v"
}

# SemVer → CFBundleVersion(MAJOR*10000 + MINOR*100 + PATCH)
bundle_version_from_props() {
  local v major minor patch
  v="$(version_from_props)"
  major="$(printf '%s' "$v" | cut -d. -f1)"
  minor="$(printf '%s' "$v" | cut -d. -f2)"
  patch="$(printf '%s' "$v" | cut -d. -f3)"
  printf '%d' "$(( major*10000 + minor*100 + patch ))"
}

# 应用 Bundle ID。
#
# 默认按仓库约定 com.easyapple.<小写应用名>;真实产品需要固定包名时,
# 在 apps/<App>/bundle.properties 里写一行 bundle_id=... 覆盖(如某个固定 Bundle ID
# 使用上游预留的 com.jokerhub.orzmusic.apple)。
bundle_id_for_app() {
  local app="$1" file id
  file="$REPO_ROOT/apps/$app/bundle.properties"
  if [ -f "$file" ]; then
    id="$(sed -n 's/^[[:space:]]*bundle_id[[:space:]]*=[[:space:]]*//p' "$file" | head -1 | tr -d '[:space:]')"
    [ -n "$id" ] && { printf '%s' "$id"; return; }
  fi
  printf 'com.easyapple.%s' "$(printf '%s' "$app" | tr '[:upper:]' '[:lower:]')"
}

# 解析模拟器设备:支持 UDID / 精确名字 / 名字子串;空参数 = 自动挑一台。
#
# 自动挑的优先级:已启动的 iPhone > 名字叫 iPhone 18 Pro 的 > 最新 runtime 的 iPhone。
# 同名设备在多个 runtime 各有一份时,优先已启动的,其次较新 runtime ——
# 不再「取列表里第一个」(那个顺序不保证,且会把 iOS 26 的设备选进来,见 docs/08)。
# 只向 stdout 输出 UDID;选择结果走 stderr。
simctl_resolve_device() {
  local query="${1:-}"
  local udid
  udid="$(xcrun simctl list devices available --json 2>/dev/null | python3 -c '
import json, re, sys

q = sys.argv[1].strip()
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(1)

items = []
for runtime, devs in (data.get("devices") or {}).items():
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    ver = (int(m.group(1)), int(m.group(2))) if m else (0, 0)
    for d in devs:
        if not d.get("isAvailable", True):
            continue
        items.append((ver, d))

if not items:
    sys.exit(2)

if q:
    cands = [it for it in items
             if it[1].get("udid") == q or it[1].get("name") == q or q in it[1].get("name", "")]
    if not cands:
        sys.exit(3)
    def score(it):
        ver, d = it
        return (d.get("udid") == q or d.get("name") == q,
                d.get("state") == "Booted", ver)
else:
    iphones = [it for it in items if it[1].get("name", "").startswith("iPhone")]
    cands = iphones or items
    def score(it):
        ver, d = it
        return (d.get("state") == "Booted",
                d.get("name") == "iPhone 18 Pro", ver)

ver, d = max(cands, key=score)
print(d["udid"])
print("设备: %s (iOS %d.%d, %s)" % (d["name"], ver[0], ver[1], d.get("state", "?")),
      file=sys.stderr)
' "$query")" || {
    case $? in
      2) die "没有任何可用模拟器(先 xcrun simctl create 一台)" ;;
      3) die "找不到模拟器设备: $query(用 tools/sim.sh list 查看)" ;;
      *) die "解析模拟器列表失败(xcrun simctl list devices available --json)" ;;
    esac
  }
  [ -n "$udid" ] || die "解析模拟器设备失败: ${query:-自动选择}"
  printf '%s' "$udid"
}

# 兼容旧调用点(ui-dump / ui-assert)
simctl_udid() { simctl_resolve_device "${1:-}"; }

# 编译并缓存原生 OCR 工具 tools/uiscan.swift(源码更新时自动重编)。
# 只向 stdout 输出二进制路径;日志走 stderr(以便在 $(...) 里安全使用)。
ensure_uiscan() {
  local src="$REPO_ROOT/tools/uiscan.swift"
  local bin="$REPO_ROOT/.tmp/tools-cache/uiscan"
  if [ ! -x "$bin" ] || [ "$src" -nt "$bin" ]; then
    mkdir -p "$(dirname "$bin")"
    note "编译 uiscan(原生 OCR)…" >&2
    xcrun swiftc -O "$src" -o "$bin" >&2 || die "uiscan 编译失败"
  fi
  printf '%s' "$bin"
}

# ---- 截图确定性:固定状态栏/外观/字号,结束时恢复 ----
#
# 原因:状态栏时间、电量、信号会进入截图与 OCR 文本,导致断言漂移(如每次都不同的 `01:22`)。
# 用法:
#   trap ui_env_restore EXIT
#   ui_env_lock "$UDID" "$FIX_STATUS" "$APPEARANCE" "$CONTENT_SIZE"
#   … screenshot …
#   ui_env_restore            # 幂等;trap 再跑一次也无害
# 参数:FIX_STATUS=1 固定 09:41/满电/满格;APPEARANCE=light|dark;CONTENT_SIZE=动态字体档位。
# 设备没启动时自动跳过(不改任何状态)。
UI_LOCKED=0
UI_LOCK_UDID=""
UI_LOCK_STATUS_HAD_PRIOR=0
UI_LOCK_APPEARANCE=""
UI_LOCK_APPEARANCE_PREV=""
UI_LOCK_CONTENT_SIZE=""
UI_LOCK_CONTENT_SIZE_PREV=""

ui_env_lock() {
  local udid="${1:-}" fix_status="${2:-1}" appearance="${3:-}" content_size="${4:-}"
  [ -n "$udid" ] || return 0
  UI_LOCK_UDID="$udid"
  if ! xcrun simctl list devices | grep -F "$udid" | grep -q '(Booted)'; then
    note "设备未启动,跳过截图环境固定(先跑 tools/run-sim.sh 或 tools/sim.sh boot)" >&2
    return 0
  fi
  UI_LOCKED=1
  if [ "$fix_status" = 1 ]; then
    local prior
    prior="$(xcrun simctl status_bar "$udid" list 2>/dev/null || true)"
    # 头两行是 "Current Status Bar Overrides:" + 分隔线;之后还有内容说明原本就有覆盖
    if printf '%s\n' "$prior" | sed -n '3,$p' | grep -q .; then
      UI_LOCK_STATUS_HAD_PRIOR=1
    fi
    xcrun simctl status_bar "$udid" override \
      --time "09:41" --dataNetwork wifi --wifiBars 3 --cellularBars 4 \
      --batteryState charged --batteryLevel 100 >/dev/null
  fi
  if [ -n "$appearance" ]; then
    UI_LOCK_APPEARANCE="$appearance"
    UI_LOCK_APPEARANCE_PREV="$(xcrun simctl ui "$udid" appearance 2>/dev/null || true)"
    xcrun simctl ui "$udid" appearance "$appearance" >/dev/null
    # 外观切换后系统需要一拍才重绘;立刻截图会拿到上一套配色。
    sleep 2
  fi
  if [ -n "$content_size" ]; then
    UI_LOCK_CONTENT_SIZE="$content_size"
    UI_LOCK_CONTENT_SIZE_PREV="$(xcrun simctl ui "$udid" content_size 2>/dev/null || true)"
    xcrun simctl ui "$udid" content_size "$content_size" >/dev/null
    sleep 2
  fi
}

ui_env_restore() {
  [ "$UI_LOCKED" = 1 ] || return 0
  UI_LOCKED=0
  local udid="$UI_LOCK_UDID"
  if [ -n "$UI_LOCK_APPEARANCE" ]; then
    case "$UI_LOCK_APPEARANCE_PREV" in
      light|dark) xcrun simctl ui "$udid" appearance "$UI_LOCK_APPEARANCE_PREV" >/dev/null 2>&1 || true ;;
    esac
  fi
  if [ -n "$UI_LOCK_CONTENT_SIZE" ]; then
    case "$UI_LOCK_CONTENT_SIZE_PREV" in
      ''|unknown|unsupported) : ;;
      *) xcrun simctl ui "$udid" content_size "$UI_LOCK_CONTENT_SIZE_PREV" >/dev/null 2>&1 || true ;;
    esac
  fi
  if [ "$UI_LOCK_STATUS_HAD_PRIOR" = 0 ]; then
    xcrun simctl status_bar "$udid" clear >/dev/null 2>&1 || true
  else
    note "状态栏原本已有覆盖:本次改写了时间/信号/电量,需要时手动 \`xcrun simctl status_bar <udid> clear\`" >&2
  fi
}

# 判断 .app 是否为 ad-hoc(未真实)签名:是→返回 0,否→返回 1。
# 真实签名(Developer ID / App Store)会有 Team ID;ad-hoc 则为 Signature=adhoc / TeamIdentifier=not set。
is_adhoc_signed() {
  local app="$1" info
  [ -d "$app" ] || return 1
  info="$(codesign -dv --verbose=4 "$app" 2>&1 || true)"
  printf '%s' "$info" | grep -q 'Signature=adhoc' && return 0
  printf '%s' "$info" | grep -q 'TeamIdentifier=not set' && return 0
  return 1
}

# ---- 多应用(apps/<Name>/)支持 ----

# 列出 apps/ 下所有应用(含 Package.swift 的目录),按名称排序。
list_apps() {
  local d
  for d in "$REPO_ROOT"/apps/*/; do
    [ -f "$d/Package.swift" ] || continue
    basename "$d"
  done | sort
}

# 解析目标应用:传了参数 → 逐个校验后输出;没传 → 输出全部应用。
resolve_apps() {
  local name
  if [ "$#" -gt 0 ]; then
    for name in "$@"; do
      [ -f "$REPO_ROOT/apps/$name/Package.swift" ] || die "找不到应用: apps/$name"
      printf '%s\n' "$name"
    done
  else
    list_apps
  fi
}

# 单应用场景(bundle / run-sim)的默认值:仅一个应用时用它,多个则要求 --app 显式指定。
default_app() {
  local apps count
  apps="$(list_apps)"
  count="$(printf '%s\n' "$apps" | grep -c . || true)"
  [ "$count" -ge 1 ] || die "apps/ 下没有任何应用(先用 tools/new-app.sh <Name> 生成)"
  if [ "$count" -gt 1 ]; then
    die "apps/ 下有多个应用,请用 --app <Name> 指定。可选:$(printf ' %s' $apps)"
  fi
  printf '%s\n' "$apps" | head -1
}

# 该应用是否有 UI 断言配置(apps/<Name>/ui-assertions.txt)
has_ui_assertions() {
  [ -f "$REPO_ROOT/apps/${1:-}/ui-assertions.txt" ]
}
