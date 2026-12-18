# 上游 2026121801 语言资源及 iOS 自定义语言接口调查

[主题索引](README.md)

观察日期：2026-12-19。问题是如何复用都市零协会的简中资源，并确定 PlayCover 中 iOS 版是否有官方支持的加载方式。本次仅在 Linux x86-64 上检查公开资源和公开文档（7-Zip 26.06、Python 标准库、jq、Fontconfig）。未获取游戏、未访问用户账户、未进行 macOS/iOS 客户端运行验证。下载与解包均在仓库之外的临时目录进行，报告保存结构与哈希，无第三方资源副本。

## 已验证观察

### 官方接口及平台边界

1. Project Moon 的 [2025-03-31 自定义语言支持公告](https://store.steampowered.com/news/app/1973530/view/533220039674824263) 宣布从 `1.73.0` 起提供自定义非官方翻译支持。Steam 新闻 API 返回公告正文，明确给出桌面版原文目录 `LimbusCompany_Data/Assets/Resources_moved/Localize/`（`kr`、`en`、`jp`），用户语言包目录 `LimbusCompany_Data/Lang/<语言名称>/`，与原文对应的 JSON 文件名去掉 `KR_`、`EN_`、`JP_` 前缀，字体目录 `Font/`，以及语言选择按钮。公告第 8 步的 [config.json 截图](https://clan.steamstatic.com/images/43587230/6e7677f79fc7bdb7f9e8f3d230f63608d5772e0f.png) 表明 `Lang/config.json` 使用 `lang` 字段指定语言目录名。这是官方桌面机制的历史证据。
2. [2025-04-01 安全更新公告原图](https://clan.steamstatic.com/images/43587230/980a6c966b1588fae458a006beab9801a8223afd.png) 解释该功能旨在让玩家无需修改客户端即可使用其它语言，超出语言文本文件范围的客户端修改可能带来限制或法律后果。[2025-04-04 补充公告](https://store.steampowered.com/news/app/1973530/view/533220673935376937) 的[原图](https://clan.steamstatic.com/images/43587230/6a8edb200d1582d9f98f66a0d69a75dbe344707b.png) 进一步说明删除影响游戏流程的文本可能被视为异常游玩。翻译应保持信息、互动及游戏流程完整。
3. 零协会的 [2026121801 手动安装说明](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany/blob/2026121801/.github/readme/manual-install.md) 和[文档站安装说明](https://www.zeroasso.top/docs/install/install) 均以 Steam 根目录为起点，使用启动页的语言选择按钮选择 `LLC_zh-CN`。其 README 明确称采用官方翻译接口。手动安装说明建议基础语言使用英文以避免字体不一致。零协会自身的[安全性备忘录](https://www.zeroasso.top/docs/translate/safetyIssues) 与[2023 年沟通记录](https://www.zeroasso.top/docs/community/minutes/firstContact/) 对应的是纯翻译及其官方接口实现，不足以证明任何自定义 dylib 或 iOS 适配获官方认可。
4. [App Store](https://apps.apple.com/us/app/limbus-company/id6444112366) 的产品页观察到开发商 Project Moon Co., Ltd.、版本 `1.121.1`、iPhone/iPad 和 English 语言元数据。[PlayCover 官网](https://playcover.io/) 表明它在 Apple Silicon Mac 上运行 iOS 应用。商店语言元数据及 PlayCover 的运行能力均无法证明游戏内部自定义语言功能是否存在。搜索官方公告及上游文档未发现可确认 iOS 使用同一接口的说明。[Steam 社区讨论](https://steamcommunity.com/app/1973530/eventcomments/597396774047496400/?l=english&ctp=3) 中玩家曾推测仅 PC 支持，但该说法不构成官方证据。

公告正文可由新闻 API 复核（只访问公告，不获取客户端）：

```sh
curl -fsSL 'https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/?appid=1973530&count=100&maxlength=0&enddate=1743897600&feeds=steam_community_announcements' |
  jq -r '.appnews.newsitems[] | select(.title | test("Custom Language"; "i")) | {title,contents}'
```

### 实际发行档案

[Latest API](https://api.github.com/repos/LocalizeLimbusCompany/LocalizeLimbusCompany/releases/latest) 返回 `2026121801`（已发布，非预发行），UTC 发布时间 `2026-12-17T17:50:42Z`。对应[发行页](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany/releases/tag/2026121801)、[标签提交](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany/tree/231a8bcfc347273e7769b70ebc4f9f3e2fecaa5a) `231a8bcfc347273e7769b70ebc4f9f3e2fecaa5a`。实际获取三个文件，测得以下大小和 SHA-256，两个发行包哈希均与 GitHub API 的 digest 一致。

| 档案 | 字节 | SHA-256 |
| --- | ---: | --- |
| `LimbusLocalize_2026121801.zip` | 6,212,331 | `ea82502f57b380feae8c19f9927e8f154908143eda48f7ee2c24d95af66fc17c` |
| `LimbusLocalize_2026121801.7z` | 3,004,225 | `6e7f488e73e8c9c5214bdb0f635e4e152a5b88f4e7c8d2af66396aedd8e5931f` |
| `LLCCN-Font.7z` | 9,625,672 | `166961aa6e8aa57c92633dec1200c50c9861b5f4b0c3c9e5a0ea8f49e5a7b24d` |

ZIP 和 7z 的 `7z t` 均成功，分别解出 2,421 个文件，共 24,520,328 字节。`diff -qr zip 7z` 退出 0 且无输出，表示解包后的目录和文件内容一致。ZIP 内无显式目录条目，7z 含 10 个目录条目。实际目录树如下（文件数为各目录直属文件数）。

```text
LimbusCompany_Data/
└── Lang/
    └── LLC_zh-CN/                 954 JSON
        ├── BattleAnnouncerDlg/     69 JSON
        ├── BgmLyrics/              17 JSON
        ├── EGOVoiceDig/            14 JSON
        ├── Info/                    1 JSON + LICENSE
        ├── PersonalityVoiceDlg/   201 JSON
        ├── RPGSystem/             159 JSON
        └── StoryData/            1005 JSON
```

文本包没有 `Font/`、dylib 或 `Lang/config.json`。`Info/version.json` 中 `version` 为数值 `2026121801`，`notice` 为字符串（本版为空）。`Info/LICENSE` 是档案中唯一的非 JSON 文件。

### 文本结构

以 UTF-8（同时兼容 BOM）逐个解析全部 2,420 个 JSON，成功 2,420，失败 0。除 `Info/version.json` 外，另外 2,419 个文件的顶层对象均只有 `dataList` 键。以下仅记录实际结构和类型，不保存译文、剧情或技能内容。

| 样本（相对 `LLC_zh-CN/`） | 观察到的结构 |
| --- | --- |
| `MainUIText.json`、`TutorialMainUIText.json` | `dataList[]` 内 `id` 为字符串，`content` 为字符串 |
| `StoryData/1D101A.json` | `dataList[]` 内 `id` 为数值，`content` 为字符串，按条目附有 `model`、`place`，或 `model`、`teller`、`title` |
| `Skills_personality-01.json` | `dataList[]` 内数值 `id`、数组 `levelList`，其元素含 `level`、`name`、`desc`、`coinlist`，部分 `coinlist` 元素是空对象，部分内含 `coindescs[].desc` |
| `Info/version.json` | 数值 `version` 与字符串 `notice` |

实际样本 `reward-popup-text-ProjectGS.json` 中存在 `{0}` 格式占位符，`Walpu7EventText.json` 中存在 `<color=#22ffe4>` 富文本标签，技能样本有 `[WhenUse]` 和换行。适配过程中应保留原文件层级、文件名、ID 原类型和非文本字段，保持占位符、富文本、换行及技能标记的语义，不假设所有条目都只有 `id/content` 两个字段。现有结果仅证明 JSON 语法及观察到的形状，未对照同版本游戏原文检查覆盖率或每条译文的语义。

### 独立字体与许可

字体包由[标签固定链接](https://raw.githubusercontent.com/LocalizeLimbusCompany/LocalizeLimbusCompany/2026121801/Fonts/LLCCN-Font.7z) 获取，不是本版 Release 的 asset。GitHub [Fonts 目录 API](https://api.github.com/repos/LocalizeLimbusCompany/LocalizeLimbusCompany/contents/Fonts?ref=2026121801) 的该文件 Git blob SHA 为 `6d984f501284e249b97af3c19dc5b05d32a57663`，大小与上述实测一致。`7z t` 成功，归档内有 6 个目录条目及一个文件，结构如下。

```text
LimbusCompany_Data/Lang/LLC_zh-CN/Font/
├── Context/
│   └── ChineseFont.ttf    23,870,096 字节
└── Title/                 空目录
```

实际 TTF 的 SHA-256 为 `a56a06f1af27726bc5def015b61deecbbdf5ae6d954a91b1131d8a17290def35`。`fc-scan` 识别家族为 `Sarasa Gothic SC,更纱黑体 SC`、字重 `Bold`；从 SFNT `name` 表读取版本为 `Version 1.0.29; ttfautohint (v1.8.4)`、PostScript 名称 `Sarasa-Gothic-SC-Bold`，版权包含 Renzhi Li、Inter、Adobe、Google 的声明。零协会 FAQ 仍写 `Font/ChineseFont.ttf`，验收应依据当前档案中实际 `Font/Context/ChineseFont.ttf` 的结构及待测平台行为。

- 译文：文本档案内 `Info/LICENSE` 首行 `Copyright (c) 2024 to now Localize Limbus Company`，许可为 CC BY-NC-SA 4.0（署名、非商业、相同方式共享）。[上游 README](https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany/tree/2026121801) 与[第三方使用备忘录](https://www.zeroasso.top/docs/translate/thirdpartyusage) 同样注明该许可。针对部分商业移动端产品的另行授权不能推定适用于本项目。参阅[许可证](https://creativecommons.org/licenses/by-nc-sa/4.0/deed.zh-hans)。
- 字体：独立字体包无单独 LICENSE 文件，TTF `name` 表的字体身份及版权与更纱黑体一致。该字体上游 [v1.0.29 LICENSE](https://github.com/be5invis/Sarasa-Gothic/blob/v1.0.29/LICENSE) 为 SIL Open Font License 1.1，要求再分发包含版权与许可，禁止单独售卖字体，衍生字体须遵守保留字体名等条件。尚未将 TTF 与字体作者发布的二进制逐字节比较，不能据此认定其未经修改。字体与译文的许可应独立处理。
- [零协会开发者须知](https://www.zeroasso.top/docs/devNotes) 要求开发者使用 GitHub 获取文本资源及版本，并从 GitHub 获取更纱黑体；使用零协会主服务器下载链接和 API 需另行沟通。项目本轮仅引用上游资料，不再分发资源，也尚未确定自有代码的授权条款。

### 复核步骤

先在空的临时目录下载公开资源，保持与游戏及项目目录隔离。以下命令复现本次资源检查，`7z`、`jq`、`fc-scan` 需预先可用。

```sh
base='https://github.com/LocalizeLimbusCompany/LocalizeLimbusCompany/releases/download/2026121801'
curl -fsSL "$base/LimbusLocalize_2026121801.zip" -o LimbusLocalize_2026121801.zip
curl -fsSL "$base/LimbusLocalize_2026121801.7z" -o LimbusLocalize_2026121801.7z
curl -fsSL 'https://raw.githubusercontent.com/LocalizeLimbusCompany/LocalizeLimbusCompany/2026121801/Fonts/LLCCN-Font.7z' -o LLCCN-Font.7z
sha256sum LimbusLocalize_2026121801.zip LimbusLocalize_2026121801.7z LLCCN-Font.7z
7z t LimbusLocalize_2026121801.zip
7z t LimbusLocalize_2026121801.7z
7z t LLCCN-Font.7z
7z x -ozip LimbusLocalize_2026121801.zip
7z x -o7z LimbusLocalize_2026121801.7z
7z x -ofont LLCCN-Font.7z
diff -qr zip 7z
7z l LLCCN-Font.7z
fc-scan --format '%{family}\n%{style}\n' font/LimbusCompany_Data/Lang/LLC_zh-CN/Font/Context/ChineseFont.ttf
sha256sum font/LimbusCompany_Data/Lang/LLC_zh-CN/Font/Context/ChineseFont.ttf
```

JSON 检查可用 Python 标准库从临时目录运行，预期输出 `2420 2419`，语法或结构有误时退出非零。

```python
from pathlib import Path
import json

root = Path('zip/LimbusCompany_Data/Lang/LLC_zh-CN')
files = list(root.rglob('*.json'))
data_list_count = 0
for file in files:
    obj = json.loads(file.read_text(encoding='utf-8-sig'))
    if file == root / 'Info/version.json':
        assert obj == {'version': 2026121801, 'notice': ''}
    else:
        assert set(obj) == {'dataList'}
        assert isinstance(obj['dataList'], list)
        data_list_count += 1
print(len(files), data_list_count)
```

## 未解决假设与本地验证输入

- 目标环境是用户已有的 Apple Silicon Mac、macOS 和 PlayCover。需要实际版本号、游戏版本/构建号和可在常规应用界面查看的 bundle identifier；本次没有用户游戏安装实例，App Store 版本并非本地构建证据。
- 首先记录未启用本地化时的启动页、语言设置及基础语言。确认是否出现官方自定义语言选择入口，检查该版本的官方文档或可公开使用的语言资源位置，记录发现或未发现及截图。判断官方文件接口在 iOS 是否可用。
- 需要用户合法取得的匹配版本文本档案、独立字体、校验值和可恢复的本地测试状态。仅通过明确支持的功能提供测试资源，观察实际注册、读取及字体渲染行为。保留授权的正常途径下的脱敏日志和截图，不归档账户、游戏文件或客户端敏感信息。
- 未知项包括 iOS 是否编入桌面接口、是否允许客户端通过公开路径读取用户语言包、是否支持 `Font/Context`、基础语言及缺失/无效文本的回退粒度。即使环境能加载 dylib，也无法据此确认该机制存在或获许可。没有明确支持的途径时，应暂停该实现方向并记录证据。
- 对应的本地文本、字体、错误回退和可撤销性验收列于[待审方案](../../proposals/proposed/2026-12-19-playcover-localization/proposal.md)。本报告未声称这些验收已经通过。
