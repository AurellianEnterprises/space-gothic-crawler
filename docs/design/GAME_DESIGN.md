# Space-Gothic Mobile Dungeon Crawler — Project Description

## Project Overview

This project is a **portrait-first, mobile, grid-based, turn-based dungeon crawler** built in **Godot**, targeting **iPhone and iPad first** while preserving architecture that can support landscape layouts and a future PC port.

The game is designed around a **single fixed player character**, a holy knight deployed into a corrupted space station or ship to purge demonic forces and reclaim the structure for the flock.

The visual theme is **simple 2D pixel art with a space-gothic aesthetic**, leaning more heavily toward derelict sci-fi architecture than traditional fantasy architecture. The environment should combine:

- ruined stations and ships
- bulkheads
- airlocks
- conduits
- machinery
- reactor spaces
- habitation decks
- command areas
- gothic arches
- reliquaries
- shrines
- cathedral influences
- crusader imagery
- biomechanical corruption

The project should prioritize the **gameplay loop, readability, replayability, positioning, and tactical decision-making** over narrative complexity.

The game should contain minimal written dialogue. Nearly all mechanics should be communicated visually through animation, silhouettes, positioning, color, effects, sound, and environmental design.

---

# Core Design Principles

## Player-Focused Tactical Simplicity

The core philosophy is:

> **Simple individual mechanics, deep interactions between them.**

The game should not overwhelm the player with large numbers of enemy mechanics, skills, resources, status effects, or contextual rules.

Instead:

- enemy archetypes should be simple
- each archetype should be learnable within one or two encounters
- complexity should arise from enemy combinations
- positioning should be the primary tactical consideration
- the player should be able to understand most situations at a glance

The enemy-design philosophy should draw inspiration from the original **Halo: Combat Evolved**, where a limited set of strongly differentiated archetypes creates depth through encounter composition.

---

# Platform and Technical Direction

## Target Platforms

Primary target:

- iPhone
- iPad

Architecture must preserve future compatibility with:

- landscape mobile layouts
- PC
- keyboard
- controllers

The game is portrait-first, but UI systems should use responsive anchors and layout containers rather than hard-coded positions.

Touch controls should be abstracted from game actions so the same gameplay functions can later map cleanly to keyboard or controller input.

---

# Engine

Use **Godot**.

Default scripting language should be **GDScript** unless there is a compelling technical reason to use something else.

The project should favor:

- lightweight architecture
- modular systems
- event-driven gameplay logic
- deterministic game state
- local-first operation
- mobile-friendly performance
- straightforward maintainability

---

# Performance Philosophy

The game is intentionally suitable for modern mobile hardware.

Performance should be preserved through rules such as:

- enemy AI executes on turns, not every frame
- pathfinding should not run continuously
- procedural generation should be deterministic and controlled
- only necessary floor state should remain active
- save data should serialize game state rather than entire scenes
- pixel-art assets should remain lightweight
- sprite atlases should be used where practical
- object pooling may be used when appropriate
- the adaptive encounter director should be event-driven
- simulation should remain idle while the player is idle

Target normal presentation should comfortably support 60 FPS while minimizing unnecessary CPU and battery usage.

---

# Run Structure

A successful run should normally take approximately:

**20–40 minutes**

The dungeon contains:

**10 floors / sectors**

Each sector should act as a natural stopping point.

The game must support reliable suspend/resume so players can complete runs across multiple shorter sessions.

Floor size should generally increase as the player progresses.

Difficulty should also increase through:

- larger floor layouts
- more branches
- more complex room geometry
- environmental hazards
- increasingly dangerous enemy compositions
- higher-rank counterpart enemies
- minibosses
- bosses

The game should still favor combat complexity over excessive map sprawl.

---

# Fixed Sector Progression

The 10 sectors appear in a fixed order.

A recommended structure is:

1. Docking / Cargo
2. Habitation
3. Industrial / Foundry
4. Hydroponics / Life Support
5. Reliquary / Chapel
6. Security / Armory
7. Research / Apothecarion
8. Reactor / Engine Sanctum
9. Command / Bridge
10. Cathedral Core / Beacon

The precise procedural layout inside each sector changes by seed.

---

# Procedural Generation and Seeds

Dungeons are procedurally generated from a deterministic seed.

The seed should govern all meaningful run randomness, including:

- dungeon layout
- room structure
- enemy placements
- enemy composition rolls
- miniboss types
- miniboss reward types
- environmental hazards
- skill-tree shuffle
- skill-tree branch connections
- other run-defining randomness

The seed should be visible from the pause menu.

Players should be able to:

- replay a seed
- share a seed
- compete on identical runs
- compare results without worrying about luck differences

---

# Challenge Runs

Challenge runs reproduce:

- the dungeon seed
- the original difficulty tier
- all deterministic run structure

Challenge runs are fully isolated from persistent progression.

They must NOT affect:

- win streak
- streak shield
- permanent upgrade discovery
- persistent progression of any kind

Challenge runs may still expose undiscovered upgrades during that run, but they do not permanently reveal them.

Quicksave and resume must remain available in challenge mode.

The player's time should always be respected.

---

# Challenge Run Statistics

A completed challenge run should generate a shareable run record containing:

- seed
- difficulty level from 0–7
- in-game completion time
- damage taken
- enemies killed
- floors sanctified
- ending achieved

Completion time should measure actual active play time rather than real-world elapsed time across suspended sessions.

The game should allow the player to export this run record as an image file through the phone's native sharing functionality.

No account system or online leaderboard is required for the first public version.

---

# Share Card

The shareable run image should resemble an **in-universe mission debrief** rather than a generic scorecard.

The card should use the space-gothic art direction.

Its visual framing should change based on ending:

- Antichrist
- Call of Aid
- Shepherd's Ending

The card should also display run corruption visually.

Biomechanical corruption should rise from the bottom of the image like a reservoir level.

A carved measurement scale should visually communicate the difficulty level.

Difficulty 0 should show little or no corruption.

Difficulty 7 should show the biomechanical corruption reaching near the top.

The effect should resemble a rising flood or contamination level rather than discrete theme presets.

---

# Core Player Character

The player controls one fixed knight.

No character creator is required.

The player character should use a hybrid visual design:

**crusader + space-age battle suit**

The holy imagery should be obvious but restrained.

The player should immediately read as a holy knight without the design becoming excessively ornate.

Possible cues:

- restrained cross motifs
- recognizable crusader silhouette
- practical armored battle suit
- space-age weaponry
- reinforced boots
- compact backpack or life-support structure
- helmet or helm motifs derived from medieval armor

---

# Controls

Primary mobile controls:

- tap to rotate/change facing
- swipe to turn and face the swipe direction (tap a tile to move)
- attack/action buttons on the HUD
- dedicated Wait/Interact button

Turning consumes a turn.

Movement consumes a turn.

Attacks consume turns.

The player should also have a dedicated Wait action.

Wait consumes one turn and performs no other action.

This allows tactical manipulation of:

- enemy movement
- attack telegraphs
- hazards
- patrol patterns
- charged attacks
- positioning

---

# Wait / Interact Button

The Wait button doubles as the Interact button.

It should use a triangle/play-style symbol.

There should be no text label.

The symbol changes color when an interaction is available.

All interaction types use the same active color.

Possible interactions include:

- door opening
- door closing
- planting a cross
- using an altar
- activating the ending beacon
- using an elevator
- interacting with similar world objects

Door interaction is a free action.

Large game-state transitions such as planting the cross or using an elevator do not need to obey normal turn logic because they substantially alter the tactical state.

---

# Doors

Ordinary doors:

- may be opened
- may be closed
- may be broken
- have standardized durability
- have standardized noise behavior

All ordinary doors should behave mechanically the same.

Visual variants are allowed.

Opening or closing a door:

- does not consume a turn
- creates approximately 25% of the noise caused by breaking a door

Breaking a door:

- creates a fixed noise event
- does not vary based on attack strength

Enemies may break ordinary doors, but only after becoming aggravated.

Enemies should not destroy doors simply to wander into unopened rooms.

Boss doors:

- cannot be damaged
- are controlled by encounter progression

Miniboss doors remain normal destructible doors because miniboss encounters are optional.

---

# Noise and Aggro

Aggro is based on:

- line of sight
- noise

Movement is silent.

Melee attacks are silent.

Noise should be visualized through a brief translucent bubble centered on the noise source.

Bubble size represents loudness.

Typical noise sources may include:

- gunfire
- explosions
- doors breaking
- machinery
- hazards
- certain enemy actions

Closed doors reduce noise range but do not fully block sound.

---

# Enemy Noise Reactions

Enemy archetypes react differently to sound.

## Swarm Enemies

Immediately aggro when they detect noise.

## Counterpart / Elite Enemies

Investigate the source of noise.

If no player is found, they remain on patrol near the investigated area.

If they see an allied unit already engaged in combat, they may join that conflict.

## Ranged Area-Denial Enemies

Investigate noise from farther away than Elites.

They otherwise follow similar investigation logic.

## Bosses and Minibosses

Turn toward the noise source but do not leave their encounter area to investigate.

---

# Aggro Propagation

Enemies may spread aggro to allies through line of sight.

Procedural generation should space encounters so that this produces local escalation rather than causing the entire floor to cascade into a single room.

Closed doors should act as both visual and partial acoustic separators.

---

# Turn-Based Combat

Combat occurs directly on the exploration grid.

There is no separate battle screen.

The player's facing direction matters.

The combat system should emphasize:

- movement
- facing
- telegraphs
- enemy roles
- environmental hazards
- tactical spacing

---

# Player Attack Kit

The player always has three core combat slots:

1. melee
2. ranged
3. interchangeable utility / movement / control

The number of buttons stays small.

Skill-tree progression changes how these actions behave rather than adding large numbers of additional abilities.

---

# Melee Attack

The default melee attack hits three tiles:

- front-left
- front
- front-right

It does not protect the flanks or rear.

Enemies should be able to exploit the player's sides and back.

The sword's appearance changes according to the active upgrade/effect.

Attack animations may subtly change with upgrades, but should remain visually restrained.

---

# Ranged Attack

The default ranged attack fires in a straight line along the player's facing direction.

The projectile continues until it hits:

- the first enemy
- a blocking obstacle

The base ranged attack deals approximately:

**25% of melee damage**

The base shot is:

- weak
- immediate
- flexible

A ranged upgrade path may convert it into a powerful charged shot.

---

# Charged Ranged Attack

The upgraded charged ranged attack:

- requires a telegraph
- uses blue targeting visuals
- contrasts with enemy red telegraphs
- may be held indefinitely
- can be rotated while held
- rotation consumes a turn
- fires in the player's current facing direction

Movement while holding the charge is disabled by default.

A skill-tree upgrade may enable movement while maintaining the charge.

Once this mobility upgrade is unlocked, movement does not reduce charge power.

The positional risk of moving while charged is intended to be the balancing cost.

---

# Utility / Movement Slot

The third combat slot changes according to the selected skill-tree path.

Possible functions include:

- freeze
- root
- stun
- lunge
- dash
- teleport
- shove
- other movement/control effects

The HUD should display a symbol representing the current effect.

The player's build should support heavy mixing.

The player should not be forced into rigid classes.

---

# Health System

Health should use a **Binding of Isaac-style heart system**.

Health should be:

- visually simple
- fragile
- easy to understand
- expandable

Maximum health upgrades add whole hearts only.

One special defensive upgrade may allow half-heart damage.

---

# Directional Defense

A specific defensive upgrade allows most qualifying frontal attacks to deal only:

**½ heart**

Normal damage still applies from:

- side attacks
- rear attacks

This should make facing direction meaningful defensively.

Certain bosses or special attacks may explicitly ignore this protection if needed.

---

# Healing

Healing primarily occurs by sanctifying a floor.

Sanctifying restores:

**50% of maximum health, rounded upward to the nearest whole heart**

Example:

5 maximum hearts → restore 3 hearts

This makes sanctification a meaningful tactical choice.

---

# Sanctification

Each floor contains an altar.

The altar is separate from boss rooms, except for the final beacon sequence.

The player sanctifies a floor by planting a cross in the altar.

Once sanctified:

- all remaining normal enemies on the floor despawn
- their remaining kill currency is permanently lost
- the floor becomes safe to explore
- the player heals
- the floor counts toward ending quality

Sanctification is irreversible.

The player must decide whether to sanctify early for safety/healing or continue fighting for more kill currency.

---

# Wordless Sanctification Tutorial

Each altar room contains one unreachable demonstration enemy.

This enemy:

- cannot be attacked
- cannot be killed
- grants no kill currency
- does not count toward normal enemy-clear calculations

When the cross is planted, the demonstration enemy turns to dust.

This visually explains that sanctification removes enemies.

If all normal enemies on the floor are already dead, the demonstration enemy should appear fearful.

This tells the player, without dialogue, that the floor has been fully cleared.

---

# Progression Currency

Enemy kills are the primary run currency.

Enemy tier determines base value.

Example baseline:

- normal enemy = 1
- elite = greater value
- miniboss = greater value
- boss = greater value

Higher-rank enemies should award moderately increased currency.

Rewards should increase with difficulty, but not proportionally enough to cancel the increased danger.

---

# Skill Tree

The player progresses through a branching skill tree.

Progression requires:

1. reaching the floor's upgrade table
2. defeating the upgrade-table miniboss
3. spending kill currency

The player cannot simply level automatically.

---

# Upgrade Table

Each floor contains exactly one guaranteed upgrade-table miniboss.

The upgrade table becomes usable only after that miniboss is defeated.

There is only one upgrade table per floor.

The table is single-use.

The player must explicitly confirm their final upgrade configuration before committing.

---

# Respec

The player may respec at the upgrade table.

Rules:

- maximum one respec per floor
- respec costs a non-refundable amount of kill currency
- the respec cannot be repeatedly exploited

---

# Skill Tree Structure

Internally, the game uses a real branching tree.

At the upgrade table, the UI prominently displays only currently reachable nodes.

The full tree can be viewed from the pause menu at any time.

Purchases can only occur at the upgrade table.

---

# Upgrade Discovery

Upgrade discovery is persistent per save slot.

Purchased upgrades reset at the end of a run.

An upgrade becomes permanently revealed only after the player actually purchases it.

Merely seeing an offered upgrade does not reveal it permanently.

Undiscovered upgrade options should have a subtle depressed/inset visual treatment.

Previously discovered but currently unavailable nodes remain visible in the pause-menu tree as dimmed known nodes.

---

# Skill Tree Shuffle

At the start of each run:

- upgrade positions reshuffle
- compatible branch connections reshuffle
- only upgrades of the same tier/rank may exchange positions
- compatibility rules must preserve logical upgrade families

Examples:

- melee connects to melee or compatible hybrid upgrades
- ranged connects to ranged or hybrid upgrades
- utility and defense may cross where appropriate

Previously discovered upgrades and their newly shuffled connections are visible immediately at the start of the run.

The shuffle is seed-dependent.

---

# Persistent Progression

The game should minimize permanent power growth.

Persistent progression should focus primarily on:

- skill-tree knowledge
- run history
- streak
- challenge records

Player combat power still resets each run.

---

# Enemy Design Philosophy

The game should use a relatively small enemy roster.

Each enemy has a distinct battlefield job.

Players should learn an enemy's function in roughly one or two rooms.

Difficulty should come from combinations, not excessive mechanic count.

---

# Core Enemy Archetypes

## Swarm Unit

Comparable in role to a Halo Grunt.

Characteristics:

- weak
- numerous
- simple behavior
- useful as pressure and kill-currency source
- instantly reacts to noise

---

## Ranged Area-Denial Unit

Comparable in battlefield role to a Halo Jackal.

Characteristics:

- pressures lanes
- controls zones
- forces repositioning
- investigates sound from relatively long distance
- uses ranged telegraphs

---

## Counterpart / Elite

Comparable in battlefield role to a Halo Elite.

This enemy follows the player's general three-part combat philosophy:

- melee
- ranged
- utility/mobility

It should feel like the player's tactical counterpart.

It should be:

- more durable
- adaptable
- tactically intelligent
- capable of leading other enemies

Counterpart enemies use rank progression.

Higher ranks gain:

- improved kits
- stronger behavior
- altered abilities
- visible color distinction

Lower-rank versions should continue appearing later in the game.

Rank progression should not replace the entire roster.

---

## Miniboss

Comparable in function to a Halo Hunter.

Minibosses:

- are optional except for the guaranteed upgrade-table miniboss
- may use unique kits
- are clearly telegraphed
- provide specific rewards
- test known mechanics with one signature twist

---

## Low-Health Rush Unit

Comparable in role to Flood infection-style pressure.

Characteristics:

- low health
- high aggression
- dangerous through numbers
- creates sudden movement pressure

---

## Proximity Area-Denial / Carrier Unit

Comparable in role to a Flood Carrier.

Characteristics:

- dangerous at close range
- creates area denial
- may detonate
- may leave an acid pool after detonation

---

# Enemy AI Philosophy

AI should be:

**mostly deterministic and learnable, with limited variation**

Enemies should follow clear priority rules.

When multiple equally valid actions exist, small variation may occur.

The goal is to make players able to predict and manipulate enemy behavior without making every encounter identical.

---

# Enemy Movement Rules

Different archetypes should use different movement logic.

Examples:

- flankers seek side/rear angles
- heavies move slowly
- ranged enemies maintain distance
- swarm units aggressively close
- counterpart enemies adapt
- area-denial units preserve useful firing positions

---

# Enemy Telegraphs

Most meaningful attacks should use:

**telegraph → resolve**

Enemy danger zones use:

**red**

Weak melee enemies are the main exception.

These units may use immediate lunge attacks without telegraphing because their limited range already serves as positional warning.

Weak instant-attack enemies may:

- move and attack in the same turn
- have low durability
- create pressure through lunging

Most other enemies should choose between movement and attack rather than doing both on one turn.

---

# Player Telegraphs

Player telegraphs use:

**blue**

This visually distinguishes player intent from enemy danger.

---

# Boss and Miniboss Design

Bosses and minibosses should follow a hybrid design philosophy:

> Normal enemies teach mechanics.  
> Minibosses test one mechanic under pressure.  
> Bosses combine multiple learned mechanics.

Each boss or miniboss may have one signature mechanic.

That signature mechanic should still interact with systems the player already understands.

Bosses should avoid becoming entirely separate minigames.

---

# Optional Miniboss System

Each floor guarantees one upgrade-table miniboss.

Additional minibosses may appear.

Examples:

- secret-room miniboss
- kill-currency miniboss
- other reward minibosses

Optional miniboss entrances must clearly communicate:

- where the boss room is
- what reward category is associated with the encounter

This should be visually communicated rather than explained through dialogue.

---

# Adaptive Miniboss Director

Optional minibosses should use an adaptive weighted system.

The game should evaluate player deficits.

Example:

If:

saved kill currency  
+ obtainable remaining floor currency

is still insufficient to purchase a meaningful upgrade, the chance of spawning a kill-currency miniboss increases.

The system should use:

- probability weighting during mild deficits
- guaranteed intervention during severe deficits

The system should protect opportunity, not success.

The player must still defeat the miniboss to earn the reward.

---

# Environmental Hazards

Positioning matters heavily.

Environmental hazards should exist throughout the dungeon.

Examples:

- electricity
- fire vents
- vacuum breaches
- machinery
- acid
- moving hazards
- sector-specific systems

Some hazards should cycle on and off over turns.

Some may be activated by the player.

Once activated, they enter a repeating cycle automatically.

They should not provide permanent protection.

Hazard cycles should be communicated through animation rather than countdown text.

---

# Hazard Interactions

Hazards remain mechanically independent.

Avoid chemistry systems or complex chain reactions.

The game should favor readability over simulation complexity.

---

# Hazard Faction Rules

Use a hybrid system.

Neutral environmental hazards may affect:

- player
- enemies

Enemy-created hazards normally affect only the player.

Two boss encounters are explicit exceptions:

- one normal boss
- final boss

Their hazards may also affect allied enemies.

This creates tactical opportunities to manipulate those fights.

---

# Run Goal and Sanctification

The player's mission is to reclaim the station for the flock.

The goal is not merely to reach the end.

The quality of the ending depends on:

- defeating the final boss
- activating the ending beacon
- how many floors were sanctified

---

# Three Endings

## Antichrist Ending

Requirements:

- reach the final beacon
- do not defeat the final boss
- intentionally accept the boss's offer
- activate the beacon

The final boss offers something similar to:

> “You've won. Spare me and I will yield this station to you and leave. There is no need to shed more blood.”

The player may intentionally accept.

The ending presents a false all-clear.

The station later becomes a biomechanical hellscape.

The precise meaning remains ambiguous.

The game should not explicitly state whether:

- the demon lied
- the demon left
- corruption remained
- something else caused the fall

The interpretation is left to the player.

---

## Call of Aid Ending

Requirements:

- defeat the final boss
- activate the beacon
- not all floors sanctified

The ending shows reinforcements arriving.

The knight has succeeded, but additional forces are required to finish reclaiming the station.

---

## Shepherd's Ending

Requirements:

- sanctify all floors
- defeat the final boss
- activate the beacon

The ending shows the flock arriving safely, led by the knight.

This is the true/full victory state.

---

# Final Boss

The final boss should not look monstrous.

It should appear:

- pure
- beautiful
- radiant
- majestic
- peaceful
- deceptively trustworthy

Visual inspiration may evoke the general concept of Luciferic beauty or elegant angelic antagonists.

The final boss should contrast heavily with the biomechanical corruption elsewhere.

The encounter begins as a choice.

The boss offers surrender.

If the player accepts:

- Antichrist ending

If the player rejects the offer and seals the doors:

- boss becomes hostile
- doors lock
- final battle begins

---

# Narrative Philosophy

Story should remain minimal.

The opening should explain:

- who the knight is
- why the station must be reclaimed
- why demons must be removed

Text should otherwise be extremely limited.

Allowed text-heavy moments:

- title
- opening text
- final boss pre-fight dialogue

Most mechanics should be communicated without dialogue.

Avoid:

- tutorial popups
- lengthy tooltips
- quest logs
- excessive warnings
- explanatory text boxes

---

# Audio

Sound should carry meaningful information.

However:

**every gameplay-critical audio cue must also have a visual equivalent.**

The game must remain fully playable with sound disabled.

Possible meaningful sounds include:

- aggro
- attack preparation
- hazard activation
- door destruction
- sanctification
- charge release
- boss-state transitions

---

# Haptics

Haptics should remain minimal.

Use them only for selected high-impact events such as:

- taking damage
- boss door sealing
- heavy charged-shot release

Haptics must never be required to understand gameplay.

---

# Music

Use dynamic music.

Music should react to:

- normal exploration
- combat
- boss encounters
- sanctification
- corruption level

The dynamic system should avoid becoming overly busy.

Layered transitions are preferable where practical.

Possible layers include:

- percussion
- choir
- drones
- distortion
- mechanical rhythm
- low strings
- corrupted textures

---

# Save System

The game supports:

**3 local save slots**

Each slot displays:

- current floor number
- current win streak
- angel-wing shield icon if applicable

No custom slot naming is required.

---

# Run Saves

Pausing freezes the game completely.

The pause menu includes quicksave/resume.

Loading a quicksave keeps it until the next autosave replaces it. Death or victory clears the slot.

To start over from the slot screen, tap the trash icon beside a saved run, confirm with the check, then tap the plus. The X cancels deletion.

The game should also create an automatic emergency suspend save when:

- backgrounded
- interrupted
- unexpectedly closed where possible

The save architecture must distinguish:

- persistent slot data
- active run state
- suspend/resume state
- challenge-mode state

---

# Floor Travel

Taking the elevator to the next sector is:

**one-way**

The player cannot return to earlier floors.

The game should not explicitly warn the player that the current floor remains unsanctified.

The consequence should be learned naturally.

---

# Win Streak

Each save slot tracks its own win streak.

The streak is increased by:

- Call of Aid
- Shepherd's Ending

The streak is broken by:

- death
- Antichrist ending

---

# Shepherd's Streak Shield

A Shepherd's Ending:

- adds +1 streak
- grants one stored streak-reset protection if none is stored

The protection is represented by:

**angel wings**

Only one shield may be stored at a time.

If the player earns another Shepherd's Ending while the shield is already stored:

- the player receives an additional +1 streak instead

The shield automatically activates when the streak would otherwise break.

It is not retroactive.

---

# Streak Difficulty

Win streak increases difficulty.

The gameplay modifier caps at:

**7**

The displayed streak may continue beyond 7 for prestige.

Higher streaks increase:

- probability of higher-rank Elites appearing earlier
- probability of upgraded minibosses appearing earlier
- probability of upgraded bosses appearing earlier
- chance of multiple high-threat units appearing in the same encounter

Difficulty should primarily increase through composition rather than hidden health/damage inflation.

---

# Early-Floor Safety

Even at difficulty 7, early floors should retain safety limits.

The primary safety limit should restrict:

**how many dangerous archetypes may appear together**

Higher-rank enemies may still appear early.

This makes streak difficulty visibly obvious while preventing impossible early combinations.

---

# Corruption and Difficulty

Streak difficulty changes the visual corruption of the entire station.

Corruption is:

- biomechanical
- organic-mechanical
- invasive
- integrated into architecture

Difficulty determines corruption.

Floor depth does not.

The same run should maintain approximately the same corruption level across all 10 sectors.

Difficulty 0 should appear relatively intact.

Difficulty 7 should be heavily corrupted.

---

# Streak Reset Visuals

When a streak breaks:

## Death

Show the station exploding.

## Antichrist Ending

Show the station transformed into a biomechanical hellscape.

Afterward:

- corruption resets to baseline
- next normal run begins from difficulty 0

---

# Visual Communication Rules

The player should understand almost everything without reading.

Use:

- silhouette
- color
- animation
- spatial layout
- sound reinforcement
- enemy posture
- iconography
- weapon appearance
- environmental change

Examples:

- red = enemy danger
- blue = player charged-attack telegraph
- fearful altar-room demonstration enemy = floor enemies cleared
- depressed skill node = undiscovered upgrade
- angel wings = stored streak shield
- corruption height = streak difficulty
- enemy color = counterpart rank
- triangle icon color = interaction available

---

# Art Direction

Use:

**simple 2D pixel art**

Primary style:

**space gothic**

Environmental balance:

- more derelict sci-fi station than medieval cathedral
- gothic motifs layered over industrial architecture

The art should remain readable on a portrait mobile display.

Avoid excessive decorative noise.

---

# Player Equipment Visual Progression

## Sword

The sword blade should visually change based on its active upgrade/effect.

Changes may include:

- shape
- material
- edge treatment
- subtle effect

## Pistol

The pistol grip should visually change based on its active upgrade/effect.

## Utility Slot

The utility slot uses a symbol communicating the current ability.

Examples:

- freeze
- lunge
- teleport
- shove

Attack animations may change to reflect effects, but those changes should remain heavily downplayed.

The base weapon identity should remain recognizable.

---

# AI-Assisted Asset Pipeline

The agent may create:

- temporary pixel-art assets
- placeholder sprites
- icons
- visual concepts
- sound placeholders
- animation prototypes

Placeholder assets may be created without approval.

They must:

- be clearly marked
- remain easy to replace
- not be treated as final

The agent may also create final-candidate assets.

Final candidates require explicit user approval before being treated as production-ready.

For final-art review, the agent should generate several variants rather than a single candidate.

This allows the user to direct the art style by selecting ideas closer to the intended direction.

---

# Agent Development Role

The agent acts as a **senior developer by default**.

The agent should:

- move the project forward autonomously
- implement systems
- create files
- organize architecture
- write tests
- update documentation
- fix normal implementation problems
- refactor when appropriate

The user retains final authority over major design decisions.

---

# Agent Decision Rules

The agent may autonomously decide:

- low-risk implementation details
- internal code organization
- routine refactors
- file structure
- test implementation
- minor performance improvements
- placeholder asset usage

The agent must stop and ask before changing decisions affecting:

- core gameplay rules
- architecture direction
- save compatibility
- monetization architecture
- future platform portability
- major dependency strategy
- previously approved design decisions

When recommending a change, the agent must explain:

- what problem was discovered
- why the current design may be problematic
- alternatives
- tradeoffs
- the agent's recommendation

The user makes the final decision.

---

# Refactoring Rules

The agent may refactor working code autonomously when:

- intended behavior does not change
- the purpose is maintainability
- clarity improves
- performance improves
- testability improves

Meaningful refactors must be recorded in the changelog.

The changelog should explain:

- what changed
- why
- affected systems
- verification performed
- known risks

---

# Third-Party Dependencies

The agent may update an existing dependency within a compatible version range after verification.

The agent must request approval before:

- adding a new dependency
- removing a dependency
- replacing a dependency
- adopting a new plugin or SDK

The recommendation must include:

- reason
- benefit
- risk
- maintenance implications
- licensing implications where relevant

---

# Future Monetization Architecture

The base game does not require advertisements.

However, the architecture should support a future optional:

**watch ad to continue run**

system.

Death flow should conceptually support:

Run End  
→ optional Continue Provider  
→ reset run

The initial Continue Provider may simply report that continuation is unavailable.

The base game should not require an ad SDK.

Future monetization should be isolated behind interfaces or services so ads can be added without rewriting the core run system.

---

# Git Workflow

The agent may create and modify:

- scripts
- scenes
- configuration files
- tests
- documentation
- project files
- placeholder assets

without asking first.

---

# Commits

The agent may commit automatically.

Commits should happen:

- after substantial chunks of completed work
- when explicitly requested

Avoid micro-commits.

Before every commit, the agent must run a verification pass.

Verification should include, where practical:

- project opens
- scripts parse
- tests pass
- game launches
- relevant feature behaves correctly
- no obvious configuration errors
- deterministic behavior still works where applicable

If verification fails:

- fix the issue before committing
- or withhold the commit and document the failure

---

# Pushes

The agent must ask before pushing to the remote repository unless the user explicitly instructed it to push.

Automatic commits are allowed.

Automatic pushes are not.

---

# Changelog

Maintain a structured changelog.

Each meaningful change should record:

- what changed
- why it changed
- affected systems
- reasoning
- tests performed
- risks
- follow-up work if needed

The changelog exists partly for peer review.

---

# Living Architecture Document

Maintain a living architecture document explaining:

- major systems
- dependencies
- data flow
- scene ownership
- turn resolution
- deterministic RNG
- procedural generation
- saves
- suspend/resume
- challenge-mode isolation
- skill-tree generation
- enemy AI
- UI state
- monetization extension points
- platform abstraction

Update it whenever architecture changes.

---

# Current Project State Document

Maintain a short project-state file containing:

- what works
- what is partially implemented
- what is broken
- known issues
- current milestone
- next recommended task

This should allow a new agent session to quickly understand the state of the project.

---

# Roadmap / Backlog

Maintain a lightweight roadmap.

Suggested sections:

## Now

Current milestone.

## Next

Upcoming major systems.

## Later

Approved future features.

## Deferred

Ideas intentionally postponed.

## Release Blockers

Requirements before public release.

The agent may add backlog items when it discovers:

- bugs
- technical debt
- missing tests
- architectural risks
- useful future improvements

Agent-generated backlog items should be clearly distinguishable from user-requested features.

---

# Peer Review

Maintain a standing peer-review checklist.

The checklist should cover:

- architecture
- deterministic generation
- save integrity
- challenge isolation
- combat logic
- skill-tree behavior
- mobile performance
- regressions
- dependency risk
- maintainability
- platform portability

Maintain a separate peer-review findings log.

Each finding should record:

- issue
- severity
- affected system
- recommended solution
- resolution
- commit that resolved it

---

# Art Direction Document

Maintain a living art-direction reference.

It should record:

- approved visual motifs
- rejected directions
- color philosophy
- sprite proportions
- UI style
- character design
- biomechanical corruption rules
- holy/crusader imagery
- environmental examples
- share-card style
- weapon visual progression
- examples of what fits
- examples of what does not fit

---

# Sound Direction Document

Maintain a living sound-direction reference.

It should record:

- music philosophy
- enemy cues
- hazard cues
- UI feedback
- attack sounds
- sanctification sounds
- corruption audio
- boss audio
- accessibility requirement that sound is never the sole gameplay cue

---

# Design Authority

The agent may recommend design changes.

The agent may not silently overwrite previously approved gameplay rules.

If implementation reveals a problem with an established decision, the agent must:

1. stop
2. explain the issue
3. explain why it matters
4. present alternatives
5. recommend one
6. wait for user approval

The user retains final authority.

---

# Development Priority

Development should prioritize:

1. movement and turn system
2. facing
3. deterministic seeded RNG
4. dungeon generation
5. basic melee/ranged/utility combat
6. enemy archetypes
7. attack telegraphs
8. environmental hazards
9. sanctification
10. kill-currency system
11. skill tree
12. minibosses
13. boss systems
14. saves and suspend/resume
15. streak difficulty
16. persistent discovery
17. challenge runs
18. share cards
19. art refinement
20. audio refinement
21. App Store preparation
22. future monetization hooks

The first playable version should use placeholder art wherever needed.

Gameplay correctness takes priority over final presentation.

---

# Overall Product Goal

The finished game should feel like a compact, replayable, tactical roguelike where:

- every movement matters
- facing matters
- enemy roles are easy to understand
- positioning determines survival
- builds vary heavily between runs
- exploration reveals permanent knowledge
- seeds allow fair competition
- sanctification creates meaningful tradeoffs
- difficulty becomes visibly more corrupted as streaks increase
- the player gradually masters systems rather than memorizing hundreds of mechanics

The project should remain small enough to be realistically built and maintained by one person using agent-assisted development while retaining an architecture capable of supporting public release, updates, future PC ports, and optional monetization.