# Mobile Charge (#274)

Mobile Charge follows Charged Shot in the Gun branch. Its placeholder icon shows
a blue shot above two movement arrows. The base cost of 14 continues the 10, 12
progression and remains a balance choice for review.

The input layer now permits key moves and tapped paths while holding a charge
with this pick. Existing movement handles AP, facing and hazards. The targeting
line and release use the new position. Older saved layouts gain the empty slot
without granting the upgrade.

Godot headless import had no script errors. All 831 GUT tests passed, including
charged movement through a hazard, full damage, save restoration and tree layout.
No device playtest was performed. Follow up on pricing during balance testing.
