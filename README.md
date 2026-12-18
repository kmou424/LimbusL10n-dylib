# LimbusCN

为 PlayCover 3.1.0 上的《边狱巴士》iOS 1.121.1（构建 1）提供简中本地化 dylib，直接读取都市零协会原版文本和独立字体。需要已有的 dylib 加载环境。

**验证范围**　Apple Silicon 的 Mac Catalyst 测试宿主已加载动态库并读取完整资源。尚未在游戏中运行，无法保证启动时序、字体回退或所有页面的显示。该版本的 iOS 自定义语言开关固定关闭，部分页面仍受此限制。内部接口适配未经官方确认，详见[加载路径与风险](docs/research/upstream-localization/2026-12-19-ios-loader.md)。

## 构建

在安装完整 Xcode 的 Apple Silicon Mac 上，从仓库根目录运行 `make`。PlayCover 使用 `build/maccatalyst/LimbusCN.dylib`。`build/ios/LimbusCN.dylib` 面向 iOS arm64，不能与 Catalyst 产物互换。两个部署目标均为 15.0。

### 打包

- 在安装完整 Xcode 和 Python 3.7 或更新版本的 Apple Silicon Mac 上，从仓库根目录运行 `make package`，构建并打包两份库。
- 已有上述两份库时，可在 Linux 或 macOS 上用 Make 和 Python 3.7 或更新版本运行 `make package-only`。默认从 Git 读取当前提交的短哈希作为版本。

ZIP 写入 `build/packages/LimbusCN-<版本>.zip`。可用 `make package VERSION=0.1.0` 或 `make package-only VERSION=0.1.0` 指定版本，无 Git 元数据时须指定。版本须以英文字母或数字开头，其余字符可使用英文字母、数字、点、短横线和下划线。仅打包时，版本名由调用者负责与输入库对应。

解压后，PlayCover 使用 `PlayCover-MacCatalyst-arm64/LimbusCN.dylib`，iOS 使用 `iOS-arm64/LimbusCN.dylib`。在解压目录运行 `shasum -a 256 -c SHA256SUMS`（macOS）或 `sha256sum -c SHA256SUMS`（Linux）核对两份库，再按 `README.txt` 和下文操作。遇到缺少产物、平台或架构不匹配时，脚本报错退出并保留前次有效 ZIP。

## 使用与恢复

1. 退出游戏。保留原语言设置，建议以英文为基础语言。分别获取[零协会 2026121801 文本](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany/releases/tag/2026121801)（ZIP 或 7z）和[独立字体](https://raw.githubusercontent.com/LocalizeLimbusCompany/LocalizeLimbusCompany/2026121801/Fonts/LLCCN-Font.7z)。按[档案哈希](docs/research/upstream-localization/2026-12-19-upstream-release-and-ios.md)核对。
2. 将两个档案合并解压到新的空目录 `LimbusCN`，保留各自的 `LimbusCompany_Data` 层级。已有同名目录先移走保留。把完整目录放入游戏容器的 `Documents`，不要写入 `.app`。检查下面的路径，不需要创建 `config.json`。

   ```text
   Documents/LimbusCN/LimbusCompany_Data/Lang/LLC_zh-CN/
   ├── MainUIText.json
   ├── Info/version.json
   ├── StoryData/1D101A.json
   └── Font/Context/ChineseFont.ttf
   ```

3. 通过已有环境在游戏启动时加载 Catalyst 产物。自动尝试一次注册，无需操作桌面语言菜单。日志 `LimbusCN: language registered` 表示语言管理器确认使用自定义结果。检查主界面、技能说明、剧情与中文标点。游戏运行期间不要移动或编辑资源。
4. 如提示 `expected original`，检查目录层级、版本和解压完整性。资源缺失、内容改变或混入额外文件会拒绝整包。`Unity localization unavailable` 表示未能接入本次运行。若显示不完整、乱码或无法启动，退出后禁用该库，移走自己添加的 `LimbusCN` 目录并重启。无需还原签名包或配置文件。

## 独立验证

以临时目录模拟 `Documents`，按上述层级准备资源，运行 `make test DOCUMENTS="/绝对路径/Documents"`。测试用 Catalyst 宿主加载库、解析 JSON、读取字体和检查字形，另建临时副本验证损坏、缺失、链接、禁用和恢复。宿主不含 Unity。iOS 产物仅检查构建与平台。

[文档索引](docs/README.md) · [实施方案](docs/proposals/proposed/2026-12-19-playcover-localization/proposal.md) · [开发约定](AGENTS.md)

## 上游与许可

感谢[都市零协会](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany)和[更纱黑体](https://github.com/be5invis/Sarasa-Gothic)。译文适用 CC BY-NC-SA 4.0，字体适用 SIL OFL 1.1。本项目独立于游戏及译文作者，不分发游戏、译文或字体。详见[许可与来源](docs/research/upstream-localization/README.md)。
