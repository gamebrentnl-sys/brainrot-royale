# UI v3 (gevechts-HUD in Supercell-stijl)

- `kit.js`: alle onderdelen als SVG-tekeningen (de "v2"-functies zijn de goedgekeurde stijl).
- `build_atlas.js`: tekent alle onderdelen plus alle letters (Lilita One) in één plaatje
  `assets/ui/ui_atlas3.png` en schrijft de maten naar `src/client/HudAtlas.luau`.
  Draaien: `node tools/ui_v3/build_atlas.js` (Node + Playwright met Chromium nodig).
- Goedgekeurde mockup (1080x1920): `assets/ui/mockup-v2.png`. Alle maten in de code zijn pixels uit deze mockup.

Na een nieuwe build: upload `ui_atlas3.png` opnieuw in Studio en zet het nieuwe Image-ID in `Hud.Atlas` (`src/client/Hud.luau`).
Font: Lilita One, SIL Open Font License (zie `fonts/OFL.txt`).
