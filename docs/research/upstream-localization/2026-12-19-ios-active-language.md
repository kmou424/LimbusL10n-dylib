# iOS 1.121.1 内置语言与注册时序

[主题索引](README.md) · 观察日期 2026-12-19

## 样本与复核

在 Kotone 的下载目录只读核对所有者提供的 `com.ProjectMoon.LimbusCompany_v1.121.1_und3fined.ipa`。SHA-256 为 `1fbc2ff926ffbe74db89279f0ba596c16d455552a6a4d006bf4d552dc3d9bef5`。`Info.plist` 确认为 `com.ProjectMoon.LimbusCompany`、`1.121.1`、构建 `1`。分析目录仅提取 `Data/Managed/Metadata/global-metadata.dat`（SHA-256 `4d80cdea1ccad4e5ad798ed3b77e1575d5d7121a77131df2bbee2ed00389b586`）及 `Frameworks/UnityFramework.framework/UnityFramework`（SHA-256 `22e41ec34cdccebe8202212deddfb09af18ca6d439a3d3a285e26ae163109b4e`）。未运行游戏或读取用户配置。

沿用[原加载器调查](2026-12-19-ios-loader.md)的 v39 元数据解析方式。`Assembly-CSharp.dll` 的 arm64 生成模块位于 `0xa5b7748`，token 低 24 位减一索引表项。`Il2CppMetadataRegistration` 的类型和字段偏移表分别位于 `0xa95c540` 和 `0xacea2c8`。解码 Mach-O 链式重定位后，以 `llvm-objdump --disassemble --start-address=… --stop-address=…` 核对函数，使用 `llvm-nm -gU` 检查实际导出。地址只用于核对这份二进制。[Cpp2IL 元数据定义](https://github.com/SamboyCoding/Cpp2IL/tree/development/LibCpp2IL/Metadata) · [Unity IL2CPP API 签名参考](https://github.com/MlgmXyysd/libil2cpp/blob/master/libil2cpp/Unity_6000.0/6000.0.0b11/il2cpp-api-functions.h)

## 语言来源

| 证据 | 观察 |
| --- | --- |
| `GlobalGameManager.get_Instance`（`0x0601af07`，`0x2a2b30c`） | 空命名空间中的静态无参 getter，返回 `GlobalGameManager`。读 `_instance`，不创建实例。 |
| `GlobalGameManager.get_Lang`（`0x0601af08`，`0x2a2b388`） | 无参实例 getter，返回空命名空间的 `LOCALIZE_LANGUAGE`。经 `Singleton<LocalSave.LocalPlayerPrefsManager>.get_Instance` 读取 `_optionData` 对象的 `_language`，与 `LocalSave.LocalGameOptionData.GetLanguage`（`0x2fb4328`）字段一致。选项为空时 getter 抛出异常。 |
| `LOCALIZE_LANGUAGE`（`0x02005351`） | `value__` 底层为 `System.Int32`。元数据中的有符号压缩常量 `00 02 04 06` 分别解码为 `KR = 0`、`EN = 1`、`JP = 2`、`NONE = 3`。`NONE` 不代表可替换的内置语言。 |
| `CustomLocalizeManager.GetDefaultLangWhenCustom`（`0x317fa20`） | 恒返回 `EN`（1）。`Get`（`0x317f8d0`）读取自定义结果。 |
| `TextDataManager`、`TextDataSet.LoadLocal`（`0x2a5b57c`） | `TextDataManager` 继承自 `Singleton<TextDataSet>`，只声明构造函数。`GlobalGameManager.Awake` 取得 `TextDataSet` 实例，通过与 `get_Lang` 相同的选项路径读取 enum，并作为 `LoadLocal` 的 `lang` 参数。元数据中未找到名为 `LocalizeManager` 的精确类型。`RPGSystem.RpgLocalizationManager.ResolveLanguage` 在全局实例存在时调用 `get_Lang`（`0x377c008`）。 |

## 就绪条件与限制

`UnityEngine.Application.get_isPlaying`（`0x8ca6618`）是引擎内部调用的包装。它无需游戏的 `GlobalGameManager` 或本地选项，因此只能作为 Unity 就绪检查。`GlobalGameManager.Awake`（`0x2a2b588`）在 `0x2a2b788` 写入 `_instance`，在 `0x2a2b828` 调用 `LocalPlayerPrefsManager.Initialize`，随后初始化字体（`0x2a2b844`）和本地文本（`0x2a2b8a0`），于 `0x2a2b9b0` 写入实例布尔字段 `_initByAwaken`。`InitializeOption` 在尚未应用语言时按系统语言设置 `_language`，并置 `_isLangSaved`（`0x2fb51d8`–`0x2fb51f4`）。直接读取新建对象会遇到默认零值，单例存在也不能证明语言已经加载。

非空 `replace` 使用加载中 UnityFramework 导出的 `il2cpp_class_from_name`、`il2cpp_class_get_method_from_name`、`il2cpp_class_get_field_from_name`、签名和类型查询、`il2cpp_field_get_value`、`il2cpp_runtime_invoke` 与 `il2cpp_object_unbox`。在主线程等待 `get_Instance` 返回实例且 `_initByAwaken` 为真，然后读取 `get_Lang`。缺少接口、异常、错误类型、超时、`NONE` 或未知枚举值均停止注册。

`TextDataSet` 构造函数在 `0x2a5f578` 创建 `TextDataConverter`，后者在 `0x306019c` 取自定义语言结果。启动时的首次字体初始化及 `LoadLocal` 均早于 `_initByAwaken`，轮询注册可能晚于早期消费者。真实游戏中注册到达时间、后续消费者覆盖及显示仍待验证。
