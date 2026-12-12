--!strict
-- Instellingen en spelersprofiel (pop-ups boven de lobby), precies volgens de goedgekeurde mockups
-- (/mnt/project-files/ui-v3/menu/, tekenscript tools/ui_v3/mock_menu.js). Alle maten zijn mockup-pixels
-- (scherm 1080x1920), net als HomeScreen. Onderdelen komen uit ui_atlas3/4/5 (zie Hud.luau).
--
--  * Instellingen: schuifjes voor muziek, effecten en knoppen, schakelaars "Geluid uit" en "Scherm schudden".
--  * Profiel: level, naam, arena, trofeeën en record; tab Statistieken (getallen, favoriete kaart, deck)
--    en tab Gevechten (laatste 20 gevechten, tik op een gevecht voor beide decks).
--  * Profiel van een ander (vanuit de ranglijst): alleen statistieken.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Progression = require(ReplicatedStorage.Shared.Progression)
local CharacterModels = require(script.Parent.CharacterModels)
local ClientSettings = require(script.Parent.ClientSettings)
local Hud = require(script.Parent.Hud)
local ProfileClient = require(script.Parent.ProfileClient)

local MenuScreens = {}

-- Wordt gezet door Main.client: speelt de speluitleg opnieuw (knop in de instellingen).
MenuScreens.onReplayTutorial = nil :: (() -> ())?

local W, H = 1080, 1920
local CARD_W, CARD_H = 187, 238

local CREAM = Hud.Cream
local GOLD_TEXT = Color3.fromRGB(255, 215, 90)
local GOLD_INK = Color3.fromRGB(58, 26, 4)
local RED_TEXT = Color3.fromRGB(255, 179, 192)
local BLUE_INK = Hud.Inks.Blue
local RED_INK = Hud.Inks.Red
local DIVIDER = Color3.fromRGB(52, 30, 140)

local RARITY_STRIP: { [string]: { Color3 } } = {
	Common = { Color3.fromRGB(233, 238, 248), Color3.fromRGB(154, 166, 196) },
	Rare = { Color3.fromRGB(255, 192, 102), Color3.fromRGB(255, 122, 26) },
	Epic = { Color3.fromRGB(229, 155, 255), Color3.fromRGB(155, 61, 240) },
	Legendary = { Color3.fromRGB(255, 242, 168), Color3.fromRGB(143, 240, 255) },
}

-- Wat het profiel-scherm laat zien (eigen profiel of dat van een ander).
type View = {
	Mine: boolean,
	UserId: number,
	Name: string,
	KingLevel: number,
	Trophies: number,
	BestTrophies: number,
	Wins: number,
	Losses: number,
	Draws: number,
	ThreeCrowns: number,
	Battles: number,
	Favorite: string,
	FavoriteCount: number,
	Deck: { string },
}

local layer: Frame
local dim: TextButton
local canvas: Frame
local current: Frame? = nil
local connections: { RBXScriptConnection } = {}

---------------------------------------------------------------------------
-- Hulpjes (zelfde betekenis als in HomeScreen)
---------------------------------------------------------------------------

local function tween(object: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local t =
		TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local function image(
	parent: Instance,
	piece: string,
	x: number,
	y: number,
	w: number,
	h: number,
	z: number?
): ImageLabel
	local img = Hud.image(parent, piece, x, y, w, h)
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
	local root = Hud.frame(parent, name, x, y, w, h)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundTransparency = 1
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1, 1)
	Hud.setDesign(face, w, h)
	face.Parent = root
	local button = Instance.new("TextButton")
	button.Name = "Hit"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 20
	button.Parent = root
	Hud.raiseToContent(root, face)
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

local function ago(seconds: number): string
	local s = math.max(0, seconds)
	if s < 60 then
		return "zojuist"
	elseif s < 3600 then
		return `{math.floor(s / 60)}m geleden`
	elseif s < 86400 then
		return `{math.floor(s / 3600)}u geleden`
	end
	return `{math.floor(s / 86400)}d geleden`
end

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local function tint(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

-- Kleine kaart (zelfde opbouw als de kaarten in het gevecht), `w` mockup-pixels breed.
local function miniCard(parent: Instance, cardId: string, x: number, y: number, w: number, z: number)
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
	backdrop.BackgroundColor3 = Color3.new(1, 1, 1)
	backdrop.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.05, 0)
	corner.Parent = backdrop
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(tint(data.Color, 0.35), shade(data.Color, 0.25))
	gradient.Parent = backdrop

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Portrait"
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = z + 1
	Hud.place(viewport, slot, 3 * detail, 3 * detail, w - 6 * detail, h - 6 * detail)
	CharacterModels.showInViewport(viewport, cardId)

	local vignette = Hud.image(slot, "cardVignette", 6 * detail, 6 * detail, w - 12 * detail, h - 12 * detail)
	vignette.ZIndex = z + 2
	local frame = Hud.image(slot, "cardFrame", 0, 0, w, h, detail)
	frame.ZIndex = z + 3
	local strip = Hud.frame(slot, "Rarity", 12 * detail, 7 * detail, w - 24 * detail, 5 * detail)
	strip.BackgroundTransparency = 0
	strip.BackgroundColor3 = Color3.new(1, 1, 1)
	strip.ZIndex = z + 4
	local stripCorner = Instance.new("UICorner")
	stripCorner.CornerRadius = UDim.new(0.5, 0)
	stripCorner.Parent = strip
	local colors = RARITY_STRIP[data.Rarity] or RARITY_STRIP.Common
	local stripGradient = Instance.new("UIGradient")
	stripGradient.Color = ColorSequence.new(colors[1], colors[2])
	stripGradient.Parent = strip

	local drop = Hud.image(slot, "drop", w / 2 - 28 * detail, h - 36 * detail, 56 * detail, 65 * detail)
	drop.ZIndex = z + 5
	local cost = Hud.text(slot, tostring(data.Cost), w / 2, h - 13 * detail, 32 * detail, { Align = 0.5 })
	cost.Frame.ZIndex = z + 6
end

---------------------------------------------------------------------------
-- Pop-up openen en sluiten
---------------------------------------------------------------------------

function MenuScreens.close()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	local popup = current
	current = nil
	if popup then
		popup:Destroy()
	end
	if layer then
		layer.Visible = false
	end
end

function MenuScreens.isOpen(): boolean
	return current ~= nil
end

-- Nieuwe pop-up: een vlak van 1080x1920 met een "plop" (0,85 -> 1, Back Out).
local function open(): Frame
	MenuScreens.close()
	layer.Visible = true
	local root = Instance.new("Frame")
	root.Name = "Popup"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = 2
	Hud.setDesign(root, W, H)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = root
	root.Parent = canvas
	tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	dim.BackgroundTransparency = 1
	tween(dim, 0.2, { BackgroundTransparency = 0.38 })
	current = root
	return root
end

-- Vlak met kopstrook, titel en rode sluitknop. Vangt klikken op zodat ze niet "door" de pop-up gaan.
local function frame(root: Frame, y: number, h: number, title: string)
	hitArea(root, "Blocker", 40, y, 1000, h, 0)
	image(root, "popupFrame", 40, y, 1000, h, 1)
	image(root, "popupHead", 50, y + 8, 980, 136, 2)
	text(root, title, 540, y + 40, 68, { Align = 0.5, Ink = BLUE_INK }, 6)
	local close = pressable(root, "Close", 918, y - 26, 116, 116, MenuScreens.close)
	image(close, "closeButton", 0, 0, 116, 116, 8)
end

---------------------------------------------------------------------------
-- Instellingen
---------------------------------------------------------------------------

local function slider(root: Frame, y0: number, icon: string, label: string, key: string)
	fit(root, icon, 100, y0 + 22, 130, 130, 3)
	text(root, label, 262, y0 + 30, 46)
	local pct = text(root, "", 968, y0 + 30, 46, { Align = 1 })
	local track = image(root, "barTrack", 262, y0 + 104, 706, 46, 3)
	local fill = image(root, "barGreen", 266, y0 + 108, 698, 38, 4)
	local knob = image(root, "knob", 220, y0 + 82, 92, 92, 6)

	local function show(v: number)
		local w = 698 * v
		fill.Visible = w >= 26
		Hud.place(fill, root, 266, y0 + 108, math.max(w, 1), 38)
		Hud.place(knob, root, 266 + w - 46, y0 + 82, 92, 92)
		pct:set(`{math.floor(v * 100 + 0.5)}%`)
	end
	show((ClientSettings.get() :: any)[key] :: number)

	local dragging = false
	local function setFromX(x: number)
		local abs = track.AbsolutePosition
		local size = track.AbsoluteSize
		if size.X <= 0 then
			return
		end
		local v = math.clamp((x - abs.X) / size.X, 0, 1)
		v = math.floor(v * 20 + 0.5) / 20 -- stapjes van 5%
		show(v)
		ClientSettings.set(key, v)
	end
	local hit = hitArea(root, "Slider" .. key, 240, y0 + 70, 750, 112)
	hit.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input)
			local t = input.UserInputType
			if dragging and (t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch) then
				setFromX(input.Position.X)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
	)
end

local function toggle(root: Frame, y0: number, label: string, key: string)
	image(root, "panelBlue", 76, y0, 928, 124, 1)
	text(root, label, 120, y0 + 34, 46)
	local track = image(root, "toggleOff", 790, y0 + 22, 170, 78, 3)
	local knob = image(root, "knob", 784, y0 + 16, 82, 82, 6)
	local onText = text(root, "AAN", 846, y0 + 40, 28, { Align = 0.5, Ink = Color3.fromRGB(18, 61, 16) }, 5)
	local offText = text(root, "UIT", 906, y0 + 40, 28, { Align = 0.5, Ink = Color3.fromRGB(28, 35, 64) }, 5)

	local function show(on: boolean, animate: boolean)
		Hud.apply(track, if on then "toggleOn" else "toggleOff")
		onText:setVisible(on)
		offText:setVisible(not on)
		local w = root:GetAttribute("DW") :: number
		local goal = UDim2.fromScale((if on then 884 else 784) / w, knob.Position.Y.Scale)
		if animate then
			tween(knob, 0.18, { Position = goal }, Enum.EasingStyle.Back)
		else
			knob.Position = goal
		end
	end
	show((ClientSettings.get() :: any)[key] == true, false)
	hitArea(root, "Toggle" .. key, 76, y0, 928, 124).Activated:Connect(function()
		local on = not ((ClientSettings.get() :: any)[key] == true)
		ClientSettings.set(key, on)
		show(on, true)
	end)
end

function MenuScreens.openSettings()
	local root = open()
	local Y = 210
	frame(root, Y, 1500, "Instellingen")
	text(root, "Geluid", 96, Y + 176, 40, { Color = CREAM })
	image(root, "inset", 76, Y + 230, 928, 600, 1)
	local rows = {
		{ "note", "Muziek", "Music" },
		{ "speaker", "Effecten", "Sfx" },
		{ "bell", "Knoppen", "Ui" },
	}
	for i, row in rows do
		local y0 = Y + 250 + (i - 1) * 192
		slider(root, y0, row[1], row[2], row[3])
		if i < #rows then
			local line = Hud.frame(root, "Divider", 100, y0 + 186, 880, 4)
			line.BackgroundTransparency = 0.2
			line.BackgroundColor3 = Color3.fromRGB(40, 24, 110)
			line.ZIndex = 2
		end
	end
	text(root, "Overig", 96, Y + 866, 40, { Color = CREAM })
	toggle(root, Y + 920, "Geluid uit", "Muted")
	toggle(root, Y + 1060, "Scherm schudden", "Shake")
	-- Speluitleg nog een keer spelen (zonder nieuwe kist).
	local replay = pressable(root, "ReplayTutorial", 76, Y + 1200, 928, 124, function()
		local cb = MenuScreens.onReplayTutorial
		MenuScreens.close()
		if cb then
			cb()
		end
	end)
	image(replay, "panelBlue", 0, 0, 928, 124, 1)
	text(replay, "Speluitleg opnieuw", 464, 34, 46, { Align = 0.5 }, 5)
	text(root, `Speler-ID {Players.LocalPlayer.UserId}`, 96, Y + 1380, 30, { Color = CREAM })
	text(root, `Versie {GameConfig.Version}`, 984, Y + 1380, 30, { Color = CREAM, Align = 1 })
end

---------------------------------------------------------------------------
-- Profiel
---------------------------------------------------------------------------

local function ownView(): View?
	local data = ProfileClient.get()
	if not data then
		return nil
	end
	local favorite, count = Progression.favoriteCard(data)
	return {
		Mine = true,
		UserId = Players.LocalPlayer.UserId,
		Name = Players.LocalPlayer.DisplayName,
		KingLevel = data.KingLevel,
		Trophies = data.Trophies,
		BestTrophies = data.BestTrophies,
		Wins = data.Wins,
		Losses = data.Losses,
		Draws = data.Draws,
		ThreeCrowns = data.ThreeCrowns,
		Battles = data.Battles,
		Favorite = favorite,
		FavoriteCount = count,
		Deck = data.Deck,
	}
end

local function buildStats(root: Frame, view: View, top: number)
	local winRate = if view.Battles > 0 then math.floor(view.Wins / view.Battles * 100 + 0.5) else 0
	local stats = {
		{ "nav_battle", thousands(view.Wins), "Overwinningen" },
		{ "crownBigOn", thousands(view.ThreeCrowns), "3-kroon winsten" },
		{ "crownBigOff", thousands(view.Losses), "Verliezen" },
		{ "medal", `{winRate}%`, "Winstpercentage" },
		{ "nav_cards", thousands(view.Battles), "Gevechten" },
		{ "trophy", thousands(view.BestTrophies), "Hoogste trofeeën" },
	}
	for i, stat in stats do
		local x = 76 + ((i - 1) % 2) * 474
		local y = top + math.floor((i - 1) / 2) * 176
		image(root, "panelDark", x, y, 454, 160, 1)
		fit(root, stat[1], x + 18, y + 18, 120, 112, 3)
		text(root, stat[2], x + 156, y + 24, 58)
		text(root, stat[3], x + 156, y + 96, 30, { Color = CREAM })
	end

	local fy = top + 540
	image(root, "panelBlue", 76, fy, 928, 250, 1)
	local favorite = if view.Favorite ~= "" then Cards.get(view.Favorite) else nil
	if favorite then
		miniCard(root, view.Favorite, 100, fy + 22, 150, 3)
		text(root, "Favoriete kaart", 284, fy + 34, 34, { Color = CREAM })
		text(root, favorite.Name, 284, fy + 84, 54)
		text(root, `{thousands(view.FavoriteCount)} keer gespeeld`, 284, fy + 156, 34, { Color = CREAM })
	else
		text(root, "Favoriete kaart", 540, fy + 60, 34, { Color = CREAM, Align = 0.5 })
		text(root, "Speel een gevecht!", 540, fy + 116, 50, { Align = 0.5 })
	end

	local dy = top + 812
	text(root, if view.Mine then "Huidig deck" else "Deck", 96, dy, 34, { Color = CREAM })
	for i, id in view.Deck do
		if i > 8 then
			break
		end
		miniCard(root, id, 84 + (i - 1) * 115, dy + 48, 104, 3)
	end
end

local RESULT_TEXT = { win = "Overwinning", lose = "Verlies", draw = "Gelijkspel" }
local RESULT_PANEL = { win = "panelBlue", lose = "panelRed", draw = "panelSteel" }

-- Eén gevecht in de lijst. Geeft de hoogte terug.
local function historyRow(
	list: Frame,
	y: number,
	entry: Progression.HistoryEntry,
	isOpen: boolean,
	onTap: () -> ()
): number
	local h = if isOpen then 520 else 160
	local ink = if entry.Result == "lose" then RED_INK else BLUE_INK
	image(list, RESULT_PANEL[entry.Result] or "panelSteel", 0, y, 928, h, 1)
	text(list, RESULT_TEXT[entry.Result] or "Gelijkspel", 36, y + 24, 48, { Ink = ink })
	text(list, `tegen {entry.Opponent}`, 36, y + 90, 32, { Color = CREAM, Ink = ink })
	fit(list, "crownBigOn", 444, y + 30, 84, 54, 3)
	text(list, `{entry.Crowns} - {entry.OppCrowns}`, 540, y + 34, 50, { Ink = ink })
	fit(list, "trophy", 714, y + 24, 60, 56, 3)
	local change = entry.TrophyChange
	local changeText = if change > 0 then `+{change}` else tostring(change)
	text(list, changeText, 892, y + 30, 50, {
		Align = 1,
		Color = if change > 0 then GOLD_TEXT elseif change < 0 then RED_TEXT else Hud.TextColor,
		Ink = if change > 0 then GOLD_INK else ink,
	})
	text(list, ago(ProfileClient.now() - entry.Time), 892, y + 96, 28, { Align = 1, Color = CREAM, Ink = ink })
	if isOpen then
		local line = Hud.frame(list, "Divider", 24, y + 150, 880, 4)
		line.BackgroundTransparency = 0.3
		line.BackgroundColor3 = DIVIDER
		line.ZIndex = 2
		text(list, "Jouw deck", 36, y + 172, 30, { Color = CREAM, Ink = ink })
		for i, id in entry.Deck do
			if i <= 8 then
				miniCard(list, id, 28 + (i - 1) * 110, y + 212, 96, 3)
			end
		end
		text(list, `Deck van {entry.Opponent}`, 36, y + 360, 30, { Color = CREAM, Ink = ink })
		for i, id in entry.OppDeck do
			if i <= 8 then
				miniCard(list, id, 28 + (i - 1) * 110, y + 400, 96, 3)
			end
		end
	end
	hitArea(list, "Tap", 0, y, 928, h, 15).Activated:Connect(onTap)
	return h
end

local function buildHistory(root: Frame, top: number)
	local viewH = 1100
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "History"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 0
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ZIndex = 3
	Hud.place(scroll, root, 76, top, 928, viewH)

	local openIndex = 1
	local list: Frame? = nil
	local function build()
		local keep = scroll.CanvasPosition
		if list then
			list:Destroy()
		end
		local data = ProfileClient.get()
		local history: { Progression.HistoryEntry } = if data and type(data.History) == "table"
			then data.History
			else {}
		local total = 0
		for i = 1, #history do
			total += (if i == openIndex then 520 else 160) + 14
		end
		total += 90
		local f = Instance.new("Frame")
		f.Name = "List"
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 1)
		Hud.setDesign(f, 928, total)
		scroll.CanvasSize = UDim2.fromScale(1, total / viewH)
		f.Parent = scroll
		list = f
		if #history == 0 then
			text(f, "Nog geen gevechten gespeeld", 464, 120, 44, { Align = 0.5 })
			return
		end
		local y = 0
		for i, entry in history do
			y += historyRow(f, y, entry, i == openIndex, function()
				openIndex = if openIndex == i then 0 else i
				build()
			end) + 14
		end
		text(f, `Je laatste {Progression.HistorySize} gevechten`, 464, y + 20, 30, { Align = 0.5, Color = CREAM })
		scroll.CanvasPosition = keep
	end
	build()
end

local function openProfile(view: View)
	local root = open()
	local Y = 110
	local hasTabs = view.Mine
	local frameH = if hasTabs then 1720 else 1580
	frame(root, Y, frameH, "Profiel")

	-- Speler: level-schild, naam, arena, trofeeën en record.
	local arena = Progression.arenaFor(view.Trophies)
	image(root, "panelBlue", 76, Y + 170, 928, 250, 1)
	fit(root, "shieldBig", 100, Y + 196, 160, 184, 3)
	text(root, tostring(view.KingLevel), 180, Y + 246, 76, { Align = 0.5, Ink = BLUE_INK })
	text(root, view.Name, 290, Y + 196, 62)
	text(root, `Arena {arena.Index}: {arena.Name}`, 290, Y + 274, 34, { Color = CREAM })
	fit(root, "trophy", 286, Y + 322, 70, 66, 3)
	text(root, thousands(view.Trophies), 364, Y + 330, 50, { Color = GOLD_TEXT, Ink = GOLD_INK })
	text(root, `Record {thousands(view.BestTrophies)}`, 980, Y + 336, 34, { Color = CREAM, Align = 1 })

	if not hasTabs then
		buildStats(root, view, Y + 460)
		return
	end

	local content: Frame? = nil
	local tabImages: { ImageLabel } = {}
	local tabTexts: { Hud.Text } = {}
	local function showTab(index: number)
		if content then
			content:Destroy()
		end
		local c = Instance.new("Frame")
		c.Name = "Content"
		c.BackgroundTransparency = 1
		c.Size = UDim2.fromScale(1, 1)
		c.ZIndex = 3
		Hud.setDesign(c, W, H)
		c.Parent = root
		content = c
		for i = 1, 2 do
			local active = i == index
			Hud.apply(tabImages[i], if active then "buttonBigGold" else "buttonBigBlue")
			tabTexts[i]:setColor(Hud.TextColor, if active then GOLD_INK else BLUE_INK)
		end
		if index == 1 then
			buildStats(c, ownView() or view, Y + 600)
		else
			buildHistory(c, Y + 600)
		end
	end
	for i, name in { "Statistieken", "Gevechten" } do
		local tab = pressable(root, name, 76 + (i - 1) * 474, Y + 446, 454, 126, function()
			showTab(i)
		end)
		tabImages[i] = image(tab, "buttonBigBlue", 0, 0, 454, 126, 3)
		tabTexts[i] = text(tab, name, 227, 30, 50, { Align = 0.5, Ink = BLUE_INK }, 6)
	end
	showTab(1)
end

function MenuScreens.openOwnProfile()
	local view = ownView()
	if view then
		openProfile(view)
	end
end

-- Profiel van een ander (antwoord van de server op "ViewProfile").
function MenuScreens.openPublicProfile(p: Progression.PublicProfile)
	if p.UserId == Players.LocalPlayer.UserId then
		MenuScreens.openOwnProfile()
		return
	end
	openProfile({
		Mine = false,
		UserId = p.UserId,
		Name = p.Name,
		KingLevel = p.KingLevel,
		Trophies = p.Trophies,
		BestTrophies = p.BestTrophies,
		Wins = p.Wins,
		Losses = p.Losses,
		Draws = p.Draws,
		ThreeCrowns = p.ThreeCrowns,
		Battles = p.Battles,
		Favorite = p.Favorite,
		FavoriteCount = p.FavoriteCount,
		Deck = p.Deck,
	})
end

---------------------------------------------------------------------------
-- Opbouw
---------------------------------------------------------------------------

-- `column` = de 9:16-kolom van de lobby. De pop-ups liggen boven alles in de lobby.
function MenuScreens.build(column: Frame)
	local l = Instance.new("Frame")
	l.Name = "Menus"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.ZIndex = 40
	l.Visible = false
	l.Parent = column
	layer = l

	local d = Instance.new("TextButton")
	d.Name = "Dim"
	d.Text = ""
	d.AutoButtonColor = false
	d.BorderSizePixel = 0
	d.BackgroundColor3 = Color3.fromRGB(14, 6, 40)
	d.BackgroundTransparency = 0.38
	d.Size = UDim2.fromScale(1, 1)
	d.ZIndex = 1
	d:SetAttribute("ClickSound", "None")
	d.Parent = l
	d.Activated:Connect(MenuScreens.close)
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
end

return MenuScreens
