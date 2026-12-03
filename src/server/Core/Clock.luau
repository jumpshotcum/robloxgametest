--!strict
-- Clock adapter: monotonic server seconds. Production wraps Roblox time();
-- tests use a fake clock that only moves when advanced.

export type Clock = {
	now: (self: Clock) -> number,
}

local Clock = {}

function Clock.fromFunction(fn: () -> number): Clock
	local self = {}
	function self.now(_self: Clock): number
		return fn()
	end
	return (self :: any) :: Clock
end

export type FakeClock = Clock & { advance: (self: FakeClock, dt: number) -> (), set: (self: FakeClock, t: number) -> () }

function Clock.fake(start: number?): FakeClock
	local t = start or 1000
	local self = {}
	function self.now(_self): number
		return t
	end
	function self.advance(_self, dt: number)
		assert(dt >= 0, "fake clock cannot go backwards")
		t += dt
	end
	function self.set(_self, newT: number)
		assert(newT >= t, "fake clock cannot go backwards")
		t = newT
	end
	return (self :: any) :: FakeClock
end

return Clock
