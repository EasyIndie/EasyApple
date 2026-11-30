#!/usr/bin/env bash
# tools/ui-assert.sh — 文本级断言(截图 → OCR → 校验包含/不包含),可直接进 CI
#
# ⚠️ OCR 是「有损」识别:断言串要选**稳定、无歧义**的(如 `arm64`、`模拟器`),
#    别用 OCR 容易看错的(实测 `iPhone 18 Pro` 可能被识成 `1Phone 17`)。
#
# 用法:
#   tools/ui-assert.sh --contains "arm64" --contains "模拟器"
#   tools/ui-assert.sh --not-contains "Error"
#   tools/ui-assert.sh --app EnvDemo                         # 读 apps/EnvDemo/ui-assertions.txt
#   tools/ui-assert.sh --input /tmp/a.png --contains "..."   # 复用已有截图
#   tools/ui-assert.sh --device "iPhone 18 Pro" --contains "..."
#   tools/ui-assert.sh --udid <UDID> --contains "..."
#   tools/ui-assert.sh --appearance dark --contains "..."    # 深色模式断言
#   tools/ui-assert.sh --no-fix-status --contains "..."      # 不固定状态栏(默认固定)
# 退出码:0 全部通过;1 有断言失败
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

DEVICE_QUERY="${SIM_DEVICE:-}"
INPUT=""
APP=""
FIX_STATUS=1
APPEARANCE=""
CONTENT_SIZE=""
CONTAINS=()
NOT_CONTAINS=()

while [ $# -gt 0 ]; do
  case "$1" in
    --device) DEVICE_QUERY="$2"; shift 2 ;;
    --udid) DEVICE_QUERY="$2"; shift 2 ;;
    --input) INPUT="$2"; shift 2 ;;
    --app) APP="$2"; shift 2 ;;
    --appearance) APPEARANCE="$2"; shift 2 ;;
    --content-size) CONTENT_SIZE="$2"; shift 2 ;;
    --no-fix-status) FIX_STATUS=0; shift ;;
    --contains) CONTAINS+=("$2"); shift 2 ;;
    --not-contains) NOT_CONTAINS+=("$2"); shift 2 ;;
    *) die "未知参数: $1" ;;
  esac
done

case "$APPEARANCE" in ''|light|dark) ;; *) die "--appearance 只支持 light / dark" ;; esac

# --app <Name>:从 apps/<Name>/ui-assertions.txt 读断言
#   每行:+串=必须包含 / -串=必须不包含 / 裸串=包含 / # 与空行=注释
if [ -n "$APP" ]; then
  AF="$REPO_ROOT/apps/$APP/ui-assertions.txt"
  [ -f "$AF" ] || die "找不到断言文件: $AF"
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    case "$line" in ''|'#'*) continue ;; esac
    case "$line" in
      -*) NOT_CONTAINS+=("${line#-}") ;;
      +*) CONTAINS+=("${line#+}") ;;
      *)  CONTAINS+=("$line") ;;
    esac
  done < "$AF"
fi

if [ "$(( ${#CONTAINS[@]} + ${#NOT_CONTAINS[@]} ))" -eq 0 ]; then
  die "至少给一个 --contains / --not-contains,或用 --app <Name> 指定断言文件"
fi

if [ -z "$INPUT" ]; then
  UDID="$(simctl_resolve_device "$DEVICE_QUERY")"
  mkdir -p "$REPO_ROOT/.tmp"
  INPUT="$REPO_ROOT/.tmp/ui-assert-$(date +%Y%m%d-%H%M%S).png"
  trap ui_env_restore EXIT
  ui_env_lock "$UDID" "$FIX_STATUS" "$APPEARANCE" "$CONTENT_SIZE"
  run_timeout 60 xcrun simctl io "$UDID" screenshot "$INPUT" >/dev/null
  ui_env_restore
  trap - EXIT
  note "截图: $INPUT" >&2
fi
[ -f "$INPUT" ] || die "找不到图片: $INPUT"

BIN="$(ensure_uiscan)"
[ -x "$BIN" ] || die "uiscan 不可用(编译失败?)"
TEXT="$(run_timeout 180 "$BIN" "$INPUT")" || die "OCR 失败或超时: $INPUT"

FAILED=0
for needle in ${CONTAINS[@]+"${CONTAINS[@]}"}; do
  if printf '%s\n' "$TEXT" | grep -qF -- "$needle"; then
    ok "包含: $needle"
  else
    printf '\033[1;31m[FAIL]\033[0m 缺少: %s\n' "$needle" >&2
    FAILED=1
  fi
done
for needle in ${NOT_CONTAINS[@]+"${NOT_CONTAINS[@]}"}; do
  if printf '%s\n' "$TEXT" | grep -qF -- "$needle"; then
    printf '\033[1;31m[FAIL]\033[0m 不应出现: %s\n' "$needle" >&2
    FAILED=1
  else
    ok "不含: $needle"
  fi
done

if [ "$FAILED" -ne 0 ]; then
  printf '\n--- OCR 实际文本(%s)---\n' "$INPUT" >&2
  printf '%s\n' "$TEXT" >&2
  exit 1
fi
ok "文本断言通过(共 $(( ${#CONTAINS[@]} + ${#NOT_CONTAINS[@]} )) 项)"
