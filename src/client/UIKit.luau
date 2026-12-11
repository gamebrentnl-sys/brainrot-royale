--!strict
-- Kleine bouwstenen voor de UI in de stijl van Brainrot Royale:
-- dikke donkere randen, ronde hoeken, kleurverlopen en stuiterende animaties.
-- Zo ziet elk scherm er hetzelfde uit en hoeven we stijlregels maar op één plek aan te passen.

local TweenService = game:GetService("TweenService")

local UIAssets = require(script.Parent.UIAssets)

local UIKit = {}

-- Eén vet display-font voor alles (zoals in het genre): koppen, getallen én kleine labels.
UIKit.Fonts = {
	Title = Enum.Font.LuckiestGuy,
	Body = Enum.Font.LuckiestGuy,
}

-- Vaste maten, zodat alle vlakken dezelfde hoeken en randen hebben.
UIKit.Style = {
	Radius = 6, -- hoeken van panelen en kaarten (geen "pillen")
	Stroke = 2, -- donkere buitenrand
}

UIKit.Colors = {
	Ink = Color3.fromRGB(28, 18, 44), -- randen en schaduwen
	Panel = Color3.fromRGB(62, 42, 112),
	PanelDark = Color3.fromRGB(30, 20, 58),
	Aura = Color3.fromRGB(176, 72, 255),
	AuraLight = Color3.fromRGB(245, 150, 255),
	Gold = Color3.fromRGB(255, 210, 60),
	GoldDark = Color3.fromRGB(235, 140, 30),
	Green = Color3.fromRGB(95, 215, 90),
	GreenDark = Color3.fromRGB(40, 140, 55),
	White = Color3.new(1, 1, 1),
}

function UIKit.frame(parent: Instance, name: string, size: UDim2, position: UDim2, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = position
	f.BorderSizePixel = 0
	if color then
		f.BackgroundColor3 = color
	else
		f.BackgroundTransparency = 1
	end
	f.Parent = parent
	return f
end

function UIKit.corner(parent: Instance, radius: UDim | number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = if typeof(radius) == "UDim" then radius else UDim.new(0, radius :: number)
	c.Parent = parent
	return c
end

function UIKit.round(parent: Instance): UICorner
	return UIKit.corner(parent, UDim.new(0.5, 0))
end

-- Dikke rand om een vlak.
function UIKit.stroke(parent: Instance, thickness: number, color: Color3?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or UIKit.Colors.Ink
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end

-- Verloop van boven (`top`) naar beneden (`bottom`), of opzij met rotation = 0.
function UIKit.gradient(parent: Instance, top: Color3, bottom: Color3, rotation: number?): UIGradient
	-- Een element kan maar één verloop hebben: haal de standaard-glans van tekst weg.
	local sheen = parent:FindFirstChild("TextSheen")
	if sheen then
		sheen:Destroy()
	end
	local g = Instance.new("UIGradient")
	g.Rotation = rotation or 90
	g.Color = ColorSequence.new(top, bottom)
	g.Parent = parent
	return g
end

function UIKit.aspect(parent: Instance, ratio: number): UIAspectRatioConstraint
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = ratio
	a.Parent = parent
	return a
end

-- Tekst met een dikke cartoon-rand.
function UIKit.text(
	parent: Instance,
	text: string,
	size: UDim2,
	position: UDim2,
	font: Enum.Font?,
	strokeThickness: number?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or UIKit.Fonts.Title
	l.TextScaled = true
	l.TextColor3 = UIKit.Colors.White
	l.Text = text
	l.Size = size
	l.Position = position
	local s = Instance.new("UIStroke")
	s.Thickness = strokeThickness or 2
	s.Color = UIKit.Colors.Ink
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = l
	-- Tekst is bovenin wit en onderin iets koeler: geeft letters wat volume.
	local sheen = Instance.new("UIGradient")
	sheen.Name = "TextSheen"
	sheen.Rotation = 90
	sheen.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(214, 212, 236))
	sheen.Parent = l
	l.Parent = parent
	return l
end

-- Afgeschuinde rand: een dun licht lijntje bovenin en een donkere strook onderin, binnen het vlak.
-- Zo lijkt elk vlak een beetje dik, zonder grote glimmers.
function UIKit.bevel(parent: GuiObject, strength: number?)
	local k = strength or 1
	local top = UIKit.frame(parent, "BevelTop", UDim2.new(1, -6, 0, 2), UDim2.fromOffset(3, 2), Color3.new(1, 1, 1))
	top.BackgroundTransparency = 1 - 0.45 * k
	top.ZIndex = parent.ZIndex + 1
	UIKit.round(top)
	local bottom =
		UIKit.frame(parent, "BevelBottom", UDim2.new(1, -4, 0, 3), UDim2.new(0, 2, 1, -5), Color3.new(0, 0, 0))
	bottom.BackgroundTransparency = 1 - 0.3 * k
	bottom.ZIndex = parent.ZIndex + 1
	UIKit.round(bottom)
end

-- Vervangt de getekende stijl van een vlak door een plaatje uit de sprite-sheet (als die er is).
-- Haalt rand, verloop en bevel weg en legt het plaatje onderop. Geeft nil terug zonder sprite-sheet.
function UIKit.skin(frame: GuiObject, piece: string, color: Color3?, sliceScale: number?): ImageLabel?
	if not UIAssets.enabled() then
		return nil
	end
	for _, child in frame:GetChildren() do
		if
			child:IsA("UIStroke")
			or child:IsA("UIGradient")
			or child.Name == "BevelTop"
			or child.Name == "BevelBottom"
			or child.Name == "Shine"
		then
			child:Destroy()
		end
	end
	frame.BackgroundTransparency = 1
	frame.Rotation = 0
	local image = UIAssets.image(frame, piece, color, sliceScale)
	image.ZIndex = 0
	return image
end

-- Plat paneel in de standaardstijl: kleine hoeken, donkere rand, zacht verloop en bevel.
function UIKit.plate(
	parent: Instance,
	name: string,
	size: UDim2,
	position: UDim2,
	color: Color3,
	transparency: number?
): Frame
	local f = UIKit.frame(parent, name, size, position, Color3.new(1, 1, 1))
	f.BackgroundTransparency = transparency or 0
	UIKit.corner(f, UIKit.Style.Radius)
	UIKit.stroke(f, UIKit.Style.Stroke, nil, if transparency then transparency * 0.5 else 0)
	UIKit.gradient(f, color:Lerp(Color3.new(1, 1, 1), 0.14), color:Lerp(Color3.new(0, 0, 0), 0.14))
	UIKit.bevel(f, if transparency then 0.6 else 1)
	local image = UIKit.skin(f, "plate", color:Lerp(Color3.new(1, 1, 1), 0.1), 0.45)
	if image then
		image.ImageTransparency = transparency or 0
	end
	return f
end

-- Getekend torentje (blok met drie kanteeltjes), wit met donkere rand.
function UIKit.towerIcon(parent: Instance, size: UDim2, position: UDim2): Frame
	local icon = UIKit.frame(parent, "TowerIcon", size, position)
	UIKit.aspect(icon, 1)
	if UIAssets.enabled() then
		UIAssets.image(icon, "tower")
		return icon
	end
	local function block(s: UDim2, p: UDim2)
		local b = UIKit.frame(icon, "Block", s, p, Color3.new(1, 1, 1))
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.ZIndex = icon.ZIndex
		UIKit.corner(b, UDim.new(0.2, 0))
		UIKit.stroke(b, 1.5)
	end
	for _, x in { 0.27, 0.5, 0.73 } do
		block(UDim2.fromScale(0.2, 0.24), UDim2.fromScale(x, 0.3))
	end
	block(UDim2.fromScale(0.66, 0.52), UDim2.fromScale(0.5, 0.66))
	return icon
end

-- Glanslaagje bovenop een vlak (lichtreflectie in de bovenste helft).
function UIKit.shine(parent: GuiObject, height: number?, transparency: number?): Frame
	local f =
		UIKit.frame(parent, "Shine", UDim2.new(1, -8, height or 0.42, 0), UDim2.new(0, 4, 0, 3), Color3.new(1, 1, 1))
	f.BackgroundTransparency = transparency or 0.75
	f.ZIndex = parent.ZIndex + 1
	UIKit.round(f)
	return f
end

-- Geeft de UIScale van een element (maakt hem aan als hij nog niet bestaat).
function UIKit.scale(parent: GuiObject): UIScale
	local existing = parent:FindFirstChildOfClass("UIScale")
	if existing then
		return existing
	end
	local s = Instance.new("UIScale")
	s.Parent = parent
	return s
end

-- Stuiter-animatie: begint op `from` en veert terug naar 1.
function UIKit.pop(element: GuiObject, from: number?, time: number?)
	local s = UIKit.scale(element)
	s.Scale = from or 1.25
	TweenService:Create(s, TweenInfo.new(time or 0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

function UIKit.tween(
	instance: Instance,
	time: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
)
	local tween = TweenService:Create(
		instance,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		goal
	)
	tween:Play()
	return tween
end

-- Dikke 3D-knop: een donkere "onderkant" met een gekleurde bovenkant die indrukt als je klikt.
function UIKit.button(parent: Instance, text: string, color: Color3, darkColor: Color3): (TextButton, Frame)
	local button = Instance.new("TextButton")
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Parent = parent

	local base = UIKit.frame(button, "Base", UDim2.new(1, 0, 1, 0), UDim2.fromOffset(0, 6), darkColor)
	UIKit.corner(base, UIKit.Style.Radius + 4)
	UIKit.stroke(base, UIKit.Style.Stroke + 0.5)

	local face = UIKit.frame(button, "Face", UDim2.new(1, 0, 1, 0), UDim2.fromOffset(0, 0), color)
	UIKit.corner(face, UIKit.Style.Radius + 4)
	UIKit.stroke(face, UIKit.Style.Stroke + 0.5)
	UIKit.gradient(face, color:Lerp(Color3.new(1, 1, 1), 0.25), color)
	UIKit.bevel(face)
	if UIKit.skin(face, "button", color, 0.5) then
		base.BackgroundTransparency = 1
		for _, child in base:GetChildren() do
			child:Destroy()
		end
	end
	local label = UIKit.text(face, text, UDim2.fromScale(0.86, 0.62), UDim2.fromScale(0.07, 0.17), UIKit.Fonts.Title, 3)
	label.ZIndex = face.ZIndex + 2

	button.MouseButton1Down:Connect(function()
		UIKit.tween(face, 0.06, { Position = UDim2.fromOffset(0, 4) })
	end)
	local function release()
		UIKit.tween(face, 0.12, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	return button, face
end

-- Getekende kroon (geen emoji): gouden band met drie punten en edelsteentjes.
-- Gebruik UIKit.setCrown om hem aan (goud) of uit (donker) te zetten.
function UIKit.crown(parent: Instance, size: UDim2, position: UDim2): Frame
	local icon = UIKit.frame(parent, "Crown", size, position)
	UIKit.aspect(icon, 1)
	if UIAssets.enabled() then
		UIAssets.image(icon, "crownOff")
		return icon
	end
	local function piece(name: string, s: UDim2, p: UDim2, rotation: number, round: boolean): Frame
		local f = UIKit.frame(icon, name, s, p, UIKit.Colors.Gold)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Rotation = rotation
		if round then
			UIKit.round(f)
		else
			UIKit.corner(f, UDim.new(0.2, 0))
		end
		UIKit.stroke(f, 1.5)
		return f
	end
	piece("Point", UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.24, 0.5), 45, false)
	piece("Point", UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.76, 0.5), 45, false)
	piece("Point", UDim2.fromScale(0.3, 0.3), UDim2.fromScale(0.5, 0.43), 45, false)
	local band = piece("Band", UDim2.fromScale(0.78, 0.28), UDim2.fromScale(0.5, 0.7), 0, false)
	band.ZIndex = 2
	for _, x in { 0.3, 0.5, 0.7 } do
		local gem = piece("Gem", UDim2.fromScale(0.12, 0.12), UDim2.fromScale(x, 0.7), 0, true)
		gem.ZIndex = 3
	end
	UIKit.setCrown(icon, false)
	return icon
end

function UIKit.setCrown(icon: Frame, earned: boolean)
	local skin = icon:FindFirstChild("Skin")
	if skin and skin:IsA("ImageLabel") then
		UIAssets.apply(skin, if earned then "crownOn" else "crownOff")
		return
	end
	for _, child in icon:GetChildren() do
		if child:IsA("Frame") then
			if child.Name == "Gem" then
				child.BackgroundColor3 = if earned then Color3.fromRGB(255, 80, 110) else Color3.fromRGB(70, 66, 92)
			else
				child.BackgroundColor3 = if earned then UIKit.Colors.Gold else Color3.fromRGB(52, 48, 72)
			end
		end
	end
end

return UIKit
