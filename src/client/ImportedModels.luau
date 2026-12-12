--!strict
-- Echte 3D-modellen (gemaakt met een AI-3D-tool en opgeschoond in Blender) in plaats van poppetjes uit blokjes.
--
-- Hoe het werkt:
--  * In Studio staat in ReplicatedStorage een map "ArtModels" (niet in Git, net als andere modellen).
--  * Daarin staat per model een Model of MeshPart met een vaste naam, bijvoorbeeld "SideTower" of
--    "PolpoPizzaiolo" (de kaart-Id uit Cards.luau).
--  * Staat de schakelaar GameConfig.ImportedModels.Enabled aan en bestaat het model, dan gebruikt de game
--    het echte model. Anders blijft alles zoals het was (blokjes-versie).
--
-- Afspraken voor elk model (de export uit Blender doet dit al):
--  * de voorkant kijkt naar -Z,
--  * de onderkant staat op de grond; de grootte maakt niet uit, we schalen hier.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local ImportedModels = {}

local FOLDER_NAME = "ArtModels"
local warned: { [string]: boolean } = {}

local function enabled(): boolean
	return GameConfig.ImportedModels.Enabled == true
end

local function source(name: string): Instance?
	if not enabled() then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		return nil
	end
	-- Ook een model dieper in de map telt mee, en hoofdletters maken niet uit
	-- (de 3D Importer stopt een model soms in een extra Model met de bestandsnaam).
	local wanted = string.lower(name)
	for _, descendant in folder:GetDescendants() do
		if string.lower(descendant.Name) == wanted and (descendant:IsA("Model") or descendant:IsA("BasePart")) then
			return descendant
		end
	end
	if name == "SideTower" and not warned[name] then
		warned[name] = true
		local names = {}
		for _, child in folder:GetChildren() do
			table.insert(names, `{child.Name} ({child.ClassName})`)
		end
		warn(
			`[Aura Royale] Geen 3D-model "{name}" in ReplicatedStorage.ArtModels. Wel gevonden: {table.concat(
				names,
				", "
			)}`
		)
	end
	return nil
end

-- Is er een echt 3D-model met deze naam?
function ImportedModels.has(name: string): boolean
	return source(name) ~= nil
end

local function prepare(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- Maakt een kopie van het model, op de grond, met de voorkant naar -Z, geschaald zodat het `height` studs
-- hoog is (of `width` studs breed als je dat meegeeft in plaats van een hoogte).
-- Geeft een Model terug met een onzichtbaar "Root"-onderdeel op de grond als PrimaryPart, net als
-- CharacterModels.build. Geeft nil terug als het model er niet is.
function ImportedModels.build(name: string, height: number?, width: number?): Model?
	local original = source(name)
	if not original then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = name
	local copy = original:Clone()
	copy.Parent = model
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			prepare(descendant)
		elseif descendant:IsA("Script") or descendant:IsA("LocalScript") then
			descendant:Destroy()
		end
	end
	if copy:IsA("BasePart") then
		prepare(copy)
	end

	-- Schalen naar de gewenste maat.
	local boxCFrame, boxSize = model:GetBoundingBox()
	local scale = 1
	if width then
		scale = width / math.max(boxSize.X, boxSize.Z)
	elseif height then
		scale = height / boxSize.Y
	end
	local bottom = boxCFrame.Position - Vector3.new(0, boxSize.Y / 2, 0)
	model.WorldPivot = CFrame.new(bottom)
	model:ScaleTo(scale)
	-- Midden-onder van het model op (0, 0, 0) zetten, eventueel gedraaid als de voorkant verkeerd staat.
	local yawDegrees = GameConfig.ImportedModels.Yaw
	if not string.find(name, "Tower") then
		yawDegrees += GameConfig.ImportedModels.CharacterYaw
	end
	model:PivotTo(CFrame.Angles(0, math.rad(yawDegrees), 0))

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.2
	root.Transparency = 1
	root.CastShadow = false
	prepare(root)
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	return model
end

-- Kleurt alle delen met de naam "TeamColor" (sjaal, sjerp, koptelefoon...) in de teamkleur.
-- Een texture op een MeshPart verbergt Color, dus die halen we eerst weg.
-- Heeft het deel een SurfaceAppearance (PBR-plaatjes, zoals de gesculpte helden uit tools/hero3d), dan
-- houden we het plaatje (met schaduw en plooien) en kleuren we het via SurfaceAppearance.Color.
function ImportedModels.tint(model: Instance, color: Color3)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name == "TeamColor" then
			local appearance = descendant:FindFirstChildOfClass("SurfaceAppearance")
			if appearance then
				appearance.Color = color
			else
				if descendant:IsA("MeshPart") then
					descendant.TextureID = ""
				end
				descendant.Color = color
			end
		end
	end
end

return ImportedModels
