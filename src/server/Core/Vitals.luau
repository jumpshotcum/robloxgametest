--!strict
-- Bible §4: server-authoritative HP and oxygen. O2 drains 1/s underwater (not by attacks).
-- Refill HP+O2 in a safe station after 3 s without combat. O2=0 or HP=0 -> death.

local Vitals = {}

export type State = {
	hp: number,
	maxHp: number,
	o2: number,
	maxO2: number,
	damageReduction: number,
	lastCombatAt: number,
	stationSince: number?,
	dead: boolean,
	deathCause: string?,
}

function Vitals.new(diveSetCfg: any, _now: number): State
	return {
		hp = diveSetCfg.hp,
		maxHp = diveSetCfg.hp,
		o2 = diveSetCfg.oxygen,
		maxO2 = diveSetCfg.oxygen,
		damageReduction = diveSetCfg.damageReduction,
		lastCombatAt = -math.huge,
		stationSince = nil,
		dead = false,
		deathCause = nil,
	}
end

function Vitals.damage(s: State, raw: number, now: number): boolean
	if s.dead or raw <= 0 then
		return false
	end
	s.lastCombatAt = now
	s.hp = math.max(0, s.hp - raw * (1 - s.damageReduction))
	if s.hp <= 0 then
		s.dead = true
		s.deathCause = "HP"
		return true
	end
	return false
end

-- Returns true if the player died during this tick.
function Vitals.tick(config: any, s: State, dt: number, now: number, underwater: boolean, inStation: boolean): boolean
	if s.dead then
		return false
	end
	if inStation then
		if s.stationSince == nil then
			s.stationSince = now
		end
		local since = math.max(s.lastCombatAt, s.stationSince :: number)
		if now - since >= config.vitals.refillNoCombatSec then
			s.o2 = s.maxO2
			s.hp = s.maxHp
		end
	else
		s.stationSince = nil
	end
	if underwater and not inStation then
		s.o2 = math.max(0, s.o2 - config.vitals.oxygenDrainPerSec * dt)
		if s.o2 <= 0 then
			s.dead = true
			s.deathCause = "O2"
			return true
		end
	end
	return false
end

function Vitals.respawn(s: State)
	s.hp = s.maxHp
	s.o2 = s.maxO2
	s.dead = false
	s.deathCause = nil
	s.lastCombatAt = -math.huge
	s.stationSince = nil
end

return Vitals
