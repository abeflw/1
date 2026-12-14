-- Minimal fake Roblox runtime: just enough to run BrainrotPirates.server.lua headless.
-- shortcut: CFrames are position-only (rotation ignored) and welded parts don't follow; fine for
-- gameplay logic, upgrade to a real Studio playtest for physics/visual checks.

---------------------------------------------------------------- math types
local V3 = {}
V3.__index = V3
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b) return v3(a.X / b, a.Y / b, a.Z / b) end
V3.__index = function(self, k)
	if k == "Magnitude" then return math.sqrt(self.X ^ 2 + self.Y ^ 2 + self.Z ^ 2) end
	if k == "Unit" then return self / self.Magnitude end
	return rawget(V3, k)
end
Vector3 = { new = v3, one = v3(1, 1, 1), zero = v3(0, 0, 0) }

local CF = {}
local function cf(p)
	return setmetatable({ Position = p, LookVector = v3(0, 0, -1) }, CF)
end
CF.__mul = function(a, b) return cf(a.Position + b.Position) end
CF.__add = function(a, b) return cf(a.Position + b) end
CFrame = {
	new = function(x, y, z)
		if type(x) == "table" then return cf(x) end
		return cf(v3(x, y, z))
	end,
	lookAt = function(p) return cf(p) end,
	Angles = function() return cf(v3()) end,
}

local C3 = {}
C3.__index = C3
local function c3(r, g, b) return setmetatable({ R = r, G = g, B = b }, C3) end
function C3:Lerp(o, t) return c3(self.R + (o.R - self.R) * t, self.G + (o.G - self.G) * t, self.B + (o.B - self.B) * t) end
Color3 = { new = c3, fromRGB = function(r, g, b) return c3(r / 255, g / 255, b / 255) end }
UDim2 = { new = function(...) return { ... } end, fromOffset = function(...) return { ... } end, fromScale = function(...) return { ... } end }
UDim = { new = function(...) return { ... } end }
TweenInfo = { new = function(...) return { ... } end }
ColorSequence = { new = function(...) return { ... } end }
NumberSequence = { new = function(...) return { ... } end }
NumberRange = { new = function(...) return { ... } end }
Vector2 = { new = function(x, y) return { X = x, Y = y } end }
local function enumProxy(path)
	return setmetatable({}, { __index = function(_, k) return enumProxy(path .. "." .. k) end, __tostring = function() return path end })
end
Enum = enumProxy("Enum")
Random = {
	new = function(seed)
		local r = Random_seed or seed or 7
		local function nxt()
			r = (r * 1103515245 + 12345) % 2147483648
			return r / 2147483648
		end
		return {
			NextNumber = function() return nxt() end,
			NextInteger = function(_, a, b) return a + math.floor(nxt() * (b - a + 1)) end,
		}
	end,
}

---------------------------------------------------------------- scheduler (virtual clock)
local now, sleeping = 0, {}
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then error(debug.traceback(co, tostring(err)), 0) end
end
task = {
	spawn = function(f, ...)
		local co = type(f) == "thread" and f or coroutine.create(f)
		resume(co, ...)
		return co
	end,
	wait = function(d)
		table.insert(sleeping, { co = coroutine.running(), t = now + (d or 0) })
		coroutine.yield()
		return d
	end,
	delay = function(d, f, ...)
		local args = { ... }
		task.spawn(function()
			task.wait(d)
			f(table.unpack(args))
		end)
	end,
}
function time() return now end
local warnings = {}
function warn(msg) table.insert(warnings, msg) end
function advance(dt)
	local target = now + dt
	while true do
		local best
		for i, s in ipairs(sleeping) do
			if s.t <= target and (not best or s.t < sleeping[best].t) then best = i end
		end
		if not best then break end
		local s = table.remove(sleeping, best)
		now = math.max(now, s.t)
		resume(s.co)
	end
	now = target
end

---------------------------------------------------------------- instances
local Signal = {}
Signal.__index = Signal
function Signal:Connect(fn) table.insert(self.fns, fn) end
function Signal:Fire(...) for _, fn in ipairs(self.fns) do task.spawn(fn, ...) end end
local function signal() return setmetatable({ fns = {} }, Signal) end
local EVENTS = { Triggered = 1, Activated = 1, Completed = 1, Died = 1, CharacterAdded = 1, PlayerAdded = 1, PlayerRemoving = 1 }

local Inst = {}
local methods = {}
local function new(class, name)
	local o = setmetatable({ _class = class, _p = { Name = name or class }, _children = {}, _events = {} }, Inst)
	if class == "Part" then o._p.CFrame = cf(v3()) end
	if class == "IntValue" then o._p.Value = 0 end
	return o
end
Inst.__index = function(self, k)
	if k == "ClassName" then return self._class end
	if k == "Position" and self._p.CFrame then return self._p.CFrame.Position end
	if self._p[k] ~= nil then return self._p[k] end
	if methods[k] then return methods[k] end
	if EVENTS[k] then
		self._events[k] = self._events[k] or signal()
		return self._events[k]
	end
	for _, c in ipairs(self._children) do
		if c._p.Name == k then return c end
	end
	return nil
end
Inst.__newindex = function(self, k, v)
	if k == "Parent" then
		local old = self._p.Parent
		if old then
			for i, c in ipairs(old._children) do
				if c == self then table.remove(old._children, i) break end
			end
		end
		self._p.Parent = v
		if v then table.insert(v._children, self) end
	elseif k == "Position" then
		self._p.CFrame = cf(v)
	else
		self._p[k] = v
	end
end
function methods:Play() self._p.Played = true end
function methods:Emit(n) self._p.Emitted = n end
function methods:Destroy()
	for _, c in ipairs(table.clone(self._children)) do c:Destroy() end
	self.Parent = nil
	self._p.Destroyed = true
end
function methods:GetChildren() return table.clone(self._children) end
function methods:GetDescendants()
	local out = {}
	for _, c in ipairs(self._children) do
		table.insert(out, c)
		for _, d in ipairs(c:GetDescendants()) do table.insert(out, d) end
	end
	return out
end
function methods:FindFirstChild(name)
	for _, c in ipairs(self._children) do
		if c._p.Name == name then return c end
	end
	return nil
end
function methods:FindFirstChildOfClass(class)
	for _, c in ipairs(self._children) do
		if c._class == class then return c end
	end
	return nil
end
function methods:WaitForChild(name) return assert(self:FindFirstChild(name), "WaitForChild would hang: " .. name) end
function methods:IsA(class) return self._class == class or (class == "BasePart" and self._class == "Part") end
function methods:PivotTo(c)
	local root = self._p.PrimaryPart or self:FindFirstChild("HumanoidRootPart")
	if root then root.CFrame = c end
end
function methods:Clone()
	local map = {}
	local function copy(o)
		local n = setmetatable({ _class = o._class, _p = {}, _children = {}, _events = {} }, Inst)
		map[o] = n
		for k, v in pairs(o._p) do
			if k ~= "Parent" then n._p[k] = v end
		end
		for _, c in ipairs(o._children) do copy(c).Parent = n end
		return n
	end
	local root = copy(self)
	for _, n in pairs(map) do
		for k, v in pairs(n._p) do
			if map[v] then n._p[k] = map[v] end
		end
	end
	return root
end
Instance = { new = function(class) return new(class) end }

---------------------------------------------------------------- services
workspace = new("Workspace")
local terrain = new("Terrain")
terrain.Parent = workspace
function terrain.FillBlock() end

local Players = new("Players")
function Players:GetPlayers()
	local out = {}
	for _, c in ipairs(self._children) do
		if c._class == "Player" then table.insert(out, c) end
	end
	return out
end

function Players:GetPlayerByUserId(id)
	for _, p in ipairs(self:GetPlayers()) do
		if p.UserId == id then return p end
	end
	return nil
end
local MarketplaceService = new("MarketplaceService")
prompted = {}
function MarketplaceService:PromptProductPurchase(p, id) table.insert(prompted, { p, id }) end

-- in-memory DataStore; set dataFail = true to make every call error
dataFail, saved = false, {}
local DataStoreService = new("DataStoreService")
function DataStoreService:GetDataStore()
	return {
		GetAsync = function(_, key)
			if dataFail then error("DataStore down") end
			return saved[key]
		end,
		SetAsync = function(_, key, value)
			if dataFail then error("DataStore down") end
			saved[key] = value
		end,
	}
end

local TweenService = new("TweenService")
function TweenService:Create()
	local t = { Completed = signal() }
	function t.Play() end
	function t.Cancel() t.Completed:Fire() end
	return t
end
local Debris = new("Debris")
function Debris:AddItem() end
local services = { MarketplaceService = MarketplaceService, Players = Players, DataStoreService = DataStoreService, TweenService = TweenService, Debris = Debris, Lighting = new("Lighting") }
closeHandlers = {}
game = {
	GetService = function(_, name) return assert(services[name], name) end,
	BindToClose = function(_, fn) table.insert(closeHandlers, fn) end,
}

---------------------------------------------------------------- test helpers
local nextId = 1
function addPlayer(name, userId)
	local p = new("Player", name)
	p.UserId = userId or nextId
	nextId += 1
	new("PlayerGui", "PlayerGui").Parent = p
	new("Backpack", "Backpack").Parent = p
	function p:Kick(msg) self.Kicked = msg end
	p.Parent = Players
	Players.PlayerAdded:Fire(p)
	-- spawn a character
	local char = new("Model", name)
	local root = new("Part", "HumanoidRootPart")
	root.Parent = char
	char.PrimaryPart = root
	new("Part", "Head").Parent = char
	local hum = new("Humanoid", "Humanoid")
	hum.Health, hum.WalkSpeed = 100, 16
	hum.Parent = char
	char.Parent = workspace
	p.Character = char
	p.CharacterAdded:Fire(char)
	advance(0.1)
	return p
end

function removePlayer(p)
	p.Parent = nil
	Players.PlayerRemoving:Fire(p)
end

function moveTo(p, pos) p.Character.HumanoidRootPart.CFrame = cf(pos) end

function promptOn(part, prefix)
	for _, c in ipairs(part:GetChildren()) do
		if c.ClassName == "ProximityPrompt" and string.sub(c.ActionText, 1, #prefix) == prefix then return c end
	end
	error("no prompt '" .. prefix .. "' on " .. tostring(part.Name))
end

-- fire a prompt as `player` standing right next to `part`
function use(player, part, prefix)
	moveTo(player, part.Position + v3(2, 0, 0))
	promptOn(part, prefix).Triggered:Fire(player)
end

function toasts(p)
	local out = {}
	local gui = p.PlayerGui:FindFirstChild("Toasts")
	for _, l in ipairs(gui and gui.List:GetChildren() or {}) do
		if l.ClassName == "TextLabel" then table.insert(out, l.Text) end
	end
	return table.concat(out, " | ")
end

function labelsOf(inst)
	local out = {}
	for _, l in ipairs(inst:GetDescendants()) do
		if l.ClassName == "TextLabel" then table.insert(out, l.Text) end
	end
	return table.concat(out, " | ")
end
function hudText(p) return labelsOf(p.PlayerGui.HUD) end

function models(folder)
	local out = {}
	for _, c in ipairs(folder:GetChildren()) do
		if c.ClassName == "Model" then table.insert(out, c) end
	end
	return out
end

function stat(p, name) return p.leaderstats[name].Value end
function setStat(p, name, v) p.leaderstats[name].Value = v end

local passed = 0
function check(cond, msg)
	if not cond then error("FAIL: " .. msg, 2) end
	passed += 1
end
function summary() print(("all %d checks passed"):format(passed)) end
