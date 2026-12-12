--!strict
-- Kist openen: de kist stuitert in beeld, elke tik laat het volgende te zien (goud, gems, dan de kaarten
-- van gewoon naar legendarisch), en aan het eind een overzicht van alles wat je kreeg.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local Progression = require(ReplicatedStorage.Shared.Progression)
local LobbyArt = require(script.Parent.LobbyArt)
local ProfileClient = require(script.Parent.ProfileClient)
local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors

local ChestReveal = {}

local RARITY_ORDER = { Common = 1, Rare = 2, Epic = 3, Legendary = 4 }

-- Toont het openen van een kist in `parent` (het lobbycanvas). `onDone` als je hem wegtikt.
-- Maar één kist-onthulling tegelijk; komen er meer binnen, dan wachten ze op hun beurt.
local active = false
local queue: { () -> () } = {}

function ChestReveal.play(parent: Frame, reward: BattleTypes.ChestReward, onDone: (() -> ())?)
	if active then
		table.insert(queue, function()
			ChestReveal.play(parent, reward, onDone)
		end)
		return
	end
	active = true
	local kind = Progression.Chests[reward.chest] or Progression.Chests.Snack

	local root = UIKit.frame(parent, "ChestReveal", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.new(0, 0, 0))
	root.BackgroundTransparency = 1
	root.ZIndex = 80
	root.Active = true
	UIKit.tween(root, 0.3, { BackgroundTransparency = 0.25 })

	-- Draaiende lichtstralen achter de kist.
	local rays = UIKit.frame(root, "Rays", UDim2.fromOffset(620, 620), UDim2.fromScale(0.5, 0.42))
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.ZIndex = 81
	for i = 0, 11 do
		local holder = UIKit.frame(rays, "Ray", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
		holder.Rotation = i * 30
		holder.ZIndex = 81
		local beam = UIKit.frame(holder, "Beam", UDim2.fromScale(0.07, 0.5), UDim2.fromScale(0.465, 0), kind.Color)
		beam.ZIndex = 81
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.6, 0.65),
			NumberSequenceKeypoint.new(1, 0.85),
		})
		fade.Parent = beam
	end
	local spin = RunService.RenderStepped:Connect(function(dt: number)
		rays.Rotation += dt * 12
	end)

	local title = LobbyArt.label(root, kind.Name, UDim2.new(1, -40, 0, 40), UDim2.new(0, 20, 0.12, 0), 30, 3)
	title.ZIndex = 90
	UIKit.gradient(title, Color3.fromRGB(255, 250, 200), C.Gold)

	local chestHolder = UIKit.frame(root, "ChestHolder", UDim2.fromOffset(170, 170), UDim2.fromScale(0.5, 0.42))
	chestHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	chestHolder.ZIndex = 85
	local chest = LobbyArt.chest(chestHolder, reward.chest, 170, UDim2.fromScale(0.5, 0.5))
	UIKit.pop(chestHolder, 0.2, 0.5)

	local hint = LobbyArt.label(root, "Tik om te openen!", UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 0.66, 0), 20, 2)
	hint.ZIndex = 90

	local counter = UIKit.frame(root, "Counter", UDim2.fromOffset(64, 64), UDim2.new(0.5, 70, 0.42, -70))
	counter.AnchorPoint = Vector2.new(0.5, 0.5)
	counter.BackgroundColor3 = C.White
	counter.ZIndex = 91
	UIKit.round(counter)
	UIKit.stroke(counter, 2.5)
	UIKit.gradient(counter, Color3.fromRGB(255, 120, 120), Color3.fromRGB(190, 30, 50))
	local counterText = LobbyArt.label(counter, "", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 26, 2)
	counterText.ZIndex = 92

	-- Wat er allemaal uit komt, in volgorde.
	type Item = { Kind: string, Id: string?, Count: number }
	local items: { Item } = {}
	if reward.gold > 0 then
		table.insert(items, { Kind = "gold", Count = reward.gold })
	end
	if reward.gems > 0 then
		table.insert(items, { Kind = "gems", Count = reward.gems })
	end
	local stacks = table.clone(reward.cards)
	table.sort(stacks, function(a, b)
		local ca, cb = Cards.get(a.id), Cards.get(b.id)
		local ra = if ca then RARITY_ORDER[ca.Rarity] or 1 else 1
		local rb = if cb then RARITY_ORDER[cb.Rarity] or 1 else 1
		if ra ~= rb then
			return ra < rb
		end
		return a.count > b.count
	end)
	for _, stack in stacks do
		table.insert(items, { Kind = "card", Id = stack.id, Count = stack.count })
	end

	local shown: Frame? = nil
	local index = 0
	local busy = false
	local finished = false

	local function setCounter()
		local left = #items - index
		counter.Visible = left > 0
		counterText.Text = tostring(left)
	end
	setCounter()

	local function showItem(item: Item)
		local old = shown
		if old then
			old:Destroy()
		end
		local holder = UIKit.frame(root, "Item", UDim2.fromOffset(300, 260), UDim2.fromScale(0.5, 0.38))
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.ZIndex = 88
		shown = holder
		if item.Kind == "gold" or item.Kind == "gems" then
			if item.Kind == "gold" then
				LobbyArt.coin(holder, 110, UDim2.fromScale(0.5, 0.36))
			else
				LobbyArt.gem(holder, 120, UDim2.fromScale(0.5, 0.36))
			end
			local amount =
				LobbyArt.label(holder, `x{item.Count}`, UDim2.new(1, 0, 0, 44), UDim2.new(0, 0, 0.66, 0), 36, 3)
			amount.ZIndex = 95
			local name = LobbyArt.label(
				holder,
				if item.Kind == "gold" then "Goud" else "Gems",
				UDim2.new(1, 0, 0, 26),
				UDim2.new(0, 0, 0.86, 0),
				20,
				2
			)
			name.ZIndex = 95
		else
			local id = item.Id or ""
			local card = Cards.get(id)
			local tile = LobbyArt.cardTile(holder, 130)
			tile.Root.Position = UDim2.new(0.5, -65, 0, 0)
			-- Het nieuwe profiel komt vlak na de kist binnen; een nieuwe kaart staat er dan in.
			local data = ProfileClient.get()
			local entry = (if data then data.Cards[id] else nil) or { Level = 1, Count = 0 }
			local isNew = data ~= nil and data.NewCards[id] == true
			LobbyArt.setCardTile(tile, id, entry, isNew)
			local rarity = if card then card.Rarity else "Common"
			local color = LobbyArt.RarityColors[rarity] or C.White
			local amount =
				LobbyArt.label(holder, `x{item.Count}`, UDim2.fromOffset(90, 44), UDim2.new(0.5, 66, 0, 60), 34, 3)
			amount.TextXAlignment = Enum.TextXAlignment.Left
			amount.ZIndex = 100
			local name = LobbyArt.label(
				holder,
				if card then card.Name else id,
				UDim2.new(1, 40, 0, 30),
				UDim2.new(0, -20, 0, 186),
				24,
				2
			)
			name.ZIndex = 100
			local rarityLabel = LobbyArt.label(
				holder,
				LobbyArt.RarityNames[rarity] or rarity,
				UDim2.new(1, 0, 0, 22),
				UDim2.new(0, 0, 0, 218),
				17,
				2
			)
			rarityLabel.TextColor3 = color
			rarityLabel.ZIndex = 100
			-- Zeldzamere kaarten: stralen in hun kleur.
			for _, ray in rays:GetChildren() do
				local beam = ray:FindFirstChild("Beam")
				if beam and beam:IsA("Frame") then
					beam.BackgroundColor3 = color
				end
			end
			if rarity ~= "Common" then
				UIKit.pop(rays, 1.4, 0.5)
			end
		end
		UIKit.pop(holder, 0.3, 0.35)
	end

	local function showSummary()
		local old = shown
		if old then
			old:Destroy()
		end
		chest.Visible = false
		counter.Visible = false
		hint.Text = "Tik om verder te gaan"
		title.Text = "Je kreeg"
		local grid = UIKit.frame(root, "Summary", UDim2.new(1, -40, 0, 330), UDim2.new(0, 20, 0.2, 0))
		grid.ZIndex = 88
		local layout = Instance.new("UIGridLayout")
		layout.CellSize = UDim2.fromOffset(84, 128)
		layout.CellPadding = UDim2.fromOffset(10, 10)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = grid
		for i, item in items do
			local cell = UIKit.frame(grid, "Cell", UDim2.fromOffset(84, 128), UDim2.fromScale(0, 0))
			cell.LayoutOrder = i
			cell.ZIndex = 89
			if item.Kind == "card" then
				local id = item.Id or ""
				local tile = LobbyArt.cardTile(cell, 80)
				tile.Root.Position = UDim2.fromOffset(2, 0)
				local data = ProfileClient.get()
				local entry = (if data then data.Cards[id] else nil) or { Level = 1, Count = 0 }
				LobbyArt.setCardTile(tile, id, entry, false)
				tile.Bar.Root.Visible = false
				local amount =
					LobbyArt.label(cell, `x{item.Count}`, UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 100), 18)
				amount.ZIndex = 120
			else
				if item.Kind == "gold" then
					LobbyArt.coin(cell, 56, UDim2.fromOffset(42, 46))
				else
					LobbyArt.gem(cell, 60, UDim2.fromOffset(42, 46))
				end
				local amount =
					LobbyArt.label(cell, `x{item.Count}`, UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 86), 18)
				amount.ZIndex = 95
			end
			local s = UIKit.scale(cell)
			s.Scale = 0
			task.delay(i * 0.05, function()
				UIKit.tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			end)
		end
		shown = grid
		finished = true
	end

	-- Ook als het scherm van buitenaf wordt opgeruimd, komt de volgende aan de beurt.
	root.Destroying:Connect(function()
		spin:Disconnect()
		active = false
		local nextReveal = table.remove(queue, 1)
		if nextReveal then
			task.defer(nextReveal)
		end
	end)

	local function close()
		root:Destroy()
		if onDone then
			onDone()
		end
	end

	local function advance()
		if busy then
			return
		end
		if finished then
			close()
			return
		end
		index += 1
		if index > #items then
			showSummary()
			return
		end
		busy = true
		-- De kist schudt en "spuugt" het volgende uit.
		chest.Rotation = 0
		UIKit.tween(chest, 0.06, { Rotation = -8 })
		task.delay(0.06, function()
			UIKit.tween(chest, 0.1, { Rotation = 6 }, Enum.EasingStyle.Back)
		end)
		task.delay(0.16, function()
			chest.Rotation = 0
			chestHolder.Position = UDim2.fromScale(0.5, 0.74)
			chestHolder.Size = UDim2.fromOffset(110, 110)
			chest.Size = UDim2.fromOffset(110, 110)
			hint.Visible = false
			showItem(items[index])
			setCounter()
			busy = false
		end)
	end

	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.Text = ""
	tap.BackgroundTransparency = 1
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 130
	tap.Parent = root
	tap.Activated:Connect(advance)
end

return ChestReveal
