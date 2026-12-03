--!strict
-- M1 ISOLATED IN-MEMORY PROFILE ADAPTER. NOT RELEASE-GRADE PERSISTENCE.
-- Data lives only for the server's lifetime. No DataStore, no session lock, no durability.
-- Shape follows Bible §14 profile fields so the M2 DataStore adapter can replace it.

local Inventory = require("./Inventory")

local ProfileStore = {}
ProfileStore.__index = ProfileStore

export type Profile = {
	schemaVersion: number,
	userId: number,
	credits: number,
	expeditionEarned: number,
	ownedEquipment: { [string]: boolean },
	equipped: { detector: string, shovel: string, weapon: string, diveSet: string, backpack: string },
	bag: Inventory.Bag,
	pendingDig: { { itemId: string, qty: number } }?,
	recentTransactionIds: { string },
	recentTransactionResults: { [string]: any },
	stats: { digs: number, mobKills: number, earnedCredits: number, deaths: number },
	lastStation: string,
}

function ProfileStore.new(config: any)
	local self = setmetatable({}, ProfileStore)
	self.config = config
	self.profiles = {} :: { [number]: Profile }
	self.adapterName = "InMemory(M1-test-only)"
	return self
end

function ProfileStore.newProfile(config: any, userId: number): Profile
	local lo = config.starterLoadout
	local owned = {}
	for _, id in { lo.detector, lo.shovel, lo.weapon, lo.diveSet, lo.backpack } do
		owned[id] = true
	end
	return {
		schemaVersion = config.schemaVersion,
		userId = userId,
		credits = config.economy.startingCredits,
		expeditionEarned = 0,
		ownedEquipment = owned,
		equipped = { detector = lo.detector, shovel = lo.shovel, weapon = lo.weapon, diveSet = lo.diveSet, backpack = lo.backpack },
		bag = Inventory.newBag(config.backpacks[lo.backpack].slots),
		pendingDig = nil,
		recentTransactionIds = {},
		recentTransactionResults = {},
		stats = { digs = 0, mobKills = 0, earnedCredits = 0, deaths = 0 },
		lastStation = "station_main",
	}
end

-- In-memory: a profile persists across rejoin within the same server instance only.
function ProfileStore:load(userId: number): Profile
	assert(type(userId) == "number", "userId must be number")
	local p = self.profiles[userId]
	if not p then
		p = ProfileStore.newProfile(self.config, userId)
		self.profiles[userId] = p
	end
	return p
end

function ProfileStore:get(userId: number): Profile?
	return self.profiles[userId]
end

return ProfileStore
