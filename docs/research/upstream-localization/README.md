# 上游语言资源与 iOS 可行性

[调研索引](../README.md)

Question: 都市零协会当前语言资源能否通过官方自定义语言机制在 PlayCover 中运行的 iOS 版《边狱巴士》上使用？

Conclusion: Project Moon 公告描述桌面资源机制。针对 iOS 1.121.1（构建 1），该路径使用 `Application.dataPath`，`IsRunning` 恒为假，首次 `Get` 缓存空结果。尚无可核实的 iOS 纯资源入口。旧版 `replace` 在实机等待 `Awake` 初始化超时。现可在 Unity 轮询前读取应用 `NSUserDefaults` 中已保存的语言，独立 Catalyst 宿主已验证拒绝路径。真实游戏注册时机、显示和官方许可仍待确认。

- [2026-12-19 iOS 纯资源方式复核](2026-12-19-ios-resource-only.md) — 官方公告、Unity 路径契约、目标构建的静态证据与结论边界。
- [2026-12-19 iOS 加载路径与宿主验证](2026-12-19-ios-loader.md) — 目标版本方法、平台限制与历史宿主验证。
- [2026-12-19 iOS 内置语言与注册时序](2026-12-19-ios-active-language.md) — 内置语言读取接口、枚举及启动证据。
- [2026-12-20 iOS 活动语言的最早可确认时机](2026-12-20-ios-early-language.md) — PlayerPrefs 键与格式、实机超时、主线程时序和宿主验证。

- [2026-12-19 上游资源和官方接口调查](2026-12-19-upstream-release-and-ios.md) — 当前结论的实测资源证据、公告来源、平台待验证项及复现方法。
