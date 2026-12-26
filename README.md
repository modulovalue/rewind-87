# REWIND '87

A Roblox game vibecoded by my 12 year old cousin.

Hamburg, 1987. You're trapped inside a cassette tape. Dive in slow motion, sneak through neon docks and rewind time to fight beside your own echo. Ten levels, two bosses, one night on repeat.

**[Play it on Roblox](https://www.roblox.com/games/95977975774691)**

![REWIND '87](store/thumbnail-1-title.png)

## Development

Needs [Rojo](https://rojo.space), [Lune](https://lune-org.github.io/docs), [Selene](https://kampfkarren.github.io/selene) and the Dart SDK.

| Task | Command |
|---|---|
| Build the place file | `mkdir -p build && rojo build -o build/killtape.rbxl` |
| Check the level maps | `lune run tests/levels` |
| Check the music | `lune run tests/music` |
| Check purchases | `lune run tests/purchases` |
| Build a version with a bot that plays the game | `python3 bin/test_build.py <start level>` |
| Publish to Roblox | `dart run -r bin/publish.dart` |

Publishing reads a Roblox Open Cloud key from the macOS keychain entry `roblox-open-cloud`.

- `src/shared`: levels, weapons, enemies, story and shop items
- `src/server`: map builder, enemy behavior, saves and purchases
- `src/client`: controls, camera, interface, sound and enemy rendering
- `store`: store images and the Blender scenes behind them
