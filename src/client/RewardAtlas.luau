--!strict
-- GEGENEREERD door tools/ui_v3/build_atlas_rewards.js: niet met de hand aanpassen.
-- Plek van elk onderdeel in assets/ui/ui_atlas_rewards.png (x, y, breedte, hoogte) en de 9-slice-marges.

export type Piece = { Rect: { number }, Slice: { number }? }

local RewardAtlas = {}

RewardAtlas.Size = Vector2.new(1024, 311)

RewardAtlas.Pieces = {
	calendar = { Rect = { 0, 0, 168, 200 } },
	gift = { Rect = { 172, 0, 168, 200 } },
	gold_pile = { Rect = { 812, 0, 200, 112 } },
	gem_pile = { Rect = { 0, 204, 200, 107 } },
	check = { Rect = { 204, 204, 96, 96 } },
	lock = { Rect = { 492, 204, 64, 64 } },
	closeX = { Rect = { 404, 204, 84, 88 } },
	panelEpic = { Rect = { 304, 204, 96, 96 }, Slice = { 34, 36, 34, 34 } },
	ribbonRed = { Rect = { 508, 0, 300, 120 }, Slice = { 70, 40, 70, 50 } },
	buttonBigGreen = { Rect = { 344, 0, 160, 130 }, Slice = { 46, 54, 46, 50 } },
} :: { [string]: Piece }

return RewardAtlas
