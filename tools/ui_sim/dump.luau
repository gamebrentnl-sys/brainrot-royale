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
	elseif c == "TextLabel" then
		add("pos", u2(o.Position)) add("size", u2(o.Size))
		add("anchor", string.format("[%s,%s]", num(o.AnchorPoint.X), num(o.AnchorPoint.Y)))
		add("z", num(o.ZIndex)) add("vis", tostring(o.Visible)) add("rot", num(o.Rotation))
		add("text", esc(tostring(o.Text or ""))) add("ts", num(o.TextSize or 14))
		add("tc", col(o.TextColor3 or Color3.new(1, 1, 1)))
		add("wrap", tostring(o.TextWrapped == true))
		add("xa", esc(o.TextXAlignment and o.TextXAlignment.Path or "Center"))
		add("ya", esc(o.TextYAlignment and o.TextYAlignment.Path or "Center"))
		add("font", esc(o.Font and o.Font.Path or ""))
	elseif c == "UIStroke" then
		add("th", num(o.Thickness or 1)) add("sc", col(o.Color or Color3.new(0, 0, 0)))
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
