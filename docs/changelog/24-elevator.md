# Elevator travel (#24)

- Stepping onto the double chevron takes the knight one way to the next sector.
  The HUD shows the floor number below the hearts.
- Main replaces floor views and movement bindings between turns so neither group of
  demons gets an attack during travel. Health, seed and turn count carry over.
- Headless import and script scan passed. All 127 GUT tests passed, including the
  ten-floor traversal and portrait HUD layout tests in `tests/world/test_elevator.gd`.
- Physical device layout remains unverified. Floor 10 keeps normal movement and
  enemy turns until endings are implemented.
