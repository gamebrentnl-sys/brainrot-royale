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

local function num(n) return string.format("%.5g", n) end
local function col(c) return string.format("[%d,%d,%d]", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5) end
local function u2(u) return string.format("[%s,%s,%s,%s]", num(u.X.Scale), num(u.X.Offset), num(u.Y.Scale), num(u.Y.Offset)) end
local function esc(s) return '"' .. string.gsub(s, '[\\"]', "\\%0") .. '"' end
local out = {}
local function dump(o)
	local c = o._class
	local parts = { '"c":' .. esc(c), '"n":' .. esc(tostring(o.Name)) }
	local function add(k, v) table.insert(parts, '"' .. k .. '":' .. v) end
	if c == "Frame" or c == "ImageLabel" or c == "TextButton" or c == "ViewportFrame" then
		add("pos", u2(o.Position)) add("size", u2(o.Size))
		add("anchor", string.format("[%s,%s]", num(o.AnchorPoint.X), num(o.AnchorPoint.Y)))
		add("z", num(o.ZIndex)) add("vis", tostring(o.Visible)) add("rot", num(o.Rotation))
		add("bg", col(o.BackgroundColor3)) add("bgt", num(o.BackgroundTransparency))
		add("clip", tostring(o.ClipsDescendants == true))
		if c == "ImageLabel" then
			add("img", esc(o.Image)) add("ic", col(o.ImageColor3)) add("it", num(o.ImageTransparency))
			local ro, rs = o.ImageRectOffset, o.ImageRectSize
			if ro and rs then add("rect", string.format("[%s,%s,%s,%s]", num(ro.X), num(ro.Y), num(rs.X), num(rs.Y))) end
			add("st", esc(o.ScaleType and o.ScaleType.Path or "Enum.ScaleType.Stretch"))
			if o.SliceCenter then
				local s = o.SliceCenter
				add("slice", string.format("[%s,%s,%s,%s]", num(s.Min.X), num(s.Min.Y), num(s.Max.X), num(s.Max.Y)))
				add("ss", num(o.SliceScale or 1))
			end
			if o.TileSize then add("tile", u2(o.TileSize)) end
		end
		if c == "ViewportFrame" then add("card", esc(tostring(o:GetAttribute("Card")))) end
	elseif c == "UICorner" then
		add("r", string.format("[%s,%s]", num(o.CornerRadius.Scale), num(o.CornerRadius.Offset)))
	elseif c == "UIGradient" then
		add("rot", num(o.Rotation))
		add("off", string.format("[%s,%s]", num(o.Offset.X), num(o.Offset.Y)))
		if o.Color then
			local ks = {}
			for _, k in o.Color.Keypoints do table.insert(ks, string.format("[%s,%s]", num(k.Time), col(k.Value))) end
			add("color", "[" .. table.concat(ks, ",") .. "]")
		end
		if o.Transparency then
			local ks = {}
			for _, k in o.Transparency.Keypoints do table.insert(ks, string.format("[%s,%s]", num(k.Time), num(k.Value))) end
			add("alpha", "[" .. table.concat(ks, ",") .. "]")
		end
	elseif c == "UIAspectRatioConstraint" then
		add("ratio", num(o.AspectRatio))
	elseif c == "UIScale" then
		add("scale", num(o.Scale))
	end
	local kids = {}
	for _, ch in o._children do table.insert(kids, dump(ch)) end
	add("k", "[" .. table.concat(kids, ",") .. "]")
	return "{" .. table.concat(parts, ",") .. "}"
end
print(dump(column))
