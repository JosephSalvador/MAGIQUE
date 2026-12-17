#!/usr/bin/env bash
set -euo pipefail
dir="${1:?release directory required}"
[[ "$dir" =~ ^/tmp/magique-pos-[0-9]+$ ]] || exit 2
hash=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["sha256"])' "$dir/manifest.json")
[[ "$hash" =~ ^[a-f0-9]{64}$ ]] || exit 2
echo "$hash  $dir/$hash.zip" | sha256sum --check --status
target=/app/wwwroot/uploads/desktop-pos
docker exec -u 0 mbos-api mkdir -p "$target"
docker cp "$dir/$hash.zip" "mbos-api:$target/$hash.zip.new"
docker cp "$dir/Magique-Bar-Setup.exe" "mbos-api:$target/setup.exe.new"
docker cp "$dir/starter.zip" "mbos-api:$target/starter.zip.new"
docker cp "$dir/manifest.json" "mbos-api:$target/manifest.json.new"
docker exec -u 0 mbos-api sh -c 'mv "$1/setup.exe.new" "$1/setup.exe" && mv "$1/$2.zip.new" "$1/$2.zip" && mv "$1/starter.zip.new" "$1/starter.zip" && mv "$1/manifest.json.new" "$1/manifest.json"' sh "$target" "$hash"
rm -f "$dir/Magique-Bar-Setup.exe" "$dir/$hash.zip" "$dir/starter.zip" "$dir/manifest.json" "$dir/publish-desktop-pos.sh"
rmdir "$dir"
