--!strict
-- Namen van de RemoteEvents tussen server en client, op één plek.
-- De server maakt ze aan in ReplicatedStorage > BattleRemotes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

Net.FolderName = "BattleRemotes"

local names: { [string]: string } = {
	-- client -> server: "start (opnieuw) een gevecht voor mij"
	RequestBattle = "RequestBattle",
	-- client -> server: (handIndex, x, y)
	PlayCard = "PlayCard",
	-- server -> client: momentopname van het gevecht (10x per seconde)
	BattleState = "BattleState",
	-- server -> client: begin en einde van een gevecht
	BattleEvent = "BattleEvent",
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
