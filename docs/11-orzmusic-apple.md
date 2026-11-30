# 11 — OrzMusic Apple 客户端（已迁出）

> **状态：已迁出 EasyApple。**
> 2026-11-30 合并到 [`OrzGeeker/OrzMusic`](https://github.com/OrzGeeker/OrzMusic)
> 的 `clients/apple/`：
>
> - PR: <https://github.com/OrzGeeker/OrzMusic/pull/72>
> - Merge commit: `3a43c19`
> - 来源: EasyApple `1189810` / `apps/OrzMusic`
>
> Apple 客户端的构建、测试、真机签名、版本和发版入口现在都在
> `OrzMusic/clients/apple/`；EasyApple 不再保留 `apps/OrzMusic`。

## 保留在 EasyApple 的内容

- 通用设备/模拟器工具：`tools/bundle.sh`、`run-sim.sh`、`run-device.sh`、
  `ui-dump.sh`、`ui-scan.sh`、`ui-assert.sh`
- 模板与自检应用：`template/`、`apps/EnvDemo/`
- 通用知识：[docs/10](10-app-lifecycle-and-handoff.md)、[docs/06](06-ui-acceptance.md)
- 历史决策：D22（Swift Testing）、D24（固定深色品牌）、D25/D26（原生流式解码）、
  真机签名与 conformance 记录

## 目标仓里的对应文档

- 架构与跨端对齐：<https://github.com/OrzGeeker/OrzMusic/blob/main/clients/apple/docs/architecture.md>
- 迁入记录：<https://github.com/OrzGeeker/OrzMusic/blob/main/clients/apple/docs/migration-from-easyapple.md>
- 真机/签名：<https://github.com/OrzGeeker/OrzMusic/blob/main/clients/apple/README.md>

## 结论

OrzMusic 不再是 EasyApple 的孵化应用；EasyApple 只保留可复用的 Apple 工具链、
模板、自检和知识库。后续 OrzMusic 的改动请直接提交到
`OrzGeeker/OrzMusic` 的 `clients/apple/`。
