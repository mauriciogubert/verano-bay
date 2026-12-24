--!strict
-- Builds a graybox car model from its spec (GAME_PROMPT 7.1 "Chassis").
-- One invisible root part ("Chassis") carries all the mass; every other part is welded
-- to it with Massless = true. "Hull" is the one simplified collision part besides the
-- root. Wheels are not part of the model: VehicleFxController draws them on each client.
-- Model space: the car faces -Z, the root is at the origin.
-- When ReplicatedStorage.Assets.Vehicles has a skin for spec.asset (a real-model body, see Skins), it is welded on
-- and the graybox body parts go invisible; the Hull still does the colliding.

local Vehicles = require("../Config/Vehicles")
local Cabin = require("./Cabin")
local Crumple = require("./Crumple")
local Skins = require("./Skins")
local Wheels = require("./Wheels")

local Graybox = {}

Graybox.CHASSIS_HEIGHT = 1.6
Graybox.MOUNT_Y = -0.5 -- wheel mount height relative to the root's center
Graybox.GRAVITY = 196.2
Graybox.MOUNT_NAMES = { "Mount_FL", "Mount_FR", "Mount_RL", "Mount_RR" }

-- Height of the root's center above flat ground when the car is at rest.
function Graybox.rideHeight(spec: Vehicles.VehicleSpec): number
	local s = spec.suspension
	local sag = spec.mass * Graybox.GRAVITY / 4 / s.stiffness
	return -Graybox.MOUNT_Y + (s.restLength - sag) + spec.wheelRadius
end

-- Mount offsets in model space, in MOUNT_NAMES order.
function Graybox.mountOffsets(spec: Vehicles.VehicleSpec): { Vector3 }
	local x = spec.size.X / 2 - spec.wheelInset
	local z = spec.wheelbase / 2
	local y = Graybox.MOUNT_Y
	return {
		Vector3.new(-x, y, -z),
		Vector3.new(x, y, -z),
		Vector3.new(-x, y, z),
		Vector3.new(x, y, z),
	}
end

-- Gives the Hull the shape of the dented body, so cars touch where the metal is.
function Graybox.fitHull(model: Model, spec: Vehicles.VehicleSpec, state: Crumple.State?)
	local hull, root = model:FindFirstChild("Hull"), model.PrimaryPart
	if root == nil or hull == nil or not hull:IsA("BasePart") then
		return
	end
	local W, H, L = spec.size.X, spec.size.Y, spec.size.Z
	local x0, x1, z0, z1 = Crumple.box(state or Crumple.new(), W / 2, H, L / 2)
	local bottom = -Graybox.rideHeight(spec) + spec.wheelRadius
	local height = (H - spec.wheelRadius) * 0.5
	hull.Size = Vector3.new(x1 - x0, height, z1 - z0)
	local weld = hull:FindFirstChild("HullWeld") :: Weld?
	if weld == nil then
		local new = Instance.new("Weld")
		new.Name = "HullWeld"
		new.Part0, new.Part1 = root, hull
		new.Parent = hull
		weld = new
	end
	(weld :: Weld).C0 = CFrame.new((x0 + x1) / 2, bottom + height / 2, (z0 + z1) / 2)
end

local function makePart(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Material = material
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- Driver silhouette colors for the logical-tier proxies (buildProxy).
local PROXY_SKINS = {
	Color3.fromRGB(240, 200, 165),
	Color3.fromRGB(198, 146, 106),
	Color3.fromRGB(141, 96, 66),
	Color3.fromRGB(94, 64, 46),
}
local PROXY_SHIRTS = {
	Color3.fromRGB(230, 120, 30),
	Color3.fromRGB(60, 140, 90),
	Color3.fromRGB(70, 110, 170),
	Color3.fromRGB(170, 70, 70),
	Color3.fromRGB(200, 190, 90),
}

-- A deterministic non-negative integer from the spec id and paint.
local function proxyHash(spec: Vehicles.VehicleSpec, paint: Color3?): number
	local h = 7
	for i = 1, #spec.id do
		h = (h * 31 + string.byte(spec.id, i)) % 2147483647
	end
	if paint then
		local packed = math.floor(paint.R * 255) * 65536 + math.floor(paint.G * 255) * 256 + math.floor(paint.B * 255)
		h = (h * 31 + packed) % 2147483647
	end
	return h
end

function Graybox.build(spec: Vehicles.VehicleSpec, paint: Color3?): Model
	local W, H, L = spec.size.X, spec.size.Y, spec.size.Z
	local model = Instance.new("Model")
	model.Name = spec.id
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("VehicleId", spec.id)
	model:SetAttribute("MaxHealth", spec.health)
	model:SetAttribute("Health", spec.health)

	-- Root: carries all the mass.
	local root = Instance.new("Part")
	root.Name = "Chassis"
	root.Size = Vector3.new(W - 0.4, Graybox.CHASSIS_HEIGHT, L - 1)
	root.CFrame = CFrame.identity
	root.Transparency = 1
	root.CanTouch = false
	root.CanCollide = false -- the Hull does that, and follows the dents
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	local volume = root.Size.X * root.Size.Y * root.Size.Z
	root.CustomPhysicalProperties = PhysicalProperties.new(math.clamp(spec.mass / volume, 0.01, 100), 0.3, 0, 1, 1)
	root.Parent = model
	model.PrimaryPart = root

	for i, offset in Graybox.mountOffsets(spec) do
		local mount = Instance.new("Attachment")
		mount.Name = Graybox.MOUNT_NAMES[i]
		mount.Position = offset
		mount.Parent = root
	end

	-- Body: a lower hull (collides) and a cabin (visual only). The hull starts at wheel-
	-- center height so the lower half of each wheel shows; hull + cabin = the car's
	-- real height H above the ground.
	local groundY = -Graybox.rideHeight(spec)
	local hullBottom = groundY + spec.wheelRadius
	local hullHeight = (H - spec.wheelRadius) * 0.5
	local hullTop = hullBottom + hullHeight
	local parts: { BasePart } = {}

	local hull = makePart(
		"Hull",
		Vector3.new(W, hullHeight, L),
		CFrame.new(0, hullBottom + hullHeight / 2, 0),
		paint or spec.color,
		Enum.Material.SmoothPlastic
	)
	hull.CanCollide = true
	hull.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.05, 1, 40) -- metal gives, it does not bounce
	table.insert(parts, hull)
	local wing = spec.air and spec.air.wing
	if spec.air and wing then
		-- It can lose an argument with a lamp post.
		local slab = makePart(
			"Wing",
			Vector3.new(spec.air.span, 0.7, wing[3]),
			CFrame.new(0, groundY + wing[1], wing[2]),
			spec.color,
			Enum.Material.SmoothPlastic
		)
		slab.CanCollide = true
		slab.CustomPhysicalProperties = hull.CustomPhysicalProperties
		table.insert(parts, slab)
	end

	-- The cabin is see-through glass so the driver shows. It is not queryable (makePart
	-- turns CanQuery off), so shots pass through it to whoever sits inside.
	local cabinHeight = H - spec.wheelRadius - hullHeight
	local cabin = makePart(
		"Cabin",
		Vector3.new(W * 0.86, cabinHeight, L * 0.48),
		CFrame.new(0, hullTop + cabinHeight / 2, L * 0.04),
		Color3.fromRGB(150, 175, 190),
		Enum.Material.Glass
	)
	cabin.Transparency = 0.55
	table.insert(parts, cabin)

	for _, side in { -1, 1 } do
		table.insert(
			parts,
			makePart(
				"Headlight",
				Vector3.new(1.2, 0.5, 0.2),
				CFrame.new(side * (W / 2 - 1), hullTop - 0.5, -L / 2 - 0.05),
				Color3.fromRGB(255, 250, 225),
				Enum.Material.Neon
			)
		)
		table.insert(
			parts,
			makePart(
				"Taillight",
				Vector3.new(1.2, 0.4, 0.2),
				CFrame.new(side * (W / 2 - 1), hullTop - 0.5, L / 2 + 0.05),
				Color3.fromRGB(140, 20, 20),
				Enum.Material.Neon
			)
		)
	end

	if spec.class == "Police" then
		local barY = hullTop + cabinHeight + 0.2
		table.insert(
			parts,
			makePart(
				"LightbarRed",
				Vector3.new(W * 0.3, 0.4, 0.8),
				CFrame.new(-W * 0.16, barY, L * 0.02),
				Color3.fromRGB(220, 30, 30),
				Enum.Material.Neon
			)
		)
		table.insert(
			parts,
			makePart(
				"LightbarBlue",
				Vector3.new(W * 0.3, 0.4, 0.8),
				CFrame.new(W * 0.16, barY, L * 0.02),
				Color3.fromRGB(30, 60, 230),
				Enum.Material.Neon
			)
		)
		for _, side in { -1, 1 } do
			table.insert(
				parts,
				makePart(
					"DoorPanel",
					Vector3.new(0.1, hullHeight * 0.8, L * 0.35),
					CFrame.new(side * (W / 2 + 0.05), hullBottom + hullHeight / 2, 0),
					Color3.fromRGB(20, 20, 25),
					Enum.Material.SmoothPlastic
				)
			)
		end
	end

	-- Driver seat (left-hand drive). CanTouch is off, so only Seat:Sit can seat someone.
	local seat = Instance.new("Seat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 0.4, 2)
	seat.CFrame = if spec.bike
		then CFrame.new(0, hullTop - 0.6, L * 0.08)
		else CFrame.new(-W * 0.2, hullTop - 2.0, -L * 0.04)
	seat.Transparency = 1
	seat.Massless = true
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	table.insert(parts, seat)

	for _, part in parts do
		part.Parent = model
		if part == hull then
			Graybox.fitHull(model, spec)
			continue
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end

	local skin = Skins.find(spec.asset)
	if skin ~= nil then
		for _, part in parts do
			-- The lightbars stay: VehicleFxController flashes them.
			if part.Name ~= "LightbarRed" and part.Name ~= "LightbarBlue" then
				part.Transparency = 1
			end
		end
		Skins.attach(skin, root, spec.wheelbase, groundY, paint)
	end

	-- A seat and a prompt at every door. The driver's are "DriverSeat" and "Door"; attribute Place numbers them.
	for i, place in Cabin.places(spec) do
		if i > 1 then
			local spot = seat:Clone()
			spot:ClearAllChildren()
			spot.Name = place.seat
			spot.CFrame = CFrame.new(place.root - Vector3.new(0, 1.2, 0))
			spot.Parent = model
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = spot
			weld.Parent = spot
		end
		local door = Instance.new("Attachment")
		door.Name = if i == 1 then "Door" else "Door_" .. place.name
		door.Position = place.door
		door.Parent = root
		local prompt = Instance.new("ProximityPrompt")
		prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
		prompt.Name = if i == 1 then "EnterPrompt" else "SeatPrompt"
		prompt.ActionText = if i == 1 then "Drive" else "Get in"
		prompt.ObjectText = spec.displayName
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = if i == 1 then 10 else 7
		prompt.RequiresLineOfSight = false
		prompt.Enabled = i == 1
		prompt:SetAttribute("Place", i)
		prompt.Parent = door
	end

	-- Engine damage effects, toggled by VehicleService.
	local engine = Instance.new("Attachment")
	engine.Name = "Engine"
	engine.Position = Vector3.new(0, hullTop, -L * 0.36)
	engine.Parent = root
	return model
end

-- A visual-only copy for the logical traffic tier (TrafficRenderController): an
-- anchored root with welded, non-colliding parts and four wheels at rest height. Move
-- it by setting the root's CFrame. No seat, prompt, effects or vehicle attributes.
-- A simple driver figure sits at the wheel exactly like an NpcRig driver in a physical car (Cabin.figure). `seed` (the traffic id) picks its colors;
-- without one the spec id and paint are hashed, so the same car always looks the same.
function Graybox.buildProxy(spec: Vehicles.VehicleSpec, paint: Color3?, seed: number?): Model
	local model = Graybox.build(spec, paint)
	for _, name in { "VehicleId", "MaxHealth", "Health" } do
		model:SetAttribute(name, nil)
	end
	local root = model.PrimaryPart :: BasePart
	for _, list in { model:GetChildren(), root:GetChildren() } do
		for _, child in list do
			if
				child:IsA("Seat")
				or child.Name == "Engine"
				or string.sub(child.Name, 1, 4) == "Door" and child:IsA("Attachment")
			then
				child:Destroy()
			end
		end
	end
	root.Anchored = true
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.CanCollide = false
			inst.CanQuery = false
			inst.CanTouch = false
			inst.CastShadow = false
		end
	end
	local s = spec.suspension
	local drop = s.restLength - spec.mass * Graybox.GRAVITY / 4 / s.stiffness
	for i, offset in Graybox.mountOffsets(spec) do
		if spec.bike and i % 2 == 0 then
			continue -- a bike shows one wheel at each end
		end
		local wheel = Wheels.make(spec)
		wheel.Name = `Wheel{i}`
		wheel.CFrame =
			CFrame.new((if spec.bike then Vector3.new(0, offset.Y, offset.Z) else offset) - Vector3.new(0, drop, 0))
		wheel.Anchored = false
		wheel.CastShadow = false
		wheel.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = wheel
		weld.Parent = wheel
	end

	local hash = seed or proxyHash(spec, paint)
	local skin = PROXY_SKINS[hash % #PROXY_SKINS + 1]
	local shirt = PROXY_SHIRTS[(hash // #PROXY_SKINS) % #PROXY_SHIRTS + 1]
	local figure = Cabin.figure(spec)
	for name, cf in figure do
		local isHead = name == "Head"
		local part = makePart(
			name,
			if isHead
				then Vector3.new(1.2, 1.2, 1.2)
				elseif name == "Torso" then Vector3.new(2, 2, 1)
				else Vector3.new(0.96, 2, 0.96),
			root.CFrame * cf,
			if isHead then skin elseif string.find(name, "Leg") then Color3.fromRGB(44, 50, 70) else shirt,
			Enum.Material.SmoothPlastic
		)
		if isHead then
			part.Shape = Enum.PartType.Cylinder
			part.CFrame *= CFrame.Angles(0, 0, math.rad(90))
		end
		part.CastShadow = false
		part.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end
	return model
end

return Graybox
