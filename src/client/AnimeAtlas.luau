--!strict
-- GEGENEREERD door tools/ui_v3/build_atlas_anime.js: niet met de hand aanpassen.
-- Plek van elk onderdeel in assets/ui/ui_atlas_anime.png (x, y, breedte, hoogte) en de 9-slice-marges.

export type Piece = { Rect: { number }, Slice: { number }? }

local AnimeAtlas = {}

AnimeAtlas.Size = Vector2.new(1024, 596)

AnimeAtlas.Pieces = {
	speedLines = { Rect = { 0, 0, 512, 512 } },
	waveTile = { Rect = { 648, 0, 128, 128 } },
	cardFrameCommon = { Rect = { 780, 0, 64, 80 }, Slice = { 18, 18, 18, 18 } },
	cardFrameRare = { Rect = { 848, 0, 64, 80 }, Slice = { 18, 18, 18, 18 } },
	cardFrameEpic = { Rect = { 916, 0, 64, 80 }, Slice = { 20, 20, 20, 20 } },
	cardFrameLegendary = { Rect = { 0, 516, 64, 80 }, Slice = { 20, 20, 20, 20 } },
	blossom = { Rect = { 68, 516, 72, 72 } },
	petal = { Rect = { 144, 516, 40, 48 } },
	flame = { Rect = { 516, 0, 128, 148 } },
} :: { [string]: Piece }

return AnimeAtlas
