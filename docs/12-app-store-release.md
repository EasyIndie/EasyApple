# App Store / Mac App Store 发布（复用 EasyRelease）

本仓库只保留 Apple 构建/打包/验收工具；签名导出、App Store Connect（ASC）和商店资料操作统一
走 [`EasyIndie/EasyRelease`](https://github.com/EasyIndie/EasyRelease) 的固定 tag。

`tools/easyrelease.sh` 会按 `EASYRELEASE_TAG`（默认 `apple-v0.10.0`）浅克隆到 `.tmp/easyrelease/`，
也可用 `EASYRELEASE_DIR` 指向本地检出。

## 常用封装

```bash
# 生成/同步 Mac App Store .pkg（需要 MAC_APP_STORE profile + App Sandbox entitlements）
tools/apple-mas-pkg.sh --app build/MyApp.app \
  --profile build/profiles/MyApp-macos-appstore.provisionprofile \
  --entitlements Config/MyApp-macOS.entitlements \
  --identity "Apple Distribution: Example (TEAMID)" \
  --installer-identity "3rd Party Mac Developer Installer: Example (TEAMID)"

# 同步 ASC 的 PREPARE_FOR_SUBMISSION 版本草稿版本号
APPLE_ASC_API_KEY_ID=... APPLE_ASC_ISSUER_ID=... APPLE_ASC_API_KEY="$(cat AuthKey.p8)" \
  tools/asc-sync-version.sh --bundle-id com.example.app --version 1.2.3

# 校验并上传 IPA / PKG
tools/asc-upload.sh --artifact dist/MyApp.ipa
```

## 直接使用 GitHub Actions

- iOS：`apple-ios-export` + `apple-upload`
- 商店 profile：`apple-profiles`
- Mac App Store app / pkg：`apple-mas-pkg`
- ASC 版本草稿：`asc-versions`
- 只读检查：`apple-store`、`store-readiness`

产品相关的 Bundle ID、profile 配置、entitlements、截图和文案仍留在业务仓库；
凭据从 secrets / 本机环境注入，不入库。
