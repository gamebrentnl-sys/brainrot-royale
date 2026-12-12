--!strict
-- Speluitleg (tutorial) voor nieuwe spelers: een echt gevecht tegen een oefenbot, maar met vaste stappen.
--
--  welcome  -> uitleg arena (gevecht staat stil, tik om verder te gaan)
--  goal     -> torens en kronen (stil, tik)
--  aura     -> de Aura-balk (stil, tik)
--  play     -> zet je eerste held neer (stil tot je een kaart speelt; maar 2 kaarten zichtbaar)
--  march    -> kijk hoe je held aanvalt (gevecht loopt)
--  defend   -> de bot valt aan, verdedig (stil tot je een kaart speelt; nu 4 kaarten)
--  cycle    -> "volgende kaart" uitgelegd (gevecht loopt, hele deck in gebruik)
--  free     -> vrij spelen tot de koningstoren valt; de bot speelt traag en zwak
--  crown    -> korte melding na je eerste kroon
--
-- De client (TutorialUI.luau) laat bij elke stap de juiste tekst, pijl en donkere laag zien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Battle = require(script.Parent.Battle)
local ServerTypes = require(script.Parent.ServerTypes)

type Battle = ServerTypes.Battle
type TutorialState = ServerTypes.TutorialState

local Config = GameConfig.Battle
local Settings = GameConfig.Tutorial

local Tutorial = {}

-- Vaste volgorde: de eerste twee kaarten zijn goedkope helden, daarna nog twee helden.
Tutorial.Deck = {
	"Sokkolino",
	"PolpoPizzaiolo",
	"MiniMuffini",
	"BoxerinoBroccolo",
	"LampadinaMagica",
	"MonopattinoMatto",
	"LavatrinoGigante",
	"PolpettaCometa",
}

-- Wat elke stap doet. Tap = wacht op "tik om verder te gaan". Auto = na zoveel seconden door.
type StepInfo = {
	Frozen: boolean?,
	Tap: boolean?,
	WaitPlay: boolean?,
	Auto: number?,
	Cards: number?,
	ShowNext: boolean?,
	Next: string?,
}

local STEPS: { [string]: StepInfo } = {
	welcome = { Frozen = true, Tap = true, Next = "goal" },
	goal = { Frozen = true, Tap = true, Next = "aura" },
	aura = { Frozen = true, Tap = true, Next = "play" },
	play = { Frozen = true, WaitPlay = true, Cards = 2, Next = "march" },
	march = { Next = "defend" },
	defend = { Frozen = true, WaitPlay = true, Cards = 4, Next = "cycle" },
	cycle = { ShowNext = true, Auto = 7, Next = "free" },
	free = {},
	crown = { Auto = 5, Next = "free" },
}

local function enter(state: TutorialState, battle: Battle, step: string)
	local info = STEPS[step]
	state.Step = step
	state.Index += 1
	state.StepTime = 0
	state.Frozen = info.Frozen == true
	state.WaitPlay = info.WaitPlay == true
	state.PlayedAtStart = state.Played
	-- Kaarten en "volgende" gaan alleen open, nooit meer dicht.
	state.Cards = math.max(state.Cards, info.Cards or 0)
	state.ShowNext = state.ShowNext or info.ShowNext == true

	local me = battle.Sides[1]
	if step == "play" then
		me.Aura = Config.MaxAura
	elseif step == "defend" then
		-- Genoeg Aura om te verdedigen, en de bot stuurt één zwakke held over de brug.
		me.Aura = math.max(me.Aura, 6)
		local bot = battle.Sides[2]
		bot.Aura = Config.MaxAura
		for index, cardId in bot.Hand do
			local card = Cards.get(cardId)
			if card and card.Troop and not card.Troop.Building then
				-- Recht tegenover de baan waar de speler net zijn held zette (die is nu bij de rode toren).
				local laneX = Tutorial.playerLane(battle)
				if Battle.playCard(battle, 2, index, laneX, ArenaLayout.RiverMaxY + 1.5) then
					break
				end
			end
		end
		bot.Aura = 0
	end
end

-- Baan van de meeste blauwe troepen (links of rechts), zodat de aanval van de bot daar komt.
function Tutorial.playerLane(battle: Battle): number
	local left, right = ArenaLayout.BridgeXs[1], ArenaLayout.BridgeXs[2]
	local leftCount, rightCount = 0, 0
	for _, e in battle.Entities do
		if e.Alive and not e.IsTower and e.Side == 1 then
			if e.X < ArenaLayout.Width / 2 then
				leftCount += 1
			else
				rightCount += 1
			end
		end
	end
	-- De bot valt in de andere baan aan: zo moet je echt verdedigen bij je eigen toren.
	return if leftCount >= rightCount then right else left
end

-- Maakt van een gewoon gevecht een speluitleg. Roep dit aan direct na Battle.new.
function Tutorial.setup(battle: Battle)
	for side = 1, 2 do
		local s = battle.Sides[side]
		local hand, queue = {}, {}
		for i, id in Tutorial.Deck do
			if i <= Config.HandSize then
				table.insert(hand, id)
			else
				table.insert(queue, id)
			end
		end
		s.Hand = hand
		s.Queue = queue
		s.Deck = table.clone(Tutorial.Deck)
	end
	-- Geen aftellen: de uitleg begint meteen (de klok staat stil tot je je eerste kaart speelt).
	battle.Phase = "battle"
	battle.TimeLeft = Config.MatchTime
	battle.Sides[2].Aura = 0

	-- Zwakkere torens bij de oefenbot, zodat het gevecht kort en winbaar is.
	for _, e in battle.Entities do
		if e.IsTower and e.Side == 2 then
			e.Hp = math.floor(e.Hp * Settings.EnemyTowerHp)
			e.MaxHp = e.Hp
			e.Damage *= Settings.EnemyTowerDamage
		end
	end

	local state: TutorialState = {
		Step = "",
		Index = 0,
		StepTime = 0,
		Cards = 2,
		ShowNext = false,
		Frozen = true,
		WaitPlay = false,
		Played = 0,
		PlayedAtStart = 0,
		BotTimer = Settings.BotFirstDelay,
		CrownShown = false,
	}
	battle.Tutorial = state
	enter(state, battle, "welcome")
end

-- "Tik om verder te gaan" van de client. `index` moet de huidige stap zijn (anders dubbel tikken).
function Tutorial.next(battle: Battle, index: number)
	local state = battle.Tutorial
	if not state or state.Index ~= index then
		return
	end
	local info = STEPS[state.Step]
	if info and info.Tap and info.Next then
		enter(state, battle, info.Next)
	end
end

local function enemyTowerHit(battle: Battle): boolean
	for _, e in battle.Entities do
		if e.IsTower and e.Side == 2 and e.Hp < e.MaxHp then
			return true
		end
	end
	return false
end

local function sideTowerDown(battle: Battle): boolean
	for id in battle.Destroyed do
		if id == "R_Left" or id == "R_Right" then
			return true
		end
	end
	return false
end

-- De oefenbot: speelt af en toe één goedkope held. Hij verdedigt niet, zodat je kunt winnen.
local function botPlay(battle: Battle, state: TutorialState, dt: number)
	state.BotTimer -= dt
	if state.BotTimer > 0 then
		return
	end
	state.BotTimer = Settings.BotInterval + math.random() * 4
	local bot = battle.Sides[2]
	for index, cardId in bot.Hand do
		local card = Cards.get(cardId)
		local troop = card and card.Troop
		if card and troop and not troop.Building and card.Cost <= Settings.BotMaxCost and card.Cost <= bot.Aura then
			local laneX = ArenaLayout.BridgeXs[math.random(1, 2)]
			Battle.playCard(battle, 2, index, laneX, ArenaLayout.RiverMaxY + 2.5)
			return
		end
	end
end

-- Elke tik van de server (in plaats van Bot.update).
function Tutorial.update(battle: Battle, dt: number)
	local state = battle.Tutorial
	if not state or not Battle.isRunning(battle) then
		return
	end
	local info = STEPS[state.Step]
	if not info then
		return
	end

	if state.WaitPlay and state.Played > state.PlayedAtStart and info.Next then
		enter(state, battle, info.Next)
		return
	end
	if state.Frozen then
		return
	end
	state.StepTime += dt

	if state.Step == "march" then
		-- Door zodra je held de toren raakt, of na een tijdje.
		if (enemyTowerHit(battle) and state.StepTime >= 2.5) or state.StepTime >= 11 then
			enter(state, battle, "defend")
		end
		return
	end

	if not state.CrownShown and sideTowerDown(battle) then
		state.CrownShown = true
		enter(state, battle, "crown")
		return
	end
	local auto = info.Auto
	if auto and info.Next and state.StepTime >= auto then
		enter(state, battle, info.Next)
		return
	end
	if state.Step == "free" or state.Step == "crown" or state.Step == "cycle" then
		botPlay(battle, state, dt)
	end
end

return Tutorial
