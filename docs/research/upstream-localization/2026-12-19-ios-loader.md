# iOS 1.121.1 自定义语言路径与宿主验证

[主题索引](README.md) · 观察日期 2026-12-19

## 输入与复核方式

只读检查所有者提供的 IPA，SHA-256 为 `1fbc2ff926ffbe74db89279f0ba596c16d455552a6a4d006bf4d552dc3d9bef5`。从 `Payload/LimbusCompany.app/Info.plist` 读得 `com.ProjectMoon.LimbusCompany`、版本 `1.121.1`、构建 `1`。只在隔离目录检查 `Data/Managed/Metadata/global-metadata.dat` 及 `Frameworks/UnityFramework.framework/UnityFramework`。未安装或运行游戏。

按 [Cpp2IL 的元数据头定义](https://github.com/SamboyCoding/Cpp2IL/blob/development/LibCpp2IL/Metadata/Il2CppGlobalMetadataHeader.cs)（2026-12-19 查阅）读取 v39 节表。该文件的方法记录为 32 字节，类型记录为 82 字节。按 `Assembly-CSharp.dll` 的方法 token 低 24 位减一定位模块方法表项。用 Xcode `llvm-objdump -d --start-address=… --stop-address=…` 核对下列 arm64 方法、直接调用和字面量。地址仅为该文件的复核坐标。另核对符号表中的 IL2CPP 导出、类型表、字段标记、参数和返回值。字段赋值语义参考 [Unity IL2CPP Field.cpp](https://github.com/MlgmXyysd/libil2cpp/blob/master/libil2cpp/Unity_6000.0/6000.0.0b11/vm/Field.cpp)（2026-12-19 查阅，参考实现与目标版本可能不同）。

## 静态观察

| 证据 | 观察及影响 |
| --- | --- |
| `CustomLocalizeManager.GetLangDataPath` 0x317e8e4，`CustomDataPath.GetDirectory` 0x317ec40 | `Lang` 与 `Application.dataPath` 经 `Path.Combine`、`Directory.Exists` 检查。该入口没有使用 `Documents`。 |
| `IsRunning` 0x317ea08，`Get` 0x317f8d0 | 前者直接返回 0。后者在缓存未初始化时调用 `SearchResult.GetEmptyInited`，没有调用 `GetByLastSelected`。放入桌面配置无法使这条路径主动加载中文。 |
| `GetByLastSelected` 0x317ef8c，`TryLoadFont` 0x317fb14，`IsUsing` 0x317f7c8 | 字体加载方法保留，参数为路径、采样字号、边距、图集大小及 `out TMP_FontAsset`。默认 78、5，调用点图集为 2048。有效结果同时需要标题和正文字体，原逻辑也存在两槽复用。`_data` 是静态 `SearchResult` 值类型。 |
| `StoryDataParser.GetScriptText` 0x3513c80，`TextDataConverter` 构造函数 0x306004c，RPG 异步加载 0x377c690 | 剧情按 `Get` 和 `IsDataExist` 选择 `CustomDirectory/StoryData/<名称>.json`，不存在时转入基础路径。RPG 读取自定义目录。转换器构造时复制语言结果，过晚注册可能错过已创建的对象。 |
| `FontManagerScriptableObject.SetFallbackFontsByLanguage` 0x306655c，`TextMeshProLanguageSetter.UpdateTMP` 0x306caac，`ProduceAddOn_TextLanguageSetter.ApplyCustomLocalizeFallback` 0x20ec680 | 前者读取自定义结果。后两处还检查 `IsRunning`，因此缓存注册成功也无法保证所有字体路径启用。 |

[PlayCover 3.1.0 Macho.swift](https://github.com/PlayCover/PlayCover/blob/3.1.0/PlayCover/Utils/Macho.swift) 使用 `PLATFORM_MACCATALYST`。据此选择 Catalyst 宿主。版本及包标识匹配时，调查时的适配代码异步检查资源，在主队列等候已加载的 Unity 和 `Application.isPlaying`，约 16 毫秒一次，最多重试 600 次。通过导出 API 调用字体方法，用 `GetEmptyInited` 的装箱副本配置字体、路径、键及有效标志。已有自定义语言时退出，否则提交到 `_data`，`IsUsing` 复查失败时恢复原结果。未改 `IsRunning`、进程代码、原始文件或磁盘配置。当前入口见[设计索引](../../design/README.md)。

## 实测与限制

Apple Silicon、macOS 27.3，Xcode SDK 27.3。按[使用说明](../../../README.md)准备[同版原始 ZIP 和独立字体](2026-12-19-upstream-release-and-ios.md)，复核 SHA-256。合并后 2,422 个文件，共 48,390,424 字节，按原始 ASCII 相对路径升序，对每个路径 UTF-8、零字节及该文件 SHA-256 二进制值依次做 SHA-256，结果 `6d1b2cd3c2c42315dfd49f0fe3e7fc04a366a4585eb7bf736baddfc6bc337c16`。不计空目录和 `.DS_Store`。

- `make test DOCUMENTS=…` 成功。`file` 和 `xcrun vtool -show-build` 确认两份 arm64 dylib，平台分别为 MACCATALYST 和 IOS，最低版本 15.0。Catalyst 宿主 `dlopen` 成功，解析 2,420 个 JSON，CoreText 识别 `Sarasa-Gothic-SC-Bold`，`中文简体龘，A9` 均有字形。
- [边界脚本](../../../tests/resources.sh)在副本上移除、替换、链接 UI、剧情、版本和字体文件，增加额外文件、单字节破坏、禁用及恢复，全部符合预期。另以无 IL2CPP 导出的隔离 Catalyst 进程调用 `activate`，返回 `Rejected`。
- 未运行真实 Unity 注册、字体创建、游戏内语言选择、缺失条目回退、重启和渲染。未验证 iOS 设备加载。`IsRunning` 限制与转换器缓存时序均可能影响覆盖率。内部字段不属于官方公开接口，游戏更新需要重新核对。官方公告及风险见[先前调查](2026-12-19-upstream-release-and-ios.md)。
