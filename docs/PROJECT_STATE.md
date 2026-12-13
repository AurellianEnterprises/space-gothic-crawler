# Project state

## Current milestone

Project skeleton (issue #2).

## Works

- Godot 4.8 project settings
- `RngService`: seeded, named random streams
- GUT 9.7.1 in `addons/gut`, with tests for `RngService`

## Partially implemented

Nothing.

## Known issues

- There is no main scene yet, so running the project from the editor asks for one.
- Importing with Godot 4.8 adds new default fields to GUT's `.import` files. Don't commit those
  changes; `git restore addons/gut` undoes them.

## Next recommended task

Start the movement and turn system.
