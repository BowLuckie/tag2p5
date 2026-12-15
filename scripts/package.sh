#!/usr/bin/env bash
set -euo pipefail

target=${1:-release}
case "$target" in
    release|linux|windows) ;;
    *) echo "Usage: bash scripts/package.sh [release|linux|windows]" >&2; exit 1 ;;
esac

version=${VERSION:-}
if [[ -z "$version" ]]; then
    read -r -p "Release version (Enter to skip): " version || true
fi
if [[ -n "$version" && ! "$version" =~ ^[A-Za-z0-9][A-Za-z0-9._+-]*$ ]]; then
    echo "Invalid version. Use letters, numbers, dots, underscores, + or -." >&2
    exit 1
fi

package() {
    local platform=$1
    shift
    local out="build/release/$platform"
    local folder="tag2p5-$platform"
    local archive="build/dist/$folder${version:+-$version}.zip"

    rm -rf "$out/assets"
    cp -R assets "$out/"
    bsdtar -acf "$archive" -s ",^,$folder/," -C "$out" "$@" assets
    echo "Created $archive"
}

mkdir -p build/dist
if [[ "$target" == release || "$target" == linux ]]; then
    make linux-bin
    package linux-x64 tag2p5
fi
if [[ "$target" == release || "$target" == windows ]]; then
    bash scripts/windows.sh
    package windows-x64 tag2p5.exe raylib.dll
fi
