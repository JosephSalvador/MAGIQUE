#!/usr/bin/env bash
set -euo pipefail
dir="${1:?release directory required}"
[[ "$dir" =~ ^/tmp/pos-[0-9]+-[0-9]+$ ]] || exit 2
cd "$dir"
read -r hash version sdk < current.txt
[[ "$hash" =~ ^[a-f0-9]{64}$ && "$version" =~ ^[0-9.+]+$ && "$sdk" =~ ^[0-9]+$ ]] || exit 2
echo "$hash  pos.apk" | sha256sum -c -
target=/app/wwwroot/uploads/android-pos
docker exec -u 0 mbos-api mkdir -p "$target"
docker cp pos.apk "mbos-api:$target/$hash.apk"
docker cp current.txt "mbos-api:$target/current.new"
docker exec -u 0 mbos-api mv "$target/current.new" "$target/current.txt"
rm -f pos.apk current.txt publish-android.sh
rmdir "$dir"
