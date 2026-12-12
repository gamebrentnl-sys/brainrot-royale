--!strict
-- De winkel op de server. Alle aankopen komen hier binnen en worden hier gecontroleerd:
--  * Robux: Developer Products via MarketplaceService.ProcessReceipt (gems, starterspakket, Aura Pass)
--    en de VIP Game Pass. Een aankoop telt pas als hij is opgeslagen (geen dubbele of verloren aankopen).
--  * Gems/goud: dagelijkse deals, goud, kisten en (later) skins, via LobbyAction "Shop".
--  * Aura Pass: XP na elk gevecht, beloningen pakken.
-- Nederland/België (PolicyService ArePaidRandomItemsRestricted): kisten voor gems zijn daar "open kisten",
-- de inhoud ligt vast en is zichtbaar vóór je koopt.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Shop = require(ReplicatedStorage.Shared.Shop)
local PlayerData = require(script.Parent.PlayerData)
local Progress = require(script.Parent.Progress)

type ProfileData = Progression.ProfileData
type ShopResult = Shop.ShopResult

local ShopServer = {}

local IS_STUDIO = RunService:IsStudio()
local MAX_PURCHASES = 100

local rng = Random.new()
local remotes: { [string]: RemoteEvent } = {}
local restricted: { [Player]: boolean } = {}
local vip: { [Player]: boolean } = {}
local testVip: { [Player]: boolean } = {}
local prices: { [string]: number } = {}

local function result(title: string): ShopResult
	return { title = title, gold = 0, gems = 0, cards = {} }
end

local function arenaOf(data: ProfileData): number
	return Progression.arenaFor(data.Trophies).Index
end

local function sendResult(player: Player, r: ShopResult)
	local remote = remotes.ShopResult
	if remote then
		remote:FireClient(player, r)
	end
end

function ShopServer.isVip(player: Player): boolean
	return vip[player] == true or testVip[player] == true
end

function ShopServer.isRestricted(player: Player): boolean
	-- Weten we het (nog) niet? Dan veilig: zoals in Nederland/België.
	local value = restricted[player]
	return value == nil or value == true
end

function ShopServer.sendInfo(player: Player)
	local remote = remotes.ShopInfo
	if not remote then
		return
	end
	local info: Shop.ShopInfo = {
		Restricted = ShopServer.isRestricted(player),
		Vip = ShopServer.isVip(player),
		Prices = prices,
		Studio = IS_STUDIO,
	}
	remote:FireClient(player, info)
end

----------------------------------------------------------------------------------------------------
-- Profiel bijwerken: nieuwe deals om middernacht, nieuw seizoen voor de pas
----------------------------------------------------------------------------------------------------

local function fixData(data: ProfileData)
	local d = data :: any
	for _, key in { "Purchases", "ChestPreviews", "PassFree", "PassPaid", "Skins", "EquippedSkins" } do
		if type(d[key]) ~= "table" then
			d[key] = {}
		end
	end
	if type(d.Deals) ~= "table" or type(d.Deals.Items) ~= "table" then
		d.Deals = { Day = -1, Items = {} }
	end
	for _, key in { "RobuxSpent", "PassSeason", "PassXp" } do
		if type(d[key]) ~= "number" then
			d[key] = 0
		end
	end
	if type(d.PassPremium) ~= "boolean" then
		d.PassPremium = false
	end
	if type(d.StarterBought) ~= "boolean" then
		d.StarterBought = false
	end
end

local function givePassReward(data: ProfileData, reward: Shop.PassReward, r: ShopResult)
	local amount = reward.Amount or 0
	if reward.Kind == "Gold" then
		data.Gold += amount
		r.gold += amount
	elseif reward.Kind == "Gems" then
		data.Gems += amount
		r.gems += amount
	elseif reward.Kind == "Chest" then
		local chest = Progress.rollChest(reward.Chest or "Snack", arenaOf(data), rng)
		Progress.giveChest(data, chest)
		r.chest = chest
	elseif reward.Kind == "Cards" then
		local rarity = reward.Rarity or "Common"
		local id = Shop.passCard(data, rarity)
		if id then
			Progress.grantCards(data, id, amount)
			table.insert(r.cards, { id = id, count = amount })
		else
			local gold = (Shop.CardGoldFallback[rarity] or 20) * amount
			data.Gold += gold
			r.gold += gold
		end
	end
end

-- Pakt één trede (free = gratis rij, anders premium). Geeft een fout als het niet mag.
local function claimTier(data: ProfileData, tier: number, free: boolean, r: ShopResult): string?
	local reached = Shop.passTier(data.PassXp)
	if tier < 1 or tier > Shop.Pass.Tiers or tier ~= math.floor(tier) then
		return "Die trede bestaat niet"
	end
	if tier > reached then
		return "Speel meer gevechten voor deze trede"
	end
	if not free and not data.PassPremium then
		return "Koop Aura Pass Premium voor deze beloning"
	end
	local claimed = if free then data.PassFree else data.PassPaid
	local key = tostring(tier)
	if claimed[key] then
		return "Al gepakt"
	end
	claimed[key] = true
	givePassReward(data, Shop.passReward(tier, not free), r)
	return nil
end

-- Pakt alles wat klaarligt. Geeft het aantal gepakte beloningen.
local function claimAll(data: ProfileData, r: ShopResult): number
	local count = 0
	local reached = Shop.passTier(data.PassXp)
	for tier = 1, reached do
		if not data.PassFree[tostring(tier)] and claimTier(data, tier, true, r) == nil then
			count += 1
		end
		if data.PassPremium and not data.PassPaid[tostring(tier)] and claimTier(data, tier, false, r) == nil then
			count += 1
		end
	end
	return count
end

-- Geeft true als er iets veranderde (dan moet het profiel opnieuw naar de speler).
function ShopServer.refresh(player: Player, data: ProfileData, now: number): boolean
	fixData(data)
	local changed = false
	local day = Progression.dayIndex(now)
	if data.Deals.Day ~= day then
		data.Deals = Shop.makeDeals(data.Cards, arenaOf(data), day, player.UserId % 1000003)
		changed = true
	end
	local season = Shop.season(now)
	if data.PassSeason ~= season then
		-- Nieuw seizoen. Wat je in het oude seizoen verdiende maar niet pakte krijg je alsnog.
		if data.PassSeason > 0 then
			local leftovers = result("Beloningen van vorig seizoen")
			if claimAll(data, leftovers) > 0 and player.Parent then
				task.defer(sendResult, player, leftovers)
			end
		end
		data.PassSeason = season
		data.PassXp = 0
		data.PassPremium = false
		data.PassFree = {}
		data.PassPaid = {}
		changed = true
	end
	-- Open kisten (NL/BE): de inhoud ligt al vast, zodat je ziet wat je koopt.
	if ShopServer.isRestricted(player) then
		for _, offer in Shop.ChestOffers do
			if not data.ChestPreviews[offer.Chest] then
				data.ChestPreviews[offer.Chest] = Progress.rollChest(offer.Chest, arenaOf(data), rng)
				changed = true
			end
		end
	end
	return changed
end

----------------------------------------------------------------------------------------------------
-- Robux-aankopen
----------------------------------------------------------------------------------------------------

local function grantProduct(data: ProfileData, id: string): ShopResult?
	local pack = Shop.gemPack(id)
	if pack then
		local r = result(pack.Name)
		data.Gems += pack.Gems
		r.gems = pack.Gems
		return r
	elseif id == Shop.StarterPack.Id then
		local r = result(Shop.StarterPack.Name)
		data.StarterBought = true
		data.Gems += Shop.StarterPack.Gems
		data.Gold += Shop.StarterPack.Gold
		r.gems = Shop.StarterPack.Gems
		r.gold = Shop.StarterPack.Gold
		return r
	elseif id == Shop.PassProduct.Id then
		local r = result(Shop.PassProduct.Name)
		data.PassPremium = true
		return r
	end
	return nil
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local id = Shop.productById(receipt.ProductId)
	if not id then
		warn(`[Shop] Onbekend product {receipt.ProductId}: staat het ID goed in src/shared/Shop.luau?`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- Profiel is er misschien nog niet (net binnengekomen): even wachten.
	local deadline = os.clock() + 15
	local data = PlayerData.get(player)
	while not data and player.Parent and os.clock() < deadline do
		task.wait(0.5)
		data = PlayerData.get(player)
	end
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	fixData(data)
	local purchaseId = tostring(receipt.PurchaseId)
	if not table.find(data.Purchases, purchaseId) then
		ShopServer.refresh(player, data, os.time())
		local r = grantProduct(data, id)
		table.insert(data.Purchases, purchaseId)
		while #data.Purchases > MAX_PURCHASES do
			table.remove(data.Purchases, 1)
		end
		data.RobuxSpent += tonumber(receipt.CurrencySpent) or 0
		PlayerData.push(player)
		if r then
			sendResult(player, r)
		end
	end
	local saved = PlayerData.saveAndWait(player, function(savedData)
		return type(savedData) == "table"
			and type(savedData.Purchases) == "table"
			and table.find(savedData.Purchases, purchaseId) ~= nil
	end)
	return if saved then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

local function checkVip(player: Player)
	if Shop.VIP.PassId == 0 then
		return
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Shop.VIP.PassId)
	end)
	if ok and owns then
		vip[player] = true
	end
end

local function fetchPrices()
	local function price(id: number, infoType: Enum.InfoType): number?
		if id == 0 then
			return nil
		end
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(id, infoType)
		end)
		if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
			return info.PriceInRobux
		end
		return nil
	end
	local function set(id: string, value: number?)
		if value then
			prices[id] = value
		end
	end
	for _, pack in Shop.GemPacks do
		set(pack.Id, price(pack.ProductId, Enum.InfoType.Product))
	end
	set(Shop.StarterPack.Id, price(Shop.StarterPack.ProductId, Enum.InfoType.Product))
	set(Shop.PassProduct.Id, price(Shop.PassProduct.ProductId, Enum.InfoType.Product))
	set(Shop.VIP.Id, price(Shop.VIP.PassId, Enum.InfoType.GamePass))
end

----------------------------------------------------------------------------------------------------
-- Acties uit de winkel (LobbyAction "Shop", soort, argument)
----------------------------------------------------------------------------------------------------

local function pay(data: ProfileData, currency: string, price: number): string?
	if currency == "Gems" then
		if data.Gems < price then
			return "Te weinig gems"
		end
		data.Gems -= price
	else
		if data.Gold < price then
			return "Te weinig goud"
		end
		data.Gold -= price
	end
	return nil
end

-- Geeft (ok, fout, resultaat voor het "Gekocht!"-scherm).
function ShopServer.action(
	player: Player,
	data: ProfileData,
	kind: unknown,
	arg: unknown,
	arg2: unknown,
	now: number
): (boolean, string?, ShopResult?)
	ShopServer.refresh(player, data, now)

	if kind == "Deal" and typeof(arg) == "number" then
		local item = data.Deals.Items[arg]
		if not item then
			return false, "Deze deal bestaat niet", nil
		end
		if item.Bought then
			return false, "Al gekocht", nil
		end
		local card = Cards.get(item.Card)
		if not card then
			return false, "Deze kaart bestaat niet meer", nil
		end
		local err = pay(data, item.Currency, item.Price)
		if err then
			return false, err, nil
		end
		item.Bought = true
		Progress.grantCards(data, item.Card, item.Count)
		local r = result(if item.Price == 0 then "Gratis!" else "Gekocht!")
		table.insert(r.cards, { id = item.Card, count = item.Count })
		return true, nil, r
	elseif kind == "Gold" and typeof(arg) == "string" then
		local pack = Shop.goldPack(arg)
		if not pack then
			return false, nil, nil
		end
		local err = pay(data, "Gems", pack.Gems)
		if err then
			return false, err, nil
		end
		data.Gold += pack.Gold
		local r = result(pack.Name)
		r.gold = pack.Gold
		return true, nil, r
	elseif kind == "Chest" and typeof(arg) == "string" then
		local offer = Shop.chestOffer(arg)
		if not offer then
			return false, nil, nil
		end
		local chest: Progression.ChestContents
		if ShopServer.isRestricted(player) then
			local preview = data.ChestPreviews[offer.Chest]
			if not preview then
				return false, "Probeer het nog eens", nil
			end
			local err = pay(data, "Gems", offer.Gems)
			if err then
				return false, err, nil
			end
			chest = preview
			data.ChestPreviews[offer.Chest] = nil
		else
			local err = pay(data, "Gems", offer.Gems)
			if err then
				return false, err, nil
			end
			chest = Progress.rollChest(offer.Chest, arenaOf(data), rng)
		end
		Progress.giveChest(data, chest :: any)
		-- Meteen een nieuwe open kist klaarzetten.
		ShopServer.refresh(player, data, now)
		local r = result(Progression.Chests[offer.Chest].Name)
		r.chest = chest
		return true, nil, r
	elseif kind == "Pass" and typeof(arg) == "number" then
		local r = result("Aura Pass")
		local err = claimTier(data, arg, arg2 ~= "premium", r)
		if err then
			return false, err, nil
		end
		return true, nil, r
	elseif kind == "PassAll" then
		local r = result("Aura Pass")
		if claimAll(data, r) == 0 then
			return false, "Er ligt niets klaar", nil
		end
		return true, nil, r
	elseif kind == "BuySkin" and typeof(arg) == "string" then
		local skin = Shop.skin(arg)
		if not skin or not skin.ForSale then
			return false, "Deze skin is nog niet te koop", nil
		end
		if data.Skins[skin.Id] then
			return false, "Die heb je al", nil
		end
		local err = pay(data, "Gems", skin.Gems)
		if err then
			return false, err, nil
		end
		data.Skins[skin.Id] = true
		data.EquippedSkins[skin.Card] = skin.Id
		return true, nil, result(skin.Name)
	elseif kind == "EquipSkin" and typeof(arg) == "string" and typeof(arg2) == "string" then
		-- arg = kaart-Id, arg2 = skin-Id ("" = gewone look)
		if arg2 == "" then
			data.EquippedSkins[arg] = nil
			return true, nil, nil
		end
		local skin = Shop.skin(arg2)
		if not skin or skin.Card ~= arg or not data.Skins[skin.Id] then
			return false, "Die skin heb je niet", nil
		end
		data.EquippedSkins[arg] = skin.Id
		return true, nil, nil
	elseif kind == "TestBuy" and typeof(arg) == "string" then
		-- Alleen in Studio: nep-aankoop van een Robux-product (handig zolang de ID's nog 0 zijn).
		if not IS_STUDIO then
			return false, nil, nil
		end
		if arg == Shop.VIP.Id then
			testVip[player] = true
			ShopServer.sendInfo(player)
			return true, nil, result("VIP (test)")
		end
		local r = grantProduct(data, arg)
		if not r then
			return false, nil, nil
		end
		r.title ..= " (test)"
		return true, nil, r
	end
	return false, nil, nil
end

----------------------------------------------------------------------------------------------------
-- Haakjes voor de rest van de server
----------------------------------------------------------------------------------------------------

-- Na een gevecht: VIP-goud en Aura Pass XP. Pas `rewards` aan voor het eindscherm.
function ShopServer.onBattle(
	player: Player,
	data: ProfileData,
	resultName: string,
	crowns: number,
	rewards: BattleTypes.BattleRewards
)
	local now = os.time()
	ShopServer.refresh(player, data, now)
	local isVip = ShopServer.isVip(player)
	if isVip and rewards.gold > 0 then
		local extra = math.floor(rewards.gold * (Shop.VIP.GoldMultiplier - 1))
		data.Gold += extra
		rewards.gold += extra
		rewards.vipGold = extra
	end
	local xp = Shop.battleXp(resultName, crowns, isVip)
	local cap = Shop.Pass.Tiers * Shop.Pass.XpPerTier
	data.PassXp = math.min(cap, data.PassXp + xp)
	rewards.passXp = xp
end

-- Na "UnlockChest": VIP-kisten gaan sneller open.
function ShopServer.afterUnlock(player: Player, data: ProfileData, slotIndex: number, now: number)
	if not ShopServer.isVip(player) then
		return
	end
	local slot = data.Chests[slotIndex]
	if slot and slot.UnlockAt > now then
		slot.UnlockAt = now + math.max(1, math.ceil((slot.UnlockAt - now) * Shop.VIP.ChestSpeed))
	end
end

-- Als het profiel geladen is.
function ShopServer.playerAdded(player: Player, data: ProfileData)
	local ok, policy = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	restricted[player] = if ok and type(policy) == "table" then policy.ArePaidRandomItemsRestricted == true else true
	checkVip(player)
	ShopServer.refresh(player, data, os.time())
	ShopServer.sendInfo(player)
end

function ShopServer.playerRemoving(player: Player)
	restricted[player] = nil
	vip[player] = nil
	testVip[player] = nil
end

function ShopServer.init(allRemotes: { [string]: RemoteEvent })
	remotes = allRemotes
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and passId == Shop.VIP.PassId and Shop.VIP.PassId ~= 0 then
			vip[player] = true
			ShopServer.sendInfo(player)
			sendResult(player, result("VIP"))
		end
	end)
	task.spawn(function()
		fetchPrices()
		for _, player in Players:GetPlayers() do
			ShopServer.sendInfo(player)
		end
	end)
end

return ShopServer
