#!/usr/bin/env bash
# 同步 App Store Connect PREPARE_FOR_SUBMISSION 版本草稿（委托 EasyRelease asc-versions）。
# 凭据环境变量: APPLE_ASC_API_KEY_ID / APPLE_ASC_ISSUER_ID / APPLE_ASC_API_KEY
# 用法: tools/asc-sync-version.sh --bundle-id com.example.app --version 1.2.3 [--platforms IOS,MAC_OS] [--create-missing] [--dry-run]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
BUNDLE_ID=""; VERSION=""; PLATFORMS="IOS,MAC_OS"; CREATE_MISSING=false; DRY_RUN=false; OUT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --bundle-id) BUNDLE_ID="${2:?}"; shift 2 ;;
    --version) VERSION="${2:?}"; shift 2 ;;
    --platforms) PLATFORMS="${2:?}"; shift 2 ;;
    --create-missing) CREATE_MISSING=true; shift ;;
    --dry-run) DRY_RUN=true; shift ;;
    --output-dir) OUT="${2:?}"; shift 2 ;;
    -h|--help) sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "未知参数: $1" ;;
  esac
done
[ -n "$BUNDLE_ID" ] && [ -n "$VERSION" ] || die "需要 --bundle-id 和 --version"
[ -n "${APPLE_ASC_API_KEY_ID:-}" ] && [ -n "${APPLE_ASC_ISSUER_ID:-}" ] && [ -n "${APPLE_ASC_API_KEY:-}" ] || die "需要 APPLE_ASC_API_KEY_ID / APPLE_ASC_ISSUER_ID / APPLE_ASC_API_KEY"
ER="$(bash "$(dirname "$0")/easyrelease.sh" home)"
EASYRELEASE_BUNDLE_ID="$BUNDLE_ID" \
EASYRELEASE_VERSION="$VERSION" \
EASYRELEASE_PLATFORMS="$PLATFORMS" \
EASYRELEASE_CREATE_MISSING="$CREATE_MISSING" \
EASYRELEASE_DRY_RUN="$DRY_RUN" \
EASYRELEASE_ASC_KEY_ID="$APPLE_ASC_API_KEY_ID" \
EASYRELEASE_ASC_ISSUER_ID="$APPLE_ASC_ISSUER_ID" \
EASYRELEASE_ASC_KEY_P8="$APPLE_ASC_API_KEY" \
EASYRELEASE_OUTPUT_DIR="${OUT:-$REPO_ROOT/easyrelease}" \
  bash "$ER/asc-versions/scripts/main.sh"
