# Patrol near unreachable noises (#208)

Elites and ranged units used to wait awake when every neighbor was outside
the patrol radius of a blocked noise. Their investigation now uses the
existing door-aware search to find the reachable tile with the smallest
Manhattan distance to the source. Ties keep the first tile reached in
turn order. The unit walks there and uses its usual radius-two patrol.

The existing investigation coordinates save the chosen destination during
approach and patrol. A temporary blockage can redirect an investigation
even if it clears later. A new noise or sight of the knight still takes
priority. A unit with no legal neighbors still waits.

Verification covers headless import, script error scan and the full GUT
suite. The new test compares both enemy types with and without a barrier
and replays the same seed with restores during approach and patrol.
No save format changes or planned follow-ups.
