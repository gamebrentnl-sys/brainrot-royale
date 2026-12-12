--!strict
-- Dagelijkse en wekelijkse challenges: welke er bestaan, hoeveel je moet doen en wat je ervoor krijgt.
-- Elke dag (middernacht UTC) krijg je 3 nieuwe dagelijkse, elke maandag (middernacht UTC) 3 nieuwe wekelijkse.
-- De server houdt de voortgang bij (src/server/Progress.luau); dit bestand is alleen de lijst en de regels,
-- zodat client en server dezelfde teksten en beloningen zien. Getallen mag je gewoon aanpassen.

local Cards = require(script.Parent.Cards)

local Challenges = {}

-- Een soort challenge. `Stat` is wat er geteld wordt (zie Challenges.battleStats en Progress.trackChallenge).
export type Def = {
	Id: string, -- interne naam, verandert nooit (staat in profielen)
	Group: string, -- "battle", "cards" of "other"; elke set heeft minstens één "battle"
	Text: string, -- {n} wordt het doel
	Daily: number, -- doel als dagelijkse challenge
	Weekly: number, -- doel als wekelijkse challenge
	Tier: number, -- 1 = makkelijk, 2 = gemiddeld, 3 = moeilijk (bepaalt de beloning)
	Needs: string?, -- alleen kiezen als je zo'n kaart hebt: "Building", "Spell", "Heavy", "Cheap" of een zeldzaamheid
}

-- Een actieve challenge in je profiel.
export type Slot = {
	Id: string,
	Progress: number,
	Claimed: boolean,
}

export type State = {
	Day: number, -- Progression.dayIndex van de huidige dagelijkse set
	Daily: { Slot },
	Week: number, -- Challenges.weekIndex van de huidige wekelijkse set
	Weekly: { Slot },
}

-- Wat een challenge oplevert.
export type Reward = {
	Gold: number,
	Gems: number,
	Chest: string?, -- alleen wekelijks (gaat meteen open)
}

Challenges.PerSet = 3

Challenges.List = {
	-- Gevechten
	{ Id = "Win", Group = "battle", Text = "Win {n} gevechten", Daily = 2, Weekly = 15, Tier = 2 },
	{ Id = "Play", Group = "battle", Text = "Speel {n} gevechten", Daily = 3, Weekly = 25, Tier = 1 },
	{ Id = "Crowns", Group = "battle", Text = "Verdien {n} kronen", Daily = 4, Weekly = 30, Tier = 2 },
	{ Id = "Towers", Group = "battle", Text = "Vernietig {n} torens", Daily = 5, Weekly = 35, Tier = 2 },
	{ Id = "ThreeCrown", Group = "battle", Text = "Win {n}x met 3 kronen", Daily = 1, Weekly = 5, Tier = 3 },
	{
		Id = "QuickWin",
		Group = "battle",
		Text = "Win {n}x binnen 2 minuten",
		Daily = 1,
		Weekly = 5,
		Tier = 3,
	},
	{
		Id = "Flawless",
		Group = "battle",
		Text = "Win {n}x zonder toren te verliezen",
		Daily = 1,
		Weekly = 6,
		Tier = 3,
	},
	{ Id = "Kills", Group = "battle", Text = "Versla {n} vijandelijke troepen", Daily = 30, Weekly = 250, Tier = 1 },
	-- Kaarten spelen
	{
		Id = "Spell",
		Group = "cards",
		Text = "Speel {n} spreuken",
		Daily = 5,
		Weekly = 40,
		Tier = 1,
		Needs = "Spell",
	},
	{ Id = "Troop", Group = "cards", Text = "Speel {n} troepen", Daily = 20, Weekly = 150, Tier = 1 },
	{
		Id = "Building",
		Group = "cards",
		Text = "Zet {n} gebouwen neer",
		Daily = 3,
		Weekly = 20,
		Tier = 2,
		Needs = "Building",
	},
	{
		Id = "Rare",
		Group = "cards",
		Text = "Speel {n} zeldzame kaarten",
		Daily = 8,
		Weekly = 60,
		Tier = 1,
		Needs = "Rare",
	},
	{
		Id = "Epic",
		Group = "cards",
		Text = "Speel {n} epische kaarten",
		Daily = 4,
		Weekly = 30,
		Tier = 2,
		Needs = "Epic",
	},
	{
		Id = "Legendary",
		Group = "cards",
		Text = "Speel {n} legendarische kaarten",
		Daily = 2,
		Weekly = 15,
		Tier = 3,
		Needs = "Legendary",
	},
	{
		Id = "Heavy",
		Group = "cards",
		Text = "Speel {n} kaarten van 5+ Aura",
		Daily = 4,
		Weekly = 30,
		Tier = 2,
		Needs = "Heavy",
	},
	{
		Id = "Cheap",
		Group = "cards",
		Text = "Speel {n} kaarten van 1-2 Aura",
		Daily = 6,
		Weekly = 45,
		Tier = 1,
		Needs = "Cheap",
	},
	{ Id = "Aura", Group = "cards", Text = "Gebruik {n} Aura", Daily = 80, Weekly = 600, Tier = 1 },
	-- Buiten het gevecht
	{ Id = "Upgrade", Group = "other", Text = "Upgrade {n} kaarten", Daily = 1, Weekly = 3, Tier = 2 },
	{ Id = "Chest", Group = "other", Text = "Open {n} kisten", Daily = 2, Weekly = 12, Tier = 1 },
} :: { Def }

local byId: { [string]: Def } = {}
for _, def in Challenges.List do
	byId[def.Id] = def
end

function Challenges.get(id: string): Def?
	return byId[id]
end

-- Beloning per moeilijkheid. Dagelijks: 20-50 goud + 1-3 gems. Wekelijks: 100-200 goud + 5-10 gems + kist.
Challenges.DailyRewards = {
	{ Gold = 20, Gems = 1 },
	{ Gold = 35, Gems = 2 },
	{ Gold = 50, Gems = 3 },
} :: { Reward }

Challenges.WeeklyRewards = {
	{ Gold = 100, Gems = 5, Chest = "Snack" },
	{ Gold = 150, Gems = 7, Chest = "Golden" },
	{ Gold = 200, Gems = 10, Chest = "Giant" },
} :: { Reward }

-- Doel van een challenge ("Daily" of "Weekly").
function Challenges.target(def: Def, kind: string): number
	return if kind == "Weekly" then def.Weekly else def.Daily
end

function Challenges.reward(def: Def, kind: string): Reward
	local list = if kind == "Weekly" then Challenges.WeeklyRewards else Challenges.DailyRewards
	return list[math.clamp(def.Tier, 1, #list)]
end

function Challenges.describe(def: Def, kind: string): string
	local target = Challenges.target(def, kind)
	local line = string.gsub(def.Text, "{n}", tostring(target))
	if target == 1 then
		-- "Upgrade 1 kaart" in plaats van "Upgrade 1 kaarten".
		line = string.gsub(line, " kaarten", " kaart")
	end
	return line
end

-- Weken beginnen op maandag. Dag 0 (1 januari 1970) was een donderdag, dus dag 4 was de eerste maandag.
-- Werkt met de dag-getallen van Progression.dayIndex (in Studio zijn dagen korter, weken dus ook).
function Challenges.weekIndex(dayIndex: number): number
	return (dayIndex - 4) // 7
end

-- Eerste dag-getal van de volgende week.
function Challenges.nextWeekDay(dayIndex: number): number
	return (Challenges.weekIndex(dayIndex) + 1) * 7 + 4
end

-- Wat er in één gevecht gebeurde, per stat (voor Progress.challengeBattle).
export type BattleInfo = {
	Result: string, -- "win", "lose" of "draw"
	Crowns: number,
	OppCrowns: number,
	Towers: number,
	Kills: number,
	Duration: number, -- seconden gespeeld (zonder aftellen)
	Plays: { [string]: number },
}

Challenges.QuickWinTime = 120

function Challenges.battleStats(info: BattleInfo): { [string]: number }
	local win = info.Result == "win"
	local stats: { [string]: number } = {
		Play = 1,
		Win = if win then 1 else 0,
		Crowns = info.Crowns,
		Towers = info.Towers,
		ThreeCrown = if win and info.Crowns >= 3 then 1 else 0,
		QuickWin = if win and info.Duration <= Challenges.QuickWinTime then 1 else 0,
		Flawless = if win and info.OppCrowns == 0 then 1 else 0,
		Kills = info.Kills,
		Spell = 0,
		Troop = 0,
		Building = 0,
		Rare = 0,
		Epic = 0,
		Legendary = 0,
		Heavy = 0,
		Cheap = 0,
		Aura = 0,
	}
	for id, count in info.Plays do
		local card = Cards.get(id)
		if card then
			if card.Spell then
				stats.Spell += count
			elseif card.Troop and card.Troop.Building then
				stats.Building += count
			else
				stats.Troop += count
			end
			if card.Rarity ~= "Common" then
				stats[card.Rarity] += count
			end
			if card.Cost >= 5 then
				stats.Heavy += count
			elseif card.Cost <= 2 then
				stats.Cheap += count
			end
			stats.Aura += card.Cost * count
		end
	end
	return stats
end

-- Kan deze speler de challenge halen met de kaarten die hij heeft?
function Challenges.possible(def: Def, owned: { [string]: any }): boolean
	local need = def.Needs
	if not need then
		return true
	end
	for id in owned do
		local card = Cards.get(id)
		if card then
			if need == "Building" and card.Troop and card.Troop.Building then
				return true
			elseif need == "Cheap" and card.Cost <= 2 then
				return true
			elseif need == "Heavy" and card.Cost >= 5 then
				return true
			elseif need == "Spell" and card.Spell then
				return true
			elseif card.Rarity == need then
				return true
			end
		end
	end
	return false
end

-- Kiest een nieuwe set: eerst één gevechts-challenge, dan de rest uit alles wat kan (allemaal verschillend).
function Challenges.pick(owned: { [string]: any }, rng: Random, avoid: { [string]: boolean }?): { Slot }
	local function poolOf(group: string?, taken: { [string]: boolean }): { Def }
		local pool = {}
		for _, def in Challenges.List do
			if not taken[def.Id] and (group == nil or def.Group == group) and Challenges.possible(def, owned) then
				table.insert(pool, def)
			end
		end
		return pool
	end
	local taken: { [string]: boolean } = {}
	-- Liever niet dezelfde als vorige keer (als er genoeg andere zijn).
	local soft = avoid or {}
	local slots: { Slot } = {}
	local function take(group: string?)
		local pool = poolOf(group, taken)
		local fresh = {}
		for _, def in pool do
			if not soft[def.Id] then
				table.insert(fresh, def)
			end
		end
		if #fresh > 0 then
			pool = fresh
		end
		if #pool == 0 then
			return
		end
		local def = pool[rng:NextInteger(1, #pool)]
		taken[def.Id] = true
		table.insert(slots, { Id = def.Id, Progress = 0, Claimed = false })
	end
	take("battle")
	while #slots < Challenges.PerSet do
		local before = #slots
		take(nil)
		if #slots == before then
			break
		end
	end
	return slots
end

-- Hoeveel challenges klaarliggen om te pakken (voor het rondje op de knop).
function Challenges.readyCount(state: State?, day: number): number
	if type(state) ~= "table" then
		return 0
	end
	local count = 0
	local function scan(list: { Slot }, kind: string, current: boolean)
		if not current then
			return
		end
		for _, slot in list do
			local def = byId[slot.Id]
			if def and not slot.Claimed and slot.Progress >= Challenges.target(def, kind) then
				count += 1
			end
		end
	end
	scan(state.Daily, "Daily", state.Day == day)
	scan(state.Weekly, "Weekly", state.Week == Challenges.weekIndex(day))
	return count
end

function Challenges.empty(): State
	return { Day = -1, Daily = {}, Week = -1, Weekly = {} }
end

return Challenges
