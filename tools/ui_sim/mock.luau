-- Mini Roblox-mock: genoeg om HomeScreen.build te draaien en de GUI-boom als JSON te dumpen.
local MODULES = {}
local LOADED = {}

local function typed(name, t)
	t._type = name
	return t
end
function typeof(v)
	if type(v) == "table" and rawget(v, "_type") then
		return v._type
	end
	return type(v)
end

Color3 = {}
local C3 = {}
C3.__index = C3
function Color3.new(r, g, b)
	return setmetatable({ _type = "Color3", R = r or 0, G = g or 0, B = b or 0 }, C3)
end
function Color3.fromRGB(r, g, b)
	return Color3.new(r / 255, g / 255, b / 255)
end
function C3:Lerp(o, a)
	return Color3.new(self.R + (o.R - self.R) * a, self.G + (o.G - self.G) * a, self.B + (o.B - self.B) * a)
end

UDim = {}
function UDim.new(s, o)
	return typed("UDim", { Scale = s or 0, Offset = o or 0 })
end
UDim2 = {}
local U2 = {}
U2.__add = function(a, b)
	return UDim2.new(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset)
end
function UDim2.new(xs, xo, ys, yo)
	return setmetatable(typed("UDim2", { X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }), U2)
end
function UDim2.fromScale(x, y)
	return UDim2.new(x, 0, y, 0)
end
function UDim2.fromOffset(x, y)
	return UDim2.new(0, x, 0, y)
end
Vector2 = {}
function Vector2.new(x, y)
	return typed("Vector2", { X = x or 0, Y = y or 0 })
end
Vector3 = {}
function Vector3.new(x, y, z)
	return typed("Vector3", { X = x or 0, Y = y or 0, Z = z or 0 })
end
local CF = {}
CF.__index = CF
CF.__mul = function(a, _)
	return a
end
CFrame = {}
function CFrame.new()
	return setmetatable({ _type = "CFrame" }, CF)
end
CFrame.lookAt = CFrame.new
CFrame.Angles = CFrame.new
Rect = {}
function Rect.new(a, b, c, d)
	return typed("Rect", { Min = Vector2.new(a, b), Max = Vector2.new(c, d) })
end
ColorSequenceKeypoint = {}
function ColorSequenceKeypoint.new(t, c)
	return { Time = t, Value = c }
end
ColorSequence = {}
function ColorSequence.new(a, b)
	if typeof(a) == "Color3" then
		return typed("ColorSequence", {
			Keypoints = { { Time = 0, Value = a }, { Time = 1, Value = b or a } },
		})
	end
	return typed("ColorSequence", { Keypoints = a })
end
NumberSequenceKeypoint = {}
function NumberSequenceKeypoint.new(t, v)
	return { Time = t, Value = v }
end
NumberSequence = {}
function NumberSequence.new(a, b)
	if type(a) == "number" then
		return typed("NumberSequence", { Keypoints = { { Time = 0, Value = a }, { Time = 1, Value = b or a } } })
	end
	return typed("NumberSequence", { Keypoints = a })
end
TweenInfo = { new = function()
	return {}
end }

local function enumNode(path)
	return setmetatable({ _type = "EnumItem", Path = path }, {
		__index = function(_, k)
			return enumNode(path .. "." .. k)
		end,
	})
end
Enum = enumNode("Enum")

local function signal()
	local s = { _c = {} }
	function s:Connect(f)
		table.insert(self._c, f)
		return { Disconnect = function() end }
	end
	function s:Fire(...)
		for _, f in self._c do
			f(...)
		end
	end
	return s
end

local EVENTS = { ChildAdded = 1, Destroying = 1, Activated = 1, MouseButton1Down = 1, MouseButton1Up = 1, MouseLeave = 1, Changed = 1, Event = 1 }
local DEFAULTS = {
	Visible = true,
	ZIndex = 1,
	Rotation = 0,
	BackgroundTransparency = 0,
	ImageTransparency = 0,
	TextTransparency = 0,
	TextStrokeTransparency = 1,
	ClipsDescendants = false,
	Name = "",
	Image = "",
	Scale = 1,
	Transparency = false,
}
local Inst = {}
local MT = {}
MT.__index = function(self, k)
	local m = Inst[k]
	if m then
		return m
	end
	local p = rawget(self, "_p")
	local v = p[k]
	if v ~= nil then
		return v
	end
	if EVENTS[k] then
		local sgn = signal()
		p[k] = sgn
		return sgn
	end
	if k == "BackgroundColor3" or k == "ImageColor3" then
		return Color3.new(1, 1, 1)
	elseif k == "AnchorPoint" or k == "Offset" then
		return Vector2.new(0, 0)
	elseif k == "Position" or k == "Size" then
		return UDim2.new(0, 0, 0, 0)
	end
	local d = DEFAULTS[k]
	if d == false then
		return nil
	end
	return d
end
MT.__newindex = function(self, k, v)
	local p = rawget(self, "_p")
	if k == "Parent" then
		local old = p.Parent
		if old then
			local list = rawget(old, "_children")
			local i = table.find(list, self)
			if i then
				table.remove(list, i)
			end
		end
		p.Parent = v
		if v then
			table.insert(rawget(v, "_children"), self)
		end
		return
	end
	p[k] = v
end
Instance = {}
function Instance.new(class)
	local o = setmetatable({ _type = "Instance", _class = class, _p = { Name = class }, _children = {}, _attrs = {} }, MT)
	return o
end
function Inst:SetAttribute(k, v)
	self._attrs[k] = v
end
function Inst:GetAttribute(k)
	return self._attrs[k]
end
function Inst:IsA(c)
	if c == self._class then
		return true
	end
	if c == "GuiObject" then
		return self._class == "Frame"
			or self._class == "ImageLabel"
			or self._class == "TextButton"
			or self._class == "TextLabel"
			or self._class == "ViewportFrame"
	end
	if c == "GuiButton" then
		return self._class == "TextButton"
	end
	return false
end
function Inst:GetChildren()
	return table.clone(self._children)
end
function Inst:FindFirstChildOfClass(c)
	for _, ch in self._children do
		if ch._class == c then
			return ch
		end
	end
	return nil
end
function Inst:FindFirstChild(name, recursive)
	for _, ch in self._children do
		if ch.Name == name then
			return ch
		end
	end
	if recursive then
		for _, ch in self._children do
			local f = ch:FindFirstChild(name, true)
			if f then
				return f
			end
		end
	end
	return nil
end
function Inst:GetDescendants()
	local out = {}
	local function walk(n)
		for _, ch in n._children do
			table.insert(out, ch)
			walk(ch)
		end
	end
	walk(self)
	return out
end
function Inst:Destroy()
	self.Parent = nil
end
function Inst:ClearAllChildren()
	for _, ch in table.clone(self._children) do
		ch.Parent = nil
	end
end
function Inst:GetPropertyChangedSignal()
	return signal()
end
function Inst:GetPivot()
	return CFrame.new()
end
function Inst:PivotTo() end
function Inst:Fire(...)
	self.Event:Fire(...)
end

task = {
	spawn = function(f, ...)
		f(...)
	end,
	delay = function(_, f, ...)
		f(...)
	end,
	defer = function(f, ...)
		f(...)
	end,
	wait = function() end,
}

local function folder(prefix)
	return setmetatable({}, {
		__index = function(_, k)
			return { _module = prefix .. k }
		end,
	})
end
local services = {
	TweenService = {
		Create = function(_, obj, _, goal)
			return {
				Play = function()
					for k, v in goal do
						obj[k] = v
					end
				end,
			}
		end,
	},
	Players = { LocalPlayer = { DisplayName = "zeldr", FindFirstChildOfClass = function() end } },
	ReplicatedStorage = { Shared = folder("shared/") },
	RunService = { IsStudio = function()
		return false
	end, Heartbeat = signal(), RenderStepped = signal() },
}
game = {
	GetService = function(_, name)
		return services[name] or {}
	end,
}

function REQUIRE(ref)
	local path = ref._module
	if LOADED[path] == nil then
		local f = MODULES[path]
		assert(f, "module not bundled: " .. tostring(path))
		local dir = string.match(path, "^(.*/)")
		LOADED[path] = f({ Name = path, Parent = folder(dir) })
	end
	return LOADED[path]
end

return MODULES
