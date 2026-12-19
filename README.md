# LimbusL10n-dylib

为 iOS 和 PlayCover 上的《边狱巴士》加载自定义语言包。

[![最新正式版本](https://img.shields.io/github/v/release/kmou424/LimbusL10n-dylib)](https://github.com/kmou424/LimbusL10n-dylib/releases/latest)
[![MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

## 快速上手

1. 退出游戏，从 [Releases](https://github.com/kmou424/LimbusL10n-dylib/releases) 下载对应语言的便携 ZIP 并解压。可选正式版本或 `rolling` 预发布，后者打包最新稳定库和最新上游语言包。
2. 备份已有的 `Documents/LimbusL10n`，把包内的 `Documents/LimbusL10n` 复制到游戏容器的 `Documents`。
3. 使用已有的 dylib 加载环境。PlayCover 选择 `PlayCover-MacCatalyst-arm64/LimbusL10n.dylib`，iOS 选择 `iOS-arm64/LimbusL10n.dylib`。
4. 将游戏语言切换为英文并重启。便携包默认替换英文。恢复原文时，退出游戏，禁用库并移走添加的 `LimbusL10n` 目录，再启动游戏。

## 语言包

| ID | 上游 | 译文许可 |
| --- | --- | --- |
| `zh-CN` | [都市零协会](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany) | CC BY-NC-SA 4.0 |
| `zh-Hant` | [Limbus Traditional Mandarin](https://github.com/LimbusTraditionalMandarin/storyline) | CC BY-NC-SA 4.0 |
| `es` | [Dreams Office 西语组](https://github.com/Dreams-Office/LimbusCompanySpanishTranslationTeam) | MIT |
| `pt-BR` | [CLT District 巴西葡语组](https://github.com/Eike-Felipe/CLT-District_Limbus-Brasil) | MIT |

简中和繁中译文限非商业用途。许可、署名和来源随包存放在 `THIRD_PARTY_LICENSES/`。

## 配置 `config.json`

便携包已预设配置。手动安装时，在 `Documents/LimbusL10n/LimbusCompany_Data/Lang/` 下放入语言目录，并在 `Documents/LimbusL10n/` 下创建 `config.json`。

```json
{
  "target": "my-pack",
  "font": "Font/Context/MyFont.otf",
  "replace": "EN"
}
```

`target` 是语言目录名。`font` 是语言目录内的可选字体路径，`replace` 可指定要替换的基础语言 `EN`、`JP` 或 `KR`。

> [!NOTE]
> 仅在 `com.ProjectMoon.LimbusCompany` 中启用。已验证基线为游戏 `1.121.1`（构建 `1`）。其他构建会记录兼容性警告并尝试加载。

## 构建

在安装了完整 Xcode 的 Apple Silicon Mac 上运行 `make`，生成 iOS 和 Mac Catalyst 的 arm64 动态库。独立宿主验证运行 `make test DOCUMENTS="/绝对路径/Documents"`。

<a name="打包"></a>

[项目文档](docs/README.md)
