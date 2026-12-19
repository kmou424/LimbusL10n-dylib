# 设计

[文档索引](../README.md)

- [语言适配入口](../../src/LimbusL10n.m)先校验游戏标识，对未验证构建记录警告，再在后台读取配置并检查资源。`replace` 非空时，从应用的 `NSUserDefaults` 读取已保存的基础语言，匹配后才开始主线程 Unity 轮询。主线程从已加载的 UnityFramework 动态检查 IL2CPP 接口，Unity 就绪后尝试注册。配置字体时通过游戏字体加载器填充两个字体槽，省略字体时沿用空结果的字体槽。写入后检查 `IsUsing()`，检查失败时还原先前的自定义结果。[输入与失败条件](../reference/README.md) · [语言设置的存储与时序证据](../research/upstream-localization/2026-12-20-ios-early-language.md)
- [打包入口](../../scripts/package.py)检查双平台 Mach-O，按获准来源和已审核许可摘要生成便携包。发行档案在临时目录读取，语言 ZIP 的成员从已检查的输入直接流入输出，各 ZIP 完成后原子替换。[打包操作](../reference/README.md#本地打包) · [许可目录](../../scripts/packs.json) · [发布工作流](../../.github/workflows/release.yml)

按当前职责与流程索引设计，说明入口、组件、状态迁移、依赖及失败处理。理由链接[决策](../adr/README.md)，未交付工作链接[方案](../proposals/README.md)。

沿当前系统跟踪一次成功和失败路径，任一路径变化时修正文档。
