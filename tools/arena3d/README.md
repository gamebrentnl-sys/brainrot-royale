# arena3d: de arena in Clash Royale-stijl bakken

Clash Royale tekent de arena niet live in 3D. Supercell bouwt alles in 3D (Maya, ZBrush, Substance Painter),
belicht het één keer met een echte lichtopstelling en rendert dat (Arnold). Het licht, de schaduwen en de donkere
naadjes zitten daarna vast in de plaatjes; in het spel brandt geen lamp meer. Deze map doet hetzelfde met Blender:

1. **Bouwen** (`pieces.py`): vloer met dambordgras, stenen paden en plein, rivier met oevermuur, bruggen,
   muren, rand, bomen, graspolletjes en de torens (blauw en rood, met luikje en puin). Ronde randen overal.
2. **Verf bakken**: de kleur zonder licht (dambord, steentjes, ruis, lichte randjes, dakpannen).
3. **Licht bakken**: zon rechtsachter en hoog (zoals in Clash Royale: schaduwen vallen naar linksvoor),
   een sterke blauwe lucht die de schaduwen blauw-paars kleurt, en kaatslicht van alles eromheen.
4. **Samenvoegen**: verf x licht = het plaatje dat je in de game ziet. Torenschaduwen zijn losse
   doorzichtige "schaduwkaarten", zodat ze verdwijnen als een toren valt.
5. **Exporteren**: één FBX met alle stukken en plaatjes erin, dezelfde kit als `.glb` (reserve) en
   `preview.png` vanuit de spelcamera. Alleen de schaduwkaarten krijgen een alfakanaal; alle andere stukken
   zijn dicht, zodat Roblox ze in de gewone tekenronde zet.

## Draaien

Blender als Python-pakket (Python 3.13):

```
python3.13 -m venv /tmp/bpyenv
/tmp/bpyenv/bin/pip install bpy==5.3.1 pillow numpy
/tmp/bpyenv/bin/python tools/arena3d/build_arena.py 1            # volle kwaliteit, ~6 minuten op 4 cores
/tmp/bpyenv/bin/python tools/arena3d/build_arena.py 1 --quick    # snelle proef, ~1 minuut
/tmp/bpyenv/bin/python tools/arena3d/build_arena.py 1 --only Walls_Far,Decor_Far   # alleen deze opnieuw
/tmp/bpyenv/bin/python tools/arena3d/build_arena.py 1 --reexport # alleen FBX/GLB opnieuw uit Arena1.blend
```

Uitvoer: `assets/arenas/arena<N>/Arena<N>.fbx` (dit importeer je), `Arena<N>.glb` (zelfde kit, voor als de
importer bij de FBX plaatjes kwijtraakt), `preview.png`, en `textures/` plus `Arena<N>.blend` (niet in Git). Het nummer is de arena uit `src/client/ArenaThemes.luau` (1 = Sakura School);
de kleuren komen daar ook vandaan, extra's (dakkleur, voegkleur) staan in `themes.py`.

## In Roblox Studio zetten

1. Studio: tabblad **Home > Import 3D** (3D Importer), kies `Arena1.fbx`, laat de instellingen staan en klik
   **Import**. Er verschijnt een model `Arena1` in de Workspace.
2. Sleep dat model naar **ReplicatedStorage > ArtModels**.
3. Druk op Play: de game gebruikt nu de gebakken arena (staat hij er niet, dan bouwt hij de oude arena).
   Zie je grijze of witte stukken zonder plaatje, haal het model dan weg en importeer `Arena1.glb`.

De ijkpunten `Mark_O`, `Mark_X` en `Mark_Z` zorgen dat schaal en plek altijd kloppen, wat de importer ook doet.
Torens, luikjes, puin en schaduwkaarten zijn sjablonen; `src/client/BakedArena.luau` kopieert ze naar de zes
torenplekken. Licht en camera voor de gebakken arena staan in `GameConfig.BakedArena`.

## Maten en assen

1 Blender-eenheid = 1 stud. Blender x = (tegel-x - 9) * 3, y = (tegel-y - 16) * 3, z = hoogte (vloer op 0,6).
De FBX zet dat om naar Roblox (x, z, -y), precies zoals `ArenaLayout.toWorld`. Elk stuk blijft onder de
20.000 driehoeken (het script stopt als dat niet zo is).
