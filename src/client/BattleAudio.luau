--!strict
-- Koppelt het gevecht aan geluid: kijkt naar elke momentopname van de server en
-- speelt de juiste geluiden en muziek af. Raakt de spelregels niet aan.
--
-- Welk aanvalsgeluid een troep maakt, wordt bepaald uit zijn stats (Cards.luau).
-- Wil je het voor één kaart anders? Zet het in CARD_SOUNDS hieronder.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Audio = require(script.Parent.Audio)

local BattleAudio = {}

type CardSound = {
	attack: string?, -- geluid bij elke aanval
	impact: string?, -- geluid als het projectiel aankomt (alleen voor schutters)
	pitch: number?,
}

-- Eigen keuze per kaart. Kaarten die hier niet staan krijgen automatisch een geluid.
local CARD_SOUNDS: { [string]: CardSound } = {
	Sokkolino = { attack = "HitLight", pitch = 1.1 },
	MiniMuffini = { attack = "HitBite", pitch = 1.15 },
	PolpoPizzaiolo = { attack = "ShotThrow", impact = "ImpactSmall" },
	BoxerinoBroccolo = { attack = "HitHeavy", pitch = 1.05 },
	LampadinaMagica = { attack = "ShotMagic" },
	MonopattinoMatto = { attack = "HitBonk", pitch = 0.9 },
	LavatrinoGigante = { attack = "HitHeavy", pitch = 0.8 },
	Clippini = { attack = "HitBlade", pitch = 1.2 },
	Buzzini = { attack = "HitBite", pitch = 1.35 },
	Pentolino = { attack = "ShotLob", impact = "HitBonk" },
	Cannoncino = { attack = "ShotCannon", impact = "ImpactSmall" },
}

-- Hoe lang een projectiel onderweg is in BattleRenderer (voor het inslag-geluid).
local PROJECTILE_TIME = 0.3
-- Vijandelijke geluiden iets zachter, zodat je eigen troepen opvallen.
local ENEMY_VOLUME = 0.8
local BIG_HP = 1000

type UnitInfo = { card: string, side: number, maxHp: number }

local units: { [number]: UnitInfo } = {}
local towers: { [string]: { alive: boolean, active: boolean } } = {}
local crowns = { 0, 0 }
local phase = ""
local lastSecond = -1
local auraWasFull = false
local doubleAura = false
local cache: { [string]: CardSound } = {}

-- Muziek en ladders (zie het document "Geluidsontwerp Brainrot Royale").
local OVERTIME_SPEED = 2 ^ (1 / 12) -- een halve toon hoger en iets sneller, zoals de laatste ronde in een racegame
local KILL_WINDOW = 1.6 -- seconden waarbinnen kills een ladder vormen
local killStep = 0
local lastKill = -math.huge
local towerSteps: { [string]: number } = {} -- per vijandelijke toren: hoeveel 10%-stappen al geklonken
local lastTowerHit = -math.huge

local function sizePitch(card: Cards.Card): number
	local troop = card.Troop
	if not troop then
		return 1
	end
	-- Groot = lager, klein = hoger.
	return math.clamp(1.3 - troop.Height * 0.25, 0.75, 1.25)
end

local function soundFor(cardId: string): CardSound
	local cached = cache[cardId]
	if cached then
		return cached
	end
	local card = Cards.get(cardId)
	local result: CardSound = {}
	local custom = CARD_SOUNDS[cardId]
	if custom then
		result = { attack = custom.attack, impact = custom.impact, pitch = custom.pitch }
	elseif card and card.Troop then
		local troop = card.Troop
		if troop.Kamikaze then
			result.attack = nil -- de ontploffing maakt al geluid
		elseif troop.Ranged then
			if troop.Building then
				result.attack, result.impact = "ShotCannon", "ImpactSmall"
			elseif troop.SplashRadius > 0 then
				result.attack, result.impact = "ShotLob", "ImpactSmall"
			else
				result.attack, result.impact = "ShotThrow", "ImpactSmall"
			end
		elseif troop.Flying or troop.Hp < 200 then
			result.attack = "HitBite"
		elseif troop.Hp >= BIG_HP or troop.SplashRadius > 0 then
			result.attack = "HitHeavy"
		else
			result.attack = "HitLight"
		end
	end
	if result.pitch == nil and card then
		result.pitch = sizePitch(card)
	end
	cache[cardId] = result
	return result
end

local function sideVolume(side: number): number
	return if side == 1 then 1 else ENEMY_VOLUME
end

local function playHit(effect: BattleTypes.Effect)
	local cardId = effect.card or ""
	if cardId == "" then
		-- Torens hebben geen kaart.
		Audio.play("TowerShot", { volume = sideVolume(effect.side) })
		return
	end
	local s = soundFor(cardId)
	local volume = sideVolume(effect.side)
	if s.attack then
		Audio.play(s.attack, { pitch = s.pitch, volume = volume })
	end
	if s.impact and effect.ranged then
		Audio.play(s.impact, { pitch = s.pitch, volume = volume * 0.8, delay = PROJECTILE_TIME })
	end
end

local function playBoom(effect: BattleTypes.Effect)
	local card = effect.card and Cards.get(effect.card)
	local spell = card and card.Spell
	local radius = effect.radius or 2
	if spell then
		if spell.FreezeTime then
			Audio.play("Freeze")
			return
		end
		if spell.StunTime and spell.Damage <= 0 then
			Audio.play("Zap")
			return
		end
		if spell.Damage <= 0 and spell.Knockback then
			Audio.play("Knockback")
			return
		end
		if spell.Damage <= 0 and spell.SpawnCardId then
			Audio.play("DeployHeavy")
			return
		end
		if spell.StunTime then
			Audio.play("Zap", { volume = 0.7 })
		end
		if spell.Knockback then
			Audio.play("Knockback", { volume = 0.7 })
		end
	end
	if radius >= 2.5 then
		Audio.play("Explosion", { pitch = math.clamp(1.2 - radius * 0.06, 0.8, 1.1) })
	else
		Audio.play("ExplosionSmall")
	end
end

local function playEffect(effect: BattleTypes.Effect)
	if effect.kind == "hit" then
		playHit(effect)
	elseif effect.kind == "spell" then
		Audio.play("SpellCast", { volume = sideVolume(effect.side) })
	elseif effect.kind == "boom" then
		playBoom(effect)
	elseif effect.kind == "zone" then
		Audio.play("Zone")
	end
end

-- Muziek in lagen: Base altijd, Harmony zodra het gevecht loopt, Melody als het druk wordt.
-- Laatste minuut: de vollere MusicFinal. Overtime: die versie een halve toon hoger.
local function updateMusic(snapshot: BattleTypes.Snapshot)
	local p = snapshot.phase
	if p == "countdown" then
		return -- stil tijdens het aftellen: de muziek valt in op START
	end
	local finalMinute = p == "overtime" or (p == "battle" and snapshot.timeLeft <= GameConfig.Battle.DoubleAuraTime)
	if finalMinute then
		Audio.playMusicSet("final", { "MusicFinal" }, nil, 2)
		Audio.setMusicSpeed(if p == "overtime" then OVERTIME_SPEED else 1)
		return
	end
	Audio.playMusicSet(
		"battle",
		{ "MusicBase", "MusicHarmony", "MusicMelody" },
		{ MusicBase = 1, MusicHarmony = 0, MusicMelody = 0 },
		0.05
	)
	local elapsed = GameConfig.Battle.MatchTime - snapshot.timeLeft
	local busy = #snapshot.units >= 5 or os.clock() - lastTowerHit < 6
	Audio.setLayer("MusicHarmony", if elapsed > 6 or #snapshot.units > 0 then 1 else 0, 3)
	Audio.setLayer("MusicMelody", if busy or elapsed > 40 then 1 else 0, 2.5)
end

local function updateFlow(snapshot: BattleTypes.Snapshot)
	local newPhase = snapshot.phase
	local second = math.ceil(snapshot.timeLeft)

	if newPhase == "countdown" then
		-- 3, 2, 1 op een G (de kwint), START valt op de grondtoon C: spanning, dan oplossing.
		if second ~= lastSecond and second >= 1 and second <= 3 then
			Audio.playNote("NoteMarimba", 7, { volume = 1.2 })
		end
	elseif newPhase == "battle" or newPhase == "overtime" then
		if phase == "countdown" then
			Audio.play("CountdownGo")
		elseif newPhase == "overtime" and phase == "battle" then
			Audio.play("Overtime")
			Audio.duck(0.4, 2)
		end
		-- Laatste 10 seconden: tik die elke seconde een halve toon stijgt.
		if second ~= lastSecond and second >= 1 and second <= 10 then
			Audio.playNote("ClockTick", 10 - second, { volume = if second <= 3 then 1.2 else 1 })
		end
		if snapshot.doubleAura and not doubleAura and newPhase == "battle" then
			Audio.playOnBeat("DoubleAura")
			Audio.duck(0.5, 1.5)
		end
	elseif newPhase == "ended" and phase ~= "ended" and phase ~= "" then
		Audio.stopMusic(0.6)
		Audio.play("MatchEnd")
	end

	doubleAura = snapshot.doubleAura
	lastSecond = second
	phase = newPhase
end

local function updateUnits(snapshot: BattleTypes.Snapshot)
	local seen: { [number]: boolean } = {}
	local deployed: { [string]: boolean } = {}
	for _, unit in snapshot.units do
		seen[unit.id] = true
		if not units[unit.id] then
			units[unit.id] = { card = unit.card, side = unit.side, maxHp = unit.maxHp }
			-- Meerdere troepen van dezelfde kaart tegelijk = één geluid.
			local key = `{unit.card}:{unit.side}`
			if not deployed[key] and phase ~= "" then
				deployed[key] = true
				local big = unit.maxHp >= BIG_HP
				Audio.play(if big then "DeployHeavy" else "Deploy", {
					volume = sideVolume(unit.side),
					pitch = soundFor(unit.card).pitch,
				})
			end
		end
	end
	if snapshot.phase == "ended" then
		table.clear(units)
		return
	end
	for id, info in units do
		if not seen[id] then
			units[id] = nil
			local big = info.maxHp >= BIG_HP
			Audio.play(if big then "DeathBig" else "DeathPoof", {
				volume = sideVolume(info.side),
				pitch = soundFor(info.card).pitch,
			})
			if info.side ~= 1 then
				-- Vijand verslagen: een noot die per snelle kill hoger klimt (zoals combo's in puzzelspellen).
				local now = os.clock()
				killStep = if now - lastKill < KILL_WINDOW then killStep + 1 else 1
				lastKill = now
				Audio.ladderNote("NoteBell", killStep, { volume = 0.8, delay = 0.05 })
			end
		end
	end
end

local function updateTowers(snapshot: BattleTypes.Snapshot)
	for _, tower in snapshot.towers do
		local old = towers[tower.id]
		local enemy = string.sub(tower.id, 1, 2) == "R_"
		if enemy and tower.alive and tower.maxHp > 0 then
			-- Elke 10% schade aan een vijandelijke toren: een hogere noot, tot hij valt.
			local step = math.clamp(math.floor((1 - tower.hp / tower.maxHp) * 10), 0, 9)
			local done = towerSteps[tower.id] or 0
			if step > done then
				towerSteps[tower.id] = step
				lastTowerHit = os.clock()
				Audio.ladderNote("NoteMarimba", step, { volume = 0.9 })
			end
		end
		if old then
			if old.alive and not tower.alive then
				Audio.play("TowerDestroyed", { vary = 0.03 })
				Audio.duck(0.35, 2.2)
			elseif tower.alive and tower.active and not old.active and string.find(tower.id, "King") then
				Audio.play("KingAwake")
			end
		end
		towers[tower.id] = { alive = tower.alive, active = tower.active }
	end

	local blue, red = snapshot.crowns[1] or 0, snapshot.crowns[2] or 0
	if blue > crowns[1] then
		Audio.playOnBeat("CrownGet", { delay = 0.4, vary = 0 })
	end
	if red > crowns[2] then
		Audio.playOnBeat("CrownLost", { delay = 0.4, vary = 0 })
	end
	crowns = { blue, red }
end

local function updateAura(snapshot: BattleTypes.Snapshot)
	local full = snapshot.aura >= GameConfig.Battle.MaxAura - 0.01
	if full and not auraWasFull and (snapshot.phase == "battle" or snapshot.phase == "overtime") then
		-- Aura vol: twee belletjes (E en G) op de tel.
		local wait = Audio.timeToNextBeat()
		Audio.playNote("NoteBell", 16, { volume = 0.5, delay = wait })
		Audio.playNote("NoteBell", 19, { volume = 0.5, delay = wait + 0.09 })
	end
	auraWasFull = full
end

-- Nieuw gevecht: alles terug naar het begin.
function BattleAudio.start()
	table.clear(units)
	table.clear(towers)
	crowns = { 0, 0 }
	phase = ""
	lastSecond = -1
	auraWasFull = false
	doubleAura = false
	killStep = 0
	lastKill = -math.huge
	table.clear(towerSteps)
	lastTowerHit = -math.huge
end

function BattleAudio.apply(snapshot: BattleTypes.Snapshot)
	local firstSnapshot = phase == ""
	updateFlow(snapshot)
	if firstSnapshot then
		-- Eerste momentopname: alleen onthouden wat er al staat, geen geluid.
		for _, unit in snapshot.units do
			units[unit.id] = { card = unit.card, side = unit.side, maxHp = unit.maxHp }
		end
		for _, tower in snapshot.towers do
			towers[tower.id] = { alive = tower.alive, active = tower.active }
		end
		crowns = { snapshot.crowns[1] or 0, snapshot.crowns[2] or 0 }
	else
		updateUnits(snapshot)
		updateTowers(snapshot)
	end
	updateAura(snapshot)
	if snapshot.phase ~= "ended" then
		updateMusic(snapshot)
		for _, effect in snapshot.effects do
			playEffect(effect)
		end
	end
end

function BattleAudio.showResult(result: string)
	Audio.stopMusic(0.4)
	local name = if result == "win" then "Win" elseif result == "lose" then "Lose" else "Draw"
	Audio.play(name, { delay = 0.9, vary = 0 })
end

-- Speler koos een kaart in de hand.
function BattleAudio.cardSelected(index: number?)
	if index then
		-- Elk kaartvakje een eigen noot (C, D, E, G): kiezen klinkt als een melodietje.
		Audio.play("CardSelect", { vary = 0.03, volume = 0.6 })
		Audio.ladderNote("NoteMarimba", index + 5, { volume = 0.6 })
	end
end

-- Klikgeluid voor alle knoppen in het scherm. Een knop met het attribuut
-- ClickSound = "None" blijft stil; ClickSound = "<Naam>" speelt een ander geluid.
local function hookButton(button: GuiButton)
	button.Activated:Connect(function()
		local custom = button:GetAttribute("ClickSound")
		if custom == "None" then
			return
		end
		Audio.play(if type(custom) == "string" then custom else "UiClick")
	end)
end

function BattleAudio.hookButtons(playerGui: PlayerGui)
	for _, descendant in playerGui:GetDescendants() do
		if descendant:IsA("GuiButton") then
			hookButton(descendant)
		end
	end
	playerGui.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("GuiButton") then
			hookButton(descendant)
		end
	end)
end

function BattleAudio.init(playerGui: PlayerGui?)
	Audio.init()
	local gui = playerGui or (Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui)
	BattleAudio.hookButtons(gui)
	local ready, total = Audio.countReady()
	if ready < total then
		print(`[Audio] {ready}/{total} geluiden hebben een asset-ID (zie src/client/Sounds.luau).`)
	end
end

return BattleAudio
