--!strict
-- Alles wat je in de winkel kunt kopen, op één plek: gems (Robux), goud (gems), kisten (gems),
-- dagelijkse deals (kaarten), het starterspakket, de Aura Pass (seizoenspas) en VIP.
-- Server en client lezen allebei dit bestand. De server beslist altijd: de client laat alleen zien.
--
-- ROBUX-PRODUCTEN AANMAKEN (eenmalig, in de Creator Hub):
--   1. create.roblox.com > jouw game > Monetization > Developer Products > "Create a Developer Product".
--      Maak er één per regel met ProductId = 0 hieronder (gems, starterspakket, Aura Pass) en geef het
--      de prijs uit `Robux`. Kopieer het Product ID en zet het bij ProductId.
--   2. Monetization > Passes > "Create a Pass" voor VIP. Zet de pas op "On Sale" met de prijs uit
--      `Robux` en kopieer het Pass ID naar VIP.PassId.
--   Staat een ID nog op 0? Dan zie je in de winkel "Binnenkort". In Studio kun je dan toch testen:
--   kopen geeft het meteen (nep-aankoop, alleen in Studio).
--
-- Nederland en België: Roblox verbiedt daar betaalde willekeurige items (PolicyService
-- ArePaidRandomItemsRestricted). Voor die spelers zijn kisten in de winkel een "open kist": je ziet
-- precies wat erin zit vóór je koopt. Voor anderen staan de kansen erbij.

local Cards = require(script.Parent.Cards)
local Progression = require(script.Parent.Progression)

local Shop = {}

----------------------------------------------------------------------------------------------------
-- Gems voor Robux (Developer Products)
----------------------------------------------------------------------------------------------------

export type GemPack = {
	Id: string,
	Name: string,
	Gems: number,
	Robux: number, -- prijs die je in de Creator Hub instelt (de echte prijs komt van Roblox)
	ProductId: number, -- Developer Product ID, 0 = nog niet aangemaakt
	Badge: string?, -- lintje op de tegel
}

Shop.GemPacks = {
	{ Id = "Gems1", Name = "Handje gems", Gems = 80, Robux = 49, ProductId = 0 },
	{ Id = "Gems2", Name = "Zakje gems", Gems = 500, Robux = 249, ProductId = 0 },
	{ Id = "Gems3", Name = "Emmer gems", Gems = 1200, Robux = 499, ProductId = 0, Badge = "Populair" },
	{ Id = "Gems4", Name = "Kist gems", Gems = 2500, Robux = 999, ProductId = 0 },
	{ Id = "Gems5", Name = "Kar gems", Gems = 6500, Robux = 2499, ProductId = 0, Badge = "Meer gems!" },
	{ Id = "Gems6", Name = "Berg gems", Gems = 14000, Robux = 4999, ProductId = 0, Badge = "Beste deal" },
} :: { GemPack }

-- Eenmalig starterspakket: vast (geen kist, niets willekeurigs), dus overal toegestaan.
Shop.StarterPack = {
	Id = "Starter",
	Name = "Starterspakket",
	Gems = 250,
	Gold = 2500,
	Robux = 99,
	ProductId = 0,
}

-- Aura Pass Premium voor één seizoen (Developer Product: elk seizoen opnieuw te koop).
Shop.PassProduct = {
	Id = "AuraPass",
	Name = "Aura Pass Premium",
	Robux = 399,
	ProductId = 0,
}

-- VIP (Game Pass, één keer kopen, voor altijd).
Shop.VIP = {
	Id = "VIP",
	Name = "VIP",
	Robux = 299,
	PassId = 0,
	GoldMultiplier = 2, -- goud na een gewonnen gevecht
	ChestSpeed = 0.75, -- kisten gaan in 75% van de tijd open
	PassXpBonus = 0.25, -- +25% Aura Pass XP
	Perks = { "2x goud na winst", "Kisten 25% sneller open", "+25% Aura Pass XP" },
}

----------------------------------------------------------------------------------------------------
-- Goud voor gems
----------------------------------------------------------------------------------------------------

export type GoldPack = { Id: string, Name: string, Gold: number, Gems: number }

Shop.GoldPacks = {
	{ Id = "Gold1", Name = "Stapel goud", Gold = 1000, Gems = 60 },
	{ Id = "Gold2", Name = "Zak goud", Gold = 10000, Gems = 500 },
	{ Id = "Gold3", Name = "Schat goud", Gold = 25000, Gems = 1200 },
} :: { GoldPack }

----------------------------------------------------------------------------------------------------
-- Kisten voor gems
----------------------------------------------------------------------------------------------------

export type ChestOffer = { Chest: string, Gems: number }

Shop.ChestOffers = {
	{ Chest = "Golden", Gems = 160 },
	{ Chest = "Magic", Gems = 500 },
	{ Chest = "Giant", Gems = 600 },
} :: { ChestOffer }

-- Kansen voor het kansen-scherm: hoe groot de kans is dat er minstens één kaart van die zeldzaamheid
-- in de kist zit (in jouw arena). Zelfde rekenwerk als Progress.rollChest. Zeldzaamheden die in je arena
-- nog niet bestaan krijgen 0 (die kaarten worden dan een zeldzaamheid lager).
export type Odds = { Rarity: string, Chance: number }

function Shop.chestOdds(kindId: string, arenaIndex: number): { Odds }
	local kind = Progression.Chests[kindId] or Progression.Chests.Snack
	local total = Progression.chestCards(kind, arenaIndex)
	local exists: { [string]: boolean } = {}
	for _, card in Progression.cardPool(arenaIndex) do
		exists[card.Rarity] = true
	end
	local function chance(rarity: string, rate: number, minimum: number?): number
		if not exists[rarity] then
			return 0
		end
		local exact = total * rate
		if (minimum or 0) >= 1 or exact >= 1 then
			return 1
		end
		return exact
	end
	return {
		{ Rarity = "Common", Chance = 1 },
		{ Rarity = "Rare", Chance = chance("Rare", kind.RareRate) },
		{ Rarity = "Epic", Chance = chance("Epic", kind.EpicRate, kind.MinEpics) },
		{ Rarity = "Legendary", Chance = chance("Legendary", kind.LegendaryRate) },
	}
end

----------------------------------------------------------------------------------------------------
-- Dagelijkse deals: elke dag (middernacht UTC) zes nieuwe aanbiedingen met vaste kaarten.
----------------------------------------------------------------------------------------------------

export type DealItem = Progression.DealItem
export type Deals = Progression.ShopDeals

-- Wat er elke dag in de zes vakjes komt (zeldzaamheid, aantal, prijs, munt).
Shop.DealSlots = {
	{ Rarity = "Common", Count = 3, Price = 0, Currency = "Gold" }, -- gratis
	{ Rarity = "Common", Count = 10, Price = 200, Currency = "Gold" },
	{ Rarity = "Rare", Count = 2, Price = 400, Currency = "Gold" },
	{ Rarity = "Rare", Count = 5, Price = 1000, Currency = "Gold" },
	{ Rarity = "Epic", Count = 1, Price = 2000, Currency = "Gold" },
	{ Rarity = "Epic", Count = 2, Price = 120, Currency = "Gems" },
}

-- Waarde van één kaart in goud (voor deals die een zeldzaamheid lager uitvallen).
Shop.CardValue = { Common = 20, Rare = 200, Epic = 2000, Legendary = 40000 } :: { [string]: number }

-- Maakt de deals voor een dag. Kaarten die je al hebt gaan voor; een zeldzaamheid die je nog niet
-- kunt vinden wordt een lagere. `seed` maakt het per speler anders.
function Shop.makeDeals(
	cards: { [string]: Progression.CardEntry },
	arenaIndex: number,
	day: number,
	seed: number
): Deals
	local rng = Random.new(day * 7919 + seed)
	local pool = Progression.cardPool(arenaIndex)
	local used: { [string]: boolean } = {}
	local order = { "Legendary", "Epic", "Rare", "Common" }
	local items: { DealItem } = {}
	for _, slot in Shop.DealSlots do
		local pick: string? = nil
		local pickRarity = slot.Rarity
		local startAt = table.find(order, slot.Rarity) or 4
		for r = startAt, #order do
			local owned, other = {}, {}
			for _, card in pool do
				if card.Rarity == order[r] and not used[card.Id] then
					table.insert(if cards[card.Id] then owned else other, card.Id)
				end
			end
			local list = if #owned > 0 then owned else other
			if #list > 0 then
				table.sort(list)
				pick = list[rng:NextInteger(1, #list)]
				pickRarity = order[r]
				break
			end
		end
		if pick then
			used[pick] = true
			-- Lager uitgevallen? Dan meer kaarten voor dezelfde prijs.
			local ratio = (Shop.CardValue[slot.Rarity] or 1) / (Shop.CardValue[pickRarity] or 1)
			table.insert(items, {
				Card = pick,
				Count = math.max(1, math.floor(slot.Count * ratio)),
				Price = slot.Price,
				Currency = slot.Currency,
				Bought = false,
			})
		end
	end
	return { Day = day, Items = items }
end

----------------------------------------------------------------------------------------------------
-- Aura Pass: seizoenspas met een gratis en een premium rij beloningen. XP uit elk gevecht.
----------------------------------------------------------------------------------------------------

Shop.Pass = {
	Name = "Aura Pass",
	Tiers = 30,
	XpPerTier = 100,
	SeasonLength = 28 * 24 * 3600, -- 4 weken (in Studio 60x sneller, net als kisten)
	Epoch = 1796083200, -- 1 december 2026 00:00 UTC: begin van seizoen 1
	WinXp = 30,
	DrawXp = 15,
	LoseXp = 10,
	CrownXp = 5, -- per kroon die je pakt
	SeasonNames = { "Sakura Storm", "Neon Nights", "Lantern Market", "Volcano Fury", "Frost Shrine", "Golden Aura" },
}

-- Welk seizoen het nu is (1, 2, 3...) en wanneer het afloopt.
function Shop.season(now: number): (number, number)
	local length = Progression.scaled(Shop.Pass.SeasonLength)
	local index = math.max(0, math.floor((now - Shop.Pass.Epoch) / length))
	return index + 1, Shop.Pass.Epoch + (index + 1) * length
end

function Shop.seasonName(season: number): string
	local names = Shop.Pass.SeasonNames
	return names[(season - 1) % #names + 1]
end

-- XP voor een gevecht (VIP krijgt een bonus).
function Shop.battleXp(result: string, crowns: number, vip: boolean): number
	local base = if result == "win"
		then Shop.Pass.WinXp
		elseif result == "draw" then Shop.Pass.DrawXp
		else Shop.Pass.LoseXp
	local xp = base + Shop.Pass.CrownXp * crowns
	if vip then
		xp = math.floor(xp * (1 + Shop.VIP.PassXpBonus) + 0.5)
	end
	return xp
end

-- Een beloning in de pas. "Cards" = vaste kaarten (geen kans): de kaart van die zeldzaamheid uit je
-- deck die de meeste kaarten nodig heeft. Premium heeft geen kisten, zodat de betaalde rij nergens
-- willekeurig is (ook toegestaan in Nederland en België).
export type PassReward = {
	Kind: string, -- "Gold", "Gems", "Chest" of "Cards"
	Amount: number?, -- goud, gems of aantal kaarten
	Chest: string?,
	Rarity: string?,
}

function Shop.passReward(tier: number, premium: boolean): PassReward
	if premium then
		if tier == Shop.Pass.Tiers then
			return { Kind = "Cards", Rarity = "Legendary", Amount = 1 }
		elseif tier % 10 == 0 then
			return { Kind = "Cards", Rarity = "Epic", Amount = 3 }
		elseif tier % 5 == 0 then
			return { Kind = "Cards", Rarity = "Rare", Amount = 10 }
		elseif tier % 3 == 0 then
			return { Kind = "Gems", Amount = 20 }
		end
		return { Kind = "Gold", Amount = 100 + 20 * tier }
	end
	if tier == Shop.Pass.Tiers then
		return { Kind = "Chest", Chest = "Giant" }
	elseif tier % 10 == 0 then
		return { Kind = "Chest", Chest = "Magic" }
	elseif tier % 5 == 0 then
		return { Kind = "Chest", Chest = "Golden" }
	elseif tier % 4 == 0 then
		return { Kind = "Gems", Amount = 10 }
	end
	return { Kind = "Gold", Amount = 40 + 10 * tier }
end

-- Op welke trede je zit met deze XP (0 = nog niets) en hoeveel XP je in de volgende trede hebt.
function Shop.passTier(xp: number): (number, number)
	local tier = math.min(Shop.Pass.Tiers, math.floor(xp / Shop.Pass.XpPerTier))
	local into = if tier >= Shop.Pass.Tiers then Shop.Pass.XpPerTier else xp - tier * Shop.Pass.XpPerTier
	return tier, into
end

-- Welke kaart een "Cards"-beloning geeft (vast, geen kans). nil = geen kaart van die zeldzaamheid
-- te vinden; dan krijg je goud.
function Shop.passCard(data: Progression.ProfileData, rarity: string): string?
	local best: string? = nil
	local bestNeed = -math.huge
	local function consider(id: string, inDeck: boolean)
		local card = Cards.get(id)
		if not card or card.Rarity ~= rarity then
			return
		end
		local entry = data.Cards[id]
		local need = 0
		if entry then
			need = (Progression.copiesNeeded(card.Rarity, entry.Level) or 0) - entry.Count
		end
		local score = need + (if inDeck then 100000 else 0)
		if score > bestNeed or (score == bestNeed and best ~= nil and id < best) then
			best, bestNeed = id, score
		end
	end
	for _, id in data.Deck do
		consider(id, true)
	end
	if best then
		return best
	end
	for id in data.Cards do
		consider(id, false)
	end
	if best then
		return best
	end
	for _, card in Progression.cardPool(Progression.arenaFor(data.Trophies).Index) do
		consider(card.Id, false)
	end
	return best
end

-- Goud dat je krijgt als er geen kaart van die zeldzaamheid is.
Shop.CardGoldFallback = { Common = 10, Rare = 100, Epic = 1000, Legendary = 5000 } :: { [string]: number }

----------------------------------------------------------------------------------------------------
-- Skins (cosmetisch): de structuur staat klaar, ze zijn nog niet te koop tot ze in het gevecht te zien zijn.
----------------------------------------------------------------------------------------------------

export type Skin = {
	Id: string,
	Card: string, -- voor welke kaart
	Name: string,
	Gems: number, -- prijs in gems
	Tint: Color3, -- hoofdkleur (de echte look komt later van een eigen model)
	ForSale: boolean,
}

Shop.Skins = {
	{
		Id = "Sokkolino_Neon",
		Card = "Sokkolino",
		Name = "Neon Brawler",
		Gems = 750,
		Tint = Color3.fromRGB(0, 220, 255),
		ForSale = false,
	},
	{
		Id = "MiniMuffini_Sakura",
		Card = "MiniMuffini",
		Name = "Sakura Muffini",
		Gems = 500,
		Tint = Color3.fromRGB(255, 150, 200),
		ForSale = false,
	},
	{
		Id = "PolpoPizzaiolo_Gold",
		Card = "PolpoPizzaiolo",
		Name = "Golden Polpo",
		Gems = 1000,
		Tint = Color3.fromRGB(255, 205, 60),
		ForSale = false,
	},
} :: { Skin }

function Shop.skin(id: string): Skin?
	for _, skin in Shop.Skins do
		if skin.Id == id then
			return skin
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- Opzoeken
----------------------------------------------------------------------------------------------------

function Shop.gemPack(id: string): GemPack?
	for _, pack in Shop.GemPacks do
		if pack.Id == id then
			return pack
		end
	end
	return nil
end

function Shop.goldPack(id: string): GoldPack?
	for _, pack in Shop.GoldPacks do
		if pack.Id == id then
			return pack
		end
	end
	return nil
end

function Shop.chestOffer(chest: string): ChestOffer?
	for _, offer in Shop.ChestOffers do
		if offer.Chest == chest then
			return offer
		end
	end
	return nil
end

-- Robux-product bij een winkel-Id ("Gems3", "Starter", "AuraPass"): (ProductId, Robux).
function Shop.robuxProduct(id: string): (number, number)
	local pack = Shop.gemPack(id)
	if pack then
		return pack.ProductId, pack.Robux
	elseif id == Shop.StarterPack.Id then
		return Shop.StarterPack.ProductId, Shop.StarterPack.Robux
	elseif id == Shop.PassProduct.Id then
		return Shop.PassProduct.ProductId, Shop.PassProduct.Robux
	end
	return 0, 0
end

-- Winkel-Id bij een Developer Product ID (voor ProcessReceipt).
function Shop.productById(productId: number): string?
	if productId == 0 then
		return nil
	end
	for _, pack in Shop.GemPacks do
		if pack.ProductId == productId then
			return pack.Id
		end
	end
	if Shop.StarterPack.ProductId == productId then
		return Shop.StarterPack.Id
	elseif Shop.PassProduct.ProductId == productId then
		return Shop.PassProduct.Id
	end
	return nil
end

-- Wat de server na een aankoop naar de client stuurt (voor het "Gekocht!"-scherm).
export type ShopResult = {
	title: string,
	gold: number,
	gems: number,
	cards: { { id: string, count: number } },
	chest: Progression.ChestContents?, -- als er een kist openging (al gegeven)
}

-- Wat de server bij het starten naar de client stuurt.
export type ShopInfo = {
	Restricted: boolean, -- betaalde willekeurige items niet toegestaan (NL/BE): open kisten
	Vip: boolean,
	Prices: { [string]: number }, -- echte Robux-prijs per winkel-Id (van Roblox)
	Studio: boolean, -- nep-aankopen toegestaan
}

return Shop
