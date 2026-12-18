# 放宽本地语言包校验并限定受支持的游戏构建

Accepted: 2026-12-19

依据所有者明确批准的三项书面范围执行。此前[本地化方案](../../proposed/2026-12-19-playcover-localization/proposal.md)保留为历史实施记录，本次仅更新资源验收与游戏构建门禁，并补充纯资源研究。

## 范围与取舍

- 保留 `Documents/LimbusCN/LimbusCompany_Data/Lang/LLC_zh-CN`。以关键文件、目录、JSON 结构、字体有效性、路径安全及有界扫描作为验收。`2026121801` 原版、同结构更新及正常译文编辑均可通过。移除固定文本版号、文件数、总字节和整包摘要匹配。验证通过仅说明结构和可读性，来源和译文质量由用户另行核对。
- 在查找 Documents 或 Unity 前按集中维护的列表匹配 bundle identifier、短版本和构建号。当前唯一组合为 `com.ProjectMoon.LimbusCompany`、`1.121.1`、`1`。缺失、无效或未列明的标识及版本均停用，并记录原因。源码和文档说明未来加入构建所需证据。
- 依据既有静态证据和官方公开资料，复核 iOS 是否有无需动态库、客户端修改或下载缓存改动的纯资源入口。把可证实的范围及未验证项记录于调研主题。
- Unity 注册、游戏逻辑、账户、保护和网络行为维持现有项目边界。排除游戏安装、启动、用户容器修改、客户端或下载缓存修改、加载方式变更及发布。第三方资源留在仓库之外。

保留固定摘要可以确认同一参考档案，但会拒绝内容正常的更新。以结构和限额校验取代摘要，同时保留上游来源和校验值供用户独立核对。游戏构建继续逐一批准，因为资源外观无法证明内部接口兼容。

## 验收

- [x] 在 Kotone 的独立临时目录以 Xcode 构建 iOS 和 Catalyst arm64 库。Catalyst 独立宿主验证真实零协会原包，以及另一版或明确标记的模拟更新（增文件、改版号、改译文）。
- [x] 验证损坏 JSON、缺失关键文件、链接、异常字体、资源限额、禁用恢复及游戏身份与版本边界。记录宿主与真实游戏验证的区别。
- [x] 更新 README、包内说明、接口及设计索引，核对文档路径、状态和调研证据。对两份库验平台、核哈希，回传至忽略的本地构建目录，保留验收 ZIP，清理临时目录。记录未验证的运行时行为。

## Progress

2026-12-19 在 Kotone 的隔离目录用 Xcode 27.3（27C47）执行 `make -j2 -B test DOCUMENTS=…`。先按发布 SHA-256 核对零协会 `2026121801` 文本 ZIP 和独立字体，再合并到测试 Documents。额外以相同字体配合真实 `2026121701` 文本 ZIP 验证，后者的 SHA-256 为 `a59b24929479c3264b772050653d7c33a8cc4016ef3e47cc5d518f445fc9cf1d`。两份原版和同时改版号、改译文及增文件的模拟版均被 Catalyst 宿主接受。最终宿主的两版原包首轮校验分别为 443.2 和 395.7 毫秒，模拟版一次校验为 140.2 毫秒。

17 组身份、版本及构建判定通过，独立宿主实际启动诊断为缺少有效标识。四个关键文件的缺失、链接、错误内容，目录与硬链接、损坏 JSON、异常及单字节损坏字体、四种资源限额和停用后恢复均通过。`file` 和 `xcrun vtool -show-build` 确认两份库为 arm64，分别使用 MACCATALYST 与 IOS，最低版本 15.0。

`make package VERSION=acceptance-20261219` 生成验收包。远端使用 `python3 -m zipfile -t`、`unzip`、`shasum -a 256 -c SHA256SUMS` 和 `cmp` 核对成员、说明与原库。回传后 `sha256sum -c`、`unzip -t` 和 `cmp` 再次通过。远端临时目录已清理，本地保留如下文件。

| 本地产物 | SHA-256 |
| --- | --- |
| `build/acceptance-20261219/maccatalyst/LimbusCN.dylib` | `425e259a03f3bdc6ba2692e002faa346cdeaac55d30dff30c993a614bbdb38c1` |
| `build/acceptance-20261219/ios/LimbusCN.dylib` | `8a306574aad59fb45de3ec91441d66570fc3a0b4e63da883a15e5f4e1f4557df` |
| `build/packages/LimbusCN-acceptance-20261219.zip` | `1bff5a417d2a520fbba9f5d902706c2f047453765ee2c6a0702ffe15a963ba87` |

[纯资源复核](../../../research/upstream-localization/2026-12-19-ios-resource-only.md)未找到可核实的 iOS 导入入口。真实游戏启动、Unity 注册、译文和字体显示以及 iOS 设备加载仍在验收范围之外。源码与方案由主控本地提交后归档。
