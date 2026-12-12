--!strict
-- Pop-ups voor de dagelijkse beloning en de speeltijd-cadeaus, precies volgens de goedgekeurde mockup
-- (/mnt/project-files/beloningen/mockup-beloningen.png, tekenscript tools/ui_v3/mock_rewards.js).
-- Maten in mockup-pixels (1080x1920), zoals Hud.luau. De server beslist alles: deze module laat alleen
-- zien wat er in het profiel staat en stuurt "Daily" of "Gift" als je op Pak! tikt.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Audio = require(script.Parent.Audio)
local ChestReveal = require(script.Parent.ChestReveal)
local HomeScreen = require(script.Parent.HomeScreen)
local Hud = require(script.Parent.Hud)
local ProfileClient = require(script.Parent.ProfileClient)

local RewardsUI = {}

local W, H = 1080, 1920
local CREAM = Color3.fromRGB(255, 246, 216)
local SOFT = Color3.fromRGB(201, 216, 255)
local INK_GOLD = Color3.fromRGB(58, 26, 4)
local INK_GREEN = Color3.fromRGB(18, 61, 16)
local INK_EPIC = Color3.fromRGB(63, 15, 128)
local GREEN_TEXT = Color3.fromRGB(170, 255, 140)
local EPIC_TEXT = Color3.fromRGB(255, 224, 255)

-- Korte namen van kisten op de tegels.
local SHORT_NAME: { [string]: string } = {
	Snack = "Snack Box",
	Golden = "Lunchbox",
	Giant = "Fridge",
	Magic = "Magic Box",
}

type Tile = {
	Face: Frame,
	Icon: ImageLabel,
	Label: Hud.Text?,
}

type Popup = {
	Kind: string, -- "Daily" of "Gift"
	Root: Frame,
	Page: Frame,
	Content: Frame?,
	Tiles: { Tile },
	Timer: Hud.Text?,
	BarFill: ImageLabel?,
	BarText: Hud.Text?,
	Waiting: boolean,
	State: string,
}

local column: Frame
local current: Popup? = nil
local autoShownDay = -1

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

-- Plaatje van een beloning en het label eronder.
local function rewardArt(reward: Progression.Reward): (string, string, boolean)
	local arena = Progression.arenaFor((ProfileClient.get() :: any).Trophies or 0).Index
	if reward.Kind == "Gold" then
		return "gold_pile", tostring(Progression.rewardAmount(reward, arena)), true
	elseif reward.Kind == "Gems" then
		return "gem_pile", tostring(Progression.rewardAmount(reward, arena)), true
	end
	local chest = reward.Chest or "Snack"
	return HomeScreen.ChestArt[chest] or "chest_snack", SHORT_NAME[chest] or chest, false
end

---------------------------------------------------------------------------
-- Gemeenschappelijk: donker scherm, paneel, lint, sluitknop
---------------------------------------------------------------------------

function RewardsUI.close()
	local popup = current
	if not popup then
		return
	end
	current = nil
	local root = popup.Root
	tween(popup.Page, 0.15, { Size = UDim2.fromScale(0.9, 0.9) })
	task.delay(0.15, function()
		root:Destroy()
	end)
end

local function shell(kind: string, ribbonPiece: string, title: string, titleInk: Color3?, panelH: number): Popup
	RewardsUI.close()
	local root = Instance.new("Frame")
	root.Name = "Rewards" .. kind
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = 70
	root.Parent = column

	local dim = Instance.new("TextButton")
	dim.Name = "Dim"
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BorderSizePixel = 0
	dim.BackgroundColor3 = Color3.fromRGB(6, 10, 44)
	dim.BackgroundTransparency = 1
	dim.Size = UDim2.fromScale(1, 1)
	dim.ZIndex = 70
	dim.Parent = root
	tween(dim, 0.2, { BackgroundTransparency = 0.26 })
	dim.Activated:Connect(RewardsUI.close)

	local page = Instance.new("Frame")
	page.Name = "Page"
	page.BackgroundTransparency = 1
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromScale(1, 1)
	page.ZIndex = 71
	Hud.setDesign(page, W, H)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / H
	aspect.Parent = page
	page.Parent = root

	local panel = group(page, "Panel", 40, 300, 1000, panelH)
	-- Tikken op het paneel zelf sluit niet (alleen tikken ernaast).
	local block = Instance.new("TextButton")
	block.Name = "Block"
	block.Text = ""
	block.BackgroundTransparency = 1
	block.Size = UDim2.fromScale(1, 1)
	block.Parent = panel
	image(panel, "panelBlue", 0, 0, 1000, panelH, 1.5)
	pop(panel, 0.6, 0.32)

	local ribbon = group(page, "Title", 150, 230, 780, 168)
	image(ribbon, ribbonPiece, 0, 0, 780, 168, 1.4)
	text(ribbon, title, 390, 24, 62, { Align = 0.5, Ink = titleInk })
	pop(ribbon, 0.3, 0.4)

	local close = group(page, "Close", 970, 260, 84, 88)
	image(close, "closeX", 0, 0, 84, 88)
	makePressable(close, RewardsUI.close)

	return {
		Kind = kind,
		Root = root,
		Page = page,
		Content = nil,
		Tiles = {},
		Timer = nil,
		Waiting = false,
		State = "",
	}
end

-- Tegel met (dag-)titel, 3D-icoon en hoeveelheid. `state`: "done", "ready", "next" of "locked".
local function tile(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	state: string,
	panelPiece: string,
	art: string,
	iconBox: { number }
): (Frame, ImageLabel)
	local face = group(parent, "Tile", x, y, w, h)
	if state == "ready" then
		local rays = image(face, "rays", -w * 0.45, -h * 0.45, w * 1.9, w * 1.9)
		rays.ImageColor3 = Color3.fromRGB(255, 243, 160)
		rays.ImageTransparency = 0.15
		rays.Name = "Rays"
		rays.Position = UDim2.fromScale(0.5, 0.5)
		rays.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	image(face, panelPiece, 0, 0, w, h, 1)
	local icon = Hud.imageFit(face, art, iconBox[1], iconBox[2], iconBox[3], iconBox[4])
	if state == "done" then
		icon.ImageTransparency = 0.55
		icon.ImageColor3 = Color3.fromRGB(150, 150, 170)
	elseif state == "locked" then
		icon.ImageColor3 = Color3.fromRGB(210, 210, 220)
	end
	return face, icon
end

local function check(face: Frame, x: number, y: number)
	local c = image(face, "check", x, y, 88, 88)
	c.Name = "Check"
end

---------------------------------------------------------------------------
-- Dagelijkse beloning
---------------------------------------------------------------------------

local function dailyState(data: Progression.ProfileData): (boolean, number, number)
	local ready = ProfileClient.dailyReady()
	local count = #Progression.DailyRewards
	-- `done` = hoeveel tegels van deze week al gepakt zijn; `focus` = de tegel van vandaag of morgen.
	local done
	if ready then
		done = data.DailyStep % count
	else
		done = if data.DailyStep > 0 then (data.DailyStep - 1) % count + 1 else 0
	end
	local focus = if done >= count then 1 else done + 1
	return ready, done, focus
end

local function renderDaily(popup: Popup)
	local data = ProfileClient.get()
	if not data then
		return
	end
	local ready, done, focus = dailyState(data)
	local state = `{ready}/{data.DailyStep}`
	if state == popup.State then
		return
	end
	popup.State = state
	if popup.Content then
		(popup.Content :: Frame):Destroy()
	end
	local content = Hud.frame(popup.Page, "Content", 0, 0, W, H)
	content.ZIndex = 72
	popup.Content = content
	popup.Tiles = {}
	popup.Waiting = false

	text(content, "Kom elke dag terug voor een beloning!", 540, 412, 34, { Align = 0.5, Color = CREAM })
	image(content, "pill", 330, 462, 420, 60, 0.9)
	local week = (data.DailyStep - (if ready then 0 else 1)) // #Progression.DailyRewards + 1
	text(content, `Week {math.max(1, week)}`, 540, 472, 36, { Align = 0.5, Color = Color3.fromRGB(255, 209, 102) })

	local tw, th, gap = 214, 270, 26
	local x0 = 40 + (1000 - (4 * tw + 3 * gap)) / 2
	for i, reward in Progression.DailyRewards do
		local x, y, w
		if i <= 4 then
			x, y, w = x0 + (i - 1) * (tw + gap), 550, tw
		elseif i <= 6 then
			x, y, w = x0 + (i - 5) * (tw + gap), 850, tw
		else
			x, y, w = x0 + 2 * (tw + gap), 850, 2 * tw + gap
		end
		local big = i == #Progression.DailyRewards
		local tileState = if i <= done then "done" elseif ready and i == focus then "ready" else "next"
		local panelPiece = if tileState == "ready"
			then "panelGold"
			elseif tileState == "done" then "panelDark"
			elseif big then "panelEpic"
			else "panelBlue"
		local art, label, isNumber = rewardArt(reward)
		local iconBox = if big then { w * 0.18, 52, w * 0.64, th - 150 } else { 16, 52, w - 32, th - 120 }
		local face, icon = tile(content, x, y, w, th, tileState, panelPiece, art, iconBox)
		local titleOpts: Hud.TextOptions = if tileState == "ready"
			then { Align = 0.5, Color = Color3.new(1, 1, 1), Ink = INK_GOLD }
			else { Align = 0.5, Color = CREAM }
		text(face, `Dag {i}`, w / 2, 14, 30, titleOpts)
		local amount
		if big then
			amount = text(face, label, w / 2, th - 92, 32, { Align = 0.5 })
			text(
				face,
				"Epische kaart gegarandeerd!",
				w / 2,
				th - 52,
				24,
				{ Align = 0.5, Color = EPIC_TEXT, Ink = INK_EPIC }
			)
		else
			amount = text(
				face,
				label,
				w / 2,
				th - 62,
				if isNumber then 40 else 28,
				if tileState == "ready" then { Align = 0.5, Ink = INK_GOLD } else { Align = 0.5 }
			)
		end
		if tileState == "done" then
			check(face, w / 2 - 44, th / 2 - 54)
		end
		popup.Tiles[i] = { Face = face, Icon = icon, Label = amount }
		pop(face, 0.5, 0.3 + i * 0.03)
	end

	local button = group(content, "Claim", 300, 1200, 480, 170)
	if ready then
		image(button, "buttonBigGreen", 0, 0, 480, 170, 1.3)
		text(button, "Pak!", 240, 40, 76, { Align = 0.5, Ink = INK_GREEN })
		makePressable(button, function()
			if popup.Waiting then
				return
			end
			popup.Waiting = true
			ProfileClient.send("Daily")
			task.delay(2, function()
				popup.Waiting = false
			end)
		end)
		popup.Timer = nil
	else
		image(button, "buttonBigBlue", 0, 0, 480, 170, 1.3)
		text(button, "Morgen weer!", 240, 34, 50, { Align = 0.5 })
		popup.Timer = text(button, "", 240, 96, 32, { Align = 0.5, Color = CREAM })
	end
	text(content, "Nieuwe beloning elke dag om 01:00.", 540, 1400, 28, { Align = 0.5, Color = SOFT })
	text(content, "Dag gemist? Geen zorgen, je gaat verder waar je was.", 540, 1440, 28, { Align = 0.5, Color = SOFT })
end

function RewardsUI.openDaily()
	if not ProfileClient.get() then
		return
	end
	sound("UiOpen")
	local popup = shell("Daily", "ribbonGold", "Dagelijkse beloning", INK_GOLD, 1200)
	current = popup
	renderDaily(popup)
end

---------------------------------------------------------------------------
-- Speeltijd-cadeaus
---------------------------------------------------------------------------

local BAR_X, BAR_Y, BAR_W, BAR_H = 120, 472, 840, 56

local function formatPlayed(seconds: number): string
	-- In Studio lopen de tijden 60x sneller; toon de "echte" minuten.
	local minutes = math.floor(seconds / Progression.TimeScale / 60)
	if minutes >= 60 then
		local h, m = minutes // 60, minutes % 60
		return if m == 0 then `{h} uur` else `{h} uur {m} min`
	end
	return `{minutes} min`
end

local function giftTime(minutes: number): string
	if minutes >= 60 then
		local hours = minutes / 60
		return if hours % 1 == 0 then `{hours} uur` else (string.gsub(string.format("%.1f uur", hours), "%.", ","))
	end
	return `{minutes} min`
end

local function renderGift(popup: Popup)
	local data = ProfileClient.get()
	if not data then
		return
	end
	local readyCount, nextIndex = ProfileClient.giftStatus()
	local claimed = if data.PlayDay == Progression.dayIndex(ProfileClient.now()) then data.PlayClaimed else 0
	local state = `{claimed}/{readyCount}`
	if state == popup.State then
		return
	end
	popup.State = state
	if popup.Content then
		(popup.Content :: Frame):Destroy()
	end
	local content = Hud.frame(popup.Page, "Content", 0, 0, W, H)
	content.ZIndex = 72
	popup.Content = content
	popup.Tiles = {}
	popup.Waiting = false

	text(content, "Hoe langer je speelt, hoe meer cadeaus!", 540, 412, 34, { Align = 0.5, Color = CREAM })
	image(content, "barTrack", BAR_X, BAR_Y, BAR_W, BAR_H, 1.5)
	popup.BarFill = image(content, "barGold", BAR_X + 4, BAR_Y + 4, BAR_W - 8, BAR_H - 8, 1.6)
	popup.BarText = text(content, "", 540, BAR_Y + 10, 34, { Align = 0.5 })

	local tw, th, gap = 290, 300, 30
	local x0 = 40 + (1000 - (3 * tw + 2 * gap)) / 2
	for i, gift in Progression.PlaytimeGifts do
		local col, row = (i - 1) % 3, (i - 1) // 3
		local x, y = x0 + col * (tw + gap), 570 + row * (th + 30)
		local tileState = if i <= claimed
			then "done"
			elseif i <= claimed + readyCount then "ready"
			elseif i == nextIndex then "next"
			else "locked"
		local panelPiece = if tileState == "ready"
			then "panelGold"
			elseif tileState == "done" then "panelDark"
			elseif tileState == "next" then "panelBlue"
			else "panelSteel"
		local art, label, isNumber = rewardArt(gift.Reward)
		local face, icon = tile(content, x, y, tw, th, tileState, panelPiece, art, { 22, 26, tw - 44, th - 120 })
		text(
			face,
			label,
			tw / 2,
			th - 96,
			if isNumber then 38 else 28,
			if tileState == "ready" then { Align = 0.5, Ink = INK_GOLD } else { Align = 0.5 }
		)
		image(face, "pill", 24, th - 54, tw - 48, 46, 0.72)
		local sub
		if tileState == "ready" then
			sub = text(face, "Pak!", tw / 2, th - 48, 30, { Align = 0.5, Color = GREEN_TEXT, Ink = INK_GREEN })
		else
			sub = text(face, giftTime(gift.Minutes), tw / 2, th - 48, 30, { Align = 0.5 })
		end
		if tileState == "done" then
			check(face, tw / 2 - 44, 50)
		elseif tileState == "locked" then
			image(face, "lock", tw - 64, 8, 56, 56)
		end
		popup.Tiles[i] = { Face = face, Icon = icon, Label = if tileState == "next" then sub else nil }
		pop(face, 0.5, 0.3 + i * 0.03)
	end

	local button = group(content, "Claim", 300, 1230, 480, 170)
	if readyCount > 0 then
		image(button, "buttonBigGreen", 0, 0, 480, 170, 1.3)
		text(button, "Pak!", 240, 40, 76, { Align = 0.5, Ink = INK_GREEN })
		makePressable(button, function()
			if popup.Waiting then
				return
			end
			popup.Waiting = true
			ProfileClient.send("Gift")
			task.delay(2, function()
				popup.Waiting = false
			end)
		end)
		popup.Timer = nil
	else
		image(button, "buttonBigBlue", 0, 0, 480, 170, 1.3)
		text(button, if nextIndex then "Volgend cadeau" else "Morgen weer!", 240, 34, 46, { Align = 0.5 })
		popup.Timer = text(button, "", 240, 96, 32, { Align = 0.5, Color = CREAM })
	end
	text(content, "Elke dag om 01:00 beginnen de cadeaus opnieuw.", 540, 1430, 28, { Align = 0.5, Color = SOFT })
end

function RewardsUI.openGift()
	if not ProfileClient.get() then
		return
	end
	sound("UiOpen")
	local popup = shell("Gift", "ribbonRed", "Speeltijd-cadeaus", nil, 1200)
	current = popup
	renderGift(popup)
end

---------------------------------------------------------------------------
-- Bijwerken en beloning pakken
---------------------------------------------------------------------------

-- Elke kwartseconde (vanuit LobbyUI): timers, de balk en of er iets klaar kwam.
function RewardsUI.update()
	local popup = current
	if not popup then
		return
	end
	local now = ProfileClient.now()
	if popup.Kind == "Daily" then
		renderDaily(popup)
		if popup.Timer then
			popup.Timer:set(ProfileClient.formatLeft(Progression.nextDayAt(now) - now))
		end
		return
	end
	renderGift(popup)
	local played = ProfileClient.playSeconds()
	local total = Progression.giftSeconds(#Progression.PlaytimeGifts)
	local frac = math.clamp(played / total, 0, 1)
	local fill = popup.BarFill
	if fill then
		local w = frac * (BAR_W - 8)
		fill.Visible = w >= (BAR_H - 8) * 0.7
		Hud.place(fill, fill.Parent :: Instance, BAR_X + 4, BAR_Y + 4, math.max(1, w), BAR_H - 8)
	end
	if popup.BarText then
		popup.BarText:set(`Vandaag gespeeld: {formatPlayed(played)}`)
	end
	local _, nextIndex, left = ProfileClient.giftStatus()
	local leftText = if nextIndex then ProfileClient.formatLeft(left) else ""
	if popup.Timer then
		popup.Timer:set(if nextIndex then leftText else ProfileClient.formatLeft(Progression.nextDayAt(now) - now))
	end
	if nextIndex then
		local t = popup.Tiles[nextIndex]
		if t and t.Label then
			t.Label:set(leftText)
		end
	end
end

-- Zwevend "+50" met icoon vanaf een tegel omhoog.
local function floatAmount(popup: Popup, tileView: Tile, piece: string, amount: number)
	local abs = tileView.Face.Parent :: Frame
	local pagePos = popup.Page.AbsolutePosition
	local scale = popup.Page.AbsoluteSize.X / W
	local cx = (abs.AbsolutePosition.X + abs.AbsoluteSize.X / 2 - pagePos.X) / scale
	local cy = (abs.AbsolutePosition.Y + abs.AbsoluteSize.Y / 2 - pagePos.Y) / scale
	local fly = group(popup.Page, "Fly", cx - 160, cy - 70, 320, 140)
	local holder = fly.Parent :: Frame
	holder.ZIndex = 90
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

-- De server gaf een beloning: laat hem zien.
function RewardsUI.claimed(result: BattleTypes.RewardResult)
	sound("CrownGet")
	local popup = current
	if result.chest then
		-- Kist: meteen openen in de kist-onthulling (de pop-up gaat dicht).
		RewardsUI.close()
		ChestReveal.play(column, result.chest :: BattleTypes.ChestReward, nil)
		return
	end
	if popup and popup.Kind == result.source then
		local t = popup.Tiles[result.index]
		if t then
			pop(t.Face, 1.25, 0.3)
			floatAmount(popup, t, if result.kind == "Gems" then "gem_pile" else "gold_pile", result.amount)
		end
	end
end

-- Eerste keer vandaag in de lobby en de beloning ligt klaar: pop-up vanzelf openen.
function RewardsUI.autoShow()
	if current or not ProfileClient.dailyReady() then
		return
	end
	local today = Progression.dayIndex(ProfileClient.now())
	if autoShownDay == today then
		return
	end
	autoShownDay = today
	RewardsUI.openDaily()
end

function RewardsUI.isOpen(): boolean
	return current ~= nil
end

function RewardsUI.init(columnFrame: Frame)
	column = columnFrame
end

return RewardsUI
