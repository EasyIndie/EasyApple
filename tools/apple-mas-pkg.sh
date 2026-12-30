#!/usr/bin/env bash
# 生成 Mac App Store .pkg（委托 EasyRelease apple-mas-pkg）。
# 用法: tools/apple-mas-pkg.sh --app /path/App.app --profile /path/app.provisionprofile \
#         --entitlements /path/App.entitlements --identity "Apple Distribution: ..." \
#         --installer-identity "3rd Party Mac Developer Installer: ..." [--output out.pkg]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
APP=""; PROFILE=""; ENT=""; IDENTITY=""; INSTALLER=""; OUT=""; VERSION=""; PKG_ID=""; INSTALL_LOC="/Applications"; DRY_RUN=false
while [ $# -gt 0 ]; do
  case "$1" in
    --app) APP="${2:?}"; shift 2 ;;
    --profile) PROFILE="${2:?}"; shift 2 ;;
    --entitlements) ENT="${2:?}"; shift 2 ;;
    --identity) IDENTITY="${2:?}"; shift 2 ;;
    --installer-identity) INSTALLER="${2:?}"; shift 2 ;;
    --output) OUT="${2:?}"; shift 2 ;;
    --version) VERSION="${2:?}"; shift 2 ;;
    --pkg-id) PKG_ID="${2:?}"; shift 2 ;;
    --install-location) INSTALL_LOC="${2:?}"; shift 2 ;;
    --dry-run) DRY_RUN=true; shift ;;
    -h|--help) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "未知参数: $1" ;;
  esac
done
[ -n "$APP" ] && [ -n "$PROFILE" ] && [ -n "$IDENTITY" ] && [ -n "$INSTALLER" ] || die "需要 --app --profile --identity --installer-identity"
ER="$(bash "$(dirname "$0")/easyrelease.sh" home)"
EASYRELEASE_APP="$APP" \
EASYRELEASE_MAS_PROFILE="$PROFILE" \
EASYRELEASE_ENTITLEMENTS="$ENT" \
EASYRELEASE_IDENTITY="$IDENTITY" \
EASYRELEASE_INSTALLER_IDENTITY="$INSTALLER" \
EASYRELEASE_OUTPUT="$OUT" \
EASYRELEASE_VERSION="$VERSION" \
EASYRELEASE_PKG_ID="$PKG_ID" \
EASYRELEASE_INSTALL_LOCATION="$INSTALL_LOC" \
EASYRELEASE_DRY_RUN="$DRY_RUN" \
EASYRELEASE_OUTPUT_DIR="$REPO_ROOT/easyrelease" \
  bash "$ER/apple-mas-pkg/scripts/main.sh"
