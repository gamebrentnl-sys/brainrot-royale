--!strict
-- Het scherm voor een vriendengevecht (knop "Met vriend" in de lobby).
--  * Code maken: je krijgt een code van 5 tekens met een klok (60 sec.). Geef hem aan je vriend, of druk
--    op Uitnodigen (Roblox-uitnodiging, de code zit er dan al in).
--  * Code invoeren: tik de code van je vriend in en druk op Speel.
--  * Kwam je vriend niet op tijd? Dan kies je Nieuwe code of Sluiten.
-- De server vertelt via FriendStatus hoe het gaat (zie BattleTypes.FriendStatus).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Audio = require(script.Parent.Audio)
local LobbyArt = require(script.Parent.LobbyArt)
local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors
local L = LobbyArt.Colors

local FriendBattle = {}

export type Actions = {
	create: () -> (),
	join: (code: string) -> (),
	cancel: () -> (),
}

local WIDTH = 420 -- ontwerpbreedte, zoals de lobby
local PANEL_W, PANEL_H = 360, 380
local MUTED = Color3.fromRGB(220, 230, 255)
local ERROR = Color3.fromRGB(255, 130, 130)

local gui: ScreenGui
local panel: Frame
local title: TextLabel
local views: { [string]: Frame } = {}
local actions: Actions

-- Menu
local codeBox: TextBox
local errorText: TextLabel
-- Code delen
local codeText: TextLabel
local hostClock: TextLabel
local inviteButton: TextButton
-- Bezig
local busyInfo: TextLabel
local busyClock: TextLabel
-- Verlopen
local expiredInfo: TextLabel

local view = "menu"
local myCode = ""
local expiresAt = 0
local busySince = 0

local function click()
	pcall(Audio.play, "UiClick")
end

local function showView(name: string, heading: string)
	view = name
	title.Text = heading
	for key, frame in views do
		frame.Visible = key == name
	end
end

local function newView(name: string): Frame
	local f = UIKit.frame(panel, name, UDim2.new(1, 0, 1, -56), UDim2.fromOffset(0, 56))
	f.ZIndex = panel.ZIndex + 1
	f.Visible = false
	views[name] = f
	return f
end

local function text(parent: Frame, value: string, y: number, h: number, pixels: number, color: Color3?): TextLabel
	local l = LobbyArt.label(parent, value, UDim2.new(1, -36, 0, h), UDim2.fromOffset(18, y), pixels, 1.5)
	l.TextWrapped = true
	l.TextColor3 = color or MUTED
	l.ZIndex = parent.ZIndex + 2
	return l
end

local function button(
	parent: Frame,
	label: string,
	color: Color3,
	dark: Color3,
	width: number,
	x: number,
	y: number,
	onClick: () -> ()
): TextButton
	local b = LobbyArt.button(parent, label, color, dark, UDim2.fromOffset(width, 50), UDim2.new(0.5, x, 0, y), 19)
	b.Activated:Connect(function()
		click()
		onClick()
	end)
	return b
end

-- "K7XQ2" -> "K 7 X Q 2": makkelijker voor te lezen aan je vriend.
local function spaced(code: string): string
	return (string.gsub(code, "(.)", "%1 ")):sub(1, -2)
end

local function submitCode()
	local code = string.upper((string.gsub(codeBox.Text, "[%s%-]", "")))
	if #code ~= GameConfig.FriendBattle.CodeLength then
		errorText.Text = `Een code heeft {GameConfig.FriendBattle.CodeLength} tekens.`
		UIKit.pop(errorText, 1.15, 0.2)
		return
	end
	errorText.Text = ""
	busySince = os.clock()
	busyInfo.Text = "Code van je vriend opzoeken..."
	showView("busy", "VERBINDEN")
	actions.join(code)
end

local function invite()
	task.spawn(function()
		local player = Players.LocalPlayer
		local okCan, canInvite = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if not okCan or not canInvite then
			errorText.Text = ""
			hostClock.Text = "Uitnodigen lukt hier niet. Geef je vriend de code."
			return
		end
		local options = Instance.new("ExperienceInviteOptions")
		options.PromptMessage = "Speel een vriendengevecht met mij!"
		options.LaunchData = myCode
		pcall(function()
			SocialService:PromptGameInvite(player, options)
		end)
	end)
end

function FriendBattle.init(playerGui: PlayerGui, a: Actions)
	actions = a
	local root = Instance.new("ScreenGui")
	root.Name = "FriendBattle"
	root.ResetOnSpawn = false
	root.IgnoreGuiInset = true
	root.DisplayOrder = 28 -- onder het zoekscherm (30), boven de lobby
	root.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	root.Enabled = false
	gui = root

	local shade = UIKit.frame(root, "Shade", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.new(0, 0, 0))
	shade.BackgroundTransparency = 0.4
	shade.Active = true

	local canvas = UIKit.frame(root, "Canvas", UDim2.fromOffset(WIDTH, PANEL_H + 20), UDim2.fromScale(0.5, 0.5))
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	local scale = UIKit.scale(canvas)

	panel = UIKit.plate(canvas, "Panel", UDim2.fromOffset(PANEL_W, PANEL_H), UDim2.fromScale(0.5, 0.5), L.Background)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.ZIndex = 2

	title = LobbyArt.label(panel, "", UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 14), 24, 2.5)
	title.TextColor3 = C.Gold
	title.ZIndex = 5

	-- Menu: code maken of invoeren.
	do
		local v = newView("menu")
		text(v, "Speel tegen een vriend. Telt niet voor trofeeën.", 0, 40, 14)
		button(v, "CODE MAKEN", L.Yellow, L.YellowDark, 230, 0, 72, function()
			errorText.Text = ""
			busySince = os.clock()
			busyInfo.Text = "Code maken..."
			showView("busy", "EVEN WACHTEN")
			actions.create()
		end)
		text(v, "Of tik de code van je vriend in:", 112, 24, 14)

		local boxBack = UIKit.frame(v, "CodeBack", UDim2.fromOffset(170, 50), UDim2.new(0.5, -86, 0, 166))
		boxBack.AnchorPoint = Vector2.new(0.5, 0.5)
		boxBack.BackgroundColor3 = L.BackgroundDark
		boxBack.ZIndex = v.ZIndex + 1
		UIKit.corner(boxBack, 8)
		UIKit.stroke(boxBack, 2)
		local box = Instance.new("TextBox")
		box.Name = "Code"
		box.BackgroundTransparency = 1
		box.Size = UDim2.new(1, -12, 1, 0)
		box.Position = UDim2.fromOffset(6, 0)
		box.Font = UIKit.Fonts.Title
		box.TextSize = 26
		box.TextColor3 = C.White
		box.PlaceholderText = "CODE"
		box.PlaceholderColor3 = Color3.fromRGB(120, 140, 200)
		box.Text = ""
		box.ClearTextOnFocus = false
		box.ZIndex = boxBack.ZIndex + 1
		box.Parent = boxBack
		codeBox = box
		box:GetPropertyChangedSignal("Text"):Connect(function()
			local clean = string.upper(string.sub(box.Text, 1, 8))
			if clean ~= box.Text then
				box.Text = clean
			end
		end)
		box.FocusLost:Connect(function(enterPressed)
			if enterPressed and view == "menu" then
				submitCode()
			end
		end)
		button(v, "SPEEL", C.Green, C.GreenDark, 130, 94, 166, submitCode)

		errorText = text(v, "", 198, 40, 14, ERROR)
		button(v, "SLUITEN", L.Red, L.RedDark, 170, 0, 280, function()
			FriendBattle.hide()
		end)
	end

	-- Je eigen code delen en wachten.
	do
		local v = newView("host")
		text(v, "Geef deze code aan je vriend:", 0, 24, 14)
		local codePlate = UIKit.frame(v, "CodePlate", UDim2.fromOffset(250, 70), UDim2.new(0.5, 0, 0, 66))
		codePlate.AnchorPoint = Vector2.new(0.5, 0.5)
		codePlate.BackgroundColor3 = L.BackgroundDark
		codePlate.ZIndex = v.ZIndex + 1
		UIKit.corner(codePlate, 10)
		UIKit.stroke(codePlate, 2, C.Gold, 0.2)
		codeText = LobbyArt.label(codePlate, "", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 40, 2.5)
		codeText.TextColor3 = C.Gold
		codeText.ZIndex = codePlate.ZIndex + 2
		hostClock = text(v, "", 110, 44, 14)
		inviteButton = button(v, "UITNODIGEN", L.Blue, L.BlueDark, 230, 0, 190, invite)
		button(v, "ANNULEREN", L.Red, L.RedDark, 170, 0, 280, function()
			FriendBattle.hide() -- stuurt "annuleren" naar de server
		end)
	end

	-- Bezig: code maken, opzoeken, verbinden.
	do
		local v = newView("busy")
		busyClock = LobbyArt.label(v, "", UDim2.new(1, -20, 0, 40), UDim2.fromOffset(10, 40), 30, 2)
		busyClock.ZIndex = v.ZIndex + 2
		busyInfo = text(v, "", 100, 60, 15)
	end

	-- Verlopen: opnieuw of sluiten.
	do
		local v = newView("expired")
		expiredInfo = text(v, "", 20, 80, 15)
		button(v, "NIEUWE CODE", L.Yellow, L.YellowDark, 230, 0, 190, function()
			busySince = os.clock()
			busyInfo.Text = "Code maken..."
			showView("busy", "EVEN WACHTEN")
			actions.create()
		end)
		button(v, "SLUITEN", L.Red, L.RedDark, 170, 0, 280, function()
			FriendBattle.hide()
		end)
	end

	local function fit()
		local size = root.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		local width = math.min(size.X, size.Y * 9 / 16)
		scale.Scale = width / WIDTH
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	root.Parent = playerGui
	fit()

	-- Klok van de code laten aflopen.
	RunService.RenderStepped:Connect(function()
		if not root.Enabled then
			return
		end
		if view == "host" then
			local left = math.max(0, math.ceil(expiresAt - os.clock()))
			hostClock.Text = `Wachten op je vriend... nog {left // 60}:{string.format("%02d", left % 60)}`
			hostClock.TextColor3 = if left <= 10 then ERROR else MUTED
		elseif view == "busy" then
			local elapsed = os.clock() - busySince
			busyClock.Text = string.rep(".", math.floor(elapsed * 3) % 4)
		end
	end)
end

-- Opent het menu (knop "Met vriend").
function FriendBattle.open()
	codeBox.Text = ""
	errorText.Text = ""
	showView("menu", "VRIENDENGEVECHT")
	gui.Enabled = true
	UIKit.pop(panel, 0.85, 0.25)
	pcall(Audio.play, "UiOpen")
end

-- Sluit het scherm. Staat er nog een code klaar, dan ruimt de server die op.
function FriendBattle.hide()
	if gui.Enabled and view == "host" then
		actions.cancel()
	end
	gui.Enabled = false
	view = "menu"
end

-- Sluit het scherm zonder iets naar de server te sturen (het gevecht begint, of je zoekt een gewone tegenstander).
function FriendBattle.close()
	gui.Enabled = false
	view = "menu"
end

function FriendBattle.isVisible(): boolean
	return gui.Enabled
end

-- Bericht van de server.
function FriendBattle.apply(status: BattleTypes.FriendStatus)
	if typeof(status) ~= "table" or typeof(status.state) ~= "string" then
		return
	end
	local state = status.state
	if state == "idle" then
		FriendBattle.close()
		return
	end
	if not gui.Enabled then
		gui.Enabled = true
		UIKit.pop(panel, 0.85, 0.25)
	end
	if state == "hosting" then
		myCode = status.code or ""
		expiresAt = os.clock() + (status.expiresIn or GameConfig.FriendBattle.CodeTimeout)
		codeText.Text = spaced(myCode)
		inviteButton.Visible = true
		showView("host", "JOUW CODE")
		UIKit.pop(codeText, 1.3, 0.3)
	elseif state == "joining" then
		busySince = os.clock()
		busyInfo.Text = "Code van je vriend opzoeken..."
		showView("busy", "VERBINDEN")
	elseif state == "found" then
		busyInfo.Text = status.opponent or "Je vriend"
		showView("busy", "VRIEND GEVONDEN!")
		UIKit.pop(panel, 1.1, 0.3)
		pcall(Audio.play, "UiOpen")
	elseif state == "teleporting" then
		busyInfo.Text = "Je gaat samen naar een eigen server..."
		showView("busy", "OP NAAR DE ARENA")
	elseif state == "expired" then
		expiredInfo.Text =
			`Je vriend kwam niet binnen {GameConfig.FriendBattle.CodeTimeout} seconden. Maak een nieuwe code of probeer het later.`
		showView("expired", "CODE VERLOPEN")
		pcall(Audio.play, "CardDeny")
	elseif state == "error" then
		showView("menu", "VRIENDENGEVECHT")
		errorText.Text = status.message or "Dat lukte niet."
		UIKit.pop(errorText, 1.15, 0.2)
		pcall(Audio.play, "CardDeny")
	end
end

return FriendBattle
