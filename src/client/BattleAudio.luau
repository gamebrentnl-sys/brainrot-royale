--!strict
-- Koppelt het gevecht aan geluid: kijkt naar elke momentopname van de server en
-- speelt de juiste geluiden en muziek af. Raakt de spelregels niet aan.
--
-- Hoe elke kaart klinkt (stem, stappen, klap, ...) staat in CardSounds.luau.
-- Kaarten die daar niet staan krijgen automatisch een geluid uit hun stats.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Audio = require(script.Parent.Audio)
local CardSounds = require(script.Parent.CardSounds)

local BattleAudio = {}

type CardSound = CardSounds.Profile

-- Hoe lang een projectiel onderweg is in BattleRenderer (voor het inslag-geluid).
local PROJECTILE_TIME = 0.3
-- Vijandelijke geluiden iets zachter, zodat je eigen troepen opvallen.
local ENEMY_VOLUME = 0.8
local BIG_HP = 1000

type UnitInfo = {
	card: string,
	side: number,
	maxHp: number,
	hp: number,
	x: number,
	y: number,
	walked: number, -- afgelegde tegels sinds de laatste voetstap
	moved: number, -- afgelegde tegels sinds de laatste klap (voor de aanloop)
	lastHurt: number,
	nextWindup: number?, -- wanneer de volgende klap valt (schatting)
	charging: boolean,
}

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
	local custom = CardSounds[cardId]
	local result: CardSound = if custom then table.clone(custom) else {}
	local troop = card and card.Troop
	if not custom and troop then
		-- Geen eigen profiel: iets passends uit de stats.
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
		if not troop.Building then
			result.voice = { "Ha", "Yo" }
			result.notes = if troop.Hp >= BIG_HP then { -5, -3 } else { 4, 7 }
			result.step = if troop.Flying then "StepBuzz" elseif troop.Hp >= BIG_HP then "StepHeavy" else "StepLight"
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

-- De "grondtoon" van een stem: de eerste noot van zijn zinnetje.
local function voiceNote(s: CardSound): number?
	if s.voice and s.notes then
		return s.notes[1]
	end
	return nil
end

-- Hoe lang de aanloop duurt vóór de klap valt.
local WINDUP_LEAD: { [string]: number } = { WindupWhoosh = 0.18, WindupBig = 0.42, WindupMagic = 0.35 }
-- Hoeveel tegels tussen twee voetstap-geluiden, per soort.
local STRIDE: { [string]: number } = { StepLight = 0.6, StepHeavy = 0.9, StepWheel = 1.4, StepBuzz = 1.7 }
local MAX_STEPS_PER_TICK = 3
local PHRASE_COOLDOWN = 4 -- zelfde kaart (bijv. opgeroepen door een gebouw) praat niet elke keer
local lastPhrase: { [string]: number } = {}

-- Speel het zinnetje van een kaart: lettergrepen achter elkaar, elk op zijn eigen noot.
local function playPhrase(s: CardSound, volume: number, delay: number): number
	local voice, notes = s.voice, s.notes
	if not voice or not notes then
		return delay
	end
	local t = delay
	for i, syllable in voice do
		local note = notes[i] or notes[#notes]
		Audio.playNote(`Voice{syllable}`, note, { volume = volume, delay = t })
		-- Hoge stemmetjes praten sneller, lage langzamer.
		t += math.clamp(0.11 - note * 0.002, 0.07, 0.15)
	end
	return t
end

-- Zoek de troep die net een klap uitdeelde (zelfde kaart en kant, dichtst bij de plek).
local function findAttacker(effect: BattleTypes.Effect): UnitInfo?
	local best: UnitInfo? = nil
	local bestDist = 1.5
	for _, info in units do
		if info.card == effect.card and info.side == effect.side then
			local d = math.abs(info.x - effect.x) + math.abs(info.y - effect.y)
			if d < bestDist then
				best, bestDist = info, d
			end
		end
	end
	return best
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
	if s.attackLayer then
		Audio.play(s.attackLayer, { pitch = s.pitch, volume = volume * 0.8 })
	end
	if s.impact and effect.ranged then
		Audio.play(s.impact, { pitch = s.pitch, volume = volume * 0.8, delay = PROJECTILE_TIME })
	end
	if s.impactLayer and effect.ranged then
		Audio.play(s.impactLayer, { pitch = s.pitch, volume = volume * 0.7, delay = PROJECTILE_TIME })
	end
	local note = voiceNote(s)
	if note and s.yell and math.random() < s.yell then
		Audio.playNote("VoiceYell", note, { volume = volume * 0.8, delay = 0.02 })
	end
	-- Plan de aanloop voor de volgende klap (zoals een reus die zijn arm al optilt).
	local card = Cards.get(cardId)
	local troop = card and card.Troop
	if s.windup and troop and troop.HitSpeed >= 1 then
		local attacker = findAttacker(effect)
		if attacker then
			attacker.nextWindup = os.clock() + troop.HitSpeed - (WINDUP_LEAD[s.windup] or 0.2)
			attacker.moved = 0
		end
	end
end

local function playBoom(effect: BattleTypes.Effect)
	local card = effect.card and Cards.get(effect.card)
	local spell = card and card.Spell
	local radius = effect.radius or 2
	local s = if effect.card then soundFor(effect.card) else nil
	if s and s.boom then
		if s.boom == "HitMetal" then
			-- Regen van vorken: een paar klangen kort na elkaar.
			for i = 0, 4 do
				Audio.play("HitMetal", { delay = i * 0.06 + math.random() * 0.03, pitch = 0.9 + math.random() * 0.4 })
			end
		else
			Audio.play(s.boom)
		end
	end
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

local function playSpell(effect: BattleTypes.Effect)
	local volume = sideVolume(effect.side)
	Audio.play("SpellCast", { volume = volume })
	local s = if effect.card then soundFor(effect.card) else nil
	if not s then
		return
	end
	if s.cast then
		Audio.play(s.cast, { volume = volume, delay = 0.05 })
	end
	if s.fall then
		-- De fluit (0,8 s) eindigt precies op de inslag.
		Audio.play("SpellFall", { volume = volume, delay = math.max(0, (effect.delay or 0.8) - 0.8) })
	end
end

local function playEffect(effect: BattleTypes.Effect)
	if effect.kind == "hit" then
		playHit(effect)
	elseif effect.kind == "spell" then
		playSpell(effect)
	elseif effect.kind == "boom" then
		playBoom(effect)
	elseif effect.kind == "zone" then
		Audio.play("Zone")
	end
end

-- Elke arena heeft een eigen extra muzieklaag die meeloopt met de gevechtsmuziek.
-- Sleutel = arenanaam uit Progression.Arenas.
BattleAudio.ARENA_LAYER = {
	["Sakura School"] = "MusicArenaSakura", -- koto en windbelletjes
	["Neon City"] = "MusicArenaNeon", -- synthwave-arpeggio
	["Night Market"] = "MusicArenaMarket", -- shamisen, festivalfluit, bekkentjes
	["Volcano Dojo"] = "MusicArenaVolcano", -- taiko-trommels
	["Snow Shrine"] = "MusicArenaSnow", -- celesta en windbelletjes
	["Aura Colosseum"] = "MusicArenaColosseum", -- koor en orkestklappen
} :: { [string]: string }
local arenaLayer = "MusicArenaSakura"

-- Muziek in lagen: Base altijd, Harmony zodra het gevecht loopt, Melody als het druk wordt.
-- De arena-laag zit er vanaf het begin zacht in en komt vol mee met de Harmony.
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
		"battle:" .. arenaLayer,
		{ "MusicBase", "MusicHarmony", "MusicMelody", arenaLayer },
		{ MusicBase = 1, MusicHarmony = 0, MusicMelody = 0, [arenaLayer] = 0.6 },
		0.05
	)
	local elapsed = GameConfig.Battle.MatchTime - snapshot.timeLeft
	local busy = #snapshot.units >= 5 or os.clock() - lastTowerHit < 6
	local started = elapsed > 6 or #snapshot.units > 0
	Audio.setLayer("MusicHarmony", if started then 1 else 0, 3)
	Audio.setLayer(arenaLayer, if started then 1 else 0.6, 3)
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

local function newInfo(unit: BattleTypes.UnitSnapshot): UnitInfo
	return {
		card = unit.card,
		side = unit.side,
		maxHp = unit.maxHp,
		hp = unit.hp,
		x = unit.x,
		y = unit.y,
		walked = math.random() * 0.5, -- niet alle troepen precies tegelijk een stap
		moved = 0,
		lastHurt = -math.huge,
		nextWindup = nil,
		charging = false,
	}
end

-- Neerzetten: plof + zinnetje + (gebouw) bouwgeluid + (legendarisch) fanfare.
local function playDeploy(unit: BattleTypes.UnitSnapshot)
	local card = Cards.get(unit.card)
	local troop = card and card.Troop
	local s = soundFor(unit.card)
	local volume = sideVolume(unit.side)
	local big = unit.maxHp >= BIG_HP
	if troop and troop.Building then
		Audio.play("BuildPlace", { volume = volume })
	else
		Audio.play(if big then "DeployHeavy" else "Deploy", { volume = volume, pitch = s.pitch })
	end
	local key = `{unit.card}:{unit.side}`
	local now = os.clock()
	if now - (lastPhrase[key] or -math.huge) > PHRASE_COOLDOWN then
		lastPhrase[key] = now
		local finish = playPhrase(s, volume * (if unit.side == 1 then 1 else 0.75), 0.12)
		local note = voiceNote(s)
		if s.shout and note then
			Audio.playNote(s.shout, note, { volume = volume, delay = finish + 0.05 })
		end
	end
	if card and card.Rarity == "Legendary" then
		Audio.playOnBeat("LegendaryArrive", { volume = volume, vary = 0 })
		Audio.duck(0.6, 1.2)
	end
end

local function updateUnits(snapshot: BattleTypes.Snapshot)
	local seen: { [number]: boolean } = {}
	local deployed: { [string]: boolean } = {}
	local now = os.clock()
	local steps = 0
	for _, unit in snapshot.units do
		seen[unit.id] = true
		local info = units[unit.id]
		if not info then
			units[unit.id] = newInfo(unit)
			-- Meerdere troepen van dezelfde kaart tegelijk = één geluid.
			local key = `{unit.card}:{unit.side}`
			if not deployed[key] and phase ~= "" then
				deployed[key] = true
				playDeploy(unit)
			end
			continue
		end

		local s = soundFor(unit.card)
		local volume = sideVolume(unit.side)
		local note = voiceNote(s)
		local dist = math.abs(unit.x - info.x) + math.abs(unit.y - info.y)
		info.x, info.y = unit.x, unit.y
		info.moved += dist

		-- Voetstappen: elke paar tegels één, en nooit meer dan een paar per tik.
		if s.step and dist > 0.01 and dist < 2 then
			info.walked += dist
			local stride = STRIDE[s.step] or 0.8
			if info.walked >= stride then
				info.walked -= stride
				if steps < MAX_STEPS_PER_TICK then
					steps += 1
					local stepPitch = if s.step == "StepLight" then (s.pitch or 1) else 1
					Audio.play(s.step, { volume = volume, pitch = stepPitch, vary = 0.1 })
				end
			end
		end

		-- Opladen (Sir Carrello): als hij ineens veel sneller gaat.
		local card = Cards.get(unit.card)
		local troop = card and card.Troop
		if troop and troop.ChargeAfter and troop.ChargeSpeed then
			local fast = dist / GameConfig.Battle.TickRate > (troop.Speed + troop.ChargeSpeed) / 2
			if fast and not info.charging then
				Audio.play("WindupBig", { volume = volume })
				if note then
					Audio.playNote("VoiceYell", note, { volume = volume, delay = 0.1 })
				end
			end
			info.charging = fast
		end

		-- Aanloop vlak voor de volgende klap. Loopt hij weer, dan was er geen klap meer.
		local windupAt = info.nextWindup
		if windupAt and s.windup then
			if info.moved > 0.3 then
				info.nextWindup = nil
			elseif now >= windupAt - 0.1 then
				info.nextWindup = nil
				Audio.play(s.windup, { volume = volume, delay = math.max(0, windupAt - now) })
			end
		end

		-- Geraakt: af en toe een "oef!" (niet bij elke tik, en niet bij piepkleine zwermen).
		if unit.hp < info.hp and note and info.maxHp >= 300 and now - info.lastHurt > 1.6 then
			info.lastHurt = now
			if math.random() < 0.5 then
				Audio.playNote("VoiceHurt", note, { volume = volume * 0.8 })
			end
		end
		info.hp = unit.hp
	end
	if snapshot.phase == "ended" then
		table.clear(units)
		return
	end
	for id, info in units do
		if not seen[id] then
			units[id] = nil
			local s = soundFor(info.card)
			local big = info.maxHp >= BIG_HP
			Audio.play(if big then "DeathBig" else "DeathPoof", {
				volume = sideVolume(info.side),
				pitch = s.pitch,
			})
			-- Een wegzakkend "waaa..." in de eigen stem. Bij zwermen niet bij elk beestje.
			local note = voiceNote(s)
			local card = Cards.get(info.card)
			local swarm = card and card.Troop and card.Troop.Count >= 3
			if note and (not swarm or math.random() < 0.3) then
				Audio.playNote("VoiceDie", note, { volume = sideVolume(info.side) * 0.8, delay = 0.03 })
			end
			if info.side ~= 1 then
				-- Vijand verslagen: een noot die per snelle kill hoger klimt (zoals combo's in puzzelspellen).
				local now2 = os.clock()
				killStep = if now2 - lastKill < KILL_WINDOW then killStep + 1 else 1
				lastKill = now2
				Audio.ladderNote("NoteBell", killStep, { volume = 0.7, delay = 0.05 })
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
				Audio.ladderNote("NoteMarimba", step, { volume = 0.7 })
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
-- Rustige muziek in de lobby (en tijdens het zoeken naar een tegenstander).
function BattleAudio.lobby()
	Audio.playMusicSet("lobby", { "MusicLobby" }, nil, 1.5)
end

-- arenaTitle = naam van de arena (kiest de arena-muzieklaag), zie BattleTypes.BattleEvent.
function BattleAudio.start(arenaTitle: string?)
	arenaLayer = BattleAudio.ARENA_LAYER[arenaTitle or ""] or "MusicArenaSakura"
	-- Lobbymuziek uit: tijdens het aftellen is het stil, de gevechtsmuziek valt in op START.
	Audio.stopMusic(0.6)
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
	table.clear(lastPhrase)
end

function BattleAudio.apply(snapshot: BattleTypes.Snapshot)
	local firstSnapshot = phase == ""
	updateFlow(snapshot)
	if firstSnapshot then
		-- Eerste momentopname: alleen onthouden wat er al staat, geen geluid.
		for _, unit in snapshot.units do
			units[unit.id] = newInfo(unit)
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
