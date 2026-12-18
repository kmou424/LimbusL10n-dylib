#!/bin/sh
set -eu
: "${1:?set DOCUMENTS to a directory containing LimbusCN/LimbusCompany_Data}"
source=$1/LimbusCN/LimbusCompany_Data/Lang/LLC_zh-CN
build/host "$1" on
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
root=$work/LimbusCN/LimbusCompany_Data/Lang/LLC_zh-CN
mkdir -p "$root"
# Never mutate the input, even when a parent of the input is a symlink.
cp -R "$source/." "$root/"
build/host "$work" on
for file in MainUIText.json StoryData/1D101A.json Info/version.json Font/Context/ChineseFont.ttf; do
    mv "$root/$file" "$work/original"
    build/host "$work" off
    ln -s "$work/original" "$root/$file"
    build/host "$work" off
    unlink "$root/$file"
    printf '{"version":2026121800}' > "$root/$file"
    build/host "$work" off
    mv "$work/original" "$root/$file"
    echo "missing, linked and replaced rejected: $file"
done
printf '{' > "$root/extra.json"
build/host "$work" off
rm "$root/extra.json"
# Damage a single byte without changing the file size.
printf '!' | dd of="$root/MainUIText.json" conv=notrunc 2>/dev/null
build/host "$work" off
cp "$source/MainUIText.json" "$root/MainUIText.json"
mv "$work/LimbusCN" "$work/disabled"
build/host "$work" off
mv "$work/disabled" "$work/LimbusCN"
build/host "$work" on
build/host "$1" on
echo 'extra file, same-size corruption, disable and restore OK'
