--!strict
-- Kist openen (v3-stijl, zelfde plaatjes als het homescherm): de 3D-kist valt in beeld en stuitert,
-- bij de eerste tik schudt hij steeds harder, een witte flits en hij gaat open. Elke tik vliegt het
-- volgende uit de kist (goud, gems, dan kaarten van gewoon naar legendarisch). Zeldzame kaarten krijgen
-- een eigen moment: even stil, donkerder scherm, stralen in hun kleur. Aan het eind een overzicht.
-- Maten in mockup-pixels (1080x1920), zoals Hud.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local Progression = require(ReplicatedStorage.Shared.Progression)
local CharacterModels = require(script.Parent.CharacterModels)
local HomeScreen = require(script.Parent.HomeScreen)
local Hud = require(script.Parent.Hud)
local LobbyArt = require(script.Parent.LobbyArt)
local ProfileClient = require(script.Parent.ProfileClient)
local Theme = require(script.Parent.Theme)

local ChestReveal = {}

local W, H = 1080, 1920
local CARD_W, CARD_H = 187, 238
local RARITY_ORDER = { Common = 1, Rare = 2, Epic = 3, Legendary = 4 }
local CREAM = Hud.Cream
local INK_GOLD = Color3.fromRGB(58, 26, 4)

local active = false
local queue: { () -> () } = {}

local function tween(
	object: Instance,
	time: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
): Tween
	local t = TweenService:Create(
		object,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

-- Groep die vanuit het midden kan ploffen; kinderen in eigen mockup-maten.
-- `z` = laag van de hele groep tussen de andere dingen op het scherm (Sibling-ZIndex: zonder dit
-- ligt de groep op laag 1, achter de gloed en de stralen).
local function group(parent: Instance, name: string, x: number, y: number, w: number, h: number, z: number?): Frame
	local holder = Hud.frame(parent, name, x, y, w, h)
	holder.ZIndex = z or 1
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundTransparency = 1
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1, 1)
	Hud.setDesign(face, w, h)
	face.Parent = holder
	return face
end

local function popIn(face: GuiObject, time: number?)
	face.Size = UDim2.fromScale(0.1, 0.1)
	tween(face, time or 0.35, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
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
	t.Frame.ZIndex = z or 6
	return t
end

-- Kaart in dezelfde stijl als in het gevecht: 3D-poppetje over de hele kaart, dunne donkere rand,
-- streepje in zeldzaamheidskleur. In kaartmaten 187x238.
local function card(parent: Instance, cardId: string, x: number, y: number, w: number, z: number): Frame
	local h = w * CARD_H / CARD_W
	local root = Hud.frame(parent, "Card", x, y, w, h)
	root.ZIndex = z
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = z
	Hud.setDesign(holder, CARD_W, CARD_H)
	holder.Parent = root
	local data = Cards.get(cardId)
	local color = if data then data.Color else Color3.new(0.6, 0.6, 0.7)
	local backdrop = Hud.frame(holder, "Backdrop", 3, 3, CARD_W - 6, CARD_H - 6)
	backdrop.BackgroundTransparency = 0
	backdrop.BackgroundColor3 = Color3.new(1, 1, 1)
	backdrop.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.05, 0)
	corner.Parent = backdrop
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(LobbyArt.tint(color, 0.35), LobbyArt.shade(color, 0.25))
	g.Parent = backdrop
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Portrait"
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = z + 1
	Hud.place(viewport, holder, 3, 3, CARD_W - 6, CARD_H - 6)
	CharacterModels.showInViewport(viewport, cardId)
	local vignette = Hud.image(holder, "cardVignette", 6, 6, CARD_W - 12, CARD_H - 12)
	vignette.ZIndex = z + 2
	local frame = Hud.image(holder, Hud.cardFrame(data and data.Rarity), 0, 0, CARD_W, CARD_H, w / CARD_W)
	frame.ZIndex = z + 3
	local strip = Hud.frame(holder, "Rarity", 12, 7, CARD_W - 24, 5)
	strip.BackgroundTransparency = 0
	strip.BackgroundColor3 = LobbyArt.RarityColors[data and data.Rarity or "Common"] or Color3.new(1, 1, 1)
	strip.ZIndex = z + 4
	local stripCorner = Instance.new("UICorner")
	stripCorner.CornerRadius = UDim.new(0.5, 0)
	stripCorner.Parent = strip
	return root
end

-- Toont het openen van een kist over de hele kolom (`parent`). `onDone` als je hem wegtikt.
-- Maar één kist-onthulling tegelijk; komen er meer binnen, dan wachten ze op hun beurt.
function ChestReveal.play(parent: Frame, reward: BattleTypes.ChestReward, onDone: (() -> ())?)
	if active then
		table.insert(queue, function()
			ChestReveal.play(parent, reward, onDone)
		end)
		return
	end
	active = true
	local kind = Progression.Chests[reward.chest] or Progression.Chests.Snack
	local chestPiece = HomeScreen.ChestArt[reward.chest] or "chest_snack"

	local root = Instance.new("Frame")
	root.Name = "ChestReveal"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = 80
	root.Parent = parent

	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.BorderSizePixel = 0
	backdrop.BackgroundColor3 = Theme.Backdrop
	backdrop.BackgroundTransparency = 1
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.ZIndex = 80
	backdrop.Active = true
	backdrop.Parent = root
	tween(backdrop, 0.3, { BackgroundTransparency = 0.12 })

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.BorderSizePixel = 0
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 120
	flash.Parent = root

	local page = Instance.new("Frame")
	page.Name = "Page"
	page.BackgroundTransparency = 1
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromScale(1, 1)
	page.ZIndex = 81
	Hud.setDesign(page, W, H)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / H
	aspect.Parent = page
	page.Parent = root

	-- Stralen en gloed in de kleur van de kist (later: van de kaart).
	local glow = Hud.image(page, "glow", 90, 420, 900, 900)
	glow.ImageColor3 = kind.Color
	glow.ImageTransparency = 0.35
	glow.ZIndex = 81
	local rays = Hud.image(page, "rays", 90, 420, 900, 900)
	rays.ImageColor3 = kind.Color
	rays.ImageTransparency = 0.3
	rays.ZIndex = 82
	-- Manga-snelheidslijnen: flitsen op bij een zeldzame (of betere) kaart (anime-atlas).
	local lines: ImageLabel? = nil
	if Hud.hasAnime() then
		local l = Hud.image(page, "speedLines", -260, 250, 1600, 1600)
		l.ImageTransparency = 1
		l.ZIndex = 81
		lines = l
	end

	-- Titel op een gouden lint.
	local ribbon = group(page, "Title", 150, 190, 780, 190, 90)
	Hud.image(ribbon, "ribbonGold", 0, 0, 780, 190, 1.58).ZIndex = 90
	local title = text(ribbon, reward.title or kind.Name, 390, 30, 70, { Align = 0.5, Ink = INK_GOLD }, 92)
	popIn(ribbon)

	-- De kist zelf.
	local chestBox = Hud.frame(page, "ChestBox", 290, 660, 500, 440)
	chestBox.ZIndex = 85
	local chest = Hud.imageFit(chestBox, chestPiece, 0, 0, 500, 440)
	chest.ZIndex = 85
	local full = chest.Size
	-- Valt van boven in beeld en stuitert.
	chestBox.Position = UDim2.fromScale(290 / W, -0.3)
	tween(chestBox, 0.55, { Position = UDim2.fromScale(290 / W, 660 / H) }, Enum.EasingStyle.Bounce)

	-- Teller: hoeveel er nog in zit.
	local counter = group(page, "Counter", 700, 610, 120, 120, 93)
	Hud.image(counter, "badge", 0, 0, 120, 120).ZIndex = 93
	local counterText = text(counter, "", 60, 30, 60, { Align = 0.5 }, 95)

	local hint = text(page, "Tik om te openen!", 540, 1250, 44, { Align = 0.5, Color = CREAM }, 92)

	-- Wat er allemaal uit komt, in volgorde.
	type Item = { Kind: string, Id: string?, Count: number }
	local items: { Item } = {}
	if reward.gold > 0 then
		table.insert(items, { Kind = "gold", Count = reward.gold })
	end
	if reward.gems > 0 then
		table.insert(items, { Kind = "gems", Count = reward.gems })
	end
	local stacks = table.clone(reward.cards)
	table.sort(stacks, function(a, b)
		local ca, cb = Cards.get(a.id), Cards.get(b.id)
		local ra = if ca then RARITY_ORDER[ca.Rarity] or 1 else 1
		local rb = if cb then RARITY_ORDER[cb.Rarity] or 1 else 1
		if ra ~= rb then
			return ra < rb
		end
		return a.count > b.count
	end)
	for _, stack in stacks do
		table.insert(items, { Kind = "card", Id = stack.id, Count = stack.count })
	end

	local shown: Instance? = nil
	local index = 0
	local opened = false
	local busy = false
	local finished = false
	local shakeUntil = 0
	local shakeStart = 0

	local function setCounter()
		local left = #items - index
		counter.Visible = left > 0
		counterText:set(tostring(left))
	end
	setCounter()

	local spin = RunService.RenderStepped:Connect(function(dt: number)
		rays.Rotation = (rays.Rotation + dt * 14) % 360
		local t = os.clock()
		if lines and lines.ImageTransparency < 1 then
			lines.Rotation = if math.floor(t * 12) % 2 == 0 then -3 else 3
		end
		if t < shakeUntil then
			-- Schudden dat steeds harder gaat.
			local p = (t - shakeStart) / math.max(0.01, shakeUntil - shakeStart)
			chest.Rotation = math.sin(t * (30 + 50 * p)) * (3 + 10 * p)
		elseif not opened then
			-- Dichte kist: af en toe een wiebel, en de hint ademt.
			local u = t % 1.6
			chest.Rotation = if u < 0.4 then math.sin(u * 40) * 5 * (1 - u / 0.4) else 0
			hint:setTransparency(0.15 + math.abs(math.sin(t * 3)) * 0.35)
		else
			chest.Rotation = 0
		end
	end)

	local function clearShown()
		local old = shown
		if old then
			old:Destroy()
		end
		shown = nil
	end

	local function showItem(item: Item)
		clearShown()
		local holder = group(page, "Item", 140, 380, 800, 820, 88)
		holder.ZIndex = 88
		shown = holder.Parent
		if item.Kind == "gold" or item.Kind == "gems" then
			local icon = Hud.imageFit(holder, if item.Kind == "gold" then "coin" else "gem", 250, 60, 300, 300)
			icon.ZIndex = 88
			text(holder, `x{item.Count}`, 400, 400, 90, { Align = 0.5, Color = Color3.fromRGB(255, 230, 128) }, 90)
			text(
				holder,
				if item.Kind == "gold" then "Goud" else "Gems",
				400,
				520,
				44,
				{ Align = 0.5, Color = CREAM },
				90
			)
			rays.ImageColor3 = Color3.fromRGB(255, 220, 110)
			glow.ImageColor3 = rays.ImageColor3
		else
			local id = item.Id or ""
			local data = Cards.get(id)
			local rarity = if data then data.Rarity else "Common"
			local color = LobbyArt.RarityColors[rarity] or Color3.new(1, 1, 1)
			card(holder, id, 250, 0, 300, 88)
			text(holder, `x{item.Count}`, 580, 200, 84, { Color = Color3.fromRGB(255, 230, 128) }, 95)
			local profile = ProfileClient.get()
			if profile and profile.NewCards[id] then
				text(holder, "Nieuw!", 400, -60, 44, { Align = 0.5, Color = Color3.fromRGB(170, 255, 140) }, 95)
			end
			text(holder, if data then data.Name else id, 400, 420, 60, { Align = 0.5 }, 95)
			text(holder, LobbyArt.RarityNames[rarity] or rarity, 400, 500, 40, { Align = 0.5, Color = color }, 95)
			rays.ImageColor3 = color
			glow.ImageColor3 = color
		end
		popIn(holder, 0.35)
	end

	local function showSummary()
		clearShown()
		chestBox.Visible = false
		counter.Visible = false
		hint:set("Tik om verder te gaan")
		hint:setVisible(true)
		title:set("Je kreeg")
		rays.ImageColor3 = kind.Color
		glow.ImageColor3 = kind.Color
		local holder = Hud.frame(page, "Summary", 60, 440, 960, 760)
		holder.ZIndex = 88
		shown = holder
		local perRow = 4
		local cellW, cellH = 220, 300
		for i, item in items do
			local row, col = (i - 1) // perRow, (i - 1) % perRow
			local inRow = math.min(perRow, #items - row * perRow)
			local x0 = (960 - inRow * cellW) / 2
			local cell = group(holder, "Cell", x0 + col * cellW, row * (cellH + 20), cellW, cellH)
			cell.ZIndex = 88
			if item.Kind == "card" then
				card(cell, item.Id or "", 30, 0, 160, 88)
			else
				Hud.imageFit(cell, if item.Kind == "gold" then "coin" else "gem", 40, 20, 140, 140).ZIndex = 88
			end
			text(cell, `x{item.Count}`, 110, 214, 44, { Align = 0.5 }, 95)
			cell.Visible = false
			task.delay(i * 0.06, function()
				cell.Visible = true
				popIn(cell, 0.3)
			end)
		end
		finished = true
	end

	root.Destroying:Connect(function()
		spin:Disconnect()
		active = false
		local nextReveal = table.remove(queue, 1)
		if nextReveal then
			task.defer(nextReveal)
		end
	end)

	local function close()
		root:Destroy()
		if onDone then
			onDone()
		end
	end

	-- Kist opent: schudden (versnellend), witte flits, kist zakt naar onderen.
	local function open(thenDo: () -> ())
		busy = true
		hint:setVisible(false)
		shakeStart = os.clock()
		shakeUntil = shakeStart + 0.7
		task.delay(0.7, function()
			opened = true
			flash.BackgroundTransparency = 0.1
			tween(flash, 0.35, { BackgroundTransparency = 1 })
			tween(
				chestBox,
				0.3,
				{ Position = UDim2.fromScale(390 / W, 1300 / H), Size = UDim2.fromScale(300 / W, 264 / H) },
				Enum.EasingStyle.Back
			)
			chest.Size = full
			thenDo()
		end)
	end

	local function next()
		index += 1
		if index > #items then
			showSummary()
			busy = false
			return
		end
		local item = items[index]
		local data = if item.Kind == "card" then Cards.get(item.Id or "") else nil
		local rarity = if data then data.Rarity else "Common"
		local rare = (RARITY_ORDER[rarity] or 1) >= 2
		-- De kist spuugt het volgende uit.
		chest.Size = UDim2.new(full.X.Scale * 1.12, 0, full.Y.Scale * 0.9, 0)
		tween(chest, 0.25, { Size = full }, Enum.EasingStyle.Back)
		if rare then
			-- Zeldzaam of beter: even stil en donkerder, dan een flits in de kleur.
			local color = LobbyArt.RarityColors[rarity] or Color3.new(1, 1, 1)
			tween(backdrop, 0.2, { BackgroundTransparency = 0.02 })
			rays.ImageColor3 = color
			glow.ImageColor3 = color
			task.delay(0.35, function()
				if lines then
					lines.ImageColor3 = color:Lerp(Color3.new(1, 1, 1), 0.5)
					lines.ImageTransparency = 0.25
					tween(lines, 1.4, { ImageTransparency = 0.8 })
				end
				flash.BackgroundColor3 = color
				flash.BackgroundTransparency = 0.2
				tween(flash, 0.4, { BackgroundTransparency = 1 })
				tween(backdrop, 0.4, { BackgroundTransparency = 0.12 })
				showItem(item)
				setCounter()
				busy = false
			end)
		else
			showItem(item)
			setCounter()
			busy = false
		end
	end

	local function advance()
		if busy then
			return
		end
		if finished then
			close()
			return
		end
		if not opened then
			open(next)
			return
		end
		busy = true
		next()
	end

	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.Text = ""
	tap.BackgroundTransparency = 1
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 130
	tap.Parent = root
	tap.Activated:Connect(advance)
end

return ChestReveal
