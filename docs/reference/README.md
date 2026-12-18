# 参考

[文档索引](../README.md)

## 游戏构建

[`LimbusCNUnsupportedGameReason`](../../src/LimbusCN.h)从 bundle identifier、`CFBundleShortVersionString` 和 `CFBundleVersion` 判断是否启用。三个字段须为非空字符串，并精确匹配[源码列表](../../src/LimbusCN.m)中的一行。当前支持 `com.ProjectMoon.LimbusCompany` `1.121.1`（构建 `1`）。判定成功返回 `nil`，否则返回诊断。启动入口在打开 Documents 和查找 Unity 之前应用该判定。

加入新构建前，记录合法取得的目标客户端的 SHA-256 和 `Info.plist` 三项标识，核对 [Unity 加载顺序、IL2CPP 导出、字段类型和签名、字体与文本的调用方和回退路径](../research/upstream-localization/2026-12-19-ios-loader.md)。用对应资源验证独立宿主和双平台产物，补充门禁边界用例。在获得授权后验证真实游戏的启动、主界面、剧情、技能、字体、缺项回退及停用恢复。商店公开短版本只能佐证该字段。

## 本地资源

[`LimbusCNOpenLanguage`](../../src/LimbusCN.h)接受本地 Documents 目录 URL，返回结构有效的 `LimbusCN/LimbusCompany_Data/Lang/LLC_zh-CN` 目录 URL，失败返回 `nil`。使用期间保持目录不变。

- `Info/version.json` 须含正整数 `version`。`notice` 如存在须为字符串。文本版本独立于游戏构建门禁。
- `MainUIText.json` 和 `StoryData/1D101A.json` 须含非空 `dataList`。主界面条目使用非空字符串 `id`，剧情条目使用数值 `id`，两者均需字符串 `content`。其他 JSON 须为含 `dataList` 对象数组的 JSON 对象，各类记录可保留不同字段。
- `Font/Context/ChineseFont.ttf` 须为单字体 TrueType 文件，字体内部表边界和校验和有效，并能由 CoreText 读取中英文抽样字形。
- Documents 与资源目录链不得为符号链接。语言树允许目录和普通文件，拒绝符号链接、硬链接文件和特殊文件。辅助普通文件计入限额。
- 语言树最多 16,384 个条目，语言目录下最多 16 层子目录。全部文件合计最多 256 MiB，单文件最多 64 MiB，JSON 单文件最多 8 MiB。

结构检查无法确认资源来源、译文语义或覆盖率。历史参考版的[来源与校验值](../research/upstream-localization/2026-12-19-upstream-release-and-ios.md)可用于独立核对。

按名称索引已支持的接口，链接权威模式、声明或生成文档。必要时补充输入、默认值、单位、限制、输出及错误；操作流程放入[指南](../guides/README.md)。

对照实际行为检查典型值、省略输入及拒绝边界。生成文档应在来源处更新。
