# Turn system core (#8)

- **What changed:**
  - Added `scripts/core/turn_action.gd` (`TurnAction`), a `RefCounted` data class defining structured action types (`MOVE`, `TURN`, `WAIT`, `MELEE`, `RANGED`, `UTILITY`, `INTERACT`), default turn-consumption rules (`INTERACT` defaults to free; all others consume a turn), explicit `consumes_turn` overrides, optional payload data, and factory helpers.
  - Added `scripts/core/turn_manager.gd` (`TurnManager`), a plain `RefCounted` class managing the synchronous, event-driven turn loop with turn counter, `turn_started(turn)`, `player_acted(action)`, and `turn_ended(turn)` signals, re-entrancy protection, and deterministic FIFO actor registration/resolution.
  - Added GUT unit tests in `tests/core/test_turn_manager.gd` covering action turn costs, free actions, signal and actor execution order, re-entrancy rejection, dynamic actor registration/unregistration and freed `Node` pruning, determinism, and reset behavior.
  - Added a "Turn System" section to `docs/ARCHITECTURE.md` and removed "Turn resolution" from "Not built yet".
- **Why:** establishes the deterministic, pure-logic turn loop that grid movement (#9), input abstraction (#10), player attacks (#13), and future enemy AI build on without running anything in `_process` or `_physics_process`.
- **Affected systems:** `scripts/core/` (new turn system), `tests/core/`, `docs/ARCHITECTURE.md`.
- **Tests run:**
  - `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` (exit 0)
  - `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no matches)
  - `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (exit 0, 20/20 tests passed, 135 assertions)
- **Risks:**
  - `TurnManager` is a plain `RefCounted` class rather than an autoload; callers that connect closures capturing the `TurnManager` instance itself should disconnect or reset when disposing to avoid `RefCounted` reference cycles.
  - `TurnManager` resolves actions synchronously; if future animations need to play visually between player and actor turns, presentation should animate from emitted turn events or gate the next `submit_action()` call rather than running simulation in `_process`.
- **Follow-ups:** #9 (grid, facing and player movement rules), #10 (input abstraction feeding `TurnAction`s into `TurnManager`), #13 (player attacks).
