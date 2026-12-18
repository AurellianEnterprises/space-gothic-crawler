# Chest "+N" skull popup (#234)

**What changed:** Opening a closed treasure chest now floats a short "+N" label with the
skull currency token (`WorldConfig.CURRENCY_ICON_TEXTURE`) above the chest. It rises a few
art pixels and fades over 0.9 s, ignores input and frees itself. N is the amount actually
added (`RewardConfig.CHEST_KILL_CURRENCY`).

**Why:** The owner asked for chests to show the added currency visually.

**Affected systems:** New `CurrencyPopup` node (`scripts/world/currency_popup.gd`), spawned by
`AttackEffects.show_currency_gain`, so the existing `AttackEffects.clear()` removes it on
floor change and restart. `Main._try_open_chest` calls it only when the currency add succeeds.
Chest reward, sound, interact rules and autosave are unchanged. Loading a save with an opened
chest draws no popup, since only `_try_open_chest` spawns one.

**Tests:** `tests/world/test_chest_popup_scene.gd` (popup text, icon, placement and input;
no popup for an open chest or a reloaded save; fade and self-free; cleared on descend and
restart). Godot import plus the full GUT suite.

**Risks / follow-ups:** Placeholder sizing (8 px font, 0.45× icon) is untuned on device.
Enemy-kill currency popups are out of scope.
