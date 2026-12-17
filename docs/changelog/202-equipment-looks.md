# #202 Weapon upgrade marks

The knight now carries a visible sword and pistol so players can read purchases
on the character. Keen Edge and Wide Sweep each add a brass band to the blade.
True Aim and Piercing Shot each add one to the grip. Buying another level of
the same skill keeps its single band. The old crimson panel is now Seam gray.

KnightView reads existing upgrade levels at run setup and after purchases.
Save data, combat, animations and the Shove button are unchanged.

Checks included headless import, script error scan, GUT scene and full-suite
runs, a palette check and a 5× four-direction preview. Scene tests cover
purchase and reload states, including Shove after Dash.

The bands fit the current 24×24 placeholder. Recheck alignment when replacing
the sprite and verify legibility on a phone.
