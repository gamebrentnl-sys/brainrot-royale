--!strict
-- Het scherm tijdens een gevecht:
--  * bovenin de tegenstander met zijn kronenteller links en de klok rechts, jouw naam boven je kaarten,
--  * onderin je hand met 4 kaarten (met een 3D-plaatje van het poppetje), de volgende kaart en de Aura-balk,
--  * aftellen, meldingen en het eindscherm.
-- Gemaakt voor een staand telefoonscherm, werkt ook op pc (toetsen 1 tot 4 kiezen een kaart).
-- Alle stijl-bouwstenen (randen, verlopen, knoppen) staan in UIKit.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local CharacterModels = require(script.Parent.CharacterModels)
local UIKit = require(script.Parent.UIKit)
local UIAssets = require(script.Parent.UIAssets)

local BattleUI = {}

-- Deel van het scherm dat de UI inneemt (de camera houdt hier rekening mee).
-- Bovenin staat een smalle strook met namen en klok, op telefoon en pc hetzelfde.
BattleUI.TopFraction = 0.08
BattleUI.BottomFraction = 0.23
-- Het speelveld is altijd 9:16 (staand). Op pc staat het in het midden met donkere zijkanten.
BattleUI.ColumnRatio = 9 / 16
local STRIP_FRACTION = 0.075
local SIDE_MIN_WIDTH = 170
local layoutChanged = Instance.new("BindableEvent")
BattleUI.LayoutChanged = layoutChanged.Event

local C = UIKit.Colors
local F = UIKit.Fonts
local MAX_AURA = GameConfig.Battle.MaxAura

type CardView = {
	Button: TextButton,
	Holder: Frame,
	Glow: Frame,
	FaceGradient: UIGradient,
	FaceStroke: UIStroke,
	Viewport: ViewportFrame,
	Backdrop: UIGradient,
	NameLabel: TextLabel?,
	FrameArt: ImageLabel?,
	CostLabel: TextLabel,
	Dim: Frame,
	Charge: Frame,
	CardId: string,
	Affordable: boolean,
}

local gui: ScreenGui? = nil
local hand: { CardView } = {}
local nextCard: CardView? = nil
local auraFill: Frame? = nil
local auraPartial: Frame? = nil
local auraLabel: TextLabel? = nil
local auraOrb: Frame? = nil
local auraMax: TextLabel? = nil
local timerLabels: { TextLabel } = {}
local doubleBadges: { Frame } = {}
type CrownCounter = { Icon: Frame, Label: TextLabel }
local crownCounters: { { CrownCounter } } = { {}, {} }
local shownCrowns = { 0, 0 }
local bigLabel: TextLabel? = nil
local toastFrame: Frame? = nil
local toastLabel: TextLabel? = nil
local result: {
	Frame: Frame,
	Rays: Frame,
	Title: TextLabel,
	TitleGradient: UIGradient,
	Crowns: { Frame },
	Score: TextLabel,
	Button: TextButton,
}? =
	nil
local blur: BlurEffect? = nil
local timeAlarm: UIStroke? = nil
local alarmOn = false

local selectedIndex: number? = nil
local selectionChanged = Instance.new("BindableEvent")
BattleUI.SelectionChanged = selectionChanged.Event

local lastAura = 0
local lastAuraRate = 0
local lastAuraTime = 0
local lastWholeAura = 0
local lastPhase = ""
local lastDouble = false
local lastSecond = -1

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local function tint(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

---------------------------------------------------------------------------
-- Kaarten
---------------------------------------------------------------------------

-- Kleur van de kaartlijst per zeldzaamheid: grijs, oranje, paars en regenboog.
local function frameColors(color: Color3): ColorSequence
	return ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.25), color:Lerp(Color3.new(0, 0, 0), 0.2))
end
local RARITY_FRAMES: { [string]: ColorSequence } = {
	Common = frameColors(Color3.fromRGB(184, 194, 214)),
	Rare = frameColors(Color3.fromRGB(255, 154, 60)),
	Epic = frameColors(Color3.fromRGB(194, 92, 255)),
	Legendary = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 214, 140)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(150, 235, 255)),
		ColorSequenceKeypoint.new(0.8, Color3.fromRGB(240, 160, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
	}),
}

local function makeCard(parent: Instance, compact: boolean): CardView
	local button = Instance.new("TextButton")
	button.Name = "Card"
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.Parent = parent

	local holder = UIKit.frame(button, "Holder", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))

	-- Gouden gloed achter de kaart als hij gekozen is.
	local glow = UIKit.frame(holder, "Glow", UDim2.new(1, 12, 1, 12), UDim2.fromOffset(-6, -6), C.Gold)
	glow.BackgroundTransparency = 1
	UIKit.corner(glow, 12)

	local shadow = UIKit.frame(holder, "Shadow", UDim2.fromScale(1, 1), UDim2.fromOffset(0, 4), C.Ink)
	shadow.BackgroundTransparency = 0.25
	UIKit.corner(shadow, 8)

	local face = UIKit.frame(holder, "Face", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), C.White)
	face.ZIndex = 2
	UIKit.corner(face, 8)
	local faceStroke = UIKit.stroke(face, UIKit.Style.Stroke)
	local faceGradient = UIKit.gradient(face, C.White, C.White)

	-- Het plaatje vult de hele kaart (binnen een dun lijstje): het poppetje is de kaart, geen naam nodig.
	-- Achter het poppetje een verloop in zijn eigen kleur, onderin donkerder zodat de kosten-gem opvalt.
	local backdrop = UIKit.frame(face, "Backdrop", UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4), C.White)
	backdrop.ZIndex = 3
	UIKit.corner(backdrop, 5)
	local backdropGradient = UIKit.gradient(backdrop, C.White, C.White)
	local floor = UIKit.frame(backdrop, "Floor", UDim2.fromScale(0.9, 0.2), UDim2.fromScale(0.05, 0.66), C.Ink)
	floor.BackgroundTransparency = 0.75
	floor.ZIndex = 3
	UIKit.round(floor)

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Portrait"
	viewport.BorderSizePixel = 0
	viewport.BackgroundTransparency = 1
	viewport.Position = UDim2.new(0, 4, 0, 2)
	viewport.Size = UDim2.new(1, -8, 0.9, 0)
	viewport.ZIndex = 4
	viewport.Parent = face

	local fade = UIKit.frame(face, "Fade", UDim2.new(1, -8, 0.4, -4), UDim2.new(0, 4, 0.6, 0), C.Ink)
	fade.ZIndex = 5
	UIKit.corner(fade, 5)
	local fadeGradient = Instance.new("UIGradient")
	fadeGradient.Rotation = 90
	fadeGradient.Transparency = NumberSequence.new(1, 0.35)
	fadeGradient.Parent = fade

	-- Binnenrandje voor een "ingelijst" gevoel.
	local rim = UIKit.frame(face, "Rim", UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4))
	rim.ZIndex = 6
	UIKit.corner(rim, 5)
	UIKit.stroke(rim, 1.5, C.Ink, 0.4)

	-- Getekende lijst per zeldzaamheid (tweede plaatje); setCard kiest welke.
	local frameArt: ImageLabel? = nil
	if UIAssets.has("frameCommon") then
		frameArt = UIAssets.image(face, "frameCommon", nil, 0.5);
		(frameArt :: ImageLabel).Name = "FrameArt"
		(frameArt :: ImageLabel).ZIndex = 7
		faceStroke.Enabled = false
	end

	local nameLabel: TextLabel? = nil

	-- Paarse Aura-steen met de kosten, half over de onderrand van de kaart (zoals in het genre).
	local gemSize = if compact then 0.36 else 0.26
	local gemPosition = UDim2.fromScale(0.5, 0.97)
	local gem = UIKit.frame(holder, "Gem", UDim2.fromScale(gemSize, gemSize), gemPosition, C.Aura)
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.SizeConstraint = Enum.SizeConstraint.RelativeXX
	gem.Rotation = 45
	gem.ZIndex = 8
	UIKit.corner(gem, 5)
	UIKit.stroke(gem, UIKit.Style.Stroke)
	UIKit.gradient(gem, C.AuraLight, C.Aura, 45)
	UIKit.skin(gem, if UIAssets.has("drop") then "drop" else "gem")
	local costLabel = UIKit.text(holder, "", UDim2.fromScale(gemSize, gemSize), gemPosition, F.Title, 1.5)
	costLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	costLabel.SizeConstraint = Enum.SizeConstraint.RelativeXX
	costLabel.ZIndex = 9
	UIKit.textSize(costLabel, if compact then 11 else 16)

	-- Donker vlak als je te weinig Aura hebt, met een paarse "laadbalk" die omhoog loopt.
	local dim = UIKit.frame(holder, "Dim", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.new(0, 0, 0))
	dim.BackgroundTransparency = 0.5
	dim.ZIndex = 7
	UIKit.corner(dim, 8)
	local charge = UIKit.frame(dim, "Charge", UDim2.fromScale(1, 0), UDim2.fromScale(0, 1), C.Aura)
	charge.AnchorPoint = Vector2.new(0, 1)
	charge.BackgroundTransparency = 0.75
	UIKit.corner(charge, 8)

	return {
		Button = button,
		Holder = holder,
		Glow = glow,
		FaceGradient = faceGradient,
		FaceStroke = faceStroke,
		Viewport = viewport,
		Backdrop = backdropGradient,
		NameLabel = nameLabel,
		FrameArt = frameArt,
		CostLabel = costLabel,
		Dim = dim,
		Charge = charge,
		CardId = "",
		Affordable = true,
	}
end

local function setCard(view: CardView, cardId: string)
	view.CardId = cardId
	local data = Cards.get(cardId)
	if not data then
		view.Viewport:ClearAllChildren()
		view.CostLabel.Text = ""
		local nameLabel = view.NameLabel
		if nameLabel then
			nameLabel.Text = ""
		end
		return
	end
	-- De lijst van de kaart toont de zeldzaamheid (zoals in het genre);
	-- de achtergrond van het plaatje krijgt de eigen kleur van het poppetje.
	view.FaceGradient.Color = RARITY_FRAMES[data.Rarity] or RARITY_FRAMES.Common
	local art = view.FrameArt
	if art then
		UIAssets.apply(art, "frame" .. data.Rarity, 0.5)
	end
	view.Backdrop.Color = ColorSequence.new(tint(data.Color, 0.35), shade(data.Color, 0.25))
	CharacterModels.showInViewport(view.Viewport, cardId)
	view.CostLabel.Text = tostring(data.Cost)
	local nameLabel = view.NameLabel
	if nameLabel then
		nameLabel.Text = data.Name
	end
end

local function setSelected(index: number?)
	if selectedIndex == index then
		return
	end
	selectedIndex = index
	for i, card in hand do
		local isSelected = i == index
		-- Gekozen kaart: 10 px omhoog en iets groter, met een witte rand. Geen gloed.
		card.FaceStroke.Color = if isSelected then C.White else C.Ink
		UIKit.tween(card.Holder, 0.08, {
			Position = if isSelected then UDim2.fromOffset(0, -10) else UDim2.fromScale(0, 0),
		})
		UIKit.tween(UIKit.scale(card.Holder), 0.08, { Scale = if isSelected then 1.08 else 1 })
	end
	selectionChanged:Fire(index)
end

function BattleUI.getSelected(): number?
	return selectedIndex
end

function BattleUI.getSelectedCardId(): string?
	local index = selectedIndex
	if index and hand[index] then
		return hand[index].CardId
	end
	return nil
end

function BattleUI.clearSelection()
	setSelected(nil)
end

function BattleUI.currentAura(): number
	return math.min(MAX_AURA, lastAura + (os.clock() - lastAuraTime) * lastAuraRate)
end

---------------------------------------------------------------------------
-- Meldingen
---------------------------------------------------------------------------

function BattleUI.toast(text: string)
	local frame, l = toastFrame, toastLabel
	if not (frame and l) then
		return
	end
	l.Text = text
	frame.Visible = true
	UIKit.pop(frame, 0.7, 0.25)
	local token = os.clock()
	frame:SetAttribute("Token", token)
	task.delay(1.4, function()
		if frame:GetAttribute("Token") == token then
			frame.Visible = false
		end
	end)
end

-- Grote tekst midden in beeld die even opploft (aftellen, "VECHT!", "2x AURA!").
local function banner(text: string, color: Color3, duration: number?)
	local big = bigLabel
	if not big then
		return
	end
	big.Text = text
	big.TextColor3 = color
	big.TextTransparency = 0
	big.Visible = true
	UIKit.pop(big, 2.2, 0.35)
	local token = os.clock()
	big:SetAttribute("Token", token)
	if duration then
		task.delay(duration, function()
			if big:GetAttribute("Token") == token then
				UIKit.tween(big, 0.2, { TextTransparency = 1 }).Completed:Once(function()
					if big:GetAttribute("Token") == token then
						big.Visible = false
					end
				end)
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Opbouw van het scherm
---------------------------------------------------------------------------

-- Naambordje: klein donker vlakje (zelfde stijl als de klok) met links een streep in de teamkleur,
-- de naam in de teamkleur en daaronder een kroontje met het aantal gewonnen kronen.
local function playerCard(parent: Instance, side: number, position: UDim2)
	local team = GameConfig.TeamColors[side]
	local plate = UIKit.hudBox(parent, if side == 1 then "You" else "Opponent", UDim2.fromOffset(96, 50), position)
	local stripe = UIKit.frame(plate, "Stripe", UDim2.new(0, 3, 1, -12), UDim2.fromOffset(5, 6), team)
	stripe.ZIndex = 2
	UIKit.corner(stripe, 2)
	local name = UIKit.text(
		plate,
		if side == 1 then "Jij" else "Bot",
		UDim2.new(1, -18, 0, 18),
		UDim2.fromOffset(13, 5),
		F.Title,
		1.5
	)
	UIKit.textSize(name, 16)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextColor3 = tint(team, 0.45)
	name.ZIndex = 2

	local icon = UIKit.crown(plate, UDim2.fromOffset(18, 18), UDim2.fromOffset(12, 27))
	icon.ZIndex = 2
	UIKit.setCrown(icon, true)
	local count = UIKit.text(plate, "0", UDim2.fromOffset(30, 16), UDim2.fromOffset(34, 28), F.Title, 1.5)
	UIKit.textSize(count, 16)
	count.TextXAlignment = Enum.TextXAlignment.Left
	count.ZIndex = 2
	table.insert(crownCounters[side], { Icon = icon, Label = count })
end

-- Klok: donker vlakje met klein label "Tijd" in oranje-goud en de tijd groot eronder.
local function timerCard(parent: Instance, position: UDim2)
	local box = UIKit.hudBox(parent, "Clock", UDim2.fromOffset(80, 50), position)
	box.AnchorPoint = Vector2.new(1, 0)
	local small = UIKit.text(box, "Tijd", UDim2.new(1, -16, 0, 13), UDim2.fromOffset(8, 5), F.Body, 1)
	UIKit.textSize(small, 11)
	small.TextXAlignment = Enum.TextXAlignment.Right
	small.TextColor3 = Color3.fromRGB(255, 182, 72)
	small.ZIndex = 2
	local timer = UIKit.text(box, "3:00", UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 19), F.Title, 1.5)
	UIKit.textSize(timer, 24)
	timer.TextXAlignment = Enum.TextXAlignment.Right
	timer.ZIndex = 2
	table.insert(timerLabels, timer)
end

-- Rond Aura-icoon van 32 px met "x2", links naast de klok.
local function doubleBadge(parent: Instance, position: UDim2)
	local badge = UIKit.frame(parent, "DoubleAura", UDim2.fromOffset(32, 32), position, C.White)
	badge.AnchorPoint = Vector2.new(1, 0.5)
	badge.Visible = false
	badge.ZIndex = 3
	UIKit.round(badge)
	UIKit.stroke(badge, 2)
	UIKit.gradient(badge, C.AuraLight, Color3.fromRGB(120, 36, 190))
	local rim = UIKit.frame(badge, "Rim", UDim2.new(1, -4, 1, -4), UDim2.fromOffset(2, 2))
	rim.ZIndex = 4
	UIKit.round(rim)
	UIKit.stroke(rim, 1, C.White, 0.55)
	UIKit.skin(badge, "orb")
	local l = UIKit.text(badge, "x2", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), F.Title, 1.5)
	UIKit.textSize(l, 14)
	l.ZIndex = 5
	table.insert(doubleBadges, badge)
end

-- Bovenin het speelveld (telefoon én pc): een zachte donkere waas met links de tegenstander en rechts
-- de klok, elk 8 px van de rand. Jouw naam staat linksonder, net boven je kaarten.
local function buildTopStrip(column: Frame): Frame
	local strip = UIKit.frame(column, "TopHud", UDim2.fromScale(1, STRIP_FRACTION), UDim2.fromScale(0, 0), C.Ink)
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(0.6, 1)
	fade.Parent = strip
	playerCard(strip, 2, UDim2.fromOffset(8, 8))
	timerCard(strip, UDim2.new(1, -8, 0, 8))
	doubleBadge(strip, UDim2.new(1, -94, 0, 33))
	playerCard(strip, 1, UDim2.new(0, 8, (1 - BattleUI.BottomFraction) / STRIP_FRACTION, -58))
	return strip
end

local function buildBottomPanel(root: Frame, onCardPressed: (number) -> ())
	local panel = UIKit.frame(root, "Hand", UDim2.fromScale(1, BattleUI.BottomFraction), UDim2.fromScale(0, 1), C.White)
	panel.AnchorPoint = Vector2.new(0, 1)
	UIKit.gradient(panel, Color3.fromRGB(81, 70, 200), Color3.fromRGB(45, 39, 128))

	-- Zachte schaduw boven het paneel, zodat de arena er "achter" lijkt te liggen.
	local shadeFrame = UIKit.frame(panel, "Shade", UDim2.new(1, 0, 0, 20), UDim2.new(0, 0, 0, -20), C.Ink)
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(1, 0.55)
	fade.Parent = shadeFrame
	-- Eén lichte bovenrand van 2 px, verder vlak.
	local edgeLight =
		UIKit.frame(panel, "EdgeLight", UDim2.new(1, 0, 0, 2), UDim2.fromScale(0, 0), Color3.fromRGB(157, 148, 255))
	edgeLight.ZIndex = 2

	local content = UIKit.frame(panel, "Content", UDim2.fromScale(0.97, 0.9), UDim2.fromScale(0.5, 0.52))
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	UIKit.aspect(content, 2.5)

	-- Volgende kaart: klein (60%), links naast de vier kaarten, met een klein label erboven.
	local nextSlot = UIKit.frame(content, "Next", UDim2.fromScale(0.11, 0.5), UDim2.fromScale(0.005, 0.24))
	local nextTitle = UIKit.text(nextSlot, "Volgende", UDim2.new(1.3, 0, 0, 13), UDim2.new(-0.15, 0, 0, -16), F.Body, 1)
	UIKit.textSize(nextTitle, 11)
	nextTitle.TextColor3 = Color3.fromRGB(255, 182, 72)
	local nextHolder = UIKit.frame(nextSlot, "Holder", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	UIKit.aspect(nextHolder, 0.8)
	local preview = makeCard(nextHolder, true)
	preview.Button.Active = false
	preview.Dim.Visible = false
	nextCard = preview

	-- De 4 kaarten in je hand.
	local row = UIKit.frame(content, "Row", UDim2.fromScale(0.86, 0.74), UDim2.fromScale(0.135, 0.02))
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Padding = UDim.new(0.02, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	for i = 1, GameConfig.Battle.HandSize do
		local slot = UIKit.frame(row, `Slot{i}`, UDim2.fromScale(0.235, 1), UDim2.fromScale(0, 0))
		slot.LayoutOrder = i
		UIKit.aspect(slot, 0.8)
		-- Verzonken vakje waar de kaart in ligt.
		local socket = UIKit.frame(slot, "Socket", UDim2.new(1, 4, 1, 4), UDim2.fromOffset(-2, 0), Color3.new(0, 0, 0))
		socket.BackgroundTransparency = 0.7
		UIKit.corner(socket, 8)
		local view = makeCard(slot, false)
		-- Kaarten hebben hun eigen geluid (CardSelect via SelectionChanged), geen klik.
		view.Button:SetAttribute("ClickSound", "None")
		view.Button.Activated:Connect(function()
			onCardPressed(i)
		end)
		hand[i] = view
	end

	-- Aura-balk: dun (16 px), tien vakjes, druppel met het getal links en "Max 10" als hij vol is.
	local auraRow = UIKit.frame(content, "AuraRow", UDim2.fromScale(1, 0.17), UDim2.fromScale(0, 0.82))

	local track = UIKit.frame(
		auraRow,
		"Track",
		UDim2.new(0.86, 0, 0, 16),
		UDim2.fromScale(0.135, 0.5),
		Color3.fromRGB(42, 24, 64)
	)
	track.AnchorPoint = Vector2.new(0, 0.5)
	UIKit.corner(track, 3)
	UIKit.stroke(track, 1)

	local partial = UIKit.frame(track, "Partial", UDim2.fromScale(0.5, 1), UDim2.fromScale(0, 0), C.AuraLight)
	partial.BackgroundTransparency = 0.7
	partial.ZIndex = 2
	UIKit.corner(partial, 3)
	auraPartial = partial

	local fill = UIKit.frame(track, "Fill", UDim2.fromScale(0.5, 1), UDim2.fromScale(0, 0), C.White)
	fill.ZIndex = 3
	UIKit.corner(fill, 3)
	-- Effen vulling met een lichtere bovenste 35% (harde overgang, geen glans).
	local fillGradient = Instance.new("UIGradient")
	fillGradient.Rotation = 90
	fillGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 155, 255)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(244, 155, 255)),
		ColorSequenceKeypoint.new(0.351, Color3.fromRGB(224, 92, 245)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(224, 92, 245)),
	})
	fillGradient.Parent = fill
	auraFill = fill

	for i = 1, MAX_AURA - 1 do
		local divider =
			UIKit.frame(track, "Divider", UDim2.new(0, 1, 1, 0), UDim2.new(i / MAX_AURA, 0, 0, 0), Color3.new(0, 0, 0))
		divider.BackgroundTransparency = 0.6
		divider.ZIndex = 5
	end

	local maxLabel = UIKit.text(track, "Max 10", UDim2.new(1, -8, 1, 0), UDim2.fromOffset(0, 0), F.Body, 1)
	UIKit.textSize(maxLabel, 10)
	maxLabel.TextXAlignment = Enum.TextXAlignment.Right
	maxLabel.ZIndex = 6
	maxLabel.Visible = false
	auraMax = maxLabel

	-- Aura-steen van 40 px links van de balk (zelfde vorm als de kosten op de kaarten), met het getal erop.
	local orb = UIKit.frame(auraRow, "Orb", UDim2.fromOffset(30, 30), UDim2.fromScale(0.07, 0.5), C.White)
	orb.AnchorPoint = Vector2.new(0.5, 0.5)
	orb.Rotation = 45
	orb.ZIndex = 6
	UIKit.corner(orb, UIKit.Style.Radius)
	UIKit.stroke(orb, 1.5)
	UIKit.gradient(orb, C.AuraLight, Color3.fromRGB(120, 30, 200), 45)
	if UIKit.skin(orb, if UIAssets.has("drop") then "drop" else "gem") then
		orb.Size = UDim2.fromOffset(40, 40)
	end
	local l = UIKit.text(auraRow, "5", UDim2.fromOffset(40, 40), UDim2.fromScale(0.07, 0.5), F.Title, 2)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.ZIndex = 8
	UIKit.textSize(l, 20)
	auraLabel = l
	auraOrb = orb
end

local function buildOverlays(root: ScreenGui, column: Frame, onRematch: () -> ())
	local big = UIKit.text(column, "", UDim2.fromScale(0.9, 0.12), UDim2.fromScale(0.5, 0.4), F.Title, 3)
	big.AnchorPoint = Vector2.new(0.5, 0.5)
	big.Visible = false
	big.ZIndex = 15
	bigLabel = big

	local toast = UIKit.frame(
		column,
		"Toast",
		UDim2.fromScale(0.62, 0.05),
		UDim2.fromScale(0.5, 1 - BattleUI.BottomFraction - 0.035),
		C.Ink
	)
	toast.AnchorPoint = Vector2.new(0.5, 1)
	toast.BackgroundTransparency = 0.15
	toast.Visible = false
	toast.ZIndex = 15
	UIKit.round(toast)
	UIKit.stroke(toast, 2, C.Gold, 0.3)
	local toastSize = Instance.new("UISizeConstraint")
	toastSize.MaxSize = Vector2.new(460, 52)
	toastSize.Parent = toast
	local toastText = UIKit.text(toast, "", UDim2.fromScale(0.9, 0.7), UDim2.fromScale(0.05, 0.15), F.Body, 1.5)
	toastText.TextColor3 = C.Gold
	toastFrame = toast
	toastLabel = toastText

	-- Eindscherm.
	local frame = UIKit.frame(root, "Result", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.new(0, 0, 0))
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.ZIndex = 20
	frame.Active = true

	local rays = UIKit.frame(frame, "Rays", UDim2.fromScale(1.2, 1.2), UDim2.fromScale(0.5, 0.3))
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.SizeConstraint = Enum.SizeConstraint.RelativeXX
	for i = 0, 11 do
		local holder = UIKit.frame(rays, "Ray", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
		holder.Rotation = i * 30
		local beam = UIKit.frame(holder, "Beam", UDim2.fromScale(0.08, 0.5), UDim2.fromScale(0.46, 0), C.White)
		local beamFade = Instance.new("UIGradient")
		beamFade.Rotation = 90
		beamFade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.6, 0.7),
			NumberSequenceKeypoint.new(1, 0.85),
		})
		beamFade.Parent = beam
	end

	local title = UIKit.text(frame, "", UDim2.fromScale(0.92, 0.11), UDim2.fromScale(0.5, 0.24), F.Title, 4)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	local titleGradient = UIKit.gradient(title, C.Gold, C.GoldDark)

	local crownRow = UIKit.frame(frame, "Crowns", UDim2.fromScale(0.6, 0.1), UDim2.fromScale(0.5, 0.37))
	crownRow.AnchorPoint = Vector2.new(0.5, 0.5)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0.03, 0)
	layout.Parent = crownRow
	local crowns: { Frame } = {}
	for i = 1, 3 do
		local crown = UIKit.crown(crownRow, UDim2.fromScale(0.3, 1), UDim2.fromScale(0, 0))
		crown.LayoutOrder = i
		crowns[i] = crown
	end

	local score = UIKit.text(frame, "", UDim2.fromScale(0.8, 0.05), UDim2.fromScale(0.5, 0.47), F.Body, 2)
	score.AnchorPoint = Vector2.new(0.5, 0.5)

	-- Terug naar de lobby (daar zie je je nieuwe trofeeën en kist).
	local button = UIKit.button(frame, "OK", C.Green, C.GreenDark)
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.82)
	button.Size = UDim2.fromScale(0.5, 0.09)
	UIKit.aspect(button, 3.4)
	button.Activated:Connect(function()
		frame.Visible = false
		onRematch()
	end)

	result = {
		Frame = frame,
		Rays = rays,
		Title = title,
		TitleGradient = titleGradient,
		Crowns = crowns,
		Score = score,
		Button = button,
	}
end

function BattleUI.init(playerGui: PlayerGui, onRematch: () -> ())
	local root = Instance.new("ScreenGui")
	root.Name = "BattleUI"
	root.ResetOnSpawn = false
	root.IgnoreGuiInset = true
	root.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui = root

	-- Vignet: de randen van het beeld worden donkerder, zodat je oog naar de arena gaat.
	local vignette = UIKit.frame(root, "Vignette", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	vignette.Active = false
	for _, rotation in { 0, 90, 180, 270 } do
		local edge = UIKit.frame(vignette, "Edge", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.new(0, 0, 0))
		local fade = Instance.new("UIGradient")
		fade.Rotation = rotation
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.22, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = edge
	end

	-- Staande 9:16-"kolom" in het midden: op een telefoon het hele scherm, op pc een staand vlak
	-- met zijpanelen ernaast. Alles wat met het gevecht te maken heeft staat in deze kolom.
	local column = UIKit.frame(root, "Column", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0))
	column.AnchorPoint = Vector2.new(0.5, 0)
	-- Op pc staat er naast het veld geen UI (zoals in het genre): de zijkanten worden alleen donkerder,
	-- naar buiten toe het meest, met een zachte schaduw van 24 px langs het speelveld.
	local shades: { Frame } = {}
	for i = 1, 2 do
		local sideShade = UIKit.frame(root, "SideShade", UDim2.fromScale(0, 1), UDim2.fromScale(0, 0), C.Ink)
		local fade = Instance.new("UIGradient")
		fade.Rotation = if i == 1 then 0 else 180
		fade.Transparency = NumberSequence.new(0.15, 0.4)
		fade.Parent = sideShade
		local edge = UIKit.frame(sideShade, "EdgeShadow", UDim2.new(0, 24, 1, 0), UDim2.fromScale(0, 0), C.Ink)
		edge.Position = if i == 1 then UDim2.new(1, -24, 0, 0) else UDim2.fromScale(0, 0)
		local edgeFade = Instance.new("UIGradient")
		edgeFade.Rotation = if i == 1 then 180 else 0
		edgeFade.Transparency = NumberSequence.new(0.5, 1)
		edgeFade.Parent = edge
		shades[i] = sideShade
	end
	local strip = buildTopStrip(column)

	local function fitColumn()
		local size = root.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		local columnWidth = math.min(size.X, size.Y * BattleUI.ColumnRatio)
		local spare = (size.X - columnWidth) / 2
		local wide = spare >= SIDE_MIN_WIDTH
		column.Size = UDim2.new(0, columnWidth, 1, 0)
		strip.Visible = true
		shades[1].Visible = spare > 0
		shades[2].Visible = spare > 0
		shades[1].Size = UDim2.new(0, spare, 1, 0)
		shades[2].Size = UDim2.new(0, spare, 1, 0)
		shades[2].Position = UDim2.new(1, -spare, 0, 0)
		local top = STRIP_FRACTION + 0.005
		if top ~= BattleUI.TopFraction or wide ~= (BattleUI :: any).Wide then
			BattleUI.TopFraction = top;
			(BattleUI :: any).Wide = wide
			layoutChanged:Fire()
		end
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitColumn)

	-- Rode rand rond het speelveld als de tijd bijna op is (of in overtime).
	local alarm = UIKit.frame(column, "TimeAlarm", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	alarm.ZIndex = 1
	local alarmStroke = UIKit.stroke(alarm, 10, Color3.fromRGB(255, 50, 60), 1)
	alarmStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	timeAlarm = alarmStroke

	buildBottomPanel(column, function(index)
		if selectedIndex == index then
			setSelected(nil)
		else
			setSelected(index)
		end
	end)
	buildOverlays(root, column, onRematch)
	root.Parent = playerGui
	fitColumn()

	local b = Lighting:FindFirstChild("BattleBlur")
	if not (b and b:IsA("BlurEffect")) then
		local created = Instance.new("BlurEffect")
		created.Name = "BattleBlur"
		created.Size = 0
		created.Parent = Lighting
		b = created
	end
	blur = b :: BlurEffect

	-- Op pc: toetsen 1 t/m 4 kiezen een kaart, Escape annuleert.
	local keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four }
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		for i, key in keys do
			if input.KeyCode == key then
				setSelected(if selectedIndex == i then nil else i)
			end
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			setSelected(nil)
		end
	end)

	-- Elke frame: Aura-balk vloeiend bijwerken, kaarten grijs/kleur, stralen op het eindscherm laten draaien.
	RunService.RenderStepped:Connect(function(dt: number)
		local aura = BattleUI.currentAura()
		local whole = math.floor(aura)
		local fill, partial = auraFill, auraPartial
		if fill and partial then
			fill.Size = UDim2.fromScale(whole / MAX_AURA, 1)
			partial.Size = UDim2.fromScale(math.clamp(aura / MAX_AURA, 0, 1), 1)
		end
		local l, orb = auraLabel, auraOrb
		if l and orb then
			l.Text = tostring(whole)
			if whole > lastWholeAura then
				UIKit.pop(orb, 1.25, 0.25)
				UIKit.pop(l, 1.3, 0.25)
			end
			-- Volle Aura: de bol pulseert om je eraan te herinneren een kaart te spelen.
			if whole >= MAX_AURA then
				UIKit.scale(orb).Scale = 1 + math.sin(os.clock() * 8) * 0.06
			end
			if fill then
				-- Het verloop zit in een UIGradient; de achtergrondkleur kleurt dat alleen bij (wit = normaal).
				-- Bij dubbele Aura wordt de vulling goudroze.
				local base = if lastDouble then Color3.fromRGB(255, 214, 170) else C.White
				fill.BackgroundColor3 = if whole >= MAX_AURA
					then base:Lerp(Color3.fromRGB(255, 200, 255), 0.5 + math.sin(os.clock() * 8) * 0.5)
					else base
			end
			local maxLabel = auraMax
			if maxLabel then
				maxLabel.Visible = whole >= MAX_AURA
			end
		end
		lastWholeAura = whole

		for _, card in hand do
			local data = Cards.get(card.CardId)
			local affordable = data == nil or data.Cost <= aura
			card.Dim.Visible = not affordable
			-- Te duur: plaatje grijzer en de kosten rood.
			card.Viewport.ImageColor3 = if affordable then C.White else Color3.fromRGB(150, 150, 160)
			card.CostLabel.TextColor3 = if affordable then C.White else Color3.fromRGB(255, 120, 120)
			if data and not affordable then
				card.Charge.Size = UDim2.fromScale(1, math.clamp(aura / data.Cost, 0, 1))
			end
			if affordable and not card.Affordable then
				UIKit.pop(card.Button, 1.1, 0.25)
			end
			card.Affordable = affordable
		end

		local alarm = timeAlarm
		if alarm then
			alarm.Transparency = if alarmOn then 0.35 + math.abs(math.sin(os.clock() * 4)) * 0.6 else 1
		end

		local r = result
		if r and r.Frame.Visible then
			r.Rays.Rotation += dt * 10
		end
	end)
end

local function formatTime(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function setCrowns(side: number, count: number)
	for _, counter in crownCounters[side] do
		-- De pop-animatie komt van de kroon die erheen vliegt (flyCrown).
		counter.Label.Text = tostring(count)
	end
	shownCrowns[side] = count
end

-- Kroon vliegt van een gevallen toren (plek in de wereld) naar de kronenteller van `side`.
function BattleUI.flyCrown(worldPosition: Vector3, side: number)
	local root, camera = gui, workspace.CurrentCamera
	local counter = crownCounters[side][1]
	if not (root and camera and counter) then
		return
	end
	local point, onScreen = camera:WorldToViewportPoint(worldPosition)
	local start = if onScreen then Vector2.new(point.X, point.Y) else root.AbsoluteSize / 2
	local target = counter.Icon.AbsolutePosition + counter.Icon.AbsoluteSize / 2
	local crown = UIKit.crown(root, UDim2.fromOffset(56, 56), UDim2.fromOffset(start.X, start.Y))
	crown.AnchorPoint = Vector2.new(0.5, 0.5)
	crown.ZIndex = 18
	UIKit.setCrown(crown, true)
	UIKit.pop(crown, 0.2, 0.35)
	task.delay(0.45, function()
		UIKit.tween(crown, 0.5, {
			Position = UDim2.fromOffset(target.X, target.Y),
			Size = UDim2.fromOffset(18, 18),
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed
			:Once(function()
				crown:Destroy()
				UIKit.pop(counter.Icon, 2, 0.4)
				UIKit.pop(counter.Label, 1.8, 0.4)
			end)
	end)
end

-- Kleine "-3" die bij de Aura-steen omhoog zweeft als je Aura uitgeeft.
local function spendPopup(amount: number)
	local orb = auraOrb
	if not orb then
		return
	end
	local row = orb.Parent :: Instance
	local l =
		UIKit.text(row, `-{amount}`, UDim2.fromOffset(40, 20), orb.Position + UDim2.fromOffset(0, -26), F.Title, 1.5)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.ZIndex = 9
	l.TextColor3 = C.AuraLight
	UIKit.textSize(l, 18)
	UIKit.tween(l, 0.7, { Position = orb.Position + UDim2.fromOffset(0, -56), TextTransparency = 1 })
	task.delay(0.75, function()
		l:Destroy()
	end)
end

-- Nieuwe kaart in de hand: schuift vanuit het "volgende"-vakje naar zijn plek.
local function slideIn(card: CardView)
	local preview = nextCard
	if not preview then
		UIKit.pop(card.Button, 0.3, 0.35)
		return
	end
	local delta = preview.Holder.AbsolutePosition - card.Holder.AbsolutePosition
	card.Holder.Position = UDim2.fromOffset(delta.X, delta.Y)
	UIKit.scale(card.Holder).Scale = 0.6
	UIKit.tween(card.Holder, 0.25, { Position = UDim2.fromScale(0, 0) }, Enum.EasingStyle.Back)
	UIKit.tween(UIKit.scale(card.Holder), 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
end

function BattleUI.update(snapshot: BattleTypes.Snapshot)
	local before = BattleUI.currentAura()
	if lastAuraTime > 0 and snapshot.phase ~= "countdown" and snapshot.aura < before - 0.9 then
		spendPopup(math.floor(before - snapshot.aura + 0.5))
	end
	lastAura = snapshot.aura
	lastAuraRate = snapshot.auraRate
	lastAuraTime = os.clock()

	for i, card in hand do
		local id = snapshot.hand[i] or ""
		if card.CardId ~= id then
			local wasEmpty = card.CardId == ""
			setCard(card, id)
			-- Nieuwe kaart op deze plek: selectie vervalt en de kaart ploft erin.
			if selectedIndex == i then
				setSelected(nil)
			end
			if not wasEmpty then
				slideIn(card)
			end
		end
	end
	local preview = nextCard
	if preview and preview.CardId ~= snapshot.nextCard then
		setCard(preview, snapshot.nextCard)
		UIKit.pop(preview.Button, 0.5, 0.3)
	end

	local seconds = if snapshot.phase == "countdown" then GameConfig.Battle.MatchTime else snapshot.timeLeft
	local urgent = snapshot.phase == "overtime" or (snapshot.phase == "battle" and snapshot.timeLeft <= 10)
	alarmOn = urgent and snapshot.timeLeft <= 10
	local second = math.ceil(snapshot.timeLeft)
	for _, timer in timerLabels do
		timer.Text = formatTime(seconds)
		timer.TextColor3 = if urgent then Color3.fromRGB(255, 110, 110) else C.White
		if urgent and second ~= lastSecond and snapshot.timeLeft <= 10 then
			UIKit.pop(timer, 1.35, 0.3)
		end
	end
	-- Laatste tien seconden: groot aftellen midden in beeld, half doorzichtig zodat je het veld blijft zien.
	if urgent and second ~= lastSecond and snapshot.timeLeft <= 10 and second > 0 then
		banner(tostring(second), Color3.fromRGB(255, 120, 120), 0.7)
		local big = bigLabel
		if big then
			big.TextTransparency = 0.35
		end
	end
	lastSecond = second

	for _, badge in doubleBadges do
		badge.Visible = snapshot.doubleAura
		if snapshot.doubleAura and not lastDouble then
			UIKit.pop(badge, 2, 0.4)
		end
	end
	if snapshot.doubleAura and not lastDouble and snapshot.phase == "battle" then
		banner("2x AURA!", C.AuraLight, 1.4)
	end
	lastDouble = snapshot.doubleAura

	for side = 1, 2 do
		local count = snapshot.crowns[side] or 0
		if count ~= shownCrowns[side] then
			setCrowns(side, count)
		end
	end

	if snapshot.phase == "countdown" then
		local n = math.max(1, math.ceil(snapshot.timeLeft))
		local big = bigLabel
		if big and (big.Text ~= tostring(n) or not big.Visible) then
			banner(tostring(n), C.White)
		end
	elseif snapshot.phase == "battle" and lastPhase == "countdown" then
		banner("VECHT!", C.Gold, 0.9)
	elseif snapshot.phase == "overtime" and lastPhase == "battle" then
		banner("OVERTIME!", Color3.fromRGB(255, 120, 90), 1.5)
	end
	if snapshot.phase == "ended" then
		setSelected(nil)
		alarmOn = false
	end
	lastPhase = snapshot.phase
end

function BattleUI.showStart()
	local r = result
	if r then
		r.Frame.Visible = false
	end
	local b = blur
	if b then
		UIKit.tween(b, 0.3, { Size = 0 })
	end
	lastPhase = ""
	lastDouble = false
	shownCrowns = { 0, 0 }
	setCrowns(1, 0)
	setCrowns(2, 0)
	setSelected(nil)
end

function BattleUI.showResult(outcome: string, crowns: { number })
	local r = result
	if not r then
		return
	end
	local big = bigLabel
	if big then
		big.Visible = false
	end

	local mine, theirs = crowns[1] or 0, crowns[2] or 0
	if outcome == "win" then
		r.Title.Text = "GEWONNEN!"
		r.TitleGradient.Color = ColorSequence.new(Color3.fromRGB(255, 240, 120), C.GoldDark)
	elseif outcome == "lose" then
		r.Title.Text = "VERLOREN"
		r.TitleGradient.Color = ColorSequence.new(Color3.fromRGB(255, 150, 150), Color3.fromRGB(200, 50, 70))
	else
		r.Title.Text = "GELIJKSPEL"
		r.TitleGradient.Color = ColorSequence.new(Color3.fromRGB(220, 235, 255), Color3.fromRGB(120, 160, 230))
	end
	r.Score.Text = `Jij {mine}  -  {theirs} Bot`

	-- Opbouw: donker scherm, titel ploft erin, kronen één voor één, dan de knop.
	r.Frame.Visible = true
	r.Frame.BackgroundTransparency = 1
	UIKit.tween(r.Frame, 0.4, { BackgroundTransparency = 0.4 })
	local b = blur
	if b then
		UIKit.tween(b, 0.4, { Size = 14 })
	end
	for _, ray in r.Rays:GetChildren() do
		local beam = ray:FindFirstChild("Beam")
		if beam and beam:IsA("Frame") then
			beam.BackgroundColor3 = if outcome == "win" then C.Gold else Color3.fromRGB(160, 170, 210)
		end
	end
	UIKit.pop(r.Title, 2.6, 0.5)
	for i, crown in r.Crowns do
		UIKit.setCrown(crown, false)
		if i <= mine then
			task.delay(0.35 + i * 0.3, function()
				UIKit.setCrown(crown, true)
				UIKit.pop(crown, 2.4, 0.4)
			end)
		end
	end
	r.Score.TextTransparency = 1
	task.delay(0.4, function()
		UIKit.tween(r.Score, 0.3, { TextTransparency = 0 })
	end)
	r.Button.Visible = false
	task.delay(0.6 + mine * 0.3, function()
		r.Button.Visible = true
		UIKit.pop(r.Button, 0.4, 0.4)
	end)
end

function BattleUI.getGui(): ScreenGui?
	return gui
end

return BattleUI
