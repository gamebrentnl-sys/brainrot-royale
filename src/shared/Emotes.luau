--!strict
-- Alle emotes: kleine anime-gezichtjes die je tijdens een gevecht naar je tegenstander stuurt.
-- Je hebt een emote-deck van 8 (kies je op de Kaarten-pagina). De standaard 8 heb je gratis,
-- extra emotes koop je met gems (Winkel) of pak je in de premium rij van de Aura Pass (Season.luau:
-- 4 per seizoen, die komen hier vanzelf bij met Source "Battle pass").
-- Plaatjes: assets/ui/ui_atlas_emotes.png (tools/ui_v3/build_atlas_emotes.js), onderdeel "emote_<Id>".

local Season = require(script.Parent.Season)

local Emotes = {}

export type Emote = {
	Id: string,
	Name: string, -- Nederlandse naam (in de collectie)
	Emoji: string, -- reserve-plaatje zolang het emote-plaatje nog niet in Roblox staat
	Sound: string, -- geluid uit Sounds.luau
	Source: string, -- "Standaard", "Winkel" of "Battle pass"
	Price: number, -- gems (alleen voor "Winkel")
}

Emotes.DeckSize = 8
-- Minimaal zoveel seconden tussen twee emotes van dezelfde speler (tegen spammen).
Emotes.Cooldown = 3
-- Zo lang staat een emote in beeld.
Emotes.ShowTime = 2.6

Emotes.List = {
	{ Id = "thumbsUp", Name = "Duim omhoog", Emoji = "👍", Sound = "VoiceBa", Source = "Standaard", Price = 0 },
	{ Id = "angry", Name = "Boos", Emoji = "😠", Sound = "VoiceYell", Source = "Standaard", Price = 0 },
	{ Id = "laughing", Name = "Lachen", Emoji = "😂", Sound = "VoiceLaugh", Source = "Standaard", Price = 0 },
	{ Id = "crying", Name = "Huilen", Emoji = "😭", Sound = "VoiceHurt", Source = "Standaard", Price = 0 },
	{ Id = "goodGame", Name = "Goed gespeeld", Emoji = "🤝", Sound = "VoiceTi", Source = "Standaard", Price = 0 },
	{ Id = "wow", Name = "Wauw", Emoji = "🤩", Sound = "VoiceMe", Source = "Standaard", Price = 0 },
	{ Id = "oops", Name = "Oeps", Emoji = "😜", Sound = "VoiceKo", Source = "Standaard", Price = 0 },
	{ Id = "thanks", Name = "Bedankt", Emoji = "🥰", Sound = "VoiceLu", Source = "Standaard", Price = 0 },
	{ Id = "fired", Name = "In vuur", Emoji = "🔥", Sound = "VoiceYell", Source = "Winkel", Price = 60 },
	{ Id = "cool", Name = "Cool", Emoji = "😎", Sound = "VoiceBa", Source = "Winkel", Price = 60 },
	{ Id = "hearts", Name = "Verliefd", Emoji = "😍", Sound = "VoiceLu", Source = "Winkel", Price = 60 },
	{ Id = "smug", Name = "Hehe", Emoji = "😏", Sound = "VoiceLaugh", Source = "Winkel", Price = 80 },
	{ Id = "shocked", Name = "Geschrokken", Emoji = "😱", Sound = "VoiceMe", Source = "Winkel", Price = 80 },
	{ Id = "sleepy", Name = "Slaperig", Emoji = "😴", Sound = "VoiceTi", Source = "Winkel", Price = 60 },
	{ Id = "thinking", Name = "Even denken", Emoji = "🤔", Sound = "VoiceKo", Source = "Winkel", Price = 60 },
	{ Id = "nervous", Name = "Zenuwachtig", Emoji = "😰", Sound = "VoiceHurt", Source = "Winkel", Price = 80 },
} :: { Emote }

-- Emotes uit de Aura Pass (alle seizoensthema's), met hun emoji als plaatje.
do
	local voices = { "VoiceBa", "VoiceTi", "VoiceLu", "VoiceMe" }
	for _, theme in Season.Themes do
		for i, e in theme.Emotes do
			table.insert(Emotes.List, {
				Id = e.Id,
				Name = e.Name,
				Emoji = e.Icon,
				Sound = voices[(i - 1) % #voices + 1],
				Source = "Battle pass",
				Price = 0,
			})
		end
	end
end

local byId: { [string]: Emote } = {}
for _, emote in Emotes.List do
	byId[emote.Id] = emote
end

function Emotes.get(id: string): Emote?
	return byId[id]
end

-- De standaard 8 (zelfde volgorde als hierboven).
function Emotes.defaultDeck(): { string }
	local deck = {}
	for _, emote in Emotes.List do
		if emote.Source == "Standaard" then
			table.insert(deck, emote.Id)
		end
	end
	return deck
end

-- Heb je deze emote? `owned` = de extra emotes uit je profiel (Emotes-veld).
function Emotes.isOwned(id: string, owned: { [string]: boolean }?): boolean
	local emote = byId[id]
	if not emote then
		return false
	end
	return emote.Source == "Standaard" or (owned ~= nil and owned[id] == true)
end

-- Emotes van de bot: waar hij uit kiest bij een moment in het gevecht.
Emotes.BotReactions = {
	gotCrown = { "laughing", "thumbsUp", "wow" },
	lostCrown = { "crying", "angry", "oops" },
	reply = { "thumbsUp", "laughing", "angry", "wow", "thanks" },
	win = { "goodGame", "laughing" },
	lose = { "goodGame", "crying" },
}

return Emotes
