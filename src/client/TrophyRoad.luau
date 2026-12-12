--!strict
-- De trofeeënweg: een verticaal pad van onder (0 trofeeën) naar boven, met een beloning bij elke
-- mijlpaal en een grote arena-poort bij 300/600/1000/1400/1800. De gouden balk laat je hoogste
-- trofeeën ooit zien (daarmee pak je beloningen); het "Jij"-bordje staat op je huidige stand.
-- Zelfde v3-stijl en maten als RewardsUI (mockup-pixels, 1080 breed). De server beslist alles:
-- deze module laat zien wat er in het profiel staat en stuurt ("Road", index) als je op Pak! tikt.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Audio = require(script.Parent.Audio)
local ChestReveal = require(script.Parent.ChestReveal)
local HomeScreen = require(script.Parent.HomeScreen)
local Hud = require(script.Parent.Hud)
local LobbyArt = require(script.Parent.LobbyArt)
local ProfileClient = require(script.Parent.ProfileClient)

local TrophyRoad = {}

local W, H = 1080, 1920
local VIEW_Y = 300 -- bovenkant van het scrollgebied (eronder zit de weg)
local VIEW_H = H - VIEW_Y

local TRACK_X = 180 -- midden van de weg
local TRACK_W = 60
local STEP = 250 -- ruimte per gewone mijlpaal
local GATE_SPACE = 400 -- extra ruimte voor een arena-poort
local GATE_LIFT = 280 -- midden van de poort boven de mijlpaal van die arena
local BOTTOM_PAD = 230
local TOP_PAD = 260

local CARD_X, CARD_W, CARD_H = 290, 760, 206

local CREAM = Color3.fromRGB(255, 246, 216)
local SOFT = Color3.fromRGB(201, 216, 255)
local INK_GOLD = Color3.fromRGB(58, 26, 4)
local INK_GREEN = Color3.fromRGB(18, 61, 16)
local GREEN_TEXT = Color3.fromRGB(170, 255, 140)
local GOLD_TEXT = Color3.fromRGB(255, 209, 102)

local CONFETTI = {
	Color3.fromRGB(255, 214, 64),
	Color3.fromRGB(255, 92, 120),
	Color3.fromRGB(90, 200, 255),
	Color3.fromRGB(140, 240, 110),
	Color3.fromRGB(200, 120, 255),
	Color3.fromRGB(255, 255, 255),
}

-- Bijvoeglijk naamwoord per zeldzaamheid ("3 zeldzame kaarten").
local RARITY_WORD: { [string]: string } = {
	Common = "gewone",
	Rare = "zeldzame",
	Epic = "epische",
	Legendary = "legendarische",
}

type NodeView = {
	Index: number,
	Trophies: number,
	Holder: Frame, -- vak in de inhoud (voor positie op het scherm)
	Face: Frame,
	Panel: ImageLabel,
	Rays: ImageLabel,
	Marker: ImageLabel,
	MarkerText: Hud.Text,
	Title: Hud.Text,
	Sub: Hud.Text,
	Button: Frame,
	Check: ImageLabel,
	Lock: ImageLabel,
	Icon: ImageLabel,
	State: string,
}

type GateView = {
	Arena: number,
	Panel: ImageLabel,
	Lock: ImageLabel,
	Label: Hud.Text,
	Reached: boolean?,
}

type Screen = {
	Root: Frame,
	Page: Frame,
	Scroll: ScrollingFrame,
	Content: Frame,
	ContentH: number,
	Nodes: { NodeView },
	Gates: { GateView },
	Offsets: { number }, -- afstand vanaf de onderkant per mijlpaal (0 = start)
	Fill: ImageLabel,
	You: Frame,
	YouText: Hud.Text,
	Best: Hud.Text,
	Waiting: boolean,
	Key: string,
	Conn: RBXScriptConnection?,
}

local column: Frame
local current: Screen? = nil

local function tween(object: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local t =
		TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local function sound(name: string)
	pcall(Audio.play, name)
end

local function image(parent: Instance, piece: string, x: number, y: number, w: number, h: number, detail: number?)
	return Hud.image(parent, piece, x, y, w, h, detail)
end

local function text(parent: Instance, value: string, x: number, y: number, size: number, opts: Hud.TextOptions?)
	return Hud.text(parent, value, x, y, size, opts)
end

-- Groep die vanuit het midden kan ploffen; de inhoud gebruikt eigen maten (w x h).
local function group(parent: Instance, name: string, x: number, y: number, w: number, h: number): Frame
	local holder = Hud.frame(parent, name, x, y, w, h)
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

local function pop(face: GuiObject, from: number?, time: number?)
	face.Size = UDim2.fromScale(from or 0.3, from or 0.3)
	tween(face, time or 0.35, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
end

-- Onzichtbare knop over een groep: deukt in bij aanraken en veert terug.
local function makePressable(face: Frame, onClick: () -> ())
	local button = Instance.new("TextButton")
	button.Name = "Hit"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 20
	button.Parent = face.Parent
	local pressed = false
	local function release()
		if pressed then
			pressed = false
			tween(face, 0.2, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
		end
	end
	button.MouseButton1Down:Connect(function()
		pressed = true
		tween(face, 0.06, { Size = UDim2.fromScale(0.94, 0.94) })
	end)
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	button.Activated:Connect(function()
		release()
		onClick()
	end)
end

-- Plaatje, titel en uitleg van een beloning.
local function rewardInfo(reward: Progression.Reward): (string, string, string, Color3?)
	if reward.Kind == "Gold" then
		local amount = Progression.rewardAmount(reward, 1)
		return "gold_pile", `{amount} goud`, "Voor kaart-upgrades", nil
	elseif reward.Kind == "Gems" then
		return "gem_pile", `{reward.Amount or 0} gems`, "Om kisten sneller te openen", nil
	elseif reward.Kind == "Cards" then
		local rarity = reward.Rarity or "Common"
		local n = reward.Amount or 1
		local word = RARITY_WORD[rarity] or "gewone"
		return "nav_cards",
			`{n} {word} {if n == 1 then "kaart" else "kaarten"}`,
			"Uit jouw arena's",
			LobbyArt.RarityColors[rarity]
	end
	local chest = Progression.Chests[reward.Chest or "Snack"] or Progression.Chests.Snack
	return HomeScreen.ChestArt[chest.Id] or "chest_snack", chest.Name, "Gaat meteen open", nil
end

---------------------------------------------------------------------------
-- Opbouw
---------------------------------------------------------------------------

-- Afstand vanaf de onderkant van de weg voor elke mijlpaal (index 0 = start bij 0 trofeeën).
local function computeOffsets(): ({ number }, number)
	local offsets: { number } = {}
	local y = 0
	for i, milestone in Progression.TrophyRoad do
		y += STEP
		offsets[i] = y
		if milestone.Arena then
			y += GATE_SPACE
		end
	end
	return offsets, y
end

-- Hoe hoog (vanaf de start) een trofeeënstand op de weg staat.
local function offsetFor(screen: Screen, trophies: number): number
	local prevT, prevO = 0, 0
	for i, milestone in Progression.TrophyRoad do
		local o = screen.Offsets[i]
		if trophies < milestone.Trophies then
			local span = milestone.Trophies - prevT
			return prevO + (o - prevO) * math.clamp((trophies - prevT) / math.max(1, span), 0, 1)
		end
		prevT = milestone.Trophies
		-- Na een arena-poort gaat de balk meteen door tot boven de poort (je bent in de nieuwe arena).
		prevO = if milestone.Arena then o + GATE_LIFT + 200 else o
	end
	return prevO + 120
end

local function yOf(screen: Screen, offset: number): number
	return screen.ContentH - BOTTOM_PAD - offset
end

local function buildGate(screen: Screen, arenaIndex: number, centerY: number)
	local arena = Progression.Arenas[arenaIndex]
	if not arena then
		return
	end
	local content = screen.Content
	local x, w, h = 40, 1000, 250
	local top = centerY - h / 2
	local panel = image(content, "panelSteel", x, top, w, h, 1.4)
	panel.ImageColor3 = arena.Color
	panel.ZIndex = 4
	local ribbon = image(content, "ribbonGold", x + 170, top - 58, w - 340, 120, 1.1)
	ribbon.ZIndex = 6
	local label = text(content, `Arena {arena.Index}`, x + w / 2, top - 38, 46, { Align = 0.5, Ink = INK_GOLD })
	label.Frame.ZIndex = 7
	local name = text(content, arena.Name, x + w / 2, top + 84, 66, { Align = 0.5 })
	name.Frame.ZIndex = 7
	local cards = #Progression.cardsOfArena(arena.Index)
	local fan = Hud.imageFit(content, "nav_cards", x + 250, top + 166, 80, 64)
	fan.ZIndex = 7
	local sub = text(
		content,
		if cards > 0 then `{cards} nieuwe kaarten - {arena.Trophies}` else `Vanaf {arena.Trophies}`,
		x + 340,
		top + 176,
		36,
		{ Align = 0, Color = CREAM }
	)
	sub.Frame.ZIndex = 7
	local trophy = Hud.imageFit(content, "trophy", x + 340 + sub.Width + 8, top + 166, 56, 54)
	trophy.ZIndex = 7
	local lock = image(content, "lock", x + w - 110, top + 20, 80, 80)
	lock.ZIndex = 8
	table.insert(screen.Gates, { Arena = arenaIndex, Panel = panel, Lock = lock, Label = name })
end

local function buildNode(screen: Screen, index: number)
	local milestone = Progression.TrophyRoad[index]
	local centerY = yOf(screen, screen.Offsets[index])
	local content = screen.Content
	local art, title, sub, subColor = rewardInfo(milestone.Reward)

	-- Bordje op de weg met het aantal trofeeën.
	local marker = image(content, "panelSteel", TRACK_X - 74, centerY - 44, 148, 88, 0.9)
	marker.ZIndex = 6
	local markerText = text(content, tostring(milestone.Trophies), TRACK_X, centerY - 20, 40, { Align = 0.5 })
	markerText.Frame.ZIndex = 7

	-- De beloning.
	local face = group(content, "Node" .. index, CARD_X, centerY - CARD_H / 2, CARD_W, CARD_H)
	local holder = face.Parent :: Frame
	holder.ZIndex = 5
	local rays = image(face, "rays", -60, CARD_H / 2 - 180, 360, 360)
	rays.Name = "Rays"
	rays.ImageColor3 = Color3.fromRGB(255, 243, 160)
	rays.ImageTransparency = 0.2
	rays.ZIndex = 1
	local panel = image(face, "panelBlue", 0, 0, CARD_W, CARD_H, 1)
	panel.ZIndex = 2
	local icon = Hud.imageFit(face, art, 18, 14, 210, CARD_H - 28)
	icon.ZIndex = 3
	-- Titel past altijd in de breedte (lange namen worden iets kleiner).
	local maxW = CARD_W - 244 - 28
	local titleText = text(face, title, 244, 34, 44, { Align = 0 })
	if titleText.Width > maxW then
		local k = maxW / titleText.Width
		titleText.Frame:Destroy()
		titleText = text(face, title, 244, 34 + 22 * (1 - k), 44 * k, { Align = 0 })
	end
	titleText.Frame.ZIndex = 4
	local subText = text(face, sub, 244, 96, 30, { Align = 0, Color = subColor or SOFT })
	subText.Frame.ZIndex = 4

	if milestone.Arena then
		local tag = image(face, "ribbonGreen", 230, -40, 330, 70, 0.6)
		tag.ZIndex = 5
		local tagText = text(face, "Arena-beloning", 395, -30, 30, { Align = 0.5, Ink = INK_GREEN })
		tagText.Frame.ZIndex = 6
	end

	-- Rechtsonder: Pak!-knop, vinkje of slot.
	local button = group(face, "Claim", CARD_W - 226, CARD_H - 104, 200, 92)
	local buttonHolder = button.Parent :: Frame
	buttonHolder.ZIndex = 6
	image(button, "buttonBigGreen", 0, 0, 200, 92, 0.6).ZIndex = 1
	local pak = text(button, "Pak!", 100, 18, 48, { Align = 0.5, Ink = INK_GREEN })
	pak.Frame.ZIndex = 2
	local check = image(face, "check", CARD_W - 128, CARD_H - 112, 96, 96)
	check.ZIndex = 6
	local lock = image(face, "lock", CARD_W - 112, CARD_H - 100, 72, 72)
	lock.ZIndex = 6

	local view: NodeView = {
		Index = index,
		Trophies = milestone.Trophies,
		Holder = holder,
		Face = face,
		Panel = panel,
		Rays = rays,
		Marker = marker,
		MarkerText = markerText,
		Title = titleText,
		Sub = subText,
		Button = button,
		Check = check,
		Lock = lock,
		Icon = icon,
		State = "",
	}
	makePressable(button, function()
		if view.State ~= "ready" or screen.Waiting then
			return
		end
		screen.Waiting = true
		sound("UiClick")
		ProfileClient.send("Road", index)
		task.delay(2, function()
			screen.Waiting = false
		end)
	end)
	screen.Nodes[index] = view
end

-- Zet een mijlpaal in de juiste stand: "done" (gepakt), "ready" (pak!), "next" (eerstvolgende) of "locked".
local function setNodeState(view: NodeView, state: string, best: number)
	if view.State == state and state ~= "locked" and state ~= "next" then
		return
	end
	view.State = state
	view.Rays.Visible = state == "ready"
	(view.Button.Parent :: Frame).Visible = state == "ready"
	view.Check.Visible = state == "done"
	view.Lock.Visible = state == "locked" or state == "next"
	Hud.apply(
		view.Panel,
		if state == "ready"
			then "panelGold"
			elseif state == "done" then "panelDark"
			elseif state == "next" then "panelBlue"
			else "panelSteel",
		1
	)
	Hud.apply(view.Marker, if best >= view.Trophies then "panelGold" else "panelSteel", 0.9)
	view.MarkerText:setColor(Hud.TextColor, if best >= view.Trophies then INK_GOLD else Hud.Inks.Default)
	if state == "done" then
		view.Icon.ImageTransparency = 0.5
		view.Icon.ImageColor3 = Color3.fromRGB(150, 150, 170)
		view.Title:setColor(Color3.fromRGB(190, 195, 215))
		view.Sub:set("Gepakt!")
		view.Sub:setColor(GREEN_TEXT, INK_GREEN)
	else
		view.Icon.ImageTransparency = 0
		view.Icon.ImageColor3 = Color3.new(1, 1, 1)
		if state == "ready" then
			view.Title:setColor(Color3.new(1, 1, 1), INK_GOLD)
		else
			view.Title:setColor(Hud.TextColor)
		end
		if state == "locked" or state == "next" then
			view.Sub:set(`Nog {view.Trophies - best} trofeeën`)
			view.Sub:setColor(SOFT)
		else
			local _, _, sub, subColor = rewardInfo(Progression.TrophyRoad[view.Index].Reward)
			view.Sub:set(sub)
			view.Sub:setColor(subColor or SOFT)
		end
	end
end

local function setFill(screen: Screen, best: number)
	local top = offsetFor(screen, best)
	local trackTop = yOf(screen, top)
	local trackBottom = yOf(screen, 0)
	local h = math.max(TRACK_W - 8, trackBottom - trackTop)
	Hud.place(screen.Fill, screen.Content, TRACK_X - TRACK_W / 2 + 5, trackBottom - h, TRACK_W - 10, h)
end

-- Alles opnieuw tonen vanuit het profiel (alleen wat veranderde).
local function render(screen: Screen)
	local data = ProfileClient.get()
	if not data then
		return
	end
	local claimed = data.RoadClaimed or {}
	local best = data.BestTrophies
	local key = `{best}/{data.Trophies}`
	for i in Progression.TrophyRoad do
		if claimed[Progression.roadKey(i)] then
			key ..= "," .. i
		end
	end
	if key == screen.Key then
		return
	end
	screen.Key = key

	local nextFound = false
	for i, view in screen.Nodes do
		local state
		if claimed[Progression.roadKey(i)] then
			state = "done"
		elseif best >= view.Trophies then
			state = "ready"
		elseif not nextFound then
			nextFound = true
			state = "next"
		else
			state = "locked"
		end
		setNodeState(view, state, best)
	end
	for _, gate in screen.Gates do
		local reached = data.ArenaReached >= gate.Arena or best >= Progression.Arenas[gate.Arena].Trophies
		if gate.Reached ~= reached then
			gate.Reached = reached
			gate.Lock.Visible = not reached
			gate.Panel.ImageColor3 = if reached
				then Progression.Arenas[gate.Arena].Color
				else Progression.Arenas[gate.Arena].Color:Lerp(Color3.fromRGB(70, 70, 90), 0.65)
		end
	end
	setFill(screen, best)
	screen.Best:set(`Record: {best}`)

	-- "Jij"-bordje op je huidige trofeeën.
	local youY = yOf(screen, offsetFor(screen, data.Trophies))
	local you = screen.You.Parent :: Frame
	Hud.place(you, screen.Content, TRACK_X - 120, youY - 40, 240, 80)
	screen.YouText:set(tostring(data.Trophies))
end

-- Scrollt zodat inhoud-y `y` in het midden van het beeld staat.
local function scrollTo(screen: Screen, y: number, animate: boolean?)
	local scroll = screen.Scroll
	local canvasH = scroll.AbsoluteCanvasSize.Y
	local viewH = scroll.AbsoluteWindowSize.Y
	if canvasH <= 0 then
		return
	end
	local target = math.clamp(y / screen.ContentH * canvasH - viewH / 2, 0, math.max(0, canvasH - viewH))
	if animate then
		tween(scroll, 0.6, { CanvasPosition = Vector2.new(0, target) }, Enum.EasingStyle.Quint)
	else
		scroll.CanvasPosition = Vector2.new(0, target)
	end
end

-- Waar je naartoe kijkt bij openen: de eerste beloning die klaarligt, anders je huidige stand.
local function focusY(screen: Screen): number
	for _, view in screen.Nodes do
		if view.State == "ready" then
			return yOf(screen, screen.Offsets[view.Index])
		end
	end
	local data = ProfileClient.get()
	return yOf(screen, offsetFor(screen, if data then data.Trophies else 0))
end

function TrophyRoad.close()
	local screen = current
	if not screen then
		return
	end
	current = nil
	if screen.Conn then
		screen.Conn:Disconnect()
	end
	local root = screen.Root
	tween(screen.Page, 0.18, { Position = UDim2.fromScale(0.5, 0.56) })
	for _, d in root:GetDescendants() do
		if d:IsA("ImageLabel") then
			tween(d, 0.18, { ImageTransparency = 1 })
		elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
			tween(d, 0.18, { BackgroundTransparency = 1 })
		end
	end
	task.delay(0.2, function()
		root:Destroy()
	end)
end

function TrophyRoad.open()
	local data = ProfileClient.get()
	if not data or not column then
		return
	end
	TrophyRoad.close()
	sound("UiOpen")

	local root = Instance.new("Frame")
	root.Name = "TrophyRoad"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = 75
	root.Parent = column

	-- Achtergrond: diep blauw naar paars, met zachte schuine strepen.
	local bg = Instance.new("TextButton")
	bg.Name = "Background"
	bg.Text = ""
	bg.AutoButtonColor = false
	bg.BorderSizePixel = 0
	bg.BackgroundColor3 = Color3.new(1, 1, 1)
	bg.Size = UDim2.fromScale(1, 1)
	bg.ZIndex = 75
	bg.ClipsDescendants = true
	bg.Parent = root
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(46, 30, 120), Color3.fromRGB(14, 26, 82))
	gradient.Rotation = 90
	gradient.Parent = bg
	for i = 0, 12 do
		local stripe = Instance.new("Frame")
		stripe.BorderSizePixel = 0
		stripe.BackgroundColor3 = Color3.new(1, 1, 1)
		stripe.BackgroundTransparency = 0.96
		stripe.AnchorPoint = Vector2.new(0.5, 0.5)
		stripe.Position = UDim2.fromScale(-0.3 + i * 0.16, 0.5)
		stripe.Size = UDim2.new(0.07, 0, 2, 0)
		stripe.Rotation = 30
		stripe.ZIndex = 75
		stripe.Parent = bg
	end

	local page = Instance.new("Frame")
	page.Name = "Page"
	page.BackgroundTransparency = 1
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromScale(1, 1)
	page.ZIndex = 76
	Hud.setDesign(page, W, H)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / H
	aspect.Parent = page
	page.Parent = root

	-- Scrollgebied met de weg.
	local offsets, roadLength = computeOffsets()
	local contentH = BOTTOM_PAD + roadLength + TOP_PAD
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Road"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 0
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ElasticBehavior = Enum.ElasticBehavior.Always
	scroll.CanvasSize = UDim2.fromScale(0, contentH / VIEW_H)
	scroll.ZIndex = 76
	Hud.place(scroll, page, 0, VIEW_Y, W, VIEW_H)
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 1)
	content.ZIndex = 76
	Hud.setDesign(content, W, contentH)
	content.Parent = scroll

	local screen: Screen = {
		Root = root,
		Page = page,
		Scroll = scroll,
		Content = content,
		ContentH = contentH,
		Nodes = {},
		Gates = {},
		Offsets = offsets,
		Fill = nil :: any,
		You = nil :: any,
		YouText = nil :: any,
		Best = nil :: any,
		Waiting = false,
		Key = "",
		Conn = nil,
	}

	-- Gekleurde banen per arena achter de weg.
	local prevO = -BOTTOM_PAD
	for i, milestone in Progression.TrophyRoad do
		if milestone.Arena then
			local arenaIndex = milestone.Arena - 1
			local arena = Progression.Arenas[arenaIndex]
			local gateO = offsets[i] + GATE_LIFT
			if arena then
				local band = Hud.frame(content, "Band" .. arenaIndex, 0, yOf(screen, gateO), W, gateO - prevO)
				band.BackgroundTransparency = 0.88
				band.BackgroundColor3 = arena.Color
				band.ZIndex = 1
			end
			prevO = gateO
		end
	end
	local lastArena = Progression.Arenas[#Progression.Arenas]
	local lastBand = Hud.frame(content, "BandLast", 0, 0, W, yOf(screen, prevO))
	lastBand.BackgroundTransparency = 0.88
	lastBand.BackgroundColor3 = lastArena.Color
	lastBand.ZIndex = 1

	-- De weg: donkere baan met een gouden vulling (hoogste trofeeën).
	local trackTop = yOf(screen, roadLength + 80)
	local trackBottom = yOf(screen, 0)
	local track = image(content, "barTrack", TRACK_X - TRACK_W / 2, trackTop, TRACK_W, trackBottom - trackTop, 1.2)
	track.ZIndex = 2
	screen.Fill = image(content, "barGold", TRACK_X - TRACK_W / 2 + 5, trackBottom - 60, TRACK_W - 10, 60, 1.2)
	screen.Fill.ZIndex = 3

	-- Start onderaan.
	-- (Het "Jij"-bordje staat hier als je nog 0 trofeeën hebt, dus de tekst staat ernaast.)
	text(content, "Start", TRACK_X + 140, trackBottom - 22, 44, { Align = 0, Color = CREAM }).Frame.ZIndex = 6
	text(content, "Win gevechten voor trofeeën en pak elke beloning op de weg!", 540, trackBottom + 110, 30, {
		Align = 0.5,
		Color = SOFT,
	}).Frame.ZIndex =
		6

	for i, milestone in Progression.TrophyRoad do
		buildNode(screen, i)
		if milestone.Arena then
			buildGate(screen, milestone.Arena, yOf(screen, offsets[i] + GATE_LIFT))
		end
	end
	text(content, "Meer komt eraan!", 540, 90, 48, { Align = 0.5, Color = GOLD_TEXT }).Frame.ZIndex = 6

	-- "Jij"-bordje (je huidige trofeeën).
	local you = group(content, "You", TRACK_X - 120, 0, 240, 80)
	local youHolder = you.Parent :: Frame
	youHolder.ZIndex = 9
	image(you, "pill", 0, 0, 240, 80, 1).ZIndex = 1
	Hud.imageFit(you, "trophy", 8, 4, 66, 72).ZIndex = 2
	local youLabel = text(you, "Jij", 80, 20, 36, { Align = 0, Color = GREEN_TEXT, Ink = INK_GREEN })
	youLabel.Frame.ZIndex = 3
	screen.YouText = text(you, "0", 136, 20, 36, { Align = 0 })
	screen.YouText.Frame.ZIndex = 3
	screen.You = you

	-- Kop: titel-lint, record en sluitknop (boven het scrollgebied).
	local headerShade = Hud.frame(page, "HeaderShade", 0, 0, W, VIEW_Y)
	headerShade.BackgroundColor3 = Color3.fromRGB(14, 18, 66)
	headerShade.BackgroundTransparency = 0.25
	headerShade.ZIndex = 77
	local ribbon = group(page, "Title", 150, 40, 780, 168)
	local ribbonHolder = ribbon.Parent :: Frame
	ribbonHolder.ZIndex = 78
	image(ribbon, "ribbonGold", 0, 0, 780, 168, 1.4)
	text(ribbon, "Trofeeënweg", 390, 24, 62, { Align = 0.5, Ink = INK_GOLD })
	pop(ribbon, 0.3, 0.4)
	local bestBox = Hud.frame(page, "Best", 340, 206, 400, 76)
	bestBox.ZIndex = 78
	image(bestBox, "pill", 0, 0, 400, 76, 1)
	Hud.imageFit(bestBox, "trophy", 14, 4, 72, 68)
	screen.Best = text(bestBox, "", 228, 18, 38, { Align = 0.5, Color = GOLD_TEXT })
	local close = group(page, "Close", 966, 70, 90, 94)
	local closeHolder = close.Parent :: Frame
	closeHolder.ZIndex = 79
	image(close, "closeX", 0, 0, 90, 94)
	makePressable(close, TrophyRoad.close)

	current = screen
	render(screen)

	-- Binnenkomen: van onder omhoog schuiven, dan naar de interessante plek scrollen.
	page.Position = UDim2.fromScale(0.5, 0.56)
	tween(page, 0.3, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Back)
	task.defer(function()
		if current ~= screen then
			return
		end
		task.wait()
		scrollTo(screen, yOf(screen, 0))
		task.wait(0.15)
		if current == screen then
			scrollTo(screen, focusY(screen), true)
		end
	end)

	-- Stralen achter klaarliggende beloningen draaien, Pak!-knoppen ademen.
	screen.Conn = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for _, view in screen.Nodes do
			if view.State == "ready" then
				view.Rays.Rotation = (t * 25) % 360
				local s = 1 + math.sin(t * 5 + view.Index) * 0.04
				if not view.Button:GetAttribute("Busy") then
					view.Button.Size = UDim2.fromScale(s, s)
				end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Beloning pakken: confetti, gloed, zwevend getal of kist-onthulling
---------------------------------------------------------------------------

-- Plek van een mijlpaal op de pagina (mockup-pixels), voor effecten die niet meescrollen.
local function pagePoint(screen: Screen, view: NodeView): (number, number)
	local holder = view.Holder
	local scale = screen.Page.AbsoluteSize.X / W
	local base = screen.Page.AbsolutePosition
	local cx = (holder.AbsolutePosition.X + holder.AbsoluteSize.X * 0.18 - base.X) / scale
	local cy = (holder.AbsolutePosition.Y + holder.AbsoluteSize.Y / 2 - base.Y) / scale
	return cx, cy
end

local function confetti(screen: Screen, cx: number, cy: number)
	local layer = Hud.frame(screen.Page, "Confetti", 0, 0, W, H)
	layer.ZIndex = 90
	local rng = Random.new()
	for i = 1, 46 do
		local piece = Instance.new("Frame")
		piece.BorderSizePixel = 0
		piece.BackgroundColor3 = CONFETTI[(i - 1) % #CONFETTI + 1]
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		local w, h = rng:NextNumber(14, 26), rng:NextNumber(24, 40)
		piece.Size = UDim2.fromScale(w / W, h / H)
		piece.Position = UDim2.fromScale(cx / W, cy / H)
		piece.Rotation = rng:NextNumber(0, 360)
		piece.ZIndex = 90
		if i % 3 == 0 then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = piece
		end
		piece.Parent = layer
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(140, 420)
		local ux = cx + math.cos(angle) * dist
		local uy = cy + math.sin(angle) * dist * 0.8 - 120
		local burst = rng:NextNumber(0.35, 0.55)
		TweenService:Create(
			piece,
			TweenInfo.new(burst, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.fromScale(ux / W, uy / H), Rotation = piece.Rotation + rng:NextNumber(-200, 200) }
		):Play()
		task.delay(burst, function()
			local fall = rng:NextNumber(0.9, 1.4)
			TweenService:Create(piece, TweenInfo.new(fall, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
				Position = UDim2.fromScale((ux + rng:NextNumber(-80, 80)) / W, (uy + rng:NextNumber(260, 480)) / H),
				Rotation = piece.Rotation + rng:NextNumber(-360, 360),
				BackgroundTransparency = 1,
			}):Play()
		end)
	end
	task.delay(2.2, function()
		layer:Destroy()
	end)
end

-- Zwevend "+50" met icoon omhoog vanaf (cx, cy).
local function floatAmount(screen: Screen, cx: number, cy: number, piece: string, amount: number)
	local fly = group(screen.Page, "Fly", cx - 160, cy - 70, 320, 140)
	local holder = fly.Parent :: Frame
	holder.ZIndex = 92
	Hud.imageFit(fly, piece, 0, 10, 130, 120)
	text(fly, `+{amount}`, 140, 34, 64, { Align = 0 })
	pop(fly, 0.3, 0.3)
	tween(holder, 1.1, { Position = holder.Position - UDim2.fromScale(0, 0.09) })
	task.delay(0.8, function()
		for _, d in holder:GetDescendants() do
			if d:IsA("ImageLabel") then
				tween(d, 0.3, { ImageTransparency = 1 })
			end
		end
	end)
	task.delay(1.2, function()
		holder:Destroy()
	end)
end

-- Gloed die opflitst achter de beloning.
local function flash(screen: Screen, cx: number, cy: number)
	local glow = image(screen.Page, "glow", cx - 260, cy - 260, 520, 520)
	glow.ImageColor3 = Color3.fromRGB(255, 236, 150)
	glow.ImageTransparency = 0.1
	glow.ZIndex = 89
	tween(glow, 0.6, { ImageTransparency = 1, Size = glow.Size + UDim2.fromScale(0.2, 0.12) })
	task.delay(0.65, function()
		glow:Destroy()
	end)
end

-- De server gaf een beloning van de weg: laat hem zien.
function TrophyRoad.claimed(result: BattleTypes.RewardResult)
	sound("CrownGet")
	local screen = current
	local view = screen and screen.Nodes[result.index]
	if screen and view then
		screen.Waiting = false
		local cx, cy = pagePoint(screen, view)
		flash(screen, cx, cy)
		confetti(screen, cx, cy)
		view.Button:SetAttribute("Busy", true)
		pop(view.Face, 1.18, 0.35)
		if result.kind == "Gold" or result.kind == "Gems" then
			floatAmount(screen, cx, cy, if result.kind == "Gems" then "gem_pile" else "gold_pile", result.amount)
		end
		-- Meteen de nieuwe stand tonen (het profiel komt zo ook binnen).
		local data = ProfileClient.get()
		setNodeState(view, "done", if data then data.BestTrophies else view.Trophies)
		pop(view.Check, 0.2, 0.4)
	end
	local chest = result.chest
	if chest then
		-- Kist of kaarten: na de confetti openen in de kist-onthulling (de weg blijft eronder open).
		task.delay(if view then 0.7 else 0, function()
			ChestReveal.play(column, chest :: BattleTypes.ChestReward, nil)
		end)
	end
end

-- Nieuw profiel binnen: stand bijwerken als het scherm open is.
function TrophyRoad.update()
	local screen = current
	if screen then
		render(screen)
	end
end

function TrophyRoad.isOpen(): boolean
	return current ~= nil
end

-- Aantal beloningen dat klaarligt (voor het rode bolletje op het homescherm).
function TrophyRoad.readyCount(): number
	local data = ProfileClient.get()
	return if data then Progression.roadReady(data) else 0
end

function TrophyRoad.init(columnFrame: Frame)
	column = columnFrame
end

return TrophyRoad
