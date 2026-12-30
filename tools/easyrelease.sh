#!/usr/bin/env bash
# 按固定 tag 取一份 EasyRelease(发布/商店通用能力库)，输出检出目录。
#
# 用法:
#   tools/easyrelease.sh home          # 打印检出目录(不存在则浅克隆一次)
#   EASYRELEASE_TAG=apple-v0.10.0 tools/easyrelease.sh home
#   EASYRELEASE_DIR=/path/to/EasyRelease tools/easyrelease.sh home
set -u
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

EASYRELEASE_TAG="${EASYRELEASE_TAG:-apple-v0.10.0}"
EASYRELEASE_REPO_URL="${EASYRELEASE_REPO_URL:-https://github.com/EasyIndie/EasyRelease.git}"
EASYRELEASE_CACHE="$REPO_ROOT/.tmp/easyrelease"

easyrelease_home() {
  local dir
  if [ -n "${EASYRELEASE_DIR:-}" ]; then
    dir="$EASYRELEASE_DIR"
    [ -f "$dir/apple/scripts/main.sh" ] || { echo "!! EASYRELEASE_DIR 不像 EasyRelease 检出: $dir" >&2; return 1; }
    printf '%s' "$dir"
    return 0
  fi
  dir="$EASYRELEASE_CACHE/$EASYRELEASE_TAG"
  if [ -f "$dir/apple/scripts/main.sh" ]; then
    printf '%s' "$dir"
    return 0
  fi
  mkdir -p "$EASYRELEASE_CACHE"
  echo "==> 拉取 EasyRelease@$EASYRELEASE_TAG 到 $dir(只需一次)" >&2
  rm -rf "$dir"
  if ! run_timeout 180 git clone --quiet --depth 1 --branch "$EASYRELEASE_TAG" \
       "$EASYRELEASE_REPO_URL" "$dir" >&2; then
    echo "!! 拉取 EasyRelease 失败。离线时先克隆一份并设 EASYRELEASE_DIR=<路径>" >&2
    return 1
  fi
  printf '%s' "$dir"
}

case "${1:-home}" in
  home) easyrelease_home ;;
  *) echo "用法: tools/easyrelease.sh home" >&2; exit 2 ;;
esac
