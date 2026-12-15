#!/usr/bin/env bash
# build for windows from x64 linux
set -euo pipefail
cache="$PWD/.cache/windows"
out="$PWD/build/release/windows-x64"
mkdir -p "$cache" "$out"

fetch() {
    local file="$cache/$1" url="$2" hash="$3"
    if [[ ! -f "$file" ]] || ! echo "$hash  $file" | sha256sum -c --status; then
        curl -fsSL "$url" -o "$file.tmp"
        echo "$hash  $file.tmp" | sha256sum -c -
        mv "$file.tmp" "$file"
    fi
}

ray=https://media.githubusercontent.com/media/odin-lang/Odin/dev-2026-10/vendor/raylib/windows
fetch raylib.dll "$ray/raylib.dll" c62606798c3f736b479db7721aed884102060541b743fd81be3e687ac6de3e67
fetch raylibdll.lib "$ray/raylibdll.lib" 7320dd3a759d49f015da28738a1ac0a7f16714046038abbefb1f1035716a54da
fetch clay.lib https://raw.githubusercontent.com/nicbarker/clay/8c6ab72890d647db6e6a64036cdb94ab3d69b129/bindings/odin/clay-odin/windows/clay.lib \
    5520cb83e1fc5907bb263652287e61c03f58f5d516316fb449f4e8f71ca43164

mirror=https://fastly.mirror.pkgbuild.com/extra/os/x86_64
fetch crt.zst "$mirror/mingw-w64-crt-14.0.0-1-any.pkg.tar.zst" \
    a809d9b6608235e5b693f1ebda97aa6c3539783c84509cb8db3306ef56ad0a4f
if ! command -v nasm >/dev/null; then
    fetch nasm.zst "$mirror/nasm-3.02-1-x86_64.pkg.tar.zst" \
        3a749b14839e1ea665e42b991fa15dfb6e9fc871b8bf4f8a48a40b789edcf579
    bsdtar xf "$cache/nasm.zst" -C "$cache" usr/bin/nasm
    export PATH="$cache/usr/bin:$PATH"
fi

libs=(Kernel32 Bcrypt Advapi32 Winmm Gdi32 User32 Shell32 NtDll msvcrt)
archives=()
for lib in "${libs[@]}"; do
    archives+=("usr/x86_64-w64-mingw32/lib/lib${lib,,}.a")
done
bsdtar xf "$cache/crt.zst" -C "$cache" "${archives[@]}"
for lib in "${libs[@]}"; do
    ln -sfn "usr/x86_64-w64-mingw32/lib/lib${lib,,}.a" "$cache/$lib.lib"
done

root=$(odin root)
for dir in base core shared; do
    ln -sfn "$root/$dir" "$cache/$dir"
done
mkdir -p "$cache/vendor/raylib/windows" "$cache/ext/clay/windows"
cp "$root"/vendor/raylib/*.odin "$cache/vendor/raylib/"
cp "$cache/raylibdll.lib" "$cache/vendor/raylib/windows/"
cp ext/clay/*.odin "$cache/ext/clay/"
cp "$cache/clay.lib" "$cache/ext/clay/windows/"
ln -sfn "$PWD/ext/renderer" "$cache/ext/renderer"

ODIN_ROOT="$cache" odin build src -target:windows_amd64 -o:speed \
    -collection:ext="$cache/ext" -out:"$out/tag2p5.exe" \
    -windows-sdk-root:"$cache" -linker:lld -no-crt -no-thread-local \
    "-extra-linker-flags:/libpath:\"$cache\" \"$cache/msvcrt.lib\" /subsystem:windows"

cp "$cache/raylib.dll" "$out/"
