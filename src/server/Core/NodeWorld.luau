--!strict
-- Hidden loot node lifecycle for one zone (Bible §6). Server memory only; never replicated.
--
-- States (mapping to Bible state machine, see docs/DECISIONS.md D-006):
--   HIDDEN     no owner, untouched                    (Bible HIDDEN)
--   DIGGING    owner set by first valid shovel hit    (Bible CLAIMED + DIGGING)
--   ABANDONED  owner released after 30 s / disconnect / death, progress kept (Bible ABANDONED)
--   complete   final hit commits reward to bag or pending in the same non-yielding step,
--              node is removed and a replacement is scheduled (Bible COMPLETE/RESERVED -> CLAIMED_REWARD -> RESPAWN)
--   despawn    60 s without valid hit: removed, replacement scheduled at a different point (Bible DESPAWN -> RESPAWN)
--
-- Every mutation here is synchronous (no yields), so Roblox's single Lua thread makes it atomic.

local Vec = require("./Vec")
local Rng = require("./Rng")
local LootTable = require("./LootTable")

export type NodeState = "HIDDEN" | "DIGGING" | "ABANDONED"

export type Node = {
	id: string,
	revision: number,
	zoneId: string,
	pos: Vec.Pos,
	spawnIndex: number,
	sedimentId: string,
	hpMax: number,
	hp: number,
	loot: LootTable.Loot,
	state: NodeState,
	ownerUserId: number?,
	createdAt: number,
	lastHitAt: number?,
}

export type Token = { id: string, nodeId: string, revision: number, expiresAt: number }

local NodeWorld = {}
NodeWorld.__index = NodeWorld

export type NodeWorldParams = {
	config: any,
	clock: any,
	rng: Rng.Rng,
	zoneId: string,
	spawnPoints: { Vec.Pos },
}

function NodeWorld.new(params: NodeWorldParams)
	local self = setmetatable({}, NodeWorld)
	self.config = params.config
	self.clock = params.clock
	self.rng = params.rng
	self.zoneId = params.zoneId
	self.zoneCfg = params.config.zones[params.zoneId]
	assert(self.zoneCfg, "unknown zone")
	self.spawnPoints = params.spawnPoints
	assert(#self.spawnPoints > 0, "no spawn points")
	self.nodes = {} :: { [string]: Node }
	self.nodeCount = 0
	self.nextSeq = 0
	self.pendingReplacements = {} :: { { dueAt: number, oldPos: Vec.Pos } }
	self.tokens = {} :: { [number]: Token }
	self.activeClaims = {} :: { [number]: string }
	self.lastDigAt = {} :: { [number]: number }
	self.lastDensityAt = -math.huge
	self.audit = {} :: { string }
	self.stats = { spawned = 0, completed = 0, despawned = 0, abandoned = 0 }
	return self
end

function NodeWorld:log(msg: string)
	table.insert(self.audit, "[" .. tostring(math.floor(self.clock:now() * 100) / 100) .. "] " .. msg)
	if #self.audit > 500 then
		table.remove(self.audit, 1)
	end
end

function NodeWorld:targetCount(playersInZone: number): number
	local z = self.zoneCfg
	local maxP = self.config.server.maxPlayers
	local p = math.clamp(playersInZone, 0, maxP)
	return z.nodeMin + math.floor((z.nodeMax - z.nodeMin) * p / maxP + 0.5)
end

function NodeWorld:_pointValid(p: Vec.Pos, oldPos: Vec.Pos?, playerPositions: { Vec.Pos }): boolean
	local d = self.config.digging
	for _, n in self.nodes do
		if Vec.dist(n.pos, p) < d.minNodeSeparation then
			return false
		end
	end
	if oldPos and Vec.dist(oldPos, p) < d.replacementMinDistanceFromOld then
		return false
	end
	for _, pp in playerPositions do
		if Vec.distXZ(pp, p) < d.replacementMinDistanceFromPlayer then
			return false
		end
	end
	return true
end

function NodeWorld:_choosePoint(oldPos: Vec.Pos?, playerPositions: { Vec.Pos }): (Vec.Pos?, number?)
	local n = #self.spawnPoints
	for _ = 1, 24 do
		local i = self.rng:nextInteger(1, n)
		local p = self.spawnPoints[i]
		if self:_pointValid(p, oldPos, playerPositions) then
			return p, i
		end
	end
	local start = self.rng:nextInteger(1, n)
	for k = 0, n - 1 do
		local i = ((start - 1 + k) % n) + 1
		local p = self.spawnPoints[i]
		if self:_pointValid(p, oldPos, playerPositions) then
			return p, i
		end
	end
	return nil, nil
end

function NodeWorld:spawnNode(oldPos: Vec.Pos?, playerPositions: { Vec.Pos }?): Node?
	local pos, index = self:_choosePoint(oldPos, playerPositions or {})
	if not pos then
		return nil
	end
	local keys = {}
	for k in self.zoneCfg.sedimentWeights do
		table.insert(keys, k)
	end
	table.sort(keys)
	local sedEntries = {}
	for _, k in keys do
		table.insert(sedEntries, { key = k, weight = self.zoneCfg.sedimentWeights[k] })
	end
	local sedimentId = Rng.weighted(self.rng, sedEntries)
	local sed = self.config.sediments[sedimentId]
	local hp = self.rng:nextInteger(sed.hpMin, sed.hpMax)
	self.nextSeq += 1
	local node: Node = {
		id = self.zoneId .. "_n" .. tostring(self.nextSeq),
		revision = 1,
		zoneId = self.zoneId,
		pos = pos,
		spawnIndex = index :: number,
		sedimentId = sedimentId,
		hpMax = hp,
		hp = hp,
		loot = LootTable.roll(self.rng, self.config, self.zoneId),
		state = "HIDDEN",
		ownerUserId = nil,
		createdAt = self.clock:now(),
		lastHitAt = nil,
	}
	self.nodes[node.id] = node
	self.nodeCount += 1
	self.stats.spawned += 1
	self:log("spawn " .. node.id)
	return node
end

function NodeWorld:_invalidateTokensFor(nodeId: string)
	for userId, t in self.tokens do
		if t.nodeId == nodeId then
			self.tokens[userId] = nil
		end
	end
end

function NodeWorld:_scheduleReplacement(oldPos: Vec.Pos)
	local z = self.zoneCfg
	local delay = self.rng:nextInteger(z.replaceDelayMin * 1000, z.replaceDelayMax * 1000) / 1000
	table.insert(self.pendingReplacements, { dueAt = self.clock:now() + delay, oldPos = oldPos })
end

-- Removes node; optionally schedules a replacement elsewhere.
function NodeWorld:removeNode(node: Node, reason: string, replace: boolean)
	if self.nodes[node.id] == nil then
		return
	end
	self.nodes[node.id] = nil
	self.nodeCount -= 1
	if node.ownerUserId and self.activeClaims[node.ownerUserId] == node.id then
		self.activeClaims[node.ownerUserId] = nil
	end
	self:_invalidateTokensFor(node.id)
	node.revision += 1
	if replace then
		self:_scheduleReplacement(node.pos)
	end
	self:log(reason .. " " .. node.id)
end

function NodeWorld:abandon(node: Node, reason: string)
	if node.state ~= "DIGGING" then
		return
	end
	local owner = node.ownerUserId
	node.state = "ABANDONED"
	node.ownerUserId = nil
	node.revision += 1
	if owner and self.activeClaims[owner] == node.id then
		self.activeClaims[owner] = nil
	end
	self:_invalidateTokensFor(node.id)
	self.stats.abandoned += 1
	self:log("abandon(" .. reason .. ") " .. node.id)
end

-- Disconnect/death: release claim immediately; the same 60 s despawn timer keeps running.
function NodeWorld:releasePlayer(userId: number, reason: string)
	local nodeId = self.activeClaims[userId]
	if nodeId then
		local node = self.nodes[nodeId]
		if node and node.ownerUserId == userId then
			self:abandon(node, reason)
		end
		self.activeClaims[userId] = nil
	end
	self.tokens[userId] = nil
end

-- playerPositions: positions of players currently inside this zone.
function NodeWorld:tick(playerPositions: { Vec.Pos })
	local now = self.clock:now()
	local d = self.config.digging
	local toRemove = {}
	for _, node in self.nodes do
		if node.lastHitAt then
			local idle = now - node.lastHitAt
			if node.state == "DIGGING" and idle >= d.claimReleaseSec then
				self:abandon(node, "inactive")
			end
			if (node.state == "DIGGING" or node.state == "ABANDONED") and idle >= d.despawnSec then
				table.insert(toRemove, node)
			end
		end
	end
	for _, node in toRemove do
		self.stats.despawned += 1
		self:removeNode(node, "despawn", true)
	end
	local remaining = {}
	for _, r in self.pendingReplacements do
		if r.dueAt <= now then
			if not self:spawnNode(r.oldPos, playerPositions) then
				table.insert(remaining, r) -- no valid point right now; retry next tick
			end
		else
			table.insert(remaining, r)
		end
	end
	self.pendingReplacements = remaining
	if now - self.lastDensityAt >= d.densityRecomputeSec then
		self.lastDensityAt = now
		local target = self:targetCount(#playerPositions)
		local current = self.nodeCount + #self.pendingReplacements
		if current < target then
			for _ = 1, target - current do
				if not self:spawnNode(nil, playerPositions) then
					break
				end
			end
		elseif current > target then
			-- trim gradually; never remove nodes with progress or owners
			local ids = {}
			for id, node in self.nodes do
				if node.state == "HIDDEN" and node.hp == node.hpMax then
					table.insert(ids, id)
				end
			end
			table.sort(ids)
			local limit = math.min(d.maxIdleRemovalsPerRecompute, current - target)
			for i = 1, math.min(limit, #ids) do
				self:removeNode(self.nodes[ids[i]], "trim", false)
			end
		end
	end
end

function NodeWorld:countByState(): { [string]: number }
	local c = { HIDDEN = 0, DIGGING = 0, ABANDONED = 0 }
	for _, n in self.nodes do
		c[n.state] += 1
	end
	return c
end

return NodeWorld
