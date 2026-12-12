# hero3d: gesculpte helden (Clash Royale-achtige kwaliteit)

De oude modellen waren in elkaar gezet uit losse bollen, cilinders en blokjes. Deze map maakt een held zoals
een 3D-artiest dat doet: eerst een **fijne sculpt** (honderdduizenden driehoekjes, zachte overgangen tussen
spieren, kleding en haar), daarna een **lichte game-mesh** (~20.000 driehoeken) waar het detail van de sculpt
in plaatjes wordt "gebakken". Alles draait met Blender als Python-pakket, zonder venster.

## Hoe het werkt

1. **Sculpten** (`sculpt.py` + `sdf.py` + bijvoorbeeld `solar_striker.py`). De held is beschreven als vormen
   die als klei in elkaar overvloeien (afstandsvelden: "smooth union") of eruit gesneden worden (oogkassen,
   mond, groeven). Haarlokken zijn platte, gebogen, taps toelopende lokken; kleding is een schil over het
   lichaam met plooien, naden en revers. Marching cubes maakt er een dichte mesh van.
2. **Bakken** (`bake.py`). Ambient occlusion op de sculpt, dan per deel (Head, Body, TeamColor) een game-mesh
   (decimate) met UV's (het gezicht krijgt extra pixels), en van sculpt naar game-mesh: normal map, positie,
   normaal en AO.
3. **Schilderen** (`paint.py`). Per pixel vraagt het script aan de sculpt welk materiaal daar zit (huid, haar,
   gi...) en hoe bol of hol het is. Daarmee schildert het de textuur: basiskleur, warme gekleurde schaduw,
   zacht licht van boven, lichte randjes, donkere plooien, naden, stofstructuur, anime-ogen en glans op het
   haar. Uitvoer per deel (1024 px): Color, Normal, Roughness, Metalness (PBR, voor SurfaceAppearance).
4. **In elkaar zetten** (`assemble.py`). PBR-materialen, rig met 19 botten en skin weights (max 4 per punt,
   zoals Roblox wil), renders (voor, driekwart, zij, achter, gezicht, stoot-pose) en de FBX met de plaatjes erin.
5. **In-game check** (`render_ingame.py`). De held op de gebakken arena (Arena1.glb), op spelgrootte en door
   de spelcamera (55 graden, FOV 14): een blauwe (rug naar je toe) en een rode (gezicht naar je toe).

## Draaien

```
python3.13 -m venv /tmp/bpyenv
/tmp/bpyenv/bin/pip install bpy==5.3.1 scikit-image scipy pillow
bash tools/hero3d/build.sh solar_striker          # ~30 minuten op 4 cores
```

Snel proberen tijdens het sculpten: `sculpt.py 0.006 /tmp/hero/s6` en `preview.py /tmp/hero/s6 /tmp/hero/p.png`
(platte kleuren, ~30 s). `ONLY=Head` sculpt alleen het hoofd.

## In Roblox Studio

1. **Home > Import 3D**, kies `assets/models/sculpted/Sokkolino.fbx`, laat de instellingen staan, **Import**.
2. Er komt een model met drie MeshParts (Head, Body, TeamColor), botten en SurfaceAppearances.
   Zie je grijze stukken zonder plaatje, voeg dan per MeshPart een SurfaceAppearance toe met de vier plaatjes
   uit `assets/models/sculpted/Sokkolino/textures`.
3. Hernoem het model naar `Sokkolino` en sleep het naar **ReplicatedStorage > ArtModels** (een model dat daar
   met de hand staat, wint van de AssetId in `GameConfig.ImportedModels.AssetIds`).
4. De sjerp heet `TeamColor`: de game kleurt hem blauw of rood via `SurfaceAppearance.Color`.

## Eerlijk over de grenzen

Dit is procedureel sculpten met code, geen handwerk van een artiest in ZBrush. De vormen, het gezicht en de
texturen zijn veel rijker dan de oude blokjes-modellen, maar het haalt niet elk detail van een Supercell-render
(fijne spieranatomie, handgeschilderde texturen, de topologie die een artiest zou maken).
