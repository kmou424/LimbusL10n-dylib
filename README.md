# LimbusCN

为 PlayCover 3.1.0 上的《边狱巴士》iOS 1.121.1（构建 1）提供简中本地化 dylib，直接读取都市零协会原版文本和独立字体。需要已有的 dylib 加载环境。

**验证范围**　Apple Silicon 的 Mac Catalyst 测试宿主已加载动态库并读取完整资源。游戏内启动时序、字体回退及各页面显示仍待验证。该版本的 iOS 自定义语言开关固定关闭，部分页面仍受此限制。公开资料和现有静态证据均未确认 iOS 有纯资源导入入口。详见[加载路径与风险](docs/research/upstream-localization/2026-12-19-ios-loader.md)和[纯资源可行性](docs/research/upstream-localization/2026-12-19-ios-resource-only.md)。

## 构建

在安装完整 Xcode 的 Apple Silicon Mac 上，从仓库根目录运行 `make`。PlayCover 使用 `build/maccatalyst/LimbusCN.dylib`。`build/ios/LimbusCN.dylib` 面向 iOS arm64，不能与 Catalyst 产物互换。两个部署目标均为 15.0。

### 打包

- 在安装完整 Xcode 和 Python 3.7 或更新版本的 Apple Silicon Mac 上，从仓库根目录运行 `make package`，构建并打包两份库。
- 已有上述两份库时，可在 Linux 或 macOS 上用 Make 和 Python 3.7 或更新版本运行 `make package-only`。默认从 Git 读取当前提交的短哈希作为版本。

ZIP 写入 `build/packages/LimbusCN-<版本>.zip`。可用 `make package VERSION=0.1.0` 或 `make package-only VERSION=0.1.0` 指定版本，无 Git 元数据时须指定。版本须以英文字母或数字开头，其余字符可使用英文字母、数字、点、短横线和下划线。仅打包时，版本名由调用者负责与输入库对应。

解压后，PlayCover 使用 `PlayCover-MacCatalyst-arm64/LimbusCN.dylib`，iOS 使用 `iOS-arm64/LimbusCN.dylib`。在解压目录运行 `shasum -a 256 -c SHA256SUMS`（macOS）或 `sha256sum -c SHA256SUMS`（Linux）核对两份库，再按 `README.txt` 和下文操作。遇到缺少产物、平台或架构不匹配时，脚本报错退出并保留前次有效 ZIP。

## 使用与恢复

1. 退出游戏。保留原语言设置，建议以英文为基础语言。分别获取[零协会 2026121801 文本](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany/releases/tag/2026121801)（ZIP 或 7z）和[独立字体](https://raw.githubusercontent.com/LocalizeLimbusCompany/LocalizeLimbusCompany/2026121801/Fonts/LLCCN-Font.7z)。从可信来源获取资源，并按该版本的发布记录核对校验值。[已验证档案的哈希](docs/research/upstream-localization/2026-12-19-upstream-release-and-ios.md)
2. 将两个档案合并解压到新的空目录 `LimbusCN`，保留各自的 `LimbusCompany_Data` 层级。已有同名目录先移走保留。把完整目录放入游戏容器的 `Documents`，不要写入 `.app`。检查下面的路径，不需要创建 `config.json`。

   ```text
   Documents/LimbusCN/LimbusCompany_Data/Lang/LLC_zh-CN/
   ├── MainUIText.json
   ├── Info/version.json
   ├── StoryData/1D101A.json
   └── Font/Context/ChineseFont.ttf
   ```

3. 通过已有环境在游戏启动时加载 Catalyst 产物。自动尝试一次注册，无需操作桌面语言菜单。日志 `LimbusCN: language registered` 表示语言管理器确认使用自定义结果。检查主界面、技能说明、剧情与中文标点。游戏运行期间不要移动或编辑资源。
4. `LimbusCN: disabled:` 表示游戏标识、版本或构建超出支持范围，或缺少必需字段。当前仅启用 `com.ProjectMoon.LimbusCompany` `1.121.1`（构建 `1`）。`resources rejected` 会给出资源失败原因，请按日志检查关键文件、JSON、字体和链接。`Unity localization unavailable` 表示本次未能接入 Unity。若显示不完整、乱码或无法启动，退出后禁用该库，移走自己添加的 `LimbusCN` 目录并重启。

同结构的文本更新和正常译文修改可以通过校验。运行时检查结构、JSON、字体和资源限额，译文覆盖、语义和资源来源仍需独立核对。[资源与游戏版本契约](docs/reference/README.md)

## 独立验证

在安装完整 Xcode 和 Python 3.7 或更新版本的 Apple Silicon Mac 上，以临时目录模拟 `Documents`，按上述层级准备资源，运行 `make test DOCUMENTS="/绝对路径/Documents"`。Catalyst 宿主加载动态库并直接调用校验入口，检查游戏版本门禁、原包读取、模拟更新及损坏、缺失、链接、限额和禁用恢复。独立宿主验证覆盖本地校验，iOS 产物验证覆盖构建与平台。Unity 注册和游戏内显示需要真实游戏验证。

[文档索引](docs/README.md) · [方案索引](docs/proposals/README.md) · [开发约定](AGENTS.md)

## 上游与许可

感谢[都市零协会](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany)和[更纱黑体](https://github.com/be5invis/Sarasa-Gothic)。译文适用 CC BY-NC-SA 4.0，字体适用 SIL OFL 1.1。本项目独立于游戏及译文作者，不分发游戏、译文或字体。详见[许可与来源](docs/research/upstream-localization/README.md)。
