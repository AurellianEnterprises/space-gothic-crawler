# Space Gothic Crawler

**[Play the latest build](https://aurellianenterprises.github.io/space-gothic-crawler/)** in a phone or desktop browser.

Guide one holy knight through a corrupted space station in this portrait-first, turn-based space-gothic dungeon crawler. Fight demons on a grid where each step changes which way you face. The game uses Godot 4.8 and GDScript and targets iPhone and iPad first.

**Work in progress** — Ten playable floors with basic demons, melee and ranged combat, death and restart.

## Controls

| Action | Keyboard | Touch |
| --- | --- | --- |
| Move and face that direction | WASD or arrow keys | Swipe |
| Turn in place | Q / E to rotate left / right | Tap on the side of the knight you want to face |
| Strike the three cells ahead | J | Melee button |
| Shoot straight ahead | K | Ranged button |
| Spend a turn without a utility effect yet | L | Utility button |
| Wait | Space | Wait/interact button |
| Toggle seed, turn and facing | F3 | — |

Escape and P send a pause request. There is no pause menu yet.

## Run and test

From the repository root in PowerShell, use Godot 4.8 with `godot` on your PATH.
Import first, then launch [the main scene](scenes/main.tscn).

```powershell
godot --headless --path . --import 2>&1 | Tee-Object -FilePath import.log
Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'
godot --path .
```

The search should print nothing. Godot can exit successfully even with script errors.
After closing the game, run the bundled GUT suite and check for exit code 0.

```powershell
godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

## Find your way around

- `scenes/` contains the playable scene. `scripts/` holds game rules, generation, input, views and UI.
- `assets/placeholder/` contains provisional art.
- `tests/` mirrors the scripts. `addons/gut/` contains the test runner.
- `docs/` contains the [design](docs/design/GAME_DESIGN.md), [architecture](docs/ARCHITECTURE.md), [project state](docs/PROJECT_STATE.md), [roadmap](docs/ROADMAP.md) and [changelog](docs/changelog/).

Read the [crew rules](AGENTS.md) before contributing.
