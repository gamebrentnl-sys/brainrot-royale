# UI v3 (gevechts-HUD in Supercell-stijl)

- `kit.js`: alle onderdelen als SVG-tekeningen (de "v2"-functies zijn de goedgekeurde stijl).
- `build_atlas.js`: tekent alle onderdelen plus alle letters (Lilita One) in één plaatje
  `assets/ui/ui_atlas3.png` en schrijft de maten naar `src/client/HudAtlas.luau`.
  Draaien: `node tools/ui_v3/build_atlas.js` (Node + Playwright met Chromium nodig).
- Goedgekeurde mockup (1080x1920): `assets/ui/mockup-v2.png`. Alle maten in de code zijn pixels uit deze mockup.

Na een nieuwe build: upload `ui_atlas3.png` opnieuw in Studio en zet het nieuwe Image-ID in `Hud.Atlas` (`src/client/Hud.luau`).
Font: Lilita One, SIL Open Font License (zie `fonts/OFL.txt`).

## Instellingen en profiel (ui_atlas5)

- `menu_kit.js`: extra onderdelen (pop-upvlak, kopstrook, ingezakt vak, rode sluitknop, schuifknop, schakelaars).
- 3D-iconen: `python tools/ui_v3/render3d/icons.py gear note speaker bell medal` (Blender als Python-pakket).
- `build_atlas_menu.js`: maakt `assets/ui/ui_atlas5.png` en `src/client/MenuAtlas.luau`. Na een nieuwe build: upload
  het plaatje opnieuw en zet het Image-ID in `Hud.MenuAtlas` (`src/client/Hud.luau`).
- `mock_menu.js <map>`: tekent de mockups (instellingen, profiel) uit dezelfde onderdelen.
