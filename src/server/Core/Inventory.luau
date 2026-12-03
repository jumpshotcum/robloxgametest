--!strict
-- Bag with slot capacity. Materials stack up to item.stackMax per slot.
-- All functions are non-yielding; add/remove are all-or-nothing.

export type Stack = { itemId: string, qty: number }
export type Bag = { slots: number, stacks: { Stack } }

local Inventory = {}

function Inventory.newBag(slots: number): Bag
	return { slots = slots, stacks = {} }
end

local function stackMaxOf(config: any, itemId: string): number
	local item = config.items[itemId]
	assert(item, "unknown item " .. tostring(itemId))
	return item.stackMax or 1
end

function Inventory.count(bag: Bag, itemId: string): number
	local n = 0
	for _, s in bag.stacks do
		if s.itemId == itemId then
			n += s.qty
		end
	end
	return n
end

function Inventory.usedSlots(bag: Bag): number
	return #bag.stacks
end

-- Number of new slots required to add qty of itemId.
function Inventory.slotsNeeded(config: any, bag: Bag, itemId: string, qty: number): number
	local maxStack = stackMaxOf(config, itemId)
	local remaining = qty
	for _, s in bag.stacks do
		if s.itemId == itemId and s.qty < maxStack then
			remaining -= math.min(remaining, maxStack - s.qty)
		end
	end
	if remaining <= 0 then
		return 0
	end
	return math.ceil(remaining / maxStack)
end

function Inventory.canAdd(config: any, bag: Bag, itemId: string, qty: number): boolean
	return #bag.stacks + Inventory.slotsNeeded(config, bag, itemId, qty) <= bag.slots
end

-- Batch: { {itemId, qty} }. True only if the whole batch fits.
function Inventory.canAddBatch(config: any, bag: Bag, batch: { Stack }): boolean
	local sim: Bag = { slots = bag.slots, stacks = table.clone(bag.stacks) }
	for i, s in sim.stacks do
		sim.stacks[i] = { itemId = s.itemId, qty = s.qty }
	end
	for _, entry in batch do
		if not Inventory.canAdd(config, sim, entry.itemId, entry.qty) then
			return false
		end
		Inventory.add(config, sim, entry.itemId, entry.qty)
	end
	return true
end

function Inventory.add(config: any, bag: Bag, itemId: string, qty: number): boolean
	assert(qty > 0 and qty == math.floor(qty), "qty must be positive integer")
	if not Inventory.canAdd(config, bag, itemId, qty) then
		return false
	end
	local maxStack = stackMaxOf(config, itemId)
	local remaining = qty
	for _, s in bag.stacks do
		if remaining <= 0 then
			break
		end
		if s.itemId == itemId and s.qty < maxStack then
			local take = math.min(remaining, maxStack - s.qty)
			s.qty += take
			remaining -= take
		end
	end
	while remaining > 0 do
		local take = math.min(remaining, maxStack)
		table.insert(bag.stacks, { itemId = itemId, qty = take })
		remaining -= take
	end
	return true
end

function Inventory.addBatch(config: any, bag: Bag, batch: { Stack }): boolean
	if not Inventory.canAddBatch(config, bag, batch) then
		return false
	end
	for _, entry in batch do
		Inventory.add(config, bag, entry.itemId, entry.qty)
	end
	return true
end

function Inventory.remove(bag: Bag, itemId: string, qty: number): boolean
	assert(qty > 0 and qty == math.floor(qty), "qty must be positive integer")
	if Inventory.count(bag, itemId) < qty then
		return false
	end
	local remaining = qty
	-- take from the smallest stacks first (from the end)
	for i = #bag.stacks, 1, -1 do
		local s = bag.stacks[i]
		if remaining <= 0 then
			break
		end
		if s.itemId == itemId then
			local take = math.min(remaining, s.qty)
			s.qty -= take
			remaining -= take
			if s.qty == 0 then
				table.remove(bag.stacks, i)
			end
		end
	end
	return true
end

function Inventory.snapshot(bag: Bag): { slots: number, used: number, stacks: { Stack } }
	local stacks = {}
	for _, s in bag.stacks do
		table.insert(stacks, { itemId = s.itemId, qty = s.qty })
	end
	return { slots = bag.slots, used = #bag.stacks, stacks = stacks }
end

return Inventory
