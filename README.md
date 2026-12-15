# Tag 2.5

A local multiplayer tag game with physics, built in [Odin](https://odin-lang.org/) with [Raylib](https://www.raylib.com/) and [Clay](https://github.com/nicbarker/clay).

One player is it, marked with an arrow on their head, and if any other player contacts them, they become the tagged player. as of right now,
only one player can be tagged at a time. Once the timer ends, the player who is it will lose.

p1 is controlled by A and D keys and p2 is left and right arrows.

## Building

Requires the [Odin compiler](https://odin-lang.org/) with vendor libraries installed.

```sh
make build    # debug build: build/debug/tag2p5
make          # build and run
make gdb      # build and run under gdb
make release  # Linux and Windows x64 ZIPs
make linux    # Linux x64 ZIP only
make windows  # Windows x64 ZIP only
make clean    # remove build outputs, keeping cached dependencies
```

### Release builds from x86-64 Linux

`make release` (or `bash scripts/package.sh`) builds both platforms and asks
for the version once. Each build stages the optimized game and assets in
`build/release/<platform>/` and writes a ZIP to `build/dist/` that extracts into a single
`tag2p5-<platform>/` folder. Run the game from that folder so it can find `assets/`.

- `make linux` → `tag2p5-linux-x64.zip`. Run `./tag2p5`. Raylib is linked statically.
- `make windows` → `tag2p5-windows-x64.zip`. Run `tag2p5.exe` alongside the bundled `raylib.dll`.

Press Enter for the names above, or enter
`v1.1.0-beta.1` for a name like `tag2p5-linux-x64-v1.1.0-beta.1.zip`.
To skip the prompt, pass the version directly: `make release VERSION=v1.1.0-beta.1`.

Packaging uses Bash and `bsdtar`. Install `curl` and `sha256sum` for dependency
downloads, plus `lld-link` for Windows. Downloads are verified and cached in `.cache/`.

## Making Maps

Maps are defined by a directory under `assets/arenas/<name>/` containing:

- **`<name>.txt`**: arena config, see format below
- **`*.json`**:  a Tiled `.tmx` exported as JSON, must use the "Embed in Map" option when adding the tileset to Tiled, otherwise the parser will fail
- **`*.png`**: tileset image, parallax background layers, and a thumbnail

### Arena config format

```
name: grass
layer: bg3.png 0.6
layer: bg2.png 1
layer: bg.png 1.2
tilemap: pretty.json
thumb: grasscover.png
```

| Key | Purpose |
|-----|---------|
| `name` | Display name shown on the map select screen |
| `layer` | A parallax background image and its scroll factor (lower = slower, i.e. farther away) |
| `tilemap` | Path to the Tiled JSON export |
| `thumb` | Thumbnail image shown in the map select screen |

### Tileset properties

For spawn markers, add a **string** property named `player` or `spring` to the corresponding tile in Tiled. Leave its value empty. Place those tiles in the map to set spawn positions. The loader removes markers before generating collision and drawing the map. Tile indices don't matter.

For collision, add a list of floats named `c` (legacy names also work). The floats define a polyline as `(x0, y0, x1, y1, ...)` in normalized tile coordinates where `(0,0)` is top-left and `(1,1)` is bottom-right. Segments are drawn between consecutive points to form collision geometry.

Recommended tile size is 16×16, matching `PLAYER_RAD`.

## Tech

- **Odin** — language
- **Raylib** — windowing, rendering, input, texture loading
- **Clay** — ui
- **Tiled** — map editor

## License

Public domain ([Unlicense](https://unlicense.org)).
