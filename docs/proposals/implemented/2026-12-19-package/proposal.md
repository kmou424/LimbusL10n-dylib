# 为两种动态库提供一键打包

Accepted: 2026-12-19

依据所有者本次书面授权，在 `main` 自主开发并本地交付打包入口。范围仅含现有自有构建产物。

## 方案

在 Apple Silicon Mac 上执行 `make package`，复用 Makefile 的双平台构建目标。另提供 Linux 和 macOS 均可运行的 `make package-only`，从 `build/` 读取编译完成的库。ZIP 含分别标注 PlayCover/Mac Catalyst 和 iOS arm64 的 dylib、简明使用说明和 SHA-256 校验清单。README 记录入口、产物路径和校验方法。

校验实际 Mach-O 架构、文件类型与平台，在临时路径写完 ZIP 后替换同版本包。归档使用固定白名单。保持游戏、动态库实现、第三方资源和现有宿主验证流程不变。仅验证和交付本地构建与归档，排除推送、发布和真实游戏运行。

## 取舍与风险

仅打包可复用已完成的构建并支持 Linux。文件名不能辨别平台，平台和架构以 Mach-O 头及构建版本命令为准。SHA-256 可用于核对解压文件的完整性。

## 验收清单

- [x] 在 Linux 用已有产物运行仅打包，解压验证准确的白名单、双平台、说明和哈希。
- [x] 在隔离目录验证缺失或错平台输入失败，同版本旧 ZIP 保持原样。
- [x] 在 Kotone 的临时目录仅用自有源码运行 `make package`，解压检查新构建的双平台 ZIP 并清理临时目录。
- [x] 更新 README 并保留可交付的本地 ZIP。

## Progress

2026-12-19 在 Linux 运行 `make package-only`，解压检查四个预期成员，核对两份库与原文件逐字节一致，`sha256sum -c SHA256SUMS` 通过。`llvm-objdump` 确认两份库分别为 arm64 Mac Catalyst 与 arm64 iOS。隔离目录中缺库、错平台、错架构、无 Git 版本及非法版本均退出失败，同版本 ZIP 逐字节保留。带有额外 IPA、测试宿主、资源和临时文件的构建目录仍只归档白名单。

在 Kotone 的 Apple Silicon 临时目录以 `VERSION=kotone-smoke make package` 从空 `build/` 构建，归档成员与 SHA-256 核对通过，`lipo` 和 `vtool` 确认两份库的 arm64 架构及各自平台。临时目录已清理。[打包与校验说明](../../../../README.md#打包)已更新。本地保留 `build/packages/LimbusCN-a0f9d7e570d1.zip`。

## Result

2026-12-19，提交 `3133da8a79` 提供 `make package` 和 `make package-only`。双平台构建、归档完整性及错误输入保留旧包均通过验证。游戏内显示仍由本地化方案单独跟踪。
