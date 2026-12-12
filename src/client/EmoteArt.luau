--!strict
-- Plaatjes van de emotes (anime-gezichtjes uit ui_atlas_emotes.png). Heeft een emote (nog) geen plaatje
-- (Hud.EmoteAtlas leeg, of een emote uit de Aura Pass zonder eigen tekening), dan tonen we zijn emoji.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Emotes = require(ReplicatedStorage.Shared.Emotes)
local EmoteAtlas = require(script.Parent.EmoteAtlas)
local Hud = require(script.Parent.Hud)

local EmoteArt = {}

-- Staat het emote-plaatje in Roblox?
function EmoteArt.has(): boolean
	return Hud.EmoteAtlas ~= ""
end

-- Zet een onderdeel van het emote-plaatje op een ImageLabel (zonder 9-slice). false = onderdeel bestaat niet.
function EmoteArt.applyIcon(image: ImageLabel, piece: string): boolean
	local p = EmoteAtlas.Pieces[piece]
	if not p then
		return false
	end
	image.Image = Hud.EmoteAtlas
	image.ImageRectOffset = Vector2.new(p.Rect[1], p.Rect[2])
	image.ImageRectSize = Vector2.new(p.Rect[3], p.Rect[4])
	image.ScaleType = Enum.ScaleType.Fit
	return true
end

-- Een gezichtje dat zijn ouder vult (een Frame met een plaatje en een emoji erin).
function EmoteArt.face(parent: Instance, emoteId: string): Frame
	local z = (if parent:IsA("GuiObject") then parent.ZIndex else 1) + 1
	local holder = Instance.new("Frame")
	holder.Name = "Face"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = z
	local image = Instance.new("ImageLabel")
	image.Name = "Image"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ZIndex = z
	image.Parent = holder
	local label = Instance.new("TextLabel")
	label.Name = "Emoji"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.86, 0.86)
	label.Position = UDim2.fromScale(0.07, 0.07)
	label.TextScaled = true
	label.Font = Enum.Font.SourceSans
	label.ZIndex = z
	label.Parent = holder
	holder.Parent = parent
	EmoteArt.setFace(holder, emoteId)
	return holder
end

-- Wisselt het gezichtje van een eerder gemaakt `face`.
function EmoteArt.setFace(face: GuiObject, emoteId: string)
	local image = face:FindFirstChild("Image") :: ImageLabel?
	local label = face:FindFirstChild("Emoji") :: TextLabel?
	local drawn = image ~= nil and EmoteArt.has() and EmoteArt.applyIcon(image, `emote_{emoteId}`)
	if image then
		image.Visible = drawn
	end
	if label then
		local emote = Emotes.get(emoteId)
		label.Text = if emote then emote.Emoji else "?"
		label.Visible = not drawn
	end
end

-- Half doorzichtig maken (0 = normaal), bijv. voor emotes die je nog niet hebt.
function EmoteArt.setDim(face: GuiObject, transparency: number)
	local image = face:FindFirstChild("Image") :: ImageLabel?
	local label = face:FindFirstChild("Emoji") :: TextLabel?
	if image then
		image.ImageTransparency = transparency
	end
	if label then
		label.TextTransparency = transparency
	end
end

return EmoteArt
