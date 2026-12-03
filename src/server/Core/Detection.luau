--!strict
-- Bible §5: filtered nearest-signal query. Returns quantized intensity and a tone hint only.
-- Never returns node lists, item IDs, rarity or exact positions beyond the <=3 stud approximate marker.

local Vec = require("./Vec")

local Detection = {}

local HEX = "0123456789abcdef"

local function newTokenId(rng: any): string
	local parts = table.create(20)
	for i = 1, 20 do
		local k = rng:nextInteger(1, 16)
		parts[i] = string.sub(HEX, k, k)
	end
	return table.concat(parts)
end

-- A node is visible to userId if unowned (HIDDEN/ABANDONED) and within detector penetration,
-- or if it is userId's own active dig.
function Detection.isVisibleTo(world: any, node: any, userId: number, detectorCfg: any): boolean
	if node.state == "DIGGING" then
		return node.ownerUserId == userId
	end
	local sed = world.config.sediments[node.sedimentId]
	return sed.penetration <= detectorCfg.penetration
end

export type DetectResult = {
	ok: boolean,
	code: string,
	intensity: number,
	tone: string?,
	marker: Vec.Pos?,
	token: string?,
	ownClaim: boolean?,
}

function Detection.detect(world: any, userId: number, playerPos: Vec.Pos, detectorId: string?, inZone: boolean): DetectResult
	local config = world.config
	local detectorCfg = detectorId and config.detectors[detectorId]
	if not detectorCfg then
		return { ok = false, code = "WRONG_TOOL", intensity = 0 }
	end
	if not inZone then
		return { ok = true, code = "NO_SIGNAL", intensity = 0 }
	end
	local best, bestDist = nil, math.huge
	for _, node in world.nodes do
		if Detection.isVisibleTo(world, node, userId, detectorCfg) then
			local d = Vec.dist(playerPos, node.pos)
			if d <= detectorCfg.range and d < bestDist then
				best, bestDist = node, d
			end
		end
	end
	if not best then
		return { ok = true, code = "NO_SIGNAL", intensity = 0 }
	end
	local raw = 1 - bestDist / detectorCfg.range
	local steps = detectorCfg.precisionSteps
	local intensity = math.clamp(math.ceil(raw * steps) / steps, 1 / steps, 1)
	local tone = config.sediments[best.sedimentId].tone
	local result: DetectResult = { ok = true, code = "SIGNAL", intensity = intensity, tone = tone, ownClaim = best.ownerUserId == userId }
	if bestDist <= config.detection.markerDistance then
		local now = world.clock:now()
		local existing = world.tokens[userId]
		local token
		if existing and existing.nodeId == best.id and existing.revision == best.revision and existing.expiresAt >= now then
			token = existing
			token.expiresAt = now + config.detection.tokenTtlSec
		else
			token = { id = newTokenId(world.rng), nodeId = best.id, revision = best.revision, expiresAt = now + config.detection.tokenTtlSec }
			world.tokens[userId] = token
		end
		local j = config.detection.markerJitter
		local jx = (world.rng:nextNumber() * 2 - 1) * j
		local jz = (world.rng:nextNumber() * 2 - 1) * j
		result.code = "MARKER"
		result.marker = Vec.new(best.pos.X + jx, best.pos.Y, best.pos.Z + jz)
		result.token = token.id
	end
	return result
end

return Detection
