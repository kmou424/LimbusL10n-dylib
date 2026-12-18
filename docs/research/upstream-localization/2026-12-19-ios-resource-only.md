# iOS 1.121.1 纯资源导入方式复核

[主题索引](README.md) · 观察日期 2026-12-19

是否能仅放入用户语言资源，在原样 iOS 客户端中使用自定义语言？本次复核既有静态记录、官方公开材料和上游安装文档。研究范围排除客户端、下载缓存及用户容器改动，也未启动游戏。

## 已验证观察

| 来源 | 观察及适用范围 |
| --- | --- |
| Project Moon 2025-03-31 [自定义语言公告](https://store.steampowered.com/news/app/1973530/view/533220039674824263) | 从 1.73.0 起提供自定义翻译支持。安装步骤以桌面 `LimbusCompany_Data` 为起点，使用 `Lang/config.json` 和启动页的语言选择器。公告正文未指定 iOS 导入步骤。 |
| Project Moon 2025-04-17 UTC [1.74.0 字体更新](https://store.steampowered.com/news/app/1973530/view/533221941907030183)、2025-05-02 [加载问题公告](https://store.steampowered.com/news/app/1973530/view/533223210523558175) | 字体公告在同一个桌面 `Lang` 树内增加 `Font/Title` 和 `Font/Context`，并引用首份安装指南。加载问题公告明确标记 Steam。两者均未提供 iOS `Documents`、文件共享、导入菜单或包格式。 |
| Project Moon [2026-12-17 更新](https://store.steampowered.com/news/app/1973530/view/690902472124794682)、[更新后已知问题](https://store.steampowered.com/news/app/1973530/view/370021728263340157)、Apple [美区应用页](https://apps.apple.com/us/app/limbus-company/id6444112366)与 [Lookup](https://itunes.apple.com/lookup?id=6444112366&country=us) | 查看公告及近期新闻 API 返回，未发现新的 iOS 语言包入口。Apple Lookup 实测返回 `com.ProjectMoon.LimbusCompany`、`1.121.1`、`2026-12-17T02:13:51Z`、语言代码 `EN` 和最低 iOS `15.0`。构建号来自既有样本的 `Info.plist`，商店语言元数据无法说明游戏内是否存在导入功能。 |
| Unity 6000.0 的 [`Application.dataPath`](https://docs.unity.com/en-us/engine/6000.0/script-reference/unityengine/application/datapath) 与 [`Application.persistentDataPath`](https://docs.unity.com/en-us/engine/6000.0/script-reference/unityengine/application/persistentdatapath)，Apple [`UIFileSharingEnabled`](https://developer.apple.com/documentation/bundleresources/information-property-list/uifilesharingenabled) | Unity 将原生 iOS 的 `dataPath` 定义为应用包内只读 `Data`，持久化目录指向容器 `Documents`。Apple 文件共享描述的是如何暴露 Documents 文件。即使平台提供对该目录的访问，客户端仍需实现读取、选择或导入。PlayCover 上的实际返回路径本次未运行测量。 |
| [目标构建静态记录](2026-12-19-ios-loader.md) | `com.ProjectMoon.LimbusCompany` `1.121.1`（构建 `1`）的 `GetLangDataPath` 走 `Application.dataPath` 下的 `Lang`，`IsRunning` 恒为假，首次 `Get()` 缓存空结果且没有调用 `GetByLastSelected`。现存 JSON 和字体解析方法只能证明客户端含读取逻辑。两项启动条件使用户仅复制资源或桌面 `config.json` 无法从已知路径激活该构建。 |
| 都市零协会[当前手动安装说明](https://www.zeroasso.top/docs/install/install) | 安装入口仍是 Steam 的「浏览本地文件」和启动页语言按钮。零协会说明对应其桌面发行包，无法佐证 iOS 客户端的导入支持。 |

## 结论与未验证范围

针对已核对的 iOS 构建，暂未发现可支持的纯资源方式。`Documents/LimbusCN` 由本项目的库读取。现有证据表明普通 `Documents` 文件和桌面配置不会触发已知原生入口。此结论限于已查公开来源和目标构建的已记录路径，其他构建、未公开入口、PlayCover 下的实际 `dataPath` 以及游戏运行时仍待验证。未来可用官方 iOS 导入说明，或在授权的原样环境中观察到公开导入入口和实际读取行为，复核此结论。

## 复核方式

在上述公告及官方文档查看平台用词、目录及操作入口。Steam 网页正文由新闻 API 补充核对。对 `appid=1973530` 的 `steam_community_announcements` 取 `count=100`、`maxlength=0`，分别使用 `enddate=1746576000` 和 `1797724799`，检查 `Custom Language` 相关公告及 12 月 17 日更新。后一查询返回从 2026-07-20 到 2026-12-18 的 100 条公告，正文和标题的自定义语言检索未找到 iOS 导入说明。公告可能以图片发布，该检索只覆盖返回的文本及可定位公告，并非官方公告全集。对照前次静态记录表中的 `GetLangDataPath`、`IsRunning` 和 `Get`，以及 Apple Lookup 返回的应用标识和短版本即可复核证据边界。
