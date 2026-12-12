--!strict
-- Laadscherm. Staat in Studio onder ReplicatedFirst > LoadingScreen (via Rojo).
-- Scripts in ReplicatedFirst draaien als allereerste, nog voordat de rest van het spel binnen is.
-- Daarom gebruikt dit script GEEN andere modules (die zijn er misschien nog niet).
--
-- Wat het doet:
--   1. Haalt het standaard Roblox-laadscherm weg.
--   2. Toont logo + anime-helden, een stralende achtergrond, wisselende tips en een laadbalk.
--   3. Verdwijnt zodra het spel geladen is EN de client klaar is (Main zet de attribuut "ClientReady"
--      op de speler), of na MAX_WAIT seconden.
--
-- Plaatje: upload assets/ui/loading_atlas.png in Studio (Asset Manager > Import) en zet het
-- Image-ID hieronder. Zolang het leeg is (of niet laadt) toont het scherm een getekend tekstlogo.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LOADING_ATLAS = "" -- bijv. "rbxassetid://1234567890"
local MAX_WAIT = 30 -- seconden; daarna gaat het laadscherm altijd weg
local MIN_SHOW = 2.5 -- seconden; zo lang zie je het minstens (anders flitst het)
local TIP_TIME = 4.5 -- seconden per tip

local INK = Color3.fromRGB(20, 17, 46)
local TITLE_TOP = "AURA"
local TITLE_BOTTOM = "ROYALE"

local TIPS = {
	"Zet een tank vooraan en schutters erachter: samen zijn ze veel sterker!",
	"In de laatste minuut laadt je Aura 2x zo snel. Spaar je sterkste combo daarvoor!",
	"Wacht tot je 10 Aura hebt voor een grote aanval, dan kan je tegenstander niet alles stoppen.",
	"Spreuken raken alles in een cirkel. Mik op groepjes kleine troepen!",
	"Gebouwen lokken troepen weg van je torens. Zet ze in het midden van je kant.",
	"Val je de koningstoren aan voordat een zijtoren valt? Dan wordt de koning wakker!",
	"Een toren kapot = 1 kroon. De koningstoren = meteen 3 kronen!",
	"Hover Courier is snel: perfect om een onverdedigde toren te verrassen.",
	"Scarf Ninjas zijn met z'n drieën. Pas op voor spreuken die groepjes raken!",
	"Kaarten upgraden maakt ze sterker. Open kisten voor nieuwe kaarten!",
	"Win gevechten voor trofeeën en ontgrendel nieuwe arena's met nieuwe kaarten.",
	"Verdedigen kost vaak minder Aura dan aanvallen. Tel wat je tegenstander uitgeeft!",
	"Je volgende kaart zie je linksonder. Plan je zet vooruit!",
	"Luchttroepen kunnen alleen geraakt worden door schutters, spreuken en torens.",
	"Speel elke dag om gratis beloningen op te halen!",
}

-- Wegzetten in het atlasplaatje (1024x1024): logo boven, heldengroep onder.
local LOGO_RECT = { Vector2.new(0, 0), Vector2.new(1024, 400) }
local HEROES_RECT = { Vector2.new(0, 400), Vector2.new(1024, 624) }

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

local startTime = os.clock()

-- ---------------------------------------------------------------- helpers
local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or INK
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end

local function gradient(parent: Instance, colors: { Color3 }, rotation: number)
	local keys = {}
	for i, c in colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(keys)
	g.Rotation = rotation
	g.Parent = parent
	return g
end

-- Dikke cartoon-tekst: vulling met verloop, inktrand, harde schaduw recht omlaag.
-- De tekst schaalt mee met het vak (TextScaled); de rand rekenen we elk frame bij (zie fitStrokes).
local scaledStrokes: { { stroke: UIStroke, label: TextLabel, ratio: number } } = {}

local function bigText(parent: Instance, text: string, font: Enum.Font, colors: { Color3 }, pos: UDim2, size: UDim2)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = pos
	holder.Size = size
	holder.Parent = parent

	local shadow = Instance.new("TextLabel")
	shadow.BackgroundTransparency = 1
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.Position = UDim2.fromScale(0, 0.09)
	shadow.Font = font
	shadow.Text = text
	shadow.TextScaled = true
	shadow.TextColor3 = INK
	shadow.Parent = holder
	table.insert(scaledStrokes, { stroke = stroke(shadow, 4), label = shadow, ratio = 0.13 })

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = font
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = holder
	gradient(label, colors, 90)
	table.insert(scaledStrokes, { stroke = stroke(label, 4), label = label, ratio = 0.13 })
	return holder, label
end

-- ---------------------------------------------------------------- opbouw
ReplicatedFirst:RemoveDefaultLoadingScreen()

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 10000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ScreenInsets = Enum.ScreenInsets.None

-- CanvasGroup zodat we aan het eind alles in een keer kunnen laten vervagen.
local root = Instance.new("CanvasGroup")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundColor3 = Color3.fromRGB(22, 15, 61)
root.BorderSizePixel = 0
root.Parent = gui

-- Achtergrond: diep paars naar roze/oranje gloed in het midden.
local glow = Instance.new("Frame")
glow.Size = UDim2.fromScale(1, 1)
glow.BorderSizePixel = 0
glow.BackgroundColor3 = Color3.new(1, 1, 1)
glow.Parent = root
local glowGrad = gradient(glow, {
	Color3.fromRGB(42, 26, 110),
	Color3.fromRGB(123, 43, 214),
	Color3.fromRGB(230, 60, 140),
	Color3.fromRGB(255, 122, 61),
	Color3.fromRGB(230, 60, 140),
	Color3.fromRGB(123, 43, 214),
	Color3.fromRGB(42, 26, 110),
}, 90)
glowGrad.Offset = Vector2.new(0, -0.05)

-- Stralen die langzaam ronddraaien.
local rayHolder = Instance.new("Frame")
rayHolder.BackgroundTransparency = 1
rayHolder.AnchorPoint = Vector2.new(0.5, 0.5)
rayHolder.Position = UDim2.fromScale(0.5, 0.42)
rayHolder.Size = UDim2.fromOffset(0, 0)
rayHolder.Parent = root
local RAYS = 14
local rays: { Frame } = {}
for i = 1, RAYS do
	local ray = Instance.new("Frame")
	ray.AnchorPoint = Vector2.new(0.5, 0.5)
	ray.Size = UDim2.fromOffset(140, 3200)
	ray.Rotation = (i - 1) * (180 / RAYS)
	ray.BorderSizePixel = 0
	ray.BackgroundColor3 = Color3.new(1, 1, 1)
	ray.BackgroundTransparency = 0
	ray.Parent = rayHolder
	table.insert(rays, ray)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.97),
		NumberSequenceKeypoint.new(0.5, 0.82),
		NumberSequenceKeypoint.new(0.7, 0.97),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = ray
end

-- Donkere rand (vignet) boven- en onderaan.
local vignette = Instance.new("Frame")
vignette.Size = UDim2.fromScale(1, 1)
vignette.BorderSizePixel = 0
vignette.BackgroundColor3 = Color3.fromRGB(10, 6, 30)
vignette.Parent = root
local vg = Instance.new("UIGradient")
vg.Rotation = 90
vg.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.35),
	NumberSequenceKeypoint.new(0.25, 1),
	NumberSequenceKeypoint.new(0.7, 1),
	NumberSequenceKeypoint.new(1, 0.25),
})
vg.Parent = vignette

-- Middenkolom in 9:16 (op een telefoon het hele scherm, op pc een kolom in het midden).
local column = Instance.new("Frame")
column.BackgroundTransparency = 1
column.AnchorPoint = Vector2.new(0.5, 0.5)
column.Position = UDim2.fromScale(0.5, 0.5)
column.Size = UDim2.fromScale(1, 1)
column.Parent = root
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 9 / 16
aspect.AspectType = Enum.AspectType.FitWithinMaxSize
aspect.Parent = column

-- Logo en helden: uit het plaatje als dat er is, anders een getekend tekstlogo.
local heroes = Instance.new("ImageLabel")
heroes.Name = "Heroes"
heroes.BackgroundTransparency = 1
heroes.AnchorPoint = Vector2.new(0.5, 0)
heroes.Position = UDim2.fromScale(0.5, 0.29)
heroes.Size = UDim2.fromScale(1.08, 0.36)
heroes.ScaleType = Enum.ScaleType.Fit
heroes.ImageRectOffset = HEROES_RECT[1]
heroes.ImageRectSize = HEROES_RECT[2]
heroes.Visible = false
heroes.Parent = column

local logoImage = Instance.new("ImageLabel")
logoImage.Name = "Logo"
logoImage.BackgroundTransparency = 1
logoImage.AnchorPoint = Vector2.new(0.5, 0)
logoImage.Position = UDim2.fromScale(0.5, 0.06)
logoImage.Size = UDim2.fromScale(1, 0.22)
logoImage.ScaleType = Enum.ScaleType.Fit
logoImage.ImageRectOffset = LOGO_RECT[1]
logoImage.ImageRectSize = LOGO_RECT[2]
logoImage.Visible = false
logoImage.Parent = column

local textLogo = Instance.new("Frame")
textLogo.BackgroundTransparency = 1
textLogo.Size = UDim2.fromScale(1, 1)
textLogo.Rotation = -4
textLogo.Visible = true
textLogo.Parent = column
bigText(
	textLogo,
	TITLE_TOP,
	Enum.Font.LuckiestGuy,
	{ Color3.fromRGB(255, 224, 255), Color3.fromRGB(255, 138, 240), Color3.fromRGB(198, 60, 255) },
	UDim2.fromScale(0.5, 0.12),
	UDim2.fromScale(0.8, 0.12)
)
bigText(
	textLogo,
	TITLE_BOTTOM,
	Enum.Font.LuckiestGuy,
	{ Color3.fromRGB(255, 251, 224), Color3.fromRGB(255, 230, 106), Color3.fromRGB(255, 160, 30) },
	UDim2.fromScale(0.5, 0.235),
	UDim2.fromScale(0.62, 0.09)
)

-- Tip-vak: donker paneel met een geel "TIP"-labeltje.
local tipBox = Instance.new("Frame")
tipBox.AnchorPoint = Vector2.new(0.5, 0)
tipBox.Position = UDim2.fromScale(0.5, 0.69)
tipBox.Size = UDim2.fromScale(0.88, 0.1)
tipBox.BackgroundColor3 = Color3.fromRGB(26, 22, 58)
tipBox.BackgroundTransparency = 0.15
tipBox.Parent = column
corner(tipBox, UDim.new(0.18, 0))
local tipStroke = stroke(tipBox, 3)
tipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

local tipBadge = Instance.new("Frame")
tipBadge.AnchorPoint = Vector2.new(0, 0.5)
tipBadge.Position = UDim2.fromScale(0.04, 0)
tipBadge.Size = UDim2.fromScale(0.2, 0.36)
tipBadge.BackgroundColor3 = Color3.new(1, 1, 1)
tipBadge.Rotation = -3
tipBadge.Parent = tipBox
corner(tipBadge, UDim.new(0.3, 0))
gradient(tipBadge, { Color3.fromRGB(255, 230, 106), Color3.fromRGB(240, 122, 16) }, 90)
local badgeStroke = stroke(tipBadge, 3)
badgeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

local tipBadgeText = Instance.new("TextLabel")
tipBadgeText.BackgroundTransparency = 1
tipBadgeText.AnchorPoint = Vector2.new(0.5, 0.5)
tipBadgeText.Position = UDim2.fromScale(0.5, 0.54)
tipBadgeText.Size = UDim2.fromScale(0.8, 0.74)
tipBadgeText.Font = Enum.Font.LuckiestGuy
tipBadgeText.Text = "TIP"
tipBadgeText.TextScaled = true
tipBadgeText.TextColor3 = Color3.new(1, 1, 1)
tipBadgeText.Parent = tipBadge
table.insert(scaledStrokes, { stroke = stroke(tipBadgeText, 2), label = tipBadgeText, ratio = 0.1 })

local tipText = Instance.new("TextLabel")
tipText.BackgroundTransparency = 1
tipText.AnchorPoint = Vector2.new(0.5, 0.5)
tipText.Position = UDim2.fromScale(0.5, 0.56)
tipText.Size = UDim2.fromScale(0.9, 0.68)
tipText.Font = Enum.Font.FredokaOne
tipText.TextScaled = true
tipText.TextWrapped = true
tipText.TextColor3 = Color3.fromRGB(242, 236, 230)
tipText.Text = TIPS[math.random(1, #TIPS)]
tipText.Parent = tipBox
local tipTextSize = Instance.new("UITextSizeConstraint")
tipTextSize.MaxTextSize = 30
tipTextSize.Parent = tipText

-- Laadbalk: donkere goot, goudgele vulling met glans, percentage erboven.
local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.AnchorPoint = Vector2.new(0.5, 1)
status.Position = UDim2.fromScale(0.5, 0.855)
status.Size = UDim2.fromScale(0.7, 0.035)
status.Font = Enum.Font.LuckiestGuy
status.TextScaled = true
status.TextColor3 = Color3.fromRGB(242, 236, 230)
status.Text = "LADEN... 0%"
status.Parent = column
table.insert(scaledStrokes, { stroke = stroke(status, 2), label = status, ratio = 0.12 })

local track = Instance.new("Frame")
track.AnchorPoint = Vector2.new(0.5, 0)
track.Position = UDim2.fromScale(0.5, 0.865)
track.Size = UDim2.fromScale(0.8, 0.032)
track.BackgroundColor3 = Color3.fromRGB(26, 22, 58)
track.Parent = column
corner(track, UDim.new(0.5, 0))
local trackStroke = stroke(track, 3)
trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

local fillClip = Instance.new("Frame")
fillClip.BackgroundTransparency = 1
fillClip.Position = UDim2.fromScale(0, 0)
fillClip.Size = UDim2.fromScale(0, 1)
fillClip.ClipsDescendants = true
fillClip.Parent = track

local fill = Instance.new("Frame")
fill.Size = UDim2.new(0, 0, 1, 0)
fill.BackgroundColor3 = Color3.new(1, 1, 1)
fill.BorderSizePixel = 0
fill.Parent = fillClip
corner(fill, UDim.new(0.5, 0))
gradient(fill, { Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 196, 50), Color3.fromRGB(236, 128, 16) }, 90)

local shine = Instance.new("Frame")
shine.Position = UDim2.fromScale(0.03, 0.14)
shine.Size = UDim2.fromScale(0.94, 0.28)
shine.BackgroundColor3 = Color3.new(1, 1, 1)
shine.BackgroundTransparency = 0.5
shine.BorderSizePixel = 0
shine.Parent = fill
corner(shine, UDim.new(0.5, 0))

local version = Instance.new("TextLabel")
version.BackgroundTransparency = 1
version.AnchorPoint = Vector2.new(0.5, 1)
version.Position = UDim2.fromScale(0.5, 0.985)
version.Size = UDim2.fromScale(0.6, 0.022)
version.Font = Enum.Font.FredokaOne
version.TextScaled = true
version.TextColor3 = Color3.fromRGB(190, 180, 230)
version.TextTransparency = 0.3
version.Text = "1v1 anime card battles"
version.Parent = column

gui.Parent = playerGui

-- ---------------------------------------------------------------- plaatje laden
task.spawn(function()
	if LOADING_ATLAS == "" then
		return
	end
	local ok = false
	pcall(function()
		local probe = Instance.new("ImageLabel")
		probe.Image = LOADING_ATLAS
		ContentProvider:PreloadAsync({ probe }, function(_, fetchStatus)
			ok = fetchStatus == Enum.AssetFetchStatus.Success
		end)
	end)
	if ok and gui.Parent then
		logoImage.Image = LOADING_ATLAS
		heroes.Image = LOADING_ATLAS
		logoImage.Visible = true
		heroes.Visible = true
		textLogo.Visible = false
	end
end)

-- ---------------------------------------------------------------- tips wisselen
task.spawn(function()
	local index = table.find(TIPS, tipText.Text) or 1
	while gui.Parent do
		task.wait(TIP_TIME)
		if not gui.Parent then
			break
		end
		local fadeOut = TweenService:Create(tipText, TweenInfo.new(0.25), { TextTransparency = 1 })
		fadeOut:Play()
		fadeOut.Completed:Wait()
		index = index % #TIPS + 1
		tipText.Text = TIPS[index]
		TweenService:Create(tipText, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
	end
end)

-- ---------------------------------------------------------------- voortgang
-- Drie delen: spel geladen (20%), plaatjes/geluiden binnen (50%), client klaar (30%).
-- Daarnaast kruipt de balk langzaam vooruit op tijd, zodat hij nooit stil lijkt te staan.
local maxQueue = math.max(ContentProvider.RequestQueueSize, 1)

local function targetProgress(): number
	local queue = ContentProvider.RequestQueueSize
	maxQueue = math.max(maxQueue, queue)
	local assets = 1 - queue / maxQueue
	local loaded = if game:IsLoaded() then 1 else 0
	local ready = if player:GetAttribute("ClientReady") == true then 1 else 0
	local real = 0.2 * loaded + 0.5 * (if loaded == 1 then assets else assets * 0.5) + 0.3 * ready
	local creep = math.min(0.85, (os.clock() - startTime) / 14)
	return math.max(real, creep)
end

local function isDone(): boolean
	local elapsed = os.clock() - startTime
	if elapsed > MAX_WAIT then
		return true
	end
	return elapsed > MIN_SHOW and game:IsLoaded() and player:GetAttribute("ClientReady") == true
end

local shown = 0
local t = 0
local heroBaseY = heroes.Position.Y.Scale
local conn: RBXScriptConnection? = nil

local function setProgress(p: number)
	fillClip.Size = UDim2.fromScale(p, 1)
	fill.Size = UDim2.new(0, track.AbsoluteSize.X, 1, 0)
	status.Text = `LADEN... {math.floor(p * 100 + 0.5)}%`
end

conn = RunService.RenderStepped:Connect(function(dt: number)
	t += dt
	-- elke straal draait zelf (draaien van een ouder-frame draait kinderen niet altijd mee)
	for i, ray in rays do
		ray.Rotation = ((i - 1) * (180 / RAYS) + t * 6) % 360
	end
	-- helden ademen een beetje op en neer
	heroes.Position = UDim2.fromScale(0.5, heroBaseY + math.sin(t * 2.2) * 0.006)
	-- inktrand meeschalen met de tekstgrootte
	for _, s in scaledStrokes do
		if s.label.TextBounds.Y > 0 then
			s.stroke.Thickness = math.clamp(s.label.TextBounds.Y * s.ratio, 1, 12)
		end
	end
	local target = if isDone() then 1 else targetProgress()
	shown += (target - shown) * math.min(1, dt * 4)
	if target >= 1 and shown > 0.995 then
		shown = 1
	end
	setProgress(shown)
end)

-- ---------------------------------------------------------------- klaar? dan vervagen
if not game:IsLoaded() then
	game.Loaded:Wait()
end
while not isDone() do
	task.wait(0.1)
end
while shown < 1 do
	task.wait()
end
status.Text = "KLAAR!"
task.wait(0.35)
local fadeOut = TweenService:Create(
	root,
	TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	{ GroupTransparency = 1 }
)
fadeOut:Play()
fadeOut.Completed:Wait()
if conn then
	conn:Disconnect()
end
gui:Destroy()
