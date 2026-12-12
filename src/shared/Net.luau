--!strict
-- Namen van de RemoteEvents tussen server en client, op één plek.
-- De server maakt ze aan in ReplicatedStorage > BattleRemotes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

Net.FolderName = "BattleRemotes"

local names: { [string]: string } = {
	-- client -> server: "zoek een tegenstander voor mij" (of start een gevecht tegen de bot)
	RequestBattle = "RequestBattle",
	-- server -> client: (MatchStatus) hoe het zoeken naar een tegenstander gaat
	MatchStatus = "MatchStatus",
	-- server -> client: (FriendStatus) hoe het vriendengevecht gaat (code, wachten, verlopen, fout)
	FriendStatus = "FriendStatus",
	-- client -> server: (handIndex, x, y)
	PlayCard = "PlayCard",
	-- server -> client: momentopname van het gevecht (10x per seconde)
	BattleState = "BattleState",
	-- server -> client: begin en einde van een gevecht
	BattleEvent = "BattleEvent",
	-- client -> server: (plek 1 tot 8 in je emote-deck)
	-- server -> client: (wie, emoteId) met wie = "me" (jij) of "opponent" (je tegenstander)
	Emote = "Emote",

	-- client -> server: speluitleg ("start", opnieuw?) / ("next", stapnummer) / ("skip")
	TutorialAction = "TutorialAction",

	-- Lobby
	-- client -> server: (actie, argument1, argument2), bijv. ("Upgrade", "Sokkolino")
	LobbyAction = "LobbyAction",
	-- server -> client: (profiel, servertijd) na elke wijziging
	ProfileData = "ProfileData",
	-- server -> client: (beloning) als er een kist opengaat
	ChestOpened = "ChestOpened",
	-- server -> client: (RewardResult) dagelijkse beloning of speeltijd-cadeau gepakt
	RewardClaimed = "RewardClaimed",
	-- server -> client: (PassClaim) beloning uit de seizoenspas gepakt
	PassClaimed = "PassClaimed",
	-- server -> client: (tekst) korte melding, bijv. "Te weinig goud"
	Notice = "Notice",
	-- server -> client: ({ { Name, Trophies, UserId } }) de ranglijst
	LeaderboardData = "LeaderboardData",
	-- server -> client: (Shop.ShopInfo) winkelinstellingen voor deze speler (NL/BE-regels, VIP, prijzen)
	ShopInfo = "ShopInfo",
	-- server -> client: (Shop.ShopResult) iets gekocht of een pas-beloning gepakt
	ShopResult = "ShopResult",
	-- server -> client: (PublicProfile of nil) profiel van een andere speler (na "ViewProfile")
	PublicProfile = "PublicProfile",
}
Net.Names = names

-- Server: maakt alle remotes aan. Client: wacht tot ze er zijn.
function Net.setup(): { [string]: RemoteEvent }
	local remotes: { [string]: RemoteEvent } = {}
	if RunService:IsServer() then
		local folder = Instance.new("Folder")
		folder.Name = Net.FolderName
		for _, name in names do
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
			remotes[name] = remote
		end
		folder.Parent = ReplicatedStorage
	else
		local folder = ReplicatedStorage:WaitForChild(Net.FolderName)
		for _, name in names do
			remotes[name] = folder:WaitForChild(name) :: RemoteEvent
		end
	end
	return remotes
end

return Net
