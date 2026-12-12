--!strict
-- GEGENEREERD door tools/ui_v3/build_atlas_emotes.js: niet met de hand aanpassen.
-- Plek van elk onderdeel in assets/ui/ui_atlas_emotes.png (x, y, breedte, hoogte) en de 9-slice-marges.

export type Piece = { Rect: { number }, Slice: { number }? }

local EmoteAtlas = {}

EmoteAtlas.Size = Vector2.new(1024, 840)

EmoteAtlas.Pieces = {
	emote_thumbsUp = { Rect = { 0, 0, 196, 196 } },
	emote_angry = { Rect = { 200, 0, 196, 196 } },
	emote_laughing = { Rect = { 400, 0, 196, 196 } },
	emote_crying = { Rect = { 600, 0, 196, 196 } },
	emote_goodGame = { Rect = { 800, 0, 196, 196 } },
	emote_wow = { Rect = { 0, 200, 196, 196 } },
	emote_oops = { Rect = { 200, 200, 196, 196 } },
	emote_thanks = { Rect = { 400, 200, 196, 196 } },
	emote_fired = { Rect = { 600, 200, 196, 196 } },
	emote_sleepy = { Rect = { 800, 200, 196, 196 } },
	emote_hearts = { Rect = { 0, 400, 196, 196 } },
	emote_cool = { Rect = { 200, 400, 196, 196 } },
	emote_thinking = { Rect = { 400, 400, 196, 196 } },
	emote_shocked = { Rect = { 600, 400, 196, 196 } },
	emote_smug = { Rect = { 800, 400, 196, 196 } },
	emote_nervous = { Rect = { 0, 600, 196, 196 } },
	emoteButton = { Rect = { 200, 600, 128, 132 } },
	emoteBubble = { Rect = { 332, 600, 236, 240 } },
	muteOff = { Rect = { 572, 600, 96, 100 } },
	muteOn = { Rect = { 672, 600, 96, 100 } },
	emotePanel = { Rect = { 772, 600, 96, 96 }, Slice = { 34, 34, 34, 40 } },
	emoteSlot = { Rect = { 872, 600, 72, 72 }, Slice = { 24, 24, 24, 30 } },
} :: { [string]: Piece }

return EmoteAtlas
