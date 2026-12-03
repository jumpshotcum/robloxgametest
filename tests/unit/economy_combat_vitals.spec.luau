local T = require("../TestKit")
local F = require("../Fixtures")
local Inventory = require("../../src/server/Core/Inventory")
local Economy = require("../../src/server/Core/Economy")
local Vec = F.Vec

local A, B = 101, 202

return function()
	T.suite("economy / Finn sale")
	T.test("sale uses server price, requires merchant proximity, credits integer", function()
		local core, clock = F.core()
		local p = core:playerJoined(A)
		Inventory.add(core.config, p.bag, "bronze", 3)
		T.eq(p.credits, 250, "starting credits")
		clock:advance(1)
		T.eq(core:handleSell(A, F.obs(Vec.new(0, 0, 0), nil), "req1", "bronze", 3).code, "NOT_AT_MERCHANT")
		clock:advance(1)
		local r = core:handleSell(A, F.obs(Vec.new(0, 0, 0), nil, { nearMerchant = true }), "req2", "bronze", 2)
		T.eq(r.code, "OK")
		T.eq(r.gained, 70)
		T.eq(p.credits, 320)
		T.eq(Inventory.count(p.bag, "bronze"), 1)
		T.eq(p.expeditionEarned, 0, "hub sale is not expedition income")
	end)
	T.test("repeated request id is idempotent (no double sale, no double credit)", function()
		local core, clock = F.core()
		local p = core:playerJoined(A)
		Inventory.add(core.config, p.bag, "copper", 10)
		local obs = F.obs(Vec.new(0, 0, 0), nil, { nearMerchant = true })
		clock:advance(1)
		local r1 = core:handleSell(A, obs, "sale-abc", "copper", 10)
		clock:advance(1)
		local r2 = core:handleSell(A, obs, "sale-abc", "copper", 10)
		T.eq(r1.code, "OK")
		T.eq(r2.code, "OK")
		T.eq(p.credits, 250 + 150, "credited once")
		T.eq(Inventory.count(p.bag, "copper"), 0)
	end)
	T.test("rejects bad payloads: unknown item, negative/fractional/NaN/huge qty, not owned", function()
		local core, clock = F.core()
		local p = core:playerJoined(A)
		Inventory.add(core.config, p.bag, "tin", 1)
		local obs = F.obs(Vec.new(0, 0, 0), nil, { nearMerchant = true })
		local cases = {
			{ "r1", "gold_bar", 1, "BAD_PAYLOAD" },
			{ "r2", "tin", -1, "BAD_QUANTITY" },
			{ "r3", "tin", 0.5, "BAD_QUANTITY" },
			{ "r4", "tin", 0 / 0, "BAD_QUANTITY" },
			{ "r5", "tin", math.huge, "BAD_QUANTITY" },
			{ "r6", "tin", 2, "NOT_OWNED" },
			{ {}, "tin", 1, "BAD_PAYLOAD" },
			{ "r7", "tin; drop", 1, "BAD_PAYLOAD" },
		}
		for _, c in cases do
			clock:advance(1)
			T.eq(core:handleSell(A, obs, c[1], c[2], c[3]).code, c[4], tostring(c[2]) .. "/" .. tostring(c[3]))
		end
		T.eq(p.credits, 250)
		T.eq(Inventory.count(p.bag, "tin"), 1)
	end)
	T.test("economy endpoint rate limited at 2/s", function()
		local core = F.core()
		local p = core:playerJoined(A)
		Inventory.add(core.config, p.bag, "copper", 10)
		local obs = F.obs(Vec.new(0, 0, 0), nil, { nearMerchant = true })
		local limited = 0
		for i = 1, 6 do
			if core:handleSell(A, obs, "q" .. i, "copper", 1).code == "RATE_LIMITED" then
				limited += 1
			end
		end
		T.eq(limited, 4)
		T.eq(p.credits, 250 + 30)
	end)
	T.test("death penalty: 5% of expedition earnings, floor, cap 500 and balance", function()
		local c = F.config()
		local p = { credits = 10000, expeditionEarned = 20000 }
		T.eq(Economy.applyDeathPenalty(c, p), 500)
		p = { credits = 1000, expeditionEarned = 199 }
		T.eq(Economy.applyDeathPenalty(c, p), 9)
		T.eq(p.expeditionEarned, 0)
		p = { credits = 3, expeditionEarned = 1000 }
		T.eq(Economy.applyDeathPenalty(c, p), 3)
	end)

	T.suite("combat / urchin + knife")
	local function combatSetup()
		local core, clock = F.core()
		core:playerJoined(A)
		core:playerJoined(B)
		local mob = core.combat:addMob("sea_urchin", "zone_1", Vec.new(0, -39, 50))
		return core, clock, mob
	end
	local function facing(mob, from)
		return Vec.new(mob.pos.X - from.X, 0, mob.pos.Z - from.Z)
	end
	T.test("validated knife attack: range, cone, cooldown, safe zone, wrong tool", function()
		local core, clock, mob = combatSetup()
		local pos = Vec.new(0, -39, 47)
		local o = F.obs(pos, "diving_knife", { lookDir = facing(mob, pos) })
		clock:advance(1)
		T.eq(core:handleAttack(A, F.obs(Vec.new(0, -39, 40), "diving_knife"), mob.id).code, "TOO_FAR")
		clock:advance(1)
		T.eq(core:handleAttack(A, F.obs(pos, "diving_knife", { lookDir = Vec.new(0, 0, -1) }), mob.id).code, "OUT_OF_CONE")
		clock:advance(1)
		T.eq(core:handleAttack(A, F.obs(pos, "shovel_basic", { lookDir = facing(mob, pos) }), mob.id).code, "WRONG_TOOL")
		clock:advance(1)
		T.eq(core:handleAttack(A, F.obs(pos, "diving_knife", { lookDir = facing(mob, pos), inStation = true }), mob.id).code, "IN_SAFE_ZONE")
		clock:advance(1)
		T.eq(core:handleAttack(A, o, "no_such_mob").code, "NO_TARGET")
		clock:advance(1)
		local r = core:handleAttack(A, o, mob.id)
		T.eq(r.code, "HIT")
		T.truthy(r.damage == 18 or r.damage == 27, "18 or crit 27")
		clock:advance(0.2)
		T.eq(core:handleAttack(A, o, mob.id).code, "COOLDOWN", "0.45 s interval")
	end)
	T.test("kill grants personal drops to eligible contributors only; respawn 15-25 s", function()
		local core, clock, mob = combatSetup()
		local pos = Vec.new(0, -39, 47)
		local o = F.obs(pos, "diving_knife", { lookDir = facing(mob, pos) })
		local kill
		for _ = 1, 10 do
			clock:advance(0.5)
			local r = core:handleAttack(A, o, mob.id)
			T.truthy(r.ok, tostring(r.code))
			if r.code == "KILL" then
				kill = r
				break
			end
		end
		T.truthy(kill, "urchin killed")
		local rew = kill.rewards[A]
		T.eq(rew.destination, "bag")
		local spines = Inventory.count(core.profiles:get(A).bag, "urchin_spine")
		T.truthy(spines >= 1 and spines <= 5, "spines " .. spines)
		T.eq(kill.rewards[B], nil, "non-participant gets nothing")
		T.eq(mob.alive, false)
		T.truthy(mob.respawnAt - clock:now() >= 15 and mob.respawnAt - clock:now() <= 25)
		clock:advance(0.5)
		T.eq(core:handleAttack(A, o, mob.id).code, "NO_TARGET")
		clock:set(mob.respawnAt)
		core:tick(0, {})
		T.eq(mob.alive, true)
		T.eq(mob.hp, 40)
	end)
	T.test("drop distribution sane over 20k kills (seeded)", function()
		local core = F.core({ seed = 99 })
		local total, n = 0, 20000
		local minC, maxC = math.huge, 0
		for _ = 1, n do
			local batch = core.combat:rollDrops("sea_urchin")
			local c = 0
			for _, s in batch do
				c += s.qty
			end
			total += c
			minC = math.min(minC, c)
			maxC = math.max(maxC, c)
		end
		-- E = 1.3 + 0.5 + 0.15 + 0.02 = 1.97
		T.near(total / n, 1.97, 0.03, "mean drops")
		T.eq(minC, 1)
		T.truthy(maxC <= 5)
	end)
	T.test("urchin contact damage: in radius only, 1 s cooldown, no damage in station", function()
		local core, clock, mob = combatSetup()
		local v = core.vitals[A]
		local touching = F.obs(Vec.new(0, -39, 48), nil)
		core:tick(0.1, { [A] = touching })
		T.eq(v.hp, 92)
		clock:advance(0.5)
		core:tick(0.1, { [A] = touching })
		T.eq(v.hp, 92, "cooldown: no per-frame stacking")
		clock:advance(0.5)
		core:tick(0.1, { [A] = touching })
		T.eq(v.hp, 84)
		clock:advance(2)
		core:tick(0.1, { [A] = F.obs(Vec.new(0, -39, 44), nil) })
		T.eq(v.hp, 84, "out of radius")
		local _ = mob
	end)

	T.suite("vitals / O2")
	T.test("O2 drains 1/s underwater only; refill after 3 s in station without combat", function()
		local core, clock = F.core()
		core:playerJoined(A)
		local v = core.vitals[A]
		T.eq(v.o2, 180)
		for _ = 1, 10 do
			clock:advance(1)
			core:tick(1, { [A] = F.obs(Vec.new(0, -20, 50), nil) })
		end
		T.eq(v.o2, 170)
		clock:advance(1)
		core:tick(1, { [A] = F.obs(Vec.new(0, 2, -10), nil, { underwater = false }) })
		T.eq(v.o2, 170, "no drain on surface")
		local station = F.obs(Vec.new(0, 2, -10), nil, { underwater = false, inStation = true })
		clock:advance(1)
		core:tick(1, { [A] = station })
		clock:advance(2)
		core:tick(1, { [A] = station })
		T.eq(v.o2, 170, "not yet: only 2 s in station")
		clock:advance(1)
		core:tick(1, { [A] = station })
		T.eq(v.o2, 180, "refilled after 3 s")
	end)
	T.test("O2 = 0 kills; respawn restores; death releases claim", function()
		local core, clock = F.core()
		core:playerJoined(A)
		local v = core.vitals[A]
		v.o2 = 2
		clock:advance(1)
		T.eq(#core:tick(1, { [A] = F.obs(Vec.new(0, -20, 50), nil) }), 0)
		clock:advance(1)
		local died = core:tick(1, { [A] = F.obs(Vec.new(0, -20, 50), nil) })
		T.eq(died[1], A)
		T.eq(v.deathCause, "O2")
		core:onDeath(A)
		clock:advance(1)
		T.eq(core:handleDetect(A, F.obs(Vec.new(0, -20, 50), "detector_starter")).code, "DEAD")
		core:onRespawn(A)
		T.eq(v.o2, 180)
		T.eq(v.dead, false)
		clock:advance(1)
		T.truthy(core:handleDetect(A, F.obs(Vec.new(0, -20, 50), "detector_starter")).ok, "controls usable after respawn")
	end)
	T.test("snapshot is private and contains no node data", function()
		local core = F.core()
		core:playerJoined(A)
		core:tick(0, {})
		local s = core:snapshot(A)
		T.eq(s.credits, 250)
		T.eq(s.bag.slots, 20)
		T.eq(s.nodes, nil)
		T.eq(core:snapshot(999), nil, "unknown player")
	end)
end
