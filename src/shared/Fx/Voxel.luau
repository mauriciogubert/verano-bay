--!strict
-- Voxel: fire, smoke, sparks and explosions made of little cubes. Client only.
--   Voxel.fire(at, size) / Voxel.smoke(at, size, dark)   keep burning at the CFrame `at()` returns until the returned
--                                                       function is called (or at() returns nil)
--   Voxel.puff(pos, size, count, dark)                    one puff
--   Voxel.explosion(pos, radius)                          fireball, smoke, burning bits, a ring along the ground
-- Cubes come from two pools (glowing and matt), are moved together with BulkMoveTo and shrink away instead of fading,
-- so nothing here is see-through and the whole thing stays cheap.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MAX_CUBES = 850
local FAR = 650 -- studs from the camera: beyond this nothing new is made
local PARK = CFrame.new(0, 30000, 0)

local HOT = {
	Color3.fromRGB(255, 246, 190),
	Color3.fromRGB(255, 214, 84),
	Color3.fromRGB(255, 148, 38),
	Color3.fromRGB(232, 76, 24),
	Color3.fromRGB(120, 34, 20),
}
local GREY = { Color3.fromRGB(92, 92, 98), Color3.fromRGB(120, 121, 128), Color3.fromRGB(150, 152, 158) }
local BLACK = { Color3.fromRGB(28, 27, 29), Color3.fromRGB(44, 42, 44), Color3.fromRGB(70, 68, 70) }
local DUST = { Color3.fromRGB(214, 206, 190), Color3.fromRGB(180, 172, 158) }

type Cube = {
	part: Part,
	hot: boolean,
	pos: Vector3,
	vel: Vector3,
	turn: CFrame,
	age: number,
	life: number,
	from: number, -- size at the start
	to: number, -- and once grown
	drag: number,
	lift: number, -- studs/s^2 upwards (negative falls)
	floor: number?,
	ramp: { Color3 }?, -- colours over the cube's life
	step: number,
	trail: boolean,
}
type Source = { at: () -> CFrame?, size: number, kind: string, due: number }

local Voxel = {}

local cubes: { Cube } = {}
local pools: { [boolean]: { Part } } = { [true] = {}, [false] = {} }
local sources: { [number]: Source } = {}
local nextSource = 0
local rng = Random.new()
local folder: Folder? = nil
local connection: RBXScriptConnection? = nil
local frame = 0

local function home(): Folder
	if folder == nil or folder.Parent == nil then
		local f = Instance.new("Folder")
		f.Name = "Voxels"
		f.Parent = Workspace
		folder = f
	end
	return folder :: Folder
end

local function take(hot: boolean): Part
	local pool = pools[hot]
	local part = table.remove(pool)
	if part == nil or part.Parent == nil then
		local p = Instance.new("Part")
		p.Name = "Voxel"
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.Material = if hot then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CFrame = PARK
		p.Parent = home()
		part = p
	end
	return part :: Part
end

local step: (dt: number) -> ()

local function run()
	if connection == nil then
		connection = RunService.RenderStepped:Connect(step)
	end
end

local function add(
	hot: boolean,
	pos: Vector3,
	vel: Vector3,
	life: number,
	from: number,
	to: number,
	drag: number,
	lift: number,
	colors: { Color3 },
	ramp: boolean
): Cube?
	if #cubes >= MAX_CUBES then
		return nil
	end
	local part = take(hot)
	part.Color = if ramp then colors[1] else colors[rng:NextInteger(1, #colors)]
	part.Size = Vector3.one * math.max(0.05, from)
	local cube: Cube = {
		part = part,
		hot = hot,
		pos = pos,
		vel = vel,
		turn = CFrame.Angles(0, rng:NextNumber() * math.pi, 0),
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
	table.insert(cubes, cube)
	run()
	return cube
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
	local s = size * rng:NextNumber(0.16, 0.34)
	add(
		true,
		pos + around(size * 0.42, size * 0.15),
		Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(3, 6.5), rng:NextNumber(-1, 1)) * (0.6 + size * 0.14),
		rng:NextNumber(0.35, 0.75),
		s,
		s * 1.15,
		1.2,
		4,
		HOT,
		true
	)
end

local function soot(pos: Vector3, size: number, dark: boolean)
	local s = size * rng:NextNumber(0.14, 0.26)
	add(
		false,
		pos + around(size * 0.3, size * 0.2),
		Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(3.5, 6), rng:NextNumber(-1, 1)) * (0.7 + size * 0.1),
		rng:NextNumber(1.3, 2.6),
		s,
		s * rng:NextNumber(2, 3.2),
		0.5,
		1.2,
		if dark then BLACK else GREY,
		false
	)
end

step = function(dt: number)
	dt = math.min(dt, 0.05)
	frame += 1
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
		local rate = (if source.kind == "fire" then 16 else 7)
			* (if far > 260 then 0.4 else 1)
			* math.clamp(source.size / 3, 0.7, 2.2)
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
	local parts, frames = table.create(#cubes), table.create(#cubes)
	for i = #cubes, 1, -1 do
		local c = cubes[i]
		c.age += dt
		local k = c.age / c.life
		if k >= 1 then
			c.part.CFrame = PARK
			table.insert(pools[c.hot], c.part)
			cubes[i] = cubes[#cubes]
			cubes[#cubes] = nil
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
		-- size and colour change in steps, a third of the cubes each frame: writing them is what costs
		if (i + frame) % 3 == 0 then
			local size = if k < 0.6 then c.from + (c.to - c.from) * (k / 0.6) else c.to * (1 - (k - 0.6) / 0.4)
			c.part.Size = Vector3.one * math.max(0.05, size)
			local ramp = c.ramp
			if ramp then
				local n = math.min(#ramp, 1 + math.floor(k * #ramp))
				if n ~= c.step then
					c.step = n
					c.part.Color = ramp[n]
				end
			end
			if c.trail and k < 0.7 then
				add(false, pos, Vector3.new(0, 1.5, 0), 0.9, 0.35, 0.8, 1, 1, BLACK, false)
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
		for _ = 1, count do
			soot(pos, size, dark == true)
		end
	end
end

function Voxel.explosion(pos: Vector3, radius: number)
	local far = eyeDistance(pos)
	if far > 1600 then
		return
	end
	local share = if far > 500 then 0.35 elseif far > 220 then 0.6 else 1
	local k = radius / 12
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

	for _ = 1, math.floor((26 + 22 * k) * share) do -- the fireball
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.25, 1.1), rng:NextNumber(-1, 1))
		dir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.yAxis
		local s = radius * rng:NextNumber(0.13, 0.27)
		add(
			true,
			pos + dir * radius * 0.12,
			dir * radius * rng:NextNumber(1.6, 3.6),
			rng:NextNumber(0.45, 1),
			s,
			s * 1.35,
			4.2,
			radius * 0.5,
			HOT,
			true
		)
	end
	for _ = 1, math.floor((18 + 18 * k) * share) do -- the cloud it leaves
		local s = radius * rng:NextNumber(0.1, 0.18)
		add(
			false,
			pos + around(radius * 0.4, radius * 0.45),
			around(1, 1) * radius * 0.55 + Vector3.new(0, radius * rng:NextNumber(0.35, 0.95), 0),
			rng:NextNumber(1.8, 4.2),
			s,
			s * rng:NextNumber(1.8, 2.8),
			0.9,
			1,
			BLACK,
			false
		)
	end
	for i = 1, math.floor((8 + 12 * k) * share) do -- burning bits
		local out = around(1, 0) * radius * rng:NextNumber(1.4, 3.4)
		local c = add(
			i % 2 == 0,
			pos,
			out + Vector3.new(0, radius * rng:NextNumber(1.6, 3.8), 0),
			rng:NextNumber(1.1, 2.4),
			rng:NextNumber(0.35, 0.9),
			rng:NextNumber(0.4, 0.9),
			0.15,
			-75,
			if i % 2 == 0 then HOT else BLACK,
			false
		)
		if c then
			c.floor = floor + 0.25
			c.trail = i % 4 == 0
		end
	end
	if hit then
		local n = math.floor((16 + 10 * k) * share) -- dust rolling out along the ground
		for i = 1, n do
			local a = i / n * math.pi * 2
			local s = radius * 0.09
			add(
				false,
				Vector3.new(pos.X, floor + s * 0.5, pos.Z),
				Vector3.new(math.cos(a), 0.05, math.sin(a)) * radius * 5.5,
				rng:NextNumber(0.5, 0.8),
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

-- Tests and tuning.
function Voxel.count(): number
	return #cubes
end

return Voxel
