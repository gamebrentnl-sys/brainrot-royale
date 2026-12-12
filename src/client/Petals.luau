--!strict
-- Dwarrelende sakura-blaadjes over een vlak (homescherm, winstscherm, kist openen).
-- Het blaadje komt uit de anime-atlas (Hud.AnimeAtlas); is die nog niet geüpload, dan gebeurt er niets.
-- Gebruik: local stop = Petals.start(frame, { Count = 14, ZIndex = 1 })  ->  stop() haalt ze weer weg.

local RunService = game:GetService("RunService")

local Hud = require(script.Parent.Hud)

local Petals = {}

export type Options = {
	Count: number?,
	ZIndex: number?,
	Size: number?, -- grootte als fractie van de breedte van het vlak
	Speed: number?, -- valsnelheid in "vlakhoogtes per seconde"
	Transparency: number?,
}

type Petal = { Image: ImageLabel, X: number, Y: number, Phase: number, Sway: number, Fall: number, Spin: number }

function Petals.start(parent: GuiObject, options: Options?): () -> ()
	local o: Options = options or {}
	if not Hud.hasAnime() then
		return function() end
	end
	local count = o.Count or 12
	local size = o.Size or 0.035
	local speed = o.Speed or 0.07
	local rng = Random.new()
	local holder = Instance.new("Frame")
	holder.Name = "Petals"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ClipsDescendants = true
	holder.ZIndex = o.ZIndex or 1
	holder.Parent = parent

	local list: { Petal } = {}
	for i = 1, count do
		local image = Instance.new("ImageLabel")
		image.Name = "Petal"
		image.BackgroundTransparency = 1
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		local k = rng:NextNumber(0.7, 1.3)
		image.Size = UDim2.fromScale(size * k, size * k * 1.2)
		image.SizeConstraint = Enum.SizeConstraint.RelativeXX
		image.ImageTransparency = o.Transparency or rng:NextNumber(0.05, 0.35)
		image.ZIndex = holder.ZIndex
		Hud.apply(image, "petal")
		image.Parent = holder
		list[i] = {
			Image = image,
			X = rng:NextNumber(0, 1),
			Y = rng:NextNumber(-0.1, 1),
			Phase = rng:NextNumber(0, math.pi * 2),
			Sway = rng:NextNumber(0.015, 0.04),
			Fall = speed * rng:NextNumber(0.6, 1.4),
			Spin = rng:NextNumber(-90, 90),
		}
	end

	local t = 0
	local connection = RunService.RenderStepped:Connect(function(dt)
		if not holder.Parent or not holder.Visible then
			return
		end
		t += dt
		for _, p in list do
			p.Y += p.Fall * dt
			p.X += 0.012 * dt -- zacht windje naar rechts
			if p.Y > 1.08 then
				p.Y = -0.06
				p.X = rng:NextNumber(-0.05, 0.95)
			end
			local x = p.X + math.sin(t * 1.3 + p.Phase) * p.Sway
			p.Image.Position = UDim2.fromScale(x % 1.05, p.Y)
			p.Image.Rotation = math.sin(t * 0.9 + p.Phase) * 50 + p.Spin
		end
	end)

	return function()
		connection:Disconnect()
		holder:Destroy()
	end
end

return Petals
