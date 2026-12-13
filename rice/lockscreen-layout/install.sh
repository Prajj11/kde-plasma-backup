#!/usr/bin/env bash
set -euo pipefail

source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
system=/usr/share/plasma/shells/org.kde.plasma.desktop
destination="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/shells/org.kde.plasma.desktop"
if [[ -e "$destination" && ! -f "$destination/.rice-lockscreen" ]]; then
    printf 'Existing Plasma shell override at %s\n' "$destination" >&2
    exit 1
fi

stage=$(mktemp -d)
trap 'rm -r -- "$stage"' EXIT
cp -a "$system/contents/lockscreen" "$stage/lockscreen"
(cd "$stage/lockscreen" && git apply --check "$source_dir/layout.patch" && git apply "$source_dir/layout.patch")
cp "$source_dir/"{PixelClock,UnlockLayout}.qml "$stage/lockscreen/"
rm -rf -- "$destination/metadata.json" "$destination/contents"
install -d "$destination/contents/lockscreen"
cp -a "$system/metadata.json" "$destination/metadata.json"
for entry in "$system"/contents/*; do
    if [[ "${entry##*/}" != lockscreen ]]; then
        cp -a "$entry" "$destination/contents/${entry##*/}"
    fi
done
cp -a "$stage/lockscreen/." "$destination/contents/lockscreen/"
touch "$destination/.rice-lockscreen"
