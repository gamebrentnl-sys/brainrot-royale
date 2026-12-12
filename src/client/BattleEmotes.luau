--!strict
-- Emotes tijdens een gevecht (zoals in het genre):
--  * links onderin een emote-knop (tekstballon); tik erop en er klapt een paneel open met je 8 emotes,
--  * tik op een emote: hij verschijnt in een ballon boven je koningstoren, ook bij je tegenstander,
--  * daarna 3 seconden afkoelen (Emotes.Cooldown), de knop is dan half doorzichtig,
--  * in het paneel zit een mute-knop: emotes van je tegenstander verbergen (blijft aan tot je de game verlaat).
-- Op pc opent de E-toets het paneel en kiezen de toetsen 1 tot 8 niet (die zijn voor kaarten), dus klikken.
-- Maten zijn mockup-pixels (1080 breed), net als de rest van de HUD (zie Hud.luau en BattleUI.luau).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local Emotes = require(ReplicatedStorage.Shared.Emotes)
local Audio = require(script.Parent.Audio)
local BattleUI = require(script.Parent.BattleUI)
local EmoteArt = require(script.Parent.EmoteArt)
local Hud = require(script.Parent.Hud)
local ProfileClient = require(script.Parent.ProfileClient)
local UIKit = require(script.Parent.UIKit)

local BattleEmotes = {}

local BOTTOM_Y = 1500 -- het tekenvlak begint op mockup-y 1500 (zelfde als de kaartenbak)
local CANVAS_H = 420
-- Knop links naast de kaartenbak, boven "Volgende".
local BUTTON = { x = 40, y = 1586, w = 128, h = 132 }
-- Paneel boven de bak: 4 x 2 emotes en rechts de mute-knop.
local PANEL = { x = 30, y = 1150, w = 1020, h = 390 }
local SLOT_SIZE, SLOT_PITCH, SLOT_X0, SLOT_Y0 = 158, 178, 64, 1180
-- Ballonnen: hoogte boven de koningstoren (studs) en maat in mockup-pixels.
local BUBBLE_W, BUBBLE_H = 236, 240
local KING_TOP = 13

local sendEmote: (number) -> () = function() end
local canvasFrame: Frame? = nil
local catcher: TextButton? = nil
local panel: Frame? = nil
local button: GuiButton? = nil
local cooldownFill: Frame? = nil
local muteIcon: ImageLabel? = nil
local muteFallback: TextLabel? = nil
local muteText: Hud.Text? = nil
local slotFaces: { GuiObject } = {}
local bubbleLayer: Frame? = nil

local origin = Vector3.zero
local active = false
local panelOpen = false
local muted = false
local readyAt = 0
local shownDeck = ""

type Bubble = { Root: Frame, Face: GuiObject, Tile: Vector2, Token: number }
local bubbles: { [string]: Bubble } = {} -- "me" / "opponent"

----------------------------------------------------------------------------------------------------
-- Onderdelen (met reserve als het emote-plaatje er nog niet is)
----------------------------------------------------------------------------------------------------

local function piece(parent: Instance, name: string, x: number, y: number, w: number, h: number): GuiObject
	if EmoteArt.has() then
		return Hud.image(parent, name, x, y, w, h)
	end
	-- Reserve: simpele vlakken in dezelfde kleuren.
	local colors: { [string]: Color3 } = {
		emotePanel = Color3.fromRGB(63, 71, 184),
		emoteSlot = Color3.fromRGB(200, 205, 242),
		emoteButton = Color3.fromRGB(63, 140, 255),
		emoteBubble = Color3.fromRGB(255, 255, 255),
		muteOff = Color3.fromRGB(106, 216, 74),
		muteOn = Color3.fromRGB(255, 74, 110),
	}
	local f = Hud.frame(parent, name, x, y, w, h)
	f.BackgroundTransparency = 0
	f.BackgroundColor3 = colors[name] or Color3.new(1, 1, 1)
	UIKit.corner(f, UDim.new(0.18, 0))
	UIKit.stroke(f, 3, Color3.fromRGB(20, 17, 46))
	return f
end

local function setMuteLook()
	local icon = muteIcon
	if icon then
		EmoteArt.applyIcon(icon, if muted then "muteOn" else "muteOff")
	end
	local fallback = muteFallback
	if fallback then
		fallback.Text = if muted then "🔇" else "🔊"
		local holder = fallback.Parent
		if holder and holder:IsA("Frame") then
			holder.BackgroundColor3 = if muted then Color3.fromRGB(255, 74, 110) else Color3.fromRGB(106, 216, 74)
		end
	end
	local text = muteText
	if text then
		text:set(if muted then "Uit" else "Aan")
		text:setColor(if muted then Color3.fromRGB(255, 160, 175) else Color3.fromRGB(190, 255, 160))
	end
end

----------------------------------------------------------------------------------------------------
-- Paneel
----------------------------------------------------------------------------------------------------

local function currentDeck(): { string }
	local data = ProfileClient.get()
	if data and type(data.EmoteDeck) == "table" and #data.EmoteDeck > 0 then
		return data.EmoteDeck
	end
	return Emotes.defaultDeck()
end

local function refreshDeck()
	local deck = currentDeck()
	local key = table.concat(deck, ",")
	if key == shownDeck then
		return
	end
	shownDeck = key
	for i, face in slotFaces do
		local id = deck[i]
		face.Visible = id ~= nil
		if id then
			EmoteArt.setFace(face, id)
		end
	end
end

local function setPanel(open: boolean)
	panelOpen = open
	local p = panel
	if p then
		p.Visible = open
		if open then
			refreshDeck()
			UIKit.pop(p, 0.85, 0.22)
			Audio.play("UiOpen")
		end
	end
	local c = catcher
	if c then
		c.Visible = open
	end
end

local function build()
	local canvas = BattleUI.makeCanvas("Emotes", CANVAS_H, 1)
	local column = BattleUI.getColumn()
	if not canvas or not column then
		return
	end
	canvas.ZIndex = 20
	canvasFrame = canvas

	-- Tik naast het paneel = dicht (en die tik gaat niet naar het speelveld).
	local c = Instance.new("TextButton")
	c.Name = "EmoteCatcher"
	c.Text = ""
	c.BackgroundTransparency = 1
	c.Size = UDim2.fromScale(1, 1)
	c.ZIndex = 19
	c.Visible = false
	c:SetAttribute("ClickSound", "None")
	c.Parent = column
	c.Activated:Connect(function()
		setPanel(false)
	end)
	catcher = c

	-- Ballonnen liggen over het hele speelveld (schermpixels, volgen de torens).
	local layer = Instance.new("Frame")
	layer.Name = "EmoteBubbles"
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = 18
	layer.Parent = column
	bubbleLayer = layer

	-- Knop.
	local b = Instance.new("TextButton")
	b.Name = "EmoteButton"
	b.Text = ""
	b.BackgroundTransparency = 1
	b.AutoButtonColor = false
	Hud.place(b, canvas, BUTTON.x, BUTTON.y - BOTTOM_Y, BUTTON.w, BUTTON.h)
	b.ZIndex = 21
	b.Parent = canvas
	local look = piece(b, "emoteButton", 0, 0, BUTTON.w, BUTTON.h)
	look.ZIndex = 21
	if not EmoteArt.has() then
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.8, 0.8)
		t.Position = UDim2.fromScale(0.1, 0.06)
		t.Text = "💬"
		t.TextScaled = true
		t.ZIndex = 22
		t.Parent = look
	end
	-- Afkoelbalkje onder in de knop.
	local fill = Hud.frame(b, "Cooldown", 12, BUTTON.h - 20, BUTTON.w - 24, 10)
	fill.BackgroundTransparency = 0.1
	fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	fill.ZIndex = 23
	fill.Visible = false
	UIKit.corner(fill, UDim.new(1, 0))
	cooldownFill = fill
	b.Activated:Connect(function()
		setPanel(not panelOpen)
	end)
	button = b

	-- Paneel.
	local p = Hud.frame(canvas, "EmotePanel", PANEL.x, PANEL.y - BOTTOM_Y, PANEL.w, PANEL.h)
	p.ZIndex = 24
	p.Visible = false
	p.Active = true
	local back = piece(p, "emotePanel", 0, 0, PANEL.w, PANEL.h)
	back.ZIndex = 24
	for i = 1, Emotes.DeckSize do
		local col, row = (i - 1) % 4, (i - 1) // 4
		local x = SLOT_X0 - PANEL.x + col * SLOT_PITCH
		local y = SLOT_Y0 - PANEL.y + row * (SLOT_SIZE + 16)
		local slot = Instance.new("TextButton")
		slot.Name = `Slot{i}`
		slot.Text = ""
		slot.BackgroundTransparency = 1
		slot.AutoButtonColor = false
		slot.ZIndex = 25
		Hud.place(slot, p, x, y, SLOT_SIZE, SLOT_SIZE)
		slot.Parent = p
		local bg = piece(slot, "emoteSlot", 0, 0, SLOT_SIZE, SLOT_SIZE)
		bg.ZIndex = 25
		local faceHolder = Hud.frame(slot, "FaceHolder", 8, 4, SLOT_SIZE - 16, SLOT_SIZE - 16)
		faceHolder.ZIndex = 26
		slotFaces[i] = EmoteArt.face(faceHolder, "thumbsUp")
		slot.Activated:Connect(function()
			BattleEmotes.send(i)
			UIKit.pop(slot, 1.2, 0.2)
		end)
	end

	-- Mute-knop rechts.
	local mx, my, mw, mh = 812, 46, 140, 146
	local mute = Instance.new("TextButton")
	mute.Name = "Mute"
	mute.Text = ""
	mute.BackgroundTransparency = 1
	mute.AutoButtonColor = false
	mute.ZIndex = 25
	Hud.place(mute, p, mx, my, mw, mh)
	mute.Parent = p
	if EmoteArt.has() then
		local icon = Hud.image(mute, "muteOff", 0, 0, mw, mh)
		icon.ZIndex = 26
		muteIcon = icon
	else
		local holder = piece(mute, "muteOff", 0, 0, mw, mh)
		holder.ZIndex = 26
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.7, 0.7)
		t.Position = UDim2.fromScale(0.15, 0.12)
		t.TextScaled = true
		t.ZIndex = 27
		t.Parent = holder
		muteFallback = t
	end
	local label = Hud.text(p, "Tegenstander", mx + mw / 2, my + mh + 14, 26, { Align = 0.5, Color = Hud.Cream })
	label.Frame.ZIndex = 26
	local state = Hud.text(p, "Aan", mx + mw / 2, my + mh + 50, 34, { Align = 0.5 })
	state.Frame.ZIndex = 26
	muteText = state
	mute.Activated:Connect(function()
		muted = not muted
		setMuteLook()
		UIKit.pop(mute, 1.2, 0.2)
		if muted then
			local opp = bubbles.opponent
			if opp then
				opp.Root.Visible = false
			end
		end
	end)
	setMuteLook()

	-- Op pc: E opent/sluit het paneel.
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not active then
			return
		end
		if input.KeyCode == Enum.KeyCode.E then
			setPanel(not panelOpen)
		end
	end)

	RunService.RenderStepped:Connect(BattleEmotes.step)
end

----------------------------------------------------------------------------------------------------
-- Ballonnen
----------------------------------------------------------------------------------------------------

local function makeBubble(who: string): Bubble?
	local layer = bubbleLayer
	if not layer then
		return nil
	end
	local root = Instance.new("Frame")
	root.Name = `Bubble_{who}`
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.ZIndex = 18
	root.Visible = false
	root.Parent = layer
	Hud.setDesign(root, BUBBLE_W, BUBBLE_H)
	local back = piece(root, "emoteBubble", 0, 0, BUBBLE_W, if EmoteArt.has() then BUBBLE_H else BUBBLE_H - 36)
	back.ZIndex = 18
	local holder = Hud.frame(root, "FaceHolder", 33, 14, 170, 170)
	holder.ZIndex = 19
	local face = EmoteArt.face(holder, "thumbsUp")
	-- Jij onderin (tegel 9, 3), de tegenstander bovenin (tegel 9, 29): het veld is altijd zo gedraaid.
	local tile = if who == "me" then Vector2.new(9, 3) else Vector2.new(9, 29)
	local bubble: Bubble = { Root = root, Face = face, Tile = tile, Token = 0 }
	bubbles[who] = bubble
	return bubble
end

-- Laat emote `emoteId` zien bij "me" of "opponent".
function BattleEmotes.show(who: string, emoteId: string)
	if not active or not Emotes.get(emoteId) then
		return
	end
	if who == "opponent" and muted then
		return
	end
	local bubble = bubbles[who] or makeBubble(who)
	if not bubble then
		return
	end
	local emote = Emotes.get(emoteId)
	EmoteArt.setFace(bubble.Face, emoteId)
	bubble.Token += 1
	local token = bubble.Token
	local root = bubble.Root
	root.Visible = true
	BattleEmotes.step()
	local s = UIKit.scale(root)
	s.Scale = 0.2
	TweenService:Create(s, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	if emote then
		Audio.play(emote.Sound, { volume = 0.8 })
	end
	task.delay(Emotes.ShowTime, function()
		if bubble.Token ~= token then
			return
		end
		local out =
			TweenService:Create(s, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
		out:Play()
		out.Completed:Once(function()
			if bubble.Token == token then
				root.Visible = false
			end
		end)
	end)
end

-- Elke frame: ballonnen boven de torens houden (camera kan bewegen) en het afkoelbalkje bijwerken.
function BattleEmotes.step()
	local layer = bubbleLayer
	local camera = Workspace.CurrentCamera
	if layer and camera and active then
		local layerPos, layerSize = layer.AbsolutePosition, layer.AbsoluteSize
		local scale = Hud.scale * Hud.boost * 0.9
		local w, h = BUBBLE_W * scale, BUBBLE_H * scale
		for who, bubble in bubbles do
			if not bubble.Root.Visible then
				continue
			end
			local world = ArenaLayout.toWorld(origin, bubble.Tile.X, bubble.Tile.Y, KING_TOP)
			local point = camera:WorldToViewportPoint(world)
			-- Viewport-punt naar plek binnen het speelvlak (GuiInset: het vlak negeert die).
			local x = point.X - layerPos.X
			local y = point.Y - layerPos.Y
			if who == "opponent" then
				-- Bovenin: niet tegen de naam of de klok aan.
				y = math.max(y, h + layerSize.Y * 0.09)
			end
			x = math.clamp(x, w / 2 + 4, layerSize.X - w / 2 - 4)
			y = math.clamp(y, h + 4, layerSize.Y * 0.8)
			bubble.Root.Position = UDim2.fromOffset(x, y)
			bubble.Root.Size = UDim2.fromOffset(w, h)
		end
	end

	local fill = cooldownFill
	local b = button
	if fill and b then
		local left = readyAt - os.clock()
		local cooling = left > 0
		fill.Visible = cooling
		if cooling then
			local frac = left / Emotes.Cooldown
			Hud.place(fill, b, 12, BUTTON.h - 20, math.max(10, (BUTTON.w - 24) * frac), 10)
		end
		for _, child in b:GetChildren() do
			if child:IsA("ImageLabel") then
				child.ImageTransparency = if cooling then 0.45 else 0
			elseif child:IsA("Frame") and child.Name == "emoteButton" then
				child.BackgroundTransparency = if cooling then 0.45 else 0
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Publiek
----------------------------------------------------------------------------------------------------

-- `send(plek)` stuurt de emote naar de server.
function BattleEmotes.init(send: (number) -> ())
	sendEmote = send
	build()
end

-- Stuurt emote nummer `slot` uit je emote-deck (doet niets tijdens het afkoelen).
function BattleEmotes.send(slot: number)
	if not active then
		return
	end
	local now = os.clock()
	if now < readyAt then
		Audio.play("CardDeny")
		return
	end
	readyAt = now + Emotes.Cooldown
	setPanel(false)
	sendEmote(slot)
end

function BattleEmotes.start(newOrigin: Vector3)
	origin = newOrigin
	active = true
	readyAt = 0
	setPanel(false)
	local c = canvasFrame
	if c then
		c.Visible = true
	end
	for _, bubble in bubbles do
		bubble.Root.Visible = false
		bubble.Token += 1
	end
end

-- Na het gevecht (terug naar de lobby): alles weg.
function BattleEmotes.stop()
	active = false
	setPanel(false)
	local c = canvasFrame
	if c then
		c.Visible = false
	end
	for _, bubble in bubbles do
		bubble.Root.Visible = false
		bubble.Token += 1
	end
end

return BattleEmotes
