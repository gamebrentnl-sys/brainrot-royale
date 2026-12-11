--!strict
-- Kleine bouwstenen voor de UI in de stijl van Brainrot Royale:
-- dikke donkere randen, ronde hoeken, kleurverlopen en stuiterende animaties.
-- Zo ziet elk scherm er hetzelfde uit en hoeven we stijlregels maar op één plek aan te passen.

local TweenService = game:GetService("TweenService")

local UIKit = {}

UIKit.Fonts = {
	Title = Enum.Font.LuckiestGuy, -- grote koppen en getallen
	Body = Enum.Font.FredokaOne, -- namen en kleine tekst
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
	s.Thickness = strokeThickness or 2.5
	s.Color = UIKit.Colors.Ink
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = l
	l.Parent = parent
	return l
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
	UIKit.corner(base, UDim.new(0.3, 0))
	UIKit.stroke(base, 3)

	local face = UIKit.frame(button, "Face", UDim2.new(1, 0, 1, 0), UDim2.fromOffset(0, 0), color)
	UIKit.corner(face, UDim.new(0.3, 0))
	UIKit.stroke(face, 3)
	UIKit.gradient(face, color:Lerp(Color3.new(1, 1, 1), 0.25), color)
	UIKit.shine(face, 0.4, 0.7)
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

return UIKit
