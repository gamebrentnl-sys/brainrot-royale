--!strict
-- Kaartenpagina van de lobby: je gevechtsdeck (8 kaarten) bovenaan, daaronder je collectie
-- en de kaarten die je nog kunt vinden. Tik op een kaart voor info, upgraden of in je deck zetten.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cards = require(ReplicatedStorage.Shared.Cards)
local Progression = require(ReplicatedStorage.Shared.Progression)
local EmotePage = require(script.Parent.EmotePage)
local LobbyArt = require(script.Parent.LobbyArt)
local ProfileClient = require(script.Parent.ProfileClient)
local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors
local L = LobbyArt.Colors

local DeckPage = {}

export type Context = {
	Overlay: Frame, -- waar pop-ups in komen
	toast: (string) -> (),
}

local TILE = 84
local TILE_H = math.floor(TILE * 1.2) + 22
local GAP_X = 12
local GAP_Y = 16
local COLUMNS = 4

local ctx: Context
local scroll: ScrollingFrame
local deckTiles: { LobbyArt.CardTile } = {}
local avgLabel: TextLabel
local swapBanner: Frame
local swapCard: string? = nil
local collectionHeader: TextLabel
local foundGrid: Frame
local lockedHeader: Frame
local lockedGrid: Frame
local collectionTiles: { [string]: LobbyArt.CardTile } = {}
local layoutKey = ""
local lastLevels: { [string]: number } = {}
local wiggle = 0

local RARITY_ORDER = { Common = 1, Rare = 2, Epic = 3, Legendary = 4 }

local function sortCards(list: { Cards.Card })
	table.sort(list, function(a, b)
		local ra, rb = RARITY_ORDER[a.Rarity] or 1, RARITY_ORDER[b.Rarity] or 1
		if ra ~= rb then
			return ra < rb
		end
		if a.Cost ~= b.Cost then
			return a.Cost < b.Cost
		end
		return a.Name < b.Name
	end)
end

local function gridHeight(count: number): number
	local rows = math.max(1, math.ceil(count / COLUMNS))
	return rows * TILE_H + (rows - 1) * GAP_Y + 8
end

local function makeGrid(name: string, order: number): Frame
	local grid = UIKit.frame(scroll, name, UDim2.new(1, 0, 0, 100), UDim2.fromScale(0, 0))
	grid.LayoutOrder = order
	grid.ZIndex = 3
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(TILE, TILE_H)
	layout.CellPadding = UDim2.fromOffset(GAP_X, GAP_Y)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	return grid
end

local function sectionHeader(text: string, order: number): (TextLabel, Frame)
	local holder = UIKit.frame(scroll, "Header", UDim2.new(1, 0, 0, 34), UDim2.fromScale(0, 0))
	holder.LayoutOrder = order
	holder.ZIndex = 3
	local label = LobbyArt.label(holder, text, UDim2.new(1, -32, 1, 0), UDim2.fromOffset(16, 0), 20, 2)
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label, holder
end

----------------------------------------------------------------------------------------------------
-- Kaart-info
----------------------------------------------------------------------------------------------------

-- Wat voor kaart het is, zoals onder de zeldzaamheid staat.
local function cardType(card: Cards.Card): string
	local troop = card.Troop
	if card.Spell then
		return "Spreuk"
	elseif troop and troop.Building then
		return "Gebouw"
	elseif troop and troop.Flying then
		return "Vliegende troep"
	end
	return "Troep"
end

local function seconds(value: number): string
	local text = string.format("%.1f", value):gsub("%.0$", "")
	return `{text} sec`
end

local function statRows(card: Cards.Card, level: number): { { string } }
	local now, nextPower = Progression.power(level), Progression.power(level + 1)
	local maxed = level >= Progression.MaxLevel
	local function value(base: number): { string }
		local current = math.floor(base * now + 0.5)
		local after = math.floor(base * nextPower + 0.5)
		return { tostring(current), if maxed then "" else `+{after - current}` }
	end
	local rows: { { string } } = {}
	local troop = card.Troop
	local spell = card.Spell
	if troop then
		local hp = value(troop.Hp)
		table.insert(rows, { "Levens", hp[1], hp[2] })
		local base = troop.Damage
		if troop.RampDamage and #troop.RampDamage > 0 then
			base = troop.RampDamage[1]
		end
		if base > 0 then
			local dmg = value(base)
			table.insert(rows, { if troop.SplashRadius > 0 then "Schade (gebied)" else "Schade", dmg[1], dmg[2] })
			local target = if troop.TargetsBuildingsOnly
				then "Gebouwen"
				elseif troop.HitsAir then "Lucht en grond"
				else "Grond"
			table.insert(rows, { "Doelwit", target, "" })
			table.insert(
				rows,
				{ "Bereik", if troop.Range <= 1.2 then "Dichtbij" else string.format("%.1f", troop.Range), "" }
			)
			table.insert(rows, { "Aanval elke", seconds(troop.HitSpeed), "" })
		end
		if troop.Count > 1 then
			table.insert(rows, { "Aantal", `x{troop.Count}`, "" })
		end
		local spawn = troop.Spawn
		if spawn then
			local spawned = Cards.get(spawn.CardId)
			local spawnName = if spawned then spawned.Name else spawn.CardId
			table.insert(rows, { "Maakt", `{spawn.Count}x {spawnName}`, "" })
		end
		if troop.Speed > 0 then
			local speed = if troop.Speed >= 1.4
				then "Heel snel"
				elseif troop.Speed >= 1.1 then "Snel"
				elseif troop.Speed >= 0.8 then "Normaal"
				else "Langzaam"
			table.insert(rows, { "Snelheid", speed, "" })
		end
		if troop.Lifetime then
			table.insert(rows, { "Blijft staan", seconds(troop.Lifetime), "" })
		end
	elseif spell then
		if spell.Damage > 0 then
			local dmg = value(spell.Damage)
			table.insert(rows, { "Schade", dmg[1], dmg[2] })
			local tower = value(spell.Damage * spell.TowerDamageMultiplier)
			table.insert(rows, { "Torenschade", tower[1], tower[2] })
		end
		table.insert(rows, { "Doelwit", "Lucht en grond", "" })
		table.insert(rows, { "Gebied", string.format("%.1f", spell.Radius), "" })
		if spell.FreezeTime then
			table.insert(rows, { "Bevriest", seconds(spell.FreezeTime), "" })
		end
		if spell.StunTime then
			table.insert(rows, { "Verdooft", seconds(spell.StunTime), "" })
		end
		if spell.SpawnCardId then
			local spawned = Cards.get(spell.SpawnCardId)
			local spawnName = if spawned then spawned.Name else spell.SpawnCardId
			table.insert(rows, { "Roept op", `{spell.SpawnCount or 1}x {spawnName}`, "" })
		end
	end
	return rows
end

local function openCard(cardId: string, deckSlot: number?)
	local data = ProfileClient.get()
	local card = Cards.get(cardId)
	if not data or not card then
		return
	end
	local entry = data.Cards[cardId]
	if entry and data.NewCards[cardId] then
		ProfileClient.send("SeenCard", cardId)
	end

	local rarityColor = LobbyArt.RarityColors[card.Rarity] or C.White
	local rows = statRows(card, if entry then entry.Level else 1)
	table.insert(rows, 1, { "Kosten", `{card.Cost} Aura`, "" })
	local CELL_W, CELL_H = 188, 38
	local lines = math.ceil(#rows / 2)
	-- Meer stats = iets hogere popup (bij 4 regels is hij even hoog als vroeger).
	local height = 470 + math.max(0, lines - 4) * CELL_H
	local popup = LobbyArt.popup(ctx.Overlay, card.Name, 392, height, LobbyArt.shade(rarityColor, 0.35))
	local body = popup.Body

	local tile = LobbyArt.cardTile(body, 130)
	tile.Root.Position = UDim2.fromOffset(4, 6)
	LobbyArt.setCardTile(tile, cardId, entry, false)

	local rarityLabel = LobbyArt.label(
		body,
		LobbyArt.RarityNames[card.Rarity] or card.Rarity,
		UDim2.fromOffset(220, 24),
		UDim2.fromOffset(148, 6),
		18,
		2
	)
	rarityLabel.TextXAlignment = Enum.TextXAlignment.Left
	rarityLabel.TextColor3 = rarityColor
	local levelText = if entry then `Level {entry.Level}` else `Te vinden in arena {card.Arena}`
	local levelLabel = LobbyArt.label(body, levelText, UDim2.fromOffset(220, 22), UDim2.fromOffset(148, 32), 16)
	levelLabel.TextXAlignment = Enum.TextXAlignment.Left
	local typeLabel = LobbyArt.label(body, cardType(card), UDim2.fromOffset(220, 20), UDim2.fromOffset(148, 56), 15)
	typeLabel.TextXAlignment = Enum.TextXAlignment.Left
	typeLabel.TextColor3 = Color3.fromRGB(200, 210, 255)
	local description =
		LobbyArt.label(body, card.Description, UDim2.fromOffset(222, 82), UDim2.fromOffset(148, 80), 14, 1)
	description.TextWrapped = true
	description.TextXAlignment = Enum.TextXAlignment.Left
	description.TextYAlignment = Enum.TextYAlignment.Top

	-- Stats in twee kolommen: naam klein erboven, waarde groot eronder, met in groen wat er bij de
	-- volgende upgrade bijkomt.
	local stats = UIKit.frame(body, "Stats", UDim2.new(1, -8, 0, lines * CELL_H + 10), UDim2.fromOffset(4, 168), C.Ink)
	stats.BackgroundTransparency = 0.6
	stats.ZIndex = 53
	UIKit.corner(stats, 6)
	for i, row in rows do
		local x = 12 + ((i - 1) % 2) * CELL_W
		local y = 5 + math.floor((i - 1) / 2) * CELL_H
		local name = LobbyArt.label(stats, row[1], UDim2.fromOffset(CELL_W - 16, 15), UDim2.fromOffset(x, y), 13)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextColor3 = Color3.fromRGB(200, 210, 255)
		local value = LobbyArt.label(stats, row[2], UDim2.fromOffset(CELL_W - 16, 20), UDim2.fromOffset(x, y + 15), 17)
		value.TextXAlignment = Enum.TextXAlignment.Left
		if row[3] ~= "" and entry then
			value.Text = `{row[2]} <font color="#5BE36A">{row[3]}</font>`
			value.RichText = true
		end
	end
	local below = 168 + lines * CELL_H + 10 + 12

	if not entry then
		local hint = LobbyArt.label(
			body,
			"Win gevechten en open kisten om deze kaart te vinden!",
			UDim2.new(1, -20, 0, 44),
			UDim2.fromOffset(10, below),
			16
		)
		hint.TextWrapped = true
		return
	end

	-- Knoppen: in je deck zetten en upgraden.
	local inDeck = table.find(data.Deck, cardId) ~= nil
	local canUpgrade, enoughCards = LobbyArt.canUpgrade(cardId, entry, data.Gold)
	local goldCost = Progression.goldNeeded(entry.Level)
	if not inDeck then
		local useButton = LobbyArt.button(
			body,
			"GEBRUIK",
			L.Blue,
			L.BlueDark,
			UDim2.fromOffset(160, 58),
			UDim2.new(0.25, 0, 0, below + 16),
			20
		)
		useButton.Activated:Connect(function()
			popup.Root:Destroy()
			DeckPage.startSwap(cardId)
		end)
	end
	if goldCost then
		local upgradeButton, face, label = LobbyArt.button(
			body,
			"",
			if canUpgrade then C.Green else L.Grey,
			if canUpgrade then C.GreenDark else L.GreyDark,
			UDim2.fromOffset(170, 58),
			UDim2.new(if inDeck then 0.5 else 0.73, 0, 0, below + 16),
			18
		)
		label.Size = UDim2.new(1, -40, 0.62, 0)
		label.Position = UDim2.new(0, 34, 0.17, 0)
		label.Text = if enoughCards then `UPGRADE {goldCost}` else "Meer kaarten nodig"
		if not enoughCards then
			UIKit.textSize(label, 14)
		end
		LobbyArt.coin(face, 26, UDim2.fromOffset(22, 29))
		upgradeButton.Activated:Connect(function()
			if not enoughCards then
				ctx.toast("Je hebt nog niet genoeg kaarten")
				return
			end
			if not canUpgrade then
				ctx.toast("Te weinig goud")
				return
			end
			ProfileClient.send("Upgrade", cardId)
			popup.Root:Destroy()
		end)
	else
		local maxLabel =
			LobbyArt.label(body, "Hoogste level!", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, below), 20, 2)
		maxLabel.TextColor3 = C.Gold
	end
	if deckSlot then
		levelLabel.Text ..= "  -  in je deck"
	end
end

----------------------------------------------------------------------------------------------------
-- Kaart in je deck zetten
----------------------------------------------------------------------------------------------------

function DeckPage.startSwap(cardId: string)
	swapCard = cardId
	swapBanner.Visible = true
	local card = Cards.get(cardId)
	local label = swapBanner:FindFirstChild("Text")
	if label and label:IsA("TextLabel") and card then
		label.Text = `Tik op een kaart in je deck om {card.Name} erin te zetten`
	end
	scroll.CanvasPosition = Vector2.zero
	UIKit.pop(swapBanner, 0.8, 0.25)
end

function DeckPage.cancelSwap()
	swapCard = nil
	if swapBanner then
		swapBanner.Visible = false
	end
	for _, tile in deckTiles do
		tile.Root.Rotation = 0
	end
end

----------------------------------------------------------------------------------------------------
-- Opbouw en bijwerken
----------------------------------------------------------------------------------------------------

function DeckPage.build(page: Frame, context: Context)
	ctx = context
	local s = Instance.new("ScrollingFrame")
	s.Name = "DeckScroll"
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = UDim2.new(1, 0, 1, -140)
	s.Position = UDim2.fromOffset(0, 60)
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.ScrollBarThickness = 4
	s.ScrollBarImageColor3 = C.White
	s.ZIndex = 3
	s.Parent = page
	scroll = s
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.Parent = s
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 24)
	padding.Parent = s

	-- Het deck.
	local deckHeight = 50 + 2 * TILE_H + GAP_Y + 12
	local panel = UIKit.plate(s, "Deck", UDim2.fromOffset(400, deckHeight), UDim2.fromScale(0, 0), L.BlueDark)
	panel.LayoutOrder = 1
	panel.ZIndex = 3
	local title = LobbyArt.label(panel, "Gevechtsdeck", UDim2.fromOffset(240, 36), UDim2.fromOffset(14, 6), 22, 2)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local avgBox = UIKit.hudBox(panel, "Average", UDim2.fromOffset(120, 30), UDim2.new(1, -132, 0, 9))
	avgBox.ZIndex = 4
	local drop = UIKit.frame(avgBox, "Drop", UDim2.fromOffset(22, 26), UDim2.fromOffset(6, 2), C.Aura)
	drop.ZIndex = 5
	if not UIKit.skin(drop, "drop") then
		drop.Rotation = 45
		UIKit.corner(drop, 4)
	else
		drop.BackgroundTransparency = 1
	end
	avgLabel = LobbyArt.label(avgBox, "", UDim2.new(1, -34, 1, 0), UDim2.fromOffset(30, 0), 15)
	avgLabel.TextXAlignment = Enum.TextXAlignment.Left
	avgLabel.ZIndex = 6

	local startX = (400 - (COLUMNS * TILE + (COLUMNS - 1) * GAP_X)) / 2
	for i = 1, 8 do
		local tile = LobbyArt.cardTile(panel, TILE)
		local col, row = (i - 1) % COLUMNS, (i - 1) // COLUMNS
		tile.Root.Position = UDim2.fromOffset(startX + col * (TILE + GAP_X), 50 + row * (TILE_H + GAP_Y))
		tile.Root.Activated:Connect(function()
			local id = swapCard
			if id then
				ProfileClient.send("SetDeck", i, id)
				DeckPage.cancelSwap()
				UIKit.pop(tile.Root, 1.3, 0.3)
				return
			end
			if tile.CardId ~= "" then
				openCard(tile.CardId, i)
			end
		end)
		deckTiles[i] = tile
	end

	-- Balk die verschijnt als je een kaart in je deck wilt zetten.
	local banner = UIKit.frame(panel, "SwapBanner", UDim2.new(1, -12, 0, 40), UDim2.fromOffset(6, 4), C.Ink)
	banner.BackgroundTransparency = 0.1
	banner.ZIndex = 20
	banner.Visible = false
	UIKit.corner(banner, 6)
	UIKit.stroke(banner, 2, C.Gold)
	local bannerText = LobbyArt.label(banner, "", UDim2.new(1, -96, 1, -6), UDim2.fromOffset(8, 3), 13)
	bannerText.Name = "Text"
	bannerText.TextWrapped = true
	bannerText.TextColor3 = C.Gold
	bannerText.ZIndex = 22
	local cancel =
		LobbyArt.button(banner, "STOP", L.Red, L.RedDark, UDim2.fromOffset(76, 30), UDim2.new(1, -42, 0.5, -3), 14)
	cancel.Activated:Connect(DeckPage.cancelSwap)
	swapBanner = banner

	collectionHeader = sectionHeader("Collectie", 2)
	foundGrid = makeGrid("Found", 3)
	local _, lockedHolder = sectionHeader("Nog te vinden", 4)
	lockedHeader = lockedHolder
	lockedGrid = makeGrid("Locked", 5)

	-- Emote-deck en emote-collectie onderaan de pagina.
	EmotePage.build(s, context, 10)
end

local function rebuildCollection(data: Progression.ProfileData)
	for _, tile in collectionTiles do
		tile.Root:Destroy()
	end
	collectionTiles = {}
	local found, locked = {}, {}
	for _, card in Cards.List do
		if data.Cards[card.Id] then
			if not table.find(data.Deck, card.Id) then
				table.insert(found, card)
			end
		else
			table.insert(locked, card)
		end
	end
	sortCards(found)
	table.sort(locked, function(a, b)
		if a.Arena ~= b.Arena then
			return a.Arena < b.Arena
		end
		return (RARITY_ORDER[a.Rarity] or 1) < (RARITY_ORDER[b.Rarity] or 1)
	end)
	for i, card in found do
		local tile = LobbyArt.cardTile(foundGrid, TILE)
		tile.Root.LayoutOrder = i
		tile.Root.Activated:Connect(function()
			openCard(card.Id, nil)
		end)
		collectionTiles[card.Id] = tile
	end
	for i, card in locked do
		local tile = LobbyArt.cardTile(lockedGrid, TILE)
		tile.Root.LayoutOrder = i
		tile.Root.Activated:Connect(function()
			openCard(card.Id, nil)
		end)
		collectionTiles[card.Id] = tile
	end
	foundGrid.Size = UDim2.new(1, 0, 0, if #found > 0 then gridHeight(#found) else 0)
	foundGrid.Visible = #found > 0
	lockedGrid.Size = UDim2.new(1, 0, 0, gridHeight(#locked))
	lockedGrid.Visible = #locked > 0
	lockedHeader.Visible = #locked > 0
	local owned = 0
	for _ in data.Cards do
		owned += 1
	end
	collectionHeader.Text = `Collectie  {owned}/{#Cards.List}`
end

function DeckPage.refresh(data: Progression.ProfileData)
	if not scroll then
		return
	end
	-- Opnieuw opbouwen als je deck of je collectie veranderd is; anders alleen getallen bijwerken.
	local owned = {}
	for id in data.Cards do
		table.insert(owned, id)
	end
	table.sort(owned)
	local key = table.concat(data.Deck, ",") .. "|" .. table.concat(owned, ",")
	if key ~= layoutKey then
		layoutKey = key
		rebuildCollection(data)
	end

	for i, tile in deckTiles do
		local id = data.Deck[i]
		if id then
			LobbyArt.setCardTile(tile, id, data.Cards[id], data.NewCards[id] == true)
		end
	end
	for id, tile in collectionTiles do
		LobbyArt.setCardTile(tile, id, data.Cards[id], data.NewCards[id] == true)
	end
	avgLabel.Text = string.format("%.1f gemiddeld", Progression.averageCost(data.Deck))
	EmotePage.refresh(data)

	-- Net ge-upgradede kaart: laten stuiteren.
	for id, entry in data.Cards do
		local before = lastLevels[id]
		if before and entry.Level > before then
			local card = Cards.get(id)
			ctx.toast(`{if card then card.Name else id} is nu level {entry.Level}!`)
			local index = table.find(data.Deck, id)
			local tile = if index then deckTiles[index] else collectionTiles[id]
			if tile then
				UIKit.pop(tile.Root, 1.5, 0.45)
			end
		end
		lastLevels[id] = entry.Level
	end
end

-- Hoeveel kaarten je nu kunt upgraden (voor het rode bolletje op het tabblad).
function DeckPage.upgradeCount(data: Progression.ProfileData): number
	local count = 0
	for id, entry in data.Cards do
		if LobbyArt.canUpgrade(id, entry, data.Gold) then
			count += 1
		end
	end
	return count
end

-- Elke frame: deckkaarten wiebelen als je er een kaart in wilt zetten.
function DeckPage.step(dt: number)
	EmotePage.step(dt)
	if not swapCard then
		return
	end
	wiggle += dt
	for i, tile in deckTiles do
		tile.Root.Rotation = math.sin(wiggle * 14 + i) * 3
	end
end

-- Ruimte bovenin (balk met goud en gems) en onderin (tabbladen) die vrij moet blijven.
function DeckPage.setInsets(top: number, bottom: number)
	if scroll then
		scroll.Position = UDim2.fromOffset(0, top)
		scroll.Size = UDim2.new(1, 0, 1, -(top + bottom))
	end
end

return DeckPage
