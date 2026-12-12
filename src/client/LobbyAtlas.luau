--!strict
-- GEGENEREERD door tools/ui_v3/build_atlas_lobby.js: niet met de hand aanpassen.
-- Plek van elk onderdeel in assets/ui/ui_atlas4.png (x, y, breedte, hoogte) en de 9-slice-marges.

export type Piece = { Rect: { number }, Slice: { number }? }

local LobbyAtlas = {}

LobbyAtlas.Size = Vector2.new(1024, 894)

LobbyAtlas.Pieces = {
	chest_snack = { Rect = { 304, 0, 180, 160 } },
	chest_golden = { Rect = { 488, 0, 180, 160 } },
	chest_fridge = { Rect = { 672, 0, 180, 160 } },
	chest_pizza = { Rect = { 0, 304, 180, 160 } },
	chest_crown = { Rect = { 184, 304, 180, 160 } },
	chest_free = { Rect = { 368, 304, 180, 160 } },
	rays = { Rect = { 0, 0, 300, 300 } },
	coin = { Rect = { 912, 722, 80, 80 } },
	gem = { Rect = { 748, 722, 76, 84 } },
	trophy = { Rect = { 828, 722, 80, 84 } },
	plus = { Rect = { 100, 830, 56, 58 } },
	badge = { Rect = { 160, 830, 52, 52 } },
	shieldBig = { Rect = { 684, 468, 100, 118 } },
	crownBigOn = { Rect = { 0, 722, 120, 104 } },
	crownBigOff = { Rect = { 124, 722, 120, 104 } },
	nav_cards = { Rect = { 552, 304, 150, 150 } },
	nav_battle = { Rect = { 706, 304, 150, 150 } },
	nav_rank = { Rect = { 860, 304, 150, 150 } },
	pill = { Rect = { 0, 830, 96, 64 }, Slice = { 31, 30, 31, 30 } },
	ribbonRare = { Rect = { 0, 612, 300, 106 }, Slice = { 62, 34, 62, 34 } },
	ribbonGold = { Rect = { 304, 612, 300, 106 }, Slice = { 62, 34, 62, 34 } },
	ribbonGreen = { Rect = { 608, 612, 300, 106 }, Slice = { 62, 34, 62, 34 } },
	buttonBigGold = { Rect = { 124, 468, 160, 120 }, Slice = { 44, 40, 44, 44 } },
	buttonBigBlue = { Rect = { 288, 468, 160, 120 }, Slice = { 44, 40, 44, 44 } },
	buttonBigGreen = { Rect = { 452, 468, 160, 120 }, Slice = { 44, 40, 44, 44 } },
	slot = { Rect = { 248, 722, 96, 96 }, Slice = { 32, 32, 32, 32 } },
	slotGold = { Rect = { 348, 722, 96, 96 }, Slice = { 32, 32, 32, 32 } },
	slotOrange = { Rect = { 448, 722, 96, 96 }, Slice = { 32, 32, 32, 32 } },
	slotBlue = { Rect = { 548, 722, 96, 96 }, Slice = { 32, 32, 32, 32 } },
	slotPurple = { Rect = { 648, 722, 96, 96 }, Slice = { 32, 32, 32, 32 } },
	navBar = { Rect = { 616, 468, 64, 120 }, Slice = { 4, 16, 4, 4 } },
	navActive = { Rect = { 0, 468, 120, 140 }, Slice = { 34, 30, 34, 30 } },
	barTrack = { Rect = { 216, 830, 48, 36 }, Slice = { 14, 14, 14, 14 } },
	barGreen = { Rect = { 268, 830, 48, 28 }, Slice = { 10, 12, 10, 12 } },
	barGold = { Rect = { 320, 830, 48, 28 }, Slice = { 10, 12, 10, 12 } },
	barPink = { Rect = { 372, 830, 48, 28 }, Slice = { 10, 12, 10, 12 } },
} :: { [string]: Piece }

return LobbyAtlas
