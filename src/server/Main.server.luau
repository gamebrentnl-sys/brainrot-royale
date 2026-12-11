--!strict
-- Startpunt van de server. Staat in Studio onder ServerScriptService > Server > Main.
-- Fase 0: bewijst alleen dat Rojo de code goed synchroniseert.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

print(`[{GameConfig.GameName}] Server gestart, versie {GameConfig.Version}. Rojo werkt!`)
