# Plasma shots and boss hit feedback (#235)

The knight's blue plasma ball travels to the resolved stop point and sends
out an expanding ring at each enemy hit. Piercing shots continue past the
first impact. AttackEffects clears both the ball and rings on floor changes.

The Warden and final boss now flash crimson so hits stand out against pale
art. Their health bars show fractions of a melee hit, making each point of
gun damage visible. The flash affects only the sprite.

Affected systems include the ranged visual callback, attack effects, both
boss views and health pips. Combat resolution and save data are unchanged.

Headless Godot import and GUT cover straight and angled shots, blockers,
misses, piercing, hit tint and fractional pips. Check timing and contrast on
a phone during playtesting. Impacts mark the cell hit even if an enemy moves
or dies before the animation finishes.
