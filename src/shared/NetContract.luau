--!strict
-- Remote names shared by client and server. Contains no gameplay data.
-- Client -> server requests are RemoteFunctions (server validates and returns a result code).
-- Server -> client pushes are RemoteEvents.

return {
	FolderName = "SalvageNet",
	Functions = {
		"GetPublicConfig",
		"RequestDetect",
		"RequestDig",
		"RequestAttack",
		"RequestSell",
		"RequestClaimPending",
	},
	Events = {
		"StateUpdate", -- private snapshot to one player
		"DigFx", -- public: someone is digging (userId + digger position only, never loot)
		"Notify", -- private toast
		"OpenMerchant", -- private: Finn prompt accepted
	},
}
