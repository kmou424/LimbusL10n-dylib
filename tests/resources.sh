#!/bin/sh
set -eu
: "${1:?set DOCUMENTS to a directory containing LimbusL10n/config.json}"
config=$1/LimbusL10n/config.json
target=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["target"])' "$config")
font_path=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1])).get("font") or "")' "$config")
source=$1/LimbusL10n/LimbusCompany_Data/Lang/$target
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# A standalone host without a game bundle stops before resource lookup.
constructor_log=$(build/host versions 2>&1)
printf '%s\n' "$constructor_log"
printf '%s\n' "$constructor_log" | grep -Fq 'LimbusL10n: disabled: missing or invalid CFBundleIdentifier'
if printf '%s\n' "$constructor_log" | grep -Eq 'LimbusL10n: (warning:|resources rejected|active game language|Unity localization unavailable|language registered)'; then
    exit 1
fi

# Run each constructible bundle fixture in its own process with isolated Documents.
app=$work/Fixture.app/Contents
fixture_home=$work/fixture-home
mkdir -p "$app/MacOS" "$fixture_home/Documents"
cp build/host "$app/MacOS/host"
check_constructor() {
    label=$1
    expected=$2
    FIXTURE_ID=$3 SHORT_VERSION=$4 BUILD=$5 python3 - "$app/Info.plist" <<'PY'
import json
import os
import plistlib
import sys

info = {"CFBundleExecutable": "host", "CFBundlePackageType": "APPL"}
for key, env in (("CFBundleIdentifier", "FIXTURE_ID"), ("CFBundleShortVersionString", "SHORT_VERSION"),
                 ("CFBundleVersion", "BUILD")):
    value = json.loads(os.environ[env])
    if value is not None:
        info[key] = value
with open(sys.argv[1], "wb") as plist:
    plistlib.dump(info, plist)
PY
    if ! constructor_log=$(CFFIXED_USER_HOME="$fixture_home" "$app/MacOS/host" constructor "$fixture_home/Documents" 2>&1); then
        printf '%s\n%s\n' "$label" "$constructor_log" >&2
        return 1
    fi
    diagnostic=$(printf '%s\n' "$constructor_log" | sed -nE 's/^.*LimbusL10n: ((disabled|warning):.*)$/\1/p')
    if [ "$diagnostic" != "$expected" ]; then
        printf '%s: expected [%s], got [%s]\n' "$label" "$expected" "$diagnostic" >&2
        return 1
    fi
    printf '%s: constructor OK\n' "$label"
}
game='"com.ProjectMoon.LimbusCompany"'
warning='warning: untested game version'
attempt='attempting best-effort localization'
check_constructor 'foreign bundle' 'disabled: unsupported CFBundleIdentifier com.example.other' '"com.example.other"' null null
check_constructor 'newer version' "$warning 1.122.0 (1); $attempt" "$game" '"1.122.0"' '"1"'
check_constructor 'other build' "$warning 1.121.1 (2); $attempt" "$game" '"1.121.1"' '"2"'
check_constructor 'missing version and build' \
    "$warning missing or invalid CFBundleShortVersionString (missing or invalid CFBundleVersion); $attempt" "$game" null null
check_constructor 'verified build' '' "$game" '"1.121.1"' '"1"'
build/host replace

startup=$fixture_home/Documents/LimbusL10n
startup_pack=$startup/LimbusCompany_Data/Lang/fixture
mkdir -p "$startup_pack/StoryData"
printf '%s\n' '{"target":"fixture","replace":"EN"}' > "$startup/config.json"
printf '%s\n' '{"dataList":[{"id":"Title","content":"Fixture"}]}' > "$startup_pack/MainUIText.json"
printf '%s\n' '{"dataList":[{"id":1,"content":"Fixture"}]}' > "$startup_pack/StoryData/1D101A.json"
# Supply the saved choice through a volatile preference in the isolated bundle.
if ! startup_log=$(CFFIXED_USER_HOME="$fixture_home" "$app/MacOS/host" constructor "$fixture_home/Documents" \
        '{"_isLangSaved":true,"_language":2}' 2>&1) ||
        ! printf '%s\n' "$startup_log" | grep -Fq 'LimbusL10n: active game language JP does not match replace=EN'; then
    printf '%s\n' "$startup_log" >&2
    exit 1
fi
printf '%s\n' 'constructor rejects a saved language mismatch before Unity loads'
build/host "$1" on "$target"
documents=$work/Documents
config=$documents/LimbusL10n/config.json
root=$documents/LimbusL10n/LimbusCompany_Data/Lang/es-Test
mkdir -p "$root"
# Never mutate the input, even when a parent of the input is a symlink.
cp -R "$source/." "$root/"
python3 -c 'import json, sys; print(json.dumps({"target": "es-Test", "font": sys.argv[1]}))' "$font_path" > "$config"
build/host "$documents" on es-Test

mv "$config" "$work/config"
build/host "$documents" off
ln -s "$work/config" "$config"
build/host "$documents" off
unlink "$config"
ln "$work/config" "$config"
build/host "$documents" off
unlink "$config"
for body in '[]' '{' '{}' '{"target":""}' '{"target":1}' '{"target":".."}' \
            '{"target":".hidden"}' '{"target":"bad/dir"}' '{"target":"bad\\dir"}' \
            '{"target":"es-Test\u0000"}' '{"target":"es-Test","font":"../font.ttf"}' \
            '{"target":"es-Test","font":"/font.otf"}' '{"target":"es-Test","font":"Font//face.ttf"}' \
            '{"target":"es-Test","font":"Font\\face.ttf"}' '{"target":"es-Test","font":"font.txt"}' \
            '{"target":"es-Test","font":false}' '{"target":"es-Test","replace":1}' \
            '{"target":"es-Test","replace":"EN "}'; do
    printf '%s' "$body" > "$config"
    build/host "$documents" off
done
if [ -n "$font_path" ]; then
    mv "$root/$font_path" "$work/optional-font"
fi
for body in '{"target":"es-Test"}' '{"target":"es-Test","font":null,"replace":null}' \
            '{"target":"es-Test","font":"","replace":""}' '{"target":"es-Test","replace":"eN"}' \
            '{"target":"es-Test","replace":"en-US"}'; do
    printf '%s' "$body" > "$config"
    build/host "$documents" on es-Test
done
if [ -n "$font_path" ]; then
    mv "$work/optional-font" "$root/$font_path"
fi
mv "$work/config" "$config"
echo 'config path, optional font and replace validation OK'

# Simulate a new text release while preserving the structure and existing IDs.
python3 - "$root" <<'PY'
import json
from pathlib import Path
import sys

root = Path(sys.argv[1])
version_file = root / 'Info/version.json'
version = json.loads(version_file.read_text(encoding='utf-8-sig')) if version_file.exists() else {'version': 1}
version_file.parent.mkdir(exist_ok=True)
version['version'] += 1
version_file.write_text(json.dumps(version, ensure_ascii=False), encoding='utf-8')
main_file = root / 'MainUIText.json'
main = json.loads(main_file.read_text(encoding='utf-8-sig'))
main['dataList'][0]['content'] = '宿主验证用译文'
main_file.write_text(json.dumps(main, ensure_ascii=False), encoding='utf-8')
PY
printf '{"dataList":[{"id":1,"content":"新增测试文本"}]}' > "$root/StoryData/AddedTest.json"
: > "$root/.DS_Store"
build/host "$documents" on es-Test
echo 'simulated release with changed version, edited translation and extra JSON accepted'

for file in MainUIText.json StoryData/1D101A.json ${font_path:+"$font_path"}; do
    mv "$root/$file" "$work/original"
    build/host "$documents" off
    ln -s "$work/original" "$root/$file"
    build/host "$documents" off
    unlink "$root/$file"
    printf '{}' > "$root/$file"
    build/host "$documents" off
    mv "$work/original" "$root/$file"
    echo "missing, linked and replaced rejected: $file"
done

ln -s "$documents" "$work/LinkedDocuments"
build/host "$work/LinkedDocuments" off
for directory in LimbusL10n LimbusL10n/LimbusCompany_Data LimbusL10n/LimbusCompany_Data/Lang \
                 LimbusL10n/LimbusCompany_Data/Lang/es-Test \
                 LimbusL10n/LimbusCompany_Data/Lang/es-Test/StoryData; do
    mv "$documents/$directory" "$work/original"
    ln -s "$work/original" "$documents/$directory"
    build/host "$documents" off
    unlink "$documents/$directory"
    mv "$work/original" "$documents/$directory"
done
ln "$root/MainUIText.json" "$work/hardlinked"
build/host "$documents" off
rm "$work/hardlinked"
ln -s "$work/missing" "$root/linked"
build/host "$documents" off
rm "$root/linked"
mkfifo "$root/extra"
build/host "$documents" off
rm "$root/extra"
echo 'linked parents and subdirectory, hard link, broken link and FIFO rejected'

printf '{' > "$root/extra.json"
build/host "$documents" off
printf '{"dataList":[null]}' > "$root/extra.json"
build/host "$documents" off
rm "$root/extra.json"
# Damage a single byte without changing the file size.
cp "$root/MainUIText.json" "$work/original"
printf '!' | dd of="$root/MainUIText.json" conv=notrunc 2>/dev/null
build/host "$documents" off
printf '{"dataList":[]}' > "$root/MainUIText.json"
build/host "$documents" off
mv "$work/original" "$root/MainUIText.json"
mv "$root/Info/version.json" "$work/original"
build/host "$documents" on es-Test
for value in 'true' '0' '-1' '1.5' '"123"'; do
    printf '{"version":%s}' "$value" > "$root/Info/version.json"
    build/host "$documents" off
done
mv "$work/original" "$root/Info/version.json"
if [ -n "$font_path" ]; then
    font=$root/$font_path
    mv "$font" "$work/original"
    : > "$font"
    build/host "$documents" off
    dd if="$work/original" of="$font" bs=1024 count=1 2>/dev/null
    build/host "$documents" off
    cp "$work/original" "$font"
    python3 - "$font" <<'PY'
from pathlib import Path
import sys

with Path(sys.argv[1]).open('r+b') as font:
    font.seek(-1, 2)
    last = font.read(1)
    font.seek(-1, 2)
    font.write(bytes([last[0] ^ 1]))
PY
    build/host "$documents" off
    mv "$work/original" "$font"
    echo 'empty, truncated or corrupted font rejected'
fi
echo 'invalid JSON and text/version structure rejected'

# The fixtures use sparse files so the byte limits do not require large writes.
mkfile -n 8388609 "$root/large.json"
build/host "$documents" off
rm "$root/large.json"
mkfile -n 67108865 "$root/large.txt"
build/host "$documents" off
rm "$root/large.txt"
for i in 1 2 3 4; do mkfile -n 67108864 "$root/large$i.txt"; done
build/host "$documents" off
rm "$root"/large*.txt
mkdir -p "$root/depth/a/b/c/d/e/f/g/h/i/j/k/l/m/n/o/p"
build/host "$documents" off
rm -r "$root/depth"
mkdir "$root/many"
python3 - "$root/many" <<'PY'
from pathlib import Path
import sys

root = Path(sys.argv[1])
for i in range(16385):
    (root / str(i)).touch()
PY
build/host "$documents" off
rm -r "$root/many"
echo 'per-file, total-byte, directory-depth and entry-count limits enforced'

mv "$documents/LimbusL10n" "$documents/LimbusCN"
build/host "$documents" off
mv "$documents/LimbusCN" "$documents/LimbusL10n"
build/host "$documents" on es-Test
build/host "$1" on "$target"
echo 'disable and restore OK'
