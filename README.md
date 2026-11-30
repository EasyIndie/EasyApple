# EasyApple

Apple 平台(iOS / iPadOS / macOS,后续扩展全平台)**无 IDE 命令行开发**的实践沉淀库，
同时是一个**通用 Apple 应用孵化器**：在 `apps/<Name>` 创建、构建、跑模拟器/真机、
做 OCR 验收，成熟后用 `handoff-app.sh` 迁到业务仓库；`template/` 负责起骨架，
`apps/EnvDemo` 只做工具链自检。

对标 [`EasyIndie/EasyAndroid`](https://github.com/EasyIndie/EasyAndroid):同样是
「踩过的坑 + 验证过的结论 + 可直接复用的脚本 + 可交付的应用孵化区」,而不是官方文档搬运。

> **开发机:M1 Air(macOS 27.2 / Apple Silicon / Xcode 27.2)。** 构建、模拟器、验收都在本机完成。
> **纯原生工具链,不依赖第三方打包工具**(swift-bundler / XcodeGen / idb 均不用)。
> **arm64-only**,Intel Mac 不纳入支持(见 [`docs/00-decisions.md`](docs/00-decisions.md) D13)。

> ⚠️ **构建必须在 macOS 上。** iOS SDK 只随完整 `Xcode.app` 提供,而 Xcode 只在
> macOS 上运行。macOS 27 / Xcode 27 已不再支持 Intel,因此本仓库 **arm64-only**。
> 调研依据见
> [`docs/research/03-simulator-cross-platform.md`](docs/research/03-simulator-cross-platform.md)。

## 快速开始

```bash
tools/doctor.sh                 # 环境体检
tools/verify-all.sh             # 仓库自检 → 构建 → 单测 → 模拟器 → OCR 断言
tools/new-app.sh MyApp          # 从 template/ 新建应用（apps/MyApp）
tools/run-sim.sh --screenshot /tmp/a.png   # 自动挑模拟器并截图
tools/handoff-app.sh MyApp --to ../MyApp --write   # 交付成自包含小仓库
tools/handoff-app.sh MyApp --target ../BusinessRepo --prefix clients/apple --check
                                             # 或加法式导入已有业务仓
```

## 应用孵化器

和 EasyAndroid 的定位一致：本仓库不是某个应用的专属工程，而是**应用进入业务仓库前的孵化区**。

```text
tools/new-app.sh MyApp
        ↓
apps/MyApp/  ── build / test / run-sim / ui-assert / 真机
        ↓
tools/handoff-app.sh MyApp --to ../MyApp --write
  或
tools/handoff-app.sh MyApp --target ../BusinessRepo --prefix clients/apple --check
        ↓
业务仓库接管构建、CI、版本与发布；EasyApple 只保留通用工具、模板和知识库
```

- `apps/<Name>/` 是独立 SwiftPM 构建；应用做什么、怎么验收、API 口径，放在应用自己的
  `README.md` / `docs/`，不写进本仓库的常驻通用文档。
- `apps/EnvDemo/` 只证明工具链没坏，不承担业务语义；它不是模板。
- 当前 `apps/` 只剩 `EnvDemo`：`OrzMusic` 已迁到
  [`OrzGeeker/OrzMusic/clients/apple`](https://github.com/OrzGeeker/OrzMusic/tree/main/clients/apple)。

## 目录


| 路径 | 内容 |
|---|---|
| [`PLAN.md`](PLAN.md) | **执行计划(主交付物)** —— 分阶段、可勾选 |
| [`AGENTS.md`](AGENTS.md) | 给 AI 编码智能体的仓库说明与硬性约束 |
| [`template/`](template/) | 新应用脚手架(`tools/new-app.sh` 的复制源,不参与发版) |
| [`apps/`](apps/) | **通用应用孵化区**：`apps/<Name>` 创建/验收，成熟后交付；`EnvDemo` 只做工具链自检 |
| [`.agents/skills/`](.agents/skills/) | 多个 Apple 项目共享的 Codex 技能集合 |
| [`docs/09-agent-skills.md`](docs/09-agent-skills.md) | 技能来源、自动更新与设备安装 |
| [`docs/10-app-lifecycle-and-handoff.md`](docs/10-app-lifecycle-and-handoff.md) | 模板 → 孵化 → 交付(`handoff-app.sh`) |
| [`docs/`](docs/) | 知识沉淀:决策记录、执行期文档、调研 |
| [`docs/00-decisions.md`](docs/00-decisions.md) | 决策记录(决策 / 理由 / 状态 / 怎么改) |
| [`docs/research/`](docs/research/) | 规划期调研:Apple 规则 / 跨平台能力 / 模拟器跨平台 / SwiftPM 打包 |

## Apple 开发技能

本仓库集中维护 SwiftUI、Swift Concurrency 与 Apple 原生产品设计技能。首次在 Mac 上使用时运行 `bash tools/install-agent-skills.sh`；技能更新与来源见 [`docs/09-agent-skills.md`](docs/09-agent-skills.md)。

## 与 EasyAndroid 的关系

| | EasyAndroid | EasyApple |
|---|---|---|
| 构建机 | Windows / WSL2 / Linux 都能构建 | **只有 macOS 能构建**(arm64) |
| SDK 获取 | 单独装 `cmdline-tools`,不装 IDE | **必须装完整 Xcode**(可以从不打开 GUI) |
| 设备/运行 | `adb` + 真机 | `simctl` + 模拟器(真机需证书,暂缓);自动选设备 |
| 工程生成 | Gradle(工程自带 wrapper) | **SwiftPM**(不生成、不维护 `.xcodeproj`)+ `template/` |
| 应用交付 | `handoff-app.sh` → 业务仓库 | `handoff-app.sh` → 自包含小仓库，或 `--target/--prefix` 导入已有业务仓 |
| 打包 | AGP → APK | **自写原生打包脚本**(`codesign` + `plutil` + `simctl`) |
| 发版 | `tools/release.sh` 一条命令 | 复用同一套 Conventional Commits → SemVer(0.x 保护) |
| 仓库自检 | `verify-all.sh` 的仓库自检段 | `tools/repo-check.sh`(verify-all 第一步 + CI) |
| 版本唯一来源 | `version.properties` | 同样用 `version.properties` |

## 已确认的调研结论(摘要)

- **Apple 模拟器无法跨平台运行**,原理上不可行(它是 macOS 原生 App,依赖
  CoreSimulator + Darwin)。详见 [03](docs/research/03-simulator-cross-platform.md)。
- **跨平台 Apple 开发 = 远程 macOS**:自己的 Mac / 云 Mac / CI 的 macOS runner。
- **SwiftPM 打不出 `.app`**,用**自写原生打包脚本**补(不用 swift-bundler)。
- **完全无 Mac 也能构建 iOS 设备包**(Theos/xtool),但没有模拟器、偏侧载生态,
  本仓库首期不采用。详见 [02](docs/research/02-cross-platform-dev.md)。

## 许可

[MIT](LICENSE) © 2026 wangzhizhou
