local T = require("../TestKit")
local F = require("../Fixtures")
local ConfigValidator = require("../../src/server/Core/ConfigValidator")
local Inventory = require("../../src/server/Core/Inventory")
local LootTable = require("../../src/server/Core/LootTable")
local RateLimiter = require("../../src/server/Core/RateLimiter")
local PublicConfig = require("../../src/server/Core/PublicConfig")
local Rng = F.Rng

return function()
	T.suite("config")
	T.test("ServerConfig validates clean", function()
		local errs = ConfigValidator.validate(F.config())
		T.eq(#errs, 0, table.concat(errs, "; "))
	end)
	T.test("validator rejects maxPlayers ~= 10 and R15", function()
		local c = F.config()
		c.server.maxPlayers = 16
		c.server.rigType = "R15"
		T.eq(#ConfigValidator.validate(c), 2)
	end)
	T.test("validator rejects unknown pool item and fractional price", function()
		local c = F.config()
		table.insert(c.lootPools.zone_1.material.common, "unobtainium")
		c.items.copper.sell = 15.5
		T.truthy(#ConfigValidator.validate(c) >= 2)
	end)
	T.test("exactly five Zone 1 hidden loot IDs configured", function()
		local c = F.config()
		local seen = {}
		local n = 0
		for _, pool in c.lootPools.zone_1.material do
			for _, id in pool do
				if not seen[id] then
					seen[id] = true
					n += 1
				end
			end
		end
		T.eq(n, 5)
		for _, id in { "scrap_iron", "copper", "tin", "bronze", "zinc" } do
			T.truthy(seen[id], id)
		end
	end)

	T.suite("rng")
	T.test("seeded rng is deterministic and in range", function()
		local a, b = Rng.seeded(7), Rng.seeded(7)
		for _ = 1, 1000 do
			local x = a:nextNumber()
			T.eq(x, b:nextNumber())
			T.truthy(x >= 0 and x < 1)
			local i = a:nextInteger(3, 9)
			T.eq(i, b:nextInteger(3, 9))
			T.truthy(i >= 3 and i <= 9 and i == math.floor(i))
		end
	end)

	T.suite("loot")
	T.test("rarity + quantity frequencies match Bible Z1 (200k draws, seed 2026)", function()
		local c = F.config()
		local rng = Rng.seeded(2026)
		local N = 200000
		local rar = { common = 0, uncommon = 0, rare = 0, epic = 0, legendary = 0 }
		local qty = { 0, 0, 0, 0 }
		local items = {}
		for _ = 1, N do
			local l = LootTable.roll(rng, c, "zone_1")
			rar[l.rarity] += 1
			qty[l.quantity] += 1
			items[l.itemId] = (items[l.itemId] or 0) + 1
		end
		local function check(observed, p, label)
			local sd = math.sqrt(N * p * (1 - p))
			local tol = math.max(5 * sd, 1)
			T.near(observed, N * p, tol, label)
			print(string.format("      %-11s observed %6d expected %8.1f (5sd=%.1f)", label, observed, N * p, tol))
		end
		check(rar.common, 0.55, "common")
		check(rar.uncommon, 0.30, "uncommon")
		check(rar.rare, 0.13, "rare")
		check(rar.epic, 0.02, "epic")
		T.eq(rar.legendary, 0, "legendary must be 0 in Z1")
		check(qty[1], 0.30, "qty1")
		check(qty[2], 0.30, "qty2")
		check(qty[3], 0.25, "qty3")
		check(qty[4], 0.15, "qty4")
		check(items.scrap_iron, 0.275, "scrap_iron")
		check(items.copper, 0.275, "copper")
	end)
	T.test("empty rarity pool is renormalized, not rerolled into category", function()
		local c = F.config()
		c.lootPools.zone_1.material.epic = {}
		local rng = Rng.seeded(1)
		local N = 50000
		local common = 0
		for _ = 1, N do
			local l = LootTable.roll(rng, c, "zone_1")
			T.truthy(l.rarity ~= "epic")
			if l.rarity == "common" then
				common += 1
			end
		end
		-- 55 / 98
		T.near(common / N, 55 / 98, 0.01, "renormalized common share")
	end)

	T.suite("inventory")
	T.test("stacking, slot accounting, all-or-nothing batch", function()
		local c = F.config()
		local bag = Inventory.newBag(2)
		T.truthy(Inventory.add(c, bag, "copper", 49))
		T.eq(Inventory.usedSlots(bag), 1)
		T.truthy(Inventory.add(c, bag, "copper", 3)) -- 50 + 2
		T.eq(Inventory.usedSlots(bag), 2)
		T.eq(Inventory.count(bag, "copper"), 52)
		T.eq(Inventory.canAdd(c, bag, "tin", 1), false)
		T.eq(Inventory.addBatch(c, bag, { { itemId = "copper", qty = 10 }, { itemId = "tin", qty = 1 } }), false)
		T.eq(Inventory.count(bag, "copper"), 52, "batch failure must not partially apply")
		T.truthy(Inventory.remove(bag, "copper", 52))
		T.eq(Inventory.usedSlots(bag), 0)
		T.eq(Inventory.remove(bag, "copper", 1), false)
	end)

	T.suite("ratelimit")
	T.test("detect capped at 5/s with refill", function()
		local clock = F.Clock.fake(0)
		local rl = RateLimiter.new(F.config().rateLimits, clock)
		local ok = 0
		for _ = 1, 20 do
			if rl:allow(1, "detect") then
				ok += 1
			end
		end
		T.eq(ok, 5)
		clock:advance(1)
		ok = 0
		for _ = 1, 20 do
			if rl:allow(1, "detect") then
				ok += 1
			end
		end
		T.eq(ok, 5)
		T.truthy(rl:allow(2, "detect"), "other users unaffected")
	end)
	T.test("global 25/s cap across endpoints", function()
		local clock = F.Clock.fake(0)
		local rl = RateLimiter.new(F.config().rateLimits, clock)
		local ok = 0
		for i = 1, 100 do
			local ep = ({ "detect", "dig", "combat", "economy", "interact" })[(i % 5) + 1]
			if rl:allow(1, ep) then
				ok += 1
			end
		end
		T.truthy(ok <= 25, "got " .. ok)
	end)

	T.suite("public config")
	T.test("sanitized: no loot pools, weights, sediment HP, drop chances", function()
		local pub = PublicConfig.build(F.config())
		local forbidden = { "lootPools", "rarityWeights", "quantityWeights", "sedimentWeights", "categoryWeights", "hpMin", "hpMax", "secondaryChance", "rareBonusChance", "power" }
		local function scan(t, path)
			for k, v in t do
				for _, f in forbidden do
					T.truthy(k ~= f, "forbidden key " .. path .. "." .. tostring(k))
				end
				if type(v) == "table" then
					scan(v, path .. "." .. tostring(k))
				end
			end
		end
		scan(pub, "pub")
		T.eq(pub.items.copper.sell, 15)
	end)
end
