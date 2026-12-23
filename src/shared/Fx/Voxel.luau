--!strict
-- Voxel: fire, smoke, sparks and explosions made of thousands of tiny cubes. Client only.
--   Voxel.fire(at, size) / Voxel.smoke(at, size, dark)   keep burning at the CFrame `at()` returns until the returned
--                                                       function is called (or at() returns nil)
--   Voxel.puff(pos, size, count, dark)                    one puff
--   Voxel.explosion(pos, radius)                          fireball, smoke, burning bits, a ring along the ground
-- What moves is a cluster: one MeshPart that is a ball of 12 or 34 loose cubes (made by ServerStorage.Tools.BuildVoxels),
-- so a few hundred parts show many thousands of voxels. Loose sparks are single cubes. Parts come from pools, are moved
-- together with BulkMoveTo and shrink away instead of fading: nothing here is see-through and it stays cheap. When the
-- frame rate drops, less is made.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MAX_PARTS = 1500
local FAR = 650 -- studs from the camera: beyond this nothing new is made
local PARK = CFrame.new(0, 30000, 0)
local BIG, HUGE = 3.2, 6.5 -- clusters that grow wider than this use a finer kind, so their cubes stay small

local HOT = {
	Color3.fromRGB(255, 246, 190),
	Color3.fromRGB(255, 214, 84),
	Color3.fromRGB(255, 148, 38),
	Color3.fromRGB(232, 76, 24),
	Color3.fromRGB(120, 34, 20),
}
local GREY = { Color3.fromRGB(104, 104, 110), Color3.fromRGB(132, 133, 140), Color3.fromRGB(162, 164, 170) }
local BLACK = { Color3.fromRGB(34, 33, 35), Color3.fromRGB(52, 50, 52), Color3.fromRGB(80, 78, 80) }
local DUST = { Color3.fromRGB(224, 216, 200), Color3.fromRGB(190, 182, 168) }

type Bit = {
	part: BasePart,
	pool: string,
	shape: Vector3, -- the part's size for a width of one stud
	pos: Vector3,
	vel: Vector3,
	turn: CFrame,
	age: number,
	life: number,
	from: number, -- width at the start
	to: number, -- and once grown
	drag: number,
	lift: number, -- studs/s^2 upwards (negative falls)
	floor: number?,
	ramp: { Color3 }?, -- colours over its life
	step: number,
	trail: boolean,
}
type Source = { at: () -> CFrame?, size: number, kind: string, due: number }

local Voxel = {}

local bits: { Bit } = {}
local pools: { [string]: { BasePart } } = {}
local sources: { [number]: Source } = {}
local nextSource = 0
local rng = Random.new()
local folder: Folder? = nil
local connection: RBXScriptConnection? = nil
local frame = 0
local pace = 1 / 60 -- smoothed frame time

local function home(): Folder
	if folder == nil or folder.Parent == nil then
		local f = Instance.new("Folder")
		f.Name = "Voxels"
		f.Parent = Workspace
		folder = f
	end
	return folder :: Folder
end

local function template(name: string): BasePart?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local set = assets and assets:FindFirstChild("Voxels")
	return set and set:FindFirstChild(name) :: BasePart?
end

local function take(name: string): BasePart
	local pool = pools[name]
	if pool == nil then
		pool = {}
		pools[name] = pool
	end
	local part = table.remove(pool)
	if part == nil or part.Parent == nil then
		local from = template(name)
		local p: BasePart
		if from then
			p = from:Clone()
		else
			local cube = Instance.new("Part")
			cube.TopSurface, cube.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			cube.Material = if name:find("^Hot") then Enum.Material.Neon else Enum.Material.SmoothPlastic
			p = cube
		end
		p.Name = "Voxel"
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.CFrame = PARK
		p.Parent = home()
		part = p
	end
	return part :: BasePart
end

local step: (dt: number) -> ()

local function run()
	if connection == nil then
		connection = RunService.RenderStepped:Connect(step)
	end
end

-- Less is made when the frame rate is low already.
local function share(): number
	return if pace > 1 / 24 then 0.35 elseif pace > 1 / 38 then 0.65 else 1
end

local RIGHT = math.pi / 2

-- kind: "Hot" / "Smoke" (clusters), "HotCube" / "Cube" (a single one)
local function add(
	kind: string,
	pos: Vector3,
	vel: Vector3,
	life: number,
	from: number,
	to: number,
	drag: number,
	lift: number,
	colors: { Color3 },
	ramp: boolean
): Bit?
	if #bits >= MAX_PARTS then
		return nil
	end
	local single = kind == "HotCube" or kind == "Cube"
	local name = if single
		then kind
		elseif math.max(from, to) > HUGE then kind .. "Fine"
		elseif math.max(from, to) > BIG then kind .. "Many"
		else kind .. rng:NextInteger(1, 3)
	local part = take(name)
	local from1 = template(name)
	local shape = if from1 then from1.Size else Vector3.one
	part.Color = if ramp then colors[1] else colors[rng:NextInteger(1, #colors)]
	part.Size = shape * math.max(0.05, from)
	local bit: Bit = {
		part = part,
		pool = name,
		shape = shape,
		pos = pos,
		vel = vel,
		-- quarter turns keep the cubes level, like voxels; the small yaw keeps them from lining up
		turn = CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0)
			* CFrame.Angles(rng:NextInteger(0, 3) * RIGHT, rng:NextInteger(0, 3) * RIGHT, 0),
		age = 0,
		life = life,
		from = from,
		to = to,
		drag = drag,
		lift = lift,
		floor = nil,
		ramp = if ramp then colors else nil,
		step = 1,
		trail = false,
	}
	table.insert(bits, bit)
	run()
	return bit
end

local function around(flat: number, up: number): Vector3
	local a = rng:NextNumber() * math.pi * 2
	local r = math.sqrt(rng:NextNumber()) * flat
	return Vector3.new(math.cos(a) * r, rng:NextNumber() * up, math.sin(a) * r)
end

local function eyeDistance(pos: Vector3): number
	local camera = Workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - pos).Magnitude else 0
end

local function flame(pos: Vector3, size: number)
	local out = around(size * 0.46, size * 0.12)
	local s = size * rng:NextNumber(0.26, 0.5)
	local edge = out.Magnitude / math.max(0.1, size * 0.46) -- tongues are tall in the middle, short at the rim
	add(
		"Hot",
		pos + out,
		Vector3.new(
			-out.X * 1.1 + rng:NextNumber(-0.6, 0.6),
			rng:NextNumber(4.5, 7.5) - edge * 2,
			-out.Z * 1.1 + rng:NextNumber(-0.6, 0.6)
		) * (0.6 + size * 0.13),
		rng:NextNumber(0.4, 0.8) - edge * 0.12,
		s,
		s * 0.8,
		1.1,
		4,
		HOT,
		true
	)
	if rng:NextNumber() < 0.45 then -- a spark
		local b = rng:NextNumber(0.1, 0.2) + size * 0.012
		add(
			"HotCube",
			pos + around(size * 0.4, size * 0.7),
			Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(8, 15), rng:NextNumber(-3, 3)) * (0.7 + size * 0.07),
			rng:NextNumber(0.6, 1.4),
			b,
			b * 0.6,
			1,
			-3,
			HOT,
			true
		)
	end
end

local function soot(pos: Vector3, size: number, dark: boolean)
	local s = size * rng:NextNumber(0.24, 0.42)
	add(
		"Smoke",
		pos + around(size * 0.32, size * 0.25),
		Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(4, 6.5), rng:NextNumber(-1, 1)) * (0.7 + size * 0.1),
		rng:NextNumber(1.5, 3),
		s,
		s * rng:NextNumber(1.8, 2.8),
		0.45,
		1.2,
		if dark then BLACK else GREY,
		false
	)
end

step = function(dt: number)
	pace += (dt - pace) * 0.05
	dt = math.min(dt, 0.05)
	frame += 1
	local much = share()
	for id, source in sources do
		local at = source.at()
		if at == nil then
			sources[id] = nil
			continue
		end
		local far = eyeDistance(at.Position)
		if far > FAR then
			continue
		end
		local rate = (if source.kind == "fire" then 46 else 21)
			* (if far > 260 then 0.4 else 1)
			* math.clamp(source.size / 3, 0.7, 2)
			* much
		source.due += dt * rate
		while source.due >= 1 do
			source.due -= 1
			if source.kind == "fire" then
				flame(at.Position, source.size)
			else
				soot(at.Position, source.size, source.kind == "black")
			end
		end
	end
	local parts, frames = table.create(#bits), table.create(#bits)
	for i = #bits, 1, -1 do
		local c = bits[i]
		c.age += dt
		local k = c.age / c.life
		if k >= 1 then
			c.part.CFrame = PARK
			table.insert(pools[c.pool], c.part)
			bits[i] = bits[#bits]
			bits[#bits] = nil
			continue
		end
		local vel = c.vel * math.max(0, 1 - c.drag * dt) + Vector3.new(0, c.lift * dt, 0)
		local pos = c.pos + vel * dt
		local floor = c.floor
		if floor and pos.Y < floor and vel.Y < 0 then
			pos = Vector3.new(pos.X, floor, pos.Z)
			vel = Vector3.new(vel.X * 0.55, -vel.Y * 0.32, vel.Z * 0.55)
		end
		c.vel, c.pos = vel, pos
		-- size and colour change in steps, a quarter of the bits each frame: writing them is what costs
		if (i + frame) % 4 == 0 then
			local size = if k < 0.6 then c.from + (c.to - c.from) * (k / 0.6) else c.to * (1 - (k - 0.6) / 0.4)
			c.part.Size = c.shape * math.max(0.05, size)
			local ramp = c.ramp
			if ramp then
				local n = math.min(#ramp, 1 + math.floor(k * #ramp))
				if n ~= c.step then
					c.step = n
					c.part.Color = ramp[n]
				end
			end
			if c.trail and k < 0.7 then
				add("Smoke", pos, Vector3.new(0, 1.5, 0), 1.1, 0.7, 1.5, 1, 1, BLACK, false)
			end
		end
		table.insert(parts, c.part)
		table.insert(frames, CFrame.new(pos) * c.turn)
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	elseif next(sources) == nil and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function source(at: () -> CFrame?, size: number, kind: string): () -> ()
	nextSource += 1
	local id = nextSource
	sources[id] = { at = at, size = size, kind = kind, due = 0 }
	run()
	return function()
		sources[id] = nil
	end
end

function Voxel.fire(at: () -> CFrame?, size: number): () -> ()
	return source(at, size, "fire")
end

function Voxel.smoke(at: () -> CFrame?, size: number, dark: boolean?): () -> ()
	return source(at, size, if dark then "black" else "grey")
end

function Voxel.puff(pos: Vector3, size: number, count: number, dark: boolean?)
	if eyeDistance(pos) < FAR then
		for _ = 1, count * 2 do
			soot(pos, size, dark == true)
		end
	end
end

function Voxel.explosion(pos: Vector3, radius: number)
	local far = eyeDistance(pos)
	if far > 1600 then
		return
	end
	local much = (if far > 500 then 0.35 elseif far > 220 then 0.6 else 1) * share()
	local k = math.min(2.6, radius / 12)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { home() }
	local hit = Workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -radius * 1.5, 0), params)
	local floor = if hit then hit.Position.Y else pos.Y - radius

	local glow = Instance.new("Part")
	glow.Anchored, glow.CanCollide, glow.CanQuery, glow.CanTouch, glow.Transparency = true, false, false, false, 1
	glow.Size, glow.Position = Vector3.one, pos + Vector3.new(0, 2, 0)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 176, 92), math.min(60, radius * 3.2), 9
	light.Parent = glow
	glow.Parent = home()
	task.spawn(function()
		for i = 1, 14 do
			task.wait(0.045)
			light.Brightness = 9 * (1 - i / 14) ^ 1.5
		end
		glow:Destroy()
	end)

	for _ = 1, math.floor((60 + 55 * k) * much) do -- the fireball
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.25, 1.1), rng:NextNumber(-1, 1))
		dir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.yAxis
		local s = radius * rng:NextNumber(0.2, 0.36)
		add(
			"Hot",
			pos + dir * radius * 0.12,
			dir * radius * rng:NextNumber(0.8, 3.7),
			rng:NextNumber(0.45, 1.1),
			s,
			s * 1.3,
			4.2,
			radius * 0.5,
			HOT,
			true
		)
	end
	for i = 1, math.floor((50 + 60 * k) * much) do -- the cloud it leaves: a thick stem and a cap that rolls out
		local cap = i % 3 ~= 0
		local s = radius * rng:NextNumber(0.16, 0.28)
		add(
			"Smoke",
			pos + around(radius * (if cap then 0.45 else 0.2), radius * 0.45),
			around(1, 0) * radius * (if cap then 0.8 else 0.2)
				+ Vector3.new(0, radius * (if cap then rng:NextNumber(0.75, 1.25) else rng:NextNumber(0.15, 0.8)), 0),
			rng:NextNumber(2.2, 5),
			s,
			s * rng:NextNumber(1.6, 2.4),
			0.85,
			1,
			BLACK,
			false
		)
	end
	for i = 1, math.floor((26 + 42 * k) * much) do -- burning bits
		local out = around(1, 0) * radius * rng:NextNumber(1.4, 3.6)
		local hot = i % 3 ~= 0
		local s = rng:NextNumber(0.2, 0.55)
		local c = add(
			if hot then "HotCube" else "Cube",
			pos,
			out + Vector3.new(0, radius * rng:NextNumber(1.6, 4), 0),
			rng:NextNumber(1.1, 2.6),
			s,
			s,
			0.15,
			-75,
			if hot then HOT else BLACK,
			false
		)
		if c then
			c.floor = floor + 0.2
			c.trail = i % 6 == 0
		end
	end
	if hit then
		local n = math.floor((34 + 22 * k) * much) -- dust rolling out along the ground
		for i = 1, n do
			local a = i / n * math.pi * 2
			local s = radius * rng:NextNumber(0.1, 0.16)
			add(
				"Smoke",
				Vector3.new(pos.X, floor + s * 0.5, pos.Z),
				Vector3.new(math.cos(a), 0.05, math.sin(a)) * radius * rng:NextNumber(4.6, 6),
				rng:NextNumber(0.55, 1),
				s,
				s * 1.9,
				4,
				0,
				DUST,
				false
			)
		end
	end
	if radius >= 15 and hit then
		for _ = 1, 5 do -- the ground goes on burning in places
			local at = CFrame.new(Vector3.new(pos.X, floor + 0.3, pos.Z) + around(radius * 0.55, 0))
			local stop = Voxel.fire(function()
				return at
			end, rng:NextNumber(1.6, 3))
			task.delay(rng:NextNumber(3, 6.5), stop)
		end
	end
end

-- Tests and tuning: moving parts, and the cubes they show.
function Voxel.count(): (number, number)
	local cubes = 0
	for _, c in bits do
		cubes += if c.pool:find("Fine$")
			then 84
			elseif c.pool:find("Many$") then 34
			elseif c.pool:find("%d$") then 12
			else 1
	end
	return #bits, cubes
end

return Voxel
