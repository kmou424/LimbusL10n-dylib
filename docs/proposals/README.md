# 方案

[文档索引](../README.md) · [项目约定](../../AGENTS.md)

按状态、标题链接各方案的 `proposal.md`，移动记录时更新链接。新建方案前查找相关草案或已接受方案。

- **草案**：`proposed/YYYY-MM-DD-slug/proposal.md`，包含问题、变更、排除项、备选、依赖、风险、可观察验收、验证和清单。草案不授予实现权限。
- **已接受**：仅在明确接受书面范围后，于顶部记录 `Accepted: YYYY-MM-DD`。保持原路径、冻结契约，只勾选已验证清单或添加 `## Progress`。审查发现设计缺陷且所有者确认最小修改时，记录 `Amended: YYYY-MM-DD (reviewer: reason)`；新增需求进入新草案。
- **已实现**：全部标准验证完成并更新当前文档后，勾选清单，添加 `## Result` 记录交付范围、提交和验证，再移至 `implemented/`。部分完成保持开放，拆分须获所有者同意。
- **已归档**：移至 `archived/`，最后一条非空行记录 `Rejected: reason` 或 `Replaced by: target`。

保留已关闭历史，交付前对照已接受文本、检查索引、状态标记与证据。

## 已接受

- [发布滚动语言包并在文件名标出上游版本](proposed/2026-12-19-rolling-release/proposal.md)
- [按游戏标识启用并尝试兼容其他构建](proposed/2026-12-19-game-build-compatibility/proposal.md)
- [将本地化库更名并支持可移植语言包](proposed/2026-12-19-limbus-l10n-dylib/proposal.md) — 构建门禁以新方案为准。
- [适配 PlayCover iOS 1.121.1 简中资源](proposed/2026-12-19-playcover-localization/proposal.md) — 双平台构建和独立宿主验证通过，真实游戏显示待验证。

## 已实现

- [放宽本地语言包校验并限定受支持的游戏构建](implemented/2026-12-19-resource-compatibility/proposal.md)
- [为两种动态库提供一键打包](implemented/2026-12-19-package/proposal.md)
