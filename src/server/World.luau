--!strict
-- M1 primitive blockout: one compact shallow sand area (Zone 1 slice), a safe station island,
-- Finn, one Sea Urchin. Built at runtime from code so the place is reproducible from Git.
-- PLACEHOLDER geometry: not final art. Hidden loot nodes are NOT instances (server memory only).

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local World = {}

World.waterTopY = 0
World.seabedY = -40
World.nodeHeightOffset = 2.5 -- node signal point above seabed (~HumanoidRootPart height)

World.waterBox = { min = Vector3.new(-64, -40, -2), max = Vector3.new(64, 0, 124) }
World.zoneBoxes = {
	zone_1 = { min = Vector3.new(-62, -46, 0), max = Vector3.new(62, 1, 122) },
}
World.stationBox = { min = Vector3.new(-24, -6, -44), max = Vector3.new(24, 40, -1) }
World.finnPosition = Vector3.new(12, 5, -16)
World.urchinPosition = Vector3.new(8, -38.8, 34)

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

function World.inBox(p: Vector3, box: { min: Vector3, max: Vector3 }): boolean
	return p.X >= box.min.X and p.X <= box.max.X and p.Y >= box.min.Y and p.Y <= box.max.Y and p.Z >= box.min.Z and p.Z <= box.max.Z
end

function World.build(): Folder
	local terrain = Workspace.Terrain
	local wb = World.waterBox
	local size = wb.max - wb.min
	local center = (wb.max + wb.min) / 2
	-- seabed sand (8 studs thick, top at seabedY), then water above it
	terrain:FillBlock(CFrame.new(center.X, World.seabedY - 4, center.Z), Vector3.new(size.X, 8, size.Z), Enum.Material.Sand)
	terrain:FillBlock(CFrame.new(center.X, (World.seabedY + World.waterTopY) / 2, center.Z), Vector3.new(size.X, World.waterTopY - World.seabedY, size.Z), Enum.Material.Water)

	local folder = Instance.new("Folder")
	folder.Name = "SalvageWorld"

	-- Safe station island (surface hub placeholder)
	part({ Name = "StationIsland", Size = Vector3.new(48, 44, 42), Position = Vector3.new(0, -20, -23), Color = Color3.fromRGB(226, 205, 150), Material = Enum.Material.Sand, Parent = folder })
	part({ Name = "StationDock", Size = Vector3.new(10, 1, 8), Position = Vector3.new(0, 1.5, 2), Color = Color3.fromRGB(140, 100, 60), Material = Enum.Material.WoodPlanks, Parent = folder })
	part({ Name = "StationSign", Size = Vector3.new(8, 3, 0.4), Position = Vector3.new(-10, 5, -4), Color = Color3.fromRGB(40, 120, 160), Parent = folder })
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "StationSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = Vector3.new(0, 2.5, -30)
	spawn.Duration = 0 -- no forcefield
	spawn.Neutral = true
	spawn.Color = Color3.fromRGB(60, 170, 200)
	spawn.Parent = folder

	-- Invisible boundary walls (keep the prototype area compact)
	local walls = {
		{ Vector3.new(-66, -18, 61), Vector3.new(2, 60, 130) },
		{ Vector3.new(66, -18, 61), Vector3.new(2, 60, 130) },
		{ Vector3.new(0, -18, 126), Vector3.new(134, 60, 2) },
	}
	for i, w in walls do
		part({ Name = "Boundary" .. i, Position = w[1], Size = w[2], Transparency = 1, CanCollide = true, Parent = folder })
	end
	-- A few rock landmarks (also serve as line-of-sight blockers)
	local rocks = { Vector3.new(-30, -37, 40), Vector3.new(28, -36, 80), Vector3.new(-12, -37, 100) }
	for i, pos in rocks do
		part({ Name = "Rock" .. i, Shape = Enum.PartType.Ball, Size = Vector3.new(9, 7, 9), Position = pos, Color = Color3.fromRGB(110, 110, 105), Material = Enum.Material.Slate, Parent = folder })
	end

	folder.Parent = Workspace
	return folder
end

-- Seabed spawn points on a 6-stud grid, raycast to the terrain surface, away from rocks.
function World.spawnPoints(): { { X: number, Y: number, Z: number } }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local rockParams = RaycastParams.new()
	rockParams.FilterType = Enum.RaycastFilterType.Exclude
	rockParams.FilterDescendantsInstances = { Workspace.Terrain }
	rockParams.IgnoreWater = true
	local pts = {}
	for x = -54, 54, 6 do
		for z = 12, 114, 6 do
			local hit = Workspace:Raycast(Vector3.new(x, World.seabedY + 10, z), Vector3.new(0, -20, 0), params)
			local y = if hit then hit.Position.Y else World.seabedY
			local blocked = Workspace:Raycast(Vector3.new(x, World.seabedY + 12, z), Vector3.new(0, -11, 0), rockParams)
			if not blocked then
				table.insert(pts, { X = x, Y = y + World.nodeHeightOffset, Z = z })
			end
		end
	end
	return pts
end

-- R6 NPC placeholder
function World.makeNpc(name: string, position: Vector3, shirtColor: Color3): Model
	local desc = Instance.new("HumanoidDescription")
	desc.TorsoColor = shirtColor
	desc.HeadColor = Color3.fromRGB(234, 184, 146)
	desc.LeftArmColor = desc.HeadColor
	desc.RightArmColor = desc.HeadColor
	desc.LeftLegColor = Color3.fromRGB(50, 60, 90)
	desc.RightLegColor = desc.LeftLegColor
	local model = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	model.Name = name
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = true
	model:PivotTo(CFrame.new(position, position + Vector3.new(0, 0, 1)))
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayName = name
	return model
end

function World.makeUrchin(position: Vector3): BasePart
	local body = part({ Name = "SeaUrchin", Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 2.4, 2.4), Position = position, Color = Color3.fromRGB(70, 30, 90), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	for i = 1, 10 do
		local a = (i / 10) * math.pi * 2
		local spike = part({ Name = "Spike", Size = Vector3.new(0.2, 0.2, 2.2), Color = Color3.fromRGB(40, 15, 60), CanCollide = false })
		spike.CFrame = CFrame.new(position) * CFrame.Angles(math.rad(30 * ((i % 3) - 1)), a, 0) * CFrame.new(0, 0, -1.6)
		spike.Parent = body
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "HpGui"
	gui.Size = UDim2.fromOffset(140, 34)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 40
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 0.4
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = "Sea Urchin"
	label.Parent = gui
	gui.Parent = body
	return body
end

return World
