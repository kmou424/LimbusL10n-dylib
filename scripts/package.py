import argparse
from contextlib import contextmanager
from fnmatch import fnmatchcase
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import struct
import subprocess
import sys
import tempfile
import unicodedata
from urllib.parse import quote
from urllib.request import Request, urlopen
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

PROJECT = "LimbusL10n-dylib"
LIBRARY = "LimbusL10n.dylib"
DOCUMENTS = "Documents/LimbusL10n"
NOTICES = "THIRD_PARTY_LICENSES"
ROOT = Path(__file__).resolve().parents[1]
CATALOG = json.loads(Path(__file__).with_name("packs.json").read_text(encoding="utf-8"))
FONT_VERSION = "1.0.29"
FONT_REPO = "be5invis/Sarasa-Gothic"
FONT_LICENSE_SHA256 = "32c932e0dbae4f6e6386964bbc2d04178707665a05ca65cf636241af13d50a53"
MIB = 1024 * 1024
MAX_ENTRIES = 16_384
MAX_ASSET_BYTES = 256 * MIB
REQUIRED_JSON = ("MainUIText.json", "StoryData/1D101A.json")
EMPTY_OBJECT = re.compile(rb"(?:\xef\xbb\xbf)?[ \t\r\n]*\{[ \t\r\n]*\}[ \t\r\n]*")

USAGE = """\
PlayCover 使用 PlayCover-MacCatalyst-arm64/LimbusL10n.dylib。
已有 dylib 加载环境的 iOS arm64 使用 iOS-arm64/LimbusL10n.dylib。
仅在游戏标识为 com.ProjectMoon.LimbusCompany 时启用。已验证 1.121.1（构建 1）。
其他构建会记录兼容性警告并尝试加载，Unity 接口不兼容时停止注册。

安装前退出游戏。在解压目录运行 shasum -a 256 -c SHA256SUMS（macOS）
或 sha256sum -c SHA256SUMS（Linux），核对归档内容。
将已有语言包放入游戏容器的 Documents/LimbusL10n，按项目 README 准备
config.json 和 LimbusCompany_Data/Lang/<target>。通过已有环境加载对应的库。
恢复时退出游戏，禁用库，移走自己添加的 LimbusL10n 目录，再启动。
"""

PACK_USAGE = """\
本包已提供 Documents/LimbusL10n。请先核对 THIRD_PARTY_LICENSES/，再将
LimbusL10n 目录复制到游戏容器的 Documents 中。避免覆盖已有配置，游戏运行中请保持资源不变。
发行配置声明 replace=EN。启动游戏时，基础语言为英文才会注册此包。
需要变更基础语言时，在游戏中选择英文后重新启动。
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


def safe_path(name):
    parts = name.split("/")
    if (len(parts) > 24 or any(part in ("", ".", "..") for part in parts)
            or any(char in name for char in "\\:<>\"|?*")
            or any(unicodedata.category(char) == "Cc" for char in name)
            or any(part.endswith((".", " ")) for part in parts)):
        raise ValueError(f"不安全的归档路径：{name!r}")


def safe_entries(entries):
    files = {}
    paths = {}
    seen = set()
    total = 0
    for index, (name, directory, size, entry) in enumerate(entries, 1):
        safe_path(name)
        if name in seen:
            raise ValueError(f"重复归档路径：{name!r}")
        seen.add(name)
        parts = name.split("/")
        for length in range(1, len(parts) + 1):
            path = "/".join(parts[:length])
            kind = directory or length < len(parts)
            key = unicodedata.normalize("NFC", path).casefold()
            if paths.setdefault(key, (path, kind)) != (path, kind):
                raise ValueError(f"冲突的归档路径：{name!r}")
        total += size
        limit = 8 * MIB if name.lower().endswith(".json") else 64 * MIB
        if index > MAX_ENTRIES or size > limit or total > MAX_ASSET_BYTES:
            raise ValueError(f"语言包超出文件、条目或总大小限制：{name!r}")
        if not directory:
            files[name] = (entry, size)
    return files


def zip_entries(bundle):
    for entry in bundle.infolist():
        name = entry.orig_filename
        directory = name.endswith("/")
        mode = stat.S_IFMT(entry.external_attr >> 16)
        if mode not in (0, stat.S_IFDIR if directory else stat.S_IFREG) or entry.flag_bits & 1:
            raise ValueError(f"语言包包含链接、特殊文件或加密条目：{name!r}")
        yield name[:-1] if directory else name, directory, entry.file_size, entry


def local_entries(root):
    if not stat.S_ISDIR(root.lstat().st_mode):
        raise ValueError(f"离线语言包须为非链接目录：{root}")

    def walk(path):
        for child in path.iterdir():
            info = child.lstat()
            name = child.relative_to(root).as_posix()
            directory = stat.S_ISDIR(info.st_mode)
            if not directory and (not stat.S_ISREG(info.st_mode) or info.st_nlink != 1):
                raise ValueError(f"离线包包含链接或特殊文件：{name!r}")
            yield name, directory, 0 if directory else info.st_size, (child, info)
            if directory:
                yield from walk(child)

    yield from walk(root)


def open_local(entry):
    path, expected = entry
    stream = os.fdopen(os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), "rb")
    actual = os.fstat(stream.fileno())
    if (not stat.S_ISREG(actual.st_mode) or actual.st_nlink != 1
            or (actual.st_dev, actual.st_ino, actual.st_size) !=
            (expected.st_dev, expected.st_ino, expected.st_size)):
        stream.close()
        raise ValueError(f"读取时离线包条目已变化：{path}")
    return stream


def language_files(files):
    main, story = REQUIRED_JSON
    roots = [name[:-len(main)] for name in files if name.rsplit("/", 1)[-1] == main
             and name[:-len(main)] + story in files]
    if len(roots) != 1:
        raise ValueError("语言包须包含一个具有 MainUIText.json 和 StoryData/1D101A.json 的语言目录")
    root, = roots
    return {name[len(root):]: entry for name, entry in files.items() if name.startswith(root)}


def open_url(url):
    headers = {"User-Agent": PROJECT}
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if token and url.startswith("https://api.github.com/"):
        headers["Authorization"] = f"Bearer {token}"
    return urlopen(Request(url, headers=headers), timeout=60)


def read_limited(stream, limit):
    data = stream.read(limit + 1)
    if len(data) > limit:
        raise ValueError("输入超出读取大小限制")
    return data


def fetch(url, limit):
    with open_url(url) as stream:
        return read_limited(stream, limit)


def download(url, destination):
    digest = hashlib.sha256()
    remaining = MAX_ASSET_BYTES
    with open_url(url) as source, destination.open("wb") as output:
        for block in iter(lambda: source.read(MIB), b""):
            remaining -= len(block)
            if remaining < 0:
                raise ValueError(f"下载超过大小限制：{url}")
            digest.update(block)
            output.write(block)
    return digest.hexdigest()


def verify_hash(data, expected, name):
    if hashlib.sha256(data).hexdigest() != expected:
        raise ValueError(f"{name} 与已审核的 SHA-256 不符，须重新核对来源和许可")
    return data


def release_url(repo, tag):
    base = f"https://github.com/{repo}/releases"
    return f"{base}/tag/{quote(tag, safe='')}" if tag else base


def check_pack_tag(tag):
    if not isinstance(tag, str) or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", tag):
        raise ValueError(f"不安全的语言包标签：{tag!r}")


def download_release(pack, tag, temporary):
    repo = pack["repository"]
    selector = f"tags/{quote(tag, safe='')}" if tag else "latest"
    release = json.loads(fetch(f"https://api.github.com/repos/{repo}/releases/{selector}", 2 * MIB))
    tag = release["tag_name"]
    check_pack_tag(tag)
    names = [asset["name"] for asset in release["assets"] if fnmatchcase(asset["name"], pack["asset"])]
    if len(names) != 1 or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*\.zip", names[0]):
        raise ValueError(f"{release_url(repo, tag)} 须有一个匹配 {pack['asset']} 的 ZIP 发行文件")
    archive = temporary / "release.zip"
    url = f"https://github.com/{repo}/releases/download/{quote(tag, safe='')}/{names[0]}"
    download(url, archive)
    return archive, tag, url


def raw_license(repo, tag, name):
    return fetch(f"https://raw.githubusercontent.com/{repo}/{quote(tag, safe='')}/{name}", 128 * 1024)


def sarasa_font(font, temporary):
    tool = shutil.which("7zz") or shutil.which("7z")
    if not tool:
        raise ValueError("打包简中及繁中的已审核字体需要 7zz 或 7z")
    family = f"SarasaGothic{font['locale']}"
    archive = temporary / "font.7z"
    source = f"https://github.com/{FONT_REPO}/releases/download/v{FONT_VERSION}/{family}-TTF-{FONT_VERSION}.7z"
    license_data = verify_hash(raw_license(FONT_REPO, f"v{FONT_VERSION}", "LICENSE"),
                               FONT_LICENSE_SHA256, "Sarasa Gothic LICENSE")
    if download(source, archive) != font["archive_sha256"]:
        raise ValueError(f"字体归档与已审核的 SHA-256 不符：{source}")
    name = f"{family}-Bold.ttf"
    data = subprocess.check_output([tool, "e", "-so", str(archive), name])
    return f"Font/Context/{name}", verify_hash(data, font["sha256"], name), license_data, source


@contextmanager
def pack_source(pack, tag, local, temporary):
    if tag is not None:
        check_pack_tag(tag)
    if local is not None:
        yield safe_entries(local_entries(local)), open_local, tag, None
    else:
        archive, tag, asset = download_release(pack, tag, temporary)
        with zipfile.ZipFile(archive) as bundle:
            yield safe_entries(zip_entries(bundle)), bundle.open, tag, asset


class Archive:
    def __init__(self, bundle):
        self.bundle = bundle
        self.checksums = []

    def add(self, name, source):
        digest = hashlib.sha256()
        with self.bundle.open(name, "w") as output:
            for block in iter(lambda: source.read(MIB), b""):
                digest.update(block)
                output.write(block)
        self.checksums.append(f"{digest.hexdigest()}  {name}\n")

    def add_bytes(self, name, data):
        self.bundle.writestr(name, data)
        self.checksums.append(f"{hashlib.sha256(data).hexdigest()}  {name}\n")


def add_pack(archive, pack_id, pack, files, open_entry, tag, asset, temporary):
    repo = pack["repository"]
    licenses = {}
    for name, expected in pack["licenses"].items():
        if asset:
            data = raw_license(repo, tag, name)
        else:
            resource = files.get(f"{NOTICES}/{name}")
            if resource is None:
                raise ValueError(f"离线包缺少 {NOTICES}/{name}")
            with open_entry(resource[0]) as source:
                data = read_limited(source, 128 * 1024)
        licenses[name] = verify_hash(data, expected, f"{repo}/{name}")

    resources = language_files(files)
    target = f"{DOCUMENTS}/LimbusCompany_Data/Lang/{pack_id}"
    placeholders = 0
    for name, (entry, size) in sorted(resources.items()):
        is_json = name.lower().endswith(".json")
        if name != "Info/LICENSE" and not is_json:
            continue
        if len(name.split("/")) > 17:
            raise ValueError(f"语言资源超出运行时目录深度限制：{name!r}")
        with open_entry(entry) as source:
            if is_json and size <= 64:
                data = read_limited(source, 64)
                if EMPTY_OBJECT.fullmatch(data):
                    if name in (*REQUIRED_JSON, "Info/version.json"):
                        raise ValueError(f"关键语言 JSON 对象为空：{name}")
                    placeholders += 1
                    continue
                archive.add_bytes(f"{target}/{name}", data)
            else:
                archive.add(f"{target}/{name}", source)
    credits = files.get(pack.get("credits"))
    if credits:
        with open_entry(credits[0]) as source:
            licenses["UPSTREAM-CREDITS.txt"] = read_limited(source, 128 * 1024)

    config = {"target": pack_id, "replace": "EN"}
    credit = [pack["attribution"], f"Source release: {release_url(repo, tag)}",
              f"Translation license: {pack['content_license']}",
              "Changes: archive layout, loader configuration and asset selection. Included translation JSON is unchanged."]
    if placeholders:
        credit.append(f"Omitted {placeholders} empty JSON placeholders without translation entries.")
    if asset:
        credit.append(f"Source archive: {asset}")
    else:
        credit.append("Source files supplied by the offline operator.")
    if pack["content_license"] == "CC BY-NC-SA 4.0":
        credit.append("Non-commercial use only. Share adaptations under CC BY-NC-SA 4.0.")

    if asset and pack.get("font"):
        font_path, font_data, font_license, source = sarasa_font(pack["font"], temporary)
        config["font"] = font_path
        archive.add_bytes(f"{target}/{font_path}", font_data)
        licenses["LICENSE-FONT"] = font_license
        credit.append(f"Font: Sarasa Gothic by Renzhi Li (SIL OFL 1.1). Source: {source}")
    if any(name.lower().endswith((".otf", ".ttf")) for name in resources):
        print(f"警告：{pack_id} 输入中的字体未单独核实许可，已从归档省略", file=sys.stderr)
        credit.append("Fonts from the language input are omitted because their redistribution license was not verified.")

    archive.add_bytes(f"{DOCUMENTS}/config.json", (json.dumps(config, indent=2) + "\n").encode())
    licenses["ATTRIBUTION.txt"] = ("\n".join(credit) + "\n").encode()
    for name, data in licenses.items():
        archive.add_bytes(f"{NOTICES}/{name}", data)


def write_archive(output, libraries, version, pack_id=None, pack=None, tag=None, local=None):
    output.mkdir(parents=True, exist_ok=True)
    stem = f"{PROJECT}-{version}"
    with tempfile.TemporaryDirectory(prefix=".package-", dir=output) as directory:
        temporary = Path(directory)
        staged = temporary / "package.zip"
        with zipfile.ZipFile(staged, "w", compression=zipfile.ZIP_DEFLATED) as bundle:
            archive = Archive(bundle)
            for name, data in libraries.items():
                archive.add_bytes(name, data)
            archive.add_bytes("LICENSE", (ROOT / "LICENSE").read_bytes())
            usage = USAGE if pack_id is None else USAGE + "\n" + PACK_USAGE
            archive.add_bytes("README.txt", f"{PROJECT} {version}\n\n{usage}".encode())
            if pack_id is not None:
                with pack_source(pack, tag, local, temporary) as (files, open_entry, resolved_tag, asset):
                    stem += f"-{pack_id}-{resolved_tag or 'local'}"
                    add_pack(archive, pack_id, pack, files, open_entry, resolved_tag, asset, temporary)
            bundle.writestr("SHA256SUMS", "".join(archive.checksums))
        destination = output / f"{stem}.zip"
        os.replace(staged, destination)
    print(destination)


def pack_ids(selection):
    if selection == "all":
        return tuple(CATALOG)
    if selection is None:
        return ()
    if selection not in CATALOG:
        raise ValueError(f"{selection!r} 未获准再分发，许可目录仅允许 {', '.join(CATALOG)}")
    return (selection,)


def package():
    parser = argparse.ArgumentParser(description="打包双平台动态库和获许可的便携语言包")
    parser.add_argument("--pack", metavar="ID|all", help="选择获许可的语言包")
    parser.add_argument("--tag", help="单个语言包的上游标签，在线默认最新发行版，离线文件名默认 local")
    parser.add_argument("--pack-dir", type=Path, help="离线目录，选择 all 时按语言 ID 分子目录")
    options = parser.parse_args()
    ids = pack_ids(options.pack)
    if options.pack_dir is not None and not ids:
        parser.error("--pack-dir 需要 --pack")
    if options.tag is not None and (len(ids) != 1 or not options.tag.strip()):
        parser.error("--tag 需要单个 --pack 和非空标签")

    version = package_version()
    build = Path("build")
    libraries = {}
    for directory, label, platform in LIBRARIES:
        libraries[f"{label}/{LIBRARY}"] = read_library(build / directory / LIBRARY, label, platform)
    output = build / "packages"
    write_archive(output, libraries, version)
    if options.pack == "all" and options.pack_dir is not None and options.pack_dir.is_symlink():
        raise ValueError(f"离线语言包须为非链接目录：{options.pack_dir}")
    for pack_id in ids:
        local = options.pack_dir
        if local is not None and options.pack == "all":
            local = local / pack_id
        write_archive(output, libraries, version, pack_id, CATALOG[pack_id], options.tag, local)


if __name__ == "__main__":
    try:
        package()
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.CalledProcessError,
            zipfile.BadZipFile) as error:
        sys.exit(f"打包失败: {error}")
