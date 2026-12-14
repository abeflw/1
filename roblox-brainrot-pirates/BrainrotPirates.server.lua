-- Brainrot Pirates: Grand Heist
-- One Script that builds and runs the whole game: map, characters, UI, saving.
-- Loop: buy brainrot pirates off the Sea Lane -> they earn Berries on your ship -> steal rivals'
-- pirates (hold E) and carry them home -> slap thieves with your Oar -> rebirth for an income boost.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")

local CONFIG = {
	START_MONEY = 100,
	SPAWN_EVERY = 2.5, -- seconds between Sea Lane spawns
	LANE_TIME = 30, -- seconds for a pirate to cross the lane
	SLOTS = 8, -- pedestals per ship
	LOCK_TIME = 45, -- plus the Iron Hull upgrade
	LOCK_COOLDOWN = 30, -- after a lock ends
	WALK_SPEED = 16, -- plus the Sea Legs upgrade
	CARRY_SPEED = 11,
	SLAP_RANGE = 9,
	SLAP_COOLDOWN = 1,
	SELL_RATE = 0.5,
	REBIRTH_COST = 1000000, -- times (rebirths + 1)
	REBIRTH_BONUS = 0.5, -- income multiplier gained per rebirth
	PROMPT_SLACK = 18, -- server-side max distance for prompts (anti-exploit, allows for lag)
}

local RARITIES = {
	{ name = "Common", color = Color3.fromRGB(210, 210, 210), weight = 55 },
	{ name = "Rare", color = Color3.fromRGB(70, 150, 255), weight = 26 },
	{ name = "Epic", color = Color3.fromRGB(180, 80, 255), weight = 12 },
	{ name = "Legendary", color = Color3.fromRGB(255, 190, 30), weight = 5.5 },
	{ name = "Mythic", color = Color3.fromRGB(255, 50, 80), weight = 1.3 },
	{ name = "Sea Emperor", color = Color3.fromRGB(0, 255, 200), weight = 0.2 },
}

-- hat: tricorn | bandana | straw | crown; item: sword | eyepatch | nil
local BRAINROTS = {
	{ name = "Ciambella Salvagente", rarity = 1, price = 25, income = 1, color = Color3.fromRGB(255, 120, 90), hat = "straw" },
	{ name = "Barilotto Rumino", rarity = 1, price = 60, income = 2, color = Color3.fromRGB(150, 95, 45), hat = "bandana", item = "eyepatch" },
	{ name = "Pappagallo Spadino", rarity = 1, price = 120, income = 4, color = Color3.fromRGB(60, 200, 80), hat = "tricorn", item = "sword" },
	{ name = "Granchio Cannoncino", rarity = 2, price = 400, income = 11, color = Color3.fromRGB(230, 80, 50), hat = "bandana" },
	{ name = "Polpo Cannone", rarity = 2, price = 750, income = 19, color = Color3.fromRGB(200, 90, 200), hat = "tricorn", item = "eyepatch" },
	{ name = "Meduso Disco", rarity = 2, price = 1100, income = 26, color = Color3.fromRGB(120, 220, 255), hat = "straw" },
	{ name = "Capitan Bananone", rarity = 3, price = 2500, income = 55, color = Color3.fromRGB(255, 225, 50), hat = "tricorn", item = "sword" },
	{ name = "Ammiraglio Mozzarella", rarity = 3, price = 4500, income = 90, color = Color3.fromRGB(250, 250, 235), hat = "tricorn" },
	{ name = "Squalo Sombrerito", rarity = 3, price = 7000, income = 130, color = Color3.fromRGB(110, 130, 160), hat = "straw", item = "sword" },
	{ name = "Teschio Tuttifrutti", rarity = 4, price = 15000, income = 260, color = Color3.fromRGB(240, 240, 240), hat = "bandana", item = "sword" },
	{ name = "Gommolino Elastico", rarity = 4, price = 28000, income = 450, color = Color3.fromRGB(255, 120, 160), hat = "straw" },
	{ name = "Kraken Cappuccino", rarity = 4, price = 45000, income = 700, color = Color3.fromRGB(140, 90, 60), hat = "tricorn", item = "eyepatch" },
	{ name = "Re dei Mari Spaghettone", rarity = 5, price = 120000, income = 1600, color = Color3.fromRGB(255, 160, 40), hat = "crown", item = "sword" },
	{ name = "Ancorino Skibidino", rarity = 5, price = 200000, income = 2500, color = Color3.fromRGB(70, 70, 90), hat = "tricorn", item = "eyepatch" },
	{ name = "Fruttone del Diavolo Supremo", rarity = 6, price = 2000000, income = 20000, color = Color3.fromRGB(120, 0, 200), hat = "crown", item = "sword" },
}

-- Upgrades bought on your ship's pads. Kept through rebirths.
local UPGRADES = {
	{ id = "speed", name = "Sea Legs", desc = "+2 run speed", base = 400, max = 10, color = Color3.fromRGB(60, 200, 255) },
	{ id = "income", name = "Golden Treasury", desc = "+25% Berries", base = 1000, max = 20, color = Color3.fromRGB(255, 210, 60) },
	{ id = "lock", name = "Iron Hull", desc = "+10s lock time", base = 2500, max = 5, color = Color3.fromRGB(200, 200, 215) },
}

-- Sounds built into every Roblox client, so they load without uploading anything.
-- Swap any id for a Creator Store sound ("rbxassetid://123") to customise.
local SOUNDS = {
	buy = { "rbxasset://sounds/electronicpingshort.wav", 1.3 },
	sell = { "rbxasset://sounds/electronicpingshort.wav", 0.9 },
	upgrade = { "rbxasset://sounds/electronicpingshort.wav", 1.8 },
	rebirth = { "rbxasset://sounds/electronicpingshort.wav", 2.2, 1 },
	swing = { "rbxasset://sounds/swordlunge.wav", 1.2 },
	hit = { "rbxasset://sounds/swordslash.wav", 1.5, 1 },
	grab = { "rbxasset://sounds/unsheath.wav", 1 },
	alarm = { "rbxasset://sounds/electronicpingshort.wav", 0.5, 1 },
	claim = { "rbxasset://sounds/electronicpingshort.wav", 1.6, 1 },
	robbed = { "rbxasset://sounds/uuhhh.mp3", 1, 1 },
	lock = { "rbxasset://sounds/action_jump_land.mp3", 0.6, 1 },
	splash = { "rbxasset://sounds/impact_water.mp3", 1, 0.5 },
	mythic = { "rbxasset://sounds/electronicpingshort.wav", 0.7, 1 },
	deny = { "rbxasset://sounds/electronicpingshort.wav", 0.35, 0.6 },
}

-- Pirate Market (end of the Sea Lane). robux = a Developer Product id from Creator Hub to also sell
-- the item for Robux; 0 = Berries only. Chest odds are per rarity: Common..Sea Emperor.
local SHOP = {
	{ id = "speed", name = "Speed Rum", desc = "+10 run speed for 3 min", price = 2000, color = Color3.fromRGB(60, 220, 255), boost = 180, robux = 0 },
	{ id = "cash", name = "Double Doubloons", desc = "x2 Berries for 3 min", price = 5000, color = Color3.fromRGB(255, 215, 60), boost = 180, robux = 0 },
	{ id = "chest1", name = "Wooden Chest", desc = "60% Common • 30% Rare • 10% Epic", price = 800, color = Color3.fromRGB(150, 95, 45), odds = { 60, 30, 10, 0, 0, 0 }, robux = 0 },
	{ id = "chest2", name = "Golden Chest", desc = "50% Rare • 38% Epic • 12% Legendary", price = 12000, color = Color3.fromRGB(255, 200, 40), odds = { 0, 50, 38, 12, 0, 0 }, robux = 0 },
	{ id = "chest3", name = "Cursed Chest", desc = "Epic+ • 11% Mythic • 1% SEA EMPEROR", price = 100000, color = Color3.fromRGB(150, 40, 255), odds = { 0, 0, 50, 38, 11, 1 }, robux = 0 },
}

local BY_NAME = {}
for _, def in ipairs(BRAINROTS) do
	BY_NAME[def.name] = def
end

---------------------------------------------------------------- pure helpers

local function fmt(n)
	for _, s in ipairs({ { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }) do
		if n >= s[1] then
			return string.format("%.1f%s", n / s[1], s[2])
		end
	end
	return tostring(math.floor(n))
end

-- odds: optional per-rarity weights (chests); defaults to the Sea Lane weights
local function rollBrainrot(rng, odds)
	local total = 0
	for i, r in ipairs(RARITIES) do
		total += odds and odds[i] or r.weight
	end
	local pick, rarity = rng:NextNumber() * total, #RARITIES
	for i, r in ipairs(RARITIES) do
		local w = odds and odds[i] or r.weight
		pick -= w
		if pick <= 0 and w > 0 then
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

local function multiplier(rebirths)
	return 1 + rebirths * CONFIG.REBIRTH_BONUS
end

local function rebirthCost(rebirths)
	return CONFIG.REBIRTH_COST * (rebirths + 1)
end

local function upgradeCost(u, level)
	return math.floor(u.base * 2.2 ^ level)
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
		for _, item in ipairs(SHOP) do
			if item.odds then
				local def = rollBrainrot(rng, item.odds)
				assert(item.odds[def.rarity] > 0, "chest rolled an impossible rarity")
			end
		end
	end
	assert(freeSlot({ "a", nil, "b" }) == 2 and freeSlot({}) == 1)
	assert(fmt(1500) == "1.5K" and fmt(42) == "42" and fmt(2e6) == "2.0M")
	assert(inPlot(Vector3.new(29, 0, 0), { center = Vector3.zero }) and not inPlot(Vector3.new(0, 0, 21), { center = Vector3.zero }))
	assert(multiplier(2) == 2 and rebirthCost(0) == CONFIG.REBIRTH_COST)
	assert(upgradeCost(UPGRADES[1], 0) == 400 and upgradeCost(UPGRADES[1], 1) == 880)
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

local function billboard(adornee, offsetY, lines, width)
	local gui = make("BillboardGui", {
		Size = UDim2.fromOffset(width or 220, 22 * #lines),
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

local function prompt(parent, action, objectText, key, hold)
	return make("ProximityPrompt", {
		ActionText = action,
		ObjectText = objectText,
		KeyboardKeyCode = key,
		HoldDuration = hold,
		MaxActivationDistance = 10,
		RequiresLineOfSight = false,
	}, parent)
end

-- Prompts fire on the server, but exploiters can fire them from anywhere: re-check the distance.
local function near(player, target)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - target.Position).Magnitude <= CONFIG.PROMPT_SLACK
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
			Size = UDim2.new(0.6, 0, 0.4, 0),
			Position = UDim2.new(0.2, 0, 0.08, 0),
			BackgroundTransparency = 1,
		}, gui)
		make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center }, frame)
	end
	local label = make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 34),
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

-- target = a Player (2D sound only they hear) or a part (3D sound in the world)
local function sfx(target, name)
	local d = SOUNDS[name]
	local parent = if target:IsA("Player") then target:FindFirstChild("PlayerGui") else target
	if not parent then
		return
	end
	local snd = make("Sound", { SoundId = d[1], PlaybackSpeed = d[2], Volume = d[3] or 0.7, RollOffMaxDistance = 150 }, parent)
	snd:Play()
	Debris:AddItem(snd, 5)
end

local function burst(pos, color, count, speed)
	local p = make("Part", { Size = Vector3.one, Position = pos, Anchored = true, Transparency = 1, CanCollide = false, CanQuery = false })
	p.Parent = workspace
	local e = make("ParticleEmitter", {
		Color = ColorSequence.new(color),
		LightEmission = 0.8,
		Lifetime = NumberRange.new(0.6, 1.3),
		Speed = NumberRange.new((speed or 20) * 0.5, speed or 20),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -35, 0),
		Size = NumberSequence.new(0.9, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-200, 200),
		Rate = 0,
	}, p)
	e:Emit(count)
	Debris:AddItem(p, 2)
end

-- floating "+$100" style text that rises and fades
local function popText(adornee, text, color)
	local gui = make("BillboardGui", { Size = UDim2.fromOffset(200, 40), StudsOffset = Vector3.new(0, 3, 0), AlwaysOnTop = true, Adornee = adornee }, adornee)
	local label = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		Text = text,
		TextColor3 = color,
		TextStrokeTransparency = 0,
	}, gui)
	TweenService:Create(gui, TweenInfo.new(1.2), { StudsOffset = Vector3.new(0, 8, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(gui, 1.3)
end

local RED, GREEN, GOLD = Color3.fromRGB(255, 90, 90), Color3.fromRGB(90, 255, 90), Color3.fromRGB(255, 220, 80)
local BLACK, WOOD = Color3.fromRGB(25, 25, 25), Color3.fromRGB(110, 70, 38)

---------------------------------------------------------------- brainrot pirate characters

-- Round fruit body with googly eyes, grin, stubby limbs, a hat and maybe a sword or eyepatch.
-- Body is the anchored root; everything else is welded to it. Returns model, body, labels, lift
-- (lift = distance from body center down to the soles, for standing it on things).
local function buildBrainrot(def)
	local rarity = RARITIES[def.rarity]
	local s = 2 + def.rarity * 0.6
	local model = make("Model", { Name = def.name })
	local body = part({
		Name = "Body",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * s,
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
	local dark = def.color:Lerp(Color3.new(0, 0, 0), 0.45)
	local disc = CFrame.Angles(0, 0, math.rad(90)) -- turns a Cylinder upright into a flat disc

	for _, x in ipairs({ -1, 1 }) do
		attach({ Size = Vector3.new(s * 0.18, s * 0.45, s * 0.18), Color = dark }, CFrame.new(x * s * 0.2, -s * 0.55, 0))
		attach({ Size = Vector3.new(s * 0.26, s * 0.1, s * 0.34), Color = Color3.fromRGB(45, 30, 20) }, CFrame.new(x * s * 0.2, -s * 0.75, -s * 0.05))
		attach({ Size = Vector3.new(s * 0.4, s * 0.14, s * 0.14), Color = dark }, CFrame.new(x * s * 0.62, -s * 0.05, 0))
	end
	for i, x in ipairs({ -0.2, 0.2 }) do
		if def.item == "eyepatch" and i == 1 then
			attach({ Size = Vector3.new(s * 0.3, s * 0.3, s * 0.08), Color = BLACK }, CFrame.new(s * x, s * 0.12, -s * 0.46))
		else
			attach({ Shape = Enum.PartType.Ball, Size = Vector3.one * s * 0.3, Color = Color3.new(1, 1, 1) }, CFrame.new(s * x, s * 0.12, -s * 0.4))
			attach({ Shape = Enum.PartType.Ball, Size = Vector3.one * s * 0.14, Color = BLACK }, CFrame.new(s * x, s * 0.12, -s * 0.53))
		end
	end
	attach({ Size = Vector3.new(s * 0.35, s * 0.06, s * 0.05), Color = dark }, CFrame.new(0, -s * 0.15, -s * 0.47))

	if def.hat == "tricorn" then
		attach({ Size = Vector3.new(s * 1.3, s * 0.15, s * 0.9), Color = BLACK }, CFrame.new(0, s * 0.45, 0))
		attach({ Size = Vector3.new(s * 0.8, s * 0.4, s * 0.6), Color = BLACK }, CFrame.new(0, s * 0.65, 0))
		attach({ Size = Vector3.new(s * 0.85, s * 0.08, s * 0.62), Color = rarity.color, Material = Enum.Material.Neon }, CFrame.new(0, s * 0.5, 0))
	elseif def.hat == "bandana" then
		attach({ Size = Vector3.new(s * 0.9, s * 0.22, s * 0.9), Color = Color3.fromRGB(200, 30, 30) }, CFrame.new(0, s * 0.32, 0))
		attach({ Size = Vector3.new(s * 0.15, s * 0.15, s * 0.3), Color = Color3.fromRGB(200, 30, 30) }, CFrame.new(0, s * 0.32, s * 0.5))
	elseif def.hat == "straw" then
		local straw = Color3.fromRGB(235, 200, 110)
		attach({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(s * 0.08, s * 1.5, s * 1.5), Color = straw, Material = Enum.Material.Fabric }, CFrame.new(0, s * 0.42, 0) * disc)
		attach({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(s * 0.35, s * 0.75, s * 0.75), Color = straw, Material = Enum.Material.Fabric }, CFrame.new(0, s * 0.6, 0) * disc)
		attach({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(s * 0.1, s * 0.77, s * 0.77), Color = Color3.fromRGB(210, 30, 30) }, CFrame.new(0, s * 0.5, 0) * disc)
	elseif def.hat == "crown" then
		attach({ Size = Vector3.new(s * 0.7, s * 0.3, s * 0.7), Color = GOLD, Material = Enum.Material.Neon }, CFrame.new(0, s * 0.55, 0))
		for _, c in ipairs({ { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }) do
			attach({ Size = Vector3.one * s * 0.14, Color = GOLD, Material = Enum.Material.Neon }, CFrame.new(c[1] * s * 0.28, s * 0.76, c[2] * s * 0.28))
		end
	end
	if def.item == "sword" then
		attach({ Size = Vector3.new(s * 0.07, s * 0.9, s * 0.14), Color = Color3.fromRGB(200, 205, 215), Material = Enum.Material.Metal }, CFrame.new(s * 0.85, s * 0.4, 0))
		attach({ Size = Vector3.new(s * 0.1, s * 0.06, s * 0.35), Color = GOLD, Material = Enum.Material.Metal }, CFrame.new(s * 0.85, -s * 0.05, 0))
	end

	if def.rarity >= 4 then
		make("PointLight", { Color = rarity.color, Range = 14, Brightness = 3 }, body)
		make("Sparkles", { SparkleColor = rarity.color }, body)
	end
	if def.rarity >= 6 then
		make("Fire", { Color = rarity.color, SecondaryColor = Color3.fromRGB(120, 0, 200), Size = s, Heat = 4 }, body)
	end
	local labels = billboard(body, s * 0.9 + 2.5, {
		{ def.name },
		{ rarity.name, rarity.color },
		{ "+" .. fmt(def.income) .. "/s", GREEN },
		{ "$" .. fmt(def.price), GOLD },
	})
	return model, body, labels, s * 0.8
end

---------------------------------------------------------------- map

Lighting.ClockTime = 14.5
Lighting.Brightness = 2.5
Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 170)
make("Atmosphere", { Density = 0.25, Haze = 1, Color = Color3.fromRGB(200, 230, 255) }, Lighting)

local map = make("Folder", { Name = "BrainrotPiratesMap" }, workspace)
workspace.Terrain:FillBlock(CFrame.new(0, -6, 0), Vector3.new(1200, 12, 1200), Enum.Material.Water)
part({ Name = "Island", Size = Vector3.new(460, 4, 200), Position = Vector3.new(0, -1, 0), Color = Color3.fromRGB(235, 210, 150), Material = Enum.Material.Sand }, map)
local LANE_START, LANE_END = Vector3.new(-175, 1.4, 0), Vector3.new(175, 1.4, 0)
part({ Name = "SeaLane", Size = Vector3.new(360, 0.4, 14), Position = Vector3.new(0, 1.2, 0), Color = Color3.fromRGB(40, 140, 255), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false }, map)
local laneFolder = make("Folder", { Name = "Lane" }, map)

-- "Sea Lane" arch over the middle of the lane
for _, z in ipairs({ -9, 9 }) do
	part({ Size = Vector3.new(2, 18, 2), Position = Vector3.new(0, 10, z), Color = WOOD, Material = Enum.Material.Wood }, map)
end
local arch = part({ Size = Vector3.new(2.5, 2.5, 21), Position = Vector3.new(0, 19, 0), Color = WOOD, Material = Enum.Material.Wood }, map)
billboard(arch, 3, { { "⚓ THE SEA LANE ⚓", GOLD }, { "Buy brainrot pirates here!" } }, 320)

local function palm(x, z)
	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(14, 1.4, 1.4), CFrame = CFrame.new(x, 8, z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(130, 90, 50), Material = Enum.Material.Wood }, map)
	for k = 0, 4 do
		part({ Size = Vector3.new(1.6, 0.3, 8), CFrame = CFrame.new(x, 15, z) * CFrame.Angles(0, math.rad(k * 72), 0) * CFrame.new(0, -0.8, 3.6) * CFrame.Angles(math.rad(-22), 0, 0), Color = Color3.fromRGB(50, 160, 60), Material = Enum.Material.Grass, CanCollide = false }, map)
	end
	part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.4, Position = Vector3.new(x + 0.8, 14, z), Color = Color3.fromRGB(100, 70, 40) }, map)
end
local function chest(x, z)
	part({ Size = Vector3.new(4, 2.5, 3), Position = Vector3.new(x, 2.25, z), Color = WOOD, Material = Enum.Material.Wood }, map)
	part({ Size = Vector3.new(4.2, 0.6, 3.2), Position = Vector3.new(x, 3.6, z), Color = GOLD, Material = Enum.Material.Neon }, map)
end
for _, x in ipairs({ -160, -70, 0, 70, 160 }) do
	palm(x, 85)
	palm(x, -85)
end
for _, x in ipairs({ -172, 172 }) do
	palm(x, 40)
	palm(x, -40)
	chest(x, 14)
	chest(x, -14)
end

-- lighthouse on the far corner of the island
for k = 0, 3 do
	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(6, 7 - k, 7 - k), CFrame = CFrame.new(-176, 4 + k * 6, -78) * CFrame.Angles(0, 0, math.rad(90)), Color = if k % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromRGB(220, 40, 40), Material = Enum.Material.Concrete }, map)
end
local beacon = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 4, Position = Vector3.new(-176, 28, -78), Color = Color3.fromRGB(255, 240, 150), Material = Enum.Material.Neon }, map)
make("PointLight", { Range = 60, Brightness = 4, Color = Color3.fromRGB(255, 230, 150) }, beacon)

-- Pirate Market: a striped-awning stall past the end of the Sea Lane
local shopStands = {}
do
	local mx = 200
	part({ Size = Vector3.new(30, 1, 56), Position = Vector3.new(mx, 1.5, 0), Color = Color3.fromRGB(150, 100, 55), Material = Enum.Material.WoodPlanks }, map)
	for _, c in ipairs({ { -14, -27 }, { -14, 27 }, { 14, -27 }, { 14, 27 } }) do
		part({ Size = Vector3.new(1.5, 14, 1.5), Position = Vector3.new(mx + c[1], 9, c[2]), Color = WOOD, Material = Enum.Material.Wood }, map)
	end
	for k = 0, 6 do
		part({ Size = Vector3.new(32, 0.6, 8.3), Position = Vector3.new(mx, 16.3, -25 + k * 8.3), Color = if k % 2 == 0 then Color3.fromRGB(220, 40, 40) else Color3.new(1, 1, 1), Material = Enum.Material.Fabric }, map)
	end
	local signPart = part({ Size = Vector3.new(1, 4, 24), Position = Vector3.new(mx - 15, 19, 0), Color = WOOD, Material = Enum.Material.Wood }, map)
	billboard(signPart, 3, { { "🛒 PIRATE MARKET", GOLD }, { "Boosts & Treasure Chests" } }, 320)
	for k, item in ipairs(SHOP) do
		local z = -20 + (k - 1) * 10
		part({ Size = Vector3.new(5, 3, 5), Position = Vector3.new(mx - 4, 3.5, z), Color = WOOD, Material = Enum.Material.Wood }, map)
		local icon
		if item.odds then
			local material = ({ chest1 = Enum.Material.Wood, chest2 = Enum.Material.Metal, chest3 = Enum.Material.Neon })[item.id]
			icon = part({ Size = Vector3.new(3, 2, 2.2), Position = Vector3.new(mx - 4, 6, z), Color = item.color, Material = material }, map)
			part({ Size = Vector3.new(3.2, 0.5, 2.4), Position = Vector3.new(mx - 4, 7.25, z), Color = GOLD, Material = Enum.Material.Metal }, map)
		else
			icon = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.4, 1.6, 1.6), CFrame = CFrame.new(mx - 4, 6.2, z) * CFrame.Angles(0, 0, math.rad(90)), Color = item.color, Material = Enum.Material.Glass, Transparency = 0.2 }, map)
			part({ Size = Vector3.new(0.6, 0.8, 0.6), Position = Vector3.new(mx - 4, 7.8, z), Color = WOOD }, map)
		end
		make("PointLight", { Color = item.color, Range = 10, Brightness = 2 }, icon)
		billboard(icon, 3.5, { { item.name, item.color }, { item.desc }, { "$" .. fmt(item.price), GOLD } }, 280)
		shopStands[item.id] = icon
	end
end

local plots = {}
for i, x in ipairs({ -105, -35, 35, 105, -105, -35, 35, 105 }) do
	local side = if i <= 4 then 1 else -1 -- which side of the lane; +1 = +Z
	local center = Vector3.new(x, 1.5, 50 * side)
	local folder = make("Folder", { Name = "Ship" .. i }, map)
	local function at(dx, dz, y)
		return center + Vector3.new(dx, y, dz * side)
	end
	part({ Name = "Deck", Size = Vector3.new(60, 1, 40), Position = center, Color = Color3.fromRGB(150, 100, 55), Material = Enum.Material.WoodPlanks }, folder)
	-- hull walls on the three sides away from the lane, with gold trim
	for _, w in ipairs({ { 0, 19.5, 60, 1 }, { -29.5, 0, 1, 40 }, { 29.5, 0, 1, 40 } }) do
		part({ Size = Vector3.new(w[3], 3, w[4]), Position = at(w[1], w[2], 2), Color = WOOD, Material = Enum.Material.Wood }, folder)
		part({ Size = Vector3.new(w[3] + 0.2, 0.4, w[4] + 0.2), Position = at(w[1], w[2], 3.6), Color = GOLD, Material = Enum.Material.Metal }, folder)
	end
	-- cannons poking over the back wall
	for _, dx in ipairs({ -12, 12 }) do
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(5, 1.6, 1.6), CFrame = CFrame.new(at(dx, 20, 3)) * CFrame.Angles(0, math.rad(90), 0), Color = BLACK, Material = Enum.Material.Metal }, folder)
	end
	local mast = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(28, 1.6, 1.6), CFrame = CFrame.new(at(-27, 17, 14)) * CFrame.Angles(0, 0, math.rad(90)), Color = WOOD, Material = Enum.Material.Wood }, folder)
	part({ Size = Vector3.new(0.4, 12, 8), Position = at(-27, 16, 16), Color = Color3.fromRGB(245, 240, 225), Material = Enum.Material.Fabric, CanCollide = false }, folder)
	part({ Size = Vector3.new(0.2, 3, 4.5), Position = at(-27, 17, 28.5), Color = BLACK, CanCollide = false }, folder) -- jolly roger flag
	local sign = billboard(mast, 16, { { "Empty Ship" } }, 260)[1]
	local lockPad = part({ Name = "LockButton", Size = Vector3.new(4, 1, 4), Position = at(24, -14, 1), Color = Color3.fromRGB(220, 40, 40), Material = Enum.Material.Neon }, folder)
	local lockLabel = billboard(lockPad, 3, { { "LOCK SHIP" } })[1]
	local rebirthPad = part({ Name = "RebirthButton", Size = Vector3.new(4, 1, 4), Position = at(-24, -14, 1), Color = Color3.fromRGB(170, 60, 255), Material = Enum.Material.Neon }, folder)
	billboard(rebirthPad, 3, { { "REBIRTH", Color3.fromRGB(220, 170, 255) } })
	local upgradePads = {}
	for k, u in ipairs(UPGRADES) do
		local pad = part({ Name = "Upgrade_" .. u.id, Size = Vector3.new(4, 1, 4), Position = at(-14 + (k - 1) * 14, -15, 1), Color = u.color, Material = Enum.Material.Neon }, folder)
		upgradePads[u.id] = { pad = pad, label = billboard(pad, 3.5, { { u.name, u.color }, { u.desc } }) }
	end
	local shield = part({ Name = "Shield", Size = Vector3.new(60, 16, 40), Position = at(0, 0, 8), Color = Color3.fromRGB(255, 60, 60), Material = Enum.Material.ForceField, Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false }, folder)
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
		rebirthPad = rebirthPad,
		shield = shield,
		upgradePads = upgradePads,
		spawn = at(0, -5, 4),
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

-- [player] = { plot, money, steals, rebirths, upg = {id = level}, slots = {name}, models = {model}, lockUntil, lockReadyAt, carry, loaded, hud }
local state = {}

local function applySpeed(player)
	local s = state[player]
	local hum = s and player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		local rum = if (s.boosts.speed or 0) > time() then 10 else 0
		hum.WalkSpeed = (if s.carry then CONFIG.CARRY_SPEED else CONFIG.WALK_SPEED) + 2 * s.upg.speed + rum
	end
end

local function placeBrainrot(player, slot, name)
	local s = state[player]
	local def = BY_NAME[name]
	local model, body, labels, lift = buildBrainrot(def)
	local top = s.plot.pedestals[slot]
	model:PivotTo(CFrame.lookAt(top + Vector3.new(0, lift, 0), top + Vector3.new(0, lift, -s.plot.side)))
	labels[4].Text = player.Name .. "'s"
	model.Parent = s.plot.folder
	s.slots[slot], s.models[slot] = name, model

	prompt(body, "Steal", name, Enum.KeyCode.E, 1.5).Triggered:Connect(function(thief)
		local ts = state[thief]
		if thief == player or not ts or state[player] ~= s or s.models[slot] ~= model or not near(thief, body) then
			return
		end
		if ts.carry then
			return toast(thief, "You're already carrying a pirate!", RED)
		end
		if s.lockUntil > time() then
			sfx(thief, "deny")
			return toast(thief, "That ship is LOCKED!", RED)
		end
		if not freeSlot(ts.slots) then
			return toast(thief, "Your ship is full! Sell something first.", RED)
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
		visual.PrimaryPart.CFrame = head.CFrame * CFrame.new(0, lift + 1.5, 0)
		make("WeldConstraint", { Part0 = head, Part1 = visual.PrimaryPart }, visual.PrimaryPart)
		visual.Parent = char
		local glow = make("Highlight", { FillColor = Color3.fromRGB(255, 0, 0), OutlineColor = GOLD, FillTransparency = 0.6 }, char)
		model.Parent = nil -- hidden until claimed or returned
		ts.carry = { victim = player, slot = slot, name = name, model = model, visual = visual, glow = glow }
		applySpeed(thief)
		sfx(head, "grab")
		burst(body.Position, RED, 25)
		for k = 0, 2 do
			task.delay(k * 0.35, sfx, player, "alarm")
		end
		toast(thief, "Run back to your ship!", GOLD)
		toast(player, "🚨 " .. thief.Name .. " IS STEALING YOUR " .. string.upper(name) .. "! SLAP THEM!", RED)
	end)

	prompt(body, "Sell $" .. fmt(def.price * CONFIG.SELL_RATE), "Your " .. name, Enum.KeyCode.F, 0.6).Triggered:Connect(function(who)
		if who ~= player or s.models[slot] ~= model or not near(who, body) then
			return
		end
		local gain = math.floor(def.price * CONFIG.SELL_RATE)
		s.money.Value += gain
		s.slots[slot], s.models[slot] = nil, nil
		sfx(who, "sell")
		burst(body.Position, GREEN, 30)
		model:Destroy()
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if root then
			popText(root, "+$" .. fmt(gain), GREEN)
		end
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
	local root = thief.Character and thief.Character:FindFirstChild("HumanoidRootPart")
	c.visual:Destroy()
	c.glow:Destroy()
	applySpeed(thief)
	local vs = state[c.victim]
	local stillThere = vs and vs.models[c.slot] == c.model
	local slot = claimed and freeSlot(ts.slots)
	if slot then
		if stillThere then
			vs.slots[c.slot], vs.models[c.slot] = nil, nil
			c.model:Destroy()
			toast(c.victim, thief.Name .. " stole your " .. c.name .. "! 💀", RED)
			sfx(c.victim, "robbed")
		end
		placeBrainrot(thief, slot, c.name)
		sfx(thief, "claim")
		burst(ts.plot.pedestals[slot] + Vector3.new(0, 3, 0), RARITIES[BY_NAME[c.name].rarity].color, 80, 35)
		ts.steals.Value += 1
		announce("🏴‍☠️ " .. thief.Name .. " STOLE " .. c.name .. "!", GOLD)
	elseif stillThere then
		c.model.Parent = vs.plot.folder
		toast(c.victim, "Your " .. c.name .. " came back!", GREEN)
		toast(thief, "You dropped it!", RED)
		burst(c.model.PrimaryPart.Position, GREEN, 25)
	end
	if root and not slot then
		burst(root.Position + Vector3.new(0, 4, 0), Color3.new(1, 1, 1), 30)
	end
end

local function slap(player, tool)
	local s = state[player]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not s or not root or time() < (s.slapReadyAt or 0) then
		return
	end
	s.slapReadyAt = time() + CONFIG.SLAP_COOLDOWN
	tool.Grip = CFrame.new(0, -1.5, 0) * CFrame.Angles(math.rad(-90), 0, 0) -- swing
	sfx(tool.Handle, "swing")
	task.delay(0.2, function()
		tool.Grip = CFrame.new(0, -1.5, 0)
	end)
	for _, other in ipairs(Players:GetPlayers()) do
		local oroot = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if oroot and (oroot.Position - root.Position).Magnitude <= CONFIG.SLAP_RANGE then
			local dir = (oroot.Position - root.Position) * Vector3.new(1, 0, 1)
			dir = if dir.Magnitude > 0.01 then dir.Unit else root.CFrame.LookVector
			-- a body mover replicates to the owning client, so the knockback works on client-owned characters
			local bv = make("BodyVelocity", { MaxForce = Vector3.one * 1e6, Velocity = dir * 70 + Vector3.new(0, 35, 0) }, oroot)
			Debris:AddItem(bv, 0.2)
			sfx(oroot, "hit")
			burst(oroot.Position, GOLD, 20, 25)
			popText(oroot, "BONK!", GOLD)
			if state[other] and state[other].carry then
				endCarry(other, false)
				toast(player, "BONK! You made " .. other.Name .. " drop it!", GREEN)
			end
		end
	end
end

local function giveOar(player)
	local tool = make("Tool", { Name = "Slap Oar", CanBeDropped = false, Grip = CFrame.new(0, -1.5, 0), ToolTip = "Slap thieves!" })
	part({ Name = "Handle", Size = Vector3.new(0.4, 5, 0.4), Color = Color3.fromRGB(140, 90, 50), Material = Enum.Material.Wood, Anchored = false, CanCollide = false }, tool)
	local blade = part({ Size = Vector3.new(0.2, 2.2, 1.4), Color = Color3.fromRGB(140, 90, 50), Material = Enum.Material.Wood, Anchored = false, CanCollide = false, Massless = true }, tool)
	blade.CFrame = tool.Handle.CFrame * CFrame.new(0, 3.4, 0)
	make("WeldConstraint", { Part0 = tool.Handle, Part1 = blade }, blade)
	tool.Activated:Connect(function()
		slap(player, tool)
	end)
	tool.Parent = player:WaitForChild("Backpack")
end

local function makeHud(player)
	local gui = make("ScreenGui", { Name = "HUD", ResetOnSpawn = false }, player:WaitForChild("PlayerGui"))
	local frame = make("Frame", {
		Size = UDim2.new(0, 440, 0, 96),
		Position = UDim2.new(0.5, -220, 1, -170),
		BackgroundColor3 = Color3.fromRGB(30, 20, 10),
		BackgroundTransparency = 0.25,
	}, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, frame)
	make("UIStroke", { Color = GOLD, Thickness = 2 }, frame)
	local function line(y, h, color)
		return make("TextLabel", {
			Size = UDim2.new(1, -16, 0, h),
			Position = UDim2.new(0, 8, 0, y),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextColor3 = color,
			TextStrokeTransparency = 0.3,
			Text = "",
		}, frame)
	end
	return { money = line(4, 38, GOLD), info = line(44, 24, Color3.new(1, 1, 1)), boosts = line(70, 20, Color3.fromRGB(120, 230, 255)) }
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
	local data = { money = s.money.Value, steals = s.steals.Value, rebirths = s.rebirths.Value, upgrades = s.upg, owned = names }
	local ok, err = pcall(store.SetAsync, store, "u_" .. player.UserId, data)
	if not ok then
		warn("Save failed for " .. player.Name .. ": " .. tostring(err))
	end
end

-- show the owner's upgrade levels + next price on their ship's pads
local function refreshPads(player)
	local s = state[player]
	for _, u in ipairs(UPGRADES) do
		local lvl = s.upg[u.id]
		local pad = s.plot.upgradePads[u.id]
		local prompt = pad.pad:FindFirstChildOfClass("ProximityPrompt")
		pad.label[1].Text = u.name .. "  Lv " .. lvl .. "/" .. u.max
		local text = if lvl >= u.max then "MAXED" else "Upgrade $" .. fmt(upgradeCost(u, lvl))
		pad.label[2].Text = u.desc .. "  •  " .. text
		if prompt then
			prompt.ActionText = text
		end
	end
end

local function onPlayerAdded(player)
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
	plot.sign.Text = "🏴‍☠️ " .. player.Name .. "'s Ship"

	local stats = make("Folder", { Name = "leaderstats" }, player)
	local s = {
		plot = plot,
		money = make("IntValue", { Name = "Berries", Value = CONFIG.START_MONEY }, stats),
		steals = make("IntValue", { Name = "Steals" }, stats),
		rebirths = make("IntValue", { Name = "Rebirths" }, stats),
		upg = { speed = 0, income = 0, lock = 0 },
		boosts = {}, -- [shop item id] = time it runs out (not saved)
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
			toast(player, "Couldn't load your save, progress this session won't be saved.", RED)
		end
	end
	if state[player] ~= s then
		return -- left while loading
	end
	if type(data) == "table" then
		s.money.Value = tonumber(data.money) or CONFIG.START_MONEY
		s.steals.Value = tonumber(data.steals) or 0
		s.rebirths.Value = tonumber(data.rebirths) or 0
		for _, u in ipairs(UPGRADES) do
			local lvl = type(data.upgrades) == "table" and tonumber(data.upgrades[u.id]) or 0
			s.upg[u.id] = math.clamp(math.floor(lvl), 0, u.max)
		end
		for _, name in ipairs(type(data.owned) == "table" and data.owned or {}) do
			local slot = freeSlot(s.slots)
			if slot and BY_NAME[name] then
				placeBrainrot(player, slot, name)
			end
		end
	else
		placeBrainrot(player, 1, BRAINROTS[1].name) -- starter pirate
	end
	s.hud = makeHud(player)
	refreshPads(player)

	local function onCharacter(char)
		char:WaitForChild("HumanoidRootPart")
		task.wait()
		char:PivotTo(CFrame.new(plot.spawn))
		giveOar(player)
		applySpeed(player)
		char:WaitForChild("Humanoid").Died:Connect(function()
			endCarry(player, false)
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	toast(player, "Welcome aboard! Buy pirates on the Sea Lane, steal from rivals, defend your ship!", GOLD)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do -- in Studio you can join before this script runs
	task.spawn(onPlayerAdded, player)
end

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
	s.plot.shield.Transparency = 1
	for _, u in ipairs(UPGRADES) do
		s.plot.upgradePads[u.id].label[1].Text = u.name
		s.plot.upgradePads[u.id].label[2].Text = u.desc
	end
end)

game:BindToClose(function()
	for player in pairs(state) do
		save(player)
	end
end)

-- lock + rebirth buttons
for _, plot in ipairs(plots) do
	prompt(plot.lockPad, "Lock Ship", "Lock", Enum.KeyCode.E, 0).Triggered:Connect(function(player)
		local s = state[player]
		if plot.owner ~= player or not s or not near(player, plot.lockPad) then
			return
		end
		if time() < s.lockReadyAt then
			sfx(player, "deny")
			return toast(player, "Lock recharging...", RED)
		end
		s.lockUntil = time() + CONFIG.LOCK_TIME + 10 * s.upg.lock
		s.lockReadyAt = s.lockUntil + CONFIG.LOCK_COOLDOWN
		toast(player, "🔒 Ship locked!", GREEN)
		sfx(plot.lockPad, "lock")
		burst(plot.center + Vector3.new(0, 6, 0), Color3.fromRGB(255, 60, 60), 60, 30)
	end)

	for _, u in ipairs(UPGRADES) do
		local pad = plot.upgradePads[u.id].pad
		prompt(pad, "Upgrade", u.name, Enum.KeyCode.E, 0).Triggered:Connect(function(player)
			local s = state[player]
			if plot.owner ~= player or not s or not near(player, pad) then
				return
			end
			local lvl = s.upg[u.id]
			if lvl >= u.max then
				return toast(player, u.name .. " is maxed!", GOLD)
			end
			local cost = upgradeCost(u, lvl)
			if s.money.Value < cost then
				sfx(player, "deny")
				return toast(player, u.name .. " costs $" .. fmt(cost) .. " Berries!", RED)
			end
			s.money.Value -= cost
			s.upg[u.id] = lvl + 1
			applySpeed(player)
			refreshPads(player)
			sfx(player, "upgrade")
			burst(pad.Position + Vector3.new(0, 2, 0), u.color, 40)
			toast(player, "⬆️ " .. u.name .. " Lv " .. (lvl + 1) .. "!", u.color)
		end)
	end

	prompt(plot.rebirthPad, "Rebirth (hold)", "Resets Berries + pirates for more income", Enum.KeyCode.E, 2).Triggered:Connect(function(player)
		local s = state[player]
		if plot.owner ~= player or not s or not near(player, plot.rebirthPad) then
			return
		end
		local cost = rebirthCost(s.rebirths.Value)
		if s.money.Value < cost then
			sfx(player, "deny")
			return toast(player, "Rebirth costs $" .. fmt(cost) .. " Berries!", RED)
		end
		for _, m in pairs(s.models) do
			if not m.Parent then
				return toast(player, "Get your pirate back before rebirthing!", RED)
			end
		end
		endCarry(player, false)
		for _, m in pairs(s.models) do
			m:Destroy()
		end
		s.slots, s.models = {}, {}
		s.rebirths.Value += 1
		s.money.Value = CONFIG.START_MONEY
		placeBrainrot(player, 1, BRAINROTS[1].name)
		sfx(player, "rebirth")
		burst(plot.center + Vector3.new(0, 5, 0), Color3.fromRGB(190, 90, 255), 150, 45)
		announce("✨ " .. player.Name .. " REBIRTHED! Now earning x" .. multiplier(s.rebirths.Value) .. " ✨", Color3.fromRGB(220, 170, 255))
	end)
end

---------------------------------------------------------------- Pirate Market

local shopRng = Random.new()

-- Gives a shop item (already paid for). Returns false if a chest can't fit on the ship.
local function grantItem(player, item)
	local s = state[player]
	if not s then
		return false
	end
	if item.boost then
		s.boosts[item.id] = math.max(s.boosts[item.id] or 0, time()) + item.boost
		applySpeed(player)
		sfx(player, "upgrade")
		burst(shopStands[item.id].Position + Vector3.new(0, 2, 0), item.color, 40)
		toast(player, "🍹 " .. item.name .. " active!", item.color)
		return true
	end
	local slot = freeSlot(s.slots)
	if not slot then
		toast(player, "Your ship is full! Sell something first.", RED)
		return false
	end
	local def = rollBrainrot(shopRng, item.odds)
	local rarity = RARITIES[def.rarity]
	placeBrainrot(player, slot, def.name)
	sfx(player, if def.rarity >= 4 then "claim" else "buy")
	burst(shopStands[item.id].Position + Vector3.new(0, 2, 0), rarity.color, 40 + def.rarity * 20, 30)
	burst(s.plot.pedestals[slot] + Vector3.new(0, 3, 0), rarity.color, 50)
	toast(player, "🎁 " .. string.upper(rarity.name) .. "! You got " .. def.name .. "!", rarity.color)
	if def.rarity >= 4 then
		announce("🎉 " .. player.Name .. " unboxed a " .. rarity.name .. " " .. def.name .. "!", rarity.color)
	end
	return true
end

for _, item in ipairs(SHOP) do
	local stand = shopStands[item.id]
	prompt(stand, "Buy $" .. fmt(item.price), item.name, Enum.KeyCode.E, 0.3).Triggered:Connect(function(player)
		local s = state[player]
		if not s or not near(player, stand) then
			return
		end
		if s.money.Value < item.price then
			sfx(player, "deny")
			return toast(player, "Not enough Berries!", RED)
		end
		if item.odds and not freeSlot(s.slots) then
			return toast(player, "Your ship is full! Sell something first.", RED)
		end
		s.money.Value -= item.price
		grantItem(player, item)
	end)
	if item.robux ~= 0 then
		prompt(stand, "Buy with Robux", item.name, Enum.KeyCode.R, 0).Triggered:Connect(function(player)
			if state[player] then
				MarketplaceService:PromptProductPurchase(player, item.robux)
			end
		end)
	end
end

-- shortcut: receipts aren't de-duplicated by PurchaseId, so a server crash mid-grant could grant twice;
-- record PurchaseIds in a DataStore before taking real Robux at scale.
MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	for _, item in ipairs(SHOP) do
		if item.robux ~= 0 and item.robux == receipt.ProductId then
			if player and grantItem(player, item) then
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
			break
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retries later (e.g. when the ship has room)
end

---------------------------------------------------------------- Sea Lane spawner

task.spawn(function()
	local rng = Random.new()
	while true do
		local def = rollBrainrot(rng)
		local model, body, labels, lift = buildBrainrot(def)
		model:PivotTo(CFrame.lookAt(LANE_START + Vector3.new(0, lift, 0), LANE_END + Vector3.new(0, lift, 0)))
		model.Parent = laneFolder
		labels[4].Text = "BUY $" .. fmt(def.price)
		local tween = TweenService:Create(body, TweenInfo.new(CONFIG.LANE_TIME, Enum.EasingStyle.Linear), { CFrame = body.CFrame + (LANE_END - LANE_START) })
		tween.Completed:Connect(function()
			model:Destroy()
		end)
		tween:Play()
		sfx(body, "splash")
		prompt(body, "Buy $" .. fmt(def.price), def.name, Enum.KeyCode.E, 0).Triggered:Connect(function(player)
			local s = state[player]
			if not s or not model.Parent or not near(player, body) then
				return
			end
			if s.money.Value < def.price then
				sfx(player, "deny")
				return toast(player, "Not enough Berries!", RED)
			end
			local slot = freeSlot(s.slots)
			if not slot then
				return toast(player, "Your ship is full! Sell something first.", RED)
			end
			s.money.Value -= def.price
			burst(body.Position, GOLD, 30)
			tween:Cancel()
			model:Destroy()
			placeBrainrot(player, slot, def.name)
			sfx(player, "buy")
			burst(s.plot.pedestals[slot] + Vector3.new(0, 2, 0), RARITIES[def.rarity].color, 40)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				popText(root, "-$" .. fmt(def.price), RED)
			end
			if def.rarity >= 4 then
				announce(player.Name .. " bought a " .. RARITIES[def.rarity].name .. " " .. def.name .. "!", RARITIES[def.rarity].color)
			end
		end)
		if def.rarity >= 5 then
			announce("‼️ A " .. string.upper(RARITIES[def.rarity].name) .. " " .. def.name .. " IS ON THE SEA LANE ‼️", RARITIES[def.rarity].color)
			for _, p in ipairs(Players:GetPlayers()) do
				sfx(p, "mythic")
			end
			burst(body.Position, RARITIES[def.rarity].color, 120, 40)
		end
		task.wait(CONFIG.SPAWN_EVERY)
	end
end)

---------------------------------------------------------------- income, HUD, autosave (every second)

task.spawn(function()
	local seconds = 0
	while true do
		task.wait(1)
		seconds += 1
		for player, s in pairs(state) do
			local income = 0
			for i, name in pairs(s.slots) do
				if s.models[i] and s.models[i].Parent then -- pirates mid-steal don't earn
					income += BY_NAME[name].income
				end
			end
			local doubloons = (s.boosts.cash or 0) > time()
			local boost = multiplier(s.rebirths.Value) * (1 + 0.25 * s.upg.income) * (if doubloons then 2 else 1)
			income = math.floor(income * boost)
			s.money.Value += income
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and income > 0 and seconds % 3 == 0 then
				popText(root, "+$" .. fmt(income * 3), GREEN)
			end
			if s.hud then
				s.hud.money.Text = "💰 " .. fmt(s.money.Value) .. " Berries"
				s.hud.info.Text = "+" .. fmt(income) .. "/s  •  " .. string.format("x%.2f", boost) .. " boost  •  Rebirth: $" .. fmt(rebirthCost(s.rebirths.Value))
				local active = {}
				for _, item in ipairs(SHOP) do
					local left = math.floor((s.boosts[item.id] or 0) - time())
					if left > 0 then
						table.insert(active, string.format("%s %d:%02d", item.name, left // 60, left % 60))
					end
				end
				s.hud.boosts.Text = table.concat(active, "   •   ")
			end
		end
		if seconds % 60 == 0 then
			for player in pairs(state) do
				task.spawn(save, player)
			end
		end
	end
end)

---------------------------------------------------------------- claims + locks (fast tick so it feels instant)

while true do
	task.wait(0.2)
	local now = time()
	for player, s in pairs(state) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and s.carry and inPlot(root.Position, s.plot) then
			endCarry(player, true)
		end

		applySpeed(player)
		local locked = s.lockUntil > now
		s.plot.shield.Transparency = if locked then 0.4 else 1
		s.plot.lockLabel.Text = if locked then "🔒 LOCKED " .. math.ceil(s.lockUntil - now) .. "s"
			elseif now < s.lockReadyAt then "Recharging " .. math.ceil(s.lockReadyAt - now) .. "s"
			else "LOCK SHIP"
		if locked then
			for _, other in ipairs(Players:GetPlayers()) do
				local oroot = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
				if oroot and inPlot(oroot.Position, s.plot) then
					other.Character:PivotTo(CFrame.new(s.plot.center.X, 5, s.plot.center.Z - 26 * s.plot.side))
					toast(other, "That ship is locked!", RED)
				end
			end
		end
	end
end
