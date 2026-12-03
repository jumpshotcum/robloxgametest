-- REAL-TIME timing test: uses the real monotonic clock (os.clock via Clock.fromFunction)
-- and real waits. Short mode scales claim/despawn to 0.3 s / 0.6 s; FULL mode (env
-- SALVAGE_REALTIME_FULL=1) uses the Bible's 30 s / 60 s and takes ~70 s.
local T = require("../TestKit")
local F = require("../Fixtures")
local task = require("@lune/task")
local process = require("@lune/process")
local Vec = F.Vec

return function()
	local full = process.env.SALVAGE_REALTIME_FULL == "1"
	T.suite(if full then "realtime (FULL 30 s / 60 s)" else "realtime (scaled 0.3 s / 0.6 s)")
	T.test("claim release then despawn on the real clock", function()
		local config = F.config()
		local release, despawn = 30, 60
		if not full then
			release, despawn = 0.3, 0.6
			config.digging.claimReleaseSec = release
			config.digging.despawnSec = despawn
			config.detection.tokenTtlSec = 5
		end
		local clock = F.Clock.fromFunction(os.clock)
		local core = F.core({ clock = clock, config = config })
		core:playerJoined(1)
		core:tick(0, {})
		local node = F.anyNode(core.world)
		F.isolate(core, node)
		local pos = Vec.new(node.pos.X + 1, node.pos.Y, node.pos.Z)
		local r = core:handleDetect(1, F.obs(pos, "detector_starter"))
		local d = core:handleDig(1, F.obs(pos, "shovel_basic"), r.token)
		T.eq(d.code, "HIT")
		local t0 = node.lastHitAt
		local releasedAt, despawnedAt
		while os.clock() - t0 < despawn + (if full then 3 else 0.5) do
			task.wait(if full then 0.25 else 0.01)
			core:tick(0.01, {})
			if not releasedAt and node.state == "ABANDONED" then
				releasedAt = os.clock() - t0
			end
			if not despawnedAt and core.world.nodes[node.id] == nil then
				despawnedAt = os.clock() - t0
				break
			end
		end
		T.truthy(releasedAt, "released")
		T.truthy(despawnedAt, "despawned")
		local slack = if full then 0.5 else 0.05
		T.truthy(releasedAt >= release and releasedAt <= release + slack, "release at " .. tostring(releasedAt))
		T.truthy(despawnedAt >= despawn and despawnedAt <= despawn + slack, "despawn at " .. tostring(despawnedAt))
		print(string.format("      real clock: released after %.3f s, despawned after %.3f s", releasedAt, despawnedAt))
	end)
end
