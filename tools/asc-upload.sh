#!/usr/bin/env bash
# 校验并上传 .ipa / .pkg 到 App Store Connect（委托 EasyRelease apple-upload）。
# 凭据: APPLE_ASC_API_KEY_ID / APPLE_ASC_ISSUER_ID / APPLE_ASC_API_KEY / APPLE_ASC_API_KEY_P8_FILE(可选)
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
ART=""; PLATFORM="auto"; DRY_RUN=false; OUT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --artifact) ART="${2:?}"; shift 2 ;;
    --platform) PLATFORM="${2:?}"; shift 2 ;;
    --dry-run) DRY_RUN=true; shift ;;
    --output-dir) OUT="${2:?}"; shift 2 ;;
    -h|--help) sed -n '2,4p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "未知参数: $1" ;;
  esac
done
[ -n "$ART" ] || die "需要 --artifact <ipa|pkg>"
KEY="${APPLE_ASC_API_KEY:-}"
[ -n "$KEY" ] || { [ -n "${APPLE_ASC_API_KEY_P8_FILE:-}" ] && KEY="$(cat "$APPLE_ASC_API_KEY_P8_FILE")"; }
[ -n "$KEY" ] || die "需要 APPLE_ASC_API_KEY 或 APPLE_ASC_API_KEY_P8_FILE"
ER="$(bash "$(dirname "$0")/easyrelease.sh" home)"
EASYRELEASE_ARTIFACT="$ART" \
EASYRELEASE_PLATFORM="$PLATFORM" \
EASYRELEASE_ASC_KEY_ID="${APPLE_ASC_API_KEY_ID:-}" \
EASYRELEASE_ASC_ISSUER_ID="${APPLE_ASC_ISSUER_ID:-}" \
EASYRELEASE_ASC_KEY_P8="$KEY" \
EASYRELEASE_DRY_RUN="$DRY_RUN" \
EASYRELEASE_OUTPUT_DIR="${OUT:-$REPO_ROOT/easyrelease}" \
  bash "$ER/apple-upload/scripts/main.sh"
