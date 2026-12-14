-- Brainrot Pirates: Grand Heist
-- One Script that builds and runs the whole game. Paste into ServerScriptService and press Play.
-- Loop: buy brainrot pirates off the Sea Lane -> they earn Berries on your ship -> steal other
-- players' pirates (hold E) and carry them home -> slap thieves with your Oar to make them drop it.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local CONFIG = {
	START_MONEY = 100,
	SPAWN_EVERY = 2.5, -- seconds between Sea Lane spawns
	LANE_TIME = 30, -- seconds for a pirate to cross the lane
	SLOTS = 8, -- pedestals per ship
	LOCK_TIME = 45,
	LOCK_COOLDOWN = 30, -- after a lock ends
	CARRY_SPEED = 11,
	SLAP_RANGE = 9,
	SLAP_COOLDOWN = 1,
	SELL_RATE = 0.5,
}

local RARITIES = {
	{ name = "Common", color = Color3.fromRGB(210, 210, 210), weight = 55 },
	{ name = "Rare", color = Color3.fromRGB(70, 150, 255), weight = 26 },
	{ name = "Epic", color = Color3.fromRGB(180, 80, 255), weight = 12 },
	{ name = "Legendary", color = Color3.fromRGB(255, 190, 30), weight = 5.5 },
	{ name = "Mythic", color = Color3.fromRGB(255, 50, 80), weight = 1.3 },
	{ name = "Sea Emperor", color = Color3.fromRGB(0, 255, 200), weight = 0.2 },
}

local BRAINROTS = {
	{ name = "Barilotto Rumino", rarity = 1, price = 25, income = 1, color = Color3.fromRGB(150, 95, 45) },
	{ name = "Pappagallo Spadino", rarity = 1, price = 60, income = 2, color = Color3.fromRGB(60, 200, 80) },
	{ name = "Granchio Cannoncino", rarity = 1, price = 120, income = 4, color = Color3.fromRGB(230, 80, 50) },
	{ name = "Polpo Cannone", rarity = 2, price = 400, income = 11, color = Color3.fromRGB(200, 90, 200) },
	{ name = "Squalo Sombrerito", rarity = 2, price = 750, income = 19, color = Color3.fromRGB(110, 130, 160) },
	{ name = "Capitan Bananone", rarity = 3, price = 2500, income = 55, color = Color3.fromRGB(255, 225, 50) },
	{ name = "Ammiraglio Mozzarella", rarity = 3, price = 4500, income = 90, color = Color3.fromRGB(250, 250, 235) },
	{ name = "Teschio Tuttifrutti", rarity = 4, price = 15000, income = 260, color = Color3.fromRGB(240, 240, 240) },
	{ name = "Gommolino Elastico", rarity = 4, price = 28000, income = 450, color = Color3.fromRGB(255, 120, 160) },
	{ name = "Re dei Mari Spaghettone", rarity = 5, price = 120000, income = 1600, color = Color3.fromRGB(255, 160, 40) },
	{ name = "Ancorino Skibidino", rarity = 5, price = 200000, income = 2500, color = Color3.fromRGB(70, 70, 90) },
	{ name = "Fruttone del Diavolo Supremo", rarity = 6, price = 2000000, income = 20000, color = Color3.fromRGB(120, 0, 200) },
}

local BY_NAME = {}
for _, def in ipairs(BRAINROTS) do
	BY_NAME[def.name] = def
end

---------------------------------------------------------------- pure helpers

local function fmt(n)
	for _, s in ipairs({ { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }) do
		if n >= s[1] then
			return string.format("%.1f%s", n / s[1], s[2])
		end
	end
	return tostring(math.floor(n))
end

local function rollBrainrot(rng)
	local total = 0
	for _, r in ipairs(RARITIES) do
		total += r.weight
	end
	local pick, rarity = rng:NextNumber() * total, #RARITIES
	for i, r in ipairs(RARITIES) do
		pick -= r.weight
		if pick <= 0 then
			rarity = i
			break
		end
	end
	local pool = {}
	for _, def in ipairs(BRAINROTS) do
		if def.rarity == rarity then
			table.insert(pool, def)
		end
	end
	return pool[rng:NextInteger(1, #pool)]
end

local function freeSlot(slots)
	for i = 1, CONFIG.SLOTS do
		if slots[i] == nil then
			return i
		end
	end
	return nil
end

local function inPlot(pos, plot)
	return math.abs(pos.X - plot.center.X) <= 30 and math.abs(pos.Z - plot.center.Z) <= 20
end

-- self-check: every rarity has a pirate, rolls are valid, helpers behave
do
	local rng = Random.new(1)
	for i = 1, #RARITIES do
		local found = false
		for _, def in ipairs(BRAINROTS) do
			found = found or def.rarity == i
		end
		assert(found, "rarity without brainrots: " .. RARITIES[i].name)
	end
	for _ = 1, 2000 do
		assert(BY_NAME[rollBrainrot(rng).name])
	end
	assert(freeSlot({ "a", nil, "b" }) == 2 and freeSlot({}) == 1)
	assert(fmt(1500) == "1.5K" and fmt(42) == "42" and fmt(2e6) == "2.0M")
	assert(inPlot(Vector3.new(29, 0, 0), { center = Vector3.zero }) and not inPlot(Vector3.new(0, 0, 21), { center = Vector3.zero }))
end

---------------------------------------------------------------- instance helpers

local function make(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function part(props, parent)
	local p = make("Part", props)
	p.Anchored = if props.Anchored == nil then true else props.Anchored
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function billboard(adornee, offsetY, lines)
	local gui = make("BillboardGui", {
		Size = UDim2.fromOffset(220, 22 * #lines),
		StudsOffset = Vector3.new(0, offsetY, 0),
		MaxDistance = 90,
		Adornee = adornee,
	}, adornee)
	make("UIListLayout", {}, gui)
	local labels = {}
	for i, line in ipairs(lines) do
		labels[i] = make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			Text = line[1],
			TextColor3 = line[2] or Color3.new(1, 1, 1),
			TextStrokeTransparency = 0,
			LayoutOrder = i,
		}, gui)
	end
	return labels
end

local function prompt(parent, action, key, hold)
	return make("ProximityPrompt", {
		ActionText = action,
		ObjectText = parent.Parent and parent.Parent.Name or "",
		KeyboardKeyCode = key,
		HoldDuration = hold,
		MaxActivationDistance = 10,
		RequiresLineOfSight = false,
	}, parent)
end

local function toast(player, text, color)
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return
	end
	local gui = pg:FindFirstChild("Toasts")
	if not gui then
		gui = make("ScreenGui", { Name = "Toasts", ResetOnSpawn = false }, pg)
		local frame = make("Frame", {
			Name = "List",
			Size = UDim2.new(0.5, 0, 0.4, 0),
			Position = UDim2.new(0.25, 0, 0.08, 0),
			BackgroundTransparency = 1,
		}, gui)
		make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center }, frame)
	end
	local label = make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		Text = text,
		TextColor3 = color or Color3.new(1, 1, 1),
		TextStrokeTransparency = 0,
	}, gui.List)
	Debris:AddItem(label, 4)
end

local function announce(text, color)
	for _, p in ipairs(Players:GetPlayers()) do
		toast(p, text, color)
	end
end

-- A brainrot pirate: round fruit body, googly eyes, pirate hat, name tag. Body is the anchored root.
local function buildBrainrot(def)
	local rarity = RARITIES[def.rarity]
	local size = 2 + def.rarity * 0.6
	local model = make("Model", { Name = def.name })
	local body = part({
		Name = "Body",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * size,
		Color = def.color,
		Material = if def.rarity >= 5 then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		CanCollide = false,
	}, model)
	model.PrimaryPart = body
	local function attach(props, offset)
		props.Anchored, props.CanCollide, props.Massless = false, false, true
		local p = part(props, model)
		p.CFrame = body.CFrame * offset
		make("WeldConstraint", { Part0 = body, Part1 = p }, p)
		return p
	end
	attach({ Size = Vector3.new(size * 1.3, size * 0.15, size * 0.9), Color = Color3.new(0.1, 0.1, 0.1) }, CFrame.new(0, size * 0.45, 0))
	attach({ Size = Vector3.new(size * 0.8, size * 0.4, size * 0.6), Color = Color3.new(0.1, 0.1, 0.1) }, CFrame.new(0, size * 0.65, 0))
	attach({ Size = Vector3.new(size * 0.85, size * 0.08, size * 0.62), Color = rarity.color, Material = Enum.Material.Neon }, CFrame.new(0, size * 0.5, 0))
	for _, x in ipairs({ -0.2, 0.2 }) do
		attach({ Shape = Enum.PartType.Ball, Size = Vector3.one * size * 0.3, Color = Color3.new(1, 1, 1) }, CFrame.new(size * x, size * 0.12, -size * 0.4))
		attach({ Shape = Enum.PartType.Ball, Size = Vector3.one * size * 0.14, Color = Color3.new(0, 0, 0) }, CFrame.new(size * x, size * 0.12, -size * 0.53))
	end
	if def.rarity >= 4 then
		make("PointLight", { Color = rarity.color, Range = 14, Brightness = 3 }, body)
		make("Sparkles", { SparkleColor = rarity.color }, body)
	end
	local labels = billboard(body, size * 0.5 + 3, {
		{ def.name },
		{ rarity.name, rarity.color },
		{ "+" .. fmt(def.income) .. "/s", Color3.fromRGB(90, 255, 90) },
		{ "$" .. fmt(def.price), Color3.fromRGB(255, 220, 80) },
	})
	return model, body, labels
end

---------------------------------------------------------------- map

local map = make("Folder", { Name = "BrainrotPiratesMap" }, workspace)
workspace.Terrain:FillBlock(CFrame.new(0, -6, 0), Vector3.new(1200, 12, 1200), Enum.Material.Water)
part({ Name = "Island", Size = Vector3.new(380, 4, 200), Position = Vector3.new(0, -1, 0), Color = Color3.fromRGB(235, 210, 150), Material = Enum.Material.Sand }, map)
local LANE_START, LANE_END = Vector3.new(-175, 4, 0), Vector3.new(175, 4, 0)
part({ Name = "SeaLane", Size = Vector3.new(360, 0.4, 14), Position = Vector3.new(0, 1.2, 0), Color = Color3.fromRGB(40, 140, 255), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false }, map)
local laneFolder = make("Folder", { Name = "Lane" }, map)

local plots = {}
for i, x in ipairs({ -105, -35, 35, 105, -105, -35, 35, 105 }) do
	local side = if i <= 4 then 1 else -1 -- which side of the lane; +1 = +Z
	local center = Vector3.new(x, 1.5, 50 * side)
	local folder = make("Folder", { Name = "Ship" .. i }, map)
	part({ Name = "Deck", Size = Vector3.new(60, 1, 40), Position = center, Color = Color3.fromRGB(120, 75, 40), Material = Enum.Material.WoodPlanks }, folder)
	local function at(dx, dz, y)
		return center + Vector3.new(dx, y, dz * side)
	end
	-- railings on the three sides away from the lane
	part({ Size = Vector3.new(60, 3, 1), Position = at(0, 19.5, 2), Color = Color3.fromRGB(90, 55, 30), Material = Enum.Material.Wood }, folder)
	part({ Size = Vector3.new(1, 3, 40), Position = at(-29.5, 0, 2), Color = Color3.fromRGB(90, 55, 30), Material = Enum.Material.Wood }, folder)
	part({ Size = Vector3.new(1, 3, 40), Position = at(29.5, 0, 2), Color = Color3.fromRGB(90, 55, 30), Material = Enum.Material.Wood }, folder)
	local mast = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(28, 1.6, 1.6), CFrame = CFrame.new(at(-27, 17, 14)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(90, 55, 30), Material = Enum.Material.Wood }, folder)
	part({ Size = Vector3.new(0.4, 12, 6), Position = at(-27, 17, 16), Color = Color3.new(1, 1, 1), Material = Enum.Material.Fabric, CanCollide = false }, folder)
	local sign = billboard(mast, 16, { { "Empty Ship" } })[1]
	local lockPad = part({ Name = "LockButton", Size = Vector3.new(4, 1, 4), Position = at(24, -14, 1), Color = Color3.fromRGB(220, 40, 40), Material = Enum.Material.Neon }, folder)
	local lockLabel = billboard(lockPad, 3, { { "LOCK SHIP" } })[1]
	local pedestals = {}
	for row, dz in ipairs({ 4, 12 }) do
		for col, dx in ipairs({ -21, -7, 7, 21 }) do
			local top = at(dx, dz, 1.5)
			part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 5, 5), CFrame = CFrame.new(top - Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(200, 170, 60), Material = Enum.Material.Metal }, folder)
			pedestals[(row - 1) * 4 + col] = top
		end
	end
	plots[i] = {
		center = center,
		side = side,
		pedestals = pedestals,
		folder = folder,
		sign = sign,
		lockPad = lockPad,
		lockLabel = lockLabel,
		spawn = at(0, -8, 4),
		owner = nil,
	}
end

---------------------------------------------------------------- player state

local store
do
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, "BrainrotPirates_v1")
	store = ok and result or nil
	if not ok then
		warn("Saving disabled (publish the place and enable Studio API access): " .. tostring(result))
	end
end

local state = {} -- [player] = { plot, money, steals, slots = {name}, models = {model}, lockUntil, lockReadyAt, carry, loaded }

local function placeBrainrot(player, slot, name)
	local s = state[player]
	local def = BY_NAME[name]
	local model, body, labels = buildBrainrot(def)
	local top = s.plot.pedestals[slot]
	local size = body.Size.Y
	model:PivotTo(CFrame.lookAt(top + Vector3.new(0, size / 2, 0), top + Vector3.new(0, size / 2, -s.plot.side)))
	labels[4].Text = player.Name .. "'s"
	model.Parent = s.plot.folder
	s.slots[slot], s.models[slot] = name, model

	prompt(body, "Steal", Enum.KeyCode.E, 1.5).Triggered:Connect(function(thief)
		local ts = state[thief]
		if thief == player or not ts or state[player] ~= s or s.models[slot] ~= model then
			return
		end
		if ts.carry then
			return toast(thief, "You're already carrying a pirate!", Color3.fromRGB(255, 120, 120))
		end
		if s.lockUntil > os.clock() then
			return toast(thief, "That ship is LOCKED!", Color3.fromRGB(255, 120, 120))
		end
		if not freeSlot(ts.slots) then
			return toast(thief, "Your ship is full! Sell something first.", Color3.fromRGB(255, 120, 120))
		end
		local char = thief.Character
		local head = char and char:FindFirstChild("Head")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not head or not hum or hum.Health <= 0 then
			return
		end
		local visual = model:Clone()
		for _, d in ipairs(visual:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.Massless = false, false, true
			elseif d:IsA("ProximityPrompt") then
				d:Destroy()
			end
		end
		visual.PrimaryPart.CFrame = head.CFrame * CFrame.new(0, size / 2 + 1.5, 0)
		make("WeldConstraint", { Part0 = head, Part1 = visual.PrimaryPart }, visual.PrimaryPart)
		visual.Parent = char
		model.Parent = nil -- hidden until claimed or returned
		hum.WalkSpeed = CONFIG.CARRY_SPEED
		ts.carry = { victim = player, slot = slot, name = name, model = model, visual = visual }
		toast(thief, "Run back to your ship!", Color3.fromRGB(255, 220, 80))
		toast(player, "🚨 " .. thief.Name .. " IS STEALING YOUR " .. string.upper(name) .. "! SLAP THEM!", Color3.fromRGB(255, 60, 60))
	end)

	prompt(body, "Sell ($" .. fmt(def.price * CONFIG.SELL_RATE) .. ")", Enum.KeyCode.F, 0.6).Triggered:Connect(function(who)
		if who ~= player or s.models[slot] ~= model then
			return
		end
		s.money.Value += math.floor(def.price * CONFIG.SELL_RATE)
		s.slots[slot], s.models[slot] = nil, nil
		model:Destroy()
	end)
end

-- Ends a carry. claimed = thief reached home; otherwise the pirate goes back to its owner.
local function endCarry(thief, claimed)
	local ts = state[thief]
	local c = ts and ts.carry
	if not c then
		return
	end
	ts.carry = nil
	c.visual:Destroy()
	local hum = thief.Character and thief.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 16
	end
	local vs = state[c.victim]
	local stillThere = vs and vs.models[c.slot] == c.model
	local slot = claimed and freeSlot(ts.slots)
	if slot then
		if stillThere then
			vs.slots[c.slot], vs.models[c.slot] = nil, nil
			c.model:Destroy()
			toast(c.victim, thief.Name .. " stole your " .. c.name .. "! 💀", Color3.fromRGB(255, 60, 60))
		end
		placeBrainrot(thief, slot, c.name)
		ts.steals.Value += 1
		announce("🏴‍☠️ " .. thief.Name .. " STOLE " .. c.name .. "!", Color3.fromRGB(255, 220, 80))
	elseif stillThere then
		c.model.Parent = vs.plot.folder
		toast(c.victim, "Your " .. c.name .. " came back!", Color3.fromRGB(90, 255, 90))
		toast(thief, "You dropped it!", Color3.fromRGB(255, 120, 120))
	end
end

local function slap(player)
	local s = state[player]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not s or not root or os.clock() < (s.slapReadyAt or 0) then
		return
	end
	s.slapReadyAt = os.clock() + CONFIG.SLAP_COOLDOWN
	for _, other in ipairs(Players:GetPlayers()) do
		local oroot = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if oroot and (oroot.Position - root.Position).Magnitude <= CONFIG.SLAP_RANGE then
			local dir = (oroot.Position - root.Position) * Vector3.new(1, 0, 1)
			dir = if dir.Magnitude > 0 then dir.Unit else root.CFrame.LookVector
			-- a body mover replicates to the owning client, so the knockback works on client-owned characters
			local bv = make("BodyVelocity", { MaxForce = Vector3.one * 1e6, Velocity = dir * 70 + Vector3.new(0, 35, 0) }, oroot)
			Debris:AddItem(bv, 0.2)
			if state[other] and state[other].carry then
				endCarry(other, false)
				toast(player, "BONK! You made " .. other.Name .. " drop it!", Color3.fromRGB(90, 255, 90))
			end
		end
	end
end

local function giveOar(player)
	local tool = make("Tool", { Name = "Slap Oar", CanBeDropped = false, Grip = CFrame.new(0, -1.5, 0) })
	part({ Name = "Handle", Size = Vector3.new(0.4, 5, 0.4), Color = Color3.fromRGB(140, 90, 50), Material = Enum.Material.Wood, Anchored = false, CanCollide = false }, tool)
	tool.Activated:Connect(function()
		slap(player)
	end)
	tool.Parent = player:WaitForChild("Backpack")
end

local function save(player)
	local s = state[player]
	if not store or not s or not s.loaded then
		return -- never overwrite a save we failed to load
	end
	local names = {}
	for i = 1, CONFIG.SLOTS do
		if s.slots[i] then
			table.insert(names, s.slots[i]) -- slots mid-steal still belong to the owner
		end
	end
	local ok, err = pcall(store.SetAsync, store, "u_" .. player.UserId, { money = s.money.Value, steals = s.steals.Value, owned = names })
	if not ok then
		warn("Save failed for " .. player.Name .. ": " .. tostring(err))
	end
end

Players.PlayerAdded:Connect(function(player)
	local plot
	for _, p in ipairs(plots) do
		if not p.owner then
			plot = p
			break
		end
	end
	if not plot then
		return player:Kick("All 8 ships are taken, try another server!")
	end
	plot.owner = player
	plot.sign.Text = player.Name .. "'s Ship"

	local stats = make("Folder", { Name = "leaderstats" }, player)
	local s = {
		plot = plot,
		money = make("IntValue", { Name = "Berries", Value = CONFIG.START_MONEY }, stats),
		steals = make("IntValue", { Name = "Steals" }, stats),
		slots = {},
		models = {},
		lockUntil = 0,
		lockReadyAt = 0,
		loaded = store == nil,
	}
	state[player] = s

	local data
	if store then
		local ok, result = pcall(store.GetAsync, store, "u_" .. player.UserId)
		s.loaded, data = ok, ok and result or nil
		if not ok then
			toast(player, "Couldn't load your save, progress this session won't be saved.", Color3.fromRGB(255, 120, 120))
		end
	end
	if state[player] ~= s then
		return -- left while loading
	end
	if type(data) == "table" then
		s.money.Value = tonumber(data.money) or CONFIG.START_MONEY
		s.steals.Value = tonumber(data.steals) or 0
		for _, name in ipairs(type(data.owned) == "table" and data.owned or {}) do
			local slot = freeSlot(s.slots)
			if slot and BY_NAME[name] then
				placeBrainrot(player, slot, name)
			end
		end
	else
		placeBrainrot(player, 1, BRAINROTS[1].name) -- starter pirate
	end

	local function onCharacter(char)
		char:WaitForChild("HumanoidRootPart")
		task.wait()
		char:PivotTo(CFrame.new(plot.spawn))
		giveOar(player)
		char:WaitForChild("Humanoid").Died:Connect(function()
			endCarry(player, false)
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	toast(player, "Welcome aboard! Buy pirates on the Sea Lane, steal from rivals, defend your ship!", Color3.fromRGB(255, 220, 80))
end)

Players.PlayerRemoving:Connect(function(player)
	local s = state[player]
	if not s then
		return
	end
	endCarry(player, false)
	save(player)
	state[player] = nil
	for _, m in pairs(s.models) do
		m:Destroy()
	end
	s.plot.owner = nil
	s.plot.sign.Text = "Empty Ship"
	s.plot.lockLabel.Text = "LOCK SHIP"
end)

game:BindToClose(function()
	for player in pairs(state) do
		save(player)
	end
end)

-- lock buttons
for _, plot in ipairs(plots) do
	local p = prompt(plot.lockPad, "Lock Ship (" .. CONFIG.LOCK_TIME .. "s)", Enum.KeyCode.E, 0)
	p.ObjectText = "Lock"
	p.Triggered:Connect(function(player)
		local s = state[player]
		if plot.owner ~= player or not s then
			return
		end
		if os.clock() < s.lockReadyAt then
			return toast(player, "Lock recharging...", Color3.fromRGB(255, 120, 120))
		end
		s.lockUntil = os.clock() + CONFIG.LOCK_TIME
		s.lockReadyAt = s.lockUntil + CONFIG.LOCK_COOLDOWN
		toast(player, "🔒 Ship locked!", Color3.fromRGB(90, 255, 90))
	end)
end

---------------------------------------------------------------- Sea Lane spawner

task.spawn(function()
	local rng = Random.new()
	while true do
		local def = rollBrainrot(rng)
		local model, body, labels = buildBrainrot(def)
		model:PivotTo(CFrame.lookAt(LANE_START + Vector3.new(0, body.Size.Y / 2 - 2, 0), LANE_END))
		model.Parent = laneFolder
		labels[4].Text = "BUY $" .. fmt(def.price)
		local tween = TweenService:Create(body, TweenInfo.new(CONFIG.LANE_TIME, Enum.EasingStyle.Linear), { CFrame = body.CFrame + (LANE_END - LANE_START) })
		tween.Completed:Connect(function()
			model:Destroy()
		end)
		tween:Play()
		prompt(body, "Buy $" .. fmt(def.price), Enum.KeyCode.E, 0).Triggered:Connect(function(player)
			local s = state[player]
			if not s or not model.Parent then
				return
			end
			if s.money.Value < def.price then
				return toast(player, "Not enough Berries!", Color3.fromRGB(255, 120, 120))
			end
			local slot = freeSlot(s.slots)
			if not slot then
				return toast(player, "Your ship is full! Sell something first.", Color3.fromRGB(255, 120, 120))
			end
			s.money.Value -= def.price
			tween:Cancel()
			model:Destroy()
			placeBrainrot(player, slot, def.name)
			if def.rarity >= 4 then
				announce(player.Name .. " bought a " .. RARITIES[def.rarity].name .. " " .. def.name .. "!", RARITIES[def.rarity].color)
			end
		end)
		if def.rarity >= 5 then
			announce("‼️ A " .. string.upper(RARITIES[def.rarity].name) .. " " .. def.name .. " IS ON THE SEA LANE ‼️", RARITIES[def.rarity].color)
		end
		task.wait(CONFIG.SPAWN_EVERY)
	end
end)

---------------------------------------------------------------- game tick: income, claims, locks, autosave

local seconds = 0
while true do
	task.wait(1)
	seconds += 1
	local now = os.clock()
	for player, s in pairs(state) do
		local income = 0
		for i, name in pairs(s.slots) do
			if s.models[i] and s.models[i].Parent then -- pirates mid-steal don't earn
				income += BY_NAME[name].income
			end
		end
		s.money.Value += income

		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and s.carry and inPlot(root.Position, s.plot) then
			endCarry(player, true)
		end

		local locked = s.lockUntil > now
		s.plot.lockLabel.Text = if locked then "🔒 LOCKED " .. math.ceil(s.lockUntil - now) .. "s"
			elseif now < s.lockReadyAt then "Recharging " .. math.ceil(s.lockReadyAt - now) .. "s"
			else "LOCK SHIP"
		if locked then
			for _, other in ipairs(Players:GetPlayers()) do
				local oroot = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
				if oroot and inPlot(oroot.Position, s.plot) then
					other.Character:PivotTo(CFrame.new(s.plot.center.X, 5, s.plot.center.Z - 26 * s.plot.side))
					toast(other, "That ship is locked!", Color3.fromRGB(255, 120, 120))
				end
			end
		end
	end
	if seconds % 60 == 0 then
		for player in pairs(state) do
			task.spawn(save, player)
		end
	end
end
