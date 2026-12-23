--!strict
-- ParkedCarService: the cars at the kerbs, in yards and driveways. The place holds a cheap copy of each (tag "ParkedCar",
-- attribute Spec); near a player it is swapped for the real thing, held still until somebody gets in, shoots at it or is
-- about to run into it. Left alone, it turns back into the copy. A car that was taken comes back later, out of sight.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local Graybox = require(Shared.Vehicles.Graybox)
local VehicleService = require(script.Parent.VehicleService)
local LockService = require(script.Parent.LockService)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local CELL = 80
local NEAR, FAR = 62, 105 -- studs from a player: real from here, a copy again from there
local PER_PLAYER, PER_PASS = 14, 2
local BACK_SECONDS, BACK_FAR = 90, 420 -- a taken car's place is filled again

type Slot = {
	copy: Model,
	home: Instance,
	spec: Vehicles.VehicleSpec,
	cf: CFrame, -- on the ground
	color: Color3?,
	real: Model?,
	lockId: number?, -- a copied key still fits when the car comes back
	open: boolean?, -- somebody unlocked it
	goneAt: number?,
}

local ParkedCarService = {}
local grid: { [number]: { Slot } } = {}
local real: { [Model]: Slot } = {}
local gone: { [Slot]: true } = {}

local function key(x: number, z: number): number
	return math.floor(x / CELL) * 4096 + math.floor(z / CELL)
end

local function add(copy: Instance)
	local id = copy:GetAttribute("Spec")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	if spec == nil or not copy:IsA("Model") or not copy:IsDescendantOf(Workspace) then
		return
	end
	local cf = copy:GetPivot()
	local paint = copy:FindFirstChild("paint")
	local slot: Slot = {
		copy = copy,
		home = copy.Parent :: Instance,
		spec = spec,
		cf = cf,
		color = if paint and paint:IsA("BasePart") then paint.Color else nil,
	}
	local k = key(cf.X, cf.Z)
	grid[k] = grid[k] or {}
	table.insert(grid[k], slot)
end

local function held(slot: Slot): CFrame
	return slot.cf * CFrame.new(0, Graybox.rideHeight(slot.spec), 0)
end

local function wake(slot: Slot)
	local model = VehicleService:Spawn(slot.spec.id, slot.cf, nil, {
		color = slot.color,
		attributes = { Parked = true, LockId = slot.lockId },
		promptText = "Drive",
	})
	model.Name = `Parked_{slot.spec.id}`
	VehicleService:Hold(model, held(slot))
	LockService:Fit(model, true)
	slot.lockId = model:GetAttribute("LockId") :: number?
	if slot.open then
		VehicleService:SetLock(model, nil)
	end
	slot.copy.Parent = nil
	slot.real = model
	real[model] = slot
end

-- From now on it is a car like any other.
local function letGo(slot: Slot)
	local model = slot.real
	slot.real, slot.open, slot.lockId = nil, nil, nil
	slot.goneAt = os.clock()
	gone[slot] = true
	if model then
		real[model] = nil
		if model.Parent and model.PrimaryPart then
			model:SetAttribute("Parked", nil)
			if (model.PrimaryPart :: BasePart).Anchored then
				VehicleService:Hold(model, nil)
			end
			VehicleService:MarkStolen(model)
		end
	end
end

local function putBack(slot: Slot)
	local model = slot.real
	slot.open = model ~= nil and model:GetAttribute("Lock") == nil
	slot.copy.Parent = slot.home
	slot.real = nil
	if model then
		real[model] = nil
		VehicleService:Despawn(model)
	end
end

local function occupied(model: Model): boolean
	for _, part in model:GetChildren() do
		if (part:IsA("Seat") or part:IsA("VehicleSeat")) and part.Occupant ~= nil then
			return true
		end
	end
	return false
end

local function touched(_slot: Slot, model: Model): boolean
	return model.Parent == nil
		or model.PrimaryPart == nil
		or model:GetAttribute("Wreck") == true
		or model:GetAttribute("Health") ~= model:GetAttribute("MaxHealth")
		or model:GetAttribute("Crumple") ~= nil
		or occupied(model)
end

-- Fast cars that may hit something: where they are and where they are going. Traffic keeps to its lane.
local function movers(): { { pos: Vector3, vel: Vector3, model: Model } }
	local list = {}
	for _, model in VehicleService:GetCars() do
		local root = model.PrimaryPart
		if root and not root.Anchored then
			local vel = root.AssemblyLinearVelocity
			if vel.Magnitude > 9 and (model:GetAttribute("TrafficId") == nil or root.CFrame.UpVector.Y < 0.9) then
				table.insert(list, { pos = root.Position, vel = vel, model = model })
			end
		end
	end
	return list
end

local function threatened(at: Vector3, list: { { pos: Vector3, vel: Vector3, model: Model } }): boolean
	for _, m in list do
		local rel = at - m.pos
		if rel.Magnitude < 120 then
			local t = math.clamp(rel:Dot(m.vel) / math.max(m.vel:Dot(m.vel), 1), 0, 0.45)
			if (rel - m.vel * t).Magnitude < 11 then
				return true
			end
		end
	end
	return false
end

local function watch()
	local list = movers()
	for model, slot in real do
		if touched(slot, model) or (#list > 0 and threatened(slot.cf.Position, list)) then
			letGo(slot)
		end
	end
end

local function pass()
	local viewers = PlayerPositions.all()
	-- Back to copies.
	for _, slot in real do
		local model = slot.real
		if
			PlayerPositions.nearestDistance(slot.cf.Position, viewers) > FAR
			and not (model and LockService:Wanted(model))
		then
			putBack(slot)
		end
	end
	local count = 0
	for _ in real do
		count += 1
	end
	local made = 0
	for _, v in viewers do
		-- Look ahead of a fast car.
		local speed = v.velocity.Magnitude
		local reach = NEAR + math.min(speed * 0.35, 45)
		local ahead = v.position + (if speed > 25 then v.velocity * 0.45 else Vector3.zero)
		local best: Slot?, bestD = nil, reach
		for _ = 1, PER_PASS do
			best, bestD = nil, reach
			for i = -1, 1 do
				for j = -1, 1 do
					for _, slot in grid[key(ahead.X + i * CELL, ahead.Z + j * CELL)] or {} do
						if slot.real == nil and slot.goneAt == nil then
							local d = math.min(
								(slot.cf.Position - ahead).Magnitude,
								(slot.cf.Position - v.position).Magnitude
							)
							if d < bestD then
								best, bestD = slot, d
							end
						end
					end
				end
			end
			if best == nil or count >= PER_PLAYER * #viewers or made >= PER_PASS then
				break
			end
			wake(best)
			made += 1
			count += 1
		end
	end
end

local function refill()
	local now = os.clock()
	local viewers = PlayerPositions.all()
	for slot in gone do
		if
			now - (slot.goneAt :: number) > BACK_SECONDS
			and PlayerPositions.nearestDistance(slot.cf.Position, viewers) > BACK_FAR
		then
			gone[slot] = nil
			slot.goneAt = nil
			slot.copy.Parent = slot.home
		end
	end
end

function ParkedCarService:GetStats(): { [string]: number }
	local n, g, total = 0, 0, 0
	for _ in real do
		n += 1
	end
	for _ in gone do
		g += 1
	end
	for _, list in grid do
		total += #list
	end
	return { slots = total, real = n, gone = g }
end

function ParkedCarService:Start()
	for i, copy in CollectionService:GetTagged("ParkedCar") do
		add(copy)
		if i % 400 == 0 then
			task.wait()
		end
	end
	task.spawn(function()
		while true do
			task.wait(0.12)
			watch()
			pass()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			refill()
		end
	end)
end

return ParkedCarService
