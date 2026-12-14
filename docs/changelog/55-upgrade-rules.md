# Run upgrade rules (#55)

UpgradeTable lets the player plan a single purchase per floor. Each repeat
costs three more currency. Only confirmation spends kill currency and grants
extra hearts, melee damage or ranged damage. Main keeps RunUpgrades across
floors and replaces it on restart. PlayerHealth preserves missing health,
and PlayerAttacks reports the upgraded damage in signals and turn actions.

Headless import and script scan passed. All 228 GUT tests passed, including
five covering prices, table states, spending, combat and run lifetime.

Prices are provisional. World access, Warden unlocking and UI follow in #56.
