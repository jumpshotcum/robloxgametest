local T = require("../TestKit")
local F = require("../Fixtures")
local Inventory = require("../../src/server/Core/Inventory")
local Vec = F.Vec

local A, B = 101, 202

local function setup(seed: number?)
	local core, clock, config = F.core({ seed = seed })
	core:playerJoined(A)
	core:playerJoined(B)
	core:tick(0, {})
	local node = F.anyNode(core.world)
	F.isolate(core, node)
	return core, clock, config, node
end

local function near(node: any, dx: number?)
	return Vec.new(node.pos.X + (dx or 1), node.pos.Y, node.pos.Z)
end

-- Dig node to completion for user; returns final result and hit count.
local function digOut(core, clock, userId, node, token)
	local last, hits = nil, 0
	for _ = 1, 50 do
		clock:advance(1.0)
		last = core:handleDig(userId, F.obs(near(node), "shovel_basic"), token)
		hits += 1
		if not last.ok or last.code == "COMPLETE" then
			break
		end
	end
	return last, hits
end

return function()
	T.suite("node spawn")
	T.test("initial density = nodeMin (15) for 0 players, all separated >= 6", function()
		local core, clock = F.core()
		core:tick(0, {})
		T.eq(core.world.nodeCount, 15)
		for _, a in core.world.nodes do
			T.eq(a.state, "HIDDEN")
			for _, b in core.world.nodes do
				if a ~= b then
					T.truthy(Vec.dist(a.pos, b.pos) >= 6, "separation")
				end
			end
		end
		T.eq(core.world:targetCount(10), 75)
		T.eq(core.world:targetCount(2), 15 + 12)
		local _ = clock
	end)

	T.suite("detection")
	T.test("intensity rises when closer; no token outside 3 studs", function()
		local core, clock, _, node = setup()
		local prev = -1
		for _, d in { 7.5, 6, 4, 3.5 } do
			clock:advance(0.25)
			local r = core:handleDetect(A, F.obs(near(node, d), "detector_starter"))
			T.eq(r.code, "SIGNAL", "d=" .. d)
			T.truthy(r.intensity >= prev, "monotonic")
			T.eq(r.token, nil)
			T.eq(r.marker, nil)
			prev = r.intensity
		end
		clock:advance(0.25)
		local r = core:handleDetect(A, F.obs(near(node, 9), "detector_starter"))
		T.eq(r.code, "NO_SIGNAL", "beyond range 8")
		clock:advance(0.25)
		r = core:handleDetect(A, F.obs(near(node, 2), "detector_starter"))
		T.eq(r.code, "MARKER")
		T.truthy(type(r.token) == "string" and #r.token == 20)
		T.truthy(Vec.dist(r.marker, node.pos) <= 0.75 * math.sqrt(2) + 1e-9, "marker approximate within jitter")
	end)
	T.test("detect result never contains item, rarity or node id", function()
		local core, clock, _, node = setup()
		clock:advance(0.25)
		local r = core:handleDetect(A, F.obs(near(node), "detector_starter"))
		for k, v in r do
			T.truthy(k ~= "itemId" and k ~= "rarity" and k ~= "nodeId" and k ~= "loot", "leak key " .. k)
			T.truthy(v ~= node.id and v ~= node.loot.itemId, "leak value")
		end
	end)
	T.test("detector required (shovel cannot detect)", function()
		local core, clock, _, node = setup()
		clock:advance(0.25)
		T.eq(core:handleDetect(A, F.obs(near(node), "shovel_basic")).code, "WRONG_TOOL")
	end)

	T.suite("dig validation")
	T.test("rejects too far, wrong tool, wrong zone, forged token, cooldown spam, dead, equip swap", function()
		local core, clock, _, node = setup()
		local tok = F.tokenFor(core, clock, A, node)
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node, 6), "shovel_basic"), tok).code, "TOO_FAR")
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "detector_starter"), tok).code, "WRONG_TOOL")
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "diving_knife"), tok).code, "WRONG_TOOL")
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic", { zoneId = "zone_2" }), tok).code, "WRONG_ZONE")
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic"), "deadbeefdeadbeefdead").code, "BAD_TOKEN")
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic"), 12345).code, "BAD_PAYLOAD")
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic", { alive = false }), tok).code, "DEAD")
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic", { equipReady = false }), tok).code, "EQUIP_SWAP")
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic", { losClear = function()
			return false
		end }), tok).code, "OBSTRUCTED")
		T.eq(node.hp, node.hpMax, "no progress from rejected hits")
		T.eq(node.state, "HIDDEN")
		clock:advance(1)
		local r = core:handleDig(A, F.obs(near(node), "shovel_basic"), tok)
		T.eq(r.code, "HIT")
		local accepted = 0
		for _ = 1, 10 do
			clock:advance(0.1)
			local s = core:handleDig(A, F.obs(near(node), "shovel_basic"), tok)
			if s.ok then
				accepted += 1
			else
				T.truthy(s.code == "COOLDOWN" or s.code == "RATE_LIMITED", s.code)
			end
		end
		T.eq(accepted, 1, "1.0 s interval: exactly one more hit in 1.0 s of spam")
	end)
	T.test("token expires after 15 s without use", function()
		local core, clock, _, node = setup()
		local tok = F.tokenFor(core, clock, A, node)
		clock:advance(15.5)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic"), tok).code, "TOKEN_EXPIRED")
	end)

	T.suite("progressive reveal")
	T.test("progress and stages increase; identity only private and at stage >= 3", function()
		local core, clock, _, node = setup()
		local tok = F.tokenFor(core, clock, A, node)
		local lastProgress, lastStage = 0, 0
		local sawRarityBeforeItem = false
		for _ = 1, 20 do
			clock:advance(1)
			local r = core:handleDig(A, F.obs(near(node), "shovel_basic"), tok)
			T.truthy(r.ok, tostring(r.code))
			if r.code == "COMPLETE" then
				T.eq(r.stage, 4)
				T.eq(r.reward.itemId, node.loot.itemId)
				break
			end
			T.truthy(r.progress > lastProgress)
			T.truthy(r.stage >= lastStage)
			if r.stage < 2 then
				T.eq(r.reveal.rarity, nil)
			end
			if r.stage < 3 then
				T.eq(r.reveal.itemId, nil)
			end
			if r.reveal.rarity and not r.reveal.itemId then
				sawRarityBeforeItem = true
			end
			lastProgress, lastStage = r.progress, r.stage
		end
		local _ = sawRarityBeforeItem
	end)
	T.test("completion grants exactly the pre-rolled loot to the bag once", function()
		local core, clock, config, node = setup()
		local profile = core.profiles:get(A)
		local tok = F.tokenFor(core, clock, A, node)
		local r, hits = digOut(core, clock, A, node, tok)
		T.eq(r.code, "COMPLETE")
		T.eq(r.destination, "bag")
		T.eq(hits, math.ceil(node.hpMax / config.shovels.shovel_basic.power), "ceil(HP/power) hits")
		T.eq(Inventory.count(profile.bag, node.loot.itemId), node.loot.quantity)
		T.eq(core.world.nodes[node.id], nil, "node removed")
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic"), tok).code, "BAD_TOKEN", "token consumed")
		T.eq(Inventory.count(profile.bag, node.loot.itemId), node.loot.quantity, "no double reward")
		T.eq(#core.world.pendingReplacements, 1, "replacement scheduled")
	end)

	T.suite("contention")
	T.test("second player cannot see/claim a node owned by first; sees no signal from it", function()
		local core, clock, _, node = setup()
		local tokA = F.tokenFor(core, clock, A, node)
		local tokB = F.tokenFor(core, clock, B, node) -- both got tokens while HIDDEN
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic"), tokA).code, "HIT")
		T.eq(node.ownerUserId, A)
		clock:advance(1)
		T.eq(core:handleDig(B, F.obs(near(node, -1), "shovel_basic"), tokB).code, "BAD_TOKEN", "B token invalidated by claim")
		clock:advance(0.25)
		local r = core:handleDetect(B, F.obs(near(node, -1), "detector_starter"))
		T.eq(r.code, "NO_SIGNAL", "owned node invisible to B")
		clock:advance(0.25)
		local rA = core:handleDetect(A, F.obs(near(node), "detector_starter"))
		T.eq(rA.code, "MARKER", "owner still sees own dig")
		T.truthy(rA.ownClaim)
	end)
	T.test("simultaneous final hits from both players complete exactly once", function()
		local core, clock, _, node = setup()
		local tokA = F.tokenFor(core, clock, A, node)
		local tokB = F.tokenFor(core, clock, B, node)
		node.hp = 10 -- one hit from completion, still HIDDEN (unclaimed)
		clock:advance(1)
		local rA = core:handleDig(A, F.obs(near(node), "shovel_basic"), tokA)
		local rB = core:handleDig(B, F.obs(near(node, -1), "shovel_basic"), tokB) -- same server timestamp
		T.eq(rA.code, "COMPLETE")
		T.truthy(not rB.ok, "B rejected: " .. tostring(rB.code))
		local total = Inventory.count(core.profiles:get(A).bag, node.loot.itemId) + Inventory.count(core.profiles:get(B).bag, node.loot.itemId)
		T.eq(total, node.loot.quantity, "exactly one reward")
		T.eq(core.world.stats.completed, 1)
	end)
	T.test("one active claim per player", function()
		local core, clock = F.core()
		core:playerJoined(A)
		core:tick(0, {})
		local ids = {}
		for id in core.world.nodes do
			table.insert(ids, id)
		end
		table.sort(ids)
		local n1, n2 = core.world.nodes[ids[1]], core.world.nodes[ids[2]]
		local t1 = F.tokenFor(core, clock, A, n1)
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(n1), "shovel_basic"), t1).code, "HIT")
		local t2 = F.tokenFor(core, clock, A, n2)
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(n2), "shovel_basic"), t2).code, "ALREADY_CLAIMING")
		T.eq(n2.hp, n2.hpMax)
	end)

	T.suite("abandon / despawn (fake clock)")
	T.test("30 s inactivity releases claim, progress preserved, other player continues", function()
		local core, clock, _, node = setup()
		local tokA = F.tokenFor(core, clock, A, node)
		clock:advance(1)
		core:handleDig(A, F.obs(near(node), "shovel_basic"), tokA)
		local hpAfter = node.hp
		local hitAt = node.lastHitAt
		clock:set(hitAt + 29.9)
		core:tick(0.1, {})
		T.eq(node.state, "DIGGING", "still owned at 29.9 s")
		clock:set(hitAt + 30.0)
		core:tick(0.1, {})
		T.eq(node.state, "ABANDONED", "released at 30 s")
		T.eq(node.ownerUserId, nil)
		T.eq(node.hp, hpAfter, "progress kept")
		T.eq(core.world.activeClaims[A], nil)
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic"), tokA).code, "BAD_TOKEN", "old token invalid")
		local tokB = F.tokenFor(core, clock, B, node)
		clock:advance(1)
		local r = core:handleDig(B, F.obs(near(node, -1), "shovel_basic"), tokB)
		T.eq(r.code, "HIT")
		T.eq(node.ownerUserId, B)
		T.eq(node.hp, hpAfter - 20, "B continues from preserved progress")
	end)
	T.test("60 s without valid hit despawns; replacement after 5-10 s at a different valid point", function()
		local core, clock, config, node = setup()
		local tokA = F.tokenFor(core, clock, A, node)
		clock:advance(1)
		core:handleDig(A, F.obs(near(node), "shovel_basic"), tokA)
		local hitAt = node.lastHitAt
		local playerPos = near(node, 3)
		clock:set(hitAt + 59.9)
		core:tick(0.1, {})
		T.truthy(core.world.nodes[node.id] ~= nil, "exists at 59.9 s")
		clock:set(hitAt + 60)
		core:tick(0.1, {})
		T.eq(core.world.nodes[node.id], nil, "despawned at 60 s")
		T.eq(core.world.stats.despawned, 1)
		local due = core.world.pendingReplacements[1].dueAt
		T.truthy(due - (hitAt + 60) >= 5 - 1e-9 and due - (hitAt + 60) <= 10 + 1e-9, "delay in [5,10]")
		local before = {}
		for id in core.world.nodes do
			before[id] = true
		end
		clock:set(due)
		core:tick(0.1, { [A] = F.obs(playerPos, "shovel_basic") })
		local newNode
		for id, n in core.world.nodes do
			if not before[id] then
				newNode = n
			end
		end
		T.truthy(newNode ~= nil, "replacement spawned")
		T.truthy(Vec.dist(newNode.pos, node.pos) >= config.digging.replacementMinDistanceFromOld, "different location")
		T.truthy(Vec.distXZ(newNode.pos, playerPos) >= config.digging.replacementMinDistanceFromPlayer, "not under player")
		for _, other in core.world.nodes do
			if other ~= newNode then
				T.truthy(Vec.dist(other.pos, newNode.pos) >= 6, "separation")
			end
		end
	end)
	T.test("disconnect releases claim immediately; same 60 s timer applies", function()
		local core, clock, _, node = setup()
		local tokA = F.tokenFor(core, clock, A, node)
		clock:advance(1)
		core:handleDig(A, F.obs(near(node), "shovel_basic"), tokA)
		local hitAt = node.lastHitAt
		clock:advance(5)
		core:playerLeft(A)
		T.eq(node.state, "ABANDONED")
		T.eq(node.ownerUserId, nil)
		clock:set(hitAt + 60)
		core:tick(0.1, {})
		T.eq(core.world.nodes[node.id], nil, "despawned 60 s after last hit, not after disconnect")
	end)
	T.test("death releases claim and grants no partial reward", function()
		local core, clock, _, node = setup()
		local profile = core.profiles:get(A)
		local tokA = F.tokenFor(core, clock, A, node)
		clock:advance(1)
		core:handleDig(A, F.obs(near(node), "shovel_basic"), tokA)
		core:onDeath(A)
		T.eq(node.state, "ABANDONED")
		T.eq(Inventory.usedSlots(profile.bag), 0)
		clock:advance(1)
		T.eq(core:handleDig(A, F.obs(near(node), "shovel_basic", { alive = false }), tokA).code, "DEAD")
	end)

	T.suite("full bag / pending")
	T.test("full bag -> pending; next final hit blocked; claim pending restores", function()
		local core, clock, config, node = setup()
		local profile = core.profiles:get(A)
		for i = 1, profile.bag.slots do
			table.insert(profile.bag.stacks, { itemId = "urchin_spine", qty = 50 })
		end
		local tok = F.tokenFor(core, clock, A, node)
		local r = digOut(core, clock, A, node, tok)
		T.eq(r.code, "COMPLETE")
		T.eq(r.destination, "pending")
		T.eq(profile.pendingDig[1].itemId, node.loot.itemId)
		T.eq(profile.pendingDig[1].qty, node.loot.quantity)
		-- second node: final hit must be refused, without mutation
		clock:advance(31)
		core:tick(0, {})
		local node2 = F.anyNode(core.world)
		F.isolate(core, node2)
		local tok2 = F.tokenFor(core, clock, A, node2)
		node2.hp = 5
		clock:advance(1)
		local r2 = core:handleDig(A, F.obs(near(node2), "shovel_basic"), tok2)
		T.eq(r2.code, "PENDING_FULL")
		T.eq(node2.hp, 5, "not mutated")
		T.eq(node2.state, "HIDDEN", "not claimed")
		clock:advance(1)
		T.eq(core:handleClaimPending(A, F.obs(near(node2), nil)).code, "BAG_FULL")
		table.remove(profile.bag.stacks, 1)
		clock:advance(1)
		T.eq(core:handleClaimPending(A, F.obs(near(node2), nil)).code, "OK")
		T.eq(profile.pendingDig, nil)
		T.eq(Inventory.count(profile.bag, node.loot.itemId), node.loot.quantity)
		clock:advance(1)
		T.eq(core:handleClaimPending(A, F.obs(near(node2), nil)).code, "NO_PENDING", "no duplicate claim")
		local _ = config
	end)
	T.test("pending survives rejoin within the same server (in-memory adapter)", function()
		local core = setup()
		local profile = core.profiles:get(A)
		profile.pendingDig = { { itemId = "zinc", qty = 2 } }
		core:playerLeft(A)
		local again = core:playerJoined(A)
		T.eq(again.pendingDig[1].itemId, "zinc")
	end)
end
