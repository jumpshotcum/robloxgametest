--!strict
-- Builds the sanitized client view from ServerConfig. Contains only what the UI needs:
-- display names, rarity labels for owned items, sell prices, tool timing and HUD maxima.
-- Excludes loot pools, weights, quantities, sediment HP, drop chances and node data.

local PublicConfig = {}

function PublicConfig.build(config: any)
	local items = {}
	for id, item in config.items do
		items[id] = { displayName = item.displayName, rarity = item.rarity, sell = item.sell, kind = item.kind }
	end
	local detectors = {}
	for id, d in config.detectors do
		detectors[id] = { displayName = d.displayName, precisionSteps = d.precisionSteps }
	end
	local shovels = {}
	for id, s in config.shovels do
		shovels[id] = { displayName = s.displayName, interval = s.interval }
	end
	local weapons = {}
	for id, w in config.weapons do
		weapons[id] = { displayName = w.displayName, interval = w.interval, range = w.range }
	end
	return {
		balanceVersion = config.balanceVersion,
		items = items,
		detectors = detectors,
		shovels = shovels,
		weapons = weapons,
		detectHz = config.detection.maxHz - 1, -- client polls below the server cap
		revealStages = config.digging.revealStages,
		movement = {
			baseSwimSpeed = config.movement.baseSwimSpeed,
			verticalSwimFactor = config.movement.verticalSwimFactor,
		},
	}
end

return PublicConfig
