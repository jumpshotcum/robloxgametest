--!strict
-- Bible §6: server-validated shovel hit, first-hit claim, progressive private reveal,
-- atomic final reward (bag or pending pickup), exactly-once completion.
-- No yields anywhere in dig(): the whole validation + mutation is one atomic step.

local Vec = require("./Vec")
local Inventory = require("./Inventory")

local Digging = {}

export type DigContext = {
	userId: number,
	tokenId: string,
	playerPos: Vec.Pos,
	shovelId: string?, -- server-observed equipped shovel, nil if none
	equipReady: boolean, -- equip swap delay elapsed
	inZone: boolean,
	alive: boolean,
	losClear: boolean,
	profile: any,
}

local function fail(code: string)
	return { ok = false, code = code }
end

local function revealFor(node: any, stage: number)
	-- Private to the digger only. Stage 1: shape, 2: rarity tint, 3: item identity.
	local reveal: { [string]: any } = {}
	if stage >= 2 then
		reveal.rarity = node.loot.rarity
	end
	if stage >= 3 then
		reveal.itemId = node.loot.itemId
	end
	return reveal
end

function Digging.dig(world: any, ctx: DigContext)
	local config = world.config
	local now = world.clock:now()
	local userId = ctx.userId
	local profile = ctx.profile
	if not ctx.alive then
		return fail("DEAD")
	end
	local shovel = ctx.shovelId and config.shovels[ctx.shovelId]
	if not shovel or not profile.ownedEquipment[ctx.shovelId :: string] then
		return fail("WRONG_TOOL")
	end
	if not ctx.equipReady then
		return fail("EQUIP_SWAP")
	end
	if not ctx.inZone then
		return fail("WRONG_ZONE")
	end
	local last = world.lastDigAt[userId]
	if last and now - last < shovel.interval - config.digging.intervalToleranceSec then
		return fail("COOLDOWN")
	end
	local token = world.tokens[userId]
	if not token or token.id ~= ctx.tokenId then
		return fail("BAD_TOKEN")
	end
	if now > token.expiresAt then
		world.tokens[userId] = nil
		return fail("TOKEN_EXPIRED")
	end
	local node = world.nodes[token.nodeId]
	if not node then
		return fail("NODE_GONE")
	end
	if node.revision ~= token.revision then
		return fail("STALE_TOKEN")
	end
	if node.state == "DIGGING" and node.ownerUserId ~= userId then
		return fail("CLAIMED_BY_OTHER")
	end
	local claimed = world.activeClaims[userId]
	if node.state ~= "DIGGING" and claimed ~= nil and claimed ~= node.id then
		return fail("ALREADY_CLAIMING")
	end
	if Vec.dist(ctx.playerPos, node.pos) > config.digging.maxDigDistance then
		return fail("TOO_FAR")
	end
	if not ctx.losClear then
		return fail("OBSTRUCTED")
	end

	local newHp = node.hp - shovel.power
	local isFinal = newHp <= 0
	local batch = { { itemId = node.loot.itemId, qty = node.loot.quantity } }
	local destination = nil
	if isFinal then
		if Inventory.canAddBatch(config, profile.bag, batch) then
			destination = "bag"
		elseif profile.pendingDig == nil then
			destination = "pending"
		else
			-- Bible §6: block further final hits until pending is collected; nothing mutated.
			return fail("PENDING_FULL")
		end
	end

	-- === commit (no yields below) ===
	world.lastDigAt[userId] = now
	if node.state ~= "DIGGING" then
		node.state = "DIGGING"
		node.ownerUserId = userId
		node.revision += 1
		world.activeClaims[userId] = node.id
		-- revoke every other player's token for this node; keep the claimant's
		for otherId, t in world.tokens do
			if otherId ~= userId and t.nodeId == node.id then
				world.tokens[otherId] = nil
			end
		end
		token.revision = node.revision
		world:log("claim " .. node.id .. " by " .. tostring(userId))
	end
	node.hp = math.max(0, newHp)
	node.lastHitAt = now
	token.expiresAt = now + config.detection.tokenTtlSec

	local stages = config.digging.revealStages
	if isFinal then
		if destination == "bag" then
			local added = Inventory.addBatch(config, profile.bag, batch)
			assert(added, "bag add failed after capacity check")
		else
			profile.pendingDig = batch
		end
		profile.stats.digs += 1
		world.stats.completed += 1
		world:removeNode(node, "complete", true)
		world.tokens[userId] = nil
		return {
			ok = true,
			code = "COMPLETE",
			progress = 1,
			stage = stages,
			destination = destination,
			reward = { itemId = node.loot.itemId, qty = node.loot.quantity, rarity = node.loot.rarity },
		}
	end
	local progress = 1 - node.hp / node.hpMax
	local stage = math.floor(progress * stages)
	return { ok = true, code = "HIT", progress = progress, stage = stage, reveal = revealFor(node, stage), nodePos = node.pos }
end

-- Collect pending pickup into the bag (whole batch or nothing).
function Digging.claimPending(config: any, profile: any)
	if profile.pendingDig == nil then
		return { ok = false, code = "NO_PENDING" }
	end
	if not Inventory.canAddBatch(config, profile.bag, profile.pendingDig) then
		return { ok = false, code = "BAG_FULL" }
	end
	local added = Inventory.addBatch(config, profile.bag, profile.pendingDig)
	assert(added, "pending add failed after capacity check")
	profile.pendingDig = nil
	return { ok = true, code = "OK" }
end

return Digging
