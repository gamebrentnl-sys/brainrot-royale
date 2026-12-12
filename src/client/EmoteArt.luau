--!strict
-- Plaatjes van de emotes (anime-gezichtjes uit ui_atlas_emotes.png). Staat het plaatje nog niet in
-- Roblox (Hud.EmoteAtlas leeg), dan tonen we de emoji uit Emotes.luau als reserve, zodat alles werkt.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Emotes = require(ReplicatedStorage.Shared.Emotes)
local EmoteAtlas = require(script.Parent.EmoteAtlas)
local Hud = require(script.Parent.Hud)

local EmoteArt = {}

-- Staat het emote-plaatje in Roblox?
function EmoteArt.has(): boolean
	return Hud.EmoteAtlas ~= ""
end

-- Zet een onderdeel van het emote-plaatje op een ImageLabel (zonder 9-slice; voor iconen en gezichtjes).
function EmoteArt.applyIcon(image: ImageLabel, piece: string)
	local p = EmoteAtlas.Pieces[piece]
	if not p then
		return
	end
	image.Image = Hud.EmoteAtlas
	image.ImageRectOffset = Vector2.new(p.Rect[1], p.Rect[2])
	image.ImageRectSize = Vector2.new(p.Rect[3], p.Rect[4])
	image.ScaleType = Enum.ScaleType.Fit
end

-- Een gezichtje dat zijn ouder vult. Geeft het ImageLabel of (reserve) het TextLabel terug.
function EmoteArt.face(parent: Instance, emoteId: string): GuiObject
	local emote = Emotes.get(emoteId)
	if EmoteArt.has() then
		local image = Instance.new("ImageLabel")
		image.Name = "Face"
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.ZIndex = (if parent:IsA("GuiObject") then parent.ZIndex else 1) + 1
		EmoteArt.applyIcon(image, `emote_{emoteId}`)
		image.Parent = parent
		return image
	end
	local label = Instance.new("TextLabel")
	label.Name = "Face"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.86, 0.86)
	label.Position = UDim2.fromScale(0.07, 0.07)
	label.Text = if emote then emote.Emoji else "?"
	label.TextScaled = true
	label.Font = Enum.Font.SourceSans
	label.ZIndex = (if parent:IsA("GuiObject") then parent.ZIndex else 1) + 1
	label.Parent = parent
	return label
end

-- Wisselt het gezichtje van een eerder gemaakt `face`.
function EmoteArt.setFace(face: GuiObject, emoteId: string)
	if face:IsA("ImageLabel") then
		EmoteArt.applyIcon(face, `emote_{emoteId}`)
	elseif face:IsA("TextLabel") then
		local emote = Emotes.get(emoteId)
		face.Text = if emote then emote.Emoji else "?"
	end
end

return EmoteArt
