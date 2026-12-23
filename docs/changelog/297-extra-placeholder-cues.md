# 297 — Acid, sawblade and boss door sounds

Four synthesized cues reinforce existing visual feedback. Main plays one
splat per carrier death or acid grenade, including refreshed pools.
HazardField signals simultaneous acid expiry once per turn and reports
each sawblade step. Boss doors now seal with a heavier slam while ordinary
doors keep their closing sound. Loading a save stays silent.

Tests cover distinct audio data, grenade placement, refresh, simultaneous
expiry, blade movement, boss sealing and save restoration. Validation uses
the headless import, script error scan and full GUT suite.

The tones are placeholders. Check the repeating blade volume against the
ambient mix during a listening pass.
