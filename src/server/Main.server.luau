--!strict
-- THE SALVAGE M1 server bootstrap (Roblox glue). All gameplay rules live in Core/ (pure Luau,
-- unit-tested headless). This script only: builds the blockout, enforces R6 spawning, creates
-- remotes, observes server-side character state, forwards requests to GameCore, syncs HP.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Core = script.Parent:WaitForChild("Core")
local GameCore = require(Core:WaitForChild("GameCore"))
local ServerConfig = require(Core:WaitForChild("ServerConfig"))
local RngModule = require(Core:WaitForChild("Rng"))
local ClockModule = require(Core:WaitForChild("Clock"))
local World = require(script.Parent:WaitForChild("World"))
local NetContract = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NetContract"))

local LOG = "[Salvage]"

-- ===== R6 enforcement (Bible §1 LOCKED) =====
Players.CharacterAutoLoads = false
do
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
	end)
	if ok and rig then
		local old = StarterPlayer:FindFirstChild("StarterCharacter")
		if old then
			old:Destroy()
		end
		rig.Name = "StarterCharacter"
		rig.Parent = StarterPlayer
		print(LOG, "StarterCharacter R6 rig installed")
	else
		warn(LOG, "could not create R6 StarterCharacter:", rig)
	end
end

-- ===== Max players check (Bible §1: 10). Players.MaxPlayers is a place setting, not scriptable. =====
if Players.MaxPlayers ~= ServerConfig.server.maxPlayers then
	warn(LOG, ("Players.MaxPlayers is %d, expected %d. Set it in Creator Dashboard/Game Settings (see docs/SETUP.md)."):format(Players.MaxPlayers, ServerConfig.server.maxPlayers))
else
	print(LOG, "MaxPlayers =", Players.MaxPlayers)
end

-- ===== World =====
local worldFolder = World.build()
local spawnPoints = World.spawnPoints()
print(LOG, "spawn points:", #spawnPoints)

local core = GameCore.new({
	config = ServerConfig,
	clock = ClockModule.fromFunction(time),
	rng = RngModule.fromRandom(Random.new()),
	zoneId = "zone_1",
	spawnPoints = spawnPoints,
})

-- Finn (merchant) with a ProximityPrompt (E on PC, tap on mobile)
local finn = World.makeNpc("Finn", World.finnPosition, Color3.fromRGB(230, 140, 40))
finn.Parent = worldFolder
local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Sell salvage"
prompt.ObjectText = "Finn - Salvage Merchant"
prompt.KeyboardKeyCode = Enum.KeyCode.E
prompt.MaxActivationDistance = 10
prompt.RequiresLineOfSight = false
prompt.Parent = finn:FindFirstChild("HumanoidRootPart")

-- Mobs (public instances; HP is public information)
local mobsFolder = Instance.new("Folder")
mobsFolder.Name = "SalvageMobs"
mobsFolder.Parent = Workspace
local mobParts: { [string]: BasePart } = {}
do
	local p = World.urchinPosition
	local mob = core.combat:addMob("sea_urchin", "zone_1", { X = p.X, Y = p.Y, Z = p.Z })
	local body = World.makeUrchin(p)
	body:SetAttribute("MobId", mob.id)
	body.Parent = mobsFolder
	mobParts[mob.id] = body
end

local function syncMob(mob: any)
	local body = mobParts[mob.id]
	if not body then
		return
	end
	local transparency = if mob.alive then 0 else 1
	body.Transparency = transparency
	for _, c in body:GetChildren() do
		if c:IsA("BasePart") then
			c.Transparency = transparency
		end
	end
	body:SetAttribute("Alive", mob.alive)
	body:SetAttribute("Hp", math.ceil(mob.hp))
	local gui = body:FindFirstChild("HpGui")
	if gui then
		gui.Enabled = mob.alive
		local label = gui:FindFirstChild("Label") :: TextLabel?
		if label then
			label.Text = ("Sea Urchin  %d/%d"):format(math.ceil(mob.hp), mob.maxHp)
		end
	end
end
for _, mob in core.combat.mobs do
	syncMob(mob)
end

-- ===== Remotes =====
local net = Instance.new("Folder")
net.Name = NetContract.FolderName
local fns: { [string]: RemoteFunction } = {}
local evs: { [string]: RemoteEvent } = {}
for _, name in NetContract.Functions do
	local f = Instance.new("RemoteFunction")
	f.Name = name
	f.Parent = net
	fns[name] = f
end
for _, name in NetContract.Events do
	local e = Instance.new("RemoteEvent")
	e.Name = name
	e.Parent = net
	evs[name] = e
end
net.Parent = ReplicatedStorage

-- ===== Server-side observation =====
local equippedAt: { [Player]: number } = {}
local charState: { [Player]: { dead: boolean } } = {}

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
losParams.IgnoreWater = true

local function losClear(from: Vector3, target: { X: number, Y: number, Z: number }): boolean
	local to = Vector3.new(target.X, target.Y, target.Z)
	local exclude: { Instance } = { mobsFolder }
	for _, plr in Players:GetPlayers() do
		if plr.Character then
			table.insert(exclude, plr.Character)
		end
	end
	losParams.FilterDescendantsInstances = exclude
	local dir = to - from
	if dir.Magnitude < 0.5 then
		return true
	end
	local hit = Workspace:Raycast(from, dir, losParams)
	return hit == nil or (hit.Position - from).Magnitude >= dir.Magnitude - 0.75
end

local function observe(player: Player): any?
	local char = player.Character
	if not char then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char:FindFirstChild("Head") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not (hrp and head and hum) then
		return nil
	end
	local p = hrp.Position
	local tool = char:FindFirstChildOfClass("Tool")
	local toolId = nil
	if tool and tool:GetAttribute("IssuedTo") == player.UserId then
		toolId = tool:GetAttribute("SalvageToolId")
	end
	local at = equippedAt[player]
	local zoneId = nil
	for id, box in World.zoneBoxes do
		if World.inBox(p, box) then
			zoneId = id
		end
	end
	local look = hrp.CFrame.LookVector
	local st = charState[player]
	return {
		pos = { X = p.X, Y = p.Y, Z = p.Z },
		lookDir = { X = look.X, Y = look.Y, Z = look.Z },
		alive = hum.Health > 0 and st ~= nil and not st.dead,
		zoneId = zoneId,
		inStation = World.inBox(p, World.stationBox),
		underwater = head.Position.Y < World.waterTopY - 0.3 and World.inBox(head.Position, World.waterBox),
		equippedToolId = toolId,
		equipReady = at ~= nil and time() - at >= ServerConfig.movement.equipSwapSec,
		nearMerchant = (p - World.finnPosition).Magnitude <= ServerConfig.interact.merchantRange,
		losClear = function(target)
			return losClear(p, target)
		end,
	}
end

local function pushState(player: Player)
	local snap = core:snapshot(player.UserId)
	if snap then
		evs.StateUpdate:FireClient(player, snap)
	end
end

local function notify(player: Player, text: string)
	evs.Notify:FireClient(player, text)
end

-- ===== Tools (primitive placeholders; classic round-coil detector, spade shovel, knife) =====
local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function makeTool(player: Player, toolId: string, displayName: string, build: (Tool, BasePart) -> ()): Tool
	local tool = Instance.new("Tool")
	tool.Name = displayName
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("SalvageToolId", toolId)
	tool:SetAttribute("IssuedTo", player.UserId)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	build(tool, handle)
	return tool
end

local function giveTools(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	backpack:ClearAllChildren()
	local detector = makeTool(player, "detector_starter", "Detector", function(tool, h)
		h.Size = Vector3.new(0.25, 0.25, 4)
		h.Color = Color3.fromRGB(60, 60, 60)
		tool.Grip = CFrame.new(0, 0, 1.4)
		local coil = Instance.new("Part")
		coil.Name = "Coil"
		coil.Shape = Enum.PartType.Cylinder
		coil.Size = Vector3.new(0.2, 1.8, 1.8)
		coil.Color = Color3.fromRGB(30, 140, 200)
		coil.CanCollide = false
		coil.Massless = true
		coil.CFrame = h.CFrame * CFrame.new(0, -0.8, -2.1) * CFrame.Angles(0, 0, math.rad(90))
		weld(h, coil)
		coil.Parent = tool
	end)
	local shovel = makeTool(player, "shovel_basic", "Shovel", function(tool, h)
		h.Size = Vector3.new(0.25, 0.25, 3.4)
		h.Color = Color3.fromRGB(120, 85, 50)
		h.Material = Enum.Material.Wood
		tool.Grip = CFrame.new(0, 0, 1.0)
		local blade = Instance.new("Part")
		blade.Name = "Blade"
		blade.Size = Vector3.new(1.1, 0.15, 1.3)
		blade.Color = Color3.fromRGB(150, 150, 155)
		blade.Material = Enum.Material.Metal
		blade.CanCollide = false
		blade.Massless = true
		blade.CFrame = h.CFrame * CFrame.new(0, 0, -2.3)
		weld(h, blade)
		blade.Parent = tool
	end)
	local knife = makeTool(player, "diving_knife", "Diving Knife", function(tool, h)
		h.Size = Vector3.new(0.25, 0.25, 0.9)
		h.Color = Color3.fromRGB(20, 20, 20)
		tool.Grip = CFrame.new(0, 0, 0.2)
		local blade = Instance.new("Part")
		blade.Name = "Blade"
		blade.Size = Vector3.new(0.08, 0.3, 1.2)
		blade.Color = Color3.fromRGB(200, 200, 210)
		blade.Material = Enum.Material.Metal
		blade.CanCollide = false
		blade.Massless = true
		blade.CFrame = h.CFrame * CFrame.new(0, 0, -1.05)
		weld(h, blade)
		blade.Parent = tool
	end)
	detector.Parent = backpack
	shovel.Parent = backpack
	knife.Parent = backpack
end

-- ===== Character lifecycle =====
local function onDied(player: Player)
	local st = charState[player]
	if not st or st.dead then
		return
	end
	st.dead = true
	local penalty = core:onDeath(player.UserId)
	notify(player, if penalty > 0 then ("You blacked out. Lost %d CR (expedition penalty)."):format(penalty) else "You blacked out. Respawning at the station...")
	pushState(player)
	task.delay(ServerConfig.vitals.respawnDelaySec, function()
		if player.Parent == Players then
			core:onRespawn(player.UserId)
			player:LoadCharacter()
		end
	end)
end

local function onCharacterAdded(player: Player, char: Model)
	charState[player] = { dead = false }
	equippedAt[player] = nil
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	if hum.RigType ~= Enum.HumanoidRigType.R6 then
		warn(LOG, player.Name, "spawned with non-R6 rig:", hum.RigType)
	end
	local profile = core.profiles:get(player.UserId)
	local set = ServerConfig.diveSets[profile and profile.equipped.diveSet or "dive_set_1"]
	hum.MaxHealth = set.hp
	hum.Health = set.hp
	hum.WalkSpeed = ServerConfig.movement.baseSwimSpeed * set.swimMult
	hum.BreakJointsOnDeath = false
	hum.Died:Connect(function()
		onDied(player)
	end)
	char.ChildAdded:Connect(function(c)
		if c:IsA("Tool") then
			equippedAt[player] = time()
		end
	end)
	char.ChildRemoved:Connect(function(c)
		if c:IsA("Tool") then
			equippedAt[player] = nil
		end
	end)
	giveTools(player)
	if player.UserId > 0 then
		task.spawn(function()
			local ok, desc = pcall(function()
				return Players:GetHumanoidDescriptionFromUserId(player.UserId)
			end)
			if ok and desc and hum.Parent then
				pcall(function()
					hum:ApplyDescription(desc)
				end)
			end
		end)
	end
	pushState(player)
end

local function onPlayerAdded(player: Player)
	core:playerJoined(player.UserId)
	player.CharacterAdded:Connect(function(char)
		onCharacterAdded(player, char)
	end)
	player:LoadCharacter()
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayerAdded, p)
end
Players.PlayerRemoving:Connect(function(player)
	core:playerLeft(player.UserId)
	equippedAt[player] = nil
	charState[player] = nil
end)

-- ===== Remote handlers (player argument is authoritative; client never supplies identity) =====
local function withObs(player: Player, fn: (any) -> any): any
	local obs = observe(player)
	if not obs then
		return { ok = false, code = "NO_CHARACTER" }
	end
	local ok, result = pcall(fn, obs)
	if not ok then
		warn(LOG, "handler error:", result)
		return { ok = false, code = "SERVER_ERROR" }
	end
	return result
end

fns.GetPublicConfig.OnServerInvoke = function(_player)
	local pub = table.clone(core.publicConfig)
	pub.nodeHeightOffset = World.nodeHeightOffset
	return pub
end

fns.RequestDetect.OnServerInvoke = function(player)
	return withObs(player, function(obs)
		return core:handleDetect(player.UserId, obs)
	end)
end

fns.RequestDig.OnServerInvoke = function(player, token)
	return withObs(player, function(obs)
		local r = core:handleDig(player.UserId, obs, token)
		if r.ok then
			-- public FX: digger identity + digger position only (no loot, no node data)
			for _, other in Players:GetPlayers() do
				if other ~= player then
					evs.DigFx:FireClient(other, player.UserId)
				end
			end
			if r.code == "COMPLETE" then
				pushState(player)
			end
		end
		return r
	end)
end

fns.RequestAttack.OnServerInvoke = function(player, mobId)
	return withObs(player, function(obs)
		local r = core:handleAttack(player.UserId, obs, mobId)
		local mob = core.combat.mobs[mobId]
		if mob then
			syncMob(mob)
		end
		if r.code == "KILL" and r.rewards then
			for uid, reward in r.rewards do
				local rp = Players:GetPlayerByUserId(uid)
				if rp then
					local parts = {}
					for _, s in reward.batch do
						table.insert(parts, ("%s x%d"):format(ServerConfig.items[s.itemId].displayName, s.qty))
					end
					notify(rp, "Urchin defeated: " .. table.concat(parts, ", ") .. (if reward.destination == "bag" then "" else " -> " .. reward.destination))
					pushState(rp)
				end
			end
			r.rewards = nil -- do not send other players' rewards to the attacker
		end
		return r
	end)
end

fns.RequestSell.OnServerInvoke = function(player, requestId, itemId, qty)
	return withObs(player, function(obs)
		local r = core:handleSell(player.UserId, obs, requestId, itemId, qty)
		pushState(player)
		return r
	end)
end

fns.RequestClaimPending.OnServerInvoke = function(player)
	return withObs(player, function(obs)
		local r = core:handleClaimPending(player.UserId, obs)
		pushState(player)
		return r
	end)
end

prompt.Triggered:Connect(function(player)
	if not core.limiter:allow(player.UserId, "interact") then
		return
	end
	local obs = observe(player)
	if obs and obs.nearMerchant then
		pushState(player)
		evs.OpenMerchant:FireClient(player)
	end
end)

-- ===== Simulation tick (10 Hz) and state push (2 Hz) =====
local accum, pushAccum = 0, 0
RunService.Heartbeat:Connect(function(dt)
	accum += dt
	pushAccum += dt
	if accum < 0.1 then
		return
	end
	local step = accum
	accum = 0
	local observations = {}
	for _, player in Players:GetPlayers() do
		local obs = observe(player)
		if obs then
			observations[player.UserId] = obs
		end
	end
	local died = core:tick(step, observations)
	for _, mob in core.combat.mobs do
		syncMob(mob)
	end
	-- mirror authoritative HP into Humanoid (server-owned property)
	for _, player in Players:GetPlayers() do
		local v = core.vitals[player.UserId]
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if v and hum and hum.Health > 0 then
			hum.MaxHealth = v.maxHp
			hum.Health = v.hp
		end
	end
	for _, userId in died do
		local player = Players:GetPlayerByUserId(userId)
		local hum = player and player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health = 0 -- Died -> onDied
		end
	end
	if pushAccum >= 0.5 then
		pushAccum = 0
		for _, player in Players:GetPlayers() do
			pushState(player)
		end
	end
end)

print(LOG, "M1 server ready. balance", ServerConfig.balanceVersion, "nodes target", core.world:targetCount(0))
