NOW = 1797086000
local Hud = REQUIRE({ _module = "client/Hud" })
Hud.setScale(0.5)
local Progression = REQUIRE({ _module = "shared/Progression" })
local ProfileClient = REQUIRE({ _module = "client/ProfileClient" })
local HomeScreen = REQUIRE({ _module = "client/HomeScreen" })
local column = Instance.new("Frame")
column.Size = UDim2.fromOffset(540, SCREEN_H)
column.BackgroundTransparency = 1
local noop = function() end
HomeScreen.build(column, setmetatable({}, { __index = function() return noop end }))
local data = Progression.template({ "Sokkolino", "MiniMuffini" })
data.Gold = 2754 data.Gems = 356 data.Xp = 4 data.Trophies = SCEN.trophies
data.FreeChests = SCEN.free data.FreeChestAt = NOW + 8000 data.CrownCount = SCEN.crowns
data.Chests = SCEN.chests(NOW)
ProfileClient.Data = data
HomeScreen.fit(540, SCREEN_H, 0)
HomeScreen.refresh(data, 9)
HomeScreen.setShopState(false, "Deals", 0, "Tier 0")
HomeScreen.step(0)

