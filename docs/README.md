# 知识库索引

> 当前处于**执行期**:决策已定稿,执行期文档(`01`…`10`)已随实测创建。
> 规划期调研(`research/`)保留为「来源/依据」,与执行期文档分工不同。

## 执行期文档(实测后结论与用法)

| 文档 | 主题 |
|---|---|
| [01-headless-apple-build.md](01-headless-apple-build.md) | 无 IDE 的 Apple 构建环境(Xcode 必装、可不开) |
| [02-swiftpm-project-conventions.md](02-swiftpm-project-conventions.md) | SwiftPM 分层范式(Core / App) |
| [03-simulator-cli.md](03-simulator-cli.md) | 模拟器 CLI 与 Xcode 27 Device Hub 变化 |
| [04-packaging-native.md](04-packaging-native.md) | **原生打包脚本原理与最小 Info.plist** |
| [05-app-conventions.md](05-app-conventions.md) | 工程 / 命名 / 版本号 / 发版 / CI |
| [06-ui-acceptance.md](06-ui-acceptance.md) | UI 验收(截图为先) |
| [07-cross-platform-and-no-mac.md](07-cross-platform-and-no-mac.md) | 跨平台 / 无 Mac 全景(首期不采用) |
| [08-gotchas.md](08-gotchas.md) | **踩坑速查** |
| [09-agent-skills.md](09-agent-skills.md) | Apple 开发技能共享、安装与自动更新 |
| [10-app-lifecycle-and-handoff.md](10-app-lifecycle-and-handoff.md) | **模板 → 孵化 → 交付**:`template/`、`new-app.sh`、`handoff-app.sh` |
| [11-orzmusic-apple.md](11-orzmusic-apple.md) | **OrzMusic Apple 客户端迁出记录**:已移至 `OrzMusic/clients/apple`；保留来源、PR 与通用工具边界 |
| [00-decisions.md](00-decisions.md) | 决策记录(D1–D26,已定稿) |

## 规划期调研(`research/`,来源/依据,部分已在 Air 核实)

| 文档 | 主题 |
|---|---|
| [research/01-apple-platform-rules-2026.md](research/01-apple-platform-rules-2026.md) | Apple 平台规则(2026-09 快照) |
| [research/02-cross-platform-dev.md](research/02-cross-platform-dev.md) | 跨平台开发能力(首期不采用) |
| [research/03-simulator-cross-platform.md](research/03-simulator-cross-platform.md) | **模拟器跨平台可行性(核心否定结论)** |
| [research/04-swiftpm-packaging.md](research/04-swiftpm-packaging.md) | SwiftPM 打包(已改原生脚本,swift-bundler 仅备选对照) |
| [research/05-virtual-iphone-vphone.md](research/05-virtual-iphone-vphone.md) | 虚拟 iPhone(vphone):原理、限制、本机可行性(**不纳入主链路**) |
| [research/06-automated-testing-acceptance.md](research/06-automated-testing-acceptance.md) | 自动化测试/验收六层分级(模拟器单测免工程文件、截图确定性、性能基线) |

> `research/` 与执行期文档的区别:research 是**规划期调研(带「怎么复核」)**;
> 执行期文档是**实测后**的结论与用法。同一主题两处都有是故意的,不要合并。

## 写法约定

- 语言:中文,术语保留英文原文。
- 每条结论尽量写**「怎么验证的」**(命令或来源链接)。
- 版本号/日期带上快照时间(环境会变)。
- 规划期内容写「来源」「待复核」;执行期内容才写「已验证」。
