--!strict
-- Het scherm tijdens een gevecht: timer en kronen bovenin, kaarten en Aura-balk onderin,
-- aftellen, meldingen en het eindscherm. Gemaakt voor een staand telefoonscherm,
-- werkt ook op pc (toetsen 1 tot 4 kiezen een kaart).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local BattleUI = {}

-- Deel van het scherm dat de UI inneemt (de camera houdt hier rekening mee).
BattleUI.TopFraction = 0.1
BattleUI.BottomFraction = 0.27

local FONT = Enum.Font.FredokaOne
local AURA_COLOR = Color3.fromRGB(170, 70, 255)
local PANEL_COLOR = Color3.fromRGB(45, 30, 70)
local MAX_AURA = GameConfig.Battle.MaxAura

type CardButton = {
	Button: TextButton,
	Portrait: Frame,
	NameLabel: TextLabel,
	CostLabel: TextLabel,
	Dim: Frame,
	Stroke: UIStroke,
	CardId: string,
}

local gui: ScreenGui? = nil
local cardButtons: { CardButton } = {}
local nextCardPortrait: Frame? = nil
local auraFill: Frame? = nil
local auraLabel: TextLabel? = nil
local timerLabel: TextLabel? = nil
local doubleLabel: TextLabel? = nil
local crownLabels: { TextLabel } = {}
local bigLabel: TextLabel? = nil
local toastLabel: TextLabel? = nil
local resultFrame: Frame? = nil
local resultTitle: TextLabel? = nil
local resultCrowns: TextLabel? = nil

local selectedIndex: number? = nil
local selectionChanged = Instance.new("BindableEvent")
BattleUI.SelectionChanged = selectionChanged.Event

local lastAura = 0
local lastAuraRate = 0
local lastAuraTime = 0
local lastPhase = ""

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number, color: Color3): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function label(parent: Instance, text: string, size: UDim2, position: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Text = text
	l.Size = size
	l.Position = position
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Color = Color3.fromRGB(20, 10, 30)
	s.Parent = l
	l.Parent = parent
	return l
end

-- Een simpel kaartplaatje: gekleurd vlak met twee oogjes. Echte plaatjes komen in fase 4.
local function makePortrait(parent: Instance): Frame
	local portrait = Instance.new("Frame")
	portrait.Name = "Portrait"
	portrait.BorderSizePixel = 0
	corner(portrait, 10)
	for _, x in { 0.32, 0.68 } do
		local eye = Instance.new("Frame")
		eye.AnchorPoint = Vector2.new(0.5, 0.5)
		eye.Position = UDim2.fromScale(x, 0.42)
		eye.Size = UDim2.fromScale(0.26, 0.26)
		eye.SizeConstraint = Enum.SizeConstraint.RelativeXX
		eye.BackgroundColor3 = Color3.new(1, 1, 1)
		eye.BorderSizePixel = 0
		corner(eye, 100)
		local pupil = Instance.new("Frame")
		pupil.AnchorPoint = Vector2.new(0.5, 0.5)
		pupil.Position = UDim2.fromScale(0.55, 0.55)
		pupil.Size = UDim2.fromScale(0.5, 0.5)
		pupil.BackgroundColor3 = Color3.new(0.05, 0.05, 0.08)
		pupil.BorderSizePixel = 0
		corner(pupil, 100)
		pupil.Parent = eye
		eye.Parent = portrait
	end
	portrait.Parent = parent
	return portrait
end

local function setSelected(index: number?)
	if selectedIndex == index then
		return
	end
	selectedIndex = index
	for i, card in cardButtons do
		local isSelected = i == index
		card.Stroke.Color = if isSelected then Color3.fromRGB(255, 230, 80) else Color3.fromRGB(20, 10, 30)
		card.Stroke.Thickness = if isSelected then 4 else 2
		TweenService:Create(card.Button, TweenInfo.new(0.12), {
			Position = if isSelected then UDim2.new(0, 0, -0.12, 0) else UDim2.fromScale(0, 0),
		}):Play()
	end
	selectionChanged:Fire(index)
end

function BattleUI.getSelected(): number?
	return selectedIndex
end

function BattleUI.getSelectedCardId(): string?
	local index = selectedIndex
	if index and cardButtons[index] then
		return cardButtons[index].CardId
	end
	return nil
end

function BattleUI.clearSelection()
	setSelected(nil)
end

function BattleUI.currentAura(): number
	return math.min(MAX_AURA, lastAura + (os.clock() - lastAuraTime) * lastAuraRate)
end

function BattleUI.toast(text: string)
	local t = toastLabel
	if not t then
		return
	end
	t.Text = text
	t.Visible = true
	t.TextTransparency = 0
	local token = os.clock()
	t:SetAttribute("Token", token)
	task.delay(1.4, function()
		if t:GetAttribute("Token") == token then
			t.Visible = false
		end
	end)
end

local function buildTopBar(root: ScreenGui)
	local bar = Instance.new("Frame")
	bar.Name = "TopBar"
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.fromScale(1, BattleUI.TopFraction)
	bar.Parent = root

	local timerBox = Instance.new("Frame")
	timerBox.AnchorPoint = Vector2.new(0.5, 0)
	timerBox.Position = UDim2.new(0.5, 0, 0, 8)
	timerBox.Size = UDim2.new(0.28, 0, 0.75, -8)
	timerBox.BackgroundColor3 = PANEL_COLOR
	timerBox.BackgroundTransparency = 0.15
	corner(timerBox, 12)
	stroke(timerBox, 2, Color3.fromRGB(20, 10, 30))
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 2.6
	ratio.Parent = timerBox
	timerBox.Parent = bar
	timerLabel = label(timerBox, "3:00", UDim2.fromScale(0.9, 0.8), UDim2.fromScale(0.05, 0.1))

	doubleLabel = label(bar, "2x Aura!", UDim2.fromScale(0.3, 0.3), UDim2.fromScale(0.35, 0.82))
	local d = doubleLabel :: TextLabel
	d.TextColor3 = Color3.fromRGB(230, 170, 255)
	d.Visible = false

	for side = 1, 2 do
		local box = Instance.new("Frame")
		box.AnchorPoint = Vector2.new(if side == 1 then 0 else 1, 0)
		box.Position = UDim2.new(if side == 1 then 0 else 1, if side == 1 then 10 else -10, 0, 8)
		box.Size = UDim2.new(0.22, 0, 0.6, -8)
		box.BackgroundColor3 = GameConfig.TeamColors[side]
		corner(box, 12)
		stroke(box, 2, Color3.fromRGB(20, 10, 30))
		local r = Instance.new("UIAspectRatioConstraint")
		r.AspectRatio = 2.2
		r.Parent = box
		box.Parent = bar
		crownLabels[side] = label(box, "👑 0", UDim2.fromScale(0.9, 0.8), UDim2.fromScale(0.05, 0.1))
	end
end

local function buildBottomPanel(root: ScreenGui, onCardPressed: (number) -> ())
	local panel = Instance.new("Frame")
	panel.Name = "Hand"
	panel.AnchorPoint = Vector2.new(0, 1)
	panel.Position = UDim2.fromScale(0, 1)
	panel.Size = UDim2.fromScale(1, BattleUI.BottomFraction)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BorderSizePixel = 0
	panel.Parent = root
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(Color3.fromRGB(70, 50, 110), Color3.fromRGB(35, 22, 55))
	gradient.Parent = panel

	-- Rij met: volgende kaart (klein) + 4 kaarten.
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromScale(0.02, 0.08)
	row.Size = UDim2.fromScale(0.96, 0.66)
	row.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Padding = UDim.new(0.015, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	-- "Volgende" kaart.
	local nextSlot = Instance.new("Frame")
	nextSlot.BackgroundTransparency = 1
	nextSlot.Size = UDim2.fromScale(0.13, 0.7)
	nextSlot.LayoutOrder = 0
	nextSlot.Parent = row
	local nextRatio = Instance.new("UIAspectRatioConstraint")
	nextRatio.AspectRatio = 0.8
	nextRatio.Parent = nextSlot
	local portrait = makePortrait(nextSlot)
	portrait.Size = UDim2.fromScale(1, 0.75)
	portrait.Position = UDim2.fromScale(0, 0.25)
	stroke(portrait, 2, Color3.fromRGB(20, 10, 30))
	nextCardPortrait = portrait
	label(nextSlot, "Volgende", UDim2.fromScale(1, 0.22), UDim2.fromScale(0, 0))

	for i = 1, GameConfig.Battle.HandSize do
		local slot = Instance.new("Frame")
		slot.BackgroundTransparency = 1
		slot.Size = UDim2.fromScale(0.2, 1)
		slot.LayoutOrder = i
		slot.Parent = row
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 0.78
		ratio.Parent = slot

		local button = Instance.new("TextButton")
		button.Text = ""
		button.AutoButtonColor = false
		button.Size = UDim2.fromScale(1, 1)
		button.BackgroundColor3 = Color3.fromRGB(240, 230, 255)
		corner(button, 12)
		local cardStroke = stroke(button, 2, Color3.fromRGB(20, 10, 30))
		button.Parent = slot

		local cardPortrait = makePortrait(button)
		cardPortrait.Position = UDim2.fromScale(0.08, 0.06)
		cardPortrait.Size = UDim2.fromScale(0.84, 0.62)

		local nameLabel = label(button, "", UDim2.fromScale(0.92, 0.24), UDim2.fromScale(0.04, 0.72))

		local cost = Instance.new("Frame")
		cost.AnchorPoint = Vector2.new(0.5, 0.5)
		cost.Position = UDim2.fromScale(0.12, 0.08)
		cost.Size = UDim2.fromScale(0.36, 0.36)
		cost.SizeConstraint = Enum.SizeConstraint.RelativeXX
		cost.BackgroundColor3 = AURA_COLOR
		cost.ZIndex = 3
		corner(cost, 100)
		stroke(cost, 2, Color3.fromRGB(20, 10, 30))
		cost.Parent = button
		local costLabel = label(cost, "", UDim2.fromScale(0.8, 0.8), UDim2.fromScale(0.1, 0.1))
		costLabel.ZIndex = 4

		-- Grijs vlak als je te weinig Aura hebt.
		local dim = Instance.new("Frame")
		dim.Size = UDim2.fromScale(1, 1)
		dim.BackgroundColor3 = Color3.new(0, 0, 0)
		dim.BackgroundTransparency = 0.45
		dim.ZIndex = 2
		corner(dim, 12)
		dim.Parent = button

		button.Activated:Connect(function()
			onCardPressed(i)
		end)

		cardButtons[i] = {
			Button = button,
			Portrait = cardPortrait,
			NameLabel = nameLabel,
			CostLabel = costLabel,
			Dim = dim,
			Stroke = cardStroke,
			CardId = "",
		}
	end

	-- Aura-balk.
	local barBack = Instance.new("Frame")
	barBack.AnchorPoint = Vector2.new(0.5, 0)
	barBack.Position = UDim2.fromScale(0.5, 0.79)
	barBack.Size = UDim2.fromScale(0.9, 0.14)
	barBack.BackgroundColor3 = Color3.fromRGB(25, 15, 40)
	corner(barBack, 10)
	stroke(barBack, 2, Color3.fromRGB(20, 10, 30))
	barBack.Parent = panel

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0.5, 1)
	fill.BackgroundColor3 = AURA_COLOR
	fill.BorderSizePixel = 0
	corner(fill, 10)
	fill.Parent = barBack
	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(180, 160, 200))
	shine.Parent = fill
	auraFill = fill

	-- Streepjes per Aura-punt.
	for i = 1, MAX_AURA - 1 do
		local tick = Instance.new("Frame")
		tick.Position = UDim2.fromScale(i / MAX_AURA, 0.15)
		tick.Size = UDim2.new(0, 2, 0.7, 0)
		tick.BackgroundColor3 = Color3.fromRGB(20, 10, 30)
		tick.BackgroundTransparency = 0.4
		tick.BorderSizePixel = 0
		tick.ZIndex = 2
		tick.Parent = barBack
	end

	local l = label(barBack, "5", UDim2.fromScale(0.2, 1.3), UDim2.fromScale(0.02, -0.15))
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.ZIndex = 3
	auraLabel = l
end

local function buildOverlays(root: ScreenGui, onRematch: () -> ())
	local big = label(root, "", UDim2.fromScale(0.8, 0.14), UDim2.fromScale(0.1, 0.33))
	big.Visible = false
	bigLabel = big

	local toast = label(root, "", UDim2.fromScale(0.8, 0.045), UDim2.fromScale(0.1, 1 - BattleUI.BottomFraction - 0.07))
	toast.TextColor3 = Color3.fromRGB(255, 220, 120)
	toast.Visible = false
	toastLabel = toast

	local frame = Instance.new("Frame")
	frame.Name = "Result"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(10, 5, 20)
	frame.BackgroundTransparency = 0.35
	frame.Visible = false
	frame.ZIndex = 10
	frame.Parent = root
	resultFrame = frame

	local title = label(frame, "", UDim2.fromScale(0.8, 0.12), UDim2.fromScale(0.1, 0.25))
	title.ZIndex = 11
	resultTitle = title
	local crowns = label(frame, "", UDim2.fromScale(0.6, 0.07), UDim2.fromScale(0.2, 0.4))
	crowns.ZIndex = 11
	resultCrowns = crowns

	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = UDim2.fromScale(0.5, 0.55)
	button.Size = UDim2.fromScale(0.5, 0.09)
	button.BackgroundColor3 = Color3.fromRGB(80, 200, 90)
	button.Font = FONT
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = "Opnieuw spelen"
	button.ZIndex = 11
	corner(button, 14)
	stroke(button, 3, Color3.fromRGB(20, 60, 20))
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 4
	ratio.Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.15, 0)
	padding.PaddingBottom = UDim.new(0.15, 0)
	padding.Parent = button
	button.Parent = frame
	button.Activated:Connect(function()
		frame.Visible = false
		onRematch()
	end)
end

function BattleUI.init(playerGui: PlayerGui, onRematch: () -> ())
	local root = Instance.new("ScreenGui")
	root.Name = "BattleUI"
	root.ResetOnSpawn = false
	root.IgnoreGuiInset = true
	root.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui = root

	buildTopBar(root)
	buildBottomPanel(root, function(index)
		if selectedIndex == index then
			setSelected(nil)
		else
			setSelected(index)
		end
	end)
	buildOverlays(root, onRematch)
	root.Parent = playerGui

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

	-- Aura-balk loopt vloeiend door tussen de server-updates.
	RunService.RenderStepped:Connect(function()
		local aura = BattleUI.currentAura()
		local fill = auraFill
		if fill then
			fill.Size = UDim2.fromScale(math.clamp(aura / MAX_AURA, 0, 1), 1)
		end
		local l = auraLabel
		if l then
			l.Text = tostring(math.floor(aura))
		end
		for _, card in cardButtons do
			local data = Cards.get(card.CardId)
			card.Dim.Visible = data ~= nil and data.Cost > aura
		end
	end)
end

local function formatTime(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

function BattleUI.update(snapshot: BattleTypes.Snapshot)
	lastAura = snapshot.aura
	lastAuraRate = snapshot.auraRate
	lastAuraTime = os.clock()

	for i, card in cardButtons do
		local id = snapshot.hand[i] or ""
		if card.CardId ~= id then
			card.CardId = id
			local data = Cards.get(id)
			if data then
				card.Portrait.BackgroundColor3 = data.Color
				card.NameLabel.Text = data.Name
				card.CostLabel.Text = tostring(data.Cost)
			end
			-- Nieuwe kaart op deze plek: selectie vervalt.
			if selectedIndex == i then
				setSelected(nil)
			end
		end
	end
	local nextData = Cards.get(snapshot.nextCard)
	local portrait = nextCardPortrait
	if nextData and portrait then
		portrait.BackgroundColor3 = nextData.Color
	end

	local timer = timerLabel
	if timer then
		if snapshot.phase == "overtime" then
			timer.Text = formatTime(snapshot.timeLeft)
			timer.TextColor3 = Color3.fromRGB(255, 120, 120)
		elseif snapshot.phase == "countdown" then
			timer.Text = formatTime(GameConfig.Battle.MatchTime)
			timer.TextColor3 = Color3.new(1, 1, 1)
		else
			timer.Text = formatTime(snapshot.timeLeft)
			timer.TextColor3 = if snapshot.timeLeft <= 10 then Color3.fromRGB(255, 120, 120) else Color3.new(1, 1, 1)
		end
	end
	local double = doubleLabel
	if double then
		double.Visible = snapshot.doubleAura
	end
	for side, crownLabel in crownLabels do
		crownLabel.Text = `👑 {snapshot.crowns[side] or 0}`
	end

	local big = bigLabel
	if big then
		if snapshot.phase == "countdown" then
			big.Visible = true
			big.Text = tostring(math.max(1, math.ceil(snapshot.timeLeft)))
		elseif snapshot.phase == "battle" and lastPhase == "countdown" then
			big.Text = "Vechten!"
			big.Visible = true
			task.delay(1, function()
				if big.Text == "Vechten!" then
					big.Visible = false
				end
			end)
		elseif snapshot.phase == "overtime" and lastPhase == "battle" then
			big.Text = "Overtime!"
			big.Visible = true
			task.delay(1.5, function()
				if big.Text == "Overtime!" then
					big.Visible = false
				end
			end)
		end
	end
	if snapshot.phase == "ended" then
		setSelected(nil)
	end
	lastPhase = snapshot.phase
end

function BattleUI.showStart()
	local frame = resultFrame
	if frame then
		frame.Visible = false
	end
	lastPhase = ""
	setSelected(nil)
end

function BattleUI.showResult(result: string, crowns: { number })
	local frame, title, crownText = resultFrame, resultTitle, resultCrowns
	if not (frame and title and crownText) then
		return
	end
	if result == "win" then
		title.Text = "Gewonnen!"
		title.TextColor3 = Color3.fromRGB(255, 220, 80)
	elseif result == "lose" then
		title.Text = "Verloren..."
		title.TextColor3 = Color3.fromRGB(255, 120, 120)
	else
		title.Text = "Gelijkspel"
		title.TextColor3 = Color3.new(1, 1, 1)
	end
	crownText.Text = `Jij 👑 {crowns[1] or 0}  -  {crowns[2] or 0} 👑 Bot`
	local big = bigLabel
	if big then
		big.Visible = false
	end
	frame.Visible = true
end

function BattleUI.getGui(): ScreenGui?
	return gui
end

return BattleUI
