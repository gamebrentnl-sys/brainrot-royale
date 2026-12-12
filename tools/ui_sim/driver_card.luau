-- Kaartdetail-popup: opent CardPopup met een voorbeeldkaart (SCEN) bovenop een lege lobbykolom.
local Hud = REQUIRE({ _module = "client/Hud" })
Hud.setScale(0.5)
local Cards = REQUIRE({ _module = "shared/Cards" })
local CardPopup = REQUIRE({ _module = "client/CardPopup" })
local column = Instance.new("Frame")
column.Size = UDim2.fromOffset(540, SCREEN_H)
column.BackgroundColor3 = Color3.fromRGB(74, 50, 180)
local card = Cards.get(SCEN.card) or Cards.List[1]
local noop = function() end
CardPopup.open(column, {
	CardId = card.Id,
	Name = card.Name,
	Rarity = SCEN.rarity or card.Rarity,
	RarityName = SCEN.rarityName or "Gewoon",
	TypeName = SCEN.typeName or "Troep",
	Description = card.Description,
	Owned = SCEN.owned,
	Entry = if SCEN.owned then { Level = 3, Count = SCEN.have } else nil,
	LevelText = if SCEN.owned then "Level 3" else "Te vinden in Neon Stad",
	InDeck = SCEN.inDeck,
	Favorite = SCEN.favorite,
	Rows = SCEN.rows,
	CardsHave = SCEN.have,
	CardsNeed = SCEN.need,
	GoldCost = SCEN.gold,
	CanUpgrade = SCEN.have >= (SCEN.need or 0),
	EnoughCards = SCEN.have >= (SCEN.need or 0),
	onUse = noop,
	onUpgrade = noop,
	onFavorite = noop,
})
