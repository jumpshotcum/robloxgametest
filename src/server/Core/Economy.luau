--!strict
-- Server-authoritative credits and NPC sale. Prices come only from ServerConfig.
-- Idempotent by (player, requestId); remove+credit is a single non-yielding step.

local Inventory = require("./Inventory")

local Economy = {}

local function rememberTransaction(config: any, profile: any, requestId: string, result: any)
	table.insert(profile.recentTransactionIds, requestId)
	profile.recentTransactionResults[requestId] = result
	while #profile.recentTransactionIds > config.economy.recentTransactionMemory do
		local old = table.remove(profile.recentTransactionIds, 1)
		profile.recentTransactionResults[old] = nil
	end
end

function Economy.grantCredits(config: any, profile: any, amount: number, isExpeditionReward: boolean): boolean
	assert(amount >= 0 and amount == math.floor(amount), "credits must be non-negative integer")
	if profile.credits + amount > config.economy.maxCredits then
		return false
	end
	profile.credits += amount
	profile.stats.earnedCredits += amount
	if isExpeditionReward then
		profile.expeditionEarned += amount
	end
	return true
end

function Economy.unitSellPrice(config: any, itemId: string): number?
	local item = config.items[itemId]
	if not item or type(item.sell) ~= "number" then
		return nil
	end
	return item.sell
end

-- Sale at Finn (hub). Hub sales do not count toward expedition earnings (Bible §4).
function Economy.sell(config: any, profile: any, requestId: string, itemId: string, qty: number)
	local cached = profile.recentTransactionResults[requestId]
	if cached ~= nil then
		return cached
	end
	local function finish(result)
		rememberTransaction(config, profile, requestId, result)
		return result
	end
	if qty < 1 or qty ~= math.floor(qty) or qty > config.economy.maxSellQuantity then
		return finish({ ok = false, code = "BAD_QUANTITY" })
	end
	local unit = Economy.unitSellPrice(config, itemId)
	if unit == nil then
		return finish({ ok = false, code = "NOT_SELLABLE" })
	end
	if Inventory.count(profile.bag, itemId) < qty then
		return finish({ ok = false, code = "NOT_OWNED" })
	end
	local total = unit * qty
	if profile.credits + total > config.economy.maxCredits then
		return finish({ ok = false, code = "CREDIT_OVERFLOW" })
	end
	local removed = Inventory.remove(profile.bag, itemId, qty)
	assert(removed, "remove failed after count check")
	Economy.grantCredits(config, profile, total, false)
	return finish({ ok = true, code = "OK", gained = total, credits = profile.credits })
end

-- Bible §4: 5% of currency earned since last expedition start, floor, max 500, max balance.
function Economy.applyDeathPenalty(config: any, profile: any): number
	local v = config.vitals
	local penalty = math.floor(profile.expeditionEarned * v.deathPenaltyFraction)
	penalty = math.min(penalty, v.deathPenaltyMax, profile.credits)
	profile.credits -= penalty
	profile.expeditionEarned = 0
	return penalty
end

function Economy.resetExpedition(profile: any)
	profile.expeditionEarned = 0
end

return Economy
