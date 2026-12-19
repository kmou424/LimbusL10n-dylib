# LimbusL10n-dylib

为 PlayCover 3.1.0 上的《边狱巴士》iOS `1.121.1`（构建 `1`）提供自定义语言包加载。需要已有的 dylib 加载环境。支持原有简中资源以及同结构的其他语言包。

## 构建

在安装完整 Xcode 的 Apple Silicon Mac 上，从仓库根目录运行 `make`。PlayCover 使用 `build/maccatalyst/LimbusL10n.dylib`，iOS arm64 使用 `build/ios/LimbusL10n.dylib`。两个部署目标均为 15.0。

### 打包

- `make package VERSION=v0.1.0` 构建并打包两份库。已有库时，可在 Linux 或 macOS 上运行 `make package-only VERSION=v0.1.0`。省略 `VERSION` 时使用 Git 短哈希。
- `VERSION=v0.1.0 python3 scripts/package.py --pack all` 额外打包 `zh-CN`、`zh-Hant`、`es` 和 `pt-BR`。将 `all` 换为单个 ID 可用 `--tag` 指定上游发行标签，默认使用最新发行版。在线打包简中和繁中字体需要 `7zz` 或 `7z`。
- 离线使用 `--pack <ID> --pack-dir <目录>`。目录内放置原版解压后的语言树和 `THIRD_PARTY_LICENSES/` 下从相应上游标签获取的许可证原件。`--pack all --pack-dir <目录>` 从按 ID 命名的子目录读取。离线模式只打包文本。各包所需文件名、许可哈希和来源见[许可目录](scripts/packs.json)。许可字节变化时重新审核来源后更新目录。

脚本使用 Python 3.7 或更新版本。基础 ZIP 为 `build/packages/LimbusL10n-dylib-<版本>.zip`，各便携包另加 `-<ID>` 后缀。每份 ZIP 均含两种库、`LICENSE`、`README.txt` 和 `SHA256SUMS`。解压后按平台选用 `PlayCover-MacCatalyst-arm64/LimbusL10n.dylib` 或 `iOS-arm64/LimbusL10n.dylib`，并在解压目录运行 `shasum -a 256 -c SHA256SUMS`（macOS）或 `sha256sum -c SHA256SUMS`（Linux）。便携包省略短小的非关键空 JSON 对象 `{}`，译文文件按原字节打包。脚本逐包原子写入，单包失败时保留该包先前的有效 ZIP。

正式版本使用 SemVer 标签 `v<major>.<minor>.<patch>`，首版为 `v0.1.0`。GitHub Actions 将完整标签作为 `VERSION`。Release 正文列出 ZIP 的 SHA-256，解压后可用归档内的 `SHA256SUMS` 逐文件校验。[发布规则](docs/reference/README.md#发布版本)

## 使用与恢复

1. 退出游戏。将便携包的 `Documents/LimbusL10n` 复制到游戏容器的 `Documents`。手动准备语言包时，将语言目录放在 `Documents/LimbusL10n/LimbusCompany_Data/Lang/` 下，并在 `Documents/LimbusL10n/config.json` 中指定目录名。旧版 `Documents/LimbusCN` 的语言树需自行迁移，并新建配置。已有同名目录先移走备份。
2. 下面示例选择 `my-pack`，省略 `font` 时使用无自定义字体的注册路径。需要自定义字体时填相对于 `Lang/my-pack/` 的路径，例如 `"font": "Font/Context/MyFont.otf"`。便携包写入 `"replace": "EN"`，游戏基础语言为英文时才注册。需要变更基础语言时，在游戏中选择英文后重启。省略 `replace` 或设为 `null`、空字符串可取消语言限制。[配置与校验契约](docs/reference/README.md#本地资源)

   ```json
   {
     "target": "my-pack"
   }
   ```

3. 通过已有环境在游戏启动时加载库。`LimbusL10n: language registered` 表示 Unity 确认了自定义结果。`disabled:` 表示游戏标识、版本或构建未匹配，`resources rejected` 会给出资源失败原因，`active game language unavailable` 表示无法确认基础语言，`does not match replace=` 表示游戏使用其他基础语言，`Unity localization unavailable` 表示 Unity 注册未通过。运行中保持资源不变。出现异常时退出游戏，禁用库，移走自己添加的 `LimbusL10n` 目录并重启。

## 独立验证

在安装完整 Xcode 的 Apple Silicon Mac 上，以临时目录模拟 `Documents`，按上述层级准备语言包，运行 `make test DOCUMENTS="/绝对路径/Documents"`。Catalyst 宿主加载动态库，检查游戏构建、基础语言匹配、资源、链接、格式、限额和禁用恢复。离线打包单测为 `python3 -m unittest tests/test_package.py`。条件注册发生在游戏加载语言后，早期文本和字体可能已经缓存。游戏启动时序、实际渲染及缺失条目回退仍需真实游戏验证。[iOS 静态证据](docs/research/upstream-localization/2026-12-19-ios-active-language.md)

## 许可与上游

本项目软件使用 [MIT License](LICENSE)。便携包中的第三方译文和字体适用各自许可，详见归档中的 `THIRD_PARTY_LICENSES/`。简中和繁中译文适用 CC BY-NC-SA 4.0，限非商业用途。归档的更纱黑体适用 SIL OFL 1.1。西语和巴西葡语译文适用 MIT，未单独核实许可的原包字体已省略。Git 仓库仅保留许可、来源和打包规则。[获准的上游项目](docs/proposals/proposed/2026-12-19-limbus-l10n-dylib/proposal.md#获准来源)

[文档索引](docs/README.md) · [开发约定](AGENTS.md)
