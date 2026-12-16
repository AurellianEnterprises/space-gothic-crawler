# Spike traps (#157)

Spikes give the knight and enemies a visible, constant obstacle. A distinct
placeholder tile stays active and applies standard hazard damage once per
entry, using final positions at hazard resolution.

- Generation uses the spikes stream after cycling hazards. Floor 1 is clear,
  floors 2-6 get one spike and floors 7-10 get two where space allows.
- Chest and currency guard placement reserve spikes, including guard placement
  in the simulator.
- Snapshots validate coordinates against seeded placement. Resume initializes
  occupancy so waiting does not repeat damage. Older mid-floor saves keep the
  current floor spike-free.

Headless import and script scan passed. GUT passed 4 spike tests and all
576 tests. Follow up on phone readability and counts during balancing.
Changes to seeded placement will need to account for saved coordinates.
