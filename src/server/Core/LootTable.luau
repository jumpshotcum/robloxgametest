--!strict
-- Bible §7 loot selection. Pre-rolled by the server at node spawn time.
-- category -> rarity (renormalized over rarities with non-empty pools; no category reroll)
-- -> uniform item inside pool -> quantity by zone weights.

local Rng = require("./Rng")

export type Loot = { itemId: string, quantity: number, category: string, rarity: string }

local LootTable = {}

function LootTable.rollCategory(rng: Rng.Rng, zoneCfg: any): string
	local entries = {}
	-- deterministic iteration order
	local keys = {}
	for k in zoneCfg.categoryWeights do
		table.insert(keys, k)
	end
	table.sort(keys)
	for _, k in keys do
		table.insert(entries, { key = k, weight = zoneCfg.categoryWeights[k] })
	end
	return Rng.weighted(rng, entries)
end

function LootTable.rollRarity(rng: Rng.Rng, config: any, zoneCfg: any, pools: any): string
	local entries = {}
	for _, rarity in config.rarities do
		local pool = pools[rarity]
		local w = zoneCfg.rarityWeights[rarity] or 0
		if pool and #pool > 0 and w > 0 then
			table.insert(entries, { key = rarity, weight = w })
		end
	end
	assert(#entries > 0, "no populated rarity pool")
	return Rng.weighted(rng, entries)
end

function LootTable.rollQuantity(rng: Rng.Rng, zoneCfg: any): number
	local entries = {}
	for i, w in zoneCfg.quantityWeights do
		table.insert(entries, { key = i, weight = w })
	end
	return Rng.weighted(rng, entries)
end

function LootTable.roll(rng: Rng.Rng, config: any, zoneId: string): Loot
	local zoneCfg = config.zones[zoneId]
	assert(zoneCfg, "unknown zone " .. zoneId)
	local category = LootTable.rollCategory(rng, zoneCfg)
	local pools = config.lootPools[zoneId][category]
	assert(pools, "no pools for category " .. category)
	local rarity = LootTable.rollRarity(rng, config, zoneCfg, pools)
	local pool = pools[rarity]
	local itemId = pool[rng:nextInteger(1, #pool)]
	local quantity = if category == "material" then LootTable.rollQuantity(rng, zoneCfg) else 1
	return { itemId = itemId, quantity = quantity, category = category, rarity = rarity }
end

return LootTable
