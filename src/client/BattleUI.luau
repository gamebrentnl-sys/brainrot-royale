--!strict
-- Het scherm tijdens een gevecht, volgens de goedgekeurde mockup v2 (1080x1920, zie tools/ui_v3):
--  * linksboven de tegenstander (schildje met level, naam, arena), rechtsboven de klok tegen de rand,
--    daaronder een schuine Aura-druppel "x2" bij dubbele Aura, rechts bij de rivier de kronentellers,
--  * onderin de bak met 4 kaarten, de Aura-balk en linksonder los de volgende kaart,
--  * aftellen, meldingen en het eindscherm.
-- Alle maten zijn mockup-pixels (zie Hud.luau). Alle tekst en vlakken komen uit ui_atlas3.png.
-- Werkt op telefoon (staand) en pc (toetsen 1 tot 4 kiezen een kaart).

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local CharacterModels = require(script.Parent.CharacterModels)
local Hud = require(script.Parent.Hud)
local UIKit = require(script.Parent.UIKit)

local BattleUI = {}

-- Deel van het scherm dat de UI bedekt (de camera houdt hier rekening mee).
-- Bovenin liggen naam en klok óver de arena (zoals in het genre), onderin de kaartenbak.
BattleUI.TopFraction = 0.02
BattleUI.BottomFraction = 0.17
-- Het speelveld is altijd 9:16 (staand). Op pc staat het in het midden met donkere zijkanten.
BattleUI.ColumnRatio = 9 / 16
local layoutChanged = Instance.new("BindableEvent")
BattleUI.LayoutChanged = layoutChanged.Event

local C = UIKit.Colors
local F = UIKit.Fonts
local MAX_AURA = GameConfig.Battle.MaxAura

-- Ontwerpmaten (mockup-pixels).
local W = 1080
local TOP_H = 260 -- bovenstrook: y 0..260 van de mockup
local BOTTOM_Y = 1500 -- onderstrook: y 1500..1920 van de mockup
local BOTTOM_H = 420
local CARD_W, CARD_H = 187, 238
local CARD_X0, CARD_PITCH, CARD_Y = 248, 205, 1600 - BOTTOM_Y
local SELECT_LIFT = 40

local RED_TEXT = Color3.fromRGB(255, 79, 152)
local PINK = Color3.fromRGB(255, 200, 251)

-- Zeldzaamheidsstreepje boven op de kaart (onze eigen twist): licht naar donker.
local RARITY_STRIP: { [string]: { Color3 } } = {
	Common = { Color3.fromRGB(233, 238, 248), Color3.fromRGB(154, 166, 196) },
	Rare = { Color3.fromRGB(255, 192, 102), Color3.fromRGB(255, 122, 26) },
	Epic = { Color3.fromRGB(229, 155, 255), Color3.fromRGB(155, 61, 240) },
	Legendary = { Color3.fromRGB(255, 242, 168), Color3.fromRGB(143, 240, 255) },
}

type CardView = {
	Slot: Frame,
	Holder: Frame,
	Halo: ImageLabel,
	Backdrop: Frame,
	BackdropGradient: UIGradient,
	Viewport: ViewportFrame,
	Strip: UIGradient,
	Drop: ImageLabel,
	Cost: Hud.Text,
	CardId: string,
	Affordable: boolean,
	Grey: boolean,
}

local gui: ScreenGui? = nil
local hand: { CardView } = {}
local nextCard: CardView? = nil
local aura: {
	Fill: ImageLabel,
	Partial: ImageLabel,
	Ticks: { Frame },
	Drop: ImageLabel,
	Count: Hud.Text,
	Max: Hud.Text,
}? =
	nil
local timerText: Hud.Text? = nil
local timerLabel: Hud.Text? = nil
local doubleBadge: Frame? = nil
local opponent: { Level: Hud.Text, Name: Hud.Text, Arena: Hud.Text }? = nil
type CrownCounter = { Icon: ImageLabel, Count: Hud.Text }
local crownCounters: { CrownCounter } = {}
local shownCrowns = { 0, 0 }
local banner: { Holder: Frame, Text: Hud.Text }? = nil
local toastFrame: Frame? = nil
local toastText: Hud.Text? = nil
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
local lastWholeAura = -1
local lastPhase = ""
local lastDouble = false
local lastSecond = -1

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local function tint(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

local function grey(color: Color3): Color3
	local l = color.R * 0.3 + color.G * 0.59 + color.B * 0.11
	return Color3.new(l, l, l):Lerp(Color3.new(0, 0, 0), 0.1)
end

-- Ontwerpvlak dat een stuk van de mockup voorstelt. Het houdt zijn verhouding vast binnen de kolom.
-- `boosted` vlakken (namen, klok, kronen, meldingen) worden een factor BOOST groter getekend dan de mockup,
-- vastgezet aan hun hoek (anchorX = 0 links, 1 rechts). Zo blijven ze goed leesbaar, vooral op pc waar
-- het staande speelveld klein is. De bak met kaarten blijft precies zo breed als het speelveld.
local boosted: { Frame } = {}
local topLeftCanvas: Frame? = nil
local BOOST_PC = 1.35
local BOOST_PHONE = 1.15
local boost = BOOST_PHONE

local function canvas(
	parent: Instance,
	name: string,
	h: number,
	anchorY: number,
	anchorX: number?,
	isBoosted: boolean?
): Frame
	local ax = anchorX or 0
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(ax, anchorY)
	f.Position = UDim2.fromScale(ax, anchorY)
	f.Size = UDim2.fromScale(1, 1)
	Hud.setDesign(f, W, h)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / h
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = f
	f.Parent = parent
	if isBoosted then
		f:SetAttribute("Boosted", true)
		f.Size = UDim2.fromScale(boost, boost)
		table.insert(boosted, f)
	end
	return f
end

---------------------------------------------------------------------------
-- Kaarten
---------------------------------------------------------------------------

-- Kaart van 187x238 (mockup-pixels). `detail` = hoe groot de kaart getekend wordt t.o.v. 187 breed
-- (voor de 9-slice-hoeken van de kleine "volgende" kaart).
local function makeCard(slot: Frame, detail: number): CardView
	-- De kaart vult zijn vakje; binnen de kaart rekenen we in kaartmaten (187x238).
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	Hud.setDesign(holder, CARD_W, CARD_H)
	holder.Parent = slot

	-- Witte gloed rond de gekozen kaart.
	local halo = Hud.image(holder, "cardHalo", -14, -14, CARD_W + 28, CARD_H + 28, detail)
	halo.Visible = false

	-- Achtergrond in de eigen kleur van het poppetje, daarop het 3D-plaatje dat de hele kaart vult.
	local backdrop = Hud.frame(holder, "Backdrop", 3, 3, CARD_W - 6, CARD_H - 6)
	backdrop.BackgroundTransparency = 0
	backdrop.BackgroundColor3 = Color3.new(1, 1, 1)
	backdrop.ZIndex = 2
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.05, 0)
	corner.Parent = backdrop
	local backdropGradient = Instance.new("UIGradient")
	backdropGradient.Rotation = 90
	backdropGradient.Parent = backdrop

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Portrait"
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.ZIndex = 3
	Hud.place(viewport, holder, 3, 3, CARD_W - 6, CARD_H - 6)

	local vignette = Hud.image(holder, "cardVignette", 6, 6, CARD_W - 12, CARD_H - 12)
	vignette.ZIndex = 4
	local frame = Hud.image(holder, "cardFrame", 0, 0, CARD_W, CARD_H, detail)
	frame.ZIndex = 5

	local strip = Hud.frame(holder, "Rarity", 12, 7, CARD_W - 24, 5)
	strip.BackgroundTransparency = 0
	strip.BackgroundColor3 = Color3.new(1, 1, 1)
	strip.ZIndex = 6
	local stripCorner = Instance.new("UICorner")
	stripCorner.CornerRadius = UDim.new(0.5, 0)
	stripCorner.Parent = strip
	local stripGradient = Instance.new("UIGradient")
	stripGradient.Parent = strip

	-- Aura-druppel met de kosten, half over de onderrand.
	local drop = Hud.image(holder, "drop", CARD_W / 2 - 28, CARD_H - 36, 56, 65)
	drop.ZIndex = 7
	local cost = Hud.text(holder, "", CARD_W / 2, CARD_H - 13, 32, { Align = 0.5 })
	cost.Frame.ZIndex = 8

	return {
		Slot = slot,
		Holder = holder,
		Halo = halo,
		Backdrop = backdrop,
		BackdropGradient = backdropGradient,
		Viewport = viewport,
		Strip = stripGradient,
		Drop = drop,
		Cost = cost,
		CardId = "",
		Affordable = true,
		Grey = false,
	}
end

-- Te dure kaart: het poppetje wordt grijs (echte kleuren onthouden in een attribuut) en de druppel grijs.
local function setGrey(view: CardView, isGrey: boolean)
	if view.Grey == isGrey then
		return
	end
	view.Grey = isGrey
	for _, d in view.Viewport:GetDescendants() do
		if d:IsA("BasePart") then
			local original = d:GetAttribute("TrueColor")
			if typeof(original) ~= "Color3" then
				d:SetAttribute("TrueColor", d.Color)
				original = d.Color
			end
			d.Color = if isGrey then grey(original :: Color3) else original :: Color3
		end
	end
	local data = Cards.get(view.CardId)
	if data then
		local top, bottom = tint(data.Color, 0.35), shade(data.Color, 0.25)
		view.BackdropGradient.Color = if isGrey
			then ColorSequence.new(grey(top), grey(bottom))
			else ColorSequence.new(top, bottom)
	end
	Hud.apply(view.Drop, if isGrey then "dropGrey" else "drop")
end

local function setCard(view: CardView, cardId: string)
	view.CardId = cardId
	view.Grey = false
	Hud.apply(view.Drop, "drop")
	local data = Cards.get(cardId)
	if not data then
		view.Viewport:ClearAllChildren()
		view.Cost:set("")
		view.Holder.Visible = false
		return
	end
	view.Holder.Visible = true
	local colors = RARITY_STRIP[data.Rarity] or RARITY_STRIP.Common
	view.Strip.Color = ColorSequence.new(colors[1], colors[2])
	view.BackdropGradient.Color = ColorSequence.new(tint(data.Color, 0.35), shade(data.Color, 0.25))
	CharacterModels.showInViewport(view.Viewport, cardId)
	view.Cost:set(tostring(data.Cost))
end

local function setSelected(index: number?)
	if selectedIndex == index then
		return
	end
	selectedIndex = index
	for i, card in hand do
		local isSelected = i == index
		-- Gekozen kaart: 40 px omhoog met een witte gloed (zoals in het genre).
		card.Halo.Visible = isSelected
		UIKit.tween(card.Holder, 0.08, {
			Position = UDim2.fromScale(0, if isSelected then -SELECT_LIFT / CARD_H else 0),
		})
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
	local frame, t = toastFrame, toastText
	if not (frame and t) then
		return
	end
	t:set(text)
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

-- Grote tekst midden in beeld die even opploft (aftellen, "Vecht!", "2x Aura!").
local function showBanner(text: string, color: Color3, duration: number?, transparency: number?)
	local b = banner
	if not b then
		return
	end
	b.Text:set(text)
	b.Text:setColor(color)
	b.Text:setTransparency(transparency or 0)
	b.Holder.Visible = true
	UIKit.pop(b.Holder, 2.2, 0.35)
	local token = os.clock()
	b.Holder:SetAttribute("Token", token)
	if duration then
		task.delay(duration, function()
			if b.Holder:GetAttribute("Token") == token then
				b.Holder.Visible = false
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Opbouw van het scherm
---------------------------------------------------------------------------

local function buildTop(column: Frame)
	local top = canvas(column, "TopLeft", TOP_H, 0, 0, true)
	topLeftCanvas = top
	local right = canvas(column, "TopRight", TOP_H, 0, 1, true)

	-- Tegenstander: rood schildje met level, naam in teamkleur, arena eronder in crème.
	Hud.image(top, "shieldRed", 14, 14, 64, 76, 0.5)
	local level = Hud.text(top, "1", 46, 30, 36, { Align = 0.5, Ink = Hud.Inks.Red })
	local name = Hud.text(top, "Bot", 90, 16, 44, { Color = RED_TEXT, Ink = Hud.Inks.Red })
	local arenaLine = Hud.text(top, "", 90, 62, 26, { Color = Hud.Cream })
	opponent = { Level = level, Name = name, Arena = arenaLine }

	-- Klok tegen de rand rechtsboven.
	Hud.image(right, "timerBox", 860, 0, 220, 108)
	timerLabel = Hud.text(right, "Tijd over:", 1062, 12, 22, { Align = 1, Color = Hud.Cream })
	timerText = Hud.text(right, "3:00", 1062, 42, 54, { Align = 1 })

	-- Dubbele Aura: schuine Aura-druppel met "x2".
	local badge = Hud.frame(right, "DoubleAura", 974, 132, 84, 97)
	badge.Rotation = -15
	badge.Visible = false
	Hud.image(badge, "drop", 0, 0, 84, 97)
	Hud.text(badge, "x2", 42, 36, 38, { Align = 0.5 })
	doubleBadge = badge
end

-- Kronentellers rechts naast de rivier: rood (tegenstander) boven, blauw (jij) onder.
local function buildCrowns(column: Frame)
	local mid = canvas(column, "Crowns", 384, 0.5, 1, true)
	for side = 1, 2 do
		local y = if side == 2 then 132 else 272
		local icon = Hud.image(mid, "crownOn", 990, y, 56, 48)
		local count = Hud.text(mid, "0", 1018, y + 40, 30, {
			Align = 0.5,
			Color = if side == 2 then Color3.fromRGB(255, 194, 207) else Color3.fromRGB(207, 230, 255),
			Ink = if side == 2 then Hud.Inks.Red else Hud.Inks.Blue,
		})
		crownCounters[side] = { Icon = icon, Count = count }
	end
end

local function buildBottom(column: Frame, onCardPressed: (number) -> ())
	local bottom = canvas(column, "Hand", BOTTOM_H, 1)
	local y0 = BOTTOM_Y

	-- Bak: vlak en verzadigd, loopt tot de rechterrand; verzonken vak achter de kaarten.
	local tray = Hud.image(bottom, "tray", 197, 1557 - y0, W - 197, 1920 - 1557)
	tray.Active = true -- tikken op de bak gaan niet "door" naar het speelveld
	Hud.image(bottom, "well", 238, 1592 - y0, 822, 254)

	-- Volgende kaart: klein, los op de arena linksonder.
	Hud.text(bottom, "Volgende:", 48, 1756 - y0, 22)
	local nextSlot = Hud.frame(bottom, "Next", 48, 1792 - y0, 86, 112)
	local preview = makeCard(nextSlot, 86 / CARD_W)
	nextCard = preview

	-- De 4 kaarten in je hand.
	for i = 1, GameConfig.Battle.HandSize do
		local slot = Hud.frame(bottom, `Slot{i}`, CARD_X0 + (i - 1) * CARD_PITCH, CARD_Y, CARD_W, CARD_H)
		local view = makeCard(slot, 1)
		local button = Instance.new("TextButton")
		button.Name = "Button"
		button.Text = ""
		button.BackgroundTransparency = 1
		button.AutoButtonColor = false
		button.ZIndex = 10
		-- Kaarten hebben hun eigen geluid (CardSelect via SelectionChanged), geen klik.
		button:SetAttribute("ClickSound", "None")
		Hud.place(button, slot, 0, -SELECT_LIFT, CARD_W, CARD_H + SELECT_LIFT)
		button.Activated:Connect(function()
			onCardPressed(i)
		end)
		hand[i] = view
	end

	-- Aura-balk: donker spoor, vulling met harde tweekleur, tien vakjes, druppel links en het getal erop.
	local bx, by, bw, bh = 248, 1856 - y0, 800, 50
	Hud.image(bottom, "auraTrack", bx, by, bw, bh)
	local partial = Hud.image(bottom, "auraFill", bx + 4, by + 4, 40, bh - 8)
	partial.ImageTransparency = 0.6
	partial.ZIndex = 2
	local fill = Hud.image(bottom, "auraFill", bx + 4, by + 4, 40, bh - 8)
	fill.ZIndex = 3
	local ticks: { Frame } = {}
	for i = 1, MAX_AURA - 1 do
		local tick = Hud.frame(bottom, "Tick", bx + 4 + (bw - 8) * i / MAX_AURA - 1, by + 6, 2, bh - 12)
		tick.BackgroundTransparency = 0.55
		tick.BackgroundColor3 = Color3.new(0, 0, 0)
		tick.ZIndex = 4
		ticks[i] = tick
	end
	local drop = Hud.image(bottom, "drop", 198, 1838 - y0, 64, 74)
	drop.ZIndex = 5
	local count = Hud.text(bottom, "0", 272, 1850 - y0, 46)
	count.Frame.ZIndex = 6
	local maxText = Hud.text(bottom, "Max: 10", 310, 1866 - y0, 18, { Color = PINK, Transparency = 0.15 })
	maxText.Frame.ZIndex = 6
	aura = { Fill = fill, Partial = partial, Ticks = ticks, Drop = drop, Count = count, Max = maxText }
end

local function buildOverlays(root: ScreenGui, column: Frame, onRematch: () -> ())
	-- Grote tekst midden in beeld.
	local center = canvas(column, "Banner", 300, 0.5, 0.5, true)
	center.Position = UDim2.fromScale(0.5, 0.4)
	local holder = Hud.frame(center, "Holder", 0, 0, W, 300)
	holder.Visible = false
	holder.ZIndex = 15
	local bigText = Hud.text(holder, "", W / 2, 90, 130, { Align = 0.5 })
	bigText.Frame.ZIndex = 15
	banner = { Holder = holder, Text = bigText }

	-- Melding net boven de bak.
	local toastCanvas = canvas(column, "Toast", 64, 1, 0.5, true)
	toastCanvas.Position = UDim2.fromScale(0.5, 1 - BattleUI.BottomFraction - 0.03)
	local toast = Hud.frame(toastCanvas, "Box", W / 2 - 310, 0, 620, 64)
	toast.Visible = false
	toast.ZIndex = 15
	local back = Hud.image(toast, "well", 0, 0, 620, 64)
	back.ZIndex = 15
	local t = Hud.text(toast, "", 310, 16, 30, { Align = 0.5, Color = Hud.Cream })
	t.Frame.ZIndex = 16
	toastFrame = toast
	toastText = t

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
		local rayHolder = UIKit.frame(rays, "Ray", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
		rayHolder.Rotation = i * 30
		local beam = UIKit.frame(rayHolder, "Beam", UDim2.fromScale(0.08, 0.5), UDim2.fromScale(0.46, 0), C.White)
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
	Hud.preload()
	local root = Instance.new("ScreenGui")
	root.Name = "BattleUI"
	root.ResetOnSpawn = false
	root.IgnoreGuiInset = true
	root.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui = root

	-- Staande 9:16-"kolom" in het midden: op een telefoon het hele scherm, op pc een staand vlak.
	local column = UIKit.frame(root, "Column", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0))
	column.AnchorPoint = Vector2.new(0.5, 0)
	-- Op pc staat er naast het veld geen UI (zoals in het genre): de zijkanten worden alleen donkerder,
	-- met een zachte schaduw van 24 px langs het speelveld.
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

	local function fitColumn()
		local size = root.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		local columnWidth = math.min(size.X, size.Y * BattleUI.ColumnRatio)
		local spare = (size.X - columnWidth) / 2
		column.Size = UDim2.new(0, columnWidth, 1, 0)
		shades[1].Visible = spare > 0
		shades[2].Visible = spare > 0
		shades[1].Size = UDim2.new(0, spare, 1, 0)
		shades[2].Size = UDim2.new(0, spare, 1, 0)
		shades[2].Position = UDim2.new(1, -spare, 0, 0)
		-- Op pc (ruimte naast het veld) is het veld klein: namen, klok en balken dan extra groot.
		boost = if spare >= 120 then BOOST_PC else BOOST_PHONE
		for _, f in boosted do
			f.Size = UDim2.fromScale(boost, boost)
		end
		Hud.boost = boost
		-- Op een telefoon staan de Roblox-knoppen linksboven over het veld: schuif de naam eronder.
		local tl = topLeftCanvas
		if tl then
			local inset = if spare < 60 then GuiService:GetGuiInset().Y else 0
			tl.Position = UDim2.new(0, 0, 0, inset)
		end
		Hud.setScale(columnWidth / W)
		-- Het speelveld loopt in de mockup tot y = 1597: de onderste 323 mockup-pixels zijn voor de bak.
		local bottom = math.clamp(323 * (columnWidth / W) / size.Y, 0.08, 0.25)
		if math.abs(bottom - BattleUI.BottomFraction) > 1e-3 then
			BattleUI.BottomFraction = bottom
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

	buildTop(column)
	buildCrowns(column)
	buildBottom(column, function(index)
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
		local current = BattleUI.currentAura()
		local whole = math.floor(current)
		local a = aura
		if a then
			local inner = 800 - 8
			local function widthFor(units: number): number
				-- Minstens zo breed als de ronde uiteinden, anders vervormt de 9-slice.
				return math.max(20, inner * math.clamp(units / MAX_AURA, 0, 1))
			end
			local bottomY = 1856 - BOTTOM_Y + 4
			Hud.place(a.Fill, a.Fill.Parent :: Instance, 252, bottomY, widthFor(whole), 42)
			Hud.place(a.Partial, a.Partial.Parent :: Instance, 252, bottomY, widthFor(current), 42)
			a.Fill.Visible = whole > 0
			a.Partial.Visible = current > 0.05
			if whole ~= lastWholeAura then
				a.Count:set(tostring(whole))
				for i, tick in a.Ticks do
					-- In de vulling lichte streepjes, op het lege spoor donkere.
					local inFill = i < whole
					tick.BackgroundColor3 = if inFill then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
					tick.BackgroundTransparency = if inFill then 0.72 else 0.55
				end
				if whole > lastWholeAura and lastWholeAura >= 0 then
					UIKit.pop(a.Drop, 1.25, 0.25)
				end
			end
			-- Volle Aura: de druppel pulseert om je eraan te herinneren een kaart te spelen.
			UIKit.scale(a.Drop).Scale = if whole >= MAX_AURA then 1 + math.sin(os.clock() * 8) * 0.06 else 1
			-- Bij dubbele Aura wordt de vulling goudroze.
			a.Fill.ImageColor3 = if lastDouble then Color3.fromRGB(255, 220, 190) else Color3.new(1, 1, 1)
		end
		lastWholeAura = whole

		for _, card in hand do
			local data = Cards.get(card.CardId)
			local affordable = data == nil or data.Cost <= current
			setGrey(card, not affordable)
			if affordable and not card.Affordable then
				UIKit.pop(card.Holder, 1.08, 0.25)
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
	local counter = crownCounters[side]
	if counter then
		-- De pop-animatie komt van de kroon die erheen vliegt (flyCrown).
		counter.Count:set(tostring(count))
	end
	shownCrowns[side] = count
end

-- Kroon vliegt van een gevallen toren (plek in de wereld) naar de kronenteller van `side`.
function BattleUI.flyCrown(worldPosition: Vector3, side: number)
	local root, camera = gui, workspace.CurrentCamera
	local counter = crownCounters[side]
	if not (root and camera and counter) then
		return
	end
	local point, onScreen = camera:WorldToViewportPoint(worldPosition)
	local start = if onScreen then Vector2.new(point.X, point.Y) else root.AbsoluteSize / 2
	local target = counter.Icon.AbsolutePosition + counter.Icon.AbsoluteSize / 2
	local crown = Instance.new("ImageLabel")
	crown.Name = "FlyingCrown"
	crown.BackgroundTransparency = 1
	Hud.apply(crown, "crownOn")
	crown.AnchorPoint = Vector2.new(0.5, 0.5)
	crown.Position = UDim2.fromOffset(start.X, start.Y)
	local s = Hud.scale
	crown.Size = UDim2.fromOffset(112 * s, 96 * s)
	crown.ZIndex = 18
	crown.Parent = root
	UIKit.pop(crown, 0.2, 0.35)
	task.delay(0.45, function()
		UIKit.tween(crown, 0.5, {
			Position = UDim2.fromOffset(target.X, target.Y),
			Size = UDim2.fromOffset(counter.Icon.AbsoluteSize.X, counter.Icon.AbsoluteSize.Y),
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed
			:Once(function()
				crown:Destroy()
				UIKit.pop(counter.Icon, 2, 0.4)
				UIKit.pop(counter.Count.Frame, 1.8, 0.4)
			end)
	end)
end

-- Kleine "-3" die bij de Aura-druppel omhoog zweeft als je Aura uitgeeft.
local function spendPopup(amount: number)
	local a = aura
	if not a then
		return
	end
	local parent = a.Drop.Parent :: Instance
	local popup = Hud.text(parent, `-{amount}`, 230, 1800 - BOTTOM_Y, 36, { Align = 0.5, Color = PINK })
	popup.Frame.ZIndex = 9
	local start = popup.Frame.Position
	UIKit.tween(popup.Frame, 0.7, { Position = start + UDim2.fromScale(0, -0.14) })
	task.delay(0.35, function()
		for _, child in popup.Frame:GetChildren() do
			if child:IsA("ImageLabel") then
				UIKit.tween(child, 0.35, { ImageTransparency = 1 })
			end
		end
	end)
	task.delay(0.75, function()
		popup.Frame:Destroy()
	end)
end

-- Nieuwe kaart in de hand: schuift vanuit het "volgende"-vakje naar zijn plek.
local function slideIn(card: CardView)
	local preview = nextCard
	if not preview then
		UIKit.pop(card.Holder, 0.3, 0.35)
		return
	end
	local from = preview.Holder.AbsolutePosition
	local to = card.Slot.AbsolutePosition
	local size = card.Slot.AbsoluteSize
	if size.X <= 0 then
		return
	end
	card.Holder.Position = UDim2.fromScale((from.X - to.X) / size.X, (from.Y - to.Y) / size.Y)
	UIKit.scale(card.Holder).Scale = 0.5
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
			card.Affordable = true
			-- Nieuwe kaart op deze plek: selectie vervalt en de kaart schuift erin.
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
		UIKit.pop(preview.Holder, 0.5, 0.3)
	end

	local seconds = if snapshot.phase == "countdown" then GameConfig.Battle.MatchTime else snapshot.timeLeft
	local urgent = snapshot.phase == "overtime" or (snapshot.phase == "battle" and snapshot.timeLeft <= 10)
	alarmOn = urgent and snapshot.timeLeft <= 10
	local second = math.ceil(snapshot.timeLeft)
	local timer, label = timerText, timerLabel
	if timer and label then
		timer:set(formatTime(seconds))
		timer:setColor(if urgent then Color3.fromRGB(255, 120, 120) else Hud.TextColor)
		label:set(if snapshot.phase == "overtime" then "Overtime:" else "Tijd over:")
		if urgent and second ~= lastSecond and snapshot.timeLeft <= 10 then
			UIKit.pop(timer.Frame, 1.35, 0.3)
		end
	end
	-- Laatste tien seconden: groot aftellen midden in beeld, half doorzichtig zodat je het veld blijft zien.
	if urgent and second ~= lastSecond and snapshot.timeLeft <= 10 and second > 0 then
		showBanner(tostring(second), Color3.fromRGB(255, 130, 130), 0.7, 0.35)
	end
	lastSecond = second

	local badge = doubleBadge
	if badge then
		badge.Visible = snapshot.doubleAura
		if snapshot.doubleAura and not lastDouble then
			UIKit.pop(badge, 2, 0.4)
		end
	end
	if snapshot.doubleAura and not lastDouble and snapshot.phase == "battle" then
		showBanner("2x Aura!", Color3.fromRGB(255, 170, 255), 1.4)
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
		local b = banner
		if b and (b.Text.Text ~= tostring(n) or not b.Holder.Visible) then
			showBanner(tostring(n), Hud.TextColor)
		end
	elseif snapshot.phase == "battle" and lastPhase == "countdown" then
		showBanner("Vecht!", Color3.fromRGB(255, 214, 90), 0.9)
	elseif snapshot.phase == "overtime" and lastPhase == "battle" then
		showBanner("Overtime!", Color3.fromRGB(255, 140, 100), 1.5)
	end
	if snapshot.phase == "ended" then
		setSelected(nil)
		alarmOn = false
	end
	lastPhase = snapshot.phase
end

-- Begin van een gevecht. `event` (van de server) geeft naam, arena en torenlevels van de tegenstander.
function BattleUI.showStart(event: BattleTypes.BattleEvent?)
	local r = result
	if r then
		r.Frame.Visible = false
	end
	local b = blur
	if b then
		UIKit.tween(b, 0.3, { Size = 0 })
	end
	local o = opponent
	if o then
		local levels = event and event.towerLevels
		o.Level:set(tostring(levels and levels[2] or 1))
		o.Name:set(event and event.opponentName or "Bot")
		o.Arena:set(event and event.arenaTitle or "")
	end
	lastPhase = ""
	lastDouble = false
	lastWholeAura = -1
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
	local b = banner
	if b then
		b.Holder.Visible = false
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
	local bl = blur
	if bl then
		UIKit.tween(bl, 0.4, { Size = 14 })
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
