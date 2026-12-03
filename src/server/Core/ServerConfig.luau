--!strict
-- THE SALVAGE — server-only centralized configuration (M1 prototype scope).
-- Values are Bible [BASELINE]/[DERIVED] defaults. Never replicate this module to clients:
-- it lives under ServerScriptService. Clients get a sanitized view from PublicConfig.build().
-- Stable IDs are snake_case and independent of display names.

local ServerConfig = {}

ServerConfig.schemaVersion = 1
ServerConfig.balanceVersion = "m1-0.1.0"

-- Bible §1 LOCKED
ServerConfig.server = {
	maxPlayers = 10,
	rigType = "R6",
}

-- Bible §4 [DERIVED]
ServerConfig.movement = {
	baseSwimSpeed = 16,
	landWalkSpeed = 16,
	verticalSwimFactor = 0.6, -- fraction of swim speed for Space/Ctrl ascend/descend (M1 feel default, tune in playtest)
	equipSwapSec = 0.35,
}

ServerConfig.diveSets = {
	dive_set_1 = { displayName = "Diving Set I", hp = 100, oxygen = 180, damageReduction = 0, swimMult = 1.0, price = 0, zoneAccess = 1 },
}

ServerConfig.vitals = {
	oxygenDrainPerSec = 1,
	refillNoCombatSec = 3,
	deathPenaltyFraction = 0.05,
	deathPenaltyMax = 500,
	respawnDelaySec = 3,
}

-- Bible §5
ServerConfig.detectors = {
	detector_starter = { displayName = "Starter Detector", range = 8, penetration = 1, precisionSteps = 5, price = 0 },
}

ServerConfig.detection = {
	maxHz = 5,
	markerDistance = 3, -- at or below: approximate marker + dig token
	markerJitter = 0.75, -- studs, marker is an approximation
	tokenTtlSec = 15,
}

-- Bible §6
ServerConfig.shovels = {
	shovel_basic = { displayName = "Basic Shovel", power = 20, interval = 1.0, price = 0 },
}

ServerConfig.sediments = {
	soft_sand = { displayName = "Soft Sand", hpMin = 60, hpMax = 100, penetration = 1, tone = "low" },
	dense_sand = { displayName = "Dense Sand", hpMin = 120, hpMax = 200, penetration = 1, tone = "medium" },
}

ServerConfig.digging = {
	maxDigDistance = 5,
	intervalToleranceSec = 0.05, -- network jitter allowance below shovel interval
	claimReleaseSec = 30,
	despawnSec = 60,
	minNodeSeparation = 6,
	replacementMinDistanceFromOld = 12,
	replacementMinDistanceFromPlayer = 8,
	densityRecomputeSec = 30,
	maxIdleRemovalsPerRecompute = 2,
	revealStages = 4, -- client renders 25/50/75/100%
}

-- Bible §7. M1 scope: material category only (collectibles/cache arrive in M2, see DECISIONS D-005).
ServerConfig.rarities = { "common", "uncommon", "rare", "epic", "legendary" }

ServerConfig.zones = {
	zone_1 = {
		displayName = "Sunlight Coast",
		depthLabel = "0-15 m",
		accessSet = 1,
		nodeMin = 15,
		nodeMax = 75,
		replaceDelayMin = 5,
		replaceDelayMax = 10,
		sedimentWeights = { soft_sand = 70, dense_sand = 30 },
		categoryWeights = { material = 100 },
		rarityWeights = { common = 55, uncommon = 30, rare = 13, epic = 2, legendary = 0 },
		quantityWeights = { 30, 30, 25, 15 }, -- 1/2/3/4 units
		mobDefensePercent = 0,
	},
}

-- Bible §7 (materials) and §8 (monster materials). Only M1 items are configured.
ServerConfig.items = {
	scrap_iron = { displayName = "Scrap Iron", kind = "material", source = "excavation", zone = 1, rarity = "common", quality = 10, sell = 8, stackMax = 50 },
	copper = { displayName = "Copper", kind = "material", source = "excavation", zone = 1, rarity = "common", quality = 15, sell = 15, stackMax = 50 },
	tin = { displayName = "Tin", kind = "material", source = "excavation", zone = 1, rarity = "uncommon", quality = 18, sell = 20, stackMax = 50 },
	bronze = { displayName = "Bronze", kind = "material", source = "excavation", zone = 1, rarity = "rare", quality = 25, sell = 35, stackMax = 50 },
	zinc = { displayName = "Zinc", kind = "material", source = "excavation", zone = 1, rarity = "epic", quality = 28, sell = 45, stackMax = 50 },
	urchin_spine = { displayName = "Urchin Spine", kind = "material", source = "monster", zone = 1, rarity = "common", quality = 20, sell = 12, stackMax = 50, trait = "bleeding" },
}

-- Loot pools: category -> rarity -> list of item IDs (uniform inside a pool). Server only.
ServerConfig.lootPools = {
	zone_1 = {
		material = {
			common = { "scrap_iron", "copper" },
			uncommon = { "tin" },
			rare = { "bronze" },
			epic = { "zinc" },
			legendary = {},
		},
	},
}

-- Bible §9: Diving Knife (low class). M1 placeholder grade D (multiplier 1.0).
ServerConfig.weapons = {
	diving_knife = { displayName = "Diving Knife", class = "low", baseHit = 18, interval = 0.45, range = 4, gradeMultiplier = 1.0, sellable = false },
}

ServerConfig.combat = {
	critChance = 0.05,
	critMultiplier = 1.5,
	critChanceCap = 0.10,
	meleeConeDegrees = 45,
	intervalToleranceSec = 0.05,
	contributionWindowSec = 15,
	contributionMinFraction = 0.10,
}

-- Bible §8
ServerConfig.mobs = {
	sea_urchin = {
		displayName = "Sea Urchin",
		zone = 1,
		hp = 40,
		contactDamage = 8,
		contactRadius = 2.5, -- studs from urchin center (hit radius + body allowance)
		contactCooldownSec = 1.0, -- no stacking contact damage per frame
		hitRadius = 1.5,
		respawnMin = 15,
		respawnMax = 25,
		drop = {
			primary = "urchin_spine",
			countWeights = { 70, 30 }, -- 1 or 2
			secondaryChance = 0.50,
			secondary = "urchin_spine",
			rareBonusChance = 0.15,
			specialBonusChance = 0.02,
		},
	},
}

-- Bible §12
ServerConfig.economy = {
	startingCredits = 250,
	maxCredits = 2 ^ 40, -- integer-safe overflow guard
	maxSellQuantity = 1000,
	recentTransactionMemory = 64,
}

ServerConfig.backpacks = {
	backpack_starter = { displayName = "Starter Backpack", slots = 20, price = 0 },
}

-- Bible §14 [DERIVED] network limits (events per second, burst = rate).
ServerConfig.rateLimits = {
	detect = 5,
	dig = 4,
	combat = 8,
	economy = 2,
	interact = 3,
	global = 25,
}

ServerConfig.interact = {
	merchantRange = 12,
}

-- Starter loadout granted once on new profile.
ServerConfig.starterLoadout = {
	detector = "detector_starter",
	shovel = "shovel_basic",
	weapon = "diving_knife",
	diveSet = "dive_set_1",
	backpack = "backpack_starter",
}

return ServerConfig
