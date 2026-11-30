# OrzMusic（Apple 客户端，孵化中）

[OrzGeeker/OrzMusic](https://github.com/OrzGeeker/OrzMusic) 的 iOS / macOS 客户端。
后端是一个 **KeyGen Music / 芯片音乐 / 模块音乐**的曲库与播放服务（Swift Vapor），
本工程只消费它的 HTTP API。

包名沿用上游为 Apple 端预留的 `com.jokerhub.orzmusic.apple`
（由 [`bundle.properties`](bundle.properties) 覆盖仓库默认的 `com.easyapple.*`）。

> 上游 Android 客户端在 `clients/android/`。本工程刻意**镜像它的分层与语义**：
> DTO、Transport 契约、播放队列、播放策略、解码清单都放在 `OrzMusicCore`，
> UI / URLSession / AVPlayer 只在 App target。跨端口径见
> [`docs/11-orzmusic-apple.md`](../../docs/11-orzmusic-apple.md)。

## 当前状态

最低系统：**iOS 26 / macOS 26**（Liquid Glass 的起点）。

| 能力 | 状态 |
|---|---|
| SwiftUI + Liquid Glass 界面（iOS 26 / macOS 26） | ✅ 固定深色品牌外观（D24）、动态字体、VoiceOver 标签 |
| 曲库分页 / 分组与格式筛选 / 搜索防抖 | ✅ |
| 播放队列 / 排序 / 滑动删除 / 清空 | ✅ |
| 歌单：保存当前队列 / 加载 / 删除 | ✅ |
| 锁屏 / 控制中心 / 耳机线控 | ✅ 已接 `MPRemoteCommandCenter` + `MPNowPlayingInfoCenter`（原生/远程共用 MediaSession；真机已安装，锁屏/线控待人工点验） |
| 设置：切换服务器 / 测试连接（`/api/health`） | ✅ |
| `directFile`（mp3 / flac / m4a / aac…） | ✅ AVPlayer |
| `serverDecode`（sc68、压缩 WAV） | ✅ sc68 等本机解码；清单外回退服务端 PCM WAV |
| `wasmDecode`（mod / xm / it / sid…） | ✅ OrzAudioCore 1.4.0 full 原生解码（23 格式） |
| 原生解码（OrzAudioCore） | ✅ iOS/macOS 静态 XCFramework；流式 PCM（AVAudioEngine + ring buffer） |
| 单元测试 | ✅ 37 例，Swift Testing（Core 34 + Native 3）+ 1 个手动跨端 conformance |

### 原生解码（OrzAudioCore 1.4.0 full）

上游 v1.4.0 已发布 `apple-full` XCFramework：iOS device / simulator / macOS arm64 三个
静态切片，**23 个格式**，带 modulemap、manifest、SBOM 与 licenses。本客户端通过
SwiftPM `binaryTarget` 锁版本 + SHA-256 消费，不自己交叉编译解码器（D23 / D25 / D26）。

播放路径：

```
/api/songs/:id/raw → cache/raw/<songId>.<format>（几十 KB）
        ↓ OrzAudioCore render_f32（后台 2048 frames/chunk）
StreamingRingBuffer（约 2 秒）
        ↓
AVAudioSourceNode → AVAudioEngine（流式 PCM，不写整曲 WAV）
```

- 不再生成整曲 WAV；首播等待从「整曲解码」降到「首块解码」，磁盘压力也消失。
- raw 文件仍缓存；`cacheNamespace` 来自 `orz_build_info()`，升级 SDK 后可诊断/失效。
- 暂停/seek：seek 清空 ring、解码器从目标位置继续；暂停只把 engine 静音，ring/位置保留。
- SC68/NSF/SPC 等不声明 `ORZ_CAP_SEEK` 的格式：进度条与 ±15s 禁用，seek 不会触发 fallback。
- `serverDecode` 的原生解码失败会回落到 `/stream` 服务端转 WAV；`wasmDecode` 没有
  服务端兜底，会明确提示错误。
- 队列/策略仍在 `OrzMusicCore`；`NativePCMPlayer` 只实现 `OrzAudioPlayer` 契约。
- 后续可做：解码进度、可取消长首块；ring buffer 已有诊断指标。
- 压测钩子：`-OrzStressSeek` 对当前原生流反复 seek/pause，结束后用 `NSLog` 输出诊断。
- 跨端 conformance：`tools/conformance-apple.sh` 用 upstream v1.4.0 报告比对 23 格式（见下）。

## 结构

```
apps/OrzMusic/
├── Package.swift                  SwiftPM（binaryTarget + Native + Core + App + 单测）
├── LICENSE                        GPL-3.0-or-later（因链接 full profile）
├── THIRD_PARTY_NOTICES.md         第三方解码器许可证 / 源码提供
├── bundle.properties              Bundle ID 覆盖（com.jokerhub.orzmusic.apple）
├── ui-assertions.txt              OCR 文本断言（Orz / Tracks / CHIP）
├── Sources/
│   ├── OrzMusicNative/           OrzAudioCore C ABI 封装 + 流式 PCM
│   │   └── NativeAudioCore.swift
│   ├── OrzMusicCore/             平台无关，可 swift test
│   │   ├── Models.swift          后端 DTO（camelCase，缺字段有默认值）
│   │   ├── Transport.swift       OrzMusicTransport 契约
│   │   ├── PlaybackQueue.swift   队列 / next / prev / activeList
│   │   ├── PlaybackPolicy.swift  directFile / serverDecode / wasmDecode → 路由
│   │   ├── DecoderManifest.swift 与 Android 同一份 profile 的清单
│   │   ├── FormatCatalog.swift   格式分组（模块 / 复古 / 合成 / 常规 / 其他）
│   │   └── UrlResolver.swift · CacheKey.swift · OrzAudioPlayer.swift
│   └── OrzMusic/                 SwiftUI + URLSession + AVPlayer
│       ├── AppModel.swift        @Observable 状态编排（不写队列/策略语义）
│       ├── URLSessionTransport.swift
│       ├── AVPlayerAudioPlayer.swift
│       ├── MediaSessionController.swift  锁屏 / 控制中心 / 线控
│       ├── RuntimeDecoderManifest.swift  ← 接入 OrzAudioCore 的落点
│       ├── OrzDesign.swift       语义令牌 / 品牌标记 / 封面 / 玻璃 chip
│       ├── RootView.swift        宽屏 SplitView / 窄屏单栏 + sheet 路由
│       ├── FormatSidebar.swift   宽屏格式侧栏
│       ├── PlayerDock.swift      底部播放坞（宽/窄两种）
│       ├── QueueView.swift       队列 / 歌单（sheet）
│       ├── LibraryView.swift     品牌顶栏 / 搜索 / 两行格式导航 / 表格
│       ├── SettingsView.swift    Form + 服务器测试
│       ├── NowPlayingView.swift  沉浸式正在播放
│       └── SongRow.swift · MiniPlayer.swift
└── Tests/
    ├── OrzMusicCoreTests/        34 个 Swift Testing 用例（与 Android 同批语义）
    └── OrzMusicNativeTests/      3 个原生解码用例 + 1 个手动 conformance
```

依赖方向：`OrzMusic → OrzMusicCore`。Core 不 import SwiftUI / AVFoundation / URLSession。

## 界面（SwiftUI / Liquid Glass）

布局按 Web 播放器 / Android 客户端重建，不是把 Android 的 10-foot 布局缩到手机上：

- **统一品牌外观**：固定深色画布 `#0B0D0C`、暖白文字 `#F4F2EA`、薄荷强调 `#39E58C`，
  格式色只做小面积识别（徽标 / 圆点 / 封面微光）。与 Web/Android 的 CSS 变量同一色板（D24）。
- **iPad / Mac（≥840pt）**：左侧格式侧栏（品牌、分组、具体格式、计数、服务器/设置）+
  右侧顶栏、六列表格、底部播放坞；对应 Web `.sidebar + .topbar + .song-table + .player-dock`。
  使用 `NavigationSplitView`，侧栏与窗口 chrome 由系统拥有。
- **iPhone（<840pt）**：品牌顶栏 + `音乐资料库` eyebrow + 搜索 + 两行格式导航 +
  列表 + 底部播放坞；队列/设置是 sheet，不再用底部 tab bar。
- **顶栏**：品牌字标、当前筛选标题、搜索、队列计数、刷新；宽屏由侧栏承担品牌与设置。
- **底部播放坞**：宽屏三段（曲目 / 传输 / 时间+音量+队列），窄屏一行（曲目 + 播放 + 队列）；
  对应 Web `.player-dock` / Android `PlayerDock`。空队列也保留“选择一首曲目开始播放”的 idle 态。
- **封面**：近黑面板 + 品牌圆环五柱 + 格式色微光，对应 Web `.track-art`。
- **队列 / 设置**：品牌头部 + 原生 `List` / `Form`，sheet 呈现；队列支持 `.onMove`、
  滑动删除、保存歌单。
- **正在播放**：sheet + 品牌黑背景；黑底封面、薄荷描边播放键 + 光晕，对应 Web `.main-play`。
- **Liquid Glass**：顶栏、侧栏、播放坞用 `.ultraThinMaterial`；播放坞/正在播放的按钮用
  `.glassEffect` / `.buttonStyle(.glass)`；列表和表格保持高对比，不把内容也做成玻璃。
- **无障碍**：列表行合并朗读、播放态 `accessibilityValue`、按钮/滑杆显式 label；
  品牌色对比度按深色背景验证；Reduce Motion 下播放柱与动效收敛。

设计依据：Apple HIG 的
[Color](https://developer.apple.com/design/human-interface-guidelines/color) /
[Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode) /
[Materials](https://developer.apple.com/design/human-interface-guidelines/materials) /
[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility) /
[Designing for iOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-ios)
与 [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)，
核验日期 2026-11-23。

## 构建 / 运行 / 验收

```bash
> 首次构建会从 GitHub Release 下载 `OrzAudioCore-1.4.0-apple-full.xcframework.zip`
> （约 12MB，checksum 固定在 `Package.swift`）；之后走 SwiftPM 缓存。

# 宿主机单测（Swift Testing，秒级）
tools/test.sh OrzMusic
tools/test-ios.sh OrzMusic          # 同一批用例跑在 iOS 运行时

# iOS 模拟器：打包 → 安装 → 启动
tools/run-sim.sh --app OrzMusic --screenshot /tmp/orzmusic.png

# 截图 → 原生 OCR 断言
tools/ui-assert.sh --app OrzMusic

# 真机：自动发现 Xcode automatic signing profile → 签名/安装/启动/截图
tools/run-device.sh --app OrzMusic --udid <iPhone-SE-UDID> \
  --launch-arg -OrzAutoPlayFormat --launch-arg mod --screenshot /tmp/orz-se.png

# 一键（repo-check → doctor → build → test → 模拟器 → OCR）
tools/verify-all.sh OrzMusic
```

macOS 桌面版：

```bash
tools/bundle.sh --app OrzMusic --platform macOS
open apps/OrzMusic/.build/bundle/OrzMusic.app
```

> 设置页默认连官方实例 `https://music.jokerhub.cn`，可改成自建地址；
> `Info.plist` 已放行局域网明文（`NSAllowsLocalNetworking`），便于 `http://192.0.2.10:8080/` 调试。

### 无人值守的 UI 验收钩子

`simctl` 不能注入触摸事件，所以 app 认两个启动参数（只用于验收，不改变正常启动）：

```bash
# 按格式筛选并播放第一条结果（例如 mp3 走 AVPlayer）
xcrun simctl launch <UDID> com.jokerhub.orzmusic.apple -OrzAutoPlayFormat mp3

# 启动后直接打开「正在播放」或某个 tab
xcrun simctl launch <UDID> com.jokerhub.orzmusic.apple \
  -OrzAutoPlayFormat mp3 -OrzOpenNowPlaying
xcrun simctl launch <UDID> com.jokerhub.orzmusic.apple -OrzOpenTab settings
# 可选 tab：library / queue / settings
```

## 已知限制

- 没有登录 / 账号：后端本身无鉴权。
- 没有封面图：后端专辑无 artwork，界面用格式徽标代替。
- 艺术家页、专辑页未做（与 Android 当前一致；后端 `totalAlbums = 0`）。
- 歌单只支持保存 / 加载 / 删除，没有改名与逐首排序。
- 键盘快捷键（空格 / N / P / `/`）未搬；tvOS / 遥控器形态未做。
- 锁屏 / 控制中心 / 耳机线控的代码已接；iPhone SE3/iPad 已安装并播放，锁屏/线控待人工点验。
- 模块格式首次播放仍要先下载 raw（几十 KB）并等首块解码；长曲目首播只有非常短的等待。
- 流式 ring buffer 的 underrun/seek 细节已在模拟器压测；真机与长曲目仍需压测。
- raw 文件缓存保留；不再写整曲 WAV，旧版本留下的 `PCM/*.wav` 可手动清理。
- 锁屏 / 控制中心 / 耳机线控代码已接；CarPlay 未接。
- full profile 是 GPL-3.0-or-later，App Store 分发前必须先解决 GPLv3 合规问题。
- `directFile` 的容器格式能播哪些由 AVFoundation 决定（mp3 / m4a / aac / wav / flac 实测可用；
  `ogg` 若系统不支持会明确报「播放失败」，不会静默）。

## 路线图

- [x] 接入 OrzAudioCore v1.4.0 apple-full（23 格式）
- [x] iPhone SE3 / iPad Pro 12.9" 真机安装 + 流式播放冒烟
- [x] `AVAudioEngine` 流式 PCM（去掉了整曲 WAV 的首播等待与缓存压力）
- [x] 模拟器 seek/pause 压测（`-OrzStressSeek`，12 次 seek，见 docs/11）
- [ ] 真机 underrun、后台切换压测
- [ ] 真机锁屏 / 控制中心 / CarPlay 验收（代码已接，未验）
- [ ] 艺术家 / 专辑页；歌单改名与排序
- [ ] 定位当前曲目（`/api/songs/{id}/location`）
- [ ] 键盘快捷键、macOS 菜单栏控制
- [ ] App 图标与商店物料（品牌母版在上游 `Resources/Public/brand/`）
- [ ] Swift Testing 参数化用例（格式分组、尺寸格式化等重复断言）

## 许可证注意

本客户端链接 OrzAudioCore **full** profile，因此整体按 **GPL-3.0-or-later** 分发
（见 [`LICENSE`](LICENSE) 与 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)）。
上游 full 含 `sidplayfp` / `asap` / `sc68` 等 GPL 解码器；源码提供与 App Store
分发边界按上游 [licensing.md](https://github.com/OrzGeeker/OrzAudioCore/blob/v1.4.0/Docs/licensing.md)
执行。**App Store 与 GPLv3 条款存在冲突，未完成合规方案前不要提交 full 构建。**
