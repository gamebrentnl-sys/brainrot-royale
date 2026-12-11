--!strict
-- Startpunt van de client (de speler). Staat in Studio onder
-- StarterPlayer > StarterPlayerScripts > Client > Main.
-- Fase 0: laat een tekst op het scherm zien als bewijs dat Rojo werkt.
-- Deze tekst halen we weg zodra fase 1 begint.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RojoCheck"
screenGui.ResetOnSpawn = false

local label = Instance.new("TextLabel")
label.Size = UDim2.fromOffset(420, 60)
label.Position = UDim2.new(0.5, 0, 0, 20)
label.AnchorPoint = Vector2.new(0.5, 0)
label.BackgroundColor3 = Color3.fromRGB(120, 60, 220)
label.TextColor3 = Color3.new(1, 1, 1)
label.Font = Enum.Font.FredokaOne
label.TextScaled = true
label.Text = `{GameConfig.GameName}: Rojo werkt!`
label.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = label

screenGui.Parent = playerGui

print(`[{GameConfig.GameName}] Client gestart voor {player.Name}.`)
