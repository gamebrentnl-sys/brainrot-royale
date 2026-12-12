--!strict
-- GEGENEREERD door tools/ui_v3/build_atlas_menu.js: niet met de hand aanpassen.
-- Plek van elk onderdeel in assets/ui/ui_atlas5.png (x, y, breedte, hoogte) en de 9-slice-marges.

export type Piece = { Rect: { number }, Slice: { number }? }

local MenuAtlas = {}

MenuAtlas.Size = Vector2.new(1024, 240)

MenuAtlas.Pieces = {
	gear = { Rect = { 0, 0, 139, 140 } },
	note = { Rect = { 143, 0, 131, 140 } },
	speaker = { Rect = { 278, 0, 139, 140 } },
	bell = { Rect = { 421, 0, 132, 140 } },
	medal = { Rect = { 557, 0, 88, 140 } },
	popupFrame = { Rect = { 649, 0, 128, 128 }, Slice = { 46, 46, 46, 50 } },
	popupHead = { Rect = { 440, 144, 96, 64 }, Slice = { 32, 32, 32, 14 } },
	inset = { Rect = { 895, 0, 96, 96 }, Slice = { 34, 34, 34, 34 } },
	panelRed = { Rect = { 0, 144, 96, 96 }, Slice = { 34, 36, 34, 34 } },
	closeButton = { Rect = { 781, 0, 110, 110 } },
	knob = { Rect = { 100, 144, 88, 88 } },
	toggleOn = { Rect = { 192, 144, 120, 76 }, Slice = { 36, 30, 36, 30 } },
	toggleOff = { Rect = { 316, 144, 120, 76 }, Slice = { 36, 30, 36, 30 } },
} :: { [string]: Piece }

return MenuAtlas
