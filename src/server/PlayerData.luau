--!strict
-- Slaat de voortgang van spelers veilig op met ProfileStore (Packages/ProfileStore).
-- ProfileStore zorgt voor "session locking": een profiel is maar op één server tegelijk open,
-- zodat je nooit kaarten of goud kwijtraakt of dubbel krijgt als je snel van server wisselt.
--
-- In Studio zonder "Enable Studio Access to API Services" gebruikt ProfileStore een nep-opslag:
-- alles werkt, maar na Stop ben je je voortgang kwijt. Zet die optie aan (Game Settings > Security)
-- om in Studio echt op te slaan.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Progression = require(ReplicatedStorage.Shared.Progression)
local ProfileStore = require(script.Parent.Packages.ProfileStore) :: any

type ProfileData = Progression.ProfileData

local PlayerData = {}

-- Verander de naam alleen als je iedereen opnieuw wilt laten beginnen.
local STORE_NAME = "PlayerData_v1"

local store = ProfileStore.New(STORE_NAME, Progression.template(GameConfig.StarterDeck))
local profiles: { [Player]: any } = {}
local loadedEvent = Instance.new("BindableEvent")

-- Wordt afgevuurd als het profiel van een speler klaar is: (player).
PlayerData.Loaded = loadedEvent.Event

local remote: RemoteEvent? = nil

function PlayerData.init(profileRemote: RemoteEvent)
	remote = profileRemote
end

function PlayerData.get(player: Player): ProfileData?
	local profile = profiles[player]
	return if profile then profile.Data :: ProfileData else nil
end

-- Stuurt het profiel naar de speler (na elke wijziging aanroepen).
function PlayerData.push(player: Player)
	local data = PlayerData.get(player)
	local r = remote
	if data and r then
		r:FireClient(player, data, os.time())
	end
end

function PlayerData.load(player: Player, onLoaded: (Player, ProfileData) -> ())
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		-- Lukt alleen niet als Roblox-opslag even plat ligt, of als de speler al weg is.
		if player.Parent == Players then
			player:Kick("Je voortgang kon niet geladen worden. Probeer het zo opnieuw.")
		end
		return
	end
	profile:AddUserId(player.UserId) -- nodig voor privacyregels (GDPR)
	profile:Reconcile() -- vult nieuwe velden aan uit het sjabloon
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Je voortgang is op een andere server geopend. Start het spel opnieuw.")
		end
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	onLoaded(player, profile.Data :: ProfileData)
	loadedEvent:Fire(player)
end

-- Leest het profiel van iemand die niet op deze server is (alleen lezen, niets opslaan). Yields.
function PlayerData.view(userId: number): ProfileData?
	local ok, profile = pcall(function()
		return store:GetAsync(`Player_{userId}`)
	end)
	if ok and profile then
		return profile.Data :: ProfileData
	end
	return nil
end

-- Slaat het profiel nu op en wacht (maximaal ~20 s) tot de opgeslagen versie `check` doorstaat.
-- Voor Robux-aankopen: pas als de aankoop echt is opgeslagen zeggen we Roblox dat hij gelukt is. Yields.
function PlayerData.saveAndWait(player: Player, check: (saved: any) -> boolean): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	if profile.LastSavedData and check(profile.LastSavedData) then
		return true
	end
	local done = false
	local connection = profile.OnAfterSave:Connect(function(saved)
		if check(saved) then
			done = true
		end
	end)
	profile:Save()
	local deadline = os.clock() + 20
	while not done and os.clock() < deadline and profile:IsActive() do
		task.wait(0.2)
	end
	connection:Disconnect()
	return done
end

-- Bij vertrekken: sla op en geef het profiel vrij.
function PlayerData.release(player: Player)
	local profile = profiles[player]
	if profile then
		profiles[player] = nil
		profile:EndSession()
	end
end

return PlayerData
