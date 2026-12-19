# 将本地化库更名并支持可移植语言包

Accepted: 2026-12-19

## 范围与依赖

所有者接受将项目及包更名为 `LimbusL10n-dylib`，将库、源码接口和日志更名为 `LimbusL10n`，安装名为 `@rpath/LimbusL10n.dylib`。自有软件使用 MIT License。父仓库目录和远端更名由所有者处理。

- 从 `Documents/LimbusL10n/config.json` 读取必填 `target`、选填 `font` 和 `replace`。`target` 指定 `LimbusCompany_Data/Lang/` 下的单级目录，`font` 指定该目录内的 `.ttf` 或 `.otf`。未配置字体时接受纯文本包。保留 JSON 结构、目录和文件类型、硬链接、深度、数量、大小检查，且仅支持 `com.ProjectMoon.LimbusCompany` `1.121.1`（构建 `1`）。旧目录需显式迁移。
- 先核对 [iOS 静态证据](../../../research/upstream-localization/2026-12-19-ios-loader.md)。仅在精确的当前内置语言符号和类型已核实时实现 `replace` 匹配。缺少证据时解析并校验该字段，记录尚未验证的 IPA 元数据和运行时匹配缺口。
- 交付双平台基础 ZIP，包含两份库、MIT 许可证、使用说明和 SHA-256 校验文件。另生成逐语言便携 ZIP。自动化从获准上游发行版读取资源，保存对应许可、署名、来源及适用的非商业说明。支持指定标签和本地离线输入。第三方译文、字体、游戏文件和日志不入库。
- 增加 GitHub Actions 手动及 `v*` 标签工作流，在 macOS 构建、测试和打包，上传 ZIP 工件。只有标签推送可将 ZIP 附加到 GitHub Release。

## 获准来源

以下许可范围于 2026-12-19 确认。文本与字体分别核对，无法确认再分发许可的字体从包中省略并报告。

| 包 | 上游 | 译文及字体许可 |
| --- | --- | --- |
| `zh-CN` | [LocalizeLimbusCompany/LocalizeLimbusCompany](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany) | CC BY-NC-SA 4.0。更纱黑体使用 SIL OFL 1.1 |
| `zh-Hant` | [LimbusTraditionalMandarin/storyline](https://github.com/LimbusTraditionalMandarin/storyline) | `Hant.zip` 按 `LICENSE-CONTENT` 使用 CC BY-NC-SA 4.0。`SarasaGothicTC-Bold.ttf` 使用 SIL OFL 1.1 |
| `es` | [Dreams-Office/LimbusCompanySpanishTranslationTeam](https://github.com/Dreams-Office/LimbusCompanySpanishTranslationTeam) | `LCSTT-*.zip` 译文使用 MIT |
| `pt-BR` | [Eike-Felipe/CLT-District_Limbus-Brasil](https://github.com/Eike-Felipe/CLT-District_Limbus-Brasil) | 译文使用 MIT。仅在确认字体自身许可后可包含 `.otf` |

拒绝缺少 `LICENSE` 的 `Divine-Company/DivineCompany_RussianTranslationDepartment`、`Eden-Office/LimbusCompanyBusFR`、`stlinx/LocalizeLimbusTH`、`Kiroinotcool/THE-KAZIKE-TEAM-LIMBUS` 和 `louzhee/LocalizeLimbusIT`。其他来源需另行审核。禁止操作玩家的游戏安装或登录数据、修改游戏代码或 `IsRunning`、推送和发布。沿用项目约定的客户端保护及网络边界。

## 取舍与风险

配置使多个语言目录可共用一份动态库，路径由所有者明确选择。结构校验无法判断译文完整性或渲染覆盖率。可变的上游发行版可能改变目录或许可，打包遇到无法确认的内容范围时需报错。未核实的游戏语言接口和真机时序独立记录，保留原有的精确构建门禁与注册复查。

## 验收

- [x] 校验配置缺失、错误类型、路径穿越、链接、字体省略及两种字体格式。保留文件、JSON、限额、游戏构建检查及可恢复性。
- [x] 双平台产物和基础 ZIP 路径正确。四个获准包可按相同布局解包，含 `replace: "EN"` 和各自的许可、署名与来源。无许可及穿越输入被拒绝。
- [x] `python3 -m unittest tests/test_package.py`、Markdown 链接及方案事件检查、工作流 YAML 解析通过。工作流手动运行只上传工件，标签分支有单独的发布权限和条件。
- [x] 在可访问的 Apple Silicon Mac 上执行 `make test DOCUMENTS=…`，独立确认双平台构建和宿主校验。记录尚未确认的 `replace` 查找和真实游戏行为。

## Progress

2026-12-19 在 Apple Silicon、Xcode SDK 27.3 的隔离目录构建两份 arm64 dylib。`vtool` 确认 MACCATALYST 和 IOS 平台及 15.0 部署目标，`otool -D` 确认 `@rpath/LimbusL10n.dylib`。在线生成基础 ZIP 和四份便携 ZIP，核对 SHA-256，四个语言包均通过 Catalyst 宿主资源校验。西语上游的 16 个非关键空 JSON 占位对象在打包时省略。简中 TTF 与独立葡语 OTF 验证输入分别通过 `make test DOCUMENTS=…`。葡语 OTF 只用于隔离验证，便携包省略了西语和葡语的未核实字体。

Python 离线打包单测、Markdown 链接与方案事件、YAML 解析和 `actionlint` 通过。当前仍缺少活动内置语言读取接口的 IPA 元数据和签名证据，非空 `replace` 仅校验并阻止自动注册。Unity 真实游戏注册、无字体显示和回退、iOS 设备加载以及 GitHub Actions 实际运行仍待独立验证。

2026-12-19 复核同一 IPA 的 [内置语言接口和启动顺序](../../../research/upstream-localization/2026-12-19-ios-active-language.md)。非空 `replace` 等待 `GlobalGameManager._initByAwaken`，按 `get_Lang` 的 `KR`、`EN` 或 `JP` 完整匹配。匹配忽略大小写，未就绪、无法读取或未知值时停止注册。保留精确游戏构建门禁。

Kotone 上以 Xcode SDK 27.3 和 [Source Sans 3 3.052R](https://github.com/adobe-fonts/source-sans/tree/3.052R) 的 TTF、OTF 各运行一次 `make test DOCUMENTS=…`，双平台产物、17 个构建标识用例、13 个语言匹配用例和资源边界验证通过。`vtool` 和 `otool -D` 确认平台与安装名。`python3 -m unittest tests/test_package.py`、Markdown 链接与方案事件、发布工作流 YAML 和 `actionlint` 均通过。校验了基础 ZIP 内的清单，以及发布正文对五个测试 ZIP 生成的 SHA-256。真实游戏启动注册和早期缓存覆盖、iOS 设备以及 GitHub Actions 实际发布仍待验证。
