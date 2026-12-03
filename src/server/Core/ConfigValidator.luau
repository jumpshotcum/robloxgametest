--!strict
-- Bible §14 config validation: IDs exist, weights positive, prices integer, pools populated,
-- thresholds sane, max players 10, R6 only. Returns list of error strings (empty = valid).

local ConfigValidator = {}

local function isInt(v: any): boolean
	return type(v) == "number" and v == math.floor(v)
end

function ConfigValidator.validate(c: any): { string }
	local errs = {}
	local function check(cond: boolean, msg: string)
		if not cond then
			table.insert(errs, msg)
		end
	end
	check(c.server.maxPlayers == 10, "server.maxPlayers must be 10 (LOCKED)")
	check(c.server.rigType == "R6", "server.rigType must be R6 (LOCKED)")
	local rarities = {}
	for _, r in c.rarities do
		rarities[r] = true
	end
	for id, item in c.items do
		check(string.find(id, "^[a-z0-9_]+$") ~= nil, "item id not snake_case: " .. id)
		check(isInt(item.sell) and item.sell >= 0, "item sell not non-negative integer: " .. id)
		check(isInt(item.stackMax) and item.stackMax >= 1, "item stackMax invalid: " .. id)
		check(rarities[item.rarity] == true, "item rarity unknown: " .. id)
		check(type(item.quality) == "number" and item.quality >= 0 and item.quality <= 100, "item quality out of range: " .. id)
	end
	for zoneId, z in c.zones do
		check(z.nodeMin >= 1 and z.nodeMax >= z.nodeMin, "zone node budget invalid: " .. zoneId)
		check(z.replaceDelayMax >= z.replaceDelayMin and z.replaceDelayMin >= 0, "zone replace delay invalid: " .. zoneId)
		local sedTotal = 0
		for sedId, w in z.sedimentWeights do
			check(c.sediments[sedId] ~= nil, "zone sediment unknown: " .. sedId)
			sedTotal += w
		end
		check(sedTotal > 0, "zone sediment weights empty: " .. zoneId)
		local qTotal = 0
		for _, w in z.quantityWeights do
			check(w >= 0, "negative quantity weight: " .. zoneId)
			qTotal += w
		end
		check(qTotal > 0, "zone quantity weights empty: " .. zoneId)
		local pools = c.lootPools[zoneId]
		check(pools ~= nil, "zone has no loot pools: " .. zoneId)
		if pools then
			for category, w in z.categoryWeights do
				local byRarity = pools[category]
				check(byRarity ~= nil, "category has no pools: " .. category)
				if byRarity and w > 0 then
					local populatedWeight = 0
					for rarity, rw in z.rarityWeights do
						check(rarities[rarity] == true, "zone rarity unknown: " .. rarity)
						local pool = byRarity[rarity]
						if pool and #pool > 0 then
							populatedWeight += rw
						end
					end
					check(populatedWeight > 0, "no populated rarity pool for " .. zoneId .. "/" .. category)
					for rarity, pool in byRarity do
						for _, itemId in pool do
							local item = c.items[itemId]
							check(item ~= nil, "pool item unknown: " .. tostring(itemId))
							if item then
								check(item.rarity == rarity, "pool rarity mismatch: " .. itemId)
								check(item.source == "excavation", "non-excavation item in dig pool: " .. itemId)
							end
						end
					end
				end
			end
		end
	end
	for id, s in c.sediments do
		check(isInt(s.hpMin) and isInt(s.hpMax) and s.hpMax >= s.hpMin and s.hpMin > 0, "sediment hp invalid: " .. id)
	end
	for id, s in c.shovels do
		check(s.power > 0 and s.interval > 0, "shovel invalid: " .. id)
	end
	for id, d in c.detectors do
		check(d.range > 0 and d.precisionSteps >= 1, "detector invalid: " .. id)
	end
	for id, m in c.mobs do
		check(c.items[m.drop.primary] ~= nil, "mob drop unknown: " .. id)
		check(c.items[m.drop.secondary] ~= nil, "mob secondary drop unknown: " .. id)
		check(m.respawnMax >= m.respawnMin, "mob respawn invalid: " .. id)
	end
	local lo = c.starterLoadout
	check(c.detectors[lo.detector] ~= nil, "starter detector unknown")
	check(c.shovels[lo.shovel] ~= nil, "starter shovel unknown")
	check(c.weapons[lo.weapon] ~= nil, "starter weapon unknown")
	check(c.diveSets[lo.diveSet] ~= nil, "starter dive set unknown")
	check(c.backpacks[lo.backpack] ~= nil, "starter backpack unknown")
	check(isInt(c.economy.startingCredits), "starting credits not integer")
	for k, v in c.rateLimits do
		check(v > 0, "rate limit invalid: " .. k)
	end
	return errs
end

return ConfigValidator
