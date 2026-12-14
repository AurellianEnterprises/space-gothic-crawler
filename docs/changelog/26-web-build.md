# Web build on GitHub Pages (#26)

## What changed
- New workflow `.github/workflows/web-build.yml`: every push to `main` (or a manual run) exports the
  game for the web and publishes it to https://aurellianenterprises.github.io/space-gothic-crawler/.
- New `export_presets.cfg` with one `Web` preset: single-threaded, because GitHub Pages can't send the
  headers threaded builds need. Tests and GUT are left out of the build.
- Web only: the stretch aspect is `keep_width`. Wide browser windows show the portrait game centered
  between black bars; tall phones are filled as before. Native builds keep `expand`.
- `build/` is gitignored except for its `.gdignore`, which stops Godot from importing exported files.
- README links to the build.

## Why
The owner can try every merge in a browser without installing anything.

## Affected systems
CI (new workflow only; `ci.yml` and `two-key.yml` are unchanged), project settings, docs. No gameplay
or input code changed. The web renderer is already `gl_compatibility` by default, so no override was
added.

## Tests run
- Import, script-error scan and GUT: all passing.
- Local export with the official 4.8 template, played in headless Edge from a static server without
  COOP/COEP headers. With emulated touch, two swipes and a tap on each of the four buttons cost exactly
  one turn each. On desktop, the W key and a mouse click on the melee button worked.

## Risks / follow-ups
- The workflow itself can't run before it is on `main`.
- Not tried on a real phone.
