# Vacuum breaches on floors 5–10 (#152)

Vacuum breaches add a cycling positioning hazard. A sealed hatch pulses a warning before opening, pulling an adjacent actor and applying the same damage as a vent. Displacement clears attack warnings tied to the old cell.

Generation shares the vent placement rules with an independent seeded stream. Keeping the elevator and its four neighbors clear prevents damage during descent. Mid-floor snapshots store cycle ticks and rebuild missing ticks from the seed for older saves.

Godot headless import passed with no script errors. GUT passed 542/542, including seven new tests covering placement, tiles, damage, pulls, warning cancellation and saves.

An occupied breach blocks further pulls to keep saves valid. Simultaneous pulls favor the knight, then roster order. Review that priority and check placeholder readability on device.
