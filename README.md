# LimbusCN

面向通过 PlayCover 在 Apple Silicon Mac 上游玩的《边狱巴士》（Limbus Company）iOS 版的简体中文本地化项目。目标是在已有 dylib 加载环境的前提下，评估并实现仅服务于本地化的适配能力，优先利用游戏官方提供的自定义语言功能，复用都市零协会（Localize Limbus Company）的译文和对应字体。

**当前状态：调研与方案待审。** 已建立项目文档并检查上游语言包 `2026121801`。iOS 版的自定义语言功能、字体加载及回退行为仍需通过用户已有的 PlayCover 环境验证。目前无 dylib 实现、可安装产物或已验证的 iOS 兼容性。

## 项目文档

- [文档索引](docs/README.md)
- [上游语言包及平台可行性调研](docs/research/upstream-localization/README.md)
- [首份待审的本地化方案](docs/proposals/proposed/2026-12-19-playcover-localization/proposal.md)
- [开发约定](AGENTS.md)

## 上游与许可

感谢 [都市零协会](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany) 的汉化工作和 [Sarasa Gothic（更纱黑体）](https://github.com/be5invis/Sarasa-Gothic) 的字体工作。本仓库仅保存自有文档，第三方游戏、译文、字体及其归档由使用者自行从授权来源取得。零协会译文适用 CC BY-NC-SA 4.0，更纱黑体适用 SIL OFL 1.1。具体资源版本、证据与边界见[调研记录](docs/research/upstream-localization/README.md)。

LimbusCN 为独立的本地化研究项目。未来实现和资源分发须在明确授权与许可范围内进行。
