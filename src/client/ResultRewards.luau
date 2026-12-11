--!strict
-- Beloningen op het eindscherm van een gevecht: trofeeën erbij of eraf, goud en de kist die je won.
-- Wordt in het eindscherm van BattleUI gezet (het frame "Result").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Progression = require(ReplicatedStorage.Shared.Progression)
local LobbyArt = require(script.Parent.LobbyArt)
local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors

local ResultRewards = {}

function ResultRewards.show(gui: ScreenGui?, rewards: BattleTypes.BattleRewards?)
	if not gui then
		return
	end
	local result = gui:FindFirstChild("Result")
	if not (result and result:IsA("Frame")) then
		return
	end
	local old = result:FindFirstChild("Rewards")
	if old then
		old:Destroy()
	end
	if not rewards then
		return
	end

	local holder = UIKit.frame(result, "Rewards", UDim2.fromOffset(380, 120), UDim2.fromScale(0.5, 0.62))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.ZIndex = 25
	local scale = UIKit.scale(holder)
	local function fit()
		scale.Scale = math.clamp(result.AbsoluteSize.Y / 820, 0.75, 1.5)
	end
	fit()
	result:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local row = UIKit.frame(holder, "Row", UDim2.new(1, 0, 0, 64), UDim2.fromOffset(0, 0))
	row.ZIndex = 25
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	local order = 0
	local function item(width: number, text: string, color: Color3): (Frame, TextLabel)
		order += 1
		local box = UIKit.hudBox(row, "Item", UDim2.fromOffset(width, 56), UDim2.fromScale(0, 0))
		box.LayoutOrder = order
		box.ZIndex = 26
		local label = LobbyArt.label(box, text, UDim2.new(1, -54, 1, 0), UDim2.fromOffset(50, 0), 22, 2)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = color
		label.ZIndex = 28
		local s = UIKit.scale(box)
		s.Scale = 0
		task.delay(0.6 + order * 0.2, function()
			UIKit.tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
		return box, label
	end

	local change = rewards.trophyChange
	local trophyBox = item(
		110,
		if change > 0 then `+{change}` elseif change < 0 then tostring(change) else "0",
		if change > 0
			then Color3.fromRGB(255, 230, 110)
			elseif change < 0 then Color3.fromRGB(255, 130, 130)
			else C.White
	)
	LobbyArt.trophy(trophyBox, 36, UDim2.fromOffset(26, 28))

	if rewards.gold > 0 then
		local goldBox = item(104, `+{rewards.gold}`, C.Gold)
		LobbyArt.coin(goldBox, 32, UDim2.fromOffset(26, 28))
	end

	if rewards.chest ~= "" then
		local kind = Progression.Chests[rewards.chest]
		local chestBox, name = item(140, if kind then kind.Name else "Kist", C.White)
		LobbyArt.chest(chestBox, rewards.chest, 46, UDim2.fromOffset(26, 26))
		UIKit.textSize(name, 15)
		name.TextWrapped = true
	end

	local line = ""
	if rewards.chestsFull then
		line = "Je kistplekken zijn vol: open een kist om plek te maken!"
	elseif rewards.newArena > 0 then
		local arena = Progression.Arenas[rewards.newArena]
		line = `Nieuwe arena: {if arena then arena.Name else ""}!`
	end
	if line ~= "" then
		local note = LobbyArt.label(holder, line, UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 72), 17, 2)
		note.TextWrapped = true
		note.ZIndex = 28
		note.TextColor3 = if rewards.chestsFull then Color3.fromRGB(255, 170, 150) else C.Gold
	end
end

return ResultRewards
