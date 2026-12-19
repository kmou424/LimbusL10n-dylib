# LimbusL10n-dylib

为 iOS 和 PlayCover 上的《边狱巴士》加载自定义语言包。

[![MIT License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Latest Release](https://img.shields.io/github/v/release/kmou424/LimbusL10n-dylib?label=Latest%20Release)](https://github.com/kmou424/LimbusL10n-dylib/releases)
![Platforms: iOS & macOS (PlayCover)](https://img.shields.io/badge/Platforms-iOS%20%26%20macOS%20%28PlayCover%29-lightgrey.svg)

## 玩家快速上手

1. 从 [Releases](https://github.com/kmou424/LimbusL10n-dylib/releases) 下载对应语种的 ZIP，例如 `LimbusL10n-dylib-<版本>-zh-CN.zip`，解压后退出游戏。
2. 将包内的 `Documents/LimbusL10n` 复制到游戏容器的 `Documents` 内。已有同名目录时先移走备份。
3. 通过已有的 dylib 加载环境选择对应库，在游戏启动时加载。

   | 平台 | 包内路径 |
   | --- | --- |
   | Apple Silicon Mac（PlayCover） | `PlayCover-MacCatalyst-arm64/LimbusL10n.dylib` |
   | iOS arm64 | `iOS-arm64/LimbusL10n.dylib` |

4. 便携包默认替换英文。若游戏当前使用其他语言，切换为英文后重启。日志出现 `LimbusL10n: language registered` 表示游戏已接受语言包。
5. 恢复原文时，退出游戏、禁用 dylib、移走自己添加的 `LimbusL10n` 目录，再启动。游戏运行期间请保持资源文件不变。

## 便携语言包

| 包 ID | 上游 | 译文许可 | 包内字体 |
| --- | --- | --- | --- |
| `zh-CN` | [都市零协会](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany) | CC BY-NC-SA 4.0 | 更纱黑体简中版，SIL OFL 1.1 |
| `zh-Hant` | [Limbus Traditional Mandarin](https://github.com/LimbusTraditionalMandarin/storyline) | CC BY-NC-SA 4.0 | 更纱黑体繁中版，SIL OFL 1.1 |
| `es` | [Dreams Office 西语组](https://github.com/Dreams-Office/LimbusCompanySpanishTranslationTeam) | MIT | 未包含，原包字体的再分发许可尚未核实 |
| `pt-BR` | [CLT District 巴西葡语组](https://github.com/Eike-Felipe/CLT-District_Limbus-Brasil) | MIT | 未包含，原包字体的再分发许可尚未核实 |

缺少 `LICENSE` 且无法核实再分发许可的仓库不打包。简中和繁中译文限非商业用途，各包的第三方许可、署名和来源见 `THIRD_PARTY_LICENSES/`。本项目软件使用 MIT License。[获准来源](docs/proposals/proposed/2026-12-19-limbus-l10n-dylib/proposal.md#获准来源) · [MIT License](LICENSE)

## 配置 `config.json`

发布的便携包已配好 `Documents/LimbusL10n/config.json`。手动安装时，将语言目录放在 `Documents/LimbusL10n/LimbusCompany_Data/Lang/` 下，再创建配置。旧版 `Documents/LimbusCN` 可手动迁移语言树后新建配置。

| 字段 | 用途 |
| --- | --- |
| `target` | 必填，`Lang/` 下的目录名，例如 `my-pack`。 |
| `font` | 选填，相对于 `Lang/<target>/` 的 `.ttf` 或 `.otf` 路径。省略、`null` 或空字符串时不加载自定义字体。 |
| `replace` | 选填，要替换的游戏基础语言，支持与 `EN`、`JP` 或 `KR` 匹配。便携包默认 `"EN"`。手动配置省略、设为 `null` 或空字符串时可用于任意基础语言。 |

```json
{
  "target": "my-pack",
  "font": "Font/Context/MyFont.otf",
  "replace": "EN"
}
```

[配置与资源要求](docs/reference/README.md#本地资源)

## 兼容性与恢复

已验证基线为游戏 `1.121.1`（构建 `1`）。库仅在 bundle ID 为 `com.ProjectMoon.LimbusCompany` 时启用。其他构建会记录警告并尝试通过现有 IL2CPP 接口加载，接口不兼容时停止注册。游戏可能在注册前缓存部分文本和字体，实际显示、缺失条目回退和真机表现仍需在游戏中验证。[游戏构建与检查](docs/reference/README.md#游戏标识与构建)

| `LimbusL10n:` 日志 | 含义与操作 |
| --- | --- |
| `language registered` | 游戏已接受语言包。 |
| `disabled:` | 游戏标识缺失、无效或不匹配。核对加载库的应用。 |
| `warning: untested game version` | 游戏构建未验证，或版本信息缺失、无效。后续日志会给出加载结果。 |
| `resources rejected` | 按日志指出的路径或字段检查语言包和 `config.json`。 |
| `does not match replace=` | 切换到配置指定的游戏基础语言后重启。 |
| `active game language unavailable`、`Unity localization unavailable` | 当前运行时未能完成语言注册。可按快速上手的恢复步骤禁用库。 |

## 开发者

### 构建

在安装完整 Xcode 的 Apple Silicon Mac 上运行 `make`。产物为 `build/maccatalyst/LimbusL10n.dylib` 和 `build/ios/LimbusL10n.dylib`，部署目标均为 15.0。

### 打包

- `make package VERSION=v0.1.1` 构建并生成基础 ZIP。已有两份库时，在 Linux 或 macOS 上运行 `make package-only VERSION=v0.1.1`。省略 `VERSION` 时使用 Git 短哈希。
- `VERSION=v0.1.1 python3 scripts/package.py --pack all` 额外生成四种便携包。将 `all` 换成单个包 ID 后，可用 `--tag` 指定上游标签，默认取最新发行版。在线打包简中和繁中字体需 `7zz` 或 `7z`。
- 离线打包使用 `--pack <ID> --pack-dir <目录>`，提供解压后的上游语言树，并在 `THIRD_PARTY_LICENSES/` 放入同一上游标签的许可证原件。批量使用 `--pack all --pack-dir <目录>` 时按包 ID 建立子目录。离线包只包含文本资源。[许可目录及校验值](scripts/packs.json)

脚本要求 Python 3.7+。ZIP 输出到 `build/packages/`，便携包文件名以 `-<ID>.zip` 结尾。解压后可运行 `shasum -a 256 -c SHA256SUMS`（macOS）或 `sha256sum -c SHA256SUMS`（Linux）。Release 正文提供每个 ZIP 的 SHA-256。

### 测试与发布

- 在 Apple Silicon Mac 上运行 `make test DOCUMENTS="/绝对路径/Documents"`，用临时 Documents 目录模拟游戏容器。独立宿主检查游戏标识、构建警告、基础语言匹配、资源和禁用恢复。
- 运行 `python3 -m unittest tests/test_package.py` 验证离线打包。
- 正式发布使用 SemVer 标签 `v<major>.<minor>.<patch>`。GitHub Actions 将完整标签用作 `VERSION`。[发布规则](docs/reference/README.md#发布版本)

[文档索引](docs/README.md) · [开发约定](AGENTS.md)
