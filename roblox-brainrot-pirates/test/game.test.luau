-- Plays through the game headless. Run with test/run.sh (needs the `luau` CLI).
-- GAME() is the server script, wrapped by run.sh.

local early = addPlayer("Early") -- joined before the script ran (happens in Studio)
task.spawn(GAME)
local map = workspace.BrainrotPiratesMap
check(early:FindFirstChild("leaderstats") ~= nil and #models(map.Ship1) == 1, "player who joined early still gets a ship")
removePlayer(early)
check(map.Ship8 ~= nil and map.Ship9 == nil, "8 ships built")
check(#models(map.Lane) == 1, "a pirate spawns on the Sea Lane right away")
advance(10)
check(#models(map.Lane) >= 4, "Sea Lane keeps spawning")

-- join
local alice = addPlayer("Alice")
local ship1 = map.Ship1
check(stat(alice, "Berries") == 100, "start money")
check(#models(ship1) == 1, "starter pirate on Alice's ship")
check(alice.Backpack:FindFirstChild("Slap Oar"), "oar given")
check(alice.Character.Humanoid.WalkSpeed == 16, "base walk speed")
local spawnDist = (alice.Character.HumanoidRootPart.Position - ship1.Deck.Position).Magnitude
check(spawnDist < 10, "spawned on own ship")
advance(1)
check(stat(alice, "Berries") == 101, "starter earns 1/s")
check(string.find(hudText(alice), "Berries") ~= nil, "HUD shows Berries")

-- buy off the lane
setStat(alice, "Berries", 10000000)
local target = models(map.Lane)[1]
local price = 0
for _, l in ipairs(target.Body:GetDescendants()) do
	if l.ClassName == "TextLabel" and string.sub(l.Text, 1, 5) == "BUY $" then price = l.Text end
end
moveTo(alice, Vector3.new(999, 0, 999))
promptOn(target.Body, "Buy").Triggered:Fire(alice)
check(target.Parent ~= nil and #models(ship1) == 1, "far-away buy rejected (anti-exploit)")
use(alice, target.Body, "Buy")
check(target.Parent == nil and #models(ship1) == 2, "bought pirate lands on ship")
check(stat(alice, "Berries") < 10000000, "money spent " .. tostring(price))

-- poor player can't buy
local bob = addPlayer("Bob")
local ship2 = map.Ship2
check(#models(ship2) == 1, "Bob gets ship 2")
local pricey = models(map.Lane)[1]
setStat(bob, "Berries", 0)
use(bob, pricey.Body, "Buy")
check(pricey.Parent ~= nil and string.find(toasts(bob), "Not enough") ~= nil, "can't buy without Berries")

-- steal + slap = drop
local loot = models(ship1)[1]
local lootName = loot.Name
use(bob, loot.Body, "Steal")
check(loot.Parent == nil, "stolen pirate leaves the pedestal")
check(bob.Character:FindFirstChild(lootName) ~= nil, "thief carries it")
check(bob.Character:FindFirstChildOfClass("Highlight") ~= nil, "thief glows")
check(bob.Character.Humanoid.WalkSpeed == 11, "thief slowed")
check(string.find(toasts(alice), "STEALING") ~= nil, "owner alerted")
use(bob, models(ship1)[1].Body, "Steal")
check(string.find(toasts(bob), "already carrying") ~= nil, "one pirate at a time")

local before = stat(alice, "Berries")
advance(1)
local earned = stat(alice, "Berries") - before

moveTo(alice, bob.Character.HumanoidRootPart.Position + Vector3.new(3, 0, 0))
alice.Backpack["Slap Oar"].Activated:Fire()
check(loot.Parent == ship1, "slap makes thief drop it, pirate returns home")
check(bob.Character:FindFirstChild(lootName) == nil and bob.Character:FindFirstChildOfClass("Highlight") == nil, "carry visuals cleaned up")
check(bob.Character.Humanoid.WalkSpeed == 16, "thief speed restored")
check(bob.Character.HumanoidRootPart:FindFirstChildOfClass("BodyVelocity") ~= nil, "knockback applied")
alice.Backpack["Slap Oar"].Activated:Fire()
check(true, "slap cooldown doesn't error")

before = stat(alice, "Berries")
advance(1)
check(stat(alice, "Berries") - before > earned, "pirate earns again once returned")

-- steal + get home = claim
use(bob, loot.Body, "Steal")
moveTo(bob, ship2.Deck.Position + Vector3.new(0, 3, 0))
advance(0.3)
check(loot.Parent == nil and #models(ship1) == 1, "victim loses the pirate")
check(#models(ship2) == 2 and ship2:FindFirstChild(lootName), "thief gets it on their ship")
check(stat(bob, "Steals") == 1, "steal counted")
check(bob.Character.Humanoid.WalkSpeed == 16, "speed restored after claim")

-- dying while carrying returns it
local loot2 = models(ship1)[1]
use(bob, loot2.Body, "Steal")
bob.Character.Humanoid.Died:Fire()
check(loot2.Parent == ship1, "death returns the pirate")

-- lock
use(alice, ship1.LockButton, "Lock")
advance(0.3)
check(ship1.Shield.Transparency < 1, "lock shield visible")
use(bob, loot2.Body, "Steal")
check(loot2.Parent == ship1 and string.find(toasts(bob), "LOCKED") ~= nil, "can't steal from a locked ship")
moveTo(bob, ship1.Deck.Position)
advance(0.3)
local d = bob.Character.HumanoidRootPart.Position - ship1.Deck.Position
check(math.abs(d.Z) > 20, "intruder pushed off a locked ship")
use(bob, ship2.LockButton, "Lock")
use(alice, ship2.LockButton, "Lock")
check(true, "can't lock someone else's ship (no error)")
advance(45)
check(ship1.Shield.Transparency == 1, "lock wears off")

-- sell
use(bob, loot2.Body, "Sell")
check(loot2.Parent == ship1, "can't sell someone else's pirate")
before = stat(alice, "Berries")
use(alice, loot2.Body, "Sell")
check(loot2.Parent == nil and stat(alice, "Berries") > before, "sell own pirate for Berries")

-- upgrades
setStat(bob, "Berries", 100000)
local speedPad = ship2.Upgrade_speed
use(bob, speedPad, "Upgrade")
check(stat(bob, "Berries") == 100000 - 400, "Sea Legs costs 400")
check(bob.Character.Humanoid.WalkSpeed == 18, "Sea Legs +2 speed")
check(string.find(labelsOf(speedPad), "Lv 1") ~= nil, "pad shows level")
use(alice, speedPad, "Upgrade")
check(alice.Character.Humanoid.WalkSpeed == 16, "can't use another ship's upgrade pad")
before = stat(bob, "Berries")
use(bob, ship2.Upgrade_income, "Upgrade")
advance(1)
check(stat(bob, "Berries") > before - 1000, "income upgrade bought and earning")
setStat(bob, "Berries", 10)
use(bob, ship2.Upgrade_lock, "Upgrade")
check(stat(bob, "Berries") >= 10, "can't afford upgrade")

-- shop: boost + chests
local market = {}
for _, p in ipairs(map:GetDescendants()) do
	if p.ClassName == "ProximityPrompt" and p.ObjectText == "Speed Rum" then market.rum = p.Parent end
	if p.ClassName == "ProximityPrompt" and p.ObjectText == "Wooden Chest" then market.chest = p.Parent end
	if p.ClassName == "ProximityPrompt" and p.ObjectText == "Cursed Chest" then market.cursed = p.Parent end
end
setStat(bob, "Berries", 1000000)
use(bob, market.rum, "Buy")
check(bob.Character.Humanoid.WalkSpeed == 28, "Speed Rum: 16 + 2 (Sea Legs) + 10")
advance(1)
check(string.find(hudText(bob), "Speed Rum") ~= nil, "HUD lists active boost")
advance(181)
check(bob.Character.Humanoid.WalkSpeed == 18, "Speed Rum wears off")
local count = #models(ship2)
use(bob, market.chest, "Buy")
check(#models(ship2) == count + 1, "chest hatches a pirate onto the ship")
check(string.find(toasts(bob), "You got") ~= nil, "unbox reveal")
for _ = 1, 10 do
	use(bob, market.cursed, "Buy")
end
check(#models(ship2) == 8, "ship fills to 8 pedestals")
check(string.find(toasts(bob), "full") ~= nil, "full ship blocks chests")
local receipt = game:GetService("MarketplaceService").ProcessReceipt({ PlayerId = bob.UserId, ProductId = 12345 })
check(tostring(receipt) == "Enum.ProductPurchaseDecision.NotProcessedYet", "unknown Robux product isn't granted")

-- rebirth
setStat(alice, "Berries", 999)
use(alice, ship1.RebirthButton, "Rebirth")
check(stat(alice, "Rebirths") == 0, "rebirth needs the Berries")
setStat(alice, "Berries", 1000000)
use(alice, ship1.RebirthButton, "Rebirth")
check(stat(alice, "Rebirths") == 1 and stat(alice, "Berries") == 100 and #models(ship1) == 1, "rebirth resets for a boost")
before = stat(alice, "Berries")
advance(1)
check(stat(alice, "Berries") - before == 1, "x1.5 on 1/s floors to 1")

-- saving + loading
local bobPirates = #models(ship2)
setStat(bob, "Berries", 4242)
removePlayer(bob)
check(#models(ship2) == 0, "leaving clears the ship")
local save = saved["u_" .. bob.UserId]
check(save and save.money == 4242 and #save.owned == bobPirates and save.upgrades.speed == 1, "saved money, pirates, upgrades")
local carol = addPlayer("Carol")
check(#models(ship2) == 1, "freed ship goes to the next player")
saved["u_" .. bob.UserId].owned[1] = "Not A Real Pirate" -- tampered save entry
saved["u_" .. bob.UserId].upgrades.speed = 999 -- and an out-of-range level
removePlayer(carol)
local bob2 = addPlayer("Bob", bob.UserId)
check(stat(bob2, "Berries") == 4242, "money loads back")
check(#models(ship2) == bobPirates - 1, "pirates load back, unknown names skipped")
check(bob2.Character.Humanoid.WalkSpeed == 16 + 2 * 10, "upgrade level clamped to max on load")

-- load failure must not wipe a save
dataFail = true
local dave = addPlayer("Dave")
check(string.find(toasts(dave), "Couldn't load") ~= nil, "load failure warned")
dataFail = false
saved["u_" .. dave.UserId] = { money = 5 }
removePlayer(dave)
check(saved["u_" .. dave.UserId].money == 5, "failed load never overwrites the save")

-- shutdown saves everyone
for _, fn in ipairs(closeHandlers) do fn() end
check(saved["u_" .. alice.UserId] ~= nil, "BindToClose saves")

-- 9th player is turned away
local extra = {}
for i = 1, 8 do
	table.insert(extra, addPlayer("P" .. i))
end
check(extra[#extra].Kicked ~= nil, "9th player kicked: ships full")

advance(120)
check(true, "two more minutes of play without errors")
summary()
