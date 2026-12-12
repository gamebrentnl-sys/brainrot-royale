--!strict
-- Seizoenspas-scherm (battle pass): een horizontaal scrollbaar pad met 30 tiers. Gratis beloningen
-- boven, premium beloningen onder, het pad met tier-nummers en je voortgang in het midden.
-- Daaronder de 3 uitdagingen van vandaag en de knoppen om premium (of een tier) te kopen.
--
-- Maten in mockup-pixels (1080x1920), net als Hud.luau en RewardsUI.luau, met alleen onderdelen uit de
-- bestaande atlassen (geen nieuwe upload nodig). De server beslist alles: dit scherm laat het profiel
-- zien en stuurt "PassClaim", "PassBuy" of "PassTier".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Season = require(ReplicatedStorage.Shared.Season)
local Audio = require(script.Parent.Audio)
local CharacterModels = require(script.Parent.CharacterModels)
local HomeScreen = require(script.Parent.HomeScreen)
local Hud = require(script.Parent.Hud)
local LobbyArt = require(script.Parent.LobbyArt)
local ProfileClient = require(script.Parent.ProfileClient)

local BattlePassUI = {}

local W, H = 1080, 1920
local CREAM = Color3.fromRGB(255, 246, 216)
local SOFT = Color3.fromRGB(201, 216, 255)
local INK_GOLD = Color3.fromRGB(58, 26, 4)
local INK_GREEN = Color3.fromRGB(18, 61, 16)
local INK_EPIC = Color3.fromRGB(63, 15, 128)
local GREEN_TEXT = Color3.fromRGB(170, 255, 140)
local EPIC_TEXT = Color3.fromRGB(255, 224, 255)
local GOLD_TEXT = Color3.fromRGB(255, 209, 102)

-- Het scrollbare pad.
local VIEW_Y, VIEW_H = 590, 720
local COL_W, TILE_W, TILE_H = 214, 192, 250
local PAD_X = 40
local TRACK_W = PAD_X * 2 + Season.Tiers * COL_W
local FREE_Y, PATH_Y, PREMIUM_Y = 14, 300, 440

type View = {
	Root: Frame,
	Page: Frame,
	Content: Frame?,
	Scroll: ScrollingFrame?,
	Timer: Hud.Text?,
	ResetTimer: Hud.Text?,
	Tiles: { [string]: Frame }, -- "Free5" / "Premium5" -> tegel
	State: string,
	Waiting: boolean,
	Scrolled: boolean,
}

local column: Frame
local current: View? = nil
local toast: (string) -> () = function(_) end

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

-- "18d 4u", "3u 12m" of "5m 03s".
local function formatLong(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	if s >= 86400 then
		return `{s // 86400}d {(s % 86400) // 3600}u`
	end
	return ProfileClient.formatLeft(s)
end

-- De pas zoals hij nu is. Hoort hij nog bij een vorig seizoen (de server stuurt zo een nieuwe), dan
-- laten we alvast een lege pas van het nieuwe seizoen zien.
local function passNow(data: Progression.ProfileData): (Progression.PassData, number)
	local number = Season.number(ProfileClient.now())
	local pass = data.Pass
	if type(pass) ~= "table" or pass.Season ~= number then
		return Progression.emptyPass(number), number
	end
	return pass, number
end

local function restricted(): boolean
	return Players.LocalPlayer:GetAttribute("PaidRandomRestricted") ~= false
end

---------------------------------------------------------------------------
-- Beloning tekenen op een tegel
---------------------------------------------------------------------------

local function viewport(parent: Instance, x: number, y: number, w: number, h: number): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Model"
	vp.BackgroundTransparency = 1
	Hud.place(vp, parent, x, y, w, h)
	return vp
end

local function emoji(parent: Instance, icon: string, x: number, y: number, w: number, h: number)
	local label = Instance.new("TextLabel")
	label.Name = "Emote"
	label.BackgroundTransparency = 1
	label.Text = icon
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	Hud.place(label, parent, x, y, w, h)
end

-- Tekent het icoon van een beloning in (x, y, w, h) op `face`.
local function rewardIcon(
	face: Frame,
	reward: Season.PassReward,
	theme: Season.Theme,
	x: number,
	y: number,
	w: number,
	h: number
)
	if reward.Kind == "Gold" then
		Hud.imageFit(face, "gold_pile", x, y, w, h)
	elseif reward.Kind == "Gems" then
		Hud.imageFit(face, "gem_pile", x, y, w, h)
	elseif reward.Kind == "Chest" then
		Hud.imageFit(face, HomeScreen.ChestArt[reward.Chest or "Snack"] or "chest_snack", x, y, w, h)
	elseif reward.Kind == "Cards" then
		-- Willekeurige kaarten van een zeldzaamheid: een kaartje met een vraagteken in die kleur.
		local color = LobbyArt.RarityColors[reward.Rarity or "Common"] or LobbyArt.RarityColors.Common
		local card = image(face, "panelSteel", x + w * 0.22, y + 4, w * 0.56, h - 8, 0.6)
		card.ImageColor3 = color
		text(face, "?", x + w / 2, y + h / 2 - 34, 72, { Align = 0.5 })
	elseif reward.Kind == "Card" or reward.Kind == "Skin" then
		local cardId
		local tint: Color3? = nil
		if reward.Kind == "Skin" then
			local skin = theme.Skins[reward.Index or 1]
			cardId = if skin then skin.CardId else theme.Rare
			tint = if skin then skin.Tint else nil
		else
			cardId = Season.featuredCard(theme, reward.Featured or "Rare")
		end
		local card = Cards.get(cardId)
		if card then
			local color = LobbyArt.RarityColors[card.Rarity] or LobbyArt.RarityColors.Common
			local glow = image(face, "glow", x - 10, y - 10, w + 20, h + 20)
			glow.ImageColor3 = tint or color
			glow.ImageTransparency = 0.25
			local vp = viewport(face, x, y, w, h)
			CharacterModels.showInViewport(vp, cardId)
			if tint then
				vp.ImageColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.35)
			end
		end
	elseif reward.Kind == "Emote" then
		local e = theme.Emotes[reward.Index or 1]
		emoji(face, if e then e.Icon else "?", x + w * 0.15, y + h * 0.1, w * 0.7, h * 0.8)
	end
end

---------------------------------------------------------------------------
-- Openen en sluiten
---------------------------------------------------------------------------

function BattlePassUI.close()
	local view = current
	if not view then
		return
	end
	current = nil
	local root = view.Root
	tween(view.Page, 0.15, { Size = UDim2.fromScale(0.9, 0.9) })
	task.delay(0.15, function()
		root:Destroy()
	end)
end

local function shell(): View
	BattlePassUI.close()
	local root = Instance.new("Frame")
	root.Name = "BattlePass"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = 70
	root.Parent = column

	-- Volledig scherm: de dim-laag vangt alle tikken op (niets van de lobby erachter reageert).
	local dim = Instance.new("TextButton")
	dim.Name = "Dim"
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BorderSizePixel = 0
	dim.BackgroundColor3 = Color3.fromRGB(10, 14, 52)
	dim.BackgroundTransparency = 1
	dim.Size = UDim2.fromScale(1, 1)
	dim.ZIndex = 70
	dim.Parent = root
	tween(dim, 0.2, { BackgroundTransparency = 0.08 })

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
	pop(page, 0.92, 0.25)

	return {
		Root = root,
		Page = page,
		Content = nil,
		Scroll = nil,
		Timer = nil,
		ResetTimer = nil,
		Tiles = {},
		State = "",
		Waiting = false,
		Scrolled = false,
	}
end

local function send(view: View, action: string, a: any?, b: any?)
	if view.Waiting then
		return
	end
	view.Waiting = true
	ProfileClient.send(action, a, b)
	task.delay(1.5, function()
		view.Waiting = false
	end)
end

---------------------------------------------------------------------------
-- Het pad met tiers
---------------------------------------------------------------------------

local function colX(tier: number): number
	return PAD_X + (tier - 1) * COL_W
end

-- Eén tegel. `state`: "claimed", "ready", "future" of "locked" (premium zonder pas).
local function passTile(
	view: View,
	track: Frame,
	trackName: string,
	tier: number,
	reward: Season.PassReward,
	theme: Season.Theme,
	state: string,
	y: number
)
	local isPremium = trackName == "Premium"
	local x = colX(tier) + (COL_W - TILE_W) / 2
	local face = group(track, trackName .. tier, x, y, TILE_W, TILE_H)
	view.Tiles[trackName .. tier] = face
	if state == "ready" then
		local rays = image(face, "rays", -TILE_W * 0.4, -TILE_H * 0.3, TILE_W * 1.8, TILE_W * 1.8)
		rays.Name = "Rays"
		rays.ImageColor3 = Color3.fromRGB(255, 243, 160)
		rays.ImageTransparency = 0.2
	end
	local panelPiece = if state == "ready"
		then "panelGold"
		elseif state == "claimed" then "panelDark"
		elseif isPremium then "panelEpic"
		else "panelBlue"
	local panel = image(face, panelPiece, 0, 0, TILE_W, TILE_H, 0.9)
	if state == "locked" then
		panel.ImageColor3 = Color3.fromRGB(170, 150, 200)
	end

	rewardIcon(face, reward, theme, 18, 20, TILE_W - 36, TILE_H - 110)

	local label = Season.rewardLabel(reward, theme)
	local isNumber = reward.Kind == "Gold" or reward.Kind == "Gems"
	local size = if isNumber then 40 elseif #label > 14 then 20 else 24
	text(
		face,
		label,
		TILE_W / 2,
		TILE_H - 92,
		size,
		if state == "ready" then { Align = 0.5, Ink = INK_GOLD } else { Align = 0.5 }
	)
	-- Wat voor soort beloning het is (voor skins en emotes extra duidelijk).
	if reward.Kind == "Skin" or reward.Kind == "Emote" then
		image(face, "pill", 28, 10, TILE_W - 56, 40, 0.6)
		text(
			face,
			if reward.Kind == "Skin" then "Skin" else "Emote",
			TILE_W / 2,
			14,
			24,
			{ Align = 0.5, Color = EPIC_TEXT, Ink = INK_EPIC }
		)
	elseif reward.Kind == "Card" and reward.Featured == "Legendary" then
		image(face, "pill", 14, 10, TILE_W - 28, 40, 0.6)
		text(face, "Legendarisch!", TILE_W / 2, 14, 22, { Align = 0.5, Color = GOLD_TEXT, Ink = INK_GOLD })
	end

	image(face, "pill", 24, TILE_H - 52, TILE_W - 48, 44, 0.66)
	if state == "ready" then
		text(face, "Pak!", TILE_W / 2, TILE_H - 46, 30, { Align = 0.5, Color = GREEN_TEXT, Ink = INK_GREEN })
	elseif state == "claimed" then
		text(face, "Gepakt", TILE_W / 2, TILE_H - 44, 24, { Align = 0.5, Color = SOFT })
		image(face, "check", TILE_W / 2 - 40, TILE_H / 2 - 80, 80, 80)
	elseif state == "locked" then
		text(face, `Tier {tier}`, TILE_W / 2, TILE_H - 44, 24, { Align = 0.5, Color = SOFT })
		image(face, "lock", TILE_W - 58, 6, 52, 52)
	else
		text(face, `Tier {tier}`, TILE_W / 2, TILE_H - 44, 24, { Align = 0.5, Color = SOFT })
	end

	makePressable(face, function()
		if state == "ready" then
			send(view, "PassClaim", trackName, tier)
		elseif state == "locked" then
			toast(`Premium-beloning: koop de premium pas voor {Season.PremiumCost} gems`)
		elseif state == "future" then
			toast(`Haal eerst tier {tier}: {label}`)
		end
	end)
end

local function buildTrack(view: View, content: Frame, pass: Progression.PassData, number: number)
	local theme = Season.theme(number)
	local tier, into = Season.tierFor(pass.Xp)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Track"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollingDirection = Enum.ScrollingDirection.X
	scroll.ScrollBarThickness = 0
	scroll.ElasticBehavior = Enum.ElasticBehavior.Always
	scroll.CanvasSize = UDim2.fromScale(TRACK_W / W, 1)
	scroll.ClipsDescendants = true
	scroll.ZIndex = 3
	Hud.place(scroll, content, 0, VIEW_Y, W, VIEW_H)
	view.Scroll = scroll

	local track = Instance.new("Frame")
	track.Name = "Canvas"
	track.BackgroundTransparency = 1
	track.Size = UDim2.fromScale(1, 1)
	Hud.setDesign(track, TRACK_W, VIEW_H)
	track.Parent = scroll

	-- Achter de tier die je nu aan het halen bent: een zachte gloed over de hele hoogte.
	local focus = math.min(Season.Tiers, tier + 1)
	local glow = image(track, "glow", colX(focus) - 40, 0, COL_W + 80, VIEW_H)
	glow.ImageColor3 = theme.Color
	glow.ImageTransparency = 0.35

	-- Het pad: één lange balk door alle tiers, gevuld tot waar je nu bent.
	local barY, barH = PATH_Y + 40, 40
	local x0, x1 = colX(1) + COL_W / 2, colX(Season.Tiers) + COL_W / 2
	image(track, "barTrack", x0 - 20, barY - 6, x1 - x0 + 40, barH + 12, 1)
	local progressX: number
	if tier >= Season.Tiers then
		progressX = x1
	elseif tier == 0 then
		progressX = x0 + (into / Season.XpPerTier) * COL_W * 0.5 - COL_W * 0.5
	else
		progressX = colX(tier) + COL_W / 2 + (into / Season.XpPerTier) * COL_W
	end
	local fillW = progressX - x0 + 14
	if fillW > 30 then
		image(track, "barGold", x0 - 14, barY, fillW, barH, 1)
	end

	for t = 1, Season.Tiers do
		local cx = colX(t) + COL_W / 2
		local reached = t <= tier
		local isFocus = t == focus and tier < Season.Tiers
		local size = if isFocus then 104 else 84
		local disc = image(
			track,
			if reached then "panelGold" elseif isFocus then "panelBlue" else "panelSteel",
			cx - size / 2,
			barY + barH / 2 - size / 2,
			size,
			size,
			0.55
		)
		disc.Name = `Tier{t}`
		text(
			track,
			tostring(t),
			cx,
			barY + barH / 2 - (if isFocus then 22 else 18),
			if isFocus then 44 else 36,
			if reached then { Align = 0.5, Ink = INK_GOLD } else { Align = 0.5 }
		)

		local freeClaimed = Season.isClaimed(pass.FreeClaimed, t)
		local premiumClaimed = Season.isClaimed(pass.PremiumClaimed, t)
		local freeState = if freeClaimed then "claimed" elseif reached then "ready" else "future"
		local premiumState = if not pass.Premium
			then "locked"
			elseif premiumClaimed then "claimed"
			elseif reached then "ready"
			else "future"
		passTile(view, track, "Free", t, Season.Free[t], theme, freeState, FREE_Y)
		passTile(view, track, "Premium", t, Season.Premium[t], theme, premiumState, PREMIUM_Y)
	end

	-- Labels links boven elke rij blijven staan terwijl je scrollt.
	local freeTag = group(content, "FreeTag", 24, VIEW_Y - 52, 220, 58)
	image(freeTag, "panelBlue", 0, 0, 220, 58, 0.5)
	text(freeTag, "Gratis", 110, 10, 34, { Align = 0.5 })
	local premiumTag = group(content, "PremiumTag", 24, VIEW_Y + PREMIUM_Y - 56, 260, 58)
	image(premiumTag, "panelEpic", 0, 0, 260, 58, 0.5)
	text(premiumTag, "Premium", 130, 10, 34, { Align = 0.5, Color = EPIC_TEXT, Ink = INK_EPIC })
	if not pass.Premium then
		image(premiumTag, "lock", 214, -8, 56, 56)
	end
end

---------------------------------------------------------------------------
-- Uitdagingen en knoppen
---------------------------------------------------------------------------

local function buildChallenges(view: View, content: Frame, pass: Progression.PassData)
	local y0 = VIEW_Y + VIEW_H + 20
	image(content, "panelDark", 40, y0, 1000, 318, 1)
	text(content, "Uitdagingen van vandaag", 70, y0 + 22, 36, { Color = GOLD_TEXT })
	view.ResetTimer = text(content, "", 1010, y0 + 28, 26, { Align = 1, Color = SOFT })

	local today = Progression.dayIndex(ProfileClient.now())
	local fresh = pass.ChallengeDay ~= today
	for i, challenge in Season.challengesFor(today) do
		local y = y0 + 80 + (i - 1) * 76
		local done = not fresh and bit32.btest(pass.ChallengeDone, bit32.lshift(1, i - 1))
		local raw = if fresh then 0 else (pass.ChallengeProgress[i] or 0)
		local shown = if challenge.Stat == "Minutes" then math.floor(raw / Progression.scaled(60)) else raw
		shown = math.min(challenge.Goal, shown)
		text(content, challenge.Text, 70, y + 10, 30, { Color = if done then SOFT else CREAM })
		local barX, barW = 560, 280
		image(content, "barTrack", barX, y + 4, barW, 46, 1)
		local frac = if done then 1 else shown / challenge.Goal
		if frac > 0.08 then
			image(content, if done then "barGreen" else "barGold", barX + 4, y + 8, (barW - 8) * frac, 38, 1)
		end
		text(content, `{shown}/{challenge.Goal}`, barX + barW / 2, y + 12, 26, { Align = 0.5 })
		if done then
			image(content, "check", 870, y - 4, 60, 60)
		else
			text(content, `+{challenge.Xp} XP`, 1010, y + 12, 28, { Align = 1, Color = GREEN_TEXT, Ink = INK_GREEN })
		end
	end
end

local function buildButtons(view: View, content: Frame, data: Progression.ProfileData, pass: Progression.PassData)
	local y = 1690
	local tier = Season.tierFor(pass.Xp)
	local canSkip = tier < Season.Tiers and not restricted()
	if not pass.Premium then
		local w = if canSkip then 560 else 700
		local x = if canSkip then 50 else (W - w) / 2
		local buy = group(content, "BuyPremium", x, y, w, 170)
		image(buy, "buttonBigGold", 0, 0, w, 170, 1.3)
		text(buy, "Premium pas", w / 2, 26, 50, { Align = 0.5, Ink = INK_GOLD })
		Hud.imageFit(buy, "gem", w / 2 - 100, 92, 64, 54)
		text(buy, tostring(Season.PremiumCost), w / 2 - 28, 96, 44, { Align = 0, Ink = INK_GOLD })
		makePressable(buy, function()
			if data.Gems < Season.PremiumCost then
				toast(`Je hebt {Season.PremiumCost} gems nodig voor de premium pas`)
				return
			end
			send(view, "PassBuy")
		end)
	else
		local w = if canSkip then 560 else 700
		local x = if canSkip then 50 else (W - w) / 2
		local badge = group(content, "PremiumActive", x, y + 10, w, 150)
		image(badge, "ribbonGreen", 0, 0, w, 150, 1.1)
		text(badge, "Premium actief!", w / 2, 30, 50, { Align = 0.5, Ink = INK_GREEN })
	end
	if canSkip then
		local skip = group(content, "BuyTier", 640, y, 390, 170)
		image(skip, "buttonBigBlue", 0, 0, 390, 170, 1.3)
		text(skip, "+1 tier", 195, 26, 50, { Align = 0.5 })
		Hud.imageFit(skip, "gem", 110, 92, 64, 54)
		text(skip, tostring(Season.TierSkipCost), 184, 96, 44, { Align = 0 })
		makePressable(skip, function()
			if data.Gems < Season.TierSkipCost then
				toast(`Je hebt {Season.TierSkipCost} gems nodig voor een tier`)
				return
			end
			send(view, "PassTier")
		end)
	end
end

---------------------------------------------------------------------------
-- Alles tekenen (opnieuw als het profiel verandert)
---------------------------------------------------------------------------

local function render(view: View)
	local data = ProfileClient.get()
	if not data then
		return
	end
	local pass, number = passNow(data)
	local today = Progression.dayIndex(ProfileClient.now())
	local progress = table.concat(pass.ChallengeProgress or {}, ",")
	local state = `{number}/{pass.Xp}/{pass.Premium}/{pass.FreeClaimed}/{pass.PremiumClaimed}/{pass.ChallengeDay}`
		.. `/{pass.ChallengeDone}/{progress}/{today}/{data.Gems}/{restricted()}`
	if state == view.State then
		return
	end
	view.State = state
	-- Scrollpositie bewaren als we opnieuw tekenen (na het pakken van een beloning).
	local oldScroll = view.Scroll
	local keep = if oldScroll and view.Scrolled then oldScroll.CanvasPosition else nil
	if view.Content then
		(view.Content :: Frame):Destroy()
	end
	view.Tiles = {}
	view.Waiting = false
	local content = Hud.frame(view.Page, "Content", 0, 0, W, H)
	content.ZIndex = 72
	view.Content = content

	local theme = Season.theme(number)
	local tier, into = Season.tierFor(pass.Xp)

	-- Kop: lint met seizoen en thema, en hoe lang het seizoen nog duurt.
	local ribbon = group(content, "Title", 130, 40, 820, 190)
	local ribbonImage = image(ribbon, "ribbonRare", 0, 0, 820, 190, 1.4)
	ribbonImage.ImageColor3 = theme.Color:Lerp(Color3.new(1, 1, 1), 0.35)
	text(ribbon, `Seizoen {number}`, 410, 18, 30, { Align = 0.5, Color = CREAM })
	text(ribbon, theme.Name, 410, 54, 62, { Align = 0.5 })
	pop(ribbon, 0.4, 0.35)

	local close = group(content, "Close", 954, 40, 110, 110)
	image(close, "closeButton", 0, 0, 110, 110)
	makePressable(close, BattlePassUI.close)

	image(content, "pill", 330, 236, 420, 60, 0.9)
	view.Timer = text(content, "", 540, 246, 32, { Align = 0.5, Color = CREAM })

	-- Je tier en de XP-balk.
	local shield = group(content, "Tier", 50, 316, 130, 150)
	Hud.imageFit(shield, "shieldBig", 0, 0, 130, 150)
	text(shield, tostring(tier), 65, 44, 54, { Align = 0.5 })
	text(
		content,
		if tier >= Season.Tiers then "Alle tiers gehaald!" else `Tier {tier + 1} halen`,
		210,
		340,
		34,
		{ Color = GOLD_TEXT }
	)
	image(content, "barTrack", 200, 392, 820, 60, 1.2)
	local frac = into / Season.XpPerTier
	if frac > 0.05 then
		local fill = image(content, "barGold", 206, 398, (820 - 12) * frac, 48, 1.2)
		fill.ImageColor3 = Color3.new(1, 1, 1)
	end
	text(content, if tier >= Season.Tiers then "Max" else `{into}/{Season.XpPerTier} XP`, 610, 404, 34, { Align = 0.5 })
	text(
		content,
		`Win: +{Season.Xp.Win} XP   Kroon: +{Season.Xp.Crown}   Eerste gevecht van de dag: +{Season.Xp.FirstBattle}`,
		540,
		476,
		24,
		{ Align = 0.5, Color = SOFT }
	)

	buildTrack(view, content, pass, number)
	buildChallenges(view, content, pass)
	buildButtons(view, content, data, pass)

	local scroll = view.Scroll
	if scroll then
		task.defer(function()
			if not scroll.Parent then
				return
			end
			if keep then
				scroll.CanvasPosition = keep
			else
				-- Eerste keer: scroll naar de tier waar je nu bent (met een tier ervoor in beeld).
				local s = scroll.AbsoluteSize.X / W
				local focus = math.min(Season.Tiers, tier + 1)
				local target = math.max(0, colX(focus) - COL_W * 1.5) * s
				scroll.CanvasPosition = Vector2.new(target, 0)
			end
			view.Scrolled = true
		end)
	end
end

function BattlePassUI.open()
	if not ProfileClient.get() then
		return
	end
	sound("UiOpen")
	local view = shell()
	current = view
	render(view)
	BattlePassUI.update()
end

-- Elke kwartseconde (vanuit LobbyUI): timers en of het profiel veranderde.
function BattlePassUI.update()
	local view = current
	if not view then
		return
	end
	render(view)
	local data = ProfileClient.get()
	if not data then
		return
	end
	local now = ProfileClient.now()
	local _, number = passNow(data)
	if view.Timer then
		view.Timer:set(`Eindigt over {formatLong(Season.endsAt(number) - now)}`)
	end
	if view.ResetTimer then
		view.ResetTimer:set(`Nieuw over {ProfileClient.formatLeft(Progression.nextDayAt(now) - now)}`)
	end
end

-- Zwevende tekst vanaf een tegel omhoog ("+300", "Nieuwe skin!").
local function float(view: View, face: Frame, piece: string?, label: string)
	local holder = face.Parent :: Frame
	local pagePos = view.Page.AbsolutePosition
	local scale = view.Page.AbsoluteSize.X / W
	local cx = (holder.AbsolutePosition.X + holder.AbsoluteSize.X / 2 - pagePos.X) / scale
	local cy = (holder.AbsolutePosition.Y + holder.AbsoluteSize.Y / 2 - pagePos.Y) / scale
	local fly = group(view.Page, "Fly", cx - 200, cy - 70, 400, 140)
	local flyHolder = fly.Parent :: Frame
	flyHolder.ZIndex = 90
	if piece then
		Hud.imageFit(fly, piece, 20, 10, 120, 120)
		text(fly, label, 150, 34, 60, { Align = 0 })
	else
		text(fly, label, 200, 40, 52, { Align = 0.5, Color = GOLD_TEXT })
	end
	pop(fly, 0.3, 0.3)
	tween(flyHolder, 1.1, { Position = flyHolder.Position - UDim2.fromScale(0, 0.08) })
	task.delay(0.9, function()
		for _, d in flyHolder:GetDescendants() do
			if d:IsA("ImageLabel") then
				tween(d, 0.3, { ImageTransparency = 1 })
			end
		end
	end)
	task.delay(1.25, function()
		flyHolder:Destroy()
	end)
end

-- De server gaf een beloning uit de pas (een kist komt los via de kist-onthulling).
function BattlePassUI.claimed(claim: BattleTypes.PassClaim)
	sound("CrownGet")
	local view = current
	if not view then
		return
	end
	local face = view.Tiles[claim.track .. claim.tier]
	if not face or not face.Parent then
		return
	end
	pop(face, 1.2, 0.3)
	if claim.kind == "Gold" then
		float(view, face, "gold_pile", `+{claim.amount}`)
	elseif claim.kind == "Gems" then
		float(view, face, "gem_pile", `+{claim.amount}`)
	elseif claim.kind == "Cards" or claim.kind == "Card" then
		local card = Cards.get(claim.id)
		float(view, face, nil, `{if card then card.Name else "Kaart"} x{claim.amount}`)
	elseif claim.kind == "Skin" then
		float(view, face, nil, "Nieuwe skin!")
	elseif claim.kind == "Emote" then
		float(view, face, nil, "Nieuwe emote!")
	end
end

function BattlePassUI.isOpen(): boolean
	return current ~= nil
end

-- Hoeveel beloningen er klaarliggen (rood bolletje op de knop in de lobby).
function BattlePassUI.readyCount(): number
	local data = ProfileClient.get()
	if not data then
		return 0
	end
	local pass = passNow(data)
	return Season.claimable(pass)
end

function BattlePassUI.init(columnFrame: Frame, showToast: (string) -> ())
	column = columnFrame
	toast = showToast
end

return BattlePassUI
