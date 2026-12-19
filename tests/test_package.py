import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest
import zipfile

from scripts import package


def macho(platform, *, magic=package.MH_MAGIC_64, cpu=package.CPU_TYPE_ARM64,
          commands=1, command_size=package.BUILD_VERSION_COMMAND.size):
    header = package.MACH_HEADER.pack(magic, cpu, package.CPU_SUBTYPE_ARM64_ALL,
                                     package.MH_DYLIB, commands, command_size, 0, 0)
    build = package.BUILD_VERSION_COMMAND.pack(package.LC_BUILD_VERSION, command_size,
                                              platform, 0, 0, 0)
    return header + build


class PackageTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.notice = b"Offline test fixture: explicit permission to redistribute this synthetic content.\n"
        self.policy = dict(package.CATALOG["zh-Hant"])
        self.policy["licenses"] = {
            name: hashlib.sha256(self.notice).hexdigest() for name in ("LICENSE", "LICENSE-CONTENT")
        }
        self.libraries = {
            f"{label}/{package.LIBRARY}": macho(platform) for _, label, platform in package.LIBRARIES
        }

    def write(self, name, content):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)
        return path

    def fixture(self, prefix="input/wrapper/Lang/original"):
        self.write(f"{prefix}/MainUIText.json", b'{"dataList":[{"id":"menu","content":"Text"}]}')
        self.write(f"{prefix}/StoryData/1D101A.json", b'{"dataList":[{"id":1,"content":"Story"}]}')
        for name in self.policy["licenses"]:
            self.write(f"input/THIRD_PARTY_LICENSES/{name}", self.notice)
        return self.root / "input"

    def cli(self, *arguments):
        for folder, _, platform in package.LIBRARIES:
            self.write(f"build/{folder}/{package.LIBRARY}", macho(platform))
        return subprocess.run([sys.executable, str(package.ROOT / "scripts/package.py"), *arguments],
                              cwd=self.root, env={**os.environ, "VERSION": "v0.1.0"},
                              capture_output=True, text=True)

    def check_hashes(self, archive):
        checked = set()
        for line in archive.read("SHA256SUMS").decode().splitlines():
            digest, name = line.split("  ", 1)
            self.assertEqual(digest, hashlib.sha256(archive.read(name)).hexdigest())
            self.assertNotIn(name, checked)
            checked.add(name)
        self.assertEqual(checked, set(archive.namelist()) - {"SHA256SUMS"})

    def test_macho_requires_thin_arm64_and_valid_platform_command(self):
        for platform in (package.PLATFORM_IOS, package.PLATFORM_MACCATALYST):
            self.assertEqual(package.macho_platform(macho(platform)), platform)
        for invalid in (b"short", macho(2, magic=0xCAFEBABE), macho(2, cpu=0x01000007),
                        macho(2, commands=2), macho(2, command_size=16), macho(2)[:-1]):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                package.macho_platform(invalid)
        path = self.write("ios.dylib", macho(package.PLATFORM_IOS))
        with self.assertRaisesRegex(ValueError, "平台不匹配"):
            package.read_library(path, "Catalyst", package.PLATFORM_MACCATALYST)

    def test_cli_writes_base_archive_for_first_release_tag(self):
        base = self.cli()
        self.assertEqual(base.returncode, 0, base.stderr)
        archive_path = self.root / "build/packages/LimbusL10n-dylib-v0.1.0.zip"
        with zipfile.ZipFile(archive_path) as archive:
            self.assertEqual(set(archive.namelist()), set(self.libraries) | {"LICENSE", "README.txt", "SHA256SUMS"})
            self.assertEqual(archive.read("README.txt").splitlines()[0], b"LimbusL10n-dylib v0.1.0")
            self.assertEqual(archive.read("LICENSE"), (package.ROOT / "LICENSE").read_bytes())
            self.check_hashes(archive)

    def test_catalog_allows_only_the_four_reviewed_sources(self):
        approved = {
            "zh-CN": "LocalizeLimbusCompany/LocalizeLimbusCompany",
            "zh-Hant": "LimbusTraditionalMandarin/storyline",
            "es": "Dreams-Office/LimbusCompanySpanishTranslationTeam",
            "pt-BR": "Eike-Felipe/CLT-District_Limbus-Brasil",
        }
        self.assertEqual({key: package.CATALOG[key]["repository"] for key in package.pack_ids("all")}, approved)
        excluded = ("ru", "fr", "th", "it", "../es", "divine-company", "Divine-Company/DivineCompany_RussianTranslationDepartment",
                    "Eden-Office/LimbusCompanyBusFR", "stlinx/LocalizeLimbusTH", "Kiroinotcool/THE-KAZIKE-TEAM-LIMBUS",
                    "louzhee/LocalizeLimbusIT")
        for pack in excluded:
            with self.subTest(pack=pack), self.assertRaisesRegex(ValueError, "未获准再分发"):
                package.pack_ids(pack)
        rejected = self.cli("--pack", "ru")
        self.assertNotEqual(rejected.returncode, 0)
        self.assertIn("未获准再分发", rejected.stderr)

    def test_offline_pack_normalizes_tree_and_writes_config_and_licenses(self):
        local = self.fixture()
        self.write("input/wrapper/Lang/config.json", b'{"lang":"original"}')
        self.write("input/wrapper/Lang/original/Font/Context/unknown.otf", b"unverified")
        self.write("input/wrapper/Lang/original/setup.exe", b"unrelated")
        self.write("input/wrapper/Lang/original/Placeholder.json", b"\xef\xbb\xbf { }\r\n")
        destination = self.root / "portable.zip"
        package.write_archive(destination, self.libraries, "v1.2.3", "zh-Hant", self.policy,
                              tag="test-tag", local=local)
        with zipfile.ZipFile(destination) as archive:
            self.assertEqual(json.loads(archive.read("Documents/LimbusL10n/config.json")),
                             {"target": "zh-Hant", "replace": "EN"})
            target = "Documents/LimbusL10n/LimbusCompany_Data/Lang/zh-Hant"
            self.assertIn(f"{target}/MainUIText.json", archive.namelist())
            self.assertIn(f"{target}/StoryData/1D101A.json", archive.namelist())
            self.assertNotIn(f"{target}/Placeholder.json", archive.namelist())
            self.assertFalse(any(name.endswith((".otf", ".exe", "Lang/config.json")) for name in archive.namelist()))
            self.assertEqual(archive.read("THIRD_PARTY_LICENSES/LICENSE"), self.notice)
            self.assertEqual(archive.read("THIRD_PARTY_LICENSES/LICENSE-CONTENT"), self.notice)
            attribution = archive.read("THIRD_PARTY_LICENSES/ATTRIBUTION.txt").decode()
            self.assertIn("https://github.com/LimbusTraditionalMandarin/storyline/releases/tag/test-tag", attribution)
            self.assertIn("Localize Limbus Company", attribution)
            self.assertIn("Non-commercial use only", attribution)
            self.assertIn("Omitted 1 empty JSON placeholders", attribution)
            self.check_hashes(archive)

    def test_offline_pack_rejects_missing_or_changed_license(self):
        local = self.fixture()
        destination = self.root / "portable.zip"
        license_path = local / "THIRD_PARTY_LICENSES/LICENSE-CONTENT"
        license_path.unlink()
        with self.assertRaisesRegex(ValueError, "缺少.*LICENSE-CONTENT"):
            package.write_archive(destination, self.libraries, "v1.2.3", "zh-Hant", self.policy, local=local)
        license_path.write_bytes(b"Terms changed")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            package.write_archive(destination, self.libraries, "v1.2.3", "zh-Hant", self.policy, local=local)
        self.assertFalse(destination.exists())

    def test_archive_paths_and_links_are_rejected_before_normalization(self):
        for name in ("../outside", "/absolute", "C:/Windows", "Lang/../../outside", "Lang\\escape", "dup//file"):
            with self.subTest(name=name):
                archive_path = self.root / "input.zip"
                with zipfile.ZipFile(archive_path, "w") as archive:
                    archive.writestr(name, "data")
                with zipfile.ZipFile(archive_path) as archive, self.assertRaisesRegex(ValueError, "不安全"):
                    package.safe_entries(package.zip_entries(archive))
        symlink = zipfile.ZipInfo("Lang/link")
        symlink.create_system = 3
        symlink.external_attr = (stat.S_IFLNK | 0o777) << 16
        with zipfile.ZipFile(archive_path, "w") as archive:
            archive.writestr(symlink, "file")
        with zipfile.ZipFile(archive_path) as archive, self.assertRaisesRegex(ValueError, "链接"):
            package.safe_entries(package.zip_entries(archive))
        local = self.fixture()
        (local / "linked").symlink_to(self.root, target_is_directory=True)
        with self.assertRaisesRegex(ValueError, "链接"):
            package.safe_entries(package.local_entries(local))

    def test_archive_rejects_case_collisions_and_ambiguous_language_roots(self):
        with self.assertRaisesRegex(ValueError, "冲突"):
            package.safe_entries((name, False, 0, None) for name in ("Lang/a.json", "lang/b.json"))
        with self.assertRaisesRegex(ValueError, "一个"):
            package.language_files({f"{root}/{name}": None for root in ("first", "second")
                                    for name in ("MainUIText.json", "StoryData/1D101A.json")})
