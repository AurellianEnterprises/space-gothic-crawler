# Roadmap

Snapshot of `main` at `6594769` and the open queue on 16 December 2026.
See [project state](PROJECT_STATE.md) for playable features, [architecture](ARCHITECTURE.md)
for implementation details and the [design priorities](design/GAME_DESIGN.md#development-priority) for direction.

## Now

Claude is refreshing the project state and roadmap (#123). No other `agent-ready` issue is claimed.

## Next

The open `agent-ready` queue, oldest first. #129 and #131 build on the per-slot win
streak, so they should wait for #128.

- #124 Closed doors reduce noise range.
- #125 Ranged enemies investigate noise.
- #126 Elite enemy v1: a tougher counterpart that investigates noise.
- #127 Fire vents: a second cycling floor hazard.
- #128 Win streak per save slot.
- #129 Shepherd streak shield, once the per-slot win streak (#128) merges.
- #130 Persistent upgrade discovery per save slot.
- #131 Streak difficulty changes enemy composition. It reads the per-slot streak from #128.
- #132 Bosses and the Warden turn toward noise.
- #133 Challenge runs that do not change slot progress.
- #134 Share card: a mission debrief image after a run.

## Later

- Refine the art and audio.
- Have the owner tune enemy movement styles, health, damage, prices, electric strip counts
  and door noise using playtests and balance reports.

## Deferred

- Other endings and the boss's offer.
- Skill respec.

## Release Blockers

- Complete App Store preparation.
