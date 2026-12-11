--!strict
-- Laadt de echte 3D-modellen (geüpload naar Roblox, zie GameConfig.ImportedModels.AssetIds) bij het starten
-- van de server en zet ze in ReplicatedStorage > ArtModels, zodat de client ze kan gebruiken.
-- Zo hoef je in Studio niets met de hand te importeren.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local ArtLoader = {}

local function folder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("ArtModels")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "ArtModels"
	created.Parent = ReplicatedStorage
	return created
end

local function loadOne(target: Folder, name: string, assetId: number)
	if target:FindFirstChild(name) then
		return -- Staat er al (bijvoorbeeld met de hand geïmporteerd).
	end
	local ok, result = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if not ok then
		warn(`[Brainrot Royale] 3D-model {name} ({assetId}) laden mislukt: {result}`)
		return
	end
	local container = result :: Model
	-- LoadAsset geeft een Model terug met het geüploade model erin.
	local children = container:GetChildren()
	local model: Instance = if #children == 1 then children[1] else container
	model.Name = name
	model.Parent = target
	if model ~= container then
		container:Destroy()
	end
end

function ArtLoader.start()
	local settings = GameConfig.ImportedModels
	if not settings.Enabled then
		return
	end
	local target = folder()
	for name, assetId in settings.AssetIds do
		task.spawn(loadOne, target, name, assetId)
	end
end

return ArtLoader
