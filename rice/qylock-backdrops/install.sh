#!/usr/bin/env bash
set -euo pipefail

package=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
destination="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/wallpapers/local.qylock.backdrops"

install -Dm644 "$package/metadata.json" "$destination/metadata.json"
install -Dm644 "$package/contents/config/main.xml" "$destination/contents/config/main.xml"
for file in "$package"/contents/ui/*; do
    if [[ -f "$file" ]]; then
        install -Dm644 "$file" "$destination/contents/ui/${file##*/}"
    fi
done

assets="$destination/contents/ui/assets"
mkdir -p "$assets"
for asset in "$package"/contents/ui/assets/*; do
    ln -sfn -- "$asset" "$assets/${asset##*/}"
done
# Remove links from the previous installation that the catalog no longer uses.
for asset in "$assets"/*; do
    if [[ -L "$asset" && ! -f "$package/contents/ui/assets/${asset##*/}" ]]; then
        unlink -- "$asset"
    fi
done
