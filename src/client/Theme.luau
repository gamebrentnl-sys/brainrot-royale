--!strict
-- Anime-thema: alle kleuren die de UI in code tekent (achtergronden, schaduwvlakken, gloed).
-- De plaatjes zelf (panelen, linten, knoppen) komen uit de atlassen, getekend met tools/ui_v3/kit_anime.js.
-- Palet "sakura-schemer": diep indigo, sakura-roze, vermiljoen (toriirood) en goud als accent.

local Theme = {}

local rgb = Color3.fromRGB

Theme.Indigo = rgb(61, 47, 180)
Theme.Night = rgb(22, 12, 66)
Theme.NightDeep = rgb(14, 8, 44)
Theme.Sakura = rgb(255, 150, 196)
Theme.SakuraLight = rgb(255, 214, 234)
Theme.Vermilion = rgb(255, 90, 62)
Theme.Gold = rgb(255, 203, 60)
Theme.GoldText = rgb(255, 230, 128)

-- Inkt (tekstrand) die bij het vermiljoen lint past.
Theme.InkVermilion = rgb(90, 12, 22)

-- Achtergrond van het homescherm: schemerlucht van nachtindigo naar paars met een roze gloed achter de arena.
Theme.HomeSky = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(28, 18, 86)),
	ColorSequenceKeypoint.new(0.3, rgb(74, 50, 190)),
	ColorSequenceKeypoint.new(0.55, rgb(138, 84, 210)),
	ColorSequenceKeypoint.new(0.78, rgb(60, 38, 150)),
	ColorSequenceKeypoint.new(1, rgb(20, 12, 62)),
})
Theme.HomeGlow = rgb(255, 176, 220)

-- Achtergrond van het eindscherm en pop-ups.
Theme.Backdrop = rgb(20, 10, 60)
Theme.BackdropLow = rgb(44, 22, 96)

-- Snelheidslijnen (manga-focuslijnen) achter grote momenten.
Theme.SpeedLinesWin = rgb(255, 236, 170)
Theme.SpeedLinesRare = rgb(255, 214, 234)

return Theme
