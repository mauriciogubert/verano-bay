--!strict
-- The bones car bodies are bent with. Every mesh of a car carries skin weights for the same grid (Crumple.LATTICE,
-- baked by ServerStorage.Tools.MeshKit); the Bone instances are only made on a client, for a car that has a dent.
--   field(state, rig, wear) -> how far every bone of the grid moves and turns
--   bones(part, centre, rig) -> the part's Bones (made once); pose(bones, field) puts them in place
-- rig: half width, height, half length of the car (the skin's "Rig" attribute).

local Crumple = require("./Crumple")

local BodyRig = {}

export type Field = { [string]: CFrame }
export type Bones = { [string]: Bone }

local X, Y, Z = Crumple.LATTICE.x, Crumple.LATTICE.y, Crumple.LATTICE.z
local ROUGH = 0.34 -- studs a bone is off at random where the metal is crushed
local TILT = math.rad(26)

local function node(rig: Vector3, i: number, j: number, k: number): Vector3
	return Vector3.new(X[i] * rig.X, Y[j] * rig.Y, Z[k] * rig.Z)
end

-- One point of the car, bent.
function BodyRig.point(state: Crumple.State, rig: Vector3, p: Vector3): Vector3
	return Vector3.new(Crumple.move(p.X, p.Y, p.Z, state, rig.X, rig.Y, rig.Z))
end

function BodyRig.field(state: Crumple.State, rig: Vector3): Field
	local moved: { [number]: Vector3 } = {}
	local function id(i: number, j: number, k: number): number
		return i * 1000 + j * 100 + k
	end
	for i = 1, #X do
		for j = 1, #Y do
			for k = 1, #Z do
				local from = node(rig, i, j, k)
				local to = BodyRig.point(state, rig, from)
				local rough = math.min(1, (to - from).Magnitude / (0.12 * rig.Z)) * ROUGH
				local seed = id(i, j, k)
				moved[seed] = to
					+ Vector3.new(Crumple.jitter(seed, 1), Crumple.jitter(seed, 2), Crumple.jitter(seed, 3)) * rough
			end
		end
	end
	local out: Field = {}
	for i = 1, #X do
		for j = 1, #Y do
			for k = 1, #Z do
				local seed = id(i, j, k)
				local from, to = node(rig, i, j, k), moved[seed]
				if (to - from).Magnitude < 0.004 then
					out[`{i}_{j}_{k}`] = CFrame.identity
					continue
				end
				-- The metal around a bone turns with its neighbours: that is what light shows as a dent.
				local right = moved[id(math.min(i + 1, #X), j, k)] - moved[id(math.max(i - 1, 1), j, k)]
				local back = moved[id(i, j, math.min(k + 1, #Z))] - moved[id(i, j, math.max(k - 1, 1))]
				local up = back:Cross(right).Unit
				right = right.Unit
				local turn = CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up))
				local rough = math.min(1, (to - from).Magnitude / (0.12 * rig.Z)) * TILT
				turn *= CFrame.Angles(
					Crumple.jitter(seed, 4) * rough,
					Crumple.jitter(seed, 5) * rough,
					Crumple.jitter(seed, 6) * rough
				)
				out[`{i}_{j}_{k}`] = CFrame.new(to - from) * turn
			end
		end
	end
	return out
end

-- The bones that can hold something of a part of this size (centre: in car space).
function BodyRig.bones(part: MeshPart, centre: Vector3, rig: Vector3): Bones
	local list: Bones = {}
	local half = part.Size / 2 + Vector3.one * 0.05
	local lo, hi = centre - half, centre + half
	local function touches(nodes: { number }, by: number, n: number, from: number, to: number): boolean
		local before = if n <= 2 then -math.huge else nodes[n - 1] * by
		local after = if n >= #nodes - 1 then math.huge else nodes[n + 1] * by
		return to >= before and from <= after
	end
	for i = 1, #X do
		if not touches(X, rig.X, i, lo.X, hi.X) then
			continue
		end
		for j = 1, #Y do
			if not touches(Y, rig.Y, j, lo.Y, hi.Y) then
				continue
			end
			for k = 1, #Z do
				if not touches(Z, rig.Z, k, lo.Z, hi.Z) then
					continue
				end
				local name = `{i}_{j}_{k}`
				local bone = part:FindFirstChild(name)
				if bone == nil then
					bone = Instance.new("Bone")
					bone.Name = name;
					(bone :: Bone).CFrame = CFrame.new(node(rig, i, j, k) - centre)
					bone.Parent = part
				end
				list[name] = bone :: Bone
			end
		end
	end
	return list
end

function BodyRig.pose(bones: Bones, field: Field)
	for name, bone in bones do
		local to = field[name]
		if bone.Transform ~= to then
			bone.Transform = to
		end
	end
end

return BodyRig
