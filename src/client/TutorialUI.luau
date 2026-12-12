--!strict
-- Speluitleg op het scherm (bij server/Tutorial.luau). Per stap:
--  * een tekstballon met een held als "leraar" (grote, duidelijke tekst, in het Nederlands),
--  * een donkere laag over het scherm met een gat rond wat je moet zien (Aura-balk, kaart, torens, veld),
--  * een witte ring en een stuiterende "tik hier"-stip op de plek waar je moet tikken,
--  * "Tik om verder te gaan" bij uitleg-stappen, en altijd een knop "Overslaan".
-- De server bepaalt welke stap het is (snapshot.tutorial); deze module laat alleen zien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Audio = require(script.Parent.Audio)
local BattleUI = require(script.Parent.BattleUI)
local CharacterModels = require(script.Parent.CharacterModels)
local Hud = require(script.Parent.Hud)
local UIKit = require(script.Parent.UIKit)

local TutorialUI = {}

local W, H = 1080, 1920
local INK = Color3.fromRGB(20, 17, 46)
local RING = Color3.fromRGB(255, 226, 92)
local MENTOR_CARD = "Sokkolino"

-- Waar de ballon staat (mockup-y van de bovenkant).
local BUBBLE_TOP = 380
local BUBBLE_MID = 760
local BUBBLE_LOW = 1120
local BUBBLE_W, BUBBLE_H = 960, 300

type StepText = {
	Title: string,
	Body: string,
	Target: string?, -- wat er oplicht (zie targetRect)
	Dim: boolean?, -- donkere laag over de rest
	Tap: boolean?, -- "Tik om verder te gaan"
	Small: boolean?, -- ballon bovenin terwijl het gevecht doorgaat
	Hide: number?, -- ballon na zoveel seconden weg
	-- Als je een kaart gekozen hebt (play/defend): andere tekst en een plek op het veld.
	Picked: { Title: string, Body: string, Target: string }?,
}

local STEPS: { [string]: StepText } = {
	welcome = {
		Title = "Welkom in de arena!",
		Body = "Jouw torens staan onderaan, die van je tegenstander bovenaan. Ik leg je in een paar stappen uit hoe je wint.",
		Dim = true,
		Tap = true,
	},
	goal = {
		Title = "Sloop de torens!",
		Body = "Elke toren die je sloopt is een kroon. Sloop de koningstoren in het midden en je wint meteen!",
		Target = "enemyTowers",
		Dim = true,
		Tap = true,
	},
	aura = {
		Title = "Dit is je Aura",
		Body = "Elke kaart kost Aura: het getal in de roze druppel. Je Aura laadt vanzelf weer op.",
		Target = "aura",
		Dim = true,
		Tap = true,
	},
	play = {
		Title = "Kies een held!",
		Body = "Tik op de kaart die oplicht.",
		Target = "card1",
		Dim = true,
		Picked = {
			Title = "Tik nu op het veld",
			Body = "Zet je held neer op de plek die oplicht, vlak voor de brug.",
			Target = "tile",
		},
	},
	march = {
		Title = "Kijk eens!",
		Body = "Je held loopt vanzelf naar de dichtstbijzijnde toren en valt aan.",
		Small = true,
	},
	defend = {
		Title = "Pas op, een aanval!",
		Body = "Er komt een vijand op je af. Je hebt nu 4 kaarten: kies er een om te verdedigen.",
		Target = "hand",
		Dim = true,
		Picked = {
			Title = "Verdedig je toren!",
			Body = "Zet je held neer bij je toren, op de plek die oplicht.",
			Target = "lane",
		},
	},
	cycle = {
		Title = "Je deck",
		Body = "Na elke kaart komt de volgende uit je deck. Hier zie je welke kaart je straks krijgt.",
		Target = "next",
		Small = true,
	},
	free = {
		Title = "Nu jij!",
		Body = "Sloop de koningstoren en win het gevecht.",
		Small = true,
		Hide = 4,
	},
	crown = {
		Title = "Kroon!",
		Body = "De koningstoren is wakker. Sloop hem en je wint!",
		Small = true,
	},
}

type Rect = { X: number, Y: number, W: number, H: number }

local root: ScreenGui? = nil
local dims: { Frame } = {}
local ring: Frame? = nil
local ringStroke: UIStroke? = nil
local pointer: Frame? = nil
local ripple: Frame? = nil
local mainCanvas: Frame? = nil
local bubble: Frame? = nil
local titleText: Hud.Text? = nil
local bodyLabel: TextLabel? = nil
local bodyStroke: UIStroke? = nil
local tapHint: Hud.Text? = nil
local catcher: TextButton? = nil
local mentor: ViewportFrame? = nil

local onNextCb: ((number) -> ())? = nil
local onSkipCb: (() -> ())? = nil

local origin: Vector3? = nil
local active = false
local stepName = ""
local stepIndex = -1
local tapSent = -1
local pickedShown: boolean? = nil
local bubbleToken = 0
local bubbleHidden = false
local attackLaneX = ArenaLayout.BridgeXs[1]

---------------------------------------------------------------------------
-- Opbouw
---------------------------------------------------------------------------

local function plain(parent: Instance, name: string, color: Color3, transparency: number, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.ZIndex = z
	f.Active = false
	f.Parent = parent
	return f
end

local function circle(parent: Instance, name: string, color: Color3, transparency: number, z: number): Frame
	local f = plain(parent, name, color, transparency, z)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = f
	return f
end

-- Ontwerpvlak (mockup-pixels) met vaste 9:16-verhouding binnen de kolom, vastgezet boven (anchorY 0)
-- of in het midden (0.5), net als de vlakken van BattleUI.
local function canvas(parent: Instance, name: string, h: number, anchorY: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(0.5, anchorY)
	f.Position = UDim2.fromScale(0.5, anchorY)
	f.Size = UDim2.fromScale(1, 1)
	Hud.setDesign(f, W, h)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / h
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = f
	f.Parent = parent
	return f
end

local bubbleY = -1

local function buildBubble(parent: Frame)
	local b = Hud.frame(parent, "Bubble", (W - BUBBLE_W) / 2, BUBBLE_MID, BUBBLE_W, BUBBLE_H)
	b.ZIndex = 10
	b.Visible = false
	bubble = b
	UIKit.scale(b)

	local back = Hud.image(b, "popupFrame", 0, 0, BUBBLE_W, BUBBLE_H)
	back.ZIndex = 10

	-- Leraar: een held in een rond venster links in de ballon.
	local portraitBack = Hud.frame(b, "Mentor", 26, 40, 210, 210)
	portraitBack.BackgroundTransparency = 0
	portraitBack.BackgroundColor3 = Color3.fromRGB(255, 214, 120)
	portraitBack.ZIndex = 11
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = portraitBack
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 160, 70))
	gradient.Parent = portraitBack
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 3
	stroke.Parent = portraitBack
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Portrait"
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.ZIndex = 12
	viewport.Parent = portraitBack
	mentor = viewport

	local title = Hud.text(b, "", 262, 38, 54, { Ink = Hud.Inks.Blue })
	title.Frame.ZIndex = 13
	titleText = title

	local body = Instance.new("TextLabel")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.FredokaOne
	body.TextColor3 = Hud.TextColor
	body.TextWrapped = true
	body.TextScaled = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.ZIndex = 13
	Hud.place(body, b, 262, 112, 660, 160)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 40
	limit.Parent = body
	local bodyInk = Instance.new("UIStroke")
	bodyInk.Color = INK
	bodyInk.Thickness = 2
	bodyInk.LineJoinMode = Enum.LineJoinMode.Round
	bodyInk.Parent = body
	bodyLabel = body
	bodyStroke = bodyInk

	-- Onder de ballon (hoort bij de ballon, zodat hij meeschuift).
	local hint = Hud.text(b, "Tik om verder te gaan", BUBBLE_W / 2, BUBBLE_H + 26, 38, { Align = 0.5 })
	hint.Frame.ZIndex = 10
	hint:setVisible(false)
	tapHint = hint
end

-- Grootte van letters en randen meeschalen met de kolom.
local function rescale()
	local s = Hud.scale
	local body = bodyLabel
	if body then
		local limit = body:FindFirstChildOfClass("UITextSizeConstraint")
		if limit then
			limit.MaxTextSize = math.max(12, math.floor(42 * s))
		end
	end
	local stroke = bodyStroke
	if stroke then
		stroke.Thickness = math.max(1.5, 4 * s)
	end
	local rs = ringStroke
	if rs then
		rs.Thickness = math.max(3, 9 * s)
	end
end

function TutorialUI.init(playerGui: PlayerGui, onNext: (number) -> (), onSkip: () -> ())
	onNextCb = onNext
	onSkipCb = onSkip

	local gui = Instance.new("ScreenGui")
	gui.Name = "Tutorial"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	root = gui

	-- Donkere laag: vier stroken rond het gat. Ze vangen geen klikken, zodat je erdoorheen kunt tikken.
	for i = 1, 4 do
		dims[i] = plain(gui, `Dim{i}`, INK, 0.38, 1)
	end

	local r = plain(gui, "Ring", Color3.new(1, 1, 1), 1, 3)
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0, 16)
	ringCorner.Parent = r
	local rs = Instance.new("UIStroke")
	rs.Color = RING
	rs.Thickness = 6
	rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rs.Parent = r
	ring = r
	ringStroke = rs

	-- "Tik hier": witte stip met een golf die steeds opnieuw uitdijt.
	local rip = circle(gui, "Ripple", Color3.new(1, 1, 1), 1, 4)
	local ripStroke = Instance.new("UIStroke")
	ripStroke.Color = Color3.new(1, 1, 1)
	ripStroke.Thickness = 4
	ripStroke.Parent = rip
	ripple = rip
	local dot = circle(gui, "Pointer", Color3.new(1, 1, 1), 0, 5)
	local dotStroke = Instance.new("UIStroke")
	dotStroke.Color = INK
	dotStroke.Thickness = 4
	dotStroke.Parent = dot
	local inner = circle(dot, "Inner", RING, 0, 6)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromScale(0.5, 0.5)
	pointer = dot

	-- Vangt "tik om verder te gaan" (alleen zichtbaar bij uitleg-stappen).
	local tap = Instance.new("TextButton")
	tap.Name = "TapCatcher"
	tap.Text = ""
	tap.BackgroundTransparency = 1
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 2
	tap.Visible = false
	tap:SetAttribute("ClickSound", "None")
	tap.Parent = gui
	catcher = tap
	tap.Activated:Connect(function()
		if stepIndex >= 0 and tapSent ~= stepIndex then
			tapSent = stepIndex
			Audio.play("UiClick")
			local b = bubble
			if b then
				UIKit.tween(UIKit.scale(b), 0.12, { Scale = 0.9 })
			end
			local cb = onNextCb
			if cb then
				cb(stepIndex)
			end
		end
	end)

	-- Kolom zoals in BattleUI: staand 9:16-vlak in het midden.
	local column = Instance.new("Frame")
	column.Name = "Column"
	column.BackgroundTransparency = 1
	column.AnchorPoint = Vector2.new(0.5, 0)
	column.Position = UDim2.fromScale(0.5, 0)
	column.Size = UDim2.fromScale(1, 1)
	column.ZIndex = 10
	column.Parent = gui
	local function fit()
		local size = gui.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		column.Size = UDim2.new(0, math.min(size.X, size.Y * BattleUI.ColumnRatio), 1, 0)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local top = canvas(column, "Top", 400, 0)
	local main = canvas(column, "Main", H, 0.5)
	mainCanvas = main
	buildBubble(main)

	-- Overslaan: kleine gouden knop linksboven, onder de naam van de tegenstander.
	local skip = Hud.frame(top, "Skip", 24, 190, 250, 84)
	skip.ZIndex = 20
	Hud.image(skip, "buttonGold", 0, 0, 250, 84).ZIndex = 20
	local skipText = Hud.text(skip, "Overslaan", 125, 20, 36, { Align = 0.5 })
	skipText.Frame.ZIndex = 21
	local skipButton = Instance.new("TextButton")
	skipButton.Name = "Hit"
	skipButton.Text = ""
	skipButton.BackgroundTransparency = 1
	skipButton.Size = UDim2.fromScale(1, 1)
	skipButton.ZIndex = 22
	skipButton.Parent = skip
	skipButton.Activated:Connect(function()
		if not active then
			return
		end
		local cb = onSkipCb
		TutorialUI.stop()
		if cb then
			cb()
		end
	end)

	gui.Parent = playerGui
	fit()
	rescale()
	Hud.ScaleChanged:Connect(rescale)

	RunService.RenderStepped:Connect(function()
		if active then
			TutorialUI.step()
		end
	end)
end

---------------------------------------------------------------------------
-- Waar moet je kijken?
---------------------------------------------------------------------------

-- Rechthoek op het scherm rond een stuk van het veld (tegels x0..x1, y0..y1, tot `height` studs hoog).
local function worldRect(x0: number, x1: number, y0: number, y1: number, height: number): Rect?
	local o = origin
	local camera = Workspace.CurrentCamera
	if not (o and camera) then
		return nil
	end
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for _, x in { x0, x1 } do
		for _, y in { y0, y1 } do
			for _, h in { 0, height } do
				local p = camera:WorldToViewportPoint(ArenaLayout.toWorld(o, x, y, h))
				minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
				minY, maxY = math.min(minY, p.Y), math.max(maxY, p.Y)
			end
		end
	end
	return { X = minX, Y = minY, W = maxX - minX, H = maxY - minY }
end

local function guiRect(object: GuiObject?): Rect?
	if not object or not object.Visible then
		return nil
	end
	local pos, size = object.AbsolutePosition, object.AbsoluteSize
	if size.X <= 0 then
		return nil
	end
	return { X = pos.X, Y = pos.Y, W = size.X, H = size.Y }
end

local function targetRect(name: string?): Rect?
	if not name then
		return nil
	end
	if name == "enemyTowers" then
		return worldRect(0.8, ArenaLayout.Width - 0.8, 23.2, 31.5, 4)
	elseif name == "tile" then
		-- De plek waar de server je eerste held verwacht: links, vlak voor de brug.
		local x = ArenaLayout.BridgeXs[1]
		return worldRect(x - 1.5, x + 1.5, 11, 14, 0)
	elseif name == "lane" then
		return worldRect(attackLaneX - 2.5, attackLaneX + 2.5, 8, 13.5, 0)
	end
	return guiRect(BattleUI.tutorialTarget(name))
end

---------------------------------------------------------------------------
-- Tonen
---------------------------------------------------------------------------

local function currentText(): (StepText?, string, string, string?)
	local info = STEPS[stepName]
	if not info then
		return nil, "", "", nil
	end
	local picked = info.Picked
	if picked and BattleUI.getSelected() then
		return info, picked.Title, picked.Body, picked.Target
	end
	return info, info.Title, info.Body, info.Target
end

local function placeBubble(info: StepText, target: Rect?)
	local b, canvasFrame = bubble, mainCanvas
	if not (b and canvasFrame and root) then
		return
	end
	local y = BUBBLE_MID
	if info.Small then
		y = BUBBLE_TOP
	elseif target then
		local screenH = (root :: ScreenGui).AbsoluteSize.Y
		y = if target.Y + target.H / 2 > screenH * 0.5 then BUBBLE_TOP else BUBBLE_LOW
	end
	if y ~= bubbleY then
		bubbleY = y
		Hud.place(b, canvasFrame, (W - BUBBLE_W) / 2, y, BUBBLE_W, BUBBLE_H)
	end
end

local function setTexts(title: string, body: string)
	local t = titleText
	if t then
		t:set(title)
	end
	local label = bodyLabel
	if label then
		label.Text = body
	end
end

local function showBubble(info: StepText)
	local b = bubble
	if not b then
		return
	end
	bubbleHidden = false
	b.Visible = true
	UIKit.scale(b).Scale = 0.6
	UIKit.tween(UIKit.scale(b), 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	bubbleToken += 1
	local token = bubbleToken
	local hideAfter = info.Hide
	if hideAfter then
		task.delay(hideAfter, function()
			if token == bubbleToken and bubble then
				bubbleHidden = true
				UIKit.tween(UIKit.scale(bubble :: Frame), 0.15, { Scale = 0 }).Completed:Once(function()
					if token == bubbleToken and bubble then
						(bubble :: Frame).Visible = false
					end
				end)
			end
		end)
	end
end

local function showStep(name: string)
	stepName = name
	pickedShown = nil
	local info, title, body = currentText()
	if not info then
		return
	end
	setTexts(title, body)
	showBubble(info)
	local hint = tapHint
	if hint then
		hint:setVisible(info.Tap == true)
	end
	local tap = catcher
	if tap then
		tap.Visible = info.Tap == true
	end
	Audio.play("UiOpen")
end

local function setDims(visible: boolean, hole: Rect?)
	local gui = root
	if not gui then
		return
	end
	local size = gui.AbsoluteSize
	for _, d in dims do
		d.Visible = visible
	end
	if not visible then
		return
	end
	if not hole then
		dims[1].Position = UDim2.fromOffset(0, 0)
		dims[1].Size = UDim2.fromOffset(size.X, size.Y)
		for i = 2, 4 do
			dims[i].Visible = false
		end
		return
	end
	local x0, y0 = math.max(0, hole.X), math.max(0, hole.Y)
	local x1, y1 = math.min(size.X, hole.X + hole.W), math.min(size.Y, hole.Y + hole.H)
	-- Boven, onder, links, rechts van het gat.
	dims[1].Position = UDim2.fromOffset(0, 0)
	dims[1].Size = UDim2.fromOffset(size.X, y0)
	dims[2].Position = UDim2.fromOffset(0, y1)
	dims[2].Size = UDim2.fromOffset(size.X, math.max(0, size.Y - y1))
	dims[3].Position = UDim2.fromOffset(0, y0)
	dims[3].Size = UDim2.fromOffset(x0, math.max(0, y1 - y0))
	dims[4].Position = UDim2.fromOffset(x1, y0)
	dims[4].Size = UDim2.fromOffset(math.max(0, size.X - x1), math.max(0, y1 - y0))
end

-- Elke frame: gat, ring en stip volgen hun doel (de camera en het scherm kunnen veranderen).
function TutorialUI.step()
	local info, title, body, targetName = currentText()
	if not info then
		return
	end
	-- Kaart gekozen of weer losgelaten: andere tekst en ander doel.
	local picked = info.Picked ~= nil and BattleUI.getSelected() ~= nil
	if info.Picked and picked ~= pickedShown then
		pickedShown = picked
		setTexts(title, body)
		local b = bubble
		if b and b.Visible then
			UIKit.pop(b, 0.92, 0.2)
		end
	end

	local rect = targetRect(targetName)
	local pad = 10 * (Hud.scale / 0.37)
	local hole: Rect? = if rect
		then { X = rect.X - pad, Y = rect.Y - pad, W = rect.W + pad * 2, H = rect.H + pad * 2 }
		else nil
	setDims(info.Dim == true, hole)
	if not bubbleHidden then
		placeBubble(info, hole)
	end

	local t = os.clock()
	local r, dot, rip = ring, pointer, ripple
	if r then
		r.Visible = hole ~= nil and not bubbleHidden
		if hole then
			local grow = math.abs(math.sin(t * 4)) * 6
			r.Position = UDim2.fromOffset(hole.X - grow, hole.Y - grow)
			r.Size = UDim2.fromOffset(hole.W + grow * 2, hole.H + grow * 2)
		end
	end
	-- De "tik hier"-stip alleen waar je echt moet tikken (kaart of veld), niet bij uitleg.
	local tapHere = hole ~= nil and info.Picked ~= nil
	if dot and rip then
		dot.Visible = tapHere
		rip.Visible = tapHere
		if hole and tapHere then
			local cx, cy = hole.X + hole.W / 2, hole.Y + hole.H / 2
			local size = 70 * (Hud.scale / 0.37)
			local bounce = math.abs(math.sin(t * 5)) * size * 0.35
			dot.Position = UDim2.fromOffset(cx, cy - bounce)
			dot.Size = UDim2.fromOffset(size, size)
			local phase = (t % 1)
			rip.Position = UDim2.fromOffset(cx, cy)
			rip.Size = UDim2.fromOffset(size * (1 + phase * 1.6), size * (1 + phase * 1.6))
			local ripStroke = rip:FindFirstChildOfClass("UIStroke")
			if ripStroke then
				ripStroke.Transparency = phase
			end
		end
	end
	local hint = tapHint
	if hint and info.Tap then
		hint:setTransparency(0.15 + math.abs(math.sin(t * 3)) * 0.45)
	end
end

---------------------------------------------------------------------------
-- Koppeling met Main.client
---------------------------------------------------------------------------

-- Nieuw gevecht (elke keer). De uitleg verschijnt pas als de server een tutorial-stap stuurt.
function TutorialUI.start(newOrigin: Vector3)
	origin = newOrigin
	stepIndex = -1
	tapSent = -1
	stepName = ""
	local viewport = mentor
	if viewport then
		CharacterModels.showInViewport(viewport, MENTOR_CARD)
	end
end

function TutorialUI.apply(snapshot: BattleTypes.Snapshot)
	local info = snapshot.tutorial
	if not info or snapshot.phase == "ended" then
		if active then
			TutorialUI.stop()
		end
		return
	end
	-- Waar valt de vijand aan? (voor het oplichtende stuk veld bij "verdedig je toren")
	for _, unit in snapshot.units do
		if unit.side == 2 then
			attackLaneX = if unit.x < ArenaLayout.Width / 2 then ArenaLayout.BridgeXs[1] else ArenaLayout.BridgeXs[2]
			break
		end
	end
	if not active then
		active = true
		local gui = root
		if gui then
			gui.Enabled = true
		end
	end
	BattleUI.setCardLimit(if info.cards >= 4 then nil else info.cards, info.showNext)
	if info.index ~= stepIndex then
		stepIndex = info.index
		showStep(info.step)
	end
end

function TutorialUI.isActive(): boolean
	return active
end

function TutorialUI.stop()
	active = false
	stepIndex = -1
	stepName = ""
	bubbleToken += 1
	local gui = root
	if gui then
		gui.Enabled = false
	end
	local b = bubble
	if b then
		b.Visible = false
	end
	BattleUI.setCardLimit(nil, true)
end

return TutorialUI
