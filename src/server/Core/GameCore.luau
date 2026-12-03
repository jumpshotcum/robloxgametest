--!strict
-- Composition root for one server's gameplay domain (M1). Roblox-free so the full loop is
-- testable headless. Remote handlers take RAW client arguments plus a server-observed context
-- (positions, equipped tool, zone) produced by the Roblox glue from server-side instances.
-- The client-supplied player identity is never used: userId comes from the remote's Player.

local Rng = require("./Rng")
local Vec = require("./Vec")
local ProfileStore = require("./ProfileStore")
local NodeWorld = require("./NodeWorld")
local Detection = require("./Detection")
local Digging = require("./Digging")
local Combat = require("./Combat")
local Vitals = require("./Vitals")
local Economy = require("./Economy")
local Inventory = require("./Inventory")
local RateLimiter = require("./RateLimiter")
local Validate = require("./Validate")
local PublicConfig = require("./PublicConfig")
local ConfigValidator = require("./ConfigValidator")

export type Observation = {
	pos: Vec.Pos,
	lookDir: Vec.Pos,
	alive: boolean,
	zoneId: string?,
	inStation: boolean,
	underwater: boolean,
	equippedToolId: string?,
	equipReady: boolean,
	nearMerchant: boolean,
	losClear: ((target: Vec.Pos) -> boolean)?,
}

local GameCore = {}
GameCore.__index = GameCore

export type Params = {
	config: any,
	clock: any,
	rng: Rng.Rng,
	zoneId: string,
	spawnPoints: { Vec.Pos },
}

function GameCore.new(p: Params)
	local errs = ConfigValidator.validate(p.config)
	assert(#errs == 0, "invalid config: " .. table.concat(errs, "; "))
	local self = setmetatable({}, GameCore)
	self.config = p.config
	self.clock = p.clock
	self.rng = p.rng
	self.zoneId = p.zoneId
	self.profiles = ProfileStore.new(p.config)
	self.world = NodeWorld.new({ config = p.config, clock = p.clock, rng = p.rng, zoneId = p.zoneId, spawnPoints = p.spawnPoints })
	self.combat = Combat.new(p.config, p.clock, p.rng)
	self.limiter = RateLimiter.new(p.config.rateLimits, p.clock)
	self.vitals = {} :: { [number]: Vitals.State }
	self.online = {} :: { [number]: boolean }
	self.security = { rejectedPayloads = 0, rateLimited = 0 }
	self.publicConfig = PublicConfig.build(p.config)
	return self
end

function GameCore:playerJoined(userId: number)
	local profile = self.profiles:load(userId)
	self.online[userId] = true
	local diveSet = self.config.diveSets[profile.equipped.diveSet]
	self.vitals[userId] = Vitals.new(diveSet, self.clock:now())
	return profile
end

function GameCore:playerLeft(userId: number)
	self.world:releasePlayer(userId, "disconnect")
	self.limiter:forget(userId)
	self.online[userId] = nil
	self.vitals[userId] = nil
end

function GameCore:_profile(userId: number)
	if not self.online[userId] then
		return nil
	end
	return self.profiles:get(userId)
end

local function reject(self, code: string)
	if code == "RATE_LIMITED" then
		self.security.rateLimited += 1
	else
		self.security.rejectedPayloads += 1
	end
	return { ok = false, code = code }
end

local function alive(self, userId: number, obs: Observation): boolean
	local v = self.vitals[userId]
	return obs.alive and v ~= nil and not v.dead
end

function GameCore:handleDetect(userId: number, obs: Observation)
	local profile = self:_profile(userId)
	if not profile then
		return reject(self, "NOT_READY")
	end
	if not self.limiter:allow(userId, "detect") then
		return reject(self, "RATE_LIMITED")
	end
	if not alive(self, userId, obs) then
		return { ok = false, code = "DEAD", intensity = 0 }
	end
	local detectorId = obs.equippedToolId
	if not (detectorId and self.config.detectors[detectorId] and profile.ownedEquipment[detectorId]) then
		return { ok = false, code = "WRONG_TOOL", intensity = 0 }
	end
	if not obs.equipReady then
		return { ok = false, code = "EQUIP_SWAP", intensity = 0 }
	end
	return Detection.detect(self.world, userId, obs.pos, detectorId, obs.zoneId == self.zoneId)
end

function GameCore:handleDig(userId: number, obs: Observation, tokenArg: any)
	local profile = self:_profile(userId)
	if not profile then
		return reject(self, "NOT_READY")
	end
	if not self.limiter:allow(userId, "dig") then
		return reject(self, "RATE_LIMITED")
	end
	if not Validate.shortString(tokenArg, 64) then
		return reject(self, "BAD_PAYLOAD")
	end
	local los = true
	local tok = self.world.tokens[userId]
	local node = tok and self.world.nodes[tok.nodeId]
	if node and obs.losClear then
		los = obs.losClear(node.pos)
	end
	local shovelId = obs.equippedToolId
	if shovelId and not self.config.shovels[shovelId] then
		shovelId = nil
	end
	return Digging.dig(self.world, {
		userId = userId,
		tokenId = tokenArg,
		playerPos = obs.pos,
		shovelId = shovelId,
		equipReady = obs.equipReady,
		inZone = obs.zoneId == self.zoneId,
		alive = alive(self, userId, obs),
		losClear = los,
		profile = profile,
	})
end

function GameCore:handleAttack(userId: number, obs: Observation, mobIdArg: any)
	local profile = self:_profile(userId)
	if not profile then
		return reject(self, "NOT_READY")
	end
	if not self.limiter:allow(userId, "combat") then
		return reject(self, "RATE_LIMITED")
	end
	if not Validate.shortString(mobIdArg, 64) then
		return reject(self, "BAD_PAYLOAD")
	end
	local mob = self.combat.mobs[mobIdArg]
	local los = true
	if mob and obs.losClear then
		los = obs.losClear(mob.pos)
	end
	local weaponId = obs.equippedToolId
	if weaponId and not self.config.weapons[weaponId] then
		weaponId = nil
	end
	local result = self.combat:attack({
		userId = userId,
		mobId = mobIdArg,
		playerPos = obs.pos,
		lookDir = obs.lookDir,
		weaponId = weaponId,
		equipReady = obs.equipReady,
		alive = alive(self, userId, obs),
		inSafeZone = obs.inStation,
		losClear = los,
		profile = profile,
		getProfile = function(id: number)
			return self:_profile(id)
		end,
	})
	if result.ok then
		local v = self.vitals[userId]
		if v then
			v.lastCombatAt = self.clock:now()
		end
	end
	return result
end

function GameCore:handleSell(userId: number, obs: Observation, requestIdArg: any, itemIdArg: any, qtyArg: any)
	local profile = self:_profile(userId)
	if not profile then
		return reject(self, "NOT_READY")
	end
	if not self.limiter:allow(userId, "economy") then
		return reject(self, "RATE_LIMITED")
	end
	if not Validate.shortString(requestIdArg, 40) or not Validate.knownId(itemIdArg, self.config.items) then
		return reject(self, "BAD_PAYLOAD")
	end
	if not Validate.integerInRange(qtyArg, 1, self.config.economy.maxSellQuantity) then
		return reject(self, "BAD_QUANTITY")
	end
	if not obs.nearMerchant then
		return { ok = false, code = "NOT_AT_MERCHANT" }
	end
	return Economy.sell(self.config, profile, requestIdArg, itemIdArg, qtyArg)
end

function GameCore:handleClaimPending(userId: number, _obs: Observation)
	local profile = self:_profile(userId)
	if not profile then
		return reject(self, "NOT_READY")
	end
	if not self.limiter:allow(userId, "interact") then
		return reject(self, "RATE_LIMITED")
	end
	return Digging.claimPending(self.config, profile)
end

-- Called by glue when the character dies for any reason (O2, HP, reset, fall).
function GameCore:onDeath(userId: number)
	local profile = self:_profile(userId)
	self.world:releasePlayer(userId, "death")
	local v = self.vitals[userId]
	if v then
		v.dead = true
	end
	if profile then
		profile.stats.deaths += 1
		return Economy.applyDeathPenalty(self.config, profile)
	end
	return 0
end

function GameCore:onRespawn(userId: number)
	local v = self.vitals[userId]
	if v then
		Vitals.respawn(v)
	end
	local profile = self:_profile(userId)
	if profile then
		Economy.resetExpedition(profile) -- back at station/hub
	end
end

-- observations: userId -> Observation for online players with a character.
-- Returns list of userIds that died this tick (glue kills their humanoid).
function GameCore:tick(dt: number, observations: { [number]: Observation }): { number }
	local now = self.clock:now()
	local died = {}
	local inZonePositions = {}
	for _, obs in observations do
		if obs.zoneId == self.zoneId and obs.alive then
			table.insert(inZonePositions, obs.pos)
		end
	end
	self.world:tick(inZonePositions)
	self.combat:tick()
	for userId, obs in observations do
		local v = self.vitals[userId]
		if v and not v.dead and obs.alive then
			for _, mob in self.combat.mobs do
				local raw = self.combat:contact(mob, userId, obs.pos, obs.inStation)
				if raw > 0 and Vitals.damage(v, raw, now) then
					table.insert(died, userId)
					break
				end
			end
			if not v.dead and Vitals.tick(self.config, v, dt, now, obs.underwater, obs.inStation) then
				table.insert(died, userId)
			end
		end
	end
	return died
end

-- Private snapshot for one player only. Contains no hidden node data.
function GameCore:snapshot(userId: number)
	local profile = self:_profile(userId)
	local v = self.vitals[userId]
	if not profile or not v then
		return nil
	end
	local pending = nil
	if profile.pendingDig then
		pending = {}
		for _, s in profile.pendingDig do
			table.insert(pending, { itemId = s.itemId, qty = s.qty })
		end
	end
	return {
		credits = profile.credits,
		bag = Inventory.snapshot(profile.bag),
		pending = pending,
		hp = v.hp,
		maxHp = v.maxHp,
		o2 = v.o2,
		maxO2 = v.maxO2,
		equipped = table.clone(profile.equipped),
		stats = table.clone(profile.stats),
		activeDig = self.world.activeClaims[userId] ~= nil,
	}
end

return GameCore
