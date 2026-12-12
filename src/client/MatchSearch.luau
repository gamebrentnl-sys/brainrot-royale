--!strict
-- Het zoekscherm na de Gevecht-knop: "Tegenstander zoeken..." met een klok en een knop Annuleren.
-- De server vertelt via MatchStatus hoe het gaat (zie BattleTypes.MatchStatus).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Audio = require(script.Parent.Audio)
local LobbyArt = require(script.Parent.LobbyArt)
local ProfileClient = require(script.Parent.ProfileClient)
local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors
local L = LobbyArt.Colors

local MatchSearch = {}

local WIDTH = 420 -- ontwerpbreedte, zoals de lobby

local gui: ScreenGui
local panel: Frame
local title: TextLabel
local clock: TextLabel
local info: TextLabel
local trophy: Frame
local trophyText: TextLabel
local cancelButton: TextButton
local onCancel: () -> () = function() end

local state = "idle"
local startedAt = 0
local botIn: number? = nil

local function setTexts(t: string, i: string, showCancel: boolean)
	title.Text = t
	info.Text = i
	cancelButton.Visible = showCancel
end

function MatchSearch.init(playerGui: PlayerGui, cancelCallback: () -> ())
	onCancel = cancelCallback
	local root = Instance.new("ScreenGui")
	root.Name = "MatchSearch"
	root.ResetOnSpawn = false
	root.IgnoreGuiInset = true
	root.DisplayOrder = 30
	root.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	root.Enabled = false
	gui = root

	local shade = UIKit.frame(root, "Shade", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.new(0, 0, 0))
	shade.BackgroundTransparency = 0.4
	shade.Active = true

	-- Alles staat op een 420-breed vlak in het midden dat meeschaalt met de 9:16-kolom.
	local canvas = UIKit.frame(root, "Canvas", UDim2.fromOffset(WIDTH, 300), UDim2.fromScale(0.5, 0.5))
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	local scale = UIKit.scale(canvas)

	panel = UIKit.plate(canvas, "Panel", UDim2.fromOffset(340, 280), UDim2.fromScale(0.5, 0.5), L.Background)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.ZIndex = 2

	title = LobbyArt.label(panel, "TEGENSTANDER ZOEKEN", UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 14), 24, 2.5)
	title.TextColor3 = C.Gold
	title.ZIndex = 5

	trophy = LobbyArt.trophy(panel, 56, UDim2.new(0.5, -34, 0, 88))
	trophyText = LobbyArt.label(panel, "0", UDim2.fromOffset(110, 40), UDim2.new(0.5, -4, 0, 68), 30, 2.5)
	trophyText.TextXAlignment = Enum.TextXAlignment.Left
	trophyText.ZIndex = 5

	clock = LobbyArt.label(panel, "0:00", UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 122), 26, 2)
	clock.ZIndex = 5

	info = LobbyArt.label(panel, "", UDim2.new(1, -36, 0, 40), UDim2.fromOffset(18, 154), 14, 1.5)
	info.TextWrapped = true
	info.TextColor3 = Color3.fromRGB(220, 230, 255)
	info.ZIndex = 5

	local button =
		LobbyArt.button(panel, "ANNULEREN", L.Red, L.RedDark, UDim2.fromOffset(190, 52), UDim2.new(0.5, 0, 1, -42), 20)
	cancelButton = button
	button.Activated:Connect(function()
		if state == "searching" then
			pcall(Audio.play, "UiClick")
			MatchSearch.hide()
			onCancel()
		end
	end)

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

	-- Klok laten lopen en de trofee laten "ademen".
	RunService.RenderStepped:Connect(function()
		if not root.Enabled then
			return
		end
		local elapsed = os.clock() - startedAt
		clock.Text = string.format("%d:%02d", elapsed // 60, math.floor(elapsed % 60))
		local pulse = 1 + 0.08 * math.sin(elapsed * 5)
		UIKit.scale(trophy).Scale = pulse
		if state == "searching" then
			local dots = string.rep(".", math.floor(elapsed * 2) % 4)
			title.Text = "TEGENSTANDER ZOEKEN" .. dots
		end
	end)
end

-- Meteen laten zien als je op Gevecht drukt (nog voor de server antwoordt).
function MatchSearch.show()
	local data = ProfileClient.get()
	trophyText.Text = if data then tostring(data.Trophies) else ""
	state = "searching"
	startedAt = os.clock()
	botIn = nil
	setTexts("TEGENSTANDER ZOEKEN", "We zoeken iemand met ongeveer evenveel trofeeën.", true)
	gui.Enabled = true
	UIKit.pop(panel, 0.85, 0.25)
end

function MatchSearch.hide()
	state = "idle"
	gui.Enabled = false
end

function MatchSearch.isVisible(): boolean
	return gui.Enabled
end

-- Bericht van de server.
function MatchSearch.apply(status: BattleTypes.MatchStatus)
	if typeof(status) ~= "table" or typeof(status.state) ~= "string" then
		return
	end
	if status.state == "idle" then
		MatchSearch.hide()
		return
	end
	if not gui.Enabled then
		MatchSearch.show()
	end
	state = status.state
	if status.state == "searching" then
		botIn = status.botIn
		local wait = botIn
		setTexts(
			"TEGENSTANDER ZOEKEN",
			if wait
				then `We zoeken iemand met ongeveer evenveel trofeeën. Niemand na {math.floor(wait)} sec.? Dan speel je tegen de bot.`
				else "We zoeken iemand met ongeveer evenveel trofeeën.",
			true
		)
	elseif status.state == "found" then
		setTexts("TEGENSTANDER GEVONDEN!", status.opponent or "", false)
		UIKit.pop(panel, 1.1, 0.3)
		pcall(Audio.play, "UiOpen")
	elseif status.state == "teleporting" then
		setTexts("OP NAAR DE ARENA", "Je gaat naar de server van je gevecht...", false)
	elseif status.state == "waiting" then
		startedAt = os.clock()
		setTexts("BIJNA ZOVER", "Wachten tot je tegenstander er ook is...", false)
	end
end

return MatchSearch
