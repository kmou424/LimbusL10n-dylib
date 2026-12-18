#!/bin/sh
set -eu
: "${1:?set DOCUMENTS to a directory containing LimbusCN/LimbusCompany_Data}"
source=$1/LimbusCN/LimbusCompany_Data/Lang/LLC_zh-CN
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The standalone host's actual bundle metadata must stop the constructor before resource lookup.
constructor_log=$(build/host versions 2>&1)
printf '%s\n' "$constructor_log"
printf '%s\n' "$constructor_log" | grep -q 'LimbusCN: disabled:'
if printf '%s\n' "$constructor_log" | grep -Eq 'LimbusCN: (resources rejected|Unity localization unavailable|language registered)'; then
    exit 1
fi
build/host "$1" on
root=$work/Documents/LimbusCN/LimbusCompany_Data/Lang/LLC_zh-CN
documents=$work/Documents
mkdir -p "$root"
# Never mutate the input, even when a parent of the input is a symlink.
cp -R "$source/." "$root/"
build/host "$documents" on

# Simulate a new text release while preserving the structure and existing IDs.
python3 - "$root" <<'PY'
import json
from pathlib import Path
import sys

root = Path(sys.argv[1])
version_file = root / 'Info/version.json'
version = json.loads(version_file.read_text(encoding='utf-8-sig'))
version['version'] += 1
version_file.write_text(json.dumps(version, ensure_ascii=False), encoding='utf-8')
main_file = root / 'MainUIText.json'
main = json.loads(main_file.read_text(encoding='utf-8-sig'))
main['dataList'][0]['content'] = '宿主验证用译文'
main_file.write_text(json.dumps(main, ensure_ascii=False), encoding='utf-8')
PY
printf '{"dataList":[{"id":1,"content":"新增测试文本"}]}' > "$root/StoryData/AddedTest.json"
: > "$root/.DS_Store"
build/host "$documents" on
echo 'simulated release with changed version, edited translation and extra JSON accepted'

for file in MainUIText.json StoryData/1D101A.json Info/version.json Font/Context/ChineseFont.ttf; do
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
for directory in LimbusCN LimbusCN/LimbusCompany_Data LimbusCN/LimbusCompany_Data/Lang \
                 LimbusCN/LimbusCompany_Data/Lang/LLC_zh-CN \
                 LimbusCN/LimbusCompany_Data/Lang/LLC_zh-CN/StoryData; do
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
for value in 'true' '0' '-1' '1.5' '"123"'; do
    printf '{"version":%s}' "$value" > "$root/Info/version.json"
    build/host "$documents" off
done
mv "$work/original" "$root/Info/version.json"
font=$root/Font/Context/ChineseFont.ttf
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
echo 'invalid JSON, text/version structure, and empty, truncated or corrupted font rejected'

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

mv "$documents/LimbusCN" "$work/disabled"
build/host "$documents" off
mv "$work/disabled" "$documents/LimbusCN"
build/host "$documents" on
build/host "$1" on
echo 'disable and restore OK'
