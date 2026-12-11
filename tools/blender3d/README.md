# Blender-scripts voor de 3D-modellen

Hiermee zijn `assets/models/SideTower.fbx` en `assets/models/PolpoPizzaiolo.fbx` gemaakt.
Ze draaien met Blender als Python-pakket (`pip install bpy`), zonder Blender-venster:

```
python tower.py                                   # bouwt tower_raw.blend
python bake_export.py tower_raw.blend out "SideTower:1024,TeamColor:256"
python export_fbx.py tower_baked.blend out/SideTower.fbx
python polpo.py
python bake_export.py polpo_raw.blend out "PolpoPizzaiolo:1024"
python export_fbx.py polpo_baked.blend out/PolpoPizzaiolo.fbx
```

De kleuren worden samen met schaduw in de hoekjes ("ambient occlusion") in één plaatje gebakken,
zodat het model er in Roblox geschilderd uitziet. De voorkant van een model kijkt in Roblox naar -Z.
Het onderdeel "TeamColor" van de toren is wit en krijgt in de game de teamkleur.
