--!strict
-- De winkel en de Aura Pass (seizoenspas), als groot venster boven de lobby.
-- Zelfde stijl en maten als de andere v3-schermen: mockup-pixels op een 1080x1920-vlak (Hud.luau),
-- onderdelen uit ui_atlas3/4/5 en ui_atlas_rewards. Alles wat je koopt gaat via de server (ShopServer):
-- deze module laat alleen zien wat er in het profiel staat en stuurt LobbyAction "Shop".
--
-- Tabblad Winkel: starterspakket, dagelijkse deals, kisten, goud, gems (Robux), VIP en skins (binnenkort).
-- Tabblad Aura Pass: seizoen, XP-balk, premium kopen, 30 treden met een gratis en een premium beloning.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cards = require(ReplicatedStorage.Shared.Cards)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Shop = require(ReplicatedStorage.Shared.Shop)
local Audio = require(script.Parent.Audio)
local CharacterModels = require(script.Parent.CharacterModels)
local ChestReveal = require(script.Parent.ChestReveal)
local HomeScreen = require(script.Parent.HomeScreen)
local Hud = require(script.Parent.Hud)
local ProfileClient = require(script.Parent.ProfileClient)

local ShopUI = {}

local W, H = 1080, 1920
local CARD_W, CARD_H = 187, 238
local CONTENT_W = 940
local SCROLL_X, SCROLL_Y, SCROLL_H = 70, 400, 1400

local CREAM = Hud.Cream
local WHITE = Color3.new(1, 1, 1)
local GOLD_TEXT = Color3.fromRGB(255, 215, 90)
local GREEN_TEXT = Color3.fromRGB(170, 255, 140)
local EPIC_TEXT = Color3.fromRGB(255, 224, 255)
local INK_GOLD = Color3.fromRGB(58, 26, 4)
local INK_GREEN = Color3.fromRGB(18, 61, 16)
local INK_EPIC = Color3.fromRGB(63, 15, 128)
local BLUE_INK = Hud.Inks.Blue

local RARITY_STRIP: { [string]: { Color3 } } = {
	Common = { Color3.fromRGB(233, 238, 248), Color3.fromRGB(154, 166, 196) },
	Rare = { Color3.fromRGB(255, 192, 102), Color3.fromRGB(255, 122, 26) },
	Epic = { Color3.fromRGB(229, 155, 255), Color3.fromRGB(155, 61, 240) },
	Legendary = { Color3.fromRGB(255, 242, 168), Color3.fromRGB(143, 240, 255) },
}
local RARITY_NAME: { [string]: string } = {
	Common = "Gewoon",
	Rare = "Zeldzaam",
	Epic = "Episch",
	Legendary = "Legendarisch",
}

local layer: Frame
local dim: TextButton
local canvas: Frame
local columnFrame: Frame
local root: Frame? = nil
local modalRoot: Frame? = nil
local scroller: ScrollingFrame? = nil
local currentTab = "shop"
local lastState = ""
local toast: (string) -> () = function() end

local info: Shop.ShopInfo = { Restricted = true, Vip = false, Prices = {}, Studio = false }

---------------------------------------------------------------------------
-- Hulpjes (zelfde als MenuScreens)
---------------------------------------------------------------------------

local function tween(object: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local t =
		TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local function sound(name: string)
	pcall(Audio.play, name)
end

local function image(
	parent: Instance,
	piece: string,
	x: number,
	y: number,
	w: number,
	h: number,
	z: number?,
	detail: number?
): ImageLabel
	local img = Hud.image(parent, piece, x, y, w, h, detail)
	img.ZIndex = z or 1
	return img
end

local function fit(parent: Instance, piece: string, x: number, y: number, w: number, h: number, z: number?): ImageLabel
	local img = Hud.imageFit(parent, piece, x, y, w, h)
	img.ZIndex = z or 2
	return img
end

local function text(
	parent: Instance,
	value: string,
	x: number,
	y: number,
	size: number,
	opts: Hud.TextOptions?,
	z: number?
): Hud.Text
	local t = Hud.text(parent, value, x, y, size, opts)
	t.Frame.ZIndex = z or 5
	return t
end

local function hitArea(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	z: number?
): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.BackgroundTransparency = 1
	b.AutoButtonColor = false
	b.ZIndex = z or 20
	Hud.place(b, parent, x, y, w, h)
	return b
end

-- Knop die indeukt bij aanraken en terugveert. Inhoud hoort in de teruggegeven Face.
local function pressable(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	onClick: () -> ()
): Frame
	local holder = Hud.frame(parent, name, x, y, w, h)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundTransparency = 1
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1, 1)
	Hud.setDesign(face, w, h)
	face.Parent = holder
	local button = Instance.new("TextButton")
	button.Name = "Hit"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 20
	button.Parent = holder
	local function release()
		if face:GetAttribute("Pressed") then
			face:SetAttribute("Pressed", false)
			tween(face, 0.2, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
		end
	end
	button.MouseButton1Down:Connect(function()
		face:SetAttribute("Pressed", true)
		tween(face, 0.06, { Size = UDim2.fromScale(0.94, 0.94) })
	end)
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	button.Activated:Connect(function()
		release()
		onClick()
	end)
	return face
end

-- 1250 -> "1.250"
local function thousands(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if out:sub(1, 1) == "." then
		out = out:sub(2)
	end
	return out
end

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local function tint(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

-- Kleine kaart (zelfde opbouw als in het profiel), `w` mockup-pixels breed.
local function miniCard(parent: Instance, cardId: string, x: number, y: number, w: number, z: number, skinTint: Color3?)
	local data = Cards.get(cardId)
	if not data then
		return
	end
	local h = w * CARD_H / CARD_W
	local slot = Hud.frame(parent, "Card", x, y, w, h)
	slot.ZIndex = z
	local detail = w / CARD_W
	local backdrop = Hud.frame(slot, "Backdrop", 3 * detail, 3 * detail, w - 6 * detail, h - 6 * detail)
	backdrop.BackgroundTransparency = 0
	backdrop.BackgroundColor3 = WHITE
	backdrop.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.05, 0)
	corner.Parent = backdrop
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	local base = skinTint or data.Color
	gradient.Color = ColorSequence.new(tint(base, 0.35), shade(base, 0.25))
	gradient.Parent = backdrop

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Portrait"
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = z + 1
	if skinTint then
		viewport.ImageColor3 = tint(skinTint, 0.4)
	end
	Hud.place(viewport, slot, 3 * detail, 3 * detail, w - 6 * detail, h - 6 * detail)
	CharacterModels.showInViewport(viewport, cardId)

	image(slot, "cardVignette", 6 * detail, 6 * detail, w - 12 * detail, h - 12 * detail, z + 2)
	image(slot, "cardFrame", 0, 0, w, h, z + 3, detail)
	local strip = Hud.frame(slot, "Rarity", 12 * detail, 7 * detail, w - 24 * detail, 5 * detail)
	strip.BackgroundTransparency = 0
	strip.BackgroundColor3 = WHITE
	strip.ZIndex = z + 4
	local stripCorner = Instance.new("UICorner")
	stripCorner.CornerRadius = UDim.new(0.5, 0)
	stripCorner.Parent = strip
	local colors = RARITY_STRIP[data.Rarity] or RARITY_STRIP.Common
	local stripGradient = Instance.new("UIGradient")
	stripGradient.Color = ColorSequence.new(colors[1], colors[2])
	stripGradient.Parent = strip
end

-- Prijs met een munt- of gem-icoon ervoor, samen gecentreerd op x. `currency`: "Gold", "Gems" of "Robux".
local function price(parent: Instance, currency: string, amount: number, x: number, y: number, size: number, z: number)
	local label = if amount == 0 and currency ~= "Robux" then "Gratis" else thousands(amount)
	local probe = Hud.text(parent, label, 0, 0, size)
	local width = probe.Width
	probe.Frame:Destroy()
	local iconW = size * 1.15
	local gap = size * 0.12
	local total = (if amount == 0 and currency ~= "Robux" then 0 else iconW + gap) + width
	local left = x - total / 2
	if amount == 0 and currency ~= "Robux" then
		text(parent, label, x, y, size, { Align = 0.5, Color = GREEN_TEXT, Ink = INK_GREEN }, z)
		return
	end
	if currency == "Robux" then
		-- Het Robux-teken zit in de Roblox-lettertypes (privé-teken U+E002).
		local glyph = Instance.new("TextLabel")
		glyph.Name = "Robux"
		glyph.BackgroundTransparency = 1
		glyph.Text = utf8.char(0xE002)
		glyph.Font = Enum.Font.BuilderSansBold
		glyph.TextScaled = true
		glyph.TextColor3 = WHITE
		glyph.ZIndex = z
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = Hud.Inks.Default
		stroke.Parent = glyph
		Hud.place(glyph, parent, left, y - size * 0.12, iconW, size * 1.2)
	else
		fit(parent, if currency == "Gems" then "gem" else "coin", left, y - size * 0.2, iconW, size * 1.3, z)
	end
	text(parent, label, left + iconW + gap, y, size, { Align = 0 }, z)
end

local function robuxPrice(id: string): number
	local real = info.Prices[id]
	if real then
		return real
	end
	if id == Shop.VIP.Id then
		return Shop.VIP.Robux
	end
	local _, robux = Shop.robuxProduct(id)
	return robux
end

---------------------------------------------------------------------------
-- Kopen
---------------------------------------------------------------------------

local function buyRobux(id: string)
	sound("UiClick")
	local player = Players.LocalPlayer
	if id == Shop.VIP.Id then
		if Shop.VIP.PassId ~= 0 then
			MarketplaceService:PromptGamePassPurchase(player, Shop.VIP.PassId)
		elseif info.Studio then
			ProfileClient.send("Shop", "TestBuy", id)
		else
			toast("VIP is binnenkort te koop!")
		end
		return
	end
	local productId = Shop.robuxProduct(id)
	if productId ~= 0 then
		MarketplaceService:PromptProductPurchase(player, productId)
	elseif info.Studio then
		ProfileClient.send("Shop", "TestBuy", id)
	else
		toast("Binnenkort te koop!")
	end
end

---------------------------------------------------------------------------
-- Kleine pop-up boven de winkel (bevestigen, kansen, "Gekocht!")
---------------------------------------------------------------------------

local function closeModal()
	local m = modalRoot
	modalRoot = nil
	if m then
		m:Destroy()
	end
end

-- Pop-up van 860 breed en `h` hoog in het midden. Geeft het vlak (ontwerpmaat 860 x h).
local function modal(title: string, h: number): Frame
	closeModal()
	local m = Instance.new("Frame")
	m.Name = "Modal"
	m.BackgroundTransparency = 1
	m.Size = UDim2.fromScale(1, 1)
	m.ZIndex = 30
	Hud.setDesign(m, W, H)
	m.Parent = canvas
	modalRoot = m

	local shadow = Instance.new("TextButton")
	shadow.Name = "Dim"
	shadow.Text = ""
	shadow.AutoButtonColor = false
	shadow.BorderSizePixel = 0
	shadow.BackgroundColor3 = Color3.fromRGB(6, 10, 40)
	shadow.BackgroundTransparency = 0.45
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.ZIndex = 30
	shadow:SetAttribute("ClickSound", "None")
	shadow.Parent = m
	shadow.Activated:Connect(closeModal)

	local y = math.floor((H - h) / 2)
	local panel = Hud.frame(m, "Panel", 110, y, 860, h)
	panel.ZIndex = 31
	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = panel
	tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	hitArea(panel, "Blocker", 0, 0, 860, h, 31)
	image(panel, "popupFrame", 0, 0, 860, h, 32)
	image(panel, "popupHead", 10, 8, 840, 120, 33)
	text(panel, title, 430, 34, 58, { Align = 0.5, Ink = BLUE_INK }, 36)
	local close = pressable(panel, "Close", 770, -30, 110, 110, closeModal)
	image(close, "closeButton", 0, 0, 110, 110, 40)
	sound("UiOpen")
	return panel
end

-- Grote groene koopknop onderin een pop-up.
local function buyButton(panel: Frame, h: number, currency: string, amount: number, onBuy: () -> ())
	local button = pressable(panel, "Buy", 200, h - 200, 460, 160, function()
		closeModal()
		onBuy()
	end)
	image(button, "buttonBigGreen", 0, 0, 460, 160, 36, 1.2)
	price(button, currency, amount, 230, 44, 64, 38)
end

-- Rij beloningen (goud, gems, kaarten) gecentreerd in een vlak. Geeft de hoogte.
local function rewardRow(
	parent: Instance,
	y: number,
	width: number,
	gold: number,
	gems: number,
	cardsList: { { id: string, count: number } },
	z: number
): number
	local items: { { kind: string, id: string?, count: number } } = {}
	if gold > 0 then
		table.insert(items, { kind = "Gold", count = gold })
	end
	if gems > 0 then
		table.insert(items, { kind = "Gems", count = gems })
	end
	for _, stack in cardsList do
		table.insert(items, { kind = "Card", id = stack.id, count = stack.count })
	end
	local perRow = 4
	local cellW, cellH = 180, 290
	local rows = math.max(1, math.ceil(#items / perRow))
	for i, item in items do
		local row = (i - 1) // perRow
		local col = (i - 1) % perRow
		local inRow = math.min(perRow, #items - row * perRow)
		local x = width / 2 - inRow * cellW / 2 + col * cellW
		local cy = y + row * cellH
		if item.kind == "Card" and item.id then
			miniCard(parent, item.id, x + 15, cy, 150, z)
			text(parent, `x{item.count}`, x + cellW / 2, cy + 200, 46, { Align = 0.5 }, z + 6)
		else
			fit(parent, if item.kind == "Gold" then "gold_pile" else "gem_pile", x + 10, cy + 20, 160, 150, z)
			text(parent, thousands(item.count), x + cellW / 2, cy + 200, 46, { Align = 0.5 }, z + 6)
		end
	end
	return rows * cellH
end

local function showResult(r: Shop.ShopResult)
	local chest = r.chest
	if chest then
		ChestReveal.play(columnFrame, chest :: any, nil)
	end
	if r.gold <= 0 and r.gems <= 0 and #r.cards == 0 then
		if not chest then
			toast(r.title)
		end
		return
	end
	local count = (if r.gold > 0 then 1 else 0) + (if r.gems > 0 then 1 else 0) + #r.cards
	local h = 420 + math.ceil(count / 4) * 290
	local panel = modal(r.title, h)
	text(panel, "Dit is van jou:", 430, 150, 40, { Align = 0.5, Color = CREAM }, 36)
	rewardRow(panel, 210, 860, r.gold, r.gems, r.cards, 36)
	local ok = pressable(panel, "Ok", 230, h - 170, 400, 140, closeModal)
	image(ok, "buttonBigBlue", 0, 0, 400, 140, 36, 1.1)
	text(ok, "Top!", 200, 36, 60, { Align = 0.5 }, 38)
	sound("CrownGet")
end

---------------------------------------------------------------------------
-- Tabblad Winkel
---------------------------------------------------------------------------

type Section = { h: number, build: (Frame) -> () }

local function header(title: string, sub: string?): Section
	return {
		h = 96,
		build = function(f)
			text(f, title, 10, 22, 54, { Align = 0 }, 5)
			if sub then
				text(f, sub, CONTENT_W - 10, 34, 34, { Align = 1, Color = CREAM }, 5)
			end
		end,
	}
end

local function starterSection(): Section
	return {
		h = 330,
		build = function(f)
			local face = pressable(f, "Starter", 0, 10, CONTENT_W, 300, function()
				buyRobux(Shop.StarterPack.Id)
			end)
			image(face, "panelGold", 0, 0, CONTENT_W, 300, 2, 1.2)
			image(face, "ribbonRed", 560, -18, 360, 92, 3, 0.8)
			text(face, "Eenmalig!", 740, -2, 42, { Align = 0.5 }, 6)
			text(face, Shop.StarterPack.Name, 40, 30, 56, { Align = 0, Ink = INK_GOLD }, 6)
			fit(face, "gem_pile", 30, 100, 200, 150, 4)
			fit(face, "gold_pile", 210, 100, 200, 150, 4)
			text(face, `{thousands(Shop.StarterPack.Gems)} gems`, 430, 120, 44, { Align = 0 }, 6)
			text(face, `{thousands(Shop.StarterPack.Gold)} goud`, 430, 180, 44, { Align = 0 }, 6)
			image(face, "buttonBigGreen", 660, 110, 260, 150, 4, 1)
			price(face, "Robux", robuxPrice(Shop.StarterPack.Id), 790, 150, 52, 7)
		end,
	}
end

local function dealTile(f: Frame, index: number, item: Shop.DealItem, x: number, y: number)
	local tw, th = 296, 420
	local face = pressable(f, "Deal" .. index, x, y, tw, th, function()
		if item.Bought then
			toast("Al gekocht. Morgen nieuwe deals!")
			return
		end
		local card = Cards.get(item.Card)
		if not card then
			return
		end
		if item.Price == 0 then
			ProfileClient.send("Shop", "Deal", index)
			return
		end
		local panel = modal(card.Name, 820)
		miniCard(panel, item.Card, 300, 150, 260, 36)
		text(panel, `{item.Count}x {RARITY_NAME[card.Rarity] or card.Rarity}`, 430, 500, 46, { Align = 0.5 }, 40)
		text(panel, "Kaarten om je held sterker te maken", 430, 560, 32, { Align = 0.5, Color = CREAM }, 40)
		buyButton(panel, 820, item.Currency, item.Price, function()
			ProfileClient.send("Shop", "Deal", index)
		end)
	end)
	local card = Cards.get(item.Card)
	local panelPiece = if item.Bought then "panelDark" elseif item.Price == 0 then "panelGold" else "panelBlue"
	image(face, panelPiece, 0, 0, tw, th, 2, 1)
	if card then
		miniCard(face, item.Card, (tw - 170) / 2, 24, 170, 4)
		text(face, `x{item.Count}`, tw - 26, 196, 46, { Align = 1 }, 12)
	end
	image(face, "pill", 20, th - 110, tw - 40, 84, 3, 0.9)
	if item.Bought then
		fit(face, "check", tw / 2 - 40, th - 116, 80, 80, 12)
	else
		price(face, item.Currency, item.Price, tw / 2, th - 92, 44, 12)
	end
	local rarity = if card then RARITY_NAME[card.Rarity] or "" else ""
	text(face, rarity, tw / 2, th - 160, 30, { Align = 0.5, Color = CREAM }, 12)
end

local function dealsSection(data: Progression.ProfileData): Section
	local items = data.Deals.Items
	local rows = math.ceil(#items / 3)
	return {
		h = rows * 446,
		build = function(f)
			for i, item in items do
				local col = (i - 1) % 3
				local row = (i - 1) // 3
				dealTile(f, i, item, col * 322, row * 446)
			end
		end,
	}
end

local function openChestOffer(offer: Shop.ChestOffer, data: Progression.ProfileData)
	local kind = Progression.Chests[offer.Chest]
	local arena = Progression.arenaFor(data.Trophies).Index
	local preview = data.ChestPreviews[offer.Chest]
	if info.Restricted and preview then
		-- Open kist: je ziet precies wat je krijgt.
		local count = (if preview.gold > 0 then 1 else 0) + (if preview.gems > 0 then 1 else 0) + #preview.cards
		local h = 560 + math.ceil(count / 4) * 290
		local panel = modal(kind.Name, h)
		text(panel, "Open kist: dit zit erin", 430, 150, 40, { Align = 0.5, Color = GOLD_TEXT }, 36)
		rewardRow(panel, 220, 860, preview.gold, preview.gems, preview.cards, 36)
		buyButton(panel, h, "Gems", offer.Gems, function()
			ProfileClient.send("Shop", "Chest", offer.Chest)
		end)
		return
	end
	local panel = modal(kind.Name, 1060)
	fit(panel, HomeScreen.ChestArt[offer.Chest] or "chest_snack", 280, 130, 300, 260, 36)
	local total = Progression.chestCards(kind, arena)
	local goldMin, goldMax = Progression.chestGold(kind, arena)
	text(panel, `{total} kaarten`, 430, 410, 44, { Align = 0.5 }, 40)
	text(
		panel,
		`{thousands(goldMin)} - {thousands(goldMax)} goud`,
		430,
		466,
		38,
		{ Align = 0.5, Color = GOLD_TEXT },
		40
	)
	text(panel, "Kans op minstens 1 kaart:", 430, 530, 34, { Align = 0.5, Color = CREAM }, 40)
	local y = 584
	for _, odds in Shop.chestOdds(offer.Chest, arena) do
		if odds.Rarity ~= "Common" then
			local pct = odds.Chance * 100
			local label = if pct >= 99.95
				then "100%"
				elseif pct >= 1 then `{math.floor(pct + 0.5)}%`
				else `{(string.gsub(string.format("%.1f", pct), "%.", ","))}%`
			local colors = RARITY_STRIP[odds.Rarity]
			text(panel, RARITY_NAME[odds.Rarity] or odds.Rarity, 200, y, 38, { Align = 0, Color = colors[1] }, 40)
			text(panel, label, 660, y, 38, { Align = 1 }, 40)
			y += 56
		end
	end
	buyButton(panel, 1060, "Gems", offer.Gems, function()
		ProfileClient.send("Shop", "Chest", offer.Chest)
	end)
end

local function chestSection(data: Progression.ProfileData): Section
	return {
		h = 460,
		build = function(f)
			for i, offer in Shop.ChestOffers do
				local tw, th = 296, 430
				local face = pressable(f, "Chest" .. offer.Chest, (i - 1) * 322, 0, tw, th, function()
					openChestOffer(offer, data)
				end)
				local kind = Progression.Chests[offer.Chest]
				image(face, if offer.Chest == "Magic" then "panelEpic" else "panelBlue", 0, 0, tw, th, 2, 1)
				fit(face, HomeScreen.ChestArt[offer.Chest] or "chest_snack", 20, 20, tw - 40, 220, 4)
				text(face, kind.Name, tw / 2, 254, 34, { Align = 0.5 }, 8)
				local tag = if info.Restricted then "Bekijk inhoud" else "Bekijk kansen"
				text(face, tag, tw / 2, 298, 28, { Align = 0.5, Color = CREAM }, 8)
				image(face, "pill", 20, th - 100, tw - 40, 80, 3, 0.9)
				price(face, "Gems", offer.Gems, tw / 2, th - 84, 42, 8)
			end
		end,
	}
end

local function goldSection(): Section
	return {
		h = 400,
		build = function(f)
			for i, pack in Shop.GoldPacks do
				local tw, th = 296, 370
				local face = pressable(f, pack.Id, (i - 1) * 322, 0, tw, th, function()
					local panel = modal(pack.Name, 760)
					fit(panel, "gold_pile", 230, 150, 400, 300, 36)
					text(panel, `{thousands(pack.Gold)} goud`, 430, 470, 56, { Align = 0.5, Color = GOLD_TEXT }, 40)
					buyButton(panel, 760, "Gems", pack.Gems, function()
						ProfileClient.send("Shop", "Gold", pack.Id)
					end)
				end)
				image(face, "panelBlue", 0, 0, tw, th, 2, 1)
				fit(face, "gold_pile", 20, 24 + (3 - i) * 14, tw - 40, 160 + i * 14, 4)
				text(face, thousands(pack.Gold), tw / 2, 214, 46, { Align = 0.5, Color = GOLD_TEXT }, 8)
				image(face, "pill", 20, th - 100, tw - 40, 80, 3, 0.9)
				price(face, "Gems", pack.Gems, tw / 2, th - 84, 42, 8)
			end
		end,
	}
end

local function gemSection(): Section
	local rows = math.ceil(#Shop.GemPacks / 3)
	return {
		h = rows * 440,
		build = function(f)
			for i, pack in Shop.GemPacks do
				local tw, th = 296, 410
				local col = (i - 1) % 3
				local row = (i - 1) // 3
				local face = pressable(f, pack.Id, col * 322, row * 440, tw, th, function()
					buyRobux(pack.Id)
				end)
				image(face, if i >= 5 then "panelEpic" else "panelBlue", 0, 0, tw, th, 2, 1)
				local grow = math.min(1, 0.55 + i * 0.09)
				local iw, ih = (tw - 40) * grow, 190 * grow
				fit(face, if i == 1 then "gem" else "gem_pile", (tw - iw) / 2, 40 + (190 - ih), iw, ih, 4)
				text(face, thousands(pack.Gems), tw / 2, 244, 50, { Align = 0.5, Color = EPIC_TEXT }, 8)
				image(face, "buttonBigGreen", 20, th - 112, tw - 40, 96, 3, 0.7)
				price(face, "Robux", robuxPrice(pack.Id), tw / 2, th - 88, 42, 8)
				if pack.Badge then
					image(face, "ribbonRed", 10, -22, tw - 20, 70, 6, 0.6)
					text(face, pack.Badge, tw / 2, -8, 30, { Align = 0.5 }, 12)
				end
			end
		end,
	}
end

local function vipSection(): Section
	return {
		h = 380,
		build = function(f)
			local face = pressable(f, "VIP", 0, 10, CONTENT_W, 350, function()
				if info.Vip then
					toast("Je bent al VIP!")
				else
					buyRobux(Shop.VIP.Id)
				end
			end)
			image(face, "panelEpic", 0, 0, CONTENT_W, 350, 2, 1.2)
			fit(face, "medal", 30, 40, 170, 250, 4)
			text(face, "VIP", 230, 30, 70, { Align = 0, Color = GOLD_TEXT, Ink = INK_EPIC }, 6)
			text(face, "Voor altijd", 400, 52, 34, { Align = 0, Color = EPIC_TEXT }, 6)
			for i, perk in Shop.VIP.Perks do
				fit(face, "check", 230, 102 + i * 56, 46, 46, 5)
				text(face, perk, 290, 108 + i * 56, 36, { Align = 0 }, 6)
			end
			if info.Vip then
				image(face, "pill", 680, 240, 230, 80, 3, 0.9)
				text(face, "Actief", 795, 256, 44, { Align = 0.5, Color = GREEN_TEXT, Ink = INK_GREEN }, 8)
			else
				image(face, "buttonBigGreen", 680, 220, 230, 110, 3, 0.8)
				price(face, "Robux", robuxPrice(Shop.VIP.Id), 795, 248, 46, 8)
			end
		end,
	}
end

local function skinSection(): Section
	return {
		h = 420,
		build = function(f)
			for i, skin in Shop.Skins do
				if i > 3 then
					break
				end
				local tw, th = 296, 400
				local face = pressable(f, skin.Id, (i - 1) * 322, 0, tw, th, function()
					if not skin.ForSale then
						toast("Skins komen binnenkort!")
						return
					end
					local panel = modal(skin.Name, 820)
					miniCard(panel, skin.Card, 300, 150, 260, 36, skin.Tint)
					buyButton(panel, 820, "Gems", skin.Gems, function()
						ProfileClient.send("Shop", "BuySkin", skin.Id)
					end)
				end)
				image(face, "panelBlue", 0, 0, tw, th, 2, 1)
				miniCard(face, skin.Card, (tw - 170) / 2, 20, 170, 4, skin.Tint)
				text(face, skin.Name, tw / 2, 250, 32, { Align = 0.5 }, 12)
				image(face, "pill", 20, th - 100, tw - 40, 80, 3, 0.9)
				if skin.ForSale then
					price(face, "Gems", skin.Gems, tw / 2, th - 84, 42, 12)
				else
					text(face, "Binnenkort", tw / 2, th - 80, 36, { Align = 0.5, Color = CREAM }, 12)
				end
			end
		end,
	}
end

local function shopSections(data: Progression.ProfileData): { Section }
	local now = ProfileClient.now()
	local list: { Section } = {}
	if not data.StarterBought then
		table.insert(list, starterSection())
	end
	table.insert(
		list,
		header("Dagelijkse deals", `Nieuw over {ProfileClient.formatLeft(Progression.nextDayAt(now) - now)}`)
	)
	table.insert(list, dealsSection(data))
	table.insert(list, header("Kisten", if info.Restricted then "Je ziet wat erin zit" else nil))
	table.insert(list, chestSection(data))
	table.insert(list, header("Goud"))
	table.insert(list, goldSection())
	table.insert(list, header("Gems"))
	table.insert(list, gemSection())
	table.insert(list, header("VIP"))
	table.insert(list, vipSection())
	table.insert(list, header("Skins", "Binnenkort"))
	table.insert(list, skinSection())
	return list
end

---------------------------------------------------------------------------
-- Tabblad Aura Pass
---------------------------------------------------------------------------

local function passRewardArt(
	face: Frame,
	reward: Shop.PassReward,
	data: Progression.ProfileData,
	w: number,
	h: number,
	z: number
)
	if reward.Kind == "Chest" then
		fit(face, HomeScreen.ChestArt[reward.Chest or "Snack"] or "chest_snack", 20, 10, w - 40, h - 70, z)
		local kind = Progression.Chests[reward.Chest or "Snack"]
		text(face, if kind then kind.Name else "", w / 2, h - 58, 30, { Align = 0.5 }, z + 6)
	elseif reward.Kind == "Cards" then
		local id = Shop.passCard(data, reward.Rarity or "Common")
		if id then
			miniCard(face, id, (w - 100) / 2 - 50, 14, 100, z)
			text(face, `x{reward.Amount or 1}`, w / 2 + 70, 54, 44, { Align = 0.5 }, z + 6)
			local rarity = RARITY_NAME[reward.Rarity or "Common"] or ""
			text(face, rarity, w / 2, h - 58, 30, { Align = 0.5, Color = CREAM }, z + 6)
		else
			-- Nog geen kaart van die zeldzaamheid: je krijgt goud.
			local gold = (Shop.CardGoldFallback[reward.Rarity or "Common"] or 10) * (reward.Amount or 1)
			fit(face, "gold_pile", 30, 14, w - 60, h - 80, z)
			text(face, thousands(gold), w / 2, h - 60, 40, { Align = 0.5, Color = GOLD_TEXT }, z + 6)
		end
	else
		local piece = if reward.Kind == "Gems" then "gem_pile" else "gold_pile"
		fit(face, piece, 30, 14, w - 60, h - 80, z)
		local color = if reward.Kind == "Gems" then EPIC_TEXT else GOLD_TEXT
		text(face, thousands(reward.Amount or 0), w / 2, h - 60, 40, { Align = 0.5, Color = color }, z + 6)
	end
end

local function passCounts(data: Progression.ProfileData): number
	local reached = Shop.passTier(data.PassXp)
	local count = 0
	for tier = 1, reached do
		if not data.PassFree[tostring(tier)] then
			count += 1
		end
		if data.PassPremium and not data.PassPaid[tostring(tier)] then
			count += 1
		end
	end
	return count
end

local function passHeader(data: Progression.ProfileData): Section
	return {
		h = 470,
		build = function(f)
			local now = ProfileClient.now()
			local season, endsAt = Shop.season(now)
			image(f, "panelBlue", 0, 0, CONTENT_W, 440, 1, 1.2)
			text(f, `Seizoen {season}: {Shop.seasonName(season)}`, 40, 30, 48, { Align = 0 }, 5)
			text(
				f,
				`Nog {ProfileClient.formatLeft(endsAt - now)}`,
				CONTENT_W - 40,
				40,
				34,
				{ Align = 1, Color = CREAM },
				5
			)
			local tier, into = Shop.passTier(data.PassXp)
			fit(f, "shieldBig", 30, 100, 150, 170, 3)
			text(f, tostring(tier), 105, 152, 60, { Align = 0.5, Ink = BLUE_INK }, 6)
			image(f, "barTrack", 200, 150, 700, 60, 2, 1.2)
			local frac = if tier >= Shop.Pass.Tiers then 1 else into / Shop.Pass.XpPerTier
			if frac > 0.04 then
				image(f, "barGreen", 205, 155, math.max(40, 690 * frac), 50, 3, 1.2)
			end
			local barLabel = if tier >= Shop.Pass.Tiers then "Max!" else `{into}/{Shop.Pass.XpPerTier} XP`
			text(f, barLabel, 550, 160, 34, { Align = 0.5 }, 6)
			text(f, "Win gevechten voor XP. Kronen geven extra!", 200, 226, 30, { Align = 0, Color = CREAM }, 5)

			if data.PassPremium then
				image(f, "pill", 40, 300, 400, 100, 2, 1)
				text(f, "Premium actief", 240, 324, 44, { Align = 0.5, Color = GOLD_TEXT, Ink = INK_GOLD }, 6)
			else
				local buy = pressable(f, "BuyPremium", 30, 280, 440, 140, function()
					buyRobux(Shop.PassProduct.Id)
				end)
				image(buy, "buttonBigGold", 0, 0, 440, 140, 3, 1.1)
				text(buy, "Premium", 220, 18, 50, { Align = 0.5, Ink = INK_GOLD }, 6)
				price(buy, "Robux", robuxPrice(Shop.PassProduct.Id), 220, 78, 40, 6)
			end
			local ready = passCounts(data)
			if ready > 0 then
				local all = pressable(f, "ClaimAll", 490, 280, 420, 140, function()
					ProfileClient.send("Shop", "PassAll")
				end)
				image(all, "buttonBigGreen", 0, 0, 420, 140, 3, 1.1)
				text(all, `Pak alles ({ready})`, 210, 40, 50, { Align = 0.5, Ink = INK_GREEN }, 6)
			end
		end,
	}
end

local function passRows(data: Progression.ProfileData): Section
	local rowH = 250
	return {
		h = 80 + Shop.Pass.Tiers * rowH,
		build = function(f)
			text(f, "Gratis", 200, 10, 44, { Align = 0.5 }, 5)
			text(f, "Premium", 740, 10, 44, { Align = 0.5, Color = GOLD_TEXT, Ink = INK_GOLD }, 5)
			local reached = Shop.passTier(data.PassXp)
			for tier = 1, Shop.Pass.Tiers do
				local y = 80 + (tier - 1) * rowH
				local unlocked = tier <= reached
				-- Middenstreep met het nummer van de trede.
				fit(f, "shieldBig", 410, y + 50, 120, 136, 3)
				text(f, tostring(tier), 470, y + 92, 46, { Align = 0.5, Ink = BLUE_INK }, 6)
				for track = 1, 2 do
					local free = track == 1
					local claimed = if free then data.PassFree[tostring(tier)] else data.PassPaid[tostring(tier)]
					local canClaim = unlocked and not claimed and (free or data.PassPremium)
					local tw, th = 380, 230
					local x = if free then 10 else 550
					local face = pressable(f, `Tier{tier}{track}`, x, y, tw, th, function()
						if canClaim then
							ProfileClient.send("Shop", "Pass", tier, if free then "free" else "premium")
						elseif claimed then
							toast("Al gepakt")
						elseif not free and not data.PassPremium then
							buyRobux(Shop.PassProduct.Id)
						else
							toast(`Nog {(tier * Shop.Pass.XpPerTier) - data.PassXp} XP nodig`)
						end
					end)
					local piece = if claimed
						then "panelDark"
						elseif canClaim then "panelGold"
						elseif free then "panelBlue"
						else "panelEpic"
					image(face, piece, 0, 0, tw, th, 2, 1)
					passRewardArt(face, Shop.passReward(tier, not free), data, tw, th, 4)
					if claimed then
						fit(face, "check", tw - 90, 10, 80, 80, 14)
					elseif not free and not data.PassPremium then
						fit(face, "lock", tw - 80, 10, 64, 64, 14)
					elseif canClaim then
						image(face, "badge", tw - 70, -14, 64, 64, 14)
						text(face, "!", tw - 38, -6, 40, { Align = 0.5 }, 16)
					end
				end
			end
		end,
	}
end

local function passSections(data: Progression.ProfileData): { Section }
	return { passHeader(data), passRows(data) }
end

---------------------------------------------------------------------------
-- Opbouw van het venster
---------------------------------------------------------------------------

local function buildContent(data: Progression.ProfileData)
	local frame = root
	if not frame then
		return
	end
	local old = scroller
	local keep = if old then old.CanvasPosition else Vector2.zero
	if old then
		old:Destroy()
	end
	local sections: { Section } = if currentTab == "pass" then passSections(data) else shopSections(data)
	local total = 20
	for _, section in sections do
		total += section.h
	end
	total += 60

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Content"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 0
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ElasticBehavior = Enum.ElasticBehavior.Always
	scroll.ZIndex = 4
	Hud.place(scroll, frame, SCROLL_X, SCROLL_Y, CONTENT_W, SCROLL_H)
	scroll.CanvasSize = UDim2.fromScale(0, total / SCROLL_H)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	-- Kinderen rekenen in de maat van de hele inhoud.
	Hud.setDesign(scroll, CONTENT_W, total)
	scroller = scroll

	local y = 20
	for i, section in sections do
		local f = Hud.frame(scroll, "Section" .. i, 0, y, CONTENT_W, section.h)
		f.ZIndex = 4
		section.build(f)
		y += section.h
	end
	scroll.CanvasPosition = keep
end

local function stateKey(data: Progression.ProfileData): string
	local deals = {}
	for _, item in data.Deals.Items do
		table.insert(deals, `{item.Card}{item.Bought}`)
	end
	local previews = {}
	for kind, p in data.ChestPreviews do
		table.insert(previews, `{kind}{p.gold}`)
	end
	table.sort(previews)
	local function keys(t: { [string]: boolean }): string
		local list = {}
		for k in t do
			table.insert(list, k)
		end
		table.sort(list)
		return table.concat(list, ",")
	end
	return table.concat({
		currentTab,
		tostring(data.StarterBought),
		tostring(data.Deals.Day),
		table.concat(deals, ","),
		table.concat(previews, ","),
		tostring(data.PassXp),
		tostring(data.PassPremium),
		tostring(data.PassSeason),
		keys(data.PassFree),
		keys(data.PassPaid),
		tostring(info.Vip),
		tostring(info.Restricted),
		tostring(data.Trophies),
	}, "|")
end

local function render(force: boolean?)
	local data = ProfileClient.get()
	if not data or not root then
		return
	end
	local key = stateKey(data)
	if key == lastState and not force then
		return
	end
	lastState = key
	buildContent(data)
end

local tabFaces: { [string]: Frame } = {}

local function selectTab(tab: string)
	currentTab = tab
	for name, face in tabFaces do
		local bg = face:FindFirstChild("panelGold") or face:FindFirstChild("panelBlue")
		if bg and bg:IsA("ImageLabel") then
			Hud.apply(bg, if name == tab then "panelGold" else "panelBlue", 0.9)
		end
	end
	local frame = root
	if frame then
		local title = frame:FindFirstChild("TitleHolder")
		if title then
			title:Destroy()
		end
		local holder = Hud.frame(frame, "TitleHolder", 0, 0, W, 300)
		holder.ZIndex = 6
		text(
			holder,
			if tab == "pass" then Shop.Pass.Name else "Winkel",
			540,
			142,
			68,
			{ Align = 0.5, Ink = BLUE_INK },
			6
		)
	end
	local old = scroller
	if old then
		old.CanvasPosition = Vector2.zero
	end
	render(true)
	local s = scroller
	if s then
		s.CanvasPosition = Vector2.zero
	end
end

function ShopUI.close()
	closeModal()
	local r = root
	root = nil
	scroller = nil
	lastState = ""
	table.clear(tabFaces)
	if r then
		r:Destroy()
	end
	if layer then
		layer.Visible = false
	end
end

function ShopUI.isOpen(): boolean
	return root ~= nil
end

-- Opent de winkel (`tab` = "shop") of de Aura Pass ("pass").
function ShopUI.open(tab: string?)
	ShopUI.close()
	layer.Visible = true
	local r = Instance.new("Frame")
	r.Name = "Shop"
	r.BackgroundTransparency = 1
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.fromScale(0.5, 0.5)
	r.Size = UDim2.fromScale(1, 1)
	r.ZIndex = 2
	Hud.setDesign(r, W, H)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.9
	scale.Parent = r
	r.Parent = canvas
	tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	dim.BackgroundTransparency = 1
	tween(dim, 0.2, { BackgroundTransparency = 0.3 })
	root = r
	sound("UiOpen")

	hitArea(r, "Blocker", 40, 100, 1000, 1740, 0)
	image(r, "popupFrame", 40, 100, 1000, 1740, 1)
	image(r, "popupHead", 50, 108, 980, 136, 2)
	local close = pressable(r, "Close", 918, 74, 116, 116, ShopUI.close)
	image(close, "closeButton", 0, 0, 116, 116, 8)

	for i, name in { "shop", "pass" } do
		local face = pressable(r, "Tab" .. name, 90 + (i - 1) * 460, 270, 440, 110, function()
			if currentTab ~= name then
				sound("UiClick")
				selectTab(name)
			end
		end)
		image(face, "panelBlue", 0, 0, 440, 110, 3, 0.9)
		text(face, if name == "pass" then "Aura Pass" else "Winkel", 220, 28, 50, { Align = 0.5 }, 6)
		tabFaces[name] = face
	end
	selectTab(tab or "shop")
end

---------------------------------------------------------------------------
-- Van de server
---------------------------------------------------------------------------

function ShopUI.setInfo(newInfo: Shop.ShopInfo)
	if type(newInfo) ~= "table" then
		return
	end
	info = newInfo
	if root then
		render()
	end
end

function ShopUI.getInfo(): Shop.ShopInfo
	return info
end

function ShopUI.result(r: Shop.ShopResult)
	if type(r) ~= "table" then
		return
	end
	showResult(r)
end

-- Voor de zijknoppen op het homescherm: ligt er een gratis deal klaar, en hoeveel pas-beloningen?
function ShopUI.badges(data: Progression.ProfileData): (boolean, number)
	local free = false
	for _, item in data.Deals.Items do
		if item.Price == 0 and not item.Bought then
			free = true
		end
	end
	return free, passCounts(data)
end

---------------------------------------------------------------------------
-- Opbouw
---------------------------------------------------------------------------

-- `column` = de 9:16-kolom van de lobby. Het venster ligt boven alles in de lobby.
function ShopUI.build(column: Frame, toastFn: (string) -> ())
	columnFrame = column
	toast = toastFn
	local l = Instance.new("Frame")
	l.Name = "ShopLayer"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.ZIndex = 45
	l.Visible = false
	l.Parent = column
	layer = l

	local d = Instance.new("TextButton")
	d.Name = "Dim"
	d.Text = ""
	d.AutoButtonColor = false
	d.BorderSizePixel = 0
	d.BackgroundColor3 = Color3.fromRGB(6, 10, 40)
	d.BackgroundTransparency = 0.3
	d.Size = UDim2.fromScale(1, 1)
	d.ZIndex = 1
	d:SetAttribute("ClickSound", "None")
	d.Parent = l
	d.Activated:Connect(ShopUI.close)
	dim = d

	local c = Instance.new("Frame")
	c.Name = "Canvas"
	c.BackgroundTransparency = 1
	c.AnchorPoint = Vector2.new(0, 0.5)
	c.Position = UDim2.fromScale(0, 0.5)
	c.Size = UDim2.fromScale(1, 1)
	c.ZIndex = 2
	Hud.setDesign(c, W, H)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / H
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = c
	c.Parent = l
	canvas = c

	ProfileClient.Changed:Connect(function()
		if root then
			render()
		end
	end)
end

-- Elke paar tellen (aftellers in de koppen).
local refreshClock = 0
function ShopUI.step(dt: number)
	refreshClock += dt
	if refreshClock >= 30 and root then
		refreshClock = 0
		render(true)
	end
end

return ShopUI
