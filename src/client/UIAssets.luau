--!strict
-- Getekende UI-plaatjes (sprite-sheet). Alle onderdelen zitten in één plaatje: assets/ui/ui_atlas.png
-- (gemaakt door tools/make_ui_atlas.py). Zolang Atlas leeg is, tekent UIKit alles met code zoals eerst.
--
-- Zo zet je de plaatjes aan:
-- 1. Upload assets/ui/ui_atlas.png in Studio (Asset Manager > Bulk Import).
-- 2. Kopieer het ID en zet het hieronder, bijvoorbeeld: UIAssets.Atlas = "rbxassetid://1234567890"

local ContentProvider = game:GetService("ContentProvider")

local UIAssets = {}

UIAssets.Atlas = "rbxassetid://100330540239674"

-- Tweede plaatje (assets/ui/ui_atlas2.png, gemaakt door tools/make_ui_atlas2.py): schildjes, Aura-druppel,
-- kaartlijsten per zeldzaamheid en de donkere HUD-vlakjes. Leeg = die onderdelen worden met code getekend.
UIAssets.Atlas2 = "rbxassetid://78769949336277"

export type Piece = {
	Rect: { number }, -- x, y, breedte, hoogte in het plaatje (zelfde als RECTS in tools/make_ui_atlas.py)
	Slice: Rect?, -- 9-slice: deel dat mag uitrekken (de hoeken blijven scherp)
	Sheet: number?, -- 2 = ui_atlas2.png, anders ui_atlas.png
}

UIAssets.Pieces = {
	plate = { Rect = { 0, 0, 96, 96 }, Slice = Rect.new(24, 24, 72, 72) },
	barBack = { Rect = { 100, 0, 64, 32 }, Slice = Rect.new(12, 12, 52, 20) },
	barFill = { Rect = { 100, 36, 64, 32 }, Slice = Rect.new(12, 12, 52, 20) },
	tower = { Rect = { 168, 0, 64, 64 } },
	gem = { Rect = { 236, 0, 96, 96 } },
	crownOn = { Rect = { 336, 0, 96, 80 } },
	crownOff = { Rect = { 436, 0, 72, 60 } },
	button = { Rect = { 0, 100, 192, 96 }, Slice = Rect.new(30, 30, 162, 60) },
	cardFrame = { Rect = { 196, 100, 160, 200 }, Slice = Rect.new(24, 24, 136, 176) },
	badge = { Rect = { 360, 100, 64, 64 }, Slice = Rect.new(18, 18, 46, 46) },
	-- Tweede plaatje (zelfde als RECTS in tools/make_ui_atlas2.py).
	shield = { Rect = { 0, 0, 56, 64 }, Sheet = 2 },
	drop = { Rect = { 60, 0, 64, 80 }, Sheet = 2 },
	orb = { Rect = { 128, 0, 64, 64 }, Sheet = 2 },
	hud = { Rect = { 196, 0, 48, 48 }, Slice = Rect.new(12, 12, 36, 36), Sheet = 2 },
	frameCommon = { Rect = { 0, 84, 120, 144 }, Slice = Rect.new(16, 16, 104, 128), Sheet = 2 },
	frameRare = { Rect = { 124, 84, 120, 144 }, Slice = Rect.new(16, 16, 104, 128), Sheet = 2 },
	frameEpic = { Rect = { 248, 84, 120, 144 }, Slice = Rect.new(16, 16, 104, 128), Sheet = 2 },
	frameLegendary = { Rect = { 372, 84, 120, 144 }, Slice = Rect.new(16, 16, 104, 128), Sheet = 2 },
} :: { [string]: Piece }

-- Laadt het plaatje vooraf. Lukt dat niet (verkeerd ID, of een Decal-ID in plaats van het Image-ID),
-- dan schakelen we terug naar de UI uit code en zetten we een melding in de Output.
local function loads(id: string): boolean
	local ok = false
	pcall(function()
		ContentProvider:PreloadAsync({ id }, function(_, status)
			ok = status == Enum.AssetFetchStatus.Success
		end)
	end)
	if not ok then
		warn(
			"[UIAssets] Kon "
				.. id
				.. " niet laden. Is dit het Image-ID (niet het Decal-ID)? De UI valt terug op vlakken uit code."
		)
	end
	return ok
end

function UIAssets.preload()
	if UIAssets.Atlas ~= "" and not loads(UIAssets.Atlas) then
		UIAssets.Atlas = ""
	end
	if UIAssets.Atlas2 ~= "" and not loads(UIAssets.Atlas2) then
		UIAssets.Atlas2 = ""
	end
end

function UIAssets.enabled(): boolean
	return UIAssets.Atlas ~= ""
end

-- Is dit onderdeel beschikbaar (staat zijn plaatje aan)?
function UIAssets.has(name: string): boolean
	local piece = UIAssets.Pieces[name]
	if not piece then
		return false
	end
	return (if piece.Sheet == 2 then UIAssets.Atlas2 else UIAssets.Atlas) ~= ""
end

-- Zet een onderdeel uit het plaatje op een ImageLabel (of wisselt het, bijv. kroon aan/uit).
function UIAssets.apply(image: ImageLabel, name: string, sliceScale: number?)
	local piece = UIAssets.Pieces[name]
	if not piece then
		return
	end
	image.Image = if piece.Sheet == 2 then UIAssets.Atlas2 else UIAssets.Atlas
	image.ImageRectOffset = Vector2.new(piece.Rect[1], piece.Rect[2])
	image.ImageRectSize = Vector2.new(piece.Rect[3], piece.Rect[4])
	local slice = piece.Slice
	if slice then
		image.ScaleType = Enum.ScaleType.Slice
		image.SliceCenter = slice
		image.SliceScale = sliceScale or 1
	else
		image.ScaleType = Enum.ScaleType.Fit
	end
end

-- Nieuw ImageLabel dat zijn ouder helemaal vult.
function UIAssets.image(parent: Instance, name: string, color: Color3?, sliceScale: number?): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Skin"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ImageColor3 = color or Color3.new(1, 1, 1)
	UIAssets.apply(image, name, sliceScale)
	if parent:IsA("GuiObject") then
		image.ZIndex = parent.ZIndex
	end
	image.Parent = parent
	return image
end

return UIAssets
