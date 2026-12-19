# 参考

[文档索引](../README.md)

## 游戏构建

[`LimbusL10nUnsupportedGameReason`](../../src/LimbusL10n.h)从 bundle identifier、`CFBundleShortVersionString` 和 `CFBundleVersion` 判断是否启用。三个字段须为非空字符串，并精确匹配[源码列表](../../src/LimbusL10n.m)中的一行。当前支持 `com.ProjectMoon.LimbusCompany` `1.121.1`（构建 `1`）。判定成功返回 `nil`，否则返回诊断。启动入口在打开 Documents 和查找 Unity 之前应用该判定。

加入新构建前，记录合法取得的目标客户端的 SHA-256 和 `Info.plist` 三项标识，核对 [Unity 加载顺序、IL2CPP 导出、字段类型和签名、字体与文本的调用方和回退路径](../research/upstream-localization/2026-12-19-ios-loader.md)。用对应资源验证独立宿主和双平台产物，并在获得授权后验证真实游戏行为。

## 本地资源

[`LimbusL10nOpenLanguage`](../../src/LimbusL10n.h)接受本地 Documents 目录 URL，读取 `LimbusL10n/config.json`，返回结构有效的 `LimbusL10n/LimbusCompany_Data/Lang/<target>` 目录 URL。失败返回 `nil`。保持资源目录在使用期间不变，请从旧 `Documents/LimbusCN` 手动迁移。

| 字段 | 接受的值 |
| --- | --- |
| `target` | 必填非空字符串，一层目录名。不能含 `..`、`/`、`\`、控制字符或前导 `.` |
| `font` | 选填字符串，`Lang/<target>/` 内的相对文件路径。各级不能为空、以点开头，也不能含反斜线或控制字符。省略、`null` 或空字符串时无需字体 |
| `replace` | 选填语言代码字符串，例如 `EN`。接受 2–8 位 ASCII 字母和可选的短横线或下划线分隔子标签。省略、`null` 或空字符串时不限制基础语言。非空值按完整代码且忽略大小写，与游戏当前的 `KR`、`EN` 或 `JP` 比较。语言不匹配或无法确认时，保持游戏原有语言。宿主资源入口仅检查配置和文件 |

- `MainUIText.json` 和 `StoryData/1D101A.json` 须含非空 `dataList`。主界面条目使用非空字符串 `id`，剧情条目使用数值 `id`，两者均需字符串 `content`。其他 JSON 须为含 `dataList` 对象数组的 JSON 对象。
- `Info/version.json` 可省略。存在时须含正整数 `version`，`notice` 如存在须为字符串。译文版本独立于游戏构建门禁。
- 配置的字体须为 TrueType `.ttf`（`0x00010000`）或 OpenType CFF `.otf`（`OTTO`），字体表边界及校验和有效，并可由 CoreText 创建字体并读取 `A` 和 `9` 的轮廓。
- Documents、配置、资源目录链和语言树拒绝符号链接。配置和资源文件必须为单链接普通文件。辅助普通文件计入限额。
- 语言树最多 16,384 个条目，最多 16 层子目录。文件合计最多 256 MiB，单文件最多 64 MiB，JSON 单文件（含配置）最多 8 MiB。

结构检查无法确认资源来源、译文语义或覆盖率。历史简中档案的[来源与校验值](../research/upstream-localization/2026-12-19-upstream-release-and-ios.md)可用于独立核对。

## 发布版本

正式版本使用 SemVer 标签 `v<major>.<minor>.<patch>`，首版为 `v0.1.0`。不兼容的配置或产物格式变更提升主版本，兼容的新功能提升次版本，兼容的修复提升补丁版本。三个字段使用无前导零的非负整数。

标签构建将完整标签传给 `VERSION`，归档文件名保留前导 `v`。分支上的手动构建使用 Git 短哈希并上传工作流工件。标签发布的正文记录每个 ZIP 的 SHA-256，以及四个获准便携包与本项目 MIT 授权的说明。每份 ZIP 的 `SHA256SUMS` 记录解压内容的 SHA-256。[发布工作流](../../.github/workflows/release.yml)
