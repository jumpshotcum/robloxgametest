-- Shared fixtures: deterministic clock/RNG and a GameCore over a small spawn grid.
local Core = "../src/server/Core/"
local GameCore = require("../src/server/Core/GameCore")
local Clock = require("../src/server/Core/Clock")
local Rng = require("../src/server/Core/Rng")
local Vec = require("../src/server/Core/Vec")
local ServerConfig = require("../src/server/Core/ServerConfig")

local Fixtures = {}
local _ = Core

function Fixtures.deepCopy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local c = {}
	for k, v in t do
		c[k] = Fixtures.deepCopy(v)
	end
	return c
end

function Fixtures.grid(n: number, step: number): { any }
	local pts = {}
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			table.insert(pts, Vec.new(i * step, -40, 20 + j * step))
		end
	end
	return pts
end

function Fixtures.config(): any
	return Fixtures.deepCopy(ServerConfig)
end

function Fixtures.core(opts: any?)
	opts = opts or {}
	local clock = opts.clock or Clock.fake(1000)
	local config = opts.config or Fixtures.config()
	local core = GameCore.new({
		config = config,
		clock = clock,
		rng = Rng.seeded(opts.seed or 12345),
		zoneId = "zone_1",
		spawnPoints = opts.spawnPoints or Fixtures.grid(12, 6),
	})
	return core, clock, config
end

-- Server-observed context for a player standing at pos holding toolId.
function Fixtures.obs(pos: any, toolId: string?, extra: any?): any
	local o = {
		pos = pos,
		lookDir = Vec.new(0, 0, 1),
		alive = true,
		zoneId = "zone_1",
		inStation = false,
		underwater = true,
		equippedToolId = toolId,
		equipReady = true,
		nearMerchant = false,
		losClear = nil,
	}
	if extra then
		for k, v in extra do
			o[k] = v
		end
	end
	return o
end

-- Pick one node and return it (deterministic: lowest id order).
function Fixtures.anyNode(world: any): any
	local ids = {}
	for id in world.nodes do
		table.insert(ids, id)
	end
	table.sort(ids)
	return world.nodes[ids[1]]
end

-- Stand 1 stud from node and acquire a marker token.
function Fixtures.tokenFor(core: any, clock: any, userId: number, node: any): string
	local pos = Vec.new(node.pos.X + 1, node.pos.Y, node.pos.Z)
	clock:advance(0.25)
	local r = core:handleDetect(userId, Fixtures.obs(pos, "detector_starter"))
	assert(r.code == "MARKER", "expected marker, got " .. tostring(r.code))
	return r.token
end

-- Detection picks nearest visible node; isolate a single node to make tests exact.
function Fixtures.isolate(core: any, keep: any)
	for id, n in core.world.nodes do
		if n ~= keep then
			core.world.nodes[id] = nil
			core.world.nodeCount -= 1
		end
	end
end

Fixtures.Vec = Vec
Fixtures.Clock = Clock
Fixtures.Rng = Rng
return Fixtures
