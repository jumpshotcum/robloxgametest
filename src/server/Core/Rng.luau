--!strict
-- RNG adapter. Production uses Roblox Random (entropy-seeded, server only).
-- Tests use a deterministic Park-Miller generator (exact in IEEE doubles).

export type Rng = {
	nextNumber: (self: Rng) -> number, -- [0, 1)
	nextInteger: (self: Rng, min: number, max: number) -> number, -- inclusive
}

local Rng = {}

local MOD = 2147483647
local MUL = 48271

function Rng.seeded(seed: number): Rng
	local state = math.floor(math.abs(seed)) % MOD
	if state == 0 then
		state = 1
	end
	local self = {}
	function self.nextNumber(_self: Rng): number
		state = (state * MUL) % MOD
		return (state - 1) / (MOD - 1)
	end
	function self.nextInteger(s: Rng, min: number, max: number): number
		return min + math.floor(s:nextNumber() * (max - min + 1))
	end
	return (self :: any) :: Rng
end

-- Wraps a Roblox Random object (or any object with NextNumber/NextInteger).
function Rng.fromRandom(random: any): Rng
	local self = {}
	function self.nextNumber(_self: Rng): number
		return random:NextNumber()
	end
	function self.nextInteger(_self: Rng, min: number, max: number): number
		return random:NextInteger(min, max)
	end
	return (self :: any) :: Rng
end

-- Weighted pick over an array of {key, weight}. Weights need not sum to 100.
function Rng.weighted(rng: Rng, entries: { { key: any, weight: number } }): any
	local total = 0
	for _, e in entries do
		if e.weight > 0 then
			total += e.weight
		end
	end
	assert(total > 0, "weighted pick with zero total weight")
	local r = rng:nextNumber() * total
	local acc = 0
	local last = nil
	for _, e in entries do
		if e.weight > 0 then
			acc += e.weight
			last = e.key
			if r < acc then
				return e.key
			end
		end
	end
	return last
end

return Rng
