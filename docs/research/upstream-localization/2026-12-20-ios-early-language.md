# iOS 1.121.1 活动语言的最早可确认时机

[主题索引](README.md) · 观察日期 2026-12-20

## 样本与范围

在 Apple Silicon Mac 上只读检查已安装的 `com.ProjectMoon.LimbusCompany` 1.121.1（构建 1）。使用 `UnityFramework`（SHA-256 `b2e22e315a567749dc8655ac37e99b235bc9cd05814f5a7a0d135d0ddfacf837`）和 `global-metadata.dat`（SHA-256 `4d80cdea1ccad4e5ad798ed3b77e1575d5d7121a77131df2bbee2ed00389b586`）。后者与[上次调查](2026-12-19-ios-active-language.md)的 IPA 元数据一致。检查限于游戏二进制、安装的语言包和已有的启动诊断。

## 已验证观察

| 证据 | 观察 |
| --- | --- |
| `LocalSave.LocalPlayerPrefsManager.get_OptionData`（`0x2fb4f1c`） | 返回 `_optionData`。取值方法不读取磁盘或初始化选项。 |
| `LocalSave.LocalGameOptionData.GetLanguage`（`0x2fb4328`） | 返回 `_language`，类型为 `LOCALIZE_LANGUAGE`。`GlobalGameManager.get_Lang`（`0x2a2b388`）读取同一字段。选项对象不存在时，`get_Lang` 抛出异常。 |
| `LocalSave.LocalPlayerPrefsManager.Initialize`（`0x2fb4f34`）、`InitializeOption`（`0x2fb4f44`） | 初始化例程先构造 `_optionData`，再加载已保存的选项。`_isLangSaved` 为假时才按 Unity 系统语言填写 `_language`（`0x2fb51d8`–`0x2fb51f4`）。仅有选项对象，或读到数值为零，不能证明取到的是游戏实际选择的 `KR`。 |
| 初始化的直接调用 | 在 `__TEXT,il2cpp` 解码指向这两个初始化方法的 AArch64 直接分支，并用 `Assembly-CSharp.dll` 方法表和元数据映射调用点。`Initialize` 的四处调用是 `GlobalGameManager.Awake` 和三个 `LoadStorySceneOnly` 协程。`InitializeOption` 的直接入口来自 `Initialize`。此检查不覆盖间接调用。 |
| `GlobalGameManager.Awake`（`0x2a2b588`） | 正常启动分支在同一方法内写入 `_instance`（`0x2a2b788`），完成选项初始化（`0x2a2b828`），初始化字体（`0x2a2b844`），调用 `TextDataSet.LoadLocal`（`0x2a2b8a0`），最后置 `_initByAwaken`（`0x2a2b9b0`）。选项就绪和第一次字体及文本消费之间没有已核实可供主队列轮询执行的间隔。 |

复核时从 `__TEXT` 的文件支持区间读取上述方法。在 `Assembly-CSharp.dll` 生成模块中以 token 低 24 位减一索引方法表，再从元数据解析类型和字段名。地址仅用于复核该样本。两次安装 `rolling` 简中包后的启动均进入 `GlobalGameManager.Awake did not finish` 分支，耗尽重试后未调用 `get_Lang`。同一条日志涵盖了单例未建立和实例的标志仍为假两种状态。

## 已保存语言的存储入口

`InitializeOption` 在 `0x2fb5088` 调用 `Load<LocalGameOptionData>`。该方法以 `typeof(T).ToString()` 得到键 `LocalSave.LocalGameOptionData`，依次调用 Unity `PlayerPrefs.HasKey`、`PlayerPrefs.GetString` 和 `JsonUtility.FromJson`。元数据中的 `_isLangSaved` 与 `_language` 均标记为 `UnityEngine.SerializeField`，在 JSON 对象中分别为布尔值与整型枚举。枚举值为 `0 = KR`、`1 = EN`、`2 = JP`、`3 = NONE`。

Unity 6000.3 记载 iOS PlayerPrefs 使用应用的 `NSUserDefaults.standardUserDefaults`。在 PlayCover Catalyst 的游戏容器中，针对 `Data/Library/Preferences/com.ProjectMoon.LimbusCompany.plist` 中这个键单独运行 `defaults read-type`，得到 `Type is string`。复核未输出选项内容。[Unity 6000.3 PlayerPrefs 文档](https://docs.unity.com/en-us/engine/6000.3/script-reference/unityengine/playerprefs)

## 结论与未验证项

`get_OptionData` 所返回的运行时对象在同步 `Awake` 内初始化。主线程轮询无法在这次 `Awake` 中取得对象并赶上首批字体和文本加载。使用应用 `NSUserDefaults` 可以提前检查已保存的选择。键缺失、记录无效或 `_isLangSaved` 为假时无法确认活动语言，系统语言只供游戏在尚无保存选择时采用。

便携包仍默认 `replace: "EN"`。在独立 Catalyst 宿主以 Sarasa TTF 和 Source Sans 3 OTF 两种输入运行 `make -j2 test`，均通过 29 个语言用例。带游戏标识和隔离偏好的宿主在 Unity 未加载时即报告语言不匹配。真实启动时机、渲染和 iOS 真机偏好域仍待验证。
