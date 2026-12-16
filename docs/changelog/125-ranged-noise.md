# Ranged enemies investigate noise (#125)

**What changed**
- `RangedUnit` is now a NoiseBus listener. Hearing a noise wakes it and makes the
  noise source its investigation target.
- Ranged units hear 2 cells farther than the noise loudness
  (`CombatConfig.RANGED_UNIT_NOISE_HEARING_BONUS`, also in the debug tunables table).
  Closed doors still cut that boosted loudness by 2 each.
- NoiseBus supports an optional `noise_hearing_bonus()` method on listeners.
- While it can't see the knight, an investigating unit steps toward the source each
  turn (breaking closed doors like a normal chase). On arrival it stops, goes back to
  sleep and waits there until it sees the knight. Seeing the knight cancels the
  investigation and resumes the normal ranged behavior, including on turns where a
  warning shot is already telegraphed.
- A ranged unit ignores the noise of a door it breaks itself (other listeners still
  hear it), so breaking a door doesn't replace its investigation or chase target.
- The investigation target is saved in the mid-floor snapshot (`investigate` field on
  ranged rows). Older saves without the field still load.

**Why**
Design doc "Enemy Noise Reactions": ranged enemies investigate noise.

**Affected systems**
NoiseBus, RangedUnit, RunSnapshot validation, CombatConfig/tunables.

**Tests**
Headless import, script-error scan, full GUT suite. New tests in
`tests/enemies/test_ranged_unit.gd` and `tests/core/test_run_snapshot.gd`. Updated
`test_other_enemy_types_ignore_noise` because ranged units now listen.

**Risks / follow-ups**
- Waiting at the source is done by setting `awake = false`, so the unit needs line of
  sight again before it chases. This is my reading of "stays there".
- If the source cell is unreachable, the unit stops investigating where it is.
- Swarm noise behavior is unchanged.
