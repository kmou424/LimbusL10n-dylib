# 按游戏标识启用并尝试兼容其他构建

Accepted: 2026-12-19

## 范围与验收

原有精确版本门禁会在每次游戏更新后停止语言包加载。所有者接受以下范围，替代[便携语言包方案](../2026-12-19-limbus-l10n-dylib/proposal.md)中的精确构建门禁。

- 只在 `CFBundleIdentifier` 精确等于 `com.ProjectMoon.LimbusCompany` 时查找 Documents 和 Unity。缺失、空值、非字符串及其他标识记录 `LimbusL10n: disabled:`。
- `1.121.1`（构建 `1`）沿用原启动路径。其他版本或构建记录 `warning: untested game version`，继续尝试加载。缺失、空值或非字符串的版本字段在警告中标明其键，游戏标识正确时也继续尝试。
- 复用现有资源和 IL2CPP 检查。找不到兼容接口时停止注册，写入后 `IsUsing()` 检查失败时恢复先前结果。保留客户端保护与网络边界。本次范围限于本地实现和宿主验证。
- 更新玩家安装、语言包许可、配置与故障恢复说明，以及开发者构建、打包和发布版本说明。同步项目文档和归档内的 `README.txt`。

继续维护构建列表会要求每次更新都发布新库。仅对版本元数据告警可复用既有动态检查，但无法保证未来游戏的接口、启动时序或渲染兼容。

## 验证清单

- [x] 在 Kotone 用 `make test DOCUMENTS=…` 验证双平台构建、游戏标识拒绝、已验证构建、未验证构建告警及资源、配置、字体检查。
- [x] 执行 `python3 -m unittest tests/test_package.py`，核对 README、项目约定、文档索引的 Markdown 链接和方案状态。

## Progress

Kotone 使用 Apple Silicon 和 Xcode 27.3（27C47）构建 iOS、Mac Catalyst 两份库。`make -j2 test DOCUMENTS=…` 通过 6 个游戏标识、12 个版本与构建、5 个带 `Info.plist` 的独立 bundle 和 13 个基础语言匹配用例，以及资源、配置、TTF 字体和禁用恢复检查。另用同一版本的 Source Sans 3 OTF 验证资源入口，临时目录已清理。数值构建号会触发 CoreFoundation 的主 bundle 初始化异常，宿主通过直接调用诊断函数验证非字符串元数据。真实游戏注册与显示仍待验证。

Python 打包单测 7 项通过，Markdown 链接、文档结构及方案状态检查通过。
