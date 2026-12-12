--!strict
-- Emotes op de Kaarten-pagina: je emote-deck (8 emotes die je in een gevecht kunt sturen) en daaronder
-- alle andere emotes. Tik op een emote die je hebt en daarna op een plek in je deck om te wisselen.
-- Winkel-emotes koop je met gems; battle pass-emotes komen later.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Emotes = require(ReplicatedStorage.Shared.Emotes)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Audio = require(script.Parent.Audio)
local EmoteArt = require(script.Parent.EmoteArt)
local LobbyArt = require(script.Parent.LobbyArt)
local ProfileClient = require(script.Parent.ProfileClient)
local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors
local L = LobbyArt.Colors

local EmotePage = {}

export type Context = {
	Overlay: Frame,
	toast: (string) -> (),
}

local TILE = 84
local GAP = 12
local COLUMNS = 4
local LABEL_H = 22

type Tile = { Root: TextButton, Face: GuiObject, Tag: TextLabel, Id: string }

local ctx: Context
local deckTiles: { Tile } = {}
local collection: Frame
local collectionTiles: { Tile } = {}
local banner: Frame
local bannerText: TextLabel
local swapId: string? = nil
local layoutKey = ""
local wiggle = 0

local function makeTile(parent: Instance): Tile
	local root = Instance.new("TextButton")
	root.Name = "Emote"
	root.Text = ""
	root.AutoButtonColor = false
	root.Size = UDim2.fromOffset(TILE, TILE + LABEL_H)
	root.BackgroundTransparency = 1
	root.ZIndex = 4
	root.Parent = parent
	local back =
		UIKit.frame(root, "Back", UDim2.fromOffset(TILE, TILE), UDim2.fromScale(0, 0), Color3.fromRGB(226, 229, 255))
	back.ZIndex = 4
	UIKit.corner(back, 12)
	UIKit.stroke(back, 2.5, C.Ink)
	UIKit.gradient(back, Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 202, 245))
	local holder = UIKit.frame(back, "Holder", UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4))
	holder.ZIndex = 5
	local face = EmoteArt.face(holder, "thumbsUp")
	local tag = LobbyArt.label(root, "", UDim2.fromOffset(TILE + 8, LABEL_H), UDim2.fromOffset(-4, TILE + 1), 13)
	tag.ZIndex = 6
	return { Root = root, Face = face, Tag = tag, Id = "" }
end

local function setTile(tile: Tile, emoteId: string, owned: boolean)
	tile.Id = emoteId
	local emote = Emotes.get(emoteId)
	EmoteArt.setFace(tile.Face, emoteId)
	local dim = if owned then 0 else 0.55
	if tile.Face:IsA("ImageLabel") then
		tile.Face.ImageTransparency = dim
	elseif tile.Face:IsA("TextLabel") then
		tile.Face.TextTransparency = dim
	end
	if not emote then
		tile.Tag.Text = ""
	elseif owned then
		tile.Tag.Text = emote.Name
		tile.Tag.TextColor3 = C.White
	elseif emote.Source == "Winkel" then
		tile.Tag.Text = `💎 {emote.Price}`
		tile.Tag.TextColor3 = L.Gem
	else
		tile.Tag.Text = "Battle pass"
		tile.Tag.TextColor3 = C.Gold
	end
end

local function cancelSwap()
	swapId = nil
	banner.Visible = false
	for _, tile in deckTiles do
		tile.Root.Rotation = 0
	end
end

local function startSwap(emoteId: string)
	local emote = Emotes.get(emoteId)
	swapId = emoteId
	bannerText.Text = `Tik op een emote in je deck om {if emote then emote.Name else emoteId} erin te zetten`
	banner.Visible = true
	UIKit.pop(banner, 0.8, 0.25)
end

-- Pop-up met de emote groot, en (winkel) een koopknop.
local function openEmote(emoteId: string)
	local data = ProfileClient.get()
	local emote = Emotes.get(emoteId)
	if not data or not emote then
		return
	end
	local owned = Emotes.isOwned(emoteId, data.Emotes)
	local popup = LobbyArt.popup(ctx.Overlay, emote.Name, 320, 330, Color3.fromRGB(63, 71, 184))
	local body = popup.Body
	local holder = UIKit.frame(body, "Big", UDim2.fromOffset(150, 150), UDim2.new(0.5, -75, 0, 8))
	holder.ZIndex = 53
	EmoteArt.face(holder, emoteId)
	local info = if owned
		then "Je hebt deze emote."
		elseif emote.Source == "Winkel" then `Koop deze emote voor {emote.Price} gems.`
		else "Deze emote komt in de battle pass."
	local label = LobbyArt.label(body, info, UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 164), 15)
	label.TextWrapped = true
	label.ZIndex = 53
	local function close()
		popup.Root:Destroy()
	end
	if owned and not table.find(data.EmoteDeck, emoteId) then
		local use = LobbyArt.button(
			body,
			"IN DECK",
			L.Blue,
			L.BlueDark,
			UDim2.fromOffset(160, 46),
			UDim2.new(0.5, 0, 0, 236),
			18
		)
		use.Activated:Connect(function()
			close()
			startSwap(emoteId)
		end)
	elseif not owned and emote.Source == "Winkel" then
		local canPay = data.Gems >= emote.Price
		local buy = LobbyArt.button(
			body,
			`💎 {emote.Price}  KOPEN`,
			if canPay then L.Gem else L.Grey,
			if canPay then Color3.fromRGB(30, 150, 70) else L.GreyDark,
			UDim2.fromOffset(190, 46),
			UDim2.new(0.5, 0, 0, 236),
			18
		)
		buy.Activated:Connect(function()
			if data.Gems < emote.Price then
				ctx.toast("Te weinig gems")
				Audio.play("CardDeny")
				return
			end
			ProfileClient.send("BuyEmote", emoteId)
			close()
		end)
	end
end

function EmotePage.build(scroll: ScrollingFrame, context: Context, order: number)
	ctx = context
	local deckHeight = 50 + 2 * (TILE + LABEL_H) + GAP + 14
	local panel = UIKit.plate(
		scroll,
		"EmoteDeck",
		UDim2.fromOffset(400, deckHeight),
		UDim2.fromScale(0, 0),
		Color3.fromRGB(63, 71, 184)
	)
	panel.LayoutOrder = order
	panel.ZIndex = 3
	local title = LobbyArt.label(panel, "Emotes", UDim2.fromOffset(240, 36), UDim2.fromOffset(14, 6), 22, 2)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local hint = LobbyArt.label(panel, "in het gevecht", UDim2.fromOffset(150, 36), UDim2.new(1, -160, 0, 6), 14)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	hint.TextColor3 = Color3.fromRGB(200, 210, 255)

	local startX = (400 - (COLUMNS * TILE + (COLUMNS - 1) * GAP)) / 2
	for i = 1, Emotes.DeckSize do
		local tile = makeTile(panel)
		local col, row = (i - 1) % COLUMNS, (i - 1) // COLUMNS
		tile.Root.Position = UDim2.fromOffset(startX + col * (TILE + GAP), 50 + row * (TILE + LABEL_H + GAP))
		tile.Root.Activated:Connect(function()
			local id = swapId
			if id then
				ProfileClient.send("SetEmote", i, id)
				cancelSwap()
				UIKit.pop(tile.Root, 1.3, 0.3)
				return
			end
			if tile.Id ~= "" then
				local emote = Emotes.get(tile.Id)
				if emote then
					Audio.play(emote.Sound)
				end
				UIKit.pop(tile.Root, 1.2, 0.25)
			end
		end)
		deckTiles[i] = tile
	end

	local b = UIKit.frame(panel, "SwapBanner", UDim2.new(1, -12, 0, 40), UDim2.fromOffset(6, 4), C.Ink)
	b.BackgroundTransparency = 0.1
	b.ZIndex = 20
	b.Visible = false
	UIKit.corner(b, 6)
	UIKit.stroke(b, 2, C.Gold)
	local t = LobbyArt.label(b, "", UDim2.new(1, -96, 1, -6), UDim2.fromOffset(8, 3), 13)
	t.TextWrapped = true
	t.TextColor3 = C.Gold
	t.ZIndex = 22
	local stop = LobbyArt.button(b, "STOP", L.Red, L.RedDark, UDim2.fromOffset(76, 30), UDim2.new(1, -42, 0.5, -3), 14)
	stop.Activated:Connect(cancelSwap)
	banner = b
	bannerText = t

	local header = UIKit.frame(scroll, "EmoteHeader", UDim2.new(1, 0, 0, 34), UDim2.fromScale(0, 0))
	header.LayoutOrder = order + 1
	header.ZIndex = 3
	local headerLabel =
		LobbyArt.label(header, "Emote-collectie", UDim2.new(1, -32, 1, 0), UDim2.fromOffset(16, 0), 20, 2)
	headerLabel.TextXAlignment = Enum.TextXAlignment.Left

	local grid = UIKit.frame(scroll, "EmoteGrid", UDim2.new(1, 0, 0, 100), UDim2.fromScale(0, 0))
	grid.LayoutOrder = order + 2
	grid.ZIndex = 3
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(TILE, TILE + LABEL_H)
	layout.CellPadding = UDim2.fromOffset(GAP, 16)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	collection = grid
end

local function rebuild(data: Progression.ProfileData)
	for _, tile in collectionTiles do
		tile.Root:Destroy()
	end
	collectionTiles = {}
	local list: { Emotes.Emote } = {}
	for _, emote in Emotes.List do
		if not table.find(data.EmoteDeck, emote.Id) then
			table.insert(list, emote)
		end
	end
	-- Eerst wat je hebt, dan de winkel, dan de battle pass.
	local function rank(e: Emotes.Emote): number
		if Emotes.isOwned(e.Id, data.Emotes) then
			return 1
		end
		return if e.Source == "Winkel" then 2 else 3
	end
	table.sort(list, function(a, b)
		local ra, rb = rank(a), rank(b)
		if ra ~= rb then
			return ra < rb
		end
		return (table.find(Emotes.List, a) or 0) < (table.find(Emotes.List, b) or 0)
	end)
	for i, emote in list do
		local tile = makeTile(collection)
		tile.Root.LayoutOrder = i
		local id = emote.Id
		tile.Root.Activated:Connect(function()
			local current = ProfileClient.get()
			if current and Emotes.isOwned(id, current.Emotes) then
				startSwap(id)
			else
				openEmote(id)
			end
		end)
		setTile(tile, id, Emotes.isOwned(id, data.Emotes))
		table.insert(collectionTiles, tile)
	end
	local rows = math.max(1, math.ceil(#list / COLUMNS))
	collection.Size = UDim2.new(1, 0, 0, rows * (TILE + LABEL_H) + (rows - 1) * 16 + 8)
	collection.Visible = #list > 0
end

function EmotePage.refresh(data: Progression.ProfileData)
	if not collection or type(data.EmoteDeck) ~= "table" then
		return
	end
	local owned = {}
	local extra: { [string]: boolean } = data.Emotes or {}
	for id in extra do
		table.insert(owned, id)
	end
	table.sort(owned)
	local key = table.concat(data.EmoteDeck, ",") .. "|" .. table.concat(owned, ",")
	if key ~= layoutKey then
		layoutKey = key
		rebuild(data)
	end
	for i, tile in deckTiles do
		local id = data.EmoteDeck[i]
		tile.Root.Visible = id ~= nil
		if id then
			setTile(tile, id, true)
		end
	end
end

-- Elke frame: deck-emotes wiebelen als je er een emote in wilt zetten.
function EmotePage.step(dt: number)
	if not swapId then
		return
	end
	wiggle += dt
	for i, tile in deckTiles do
		tile.Root.Rotation = math.sin(wiggle * 14 + i) * 3
	end
end

return EmotePage
