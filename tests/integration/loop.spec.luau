-- End-to-end M1 loop through GameCore with two simulated players (headless, fake clock).
local T = require("../TestKit")
local F = require("../Fixtures")
local Inventory = require("../../src/server/Core/Inventory")
local Vec = F.Vec

return function()
	T.suite("integration: full loop x2 players")
	T.test("spawn -> detect -> dig -> bag -> sell at Finn; second player concurrent elsewhere", function()
		local core, clock = F.core({ seed = 777 })
		local A, B = 1, 2
		core:playerJoined(A)
		core:playerJoined(B)
		core:tick(0, {})
		local ids = {}
		for id in core.world.nodes do
			table.insert(ids, id)
		end
		table.sort(ids)
		local nA, nB = core.world.nodes[ids[1]], core.world.nodes[ids[#ids]]
		local function walkToken(user, node)
			-- approach from 7 studs to 1 stud, polling detector at 4 Hz
			local token
			for d = 7, 1, -0.5 do
				clock:advance(0.25)
				local r = core:handleDetect(user, F.obs(Vec.new(node.pos.X + d, node.pos.Y, node.pos.Z), "detector_starter"))
				if r.token then
					token = r.token
				end
			end
			return token
		end
		local tA, tB = walkToken(A, nA), walkToken(B, nB)
		T.truthy(tA and tB, "both got tokens")
		local doneA, doneB = false, false
		for _ = 1, 20 do
			clock:advance(1)
			local posA = Vec.new(nA.pos.X + 1, nA.pos.Y, nA.pos.Z)
			local posB = Vec.new(nB.pos.X + 1, nB.pos.Y, nB.pos.Z)
			if not doneA then
				local r = core:handleDig(A, F.obs(posA, "shovel_basic"), tA)
				T.truthy(r.ok, "A " .. tostring(r.code))
				doneA = r.code == "COMPLETE"
			end
			if not doneB then
				local r = core:handleDig(B, F.obs(posB, "shovel_basic"), tB)
				T.truthy(r.ok, "B " .. tostring(r.code))
				doneB = r.code == "COMPLETE"
			end
			core:tick(1, { [A] = F.obs(posA, "shovel_basic"), [B] = F.obs(posB, "shovel_basic") })
		end
		T.truthy(doneA and doneB, "both completed")
		local pA = core.profiles:get(A)
		T.eq(Inventory.count(pA.bag, nA.loot.itemId), nA.loot.quantity)
		local price = core.config.items[nA.loot.itemId].sell * nA.loot.quantity
		clock:advance(1)
		local s = core:handleSell(A, F.obs(Vec.new(0, 2, -10), nil, { nearMerchant = true, inStation = true, underwater = false }), "sell-1", nA.loot.itemId, nA.loot.quantity)
		T.eq(s.code, "OK")
		T.eq(pA.credits, 250 + price)
		T.eq(pA.stats.digs, 1)
		print(string.format("      A dug %s x%d (%s) -> sold for %d CR; B dug %s x%d", nA.loot.itemId, nA.loot.quantity, nA.loot.rarity, price, nB.loot.itemId, nB.loot.quantity))
	end)
	T.test("security counters record rejected payloads and rate limits", function()
		local core = F.core()
		core:playerJoined(1)
		for _ = 1, 10 do
			core:handleDig(1, F.obs(Vec.new(0, 0, 0), "shovel_basic"), nil)
		end
		T.eq(core.security.rejectedPayloads, 4)
		T.eq(core.security.rateLimited, 6)
		T.eq(core:handleDig(999, F.obs(Vec.new(0, 0, 0), "shovel_basic"), "x").code, "NOT_READY", "unknown player")
	end)
end
