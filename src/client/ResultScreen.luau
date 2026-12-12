--!strict
-- Eindscherm v3 (Supercell-achtige stijl), volgens de goedgekeurde mockup
-- (/mnt/project-files/ui-v3/mockup-eindscherm-v3-1080x1920.png). Maten in mockup-pixels (1080x1920).
--
-- Opbouw met animatie: scherm wordt donker, tegenstander met kronen, jouw naam, bij winst ploft het
-- gouden lint erin met stralen, jouw kronen ploffen één voor één, daarna tellen trofeeën en goud op,
-- valt de kist erin en verschijnt de OK-knop. Tik ergens = alles meteen laten zien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Hud = require(script.Parent.Hud)
local HomeScreen = require(script.Parent.HomeScreen)
local LobbyAtlas = require(script.Parent.LobbyAtlas)
local Theme = require(script.Parent.Theme)
local Petals = require(script.Parent.Petals)

local ResultScreen = {}

local W, H = 1080, 1920
local CREAM = Hud.Cream
local GOLD_TEXT = Color3.fromRGB(255, 230, 128)
local RED_TEXT = Color3.fromRGB(255, 138, 138)
local INK_GOLD = Color3.fromRGB(58, 26, 4)

local root: Frame? = nil
local backdrop: Frame
local page: Frame
local skipButton: TextButton
local oppName: Hud.Text
local oppArena: Hud.Text
local oppCrowns: { ImageLabel } = {}
local myName: Hud.Text
local myCrowns: { ImageLabel } = {}
local rays: ImageLabel
local speedLines: ImageLabel? = nil -- manga-snelheidslijnen achter het winstlint (anime-atlas)
local stopPetals: () -> () = function() end
local speedClock = 0
local ribbon: Frame
local verdict: Hud.Text
local trophyGroup: Frame
local trophyText: Hud.Text
local goldGroup: Frame
local goldText: Hud.Text
local chestImage: ImageLabel
local chestName: Hud.Text
local note: Hud.Text
local okButton: Frame
local onOk: () -> () = function() end

local token = 0
local crownsNow = { 0, 0 }
local rewardsNow: BattleTypes.BattleRewards? = nil
local finishers: { () -> () } = {}

---------------------------------------------------------------------------
-- Hulpjes
---------------------------------------------------------------------------

local function tween(object: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local t =
		TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

-- Groep die vanuit het midden kan ploffen; kinderen in eigen mockup-maten.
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

local function fit(parent: Instance, piece: string, x: number, y: number, w: number, h: number, z: number?): ImageLabel
	local img = Hud.imageFit(parent, piece, x, y, w, h)
	img.ZIndex = z or 2
	img:SetAttribute("FullX", img.Size.X.Scale)
	img:SetAttribute("FullY", img.Size.Y.Scale)
	return img
end

local function text(
	parent: Instance,
	value: string,
	x: number,
	y: number,
	size: number,
	opts: Hud.TextOptions?
): Hud.Text
	local t = Hud.text(parent, value, x, y, size, opts)
	t.Frame.ZIndex = 5
	return t
end

-- Volle maat van een groep of plaatje (groepen: 1x1, plaatjes: hun eigen maat).
local function fullSize(object: GuiObject): UDim2
	local fx, fy = object:GetAttribute("FullX"), object:GetAttribute("FullY")
	if type(fx) == "number" and type(fy) == "number" then
		return UDim2.fromScale(fx, fy)
	end
	return UDim2.fromScale(1, 1)
end

-- Verbergen en na `delay` laten ploffen (0 -> ~1,2 -> 1, Back Out). Bij overslaan meteen tonen.
local function popIn(object: GuiObject, delay: number, time: number?, my: number)
	local goal = fullSize(object)
	object.Visible = false
	local function finish()
		object.Visible = true
		object.Size = goal
	end
	table.insert(finishers, finish)
	task.delay(delay, function()
		if my ~= token then
			return
		end
		object.Visible = true
		object.Size = UDim2.new(goal.X.Scale * 0.05, 0, goal.Y.Scale * 0.05, 0)
		tween(object, time or 0.35, { Size = goal }, Enum.EasingStyle.Back)
	end)
end

-- Getal laten optellen van 0 tot `target` (Quad Out).
local function countUp(t: Hud.Text, target: number, prefix: string, delay: number, my: number)
	local function show(v: number)
		local n = math.floor(math.abs(v) + 0.5)
		t:set(if target < 0 then `-{n}` elseif target > 0 then `{prefix}{n}` else "0")
	end
	show(0)
	table.insert(finishers, function()
		show(target)
	end)
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(v)
		if my == token then
			show(v)
		end
	end)
	task.delay(delay, function()
		if my == token then
			tween(value, 0.8, { Value = target })
		end
	end)
end

---------------------------------------------------------------------------
-- Opbouw
---------------------------------------------------------------------------

function ResultScreen.build(column: Frame, okCallback: () -> ())
	onOk = okCallback
	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "Result"
	rootFrame.BackgroundTransparency = 1
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.ZIndex = 30
	rootFrame.Visible = false
	rootFrame.Parent = column
	root = rootFrame

	backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.BorderSizePixel = 0
	backdrop.BackgroundColor3 = Theme.Backdrop
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.ZIndex = 0
	backdrop.Active = true
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Theme.Backdrop, Theme.BackdropLow)
	g.Parent = backdrop
	backdrop.Parent = rootFrame

	skipButton = Instance.new("TextButton")
	skipButton.Name = "Skip"
	skipButton.Text = ""
	skipButton.BackgroundTransparency = 1
	skipButton.Size = UDim2.fromScale(1, 1)
	skipButton.ZIndex = 1
	skipButton.Parent = rootFrame
	skipButton.Activated:Connect(function()
		for _, finish in finishers do
			finish()
		end
		table.clear(finishers)
	end)

	page = Instance.new("Frame")
	page.Name = "Page"
	page.BackgroundTransparency = 1
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromScale(1, 1)
	page.ZIndex = 2
	Hud.setDesign(page, W, H)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / H
	aspect.Parent = page
	page.Parent = rootFrame

	-- Tegenstander.
	oppName =
		text(page, "Bot", 540, 200, 52, { Align = 0.5, Color = Color3.fromRGB(255, 111, 166), Ink = Hud.Inks.Red })
	oppArena = text(page, "", 540, 264, 28, { Align = 0.5, Color = CREAM })
	for i = 1, 3 do
		oppCrowns[i] = fit(page, "crownBigOff", 330 + (i - 1) * 150, if i == 2 then 316 else 336, 120, 100)
	end

	-- Winnaar: stralen, naam, lint.
	rays = Hud.image(page, "rays", 90, 560, 900, 900)
	rays.ImageColor3 = Color3.fromRGB(255, 230, 128)
	rays.ImageTransparency = 0.35
	rays.ZIndex = 1
	if Hud.hasAnime() then
		local lines = Hud.image(page, "speedLines", -260, 330, 1600, 1600)
		lines.ImageColor3 = Theme.SpeedLinesWin
		lines.ImageTransparency = 0.55
		lines.ZIndex = 1
		speedLines = lines
	end
	myName = text(
		page,
		Players.LocalPlayer.DisplayName,
		540,
		800,
		56,
		{ Align = 0.5, Color = Color3.fromRGB(159, 214, 255), Ink = Hud.Inks.Blue }
	)
	ribbon = group(page, "Ribbon", 110, 900, 860, 218)
	local ribbonImage = Hud.image(ribbon, "ribbonGold", 0, 0, 860, 218, 1.82)
	ribbonImage.ZIndex = 3
	text(ribbon, "Gewonnen!", 430, 28, 90, { Align = 0.5, Ink = INK_GOLD }).Frame.ZIndex = 6
	verdict = text(page, "", 540, 960, 80, { Align = 0.5 })
	for i = 1, 3 do
		myCrowns[i] = fit(page, "crownBigOff", 300 + (i - 1) * 170, if i == 2 then 1110 else 1136, 140, 118)
	end

	-- Beloningen.
	trophyGroup = group(page, "Trophies", 190, 1282, 330, 116)
	Hud.image(trophyGroup, "panelDark", 30, 18, 300, 92, 0.95).ZIndex = 2
	fit(trophyGroup, "trophy", 0, 0, 110, 116, 3)
	trophyText = text(trophyGroup, "", 300, 36, 60, { Align = 1, Color = GOLD_TEXT })
	trophyText.Frame.ZIndex = 6
	goldGroup = group(page, "Gold", 536, 1290, 324, 104)
	Hud.image(goldGroup, "panelDark", 24, 10, 300, 92, 0.95).ZIndex = 2
	fit(goldGroup, "coin", 0, 0, 104, 104, 3)
	goldText = text(goldGroup, "", 294, 28, 60, { Align = 1, Color = GOLD_TEXT })
	goldText.Frame.ZIndex = 6
	chestImage = fit(page, "chest_golden", 400, 1420, 280, 220, 3)
	chestName = text(page, "", 540, 1650, 32, { Align = 0.5, Color = CREAM })
	note = text(page, "", 540, 1694, 26, { Align = 0.5, Color = GOLD_TEXT })

	-- OK-knop (terug naar de lobby).
	local okHolder = Hud.frame(page, "Ok", 340, 1740, 400, 146)
	okHolder.ZIndex = 8
	okButton = Instance.new("Frame")
	okButton.Name = "Face"
	okButton.BackgroundTransparency = 1
	okButton.AnchorPoint = Vector2.new(0.5, 0.5)
	okButton.Position = UDim2.fromScale(0.5, 0.5)
	okButton.Size = UDim2.fromScale(1, 1)
	Hud.setDesign(okButton, 400, 146)
	okButton.Parent = okHolder
	Hud.image(okButton, "buttonBigBlue", 0, 0, 400, 146, 1.12).ZIndex = 8
	text(okButton, "OK", 200, 34, 68, { Align = 0.5, Ink = Hud.Inks.Blue }).Frame.ZIndex = 9
	local hit = Instance.new("TextButton")
	hit.Name = "Hit"
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 20
	hit.Parent = okHolder
	hit.MouseButton1Down:Connect(function()
		tween(okButton, 0.06, { Size = UDim2.fromScale(0.94, 0.94) })
	end)
	hit.Activated:Connect(function()
		tween(okButton, 0.2, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
		if not okButton.Visible then
			return
		end
		ResultScreen.hide()
		onOk()
	end)
end

---------------------------------------------------------------------------
-- Tonen
---------------------------------------------------------------------------

function ResultScreen.setNames(opponent: string, arena: string)
	oppName:set(opponent)
	oppArena:set(arena)
end

local function applyRewards(my: number, delay: number)
	local r = rewardsNow
	trophyGroup.Visible = r ~= nil
	goldGroup.Visible = r ~= nil and r.gold > 0
	chestImage.Visible = r ~= nil and r.chest ~= ""
	chestName:setVisible(r ~= nil and r.chest ~= "")
	note:set("")
	if not r then
		return
	end
	local change = r.trophyChange
	trophyText:setColor(if change < 0 then RED_TEXT elseif change > 0 then GOLD_TEXT else Hud.TextColor)
	popIn(trophyGroup, delay, 0.3, my)
	countUp(trophyText, change, "+", delay + 0.15, my)
	if r.gold > 0 then
		popIn(goldGroup, delay + 0.2, 0.3, my)
		countUp(goldText, r.gold, "+", delay + 0.35, my)
	end
	if r.chest ~= "" then
		local piece = HomeScreen.ChestArt[r.chest] or "chest_golden"
		Hud.apply(chestImage, piece)
		local aspect = chestImage:FindFirstChildOfClass("UIAspectRatioConstraint")
		local p = LobbyAtlas.Pieces[piece]
		if aspect and p then
			aspect.AspectRatio = p.Rect[3] / p.Rect[4]
		end
		local info = Progression.Chests[r.chest]
		chestName:set(if info then info.Name else "Kist")
		popIn(chestImage, delay + 0.5, 0.45, my)
	end
	if r.chestsFull then
		note:set("Kistvakken vol: open eerst een kist!")
		note:setColor(RED_TEXT)
	elseif r.newArena > 0 then
		local arena = Progression.Arenas[r.newArena]
		note:set(`Nieuwe arena: {if arena then arena.Name else ""}!`)
		note:setColor(GOLD_TEXT)
	elseif (r.passXp or 0) > 0 then
		local vip = if (r.vipGold or 0) > 0 then " (VIP: 2x goud)" else ""
		note:set(`+{r.passXp} Aura Pass XP{vip}`)
		note:setColor(Color3.fromRGB(170, 255, 140))
	end
end

function ResultScreen.show(outcome: string, crowns: { number })
	token += 1
	local my = token
	table.clear(finishers)
	crownsNow = { crowns[1] or 0, crowns[2] or 0 }
	local r = root
	if not r then
		return
	end
	r.Visible = true

	backdrop.BackgroundTransparency = 1
	tween(backdrop, 0.35, { BackgroundTransparency = 0.25 })

	-- Tegenstander en zijn kronen.
	for i, c in oppCrowns do
		Hud.apply(c, if i <= crownsNow[2] then "crownBigOn" else "crownBigOff")
		popIn(c, 0.25 + i * 0.08, 0.25, my)
	end

	-- Jij.
	local win = outcome == "win"
	rays.Visible = win
	local lines = speedLines
	if lines then
		lines.Visible = win
	end
	stopPetals()
	stopPetals = if win
		then Petals.start(page, { Count = 18, ZIndex = 2, Size = 0.032, Speed = 0.1 })
		else function() end
	ribbon.Visible = false
	verdict:setVisible(not win)
	myName:setColor(
		if outcome == "lose" then Color3.fromRGB(154, 163, 192) else Color3.fromRGB(159, 214, 255),
		Hud.Inks.Blue
	)
	if win then
		popIn(ribbon, 0.45, 0.35, my)
	elseif outcome == "lose" then
		verdict:set("Verloren")
		verdict:setColor(RED_TEXT, Hud.Inks.Red)
	else
		verdict:set("Gelijkspel")
		verdict:setColor(Color3.fromRGB(190, 220, 255), Hud.Inks.Blue)
	end
	for i, c in myCrowns do
		Hud.apply(c, "crownBigOff")
		local earned = i <= crownsNow[1]
		if earned then
			-- Lege kroon eerst, dan ploft de gouden erin (1,3x Back Out).
			task.delay(0.8 + i * 0.3, function()
				if my == token then
					Hud.apply(c, "crownBigOn")
					c.Size = UDim2.new(
						c:GetAttribute("FullX") :: number * 1.3,
						0,
						c:GetAttribute("FullY") :: number * 1.3,
						0
					)
					tween(c, 0.3, { Size = fullSize(c) }, Enum.EasingStyle.Back)
				end
			end)
			table.insert(finishers, function()
				Hud.apply(c, "crownBigOn")
				c.Size = fullSize(c)
			end)
		end
	end

	local rewardsAt = 1.0 + crownsNow[1] * 0.3
	applyRewards(my, rewardsAt)
	popIn(okButton, rewardsAt + 0.9, 0.3, my)
end

-- Beloningen komen net na het eindsignaal binnen.
function ResultScreen.setRewards(rewards: BattleTypes.BattleRewards?)
	rewardsNow = rewards
	local r = root
	if r and r.Visible then
		applyRewards(token, 1.0 + crownsNow[1] * 0.3)
	end
end

function ResultScreen.hide()
	token += 1
	table.clear(finishers)
	local r = root
	if r then
		r.Visible = false
	end
	stopPetals()
	stopPetals = function() end
	rewardsNow = nil
end

function ResultScreen.step(dt: number)
	local r = root
	if r and r.Visible and rays.Visible then
		rays.Rotation = (rays.Rotation + dt * 12) % 360
		-- Snelheidslijnen "trillen" zoals in een manga: elke 0,08 s een paar graden verspringen.
		local lines = speedLines
		if lines and lines.Visible then
			speedClock += dt
			if speedClock > 0.08 then
				speedClock = 0
				lines.Rotation = math.random(-4, 4)
			end
		end
	end
end

function ResultScreen.isVisible(): boolean
	local r = root
	return r ~= nil and r.Visible
end

return ResultScreen
