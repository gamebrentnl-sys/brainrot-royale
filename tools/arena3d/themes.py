"""Leest de kleuren van elke arena uit src/client/ArenaThemes.luau (één bron voor de game en de bake)."""

import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))

# Gelijk aan GameConfig.TeamColors (1 = blauw onder, 2 = rood boven).
TEAM = {"Blue": (60, 140, 255), "Red": (240, 70, 80)}

# Extra's per arena die niet in ArenaThemes staan: dakpannen van de muur, bloemetjes in het gras, enzovoort.
EXTRA = {
    0: {"Roof": (96, 70, 58), "Spots": None, "Grout": (112, 82, 56), "Floor": "tatami"},
    1: {"Roof": (124, 86, 74), "Spots": ((255, 196, 222), 0.55, 0.82), "Grout": (112, 90, 84), "Floor": "grass"},
    2: {"Roof": (60, 62, 92), "Spots": None, "Grout": (40, 42, 70), "Floor": "tiles"},
    3: {"Roof": (110, 60, 52), "Spots": None, "Grout": (110, 90, 70), "Floor": "sand"},
    4: {"Roof": (70, 58, 60), "Spots": ((255, 150, 60), 0.45, 0.9), "Grout": (70, 56, 52), "Floor": "rock"},
    5: {"Roof": (96, 110, 140), "Spots": None, "Grout": (150, 166, 190), "Floor": "snow"},
    6: {"Roof": (200, 160, 70), "Spots": None, "Grout": (170, 150, 110), "Floor": "marble"},
}


def load(index: int):
    text = open(os.path.join(REPO, "src", "client", "ArenaThemes.luau"), encoding="utf-8").read()
    for m in re.finditer(r"\[(\d)\]\s*=\s*\{(.*?)\n\t\},", text, re.S):
        if int(m.group(1)) != index:
            continue
        body = m.group(2)
        t = {"Index": index}
        for k, r, g, b in re.findall(r"(\w+)\s*=\s*rgb\((\d+),\s*(\d+),\s*(\d+)\)", body):
            t.setdefault(k, (int(r), int(g), int(b)))
        for k, v in re.findall(r"(\w+)\s*=\s*\"([^\"]+)\"", body):
            t.setdefault(k, v)
        for k, v in re.findall(r"(\w+)\s*=\s*(true|false)\b", body):
            t.setdefault(k, v == "true")
        for k, v in re.findall(r"(\w+)\s*=\s*([0-9.]+),", body):
            t.setdefault(k, float(v))
        t.update(EXTRA.get(index, EXTRA[1]))
        return t
    raise SystemExit(f"Arena {index} niet gevonden in ArenaThemes.luau")
