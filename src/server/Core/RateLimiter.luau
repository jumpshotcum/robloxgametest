--!strict
-- Token buckets per (user, endpoint) plus a global per-user bucket. Burst = 1 second of rate.

local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(limits: { [string]: number }, clock: any)
	local self = setmetatable({}, RateLimiter)
	self.limits = limits
	self.clock = clock
	self.buckets = {} :: { [string]: { tokens: number, at: number } }
	self.rejections = 0
	return self
end

function RateLimiter:_take(key: string, rate: number): boolean
	local now = self.clock:now()
	local b = self.buckets[key]
	if not b then
		b = { tokens = rate, at = now }
		self.buckets[key] = b
	end
	b.tokens = math.min(rate, b.tokens + (now - b.at) * rate)
	b.at = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true
	end
	return false
end

function RateLimiter:allow(userId: number, endpoint: string): boolean
	local rate = self.limits[endpoint]
	assert(rate, "no rate limit configured for " .. endpoint)
	local okGlobal = self:_take(userId .. ":global", self.limits.global)
	local okEndpoint = okGlobal and self:_take(userId .. ":" .. endpoint, rate)
	if not okEndpoint then
		self.rejections += 1
	end
	return okEndpoint
end

function RateLimiter:forget(userId: number)
	local prefix = userId .. ":"
	for key in self.buckets do
		if string.sub(key, 1, #prefix) == prefix then
			self.buckets[key] = nil
		end
	end
end

return RateLimiter
