# 参考

[文档索引](../README.md)

## 游戏标识与构建

[`LimbusL10nUnsupportedGameReason`](../../src/LimbusL10n.h)读取原始 `CFBundleIdentifier`，仅在它是精确匹配 `com.ProjectMoon.LimbusCompany` 的字符串时返回 `nil`。缺失、空值、非字符串及其他标识均记录 `disabled:` 并停止。启动入口在打开 Documents 或查找 Unity 前应用此判定。

[`LimbusL10nUntestedGameWarning`](../../src/LimbusL10n.h)将 `CFBundleShortVersionString = 1.121.1`、`CFBundleVersion = 1` 视为已验证基线。其他组合记录 `warning: untested game version` 后继续加载。任一字段缺失、为空或为非字符串时，警告指出对应的 `Info.plist` 键。所有版本均须通过相同的资源检查和动态 IL2CPP 检查。接口不兼容时停止注册，写入后复查失败时恢复先前结果。[加载与注册流程](../design/README.md)

验证新构建时，记录合法取得的客户端 SHA-256 和 `Info.plist` 三项标识，核对 Unity 加载顺序、IL2CPP 导出、字段与方法类型、字体与文本调用及回退路径。用对应资源验证双平台产物及独立宿主，并在获得授权后验证真实游戏行为。[基线静态证据](../research/upstream-localization/2026-12-19-ios-loader.md)

## 本地资源

[`LimbusL10nOpenLanguage`](../../src/LimbusL10n.h)接受本地 Documents 目录 URL，读取 `LimbusL10n/config.json`，返回结构有效的 `LimbusL10n/LimbusCompany_Data/Lang/<target>` 目录 URL。失败返回 `nil`。保持资源目录在使用期间不变，请从旧 `Documents/LimbusCN` 手动迁移。

| 字段 | 接受的值 |
| --- | --- |
| `target` | 必填非空字符串，一层目录名。不能含 `..`、`/`、`\`、控制字符或前导 `.` |
| `font` | 选填字符串，`Lang/<target>/` 内的相对文件路径。各级不能为空、以点开头，也不能含反斜线或控制字符。省略、`null` 或空字符串时无需字体 |
| `replace` | 选填语言代码字符串，例如 `EN`。接受 2–8 位 ASCII 字母和可选的短横线或下划线分隔子标签。省略、`null` 或空字符串时不限制基础语言。非空值按完整代码且忽略大小写，与游戏已保存的 `KR`、`EN`、`JP` 或 `NONE` 比较。便携包默认使用 `EN`。宿主资源入口仅检查配置和文件 |

启动时从应用的 `NSUserDefaults` 读取 Unity PlayerPrefs 键 `LocalSave.LocalGameOptionData`。该值须为 JSON 对象字符串，`_isLangSaved` 须为布尔值 `true`，`_language` 须按 JSON 整数写作 `0`（`KR`）、`1`（`EN`）、`2`（`JP`）或 `3`（`NONE`）。语言缺失、无效或不匹配时停止注册，保留游戏原有语言。首次启动尚无已保存语言时，须先在游戏里选择语言，再重启以应用非空的 `replace`。

- `MainUIText.json` 和 `StoryData/1D101A.json` 须含非空 `dataList`。主界面条目使用非空字符串 `id`，剧情条目使用数值 `id`，两者均需字符串 `content`。其他 JSON 须为含 `dataList` 对象数组的 JSON 对象。
- `Info/version.json` 可省略。存在时须含正整数 `version`，`notice` 如存在须为字符串。译文版本独立于游戏版本。
- 配置的字体须为 TrueType `.ttf`（`0x00010000`）或 OpenType CFF `.otf`（`OTTO`），字体表边界及校验和有效，并可由 CoreText 创建字体并读取 `A` 和 `9` 的轮廓。
- Documents、配置、资源目录链和语言树拒绝符号链接。配置和资源文件必须为单链接普通文件。辅助普通文件计入限额。
- 语言树最多 16,384 个条目，最多 16 层子目录。文件合计最多 256 MiB，单文件最多 64 MiB，JSON 单文件（含配置）最多 8 MiB。

结构检查无法确认资源来源、译文语义或覆盖率。历史简中档案的[来源与校验值](../research/upstream-localization/2026-12-19-upstream-release-and-ios.md)可用于独立核对。

## 发布版本

正式版本使用 SemVer 标签 `v<major>.<minor>.<patch>`，首版为 `v0.1.0`。不兼容的配置或产物格式变更提升主版本，兼容的新功能提升次版本，兼容的修复提升补丁版本。三个字段使用无前导零的非负整数。

标签构建将完整标签传给 `VERSION`，归档文件名保留前导 `v`。分支上的手动构建使用 Git 短哈希并上传工作流工件。[发布工作流](../../.github/workflows/release.yml)

| 归档 | 文件名 |
| --- | --- |
| 双平台基础包 | `LimbusL10n-dylib-<version>.zip` |
| 便携语言包 | `LimbusL10n-dylib-<version>-<id>-<pack-tag>.zip`，例如 `LimbusL10n-dylib-v0.1.1-zh-CN-2026121801.zip` |

`<pack-tag>` 使用上游发行标签。标签须匹配 `[A-Za-z0-9][A-Za-z0-9._-]*`，不符合的标签会报错。发布正文记录 ZIP 的 SHA-256，ZIP 内的 `SHA256SUMS` 记录解压内容的 SHA-256。

`rolling` 预发布每天 04:00 UTC 检查最新稳定库标签和四个获准上游发行版，也可手动指定 `force` 重建。正常情况下仅在版本组合变化时更新。源码来自稳定标签，打包脚本与许可目录来自默认分支。选定版本与实际打包输入不一致时终止发布。[滚动发布工作流](../../.github/workflows/rolling.yml)

### 本地打包

- 已构建两份库时，运行 `make package-only VERSION=v0.1.1` 生成基础 ZIP。运行 `VERSION=v0.1.1 python3 scripts/package.py --pack all` 额外生成四份获准便携包。产物在 `build/packages/`。在线打包简中与繁中字体需 `7zz` 或 `7z`。
- 在线打包单个语言包时，可用 `--tag` 指定上游发行版，省略时取最新发行版。离线使用 `--pack-dir` 指定已解压目录，单包可用 `--tag` 标注上游标签，省略时文件名使用 `local`。批量离线目录按包 ID 组织。
- 离线包仅含文本资源，须在输入的 `THIRD_PARTY_LICENSES/` 提供相应上游许可证原件。[获准上游与许可目录](../../scripts/packs.json)
