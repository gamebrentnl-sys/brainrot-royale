# Laadscherm, game-icoon en store-thumbnail

1. Helden renderen (Blender als Python-pakket, `pip install bpy`):
   ```
   python tools/store_art/render_heroes.py <map-met-held-FBX> group /tmp/art/group.png
   python tools/store_art/render_heroes.py <map-met-held-FBX> icon  /tmp/art/icon.png
   ```
   De FBX-bestanden komen uit de Blender-pijplijn (`tools/blender3d`). Poses staan in `SCENES`.
2. Bijsnijden tot de inhoud (`group_crop.png`, `icon_crop.png`), bijv. met Pillow `im.crop(im.getbbox())`.
3. Opmaken (Node + Playwright):
   ```
   node tools/store_art/compose.js /tmp/art <uit-map>
   ```
   Maakt `icon_512.png`, `thumbnail_1920x1080.png`, `loading_atlas.png` en `loading_preview.png`.
   De spelnaam staat bovenin `compose.js` (`TITLE_TOP`, `TITLE_BOTTOM`, `TAGLINE`).

## In Roblox zetten

- **Laadscherm**: upload `assets/ui/loading_atlas.png` in Studio (Asset Manager > Import) en zet het
  Image-ID in `LOADING_ATLAS` bovenin `src/first/LoadingScreen.client.luau`.
- **Icoon** (`assets/store/icon_512.png`) en **thumbnail** (`assets/store/thumbnail_1920x1080.png`):
  Creator Hub > je ervaring > Places/Configure > Basic Settings (icoon) en Thumbnails.
