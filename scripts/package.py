import hashlib
import os
from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile
import zipfile


# mach-o/loader.h and mach/machine.h
MH_MAGIC_64 = 0xFEEDFACF
CPU_TYPE_ARM64 = 0x0100000C
CPU_SUBTYPE_ARM64_ALL = 0
MH_DYLIB = 6
LC_BUILD_VERSION = 0x32
PLATFORM_IOS = 2
PLATFORM_MACCATALYST = 6
MACH_HEADER = struct.Struct("<8I")
LOAD_COMMAND = struct.Struct("<2I")
BUILD_VERSION_COMMAND = struct.Struct("<6I")

LIBRARIES = (
    ("maccatalyst", "PlayCover-MacCatalyst-arm64", PLATFORM_MACCATALYST),
    ("ios", "iOS-arm64", PLATFORM_IOS),
)

USAGE = """\
PlayCover 使用 PlayCover-MacCatalyst-arm64/LimbusCN.dylib。
只有已有 dylib 加载环境的 iOS arm64 才使用 iOS-arm64/LimbusCN.dylib。

安装前先退出游戏。在解压目录运行 shasum -a 256 -c SHA256SUMS（macOS）
或 sha256sum -c SHA256SUMS（Linux），核对两份库的完整性。

游戏须为 com.ProjectMoon.LimbusCompany 1.121.1（构建 1）。其他组合及
缺失身份字段会在读取资源前停用，日志以 LimbusCN: disabled: 开头。

按项目 README 的「使用与恢复」准备都市零协会文本和独立字体。已验证
2026121801 原版，同结构更新和正常译文修改也可接受。合并解包后保留
LimbusCompany_Data/Lang/LLC_zh-CN 层级，再放到游戏容器的 Documents/LimbusCN。
通过已有环境在游戏启动时加载对应的库。校验覆盖关键文件、JSON、字体、
链接和资源限额。另行核对来源及校验值，游戏运行中保持资源不变。
需要恢复时，退出游戏，禁用库，移走自己添加的 LimbusCN 资源目录，再启动。
"""


def package_version():
    version = os.environ.get("VERSION")
    if not version:
        try:
            version = subprocess.check_output(
                ["git", "rev-parse", "--short=12", "HEAD"],
                stderr=subprocess.DEVNULL,
                text=True,
            ).strip()
        except (FileNotFoundError, subprocess.CalledProcessError):
            raise ValueError("无法读取 Git 版本，请指定 VERSION（例如 VERSION=0.1.0）") from None
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", version):
        raise ValueError("VERSION 须以英文字母或数字开头，并且只含字母、数字、点、短横线或下划线")
    return version


def macho_platform(data):
    if len(data) < MACH_HEADER.size:
        raise ValueError("Mach-O 文件头不完整")
    magic, cpu, subtype, kind, count, size, _, _ = MACH_HEADER.unpack_from(data)
    if (magic, cpu, subtype, kind) != (MH_MAGIC_64, CPU_TYPE_ARM64, CPU_SUBTYPE_ARM64_ALL, MH_DYLIB):
        raise ValueError("需要单架构 arm64 Mach-O 动态库")

    offset = MACH_HEADER.size
    end = offset + size
    if end > len(data):
        raise ValueError("Mach-O 加载命令不完整")

    platform = None
    for _ in range(count):
        if offset + LOAD_COMMAND.size > end:
            raise ValueError("Mach-O 加载命令不完整")
        command, command_size = LOAD_COMMAND.unpack_from(data, offset)
        if command_size < LOAD_COMMAND.size or command_size % 8 or offset + command_size > end:
            raise ValueError("Mach-O 加载命令大小无效")
        if command == LC_BUILD_VERSION:
            if platform is not None or command_size < BUILD_VERSION_COMMAND.size:
                raise ValueError("Mach-O 平台命令无效")
            _, _, platform, _, _, tools = BUILD_VERSION_COMMAND.unpack_from(data, offset)
            if command_size != BUILD_VERSION_COMMAND.size + tools * 8:
                raise ValueError("Mach-O 平台命令大小无效")
        offset += command_size

    if offset != end or platform is None:
        raise ValueError("Mach-O 加载命令无效或缺少 LC_BUILD_VERSION")
    return platform


def read_library(path, label, expected_platform):
    data = path.read_bytes()
    try:
        actual_platform = macho_platform(data)
    except ValueError as error:
        raise ValueError(f"{path}: {error}") from None
    if actual_platform != expected_platform:
        raise ValueError(f"{path}: Mach-O 平台不匹配，期望 {label}（{expected_platform}），实际 {actual_platform}")
    return data


def package():
    version = package_version()
    build = Path("build")
    libraries = {}
    for directory, label, platform in LIBRARIES:
        path = build / directory / "LimbusCN.dylib"
        libraries[f"{label}/{path.name}"] = read_library(path, label, platform)
    checksums = "".join(f"{hashlib.sha256(data).hexdigest()}  {name}\n" for name, data in libraries.items())

    archive = build / "packages" / f"LimbusCN-{version}.zip"
    archive.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".package-", dir=archive.parent) as temporary_dir:
        staged = Path(temporary_dir) / archive.name
        with zipfile.ZipFile(staged, "w", compression=zipfile.ZIP_DEFLATED) as bundle:
            for name, data in libraries.items():
                bundle.writestr(name, data)
            bundle.writestr("README.txt", f"LimbusCN {version}\n\n{USAGE}")
            bundle.writestr("SHA256SUMS", checksums)
        os.replace(staged, archive)
    print(archive)


if __name__ == "__main__":
    try:
        package()
    except (OSError, ValueError) as error:
        sys.exit(f"打包失败: {error}")
