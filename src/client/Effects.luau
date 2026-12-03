--!strict
-- Local-only visuals. Everything created here exists only on this client (not replicated):
-- detector marker, progressive reveal mound/object (25/50/75/100%), placeholder R6 arm swing
-- (procedural Motor6D pose, no animation assets yet), sand puffs and detector beep.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Effects = {}

local localFolder = Instance.new("Folder")
localFolder.Name = "SalvageLocalFx"
localFolder.Parent = Workspace

local marker: Part? = nil
local mound: Part? = nil
local object: Part? = nil

local RARITY_COLORS = {
	common = Color3.fromRGB(170, 170, 170),
	uncommon = Color3.fromRGB(90, 200, 90),
	rare = Color3.fromRGB(70, 140, 240),
	epic = Color3.fromRGB(170, 80, 230),
	legendary = Color3.fromRGB(240, 180, 40),
}

function Effects.clearDig()
	for _, p in { marker, mound, object } do
		if p then
			p:Destroy()
		end
	end
	marker, mound, object = nil, nil, nil
end

-- seabed point (marker is approximate, given at node signal height)
function Effects.showMarker(pos: Vector3, heightOffset: number)
	local ground = pos - Vector3.new(0, heightOffset, 0)
	if not marker then
		local m = Instance.new("Part")
		m.Name = "DigMarker"
		m.Anchored = true
		m.CanCollide = false
		m.CanQuery = false
		m.Shape = Enum.PartType.Cylinder
		m.Size = Vector3.new(0.2, 3, 3)
		m.Material = Enum.Material.Neon
		m.Color = Color3.fromRGB(255, 230, 120)
		m.Transparency = 0.4
		m.Parent = localFolder
		marker = m
	end
	(marker :: Part).CFrame = CFrame.new(ground + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
end

-- Progressive reveal. stage 0..4; rarity/itemName only known at stage >= 2/3.
function Effects.reveal(pos: Vector3, heightOffset: number, stage: number, rarity: string?)
	local ground = pos - Vector3.new(0, heightOffset, 0)
	if not mound then
		local m = Instance.new("Part")
		m.Name = "DigMound"
		m.Anchored = true
		m.CanCollide = false
		m.CanQuery = false
		m.Shape = Enum.PartType.Ball
		m.Size = Vector3.new(4, 1.6, 4)
		m.Color = Color3.fromRGB(205, 185, 135)
		m.Material = Enum.Material.Sand
		m.CFrame = CFrame.new(ground)
		m.Parent = localFolder
		mound = m
	end
	if not object then
		local o = Instance.new("Part")
		o.Name = "BuriedObject"
		o.Anchored = true
		o.CanCollide = false
		o.CanQuery = false
		o.Size = Vector3.new(1.2, 0.8, 1.6)
		o.Material = Enum.Material.Metal
		o.Color = Color3.fromRGB(90, 80, 70)
		o.CFrame = CFrame.new(ground - Vector3.new(0, 1.2, 0))
		o.Parent = localFolder
		object = o
	end
	local frac = math.clamp(stage / 4, 0, 1)
	local target = CFrame.new(ground + Vector3.new(0, -1.2 + 1.8 * frac, 0)) * CFrame.Angles(0, frac * 1.5, 0)
	TweenService:Create(object :: Part, TweenInfo.new(0.25), { CFrame = target }):Play()
	if rarity and RARITY_COLORS[rarity] then
		(object :: Part).Color = RARITY_COLORS[rarity]
	end
	if mound then
		(mound :: Part).Size = Vector3.new(4, 1.6 - 1.2 * frac, 4)
	end
	Effects.puff(ground)
end

function Effects.puff(at: Vector3)
	for i = 1, 4 do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(0.6, 0.6, 0.6)
		p.Color = Color3.fromRGB(215, 200, 160)
		p.Material = Enum.Material.SmoothPlastic
		p.CFrame = CFrame.new(at + Vector3.new(math.random() - 0.5, 0.3, math.random() - 0.5))
		p.Parent = localFolder
		local tw = TweenService:Create(p, TweenInfo.new(0.6), { CFrame = p.CFrame + Vector3.new((math.random() - 0.5) * 2, 1.5 + i * 0.2, (math.random() - 0.5) * 2), Transparency = 1 })
		tw:Play()
		tw.Completed:Connect(function()
			p:Destroy()
		end)
	end
end

-- Placeholder R6 dig/attack pose: swing the Right Shoulder Motor6D locally.
function Effects.swing(character: Model?)
	if not character then
		return
	end
	local torso = character:FindFirstChild("Torso")
	local shoulder = torso and torso:FindFirstChild("Right Shoulder") :: Motor6D?
	if not shoulder then
		return
	end
	local base = shoulder:GetAttribute("BaseC0") :: CFrame?
	if not base then
		base = shoulder.C0
		shoulder:SetAttribute("BaseC0", base)
	end
	local down = TweenService:Create(shoulder, TweenInfo.new(0.15), { C0 = (base :: CFrame) * CFrame.Angles(0, 0, math.rad(70)) })
	down:Play()
	down.Completed:Connect(function()
		TweenService:Create(shoulder, TweenInfo.new(0.2), { C0 = base :: CFrame }):Play()
	end)
end

function Effects.otherDig(userId: number)
	local plr = Players:GetPlayerByUserId(userId)
	local char = plr and plr.Character
	if not char then
		return
	end
	Effects.swing(char)
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		Effects.puff(hrp.Position + hrp.CFrame.LookVector * 2 - Vector3.new(0, 2.8, 0))
	end
end

-- Detector beep. SoundId is a built-in Studio content path (NOT VERIFIED on all clients).
local beep = Instance.new("Sound")
beep.Name = "DetectorBeep"
beep.SoundId = "rbxasset://sounds/electronicpingshort.wav"
beep.Volume = 0.4
beep.Parent = localFolder

function Effects.beep(intensity: number)
	beep.PlaybackSpeed = 0.8 + intensity * 0.8
	beep:Play()
end

return Effects
