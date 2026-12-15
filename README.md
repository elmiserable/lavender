# Farm Roguelite (working title)

A 2D top-down game mixing farming-life sim, fast roguelite combat and
co-op exploration. Made with [Godot 4.7](https://godotengine.org) (free, MIT licence)
and GDScript.

## What's in it so far
- A small farm map: grass, a pond, a tilled field and a stone path.
  Water blocks the player.
- A player who walks in 8 directions and can **dash** (short burst of speed with a cooldown).
- Controls: WASD / arrow keys + Space to dash, a gamepad, or on phones an
  on-screen joystick (touch the left half of the screen) and a DASH button.
- Automatic tests (GUT) that run without a screen.
- Builds for Windows (.exe) and the web (plays in a phone browser).

## Where things live
| Folder | What it's for |
|---|---|
| `scenes/` | The game's building blocks (`main.tscn` is the farm, `player.tscn` the player) |
| `scripts/` | The code. `player.gd` = movement and dash, `world.gd` = the map, `touch_controls.gd` = phone controls, `game_input.gd` = keyboard/gamepad keys |
| `art/` | Placeholder pixel art (16×16 tiles) |
| `tests/unit/` | Automatic tests |
| `addons/gut/` | The test tool (GUT), free and open source |

## Running it yourself (on a computer)
1. Download Godot 4.7.2 (standard, not .NET) from godotengine.org.
2. Open Godot, choose **Import**, pick this folder's `project.godot`.
3. Press **F5** (or the ▶ play button).

## Tests and builds from the command line
```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd            # run tests
godot --headless --path . --export-release "Windows" build/windows/FarmRoguelite.exe
godot --headless --path . --export-release "Web" build/web/index.html
```
Every push to `main` does all of this automatically on GitHub
(see `.github/workflows/build.yml`) and updates the web version online.
