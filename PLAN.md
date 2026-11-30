# EasyApple 执行计划

> **这份文件是「活文档」,随执行进度直接改。**
> 状态图例:`[ ]` 未做 · `[~]` 进行中 · `[x]` 已完成 · `[-]` 已砍掉。
>
> 开发机 = M1 Air(macOS 27.2 / Xcode 27.2 / arm64;2026-11-22 核验)。所有任务都在本机完成。

---

## 0. 背景与目标

做一个对标 [`EasyIndie/EasyAndroid`](https://github.com/EasyIndie/EasyAndroid) 的
**Apple 平台无 IDE 命令行开发实践库 + 通用应用孵化器**：
沉淀「只靠命令行构建/运行/验收 iOS + macOS 应用」的结论与脚本，并让应用在
`apps/<Name>` 创建、验收、交付到业务仓库。

### 0.1 硬前提(已定,不反复)

1. **构建只能在 macOS 上**,且必须装**完整 Xcode**(可从不打开 GUI)。
2. **目标工具链 = Xcode 27 系列的最新稳定版**(当前 27.2,排除 beta;本地与 CI 同版本)。见决策 D21。
3. **arm64-only。** macOS 27 / Xcode 27 已无 Intel 构建,Intel Mac 记 out-of-scope。见 D13。
4. **只用原生工具,不用第三方打包工具。** `.app` 由自写 `tools/bundle.sh` 拼装。见 D5。
5. **开发闭环仍是模拟器 + 零证书;正式发布走 EasyRelease(Developer ID + 公证)。** 见 D6 / D17。

---

## Phase 0 — 环境核实

> 规划期在 Windows 上推演的版本矩阵,已在 Air 上部分核实。

- [x] **P0.1** `sw_vers` → **macOS 27.2**(build `26B123`,2026-11-22 核验;历史:27.0.1 / `26A434`、27.0 / `26A428`)
- [x] **P0.2** 芯片 → **Apple Silicon M1**(arm64,`T8103`)
- [x] **P0.3** Homebrew → ✅ 已装(`/opt/homebrew/bin/brew`)
- [x] **P0.4** Command Line Tools → ✅ 已装(`/Library/Developer/CommandLineTools`);初次核验时为 active dev dir,2026-10-22 当前已切换到完整 Xcode
- [x] **P0.5** `xcodebuild -version` → ✅ **Xcode 27.2 / Build 27B52**(2026-11-22 核验;历史 27.0 / 27A266a);`xcode-select -p` 指向 `/Applications/Xcode.app/Contents/Developer`
- [x] **P0.6** `xcrun --sdk iphonesimulator --show-sdk-path` → ✅ `.../iPhoneSimulator27.2.sdk`(iOS SDK 在)
- [x] **P0.7** `xcrun simctl list runtimes` → ✅ 2026-11-22 核验为 **iOS 27.2**(`24B8117`);旧 runtime(iOS 26.4 / 27.0)已随 Xcode 升级清理
- [x] **P0.8** `swift --version` → ✅ **Swift 6.4.2**(已摘掉 swiftly 的 PATH 注入,`swift` 现解析到 `/usr/bin/swift` → Xcode 6.4.2)

> ✅ **swiftly 坑已修复**:`~/.zprofile` 里的 `. "/Users/joker/.swiftly/env.sh"` 已删除,新 shell 的 `swift` 解析到 `/usr/bin/swift`(Xcode Swift 6.4)。工具脚本里仍建议用 `xcrun swift` 更稳。

---

## Phase 1 — 工具链安装 + 原生打包原型

- [x] **P1.1** 用 `xcodes` 安装 **Xcode 27 系列**(起点 27.0 / 27A266a,现为 27.2 / 27B52;`xcodes` 2.1.0,仅用于装机)
- [x] **P1.2** `sudo xcodebuild -license accept` + `xcodes select 27.2`(✅ `xcode-select -p` 已指向 Xcode)
- [x] **P1.3** 下载 iOS 模拟器 runtime:✅ `xcodes runtimes install "iOS 27.2"`(iOS 27.2 / 24B8117 已装)
- [x] **P1.4** 写 `tools/doctor.sh`(环境自检)→ ✅ 由 C2 完成
- [x] **P1.5** 写 `tools/bootstrap.sh`(装 xcodes → Xcode 27.2 → iOS runtime)→ ✅ 由 C3 完成
- [x] **P1.6** 写 `tools/bundle.sh` 原型:拼 `App.app` + `codesign --force --sign -` + `simctl install/launch` → ✅ macOS 与 iOS 模拟器都验证通过
- [x] **P1.7** 实测 iOS 模拟器 bundle 的最小必需 Info.plist 键 → ✅ 已跑通(见下)

> 已确认(2026-09-26):`xcodes list` 显示 `27.0 (27A266a) [Apple Silicon]`(27.x 无 Intel 构建,印证 D13)。
> 2026-11-22 起本地锁 Xcode 27.2;小版本策略见 D21。
> ⚠️ 踩坑:`brew install xcodesorg/made/xcodes` 走源码构建(git clone SPM 依赖),在受管沙箱里 getcwd 报 `Operation not permitted`;改直下 release 二进制(`xcodes.zip` → `/opt/homebrew/bin/xcodes`)。
>
> ✅ **原生打包已验证(2026-09-26)**:macOS + iOS 模拟器均跑通(iOS app 在 iPhone 17 模拟器 launch 成功、进程稳定)。
> iOS 模拟器 bundle 最小 Info.plist 键:CFBundleIdentifier / CFBundleName / CFBundleExecutable / CFBundlePackageType(APPL)/ CFBundleShortVersionString / CFBundleVersion / MinimumOSVersion(17.0)/ UIDeviceFamily(1,2)/ UILaunchScreen(空 dict)。
> iOS 构建命令:`xcrun swift build -c release --triple arm64-apple-ios-simulator --sdk $(xcrun --sdk iphonesimulator --show-sdk-path)`;产物在 `.build/out/Products/Release-iphonesimulator/`。

---

## Phase A — 仓库骨架

- [x] **A1** `git init -b main` + `git remote add origin https://github.com/EasyIndie/EasyApple.git`(已落地)
- [x] **A2** 建目录:`apps/ tools/ .github/workflows/`(✅ 已建,`.gitkeep` 占位)
- [x] **A3** `.gitignore`(已预置 `.build/`、`*.xcodeproj`、`*.p12`、`*.mobileprovision`、`.tmp/` 等)
- [x] **A4** `LICENSE`(✅)+ `README.md`(✅)+ `CHANGELOG.md`(✅)
- [x] **A5** 写 `version.properties`(✅ 首版 `0.0.1`,契约注释含 `CFBundleShortVersionString`/`CFBundleVersion` 映射)

---

## Phase B — SwiftPM 示例工程(`apps/EnvDemo`)

- [x] **B1** `apps/EnvDemo/Package.swift`,`swift-tools-version: 6.0`
  - 两个 product:`EnvDemoCore`(library,不 import SwiftUI)+ `EnvDemo`(executable `@main`)
  - `platforms: [.macOS(.v14), .iOS(.v17)]`;`swiftLanguageModes: [.v5]`(规避严格并发摩擦)
- [x] **B2** 写 `EnvDemoCore`(环境探测:型号 / OS / 是否模拟器 / 架构 / 屏幕 / 内存 / 存储 / Metal GPU;产出 `EnvironmentReport` + `formatAsText()` + `formatBytes()`)
- [x] **B3** 写 `Tests/EnvDemoCoreTests`(3 个用例:formatBytes / formatAsText 字段 / 屏幕为零时省略)
- [x] **B4** 写 `EnvDemo` SwiftUI App(`EnvDemoApp.swift` + `ContentView.swift`)
  - 刻意保守:不用新 SwiftUI API、不用宏、不用 Observation
- [x] **B5** 手写 `apps/EnvDemo/Info.plist` → ✅ 由 `tools/bundle.sh` 生成(最小键见 [docs/04](docs/04-packaging-native.md))
- [x] **B6** 在 Air 上首跑:✅ `swift build`(11.79s)+ `swift test`(**3 通过 0 失败**)全绿

---

## Phase C — `tools/` 脚本

> 约定:所有脚本 source `tools/_common.sh`;平台固定 macOS,无需跨平台分支。

- [x] **C1** `tools/_common.sh`(REPO_ROOT / DEVELOPER_DIR / `die`·`note`·`ok`·`skip` / 版本读取)
- [x] **C2** `tools/doctor.sh` —— 环境自检(✅ 9 项全绿)
- [x] **C3** `tools/bootstrap.sh` —— 引导装 xcodes → Xcode 27 → iOS runtime(幂等;sudo/登录人工)
- [x] **C4** `tools/sync-version.sh` —— 版本输出 / `--check`(SemVer + 源码无版本字面量,D8)
- [x] **C5** `tools/build.sh` —— `swift build`(先 `sync-version --check`)
- [x] **C6** `tools/test.sh` —— `swift test`
- [x] **C7** `tools/bundle.sh` —— 原生打包(macOS + iOSSimulator,读 version.properties 填版本,ad-hoc 签名)
- [x] **C8** `tools/run-sim.sh` —— 打包并跑 iOS 模拟器(boot→install→launch→可选截图)
- [x] **C9** `tools/sim.sh` —— `simctl` 封装(list/runtimes/boot/install/launch/screenshot/download-runtime)
- [x] **C10** `tools/ui-dump.sh` —— 截图验收(文本树后置)
- [x] **C11** `tools/new-app.sh` —— 以 EnvDemo 为模板生成 apps/<Name>/(✅ 已验证改名无残留)
- [x] **C12** `tools/verify-all.sh` —— 总验收(✅ 6/6 通过:doctor/sync-version/build/test/run-sim/ui-dump)
- [x] **C13** `tools/release.sh` —— Conventional Commits → SemVer(改版本 + 打 tag)
- [x] **C14** `tools/README.md` —— 脚本索引
- [x] **C15** `tools/test-ios.sh` —— iOS 运行时单测(SwiftPM 聚合 scheme `<包名>-Package`,无需 `.xcodeproj`;✅ 实测 3 通过/0 失败)
- [x] **C16** 截图确定性 —— `ui-dump`/`ui-scan`/`ui-assert` 截图前固定状态栏(可选外观/字号)并恢复(✅ 实测)

---

## Phase D — CI(`.github/workflows/`)

- [x] **D1** `ci.yml`(✅ 已写:pin `macos-26`、选 Xcode 27、Conventional Commits 校验、doctor→sync-version→build→test→run-sim+截图→artifact)
- [x] **D2** `release.yml`(✅ 已写:tag 触发 → 校验 tag==version.properties → bundle → `gh release create`;2026-10-24 改为 matrix 调 EasyRelease 签名/公证 → zip + sha256 → Release,见 D17)
- [x] **D3** 开 Actions 验证首跑 → ✅ 成功。**发现**:`macos-26` 默认只有 Xcode 26.6;`xcode-27` 镜像含 27.0/27.1/27.2(+beta)。已改用 `xcode-27` + 优先选 27 系列稳定版;2026-11-22 起选择逻辑收进 `.github/actions/select-xcode`(默认 27.2,排除 beta),doctor/build/test/模拟器冒烟均绿。

---

## Phase E — 文档(`docs/`)

- [x] **E1** `01-headless-apple-build.md`(✅)
- [x] **E2** `02-swiftpm-project-conventions.md`(✅)
- [x] **E3** `03-simulator-cli.md`(✅)
- [x] **E4** `04-packaging-native.md`(✅)
- [x] **E5** `05-app-conventions.md`(✅)
- [x] **E6** `06-ui-acceptance.md`(✅)
- [x] **E7** `07-cross-platform-and-no-mac.md`(✅)
- [x] **E8** `08-gotchas.md`(✅)
- [x] **E9** `docs/research/` 保留作来源(01 平台规则 / 03 否定结论);已在 docs/README 标明分工
- [x] **E10** `docs/README.md` 索引更新(✅)

---

## Phase F — 静态自检与交付

- [x] **F1** `bash -n tools/*.sh` → ✅ 13 个脚本全通过
- [x] **F2** YAML 校验两个 workflow → ✅ 通过(ruby YAML)
- [x] **F3** 文档内部链接校验 → ✅ 全部存在(修掉执行期文档的 `../` 误用)
- [x] **F4** `git grep` 真实 IP / token / 私钥 → ✅ 零命中
- [x] **F5** 措辞检查 → ✅ research 标「未验证/已核实」,执行期文档用「实测」
- [x] **F6** `tools/verify-all.sh` 总验收 → ✅ 6/6 通过

---

## Phase G — 工程化收口(对齐 EasyAndroid 的结构化实践)

- [x] **G1** 模板独立:`template/`(最小 SwiftUI + Core 单测 + 断言),`new-app.sh` 改为从模板生成;
  EnvDemo 不再兼任模板(D18)
- [x] **G2** 模板冒烟:`tools/test-template.sh`(生成临时应用 → build → test → 清理),进 verify-all 与 CI
- [x] **G3** 仓库自检:`tools/repo-check.sh`(workflow/action/runs-on/链接/应用必备文件/决策索引/敏感信息),
  作为 `verify-all.sh` 第一步,CI 直接调用(D19)
- [x] **G4** 应用交付:`tools/handoff-app.sh`(预检 + 导出「应用 + 工具链」自包含仓库 + manifest/sha256)(D20)
- [x] **G5** 发版语义对齐:`release.sh` 支持 `--check-commits`,0.x 的 BREAKING 只升 MINOR;CI 复用同一脚本
- [x] **G6** Xcode 选择集中化:`.github/actions/select-xcode`(默认 27.2,排除 beta),所有 workflow 复用(D21)
- [x] **G7** 环境快照刷新:AGENTS / PLAN / README / docs/01 / docs/03 / docs/05 统一到 macOS 27.2 + Xcode 27.2
- [x] **G8** 模拟器设备解析:`simctl_resolve_device`(UDID / 名字 / 自动挑),`run-sim` / `ui-dump` / `ui-assert` / `sim` 统一
- [x] **G9** 文档:新增 [docs/10](docs/10-app-lifecycle-and-handoff.md)(模板 → 孵化 → 交付),
  踩坑补到 [docs/08](docs/08-gotchas.md) §18–21

---

## Phase H — OrzMusic Apple 客户端孵化(对齐上游 Android 客户端)

> **2026-11-30 已迁出**：`clients/apple` 已合并到 `OrzGeeker/OrzMusic`（PR #72 / `3a43c19`）。
> 下面的 H1–H10 保留为 EasyApple 孵化记录；当前口径见 [docs/11](docs/11-orzmusic-apple.md)。
> 上游:`OrzGeeker/OrzMusic` 的 `clients/android` + `Docs/api.md`。

- [x] **H1** 用 `tools/new-app.sh OrzMusic` 从模板生成;`bundle.properties` 固定
  `com.jokerhub.orzmusic.apple`(工具链新增 per-app Bundle ID 覆盖)
- [x] **H2** `OrzMusicCore` 对齐 Android `:core`:DTO / Transport / PlaybackQueue /
  PlaybackPolicy / DecoderManifest / FormatCatalog / UrlResolver / CacheKey
- [x] **H3** 单测对齐 Android 同批用例(queue 9 / policy 8 / URL 3 / 缓存 2 /
  DTO 解析 8 / 格式分组 4 + Native 3,共 37 例 + 手动 conformance),统一用 **Swift Testing**(D22)
- [x] **H4** App 层:`URLSessionTransport`(Retrofit 对应物)、`AVPlayerAudioPlayer`
  (ExoPlayer 对应物)、`RuntimeDecoderManifest`(运行时探测落点)
- [x] **H5** SwiftUI + Apple 最新设计原则:iOS/macOS 26、固定深色品牌外观(D24)、Liquid Glass;
  `NavigationSplitView` 侧栏 + 顶栏 + 六列表格 + 底部播放坞(宽屏)/单栏+两行格式导航+播放坞(窄屏);
  队列/设置 sheet、正在播放黑底品牌封面
- [x] **H6** 实测:`swift test` 37/37(Swift Testing;conformance 默认跳过);`test-ios` 37/37;iOS 模拟器启动;
  OCR 3/3(`Orz`/`Tracks`/`CHIP`);iPad 侧栏+六列表格、队列/设置 sheet、播放坞、正在播放渲染;
  AVPlayer 播 `directFile`(mp3);原生流式 MOD(raw 15,630B)与 sc68(raw 16,758B)实测;
  `MediaSessionController` 已接锁屏/线控
- [x] **H7** 接入 OrzAudioCore v1.4.0 apple-full(23 格式):`OrzMusicNative` C ABI 封装,
  流式 PCM(`AVAudioEngine` + `AVAudioSourceNode` + ring buffer),不再写整曲 WAV;
  `RuntimeDecoderManifest` 改用运行时探测;模拟器 12 次 seek/pause 压测通过;真机压测留下一阶段
- [x] **H8** 媒体控制:`MPNowPlayingInfoCenter` / `MPRemoteCommandCenter` 已接;
  剩余:艺术家页、专辑页、定位当前曲目、App 图标与商店物料
- [x] **H9** 跨端 conformance:已随客户端迁到 `clients/apple/scripts/conformance.sh`;
  22/22 fixture 通过(SID 容差、MO3 seek 预期差异),不进入常规 CI
- [x] **H10** 真机自动签名/安装:iPhone SE3(iOS 27.2)+ iPad Pro 12.9"(iPadOS 27.2.1);
  `run-device.sh` 自动挑 Xcode wildcard profile,原生 MOD 流式播放通过;锁屏/线控/CarPlay 人工点验

## Phase I — 通用应用孵化器收口

> 和 EasyAndroid 一样：`apps/` 只放孵化中的应用，`template/` 起骨架，
> `EnvDemo` 只做工具链自检，业务应用成熟后迁出。

- [x] **I1** README/AGENTS/PLAN 明确 EasyApple 是**通用 Apple 应用孵化器**
- [x] **I2** `handoff-app.sh` 增加 `--target <已有仓库> --prefix <目录> --check/--write`；
  只导入 tracked 应用源码，不复制 `tools/` / `template/`
- [x] **I3** `apps/` 只剩 `EnvDemo`；OrzMusic 已迁到
  `OrzGeeker/OrzMusic/clients/apple`
- [x] **I4** 通用文档与示例使用 `<App>` / `<BundleID>` 占位，应用专属细节跟应用/业务仓库走


---

## 附录 A — 明确不做的事(out of scope)

- ❌ 找「Linux/Windows 上跑 iOS 模拟器」的方案 —— 原理上不可行,见
  [03-simulator-cross-platform.md](docs/research/03-simulator-cross-platform.md)。
- ❌ 非 Apple 硬件上的 macOS VM 作团队基线 —— 违反 EULA。
- ❌ **支持 Intel Mac** —— Xcode 27 / macOS 27 已无 Intel 构建,arm64-only(D13)。
- ❌ **第三方打包工具**(swift-bundler / XcodeGen / idb)—— 只用原生脚本(D5/D7)。
- ❌ 让 Intel MBP 参与构建 —— 最高 Xcode 14.2(D1)。
- ❌ 手写/手维护 `.xcodeproj` —— 不生成不入库(D4)。
- ❌ 首期上架 App Store / 正式分发 —— 需付费账号,后置(D6);真机开发签名已在 H10 打通。

## 附录 B — 计划变更记录

| 日期 | 变更 | 原因 |
|---|---|---|
| 2026-09-26 | 初版(Windows 上落档) | 规划期完成 |
| 2026-09-26 | 在 Air 上重估:改原生打包 + arm64-only + 删交接文档 | 已上 Air,锁 Xcode 27,Windows 退出 |
| 2026-09-26 | Phase 0–C 完成:装 Xcode 27.0、EnvDemo 工程、原生打包全链路验证 | 执行期 |
| 2026-09-26 | Phase D 完成:CI/release 用 `xcode-27` label + Xcode 27.0 | 对齐 Air(实测) |
| 2026-09-26 | Phase E–F 完成:执行期文档 01–08 + 静态自检 + verify-all 6/6 | — |
| 2026-09-27 | 发布首个版本 0.1.0;修 release.sh 轻量标签 bug | 验证 release 流水线 |
| 2026-09-27 | 新增文本级验收(D15):原生 OCR `ui-scan`/`ui-assert`;verify-all 7 步 | 无障碍树路线与无头冲突 |
| 2026-10-19 | 新增 iOS 运行时单测 `test-ios.sh` + 截图确定性(C15/C16) | [research/06](docs/research/06-automated-testing-acceptance.md) 的 P0 落地 |
| 2026-10-19 | CI 增加「测试(iOS 运行时)」阻塞步骤 + 上传 xcresult | 让 C15 的新工具在 CI 里被守住;首跑已验证 |
| 2026-10-19 | CI 加构建缓存 + 纯文档改动跳过 CI | 10× 计费下省时间/额度 |
| 2026-10-22 | 集中维护 Apple Agent Skills:仓库技能共享安装、Xcode 官方技能导出、每周上游检查 PR;更新 README/AGENTS/知识库索引与 Air 当前环境快照 | 技能来源、许可与设备安装见 [docs/09](docs/09-agent-skills.md) |
| 2026-10-24 | 发布能力外置:新建独立仓库 EasyRelease(composite action + reusable workflow),EasyApple 只做首个消费方 | 多项目复用需要独立版本与供应链边界,见 D16 |
| 2026-10-24 | EasyRelease `apple-v0.4.0` 验证通过:EnvDemo 的 Developer ID 签名 + 公证 + staple + Gatekeeper;reusable workflow 支持 `secrets: inherit` | 组织共享凭据;run `40095862502` / `40096049639` / `40097027827` |
| 2026-10-24 | 正式发布切换 EasyRelease:release.yml 产出签名/公证 zip + sha256,dry-run 通过 | 见 D17;run `40099918160` |
| 2026-10-24 | EasyRelease `apple-v0.6.0`:`.dmg`/`.zip` 真链路验证通过,公证支持 App 专用密码 | run `40099541736` |
| 2026-10-24 | App 专用密码认证实测通过;EasyRelease v0.6.3 支持 Installer 身份,新增 `verify-pkg.yml` | run `40101281656` |
| 2026-10-24 | `.pkg` 真链路验证通过(Developer ID Installer + 公证 + staple) | run `40105139059` |
| 2026-11-22 | Phase G:模板独立 + 模板冒烟、仓库自检进 verify-all/CI、handoff 交付、发版 0.x 语义、Xcode 选择集中化、设备解析、环境快照刷新 | 对齐 EasyAndroid 的结构化实践(D18–D21) |
| 2026-11-23 | Phase H:孵化 OrzMusic Apple 客户端(core 语义 + SwiftUI + AVPlayer + 31 单测 + OCR);工具链支持 per-app Bundle ID | 对齐上游 Android 客户端,原生解码留下一阶段 |
| 2026-11-23 | Phase H 第二阶段:界面改用 iOS/macOS 26 + Liquid Glass + 侧栏/播放坞布局;测试统一 Swift Testing(D22);接媒体会话 | 用户要求 SwiftUI + 最新 HIG;D22 统一测试框架 |
| 2026-11-23 | 界面按 OrzMusic 品牌重做:固定深色(D24)、宽屏侧栏+顶栏+六列表格+播放坞、窄屏顶栏+格式导航+播放坞、队列/设置 sheet、黑底品牌封面 | 与 Web/Android 布局、风格和体验对齐 |
| 2026-11-24 | Phase H 第三阶段:接入 OrzAudioCore v1.4.0 full;流式 PCM(AVAudioEngine + ring buffer);原生 seek/pause 压测;跨端 conformance 22/22 | 去掉整曲 WAV、验证 Apple 与 upstream 报告一致 |
| 2026-11-24 | Phase H 第四阶段:iPhone SE3 / iPad Pro 12.9" 自动签名、安装、原生流式播放；`--platform iOSDevice` + `run-device.sh` | 真机已配对，打通开发签名/装机链路 |
| 2026-11-30 | OrzMusic Apple 客户端迁出到 `OrzGeeker/OrzMusic/clients/apple`（PR #72 / `3a43c19`）；EasyApple 删除 `apps/OrzMusic`，保留通用工具/模板/知识库 | 与 EasyAndroid 客户端仓外置一致 |
| 2026-11-30 | 明确 EasyApple 为通用 Apple 应用孵化器；`handoff-app.sh --target/--prefix` 支持导入已有业务仓；`apps/` 只留 EnvDemo 自检 | 对齐 EasyAndroid 的孵化器定位 |

---

## 附录 C — 后置任务(未做,按需再开)

### C-A 可做——有明确触发条件(需业务需求才值得开)

| # | 任务 | 出处 | 为什么后置 | 要做需要 |
|---|---|---|---|---|
| A1 | ~~真机签名 + 装机运行~~ ✅ 2026-11-24 完成（H10，`run-device.sh`） | [D6](docs/00-decisions.md) | 已用 Xcode Automatic Signing wildcard profile 打通；profile 不入库 | — |
| A2 | 分发:TestFlight / App Store | D6 | 同上,且流程重 | 付费账号 + App Store Connect + 公证 |
| A3 | ~~macOS 产物公证(notarization)~~ ✅ 2026-10-24 完成 | D6 引申 | 已由 EasyRelease 实现(D17);`release.yml` 已切换 | — |
| A4 | 精确无障碍树 | [D15](docs/00-decisions.md)、[docs/06](docs/06-ui-acceptance.md) | 宿主 AX 与无头冲突;XCUITest 需 xcodeproj | XCUITest + 一次性生成(不入库)`.xcodeproj`,或引入 idb |
| A5 | 交互断言(tap/输入) | [docs/06](docs/06-ui-acceptance.md) §5 | `simctl` 无 tap | 同 A4 |

### C-B 逃生舱(需要时才引入)

| # | 任务 | 出处 | 触发条件 |
|---|---|---|---|
| B1 | XcodeGen 生成 `.xcodeproj` | [D4/D5](docs/00-decisions.md) | 做 watchOS / App 扩展 / Widget / 多 target / XCUITest 时 |
| B2 | 多 scheme / 多构建配置 | SwiftPM 现状 | 多产品线时 |

### C-C 实质已否决(不建议做)

| # | 任务 | 出处 | 否决理由 |
|---|---|---|---|
| C1 | 支持 Intel Mac / universal 包 | [D13](docs/00-decisions.md) | Xcode 27 / macOS 27 已无 Intel 构建 |
| C2 | 无 Mac 出真机设备包(Theos / xtool) | [docs/07](docs/07-cross-platform-and-no-mac.md) §5 | 要下 `Xcode.xip` 提 SDK,只面向真机、无模拟器 |
| C3 | 非 macOS 上开发 / 模拟器 | [research/02](docs/research/02-cross-platform-dev.md)、[03](docs/research/03-simulator-cross-platform.md) | 原理不可行 |
| C4 | 非 Apple 硬件 macOS VM | PLAN 附录 A | 违反 EULA |
| C5 | 第三方打包工具(swift-bundler / idb) | [D5](docs/00-decisions.md)/[D7](docs/00-decisions.md) | 与「只用原生工具」冲突 |

### C-D 流程性(不是功能任务)

| # | 事项 | 出处 |
|---|---|---|
| D1 | runner OS 升级(换 OS 单独开一次) | [D9](docs/00-decisions.md) |
| D2 | Xcode 降级到 26.6(fallback,仅 27 出问题时) | [D12](docs/00-decisions.md) |
