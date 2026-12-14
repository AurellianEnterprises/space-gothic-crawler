# Skill tree data and prerequisites (#57)

The flat upgrade list is now a tree with three branches (Blade, Gun, Spirit) and eight
picks. A second-tier pick can only be bought once its prerequisite is owned or in the same
basket. Taking a prerequisite back out of the basket also drops the picks that needed it.

New effects:
- **Quick Shove** shortens the shove cooldown by one turn per level, never below 1.
- **Steadfast** turns on directional defense, so a frontal hit costs at most half a heart.

Wide Sweep, Piercing Shot and Dash are in the data but hidden and can't be bought until
#58 adds their behaviour.

The upgrade screen lists the picks that can be added now plus those in the basket, so rows
appear and disappear as the basket changes. Picks that are already maxed no longer show.
Up to five rows can show at once, which is too tall for a 1080x1920 screen, so the rows now
scroll above a fixed footer. The button being tapped doesn't move when rows change.

Affected systems: upgrade data and rules (`UpgradeConfig`, `UpgradeDef`, `SkillTree`,
`RunUpgrades`, `UpgradeTable`), the shove cooldown, the upgrade screen, and two new
placeholder icons.

Tests: the headless import scan was clean and all 248 GUT tests passed. An existing test
that expected three rows on an open table now expects four, because Quick Shove was added.

Risks: touch scrolling hasn't been tried on a phone. A drag that starts on a plus or minus
button doesn't scroll.

Follow-ups: #58 (behaviour picks) and #59 (tree screen, which can use `tree_position`).
