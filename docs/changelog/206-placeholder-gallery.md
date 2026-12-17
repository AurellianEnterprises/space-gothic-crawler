# #206 Placeholder gallery

The owner can inspect art without playing through a run. Open the gallery with
`?gallery=1` on web or F5 at desktop slot selection. Back restores the cards.

- SlotScreen mounts a scrollable PlaceholderGallery without starting Main.
- The gallery lists imported placeholder SVGs, separates atlas frames, and uses
  FloorView and MovementRangeView for cover and movement. Telegraph samples
  sit on a floor tile. HUD samples use their display sizes.
- Headless import and script scan passed. Both gallery tests and all 719 GUT
  tests passed, including a portrait layout and byte comparison of slot files.

Android Chrome remains unverified. Check touch scrolling on the play link.
Update sample sizes and frame labels if HUD dimensions or atlas layouts change.
