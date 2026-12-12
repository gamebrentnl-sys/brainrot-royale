--!strict
-- GEGENEREERD door tools/ui_v3/build_atlas_lobby.js: niet met de hand aanpassen.
-- Plek van elk onderdeel in assets/ui/ui_atlas4.png (x, y, breedte, hoogte) en de 9-slice-marges.

export type Piece = { Rect: { number }, Slice: { number }? }

local LobbyAtlas = {}

LobbyAtlas.Size = Vector2.new(1024, 855)

LobbyAtlas.Pieces = {
	chest_golden = { Rect = { 788, 0, 200, 185 } },
	chest_snack = { Rect = { 0, 260, 200, 165 } },
	chest_fridge = { Rect = { 260, 0, 132, 200 } },
	chest_pizza = { Rect = { 132, 429, 200, 121 } },
	chest_crown = { Rect = { 584, 0, 200, 195 } },
	chest_free = { Rect = { 396, 0, 184, 200 } },
	crownBigOn = { Rect = { 616, 685, 140, 88 } },
	crownBigOff = { Rect = { 760, 685, 140, 88 } },
	coin = { Rect = { 840, 561, 103, 104 } },
	gem = { Rect = { 904, 685, 92, 70 } },
	trophy = { Rect = { 0, 685, 112, 102 } },
	shieldBig = { Rect = { 336, 429, 105, 120 } },
	nav_cards = { Rect = { 676, 561, 160, 112 } },
	nav_battle = { Rect = { 204, 260, 170, 146 } },
	nav_rank = { Rect = { 502, 260, 150, 135 } },
	rays = { Rect = { 0, 0, 256, 256 } },
	glow = { Rect = { 0, 429, 128, 128 } },
	plus = { Rect = { 100, 791, 56, 58 } },
	badge = { Rect = { 160, 791, 52, 52 } },
	pill = { Rect = { 0, 791, 96, 64 }, Slice = { 31, 30, 31, 30 } },
	ribbonRare = { Rect = { 445, 429, 300, 120 }, Slice = { 70, 40, 70, 50 } },
	ribbonGold = { Rect = { 0, 561, 300, 120 }, Slice = { 70, 40, 70, 50 } },
	ribbonGreen = { Rect = { 304, 561, 300, 120 }, Slice = { 70, 40, 70, 50 } },
	buttonBigGold = { Rect = { 656, 260, 160, 130 }, Slice = { 46, 54, 46, 50 } },
	buttonBigBlue = { Rect = { 820, 260, 160, 130 }, Slice = { 46, 54, 46, 50 } },
	panelBlue = { Rect = { 116, 685, 96, 96 }, Slice = { 34, 36, 34, 34 } },
	panelGold = { Rect = { 216, 685, 96, 96 }, Slice = { 34, 36, 34, 34 } },
	panelSteel = { Rect = { 316, 685, 96, 96 }, Slice = { 34, 36, 34, 34 } },
	panelDark = { Rect = { 416, 685, 96, 96 }, Slice = { 40, 40, 40, 40 } },
	slotEmpty = { Rect = { 516, 685, 96, 96 }, Slice = { 32, 32, 32, 32 } },
	navBar = { Rect = { 608, 561, 64, 120 }, Slice = { 4, 16, 4, 4 } },
	navActive = { Rect = { 378, 260, 120, 140 }, Slice = { 36, 32, 36, 30 } },
	barTrack = { Rect = { 216, 791, 48, 36 }, Slice = { 14, 14, 14, 14 } },
	barGreen = { Rect = { 268, 791, 48, 28 }, Slice = { 10, 12, 10, 12 } },
	barGold = { Rect = { 320, 791, 48, 28 }, Slice = { 10, 12, 10, 12 } },
} :: { [string]: Piece }

-- Maat van assets/ui/ui_home_arena.png (de 3D-arena op het homescherm).
LobbyAtlas.ArenaSize = Vector2.new(778, 754)

return LobbyAtlas
