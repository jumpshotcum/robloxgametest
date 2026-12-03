--!strict
-- Bible §8 (M1 subset): server-authoritative melee hit, cooldown, range, cone, safe zone,
-- contribution-based personal drops, stationary contact damage, mob respawn.

local Vec = require("./Vec")
local Rng = require("./Rng")
local Inventory = require("./Inventory")

local Combat = {}
Combat.__index = Combat

export type Mob = {
	id: string,
	mobType: string,
	zoneId: string,
	pos: Vec.Pos,
	hp: number,
	maxHp: number,
	alive: boolean,
	respawnAt: number?,
	contrib: { [number]: { damage: number, lastAt: number } },
	lastContact: { [number]: number },
}

function Combat.new(config: any, clock: any, rng: Rng.Rng)
	local self = setmetatable({}, Combat)
	self.config = config
	self.clock = clock
	self.rng = rng
	self.mobs = {} :: { [string]: Mob }
	self.lastAttackAt = {} :: { [number]: number }
	self.seq = 0
	return self
end

function Combat:addMob(mobType: string, zoneId: string, pos: Vec.Pos): Mob
	local cfg = self.config.mobs[mobType]
	assert(cfg, "unknown mob " .. mobType)
	self.seq += 1
	local mob: Mob = {
		id = mobType .. "_" .. tostring(self.seq),
		mobType = mobType,
		zoneId = zoneId,
		pos = pos,
		hp = cfg.hp,
		maxHp = cfg.hp,
		alive = true,
		respawnAt = nil,
		contrib = {},
		lastContact = {},
	}
	self.mobs[mob.id] = mob
	return mob
end

function Combat:rollDrops(mobType: string): { { itemId: string, qty: number } }
	local drop = self.config.mobs[mobType].drop
	local counts: { [string]: number } = {}
	local function add(id: string, n: number)
		counts[id] = (counts[id] or 0) + n
	end
	local entries = {}
	for i, w in drop.countWeights do
		table.insert(entries, { key = i, weight = w })
	end
	add(drop.primary, Rng.weighted(self.rng, entries))
	if self.rng:nextNumber() < drop.secondaryChance then
		add(drop.secondary, 1)
	end
	if self.rng:nextNumber() < drop.rareBonusChance then
		add(drop.primary, 1)
	end
	if self.rng:nextNumber() < drop.specialBonusChance then
		add(drop.primary, 1)
	end
	local ids = {}
	for id in counts do
		table.insert(ids, id)
	end
	table.sort(ids)
	local batch = {}
	for _, id in ids do
		table.insert(batch, { itemId = id, qty = counts[id] })
	end
	return batch
end

export type AttackContext = {
	userId: number,
	mobId: string,
	playerPos: Vec.Pos,
	lookDir: Vec.Pos, -- server-observed character facing
	weaponId: string?,
	equipReady: boolean,
	alive: boolean,
	inSafeZone: boolean,
	losClear: boolean,
	profile: any,
	getProfile: (userId: number) -> any,
}

local function fail(code: string)
	return { ok = false, code = code }
end

function Combat:attack(ctx: AttackContext)
	local config = self.config
	local now = self.clock:now()
	if not ctx.alive then
		return fail("DEAD")
	end
	local weapon = ctx.weaponId and config.weapons[ctx.weaponId]
	if not weapon or not ctx.profile.ownedEquipment[ctx.weaponId :: string] then
		return fail("WRONG_TOOL")
	end
	if not ctx.equipReady then
		return fail("EQUIP_SWAP")
	end
	local last = self.lastAttackAt[ctx.userId]
	if last and now - last < weapon.interval - config.combat.intervalToleranceSec then
		return fail("COOLDOWN")
	end
	if ctx.inSafeZone then
		return fail("IN_SAFE_ZONE")
	end
	local mob = self.mobs[ctx.mobId]
	if not mob or not mob.alive then
		return fail("NO_TARGET")
	end
	local mobCfg = config.mobs[mob.mobType]
	local dist = Vec.dist(ctx.playerPos, mob.pos)
	if dist - mobCfg.hitRadius > weapon.range then
		return fail("TOO_FAR")
	end
	local dx, dz = mob.pos.X - ctx.playerPos.X, mob.pos.Z - ctx.playerPos.Z
	local flat = math.sqrt(dx * dx + dz * dz)
	local lx, lz = ctx.lookDir.X, ctx.lookDir.Z
	local lflat = math.sqrt(lx * lx + lz * lz)
	if flat > mobCfg.hitRadius and lflat > 1e-6 then
		local cosAngle = (dx * lx + dz * lz) / (flat * lflat)
		if cosAngle < math.cos(math.rad(config.combat.meleeConeDegrees)) then
			return fail("OUT_OF_CONE")
		end
	end
	if not ctx.losClear then
		return fail("OBSTRUCTED")
	end

	-- commit
	self.lastAttackAt[ctx.userId] = now
	local critChance = math.min(config.combat.critChance, config.combat.critChanceCap)
	local crit = self.rng:nextNumber() < critChance
	local damage = weapon.baseHit * weapon.gradeMultiplier * (if crit then config.combat.critMultiplier else 1)
	local dealt = math.min(damage, mob.hp)
	mob.hp -= dealt
	local c = mob.contrib[ctx.userId]
	if not c then
		c = { damage = 0, lastAt = now }
		mob.contrib[ctx.userId] = c
	end
	c.damage += dealt
	c.lastAt = now
	local result: { [string]: any } = { ok = true, code = "HIT", damage = damage, crit = crit, mobHp = mob.hp, mobMaxHp = mob.maxHp }
	if mob.hp <= 0 then
		result.code = "KILL"
		result.rewards = self:_kill(mob, now, ctx.getProfile)
	end
	return result
end

function Combat:_kill(mob: Mob, now: number, getProfile: (number) -> any)
	local config = self.config
	local cfg = config.mobs[mob.mobType]
	mob.alive = false
	mob.hp = 0
	mob.respawnAt = now + self.rng:nextInteger(cfg.respawnMin * 1000, cfg.respawnMax * 1000) / 1000
	local contributors = {}
	for userId in mob.contrib do
		table.insert(contributors, userId)
	end
	table.sort(contributors)
	local rewards = {}
	local solo = #contributors == 1
	for _, userId in contributors do
		local c = mob.contrib[userId]
		local recent = now - c.lastAt <= config.combat.contributionWindowSec
		local enough = c.damage >= config.combat.contributionMinFraction * mob.maxHp
		local profile = getProfile(userId)
		if profile and recent and (solo or enough) then
			local batch = self:rollDrops(mob.mobType)
			local destination
			if Inventory.canAddBatch(config, profile.bag, batch) then
				Inventory.addBatch(config, profile.bag, batch)
				destination = "bag"
			elseif profile.pendingDig == nil then
				profile.pendingDig = batch
				destination = "pending"
			else
				destination = "forfeited" -- M1 limitation, see DECISIONS D-009
			end
			profile.stats.mobKills += 1
			rewards[userId] = { batch = batch, destination = destination }
		end
	end
	mob.contrib = {}
	return rewards
end

-- Stationary contact damage (urchin). Returns raw damage (0 if none this tick).
function Combat:contact(mob: Mob, userId: number, playerPos: Vec.Pos, inSafeZone: boolean): number
	if not mob.alive or inSafeZone then
		return 0
	end
	local cfg = self.config.mobs[mob.mobType]
	if Vec.dist(playerPos, mob.pos) > cfg.contactRadius then
		return 0
	end
	local now = self.clock:now()
	local last = mob.lastContact[userId]
	if last and now - last < cfg.contactCooldownSec then
		return 0
	end
	mob.lastContact[userId] = now
	return cfg.contactDamage
end

function Combat:tick()
	local now = self.clock:now()
	for _, mob in self.mobs do
		if not mob.alive and mob.respawnAt and now >= mob.respawnAt then
			mob.alive = true
			mob.hp = mob.maxHp
			mob.respawnAt = nil
			mob.contrib = {}
			mob.lastContact = {}
		end
	end
end

return Combat
