--!strict
-- Plain position math so the domain never depends on Roblox datatypes.

export type Pos = { X: number, Y: number, Z: number }

local Vec = {}

function Vec.new(x: number, y: number, z: number): Pos
	return { X = x, Y = y, Z = z }
end

function Vec.from(v: any): Pos
	return { X = v.X, Y = v.Y, Z = v.Z }
end

function Vec.dist(a: Pos, b: Pos): number
	local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function Vec.distXZ(a: Pos, b: Pos): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

function Vec.isFinite(v: Pos): boolean
	for _, c in { v.X, v.Y, v.Z } do
		if c ~= c or c == math.huge or c == -math.huge then
			return false
		end
	end
	return true
end

-- Axis-aligned box: { min = Pos, max = Pos }
export type Box = { min: Pos, max: Pos }

function Vec.inBox(p: Pos, box: Box): boolean
	return p.X >= box.min.X and p.X <= box.max.X and p.Y >= box.min.Y and p.Y <= box.max.Y and p.Z >= box.min.Z and p.Z <= box.max.Z
end

return Vec
