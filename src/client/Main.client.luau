--!strict
-- THE SALVAGE M1 client bootstrap. Sends intents only; never decides reward, damage or price.
-- Controllers: swim vertical input, detector polling + beep, hold-to-dig, hold-to-attack,
-- HUD/state, Finn sale, pending pickup, inventory toggle, other players' dig FX.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local Hud = require(script.Parent:WaitForChild("Hud"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local NetContract = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NetContract"))

local player = Players.LocalPlayer
local net = ReplicatedStorage:WaitForChild(NetContract.FolderName)
local function fn(name: string): RemoteFunction
	return net:WaitForChild(name) :: RemoteFunction
end
local function ev(name: string): RemoteEvent
	return net:WaitForChild(name) :: RemoteEvent
end

local pub = fn("GetPublicConfig"):InvokeServer()
Hud.init(pub)
local refs = Hud.refs()

-- ===== input state =====
local actionHeld = false
local upHeld = false
local downHeld = false

UserInputService.InputBegan:Connect(function(input, processed)
	if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
		actionHeld = true
	elseif input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == Enum.KeyCode.C then
		downHeld = true
	elseif input.KeyCode == Enum.KeyCode.B and not processed then
		Hud.toggleInventory()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		actionHeld = false
	elseif input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == Enum.KeyCode.C then
		downHeld = false
	end
end)
local function holdButton(btn: GuiButton, set: (boolean) -> ())
	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			set(true)
		end
	end)
	btn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			set(false)
		end
	end)
end
holdButton(refs.actionBtn, function(v)
	actionHeld = v
end)
holdButton(refs.upBtn, function(v)
	upHeld = v
end)
holdButton(refs.downBtn, function(v)
	downHeld = v
end)
refs.bagBtn.Activated:Connect(Hud.toggleInventory)

-- ===== helpers =====
local function character(): Model?
	return player.Character
end
local function humanoid(): Humanoid?
	local c = character()
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function rootPart(): BasePart?
	local c = character()
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function equippedToolId(): string?
	local c = character()
	local tool = c and c:FindFirstChildOfClass("Tool")
	return tool and tool:GetAttribute("SalvageToolId") :: string?
end

-- ===== swim vertical control (Space handled natively by Humanoid swimming) =====
RunService.RenderStepped:Connect(function()
	local hum, hrp = humanoid(), rootPart()
	if not (hum and hrp) then
		return
	end
	local swimming = hum:GetState() == Enum.HumanoidStateType.Swimming
	refs.upBtn.Visible = swimming
	refs.downBtn.Visible = swimming
	if swimming then
		local speed = hum.WalkSpeed * pub.movement.verticalSwimFactor
		local vy = if upHeld then speed elseif downHeld then -speed else nil
		if vy then
			local v = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(v.X, vy, v.Z)
		end
	end
end)

-- ===== dig/detector state =====
local digToken: string? = nil
local digPos: Vector3? = nil
local lastToast = 0
local function toastOnce(text: string)
	if os.clock() - lastToast > 1.2 then
		lastToast = os.clock()
		Hud.toast(text)
	end
end

local FRIENDLY = {
	TOO_FAR = "Too far - move closer to the marker",
	WRONG_ZONE = "Not in a dig zone",
	OBSTRUCTED = "Something is in the way",
	CLAIMED_BY_OTHER = "Another diver is digging here",
	ALREADY_CLAIMING = "Finish (or abandon) your current dig first",
	PENDING_FULL = "Bag full and pending pickup occupied - collect it first",
	IN_SAFE_ZONE = "No combat in the safe station",
	OUT_OF_CONE = "Face the target",
	NO_TARGET = "No target in reach",
}

local function resetDig(msg: string?)
	digToken = nil
	digPos = nil
	Effects.clearDig()
	Hud.setDig(false, 0)
	if msg then
		toastOnce(msg)
	end
end

-- Detector polling loop (client asks ~4 Hz; server caps at 5 Hz)
task.spawn(function()
	local interval = 1 / pub.detectHz
	local steps = pub.detectors.detector_starter.precisionSteps
	while true do
		task.wait(interval)
		if equippedToolId() == "detector_starter" then
			local ok, r = pcall(function()
				return fn("RequestDetect"):InvokeServer()
			end)
			if ok and r and r.ok then
				Hud.setSignal(true, r.intensity, steps, r.tone, r.code)
				if r.intensity > 0 then
					Effects.beep(r.intensity)
				end
				if r.code == "MARKER" and r.marker and r.token then
					digToken = r.token
					digPos = Vector3.new(r.marker.X, r.marker.Y, r.marker.Z)
					Effects.showMarker(digPos :: Vector3, pub.nodeHeightOffset)
				end
			elseif ok and r and r.code == "EQUIP_SWAP" then
				Hud.setSignal(true, 0, steps, nil, nil)
			end
		else
			Hud.setSignal(false, 0, steps)
		end
	end
end)

-- Hold-to-use loop: shovel digs, knife attacks. Server enforces intervals; client paces to them.
local function nearestMob(): BasePart?
	local hrp = rootPart()
	local folder = Workspace:FindFirstChild("SalvageMobs")
	if not (hrp and folder) then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, m in folder:GetChildren() do
		if m:IsA("BasePart") and m:GetAttribute("Alive") ~= false then
			local d = (m.Position - hrp.Position).Magnitude
			if d < bestD and d < 8 then
				best, bestD = m, d
			end
		end
	end
	return best
end

task.spawn(function()
	while true do
		local tool = equippedToolId()
		if actionHeld and tool == "shovel_basic" then
			if not digToken then
				toastOnce("No dig target - use the detector (1) until DIG HERE appears")
				task.wait(0.3)
			else
				Effects.swing(character())
				local ok, r = pcall(function()
					return fn("RequestDig"):InvokeServer(digToken)
				end)
				if ok and r then
					if r.ok and r.code == "HIT" then
						Hud.setDig(true, r.progress)
						if digPos then
							Effects.reveal(digPos, pub.nodeHeightOffset, r.stage, r.reveal and r.reveal.rarity)
						end
						if r.reveal and r.reveal.itemId then
							Hud.setDig(true, r.progress, ("Digging %d%% - %s"):format(math.floor(r.progress * 100), Hud.itemName(r.reveal.itemId)))
						end
					elseif r.ok and r.code == "COMPLETE" then
						if digPos then
							Effects.reveal(digPos, pub.nodeHeightOffset, 4, r.reward.rarity)
						end
						local where = if r.destination == "bag" then "added to bag" else "bag full -> pending pickup"
						Hud.toast(("Found %s x%d (%s) - %s"):format(Hud.itemName(r.reward.itemId), r.reward.qty, r.reward.rarity, where), 3.5)
						task.delay(1.2, function()
							resetDig(nil)
						end)
						digToken = nil
					elseif r.code == "BAD_TOKEN" or r.code == "TOKEN_EXPIRED" or r.code == "NODE_GONE" or r.code == "STALE_TOKEN" then
						resetDig("Dig target lost - use the detector again")
					elseif r.code ~= "COOLDOWN" and r.code ~= "RATE_LIMITED" then
						toastOnce(FRIENDLY[r.code] or r.code)
					end
				end
				task.wait(pub.shovels.shovel_basic.interval + 0.02)
			end
		elseif actionHeld and tool == "diving_knife" then
			local target = nearestMob()
			Effects.swing(character())
			if target then
				local ok, r = pcall(function()
					return fn("RequestAttack"):InvokeServer(target:GetAttribute("MobId"))
				end)
				if ok and r then
					if r.ok then
						toastOnce((if r.crit then "CRIT " else "") .. ("Hit %d"):format(math.floor(r.damage)) .. (if r.code == "KILL" then " - defeated!" else ""))
					elseif r.code ~= "COOLDOWN" and r.code ~= "RATE_LIMITED" then
						toastOnce(FRIENDLY[r.code] or r.code)
					end
				end
			end
			task.wait(pub.weapons.diving_knife.interval + 0.02)
		else
			task.wait(0.05)
		end
	end
end)

-- ===== server pushes =====
ev("StateUpdate").OnClientEvent:Connect(function(s)
	Hud.setSnapshot(s)
	local hrp = rootPart()
	if hrp then
		if hrp.Position.Z < 0 then
			Hud.setZone("Diving Station (safe)")
		else
			Hud.setZone("Zone 1 - Sunlight Coast  depth " .. math.max(0, math.floor(-hrp.Position.Y / 40 * 15)) .. " m")
		end
	end
end)
ev("Notify").OnClientEvent:Connect(function(text)
	Hud.toast(text, 3.5)
end)
ev("DigFx").OnClientEvent:Connect(function(userId)
	Effects.otherDig(userId)
end)
ev("OpenMerchant").OnClientEvent:Connect(function()
	Hud.showMerchant(function(itemId, qty)
		local requestId = HttpService:GenerateGUID(false)
		local ok, r = pcall(function()
			return fn("RequestSell"):InvokeServer(requestId, itemId, qty)
		end)
		if ok and r and r.ok then
			Hud.toast(("Sold for %d CR"):format(r.gained))
		elseif ok and r then
			Hud.toast("Sale refused: " .. tostring(r.code))
		end
		task.wait(0.6) -- wait for StateUpdate before redrawing
		if Hud.merchantVisible() then
			Hud.showMerchant(function(i, q)
				local rid = HttpService:GenerateGUID(false)
				local ok2, r2 = pcall(function()
					return fn("RequestSell"):InvokeServer(rid, i, q)
				end)
				if ok2 and r2 then
					Hud.toast(if r2.ok then ("Sold for %d CR"):format(r2.gained) else "Sale refused: " .. tostring(r2.code))
				end
			end)
		end
	end)
end)
refs.pending.Activated:Connect(function()
	local ok, r = pcall(function()
		return fn("RequestClaimPending"):InvokeServer()
	end)
	if ok and r then
		Hud.toast(if r.ok then "Pending salvage collected" elseif r.code == "BAG_FULL" then "Bag still full - sell or free a slot" else tostring(r.code))
	end
end)

player.CharacterAdded:Connect(function()
	resetDig(nil)
	actionHeld, upHeld, downHeld = false, false, false
end)
