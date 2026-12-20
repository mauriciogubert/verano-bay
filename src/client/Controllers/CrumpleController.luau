--!strict
-- CrumpleController: bends every nearby car body from the "Crumple" attribute the server keeps on the car Model
-- (see Shared/Vehicles/Crumple and VehicleService:Crumple). The nose, tail, flanks or roof are squashed, small
-- parts near the hit bend, sag and fall off, glass goes and the paint scuffs. It works on the skin parts each
-- welded to the root by a Weld named "SkinWeld" (Skins.attach): the weld's C0 and the part's Size are re-posed.
-- Anchored proxies (distant traffic) never crumple.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Vehicles = require(Shared:WaitForChild("Config"):WaitForChild("Vehicles") :: ModuleScript)
local Crumple = require(Shared:WaitForChild("Vehicles"):WaitForChild("Crumple") :: ModuleScript)

local RANGE = 350 -- studs: cars farther from the camera are not re-posed
local EASE_RATE = 9 -- per second: a crash reads as a quick crunch
local RETRY_SECONDS = 0.5 -- how often a car that is not ready yet is checked again
local SHELL_FRACTION = 0.6 -- a part longer than this share of the car is a shell, not a piece
local GLASS_TRANSPARENCY = 0.15
local GLASS_BREAK = 0.5 -- zone level at which glass goes
local FALL_LEVEL = 0.85 -- zone level at which outer pieces fall off
local FALL_SHARE = 0.35 -- the outermost share of a zone's pieces that fall off
local MAX_DEBRIS = 40
local DEBRIS_SECONDS = 8
local DEBRIS_COLLIDE_DELAY = 0.25
local SCUFF_COLOR = Color3.fromRGB(45, 45, 48)

type PartRec = {
	part: BasePart,
	weld: Weld,
	restC0: CFrame,
	restRot: CFrame, -- restC0 with its position removed
	restSize: Vector3,
	restTransparency: number,
	restColor: Color3,
	centre: Vector3, -- car space
	half: Vector3, -- car-space half-extents
	align: { number }, -- for each car axis (X, Y, Z): the part's own axis (1 to 3) most aligned with it
	kind: string, -- "shell" or "piece"
	zone: string,
	isGlass: boolean,
	isPaint: boolean,
	falls: boolean, -- among the outermost pieces of its zone
	reach: number, -- distance of the centre along the zone's outward axis
	seed: number, -- stable per part, so every client bends it the same way
	fallen: boolean, -- the debris copy has been made
	isCover: boolean, -- a plain plate over a brand mark (tools/studio/ImportSkins)
	host: PartRec?, -- for a cover: the part whose mark it hides
	nowPos: Vector3, -- the last pose: centre in car space,
	nowBend: CFrame, -- rotation added about that centre,
	nowScale: Vector3, -- and scale applied per car axis
}

type CarRec = {
	root: BasePart,
	parts: { PartRec },
	halfWidth: number,
	halfLength: number,
	yStart: number,
	midY: number,
	target: Crumple.State,
	shown: Crumple.State,
	applied: Crumple.State,
	primed: boolean, -- the car has been in range at least once; before that its state is not a live crash
	connections: { RBXScriptConnection },
}

type Entry = {
	model: Model,
	connections: { RBXScriptConnection },
	rec: CarRec?,
	nextTry: number,
}

local CrumpleController = {}
local entries: { [Model]: Entry } = {}
local debrisAlive = 0

local UNIT_AXES = { Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1) }

local function component(v: Vector3, i: number): number
	if i == 1 then
		return v.X
	elseif i == 2 then
		return v.Y
	end
	return v.Z
end

local function level(state: Crumple.State, zone: string): number
	if zone == "Core" then
		return 0
	end
	local view: any = state
	return view[zone]
end

local function setLevel(state: Crumple.State, zone: string, value: number)
	local view: any = state
	view[zone] = value
end

local function peakLevel(state: Crumple.State): number
	local peak = 0
	for _, zone in Crumple.ZONES do
		peak = math.max(peak, level(state, zone))
	end
	return peak
end

local function copyState(state: Crumple.State): Crumple.State
	local out = Crumple.new()
	for _, zone in Crumple.ZONES do
		setLevel(out, zone, level(state, zone))
	end
	return out
end

local function differs(a: Crumple.State, b: Crumple.State): boolean
	for _, zone in Crumple.ZONES do
		if math.abs(level(a, zone) - level(b, zone)) > 0.0001 then
			return true
		end
	end
	return false
end

-- The direction a zone faces, in car space.
local function outward(zone: string): Vector3
	if zone == "Front" then
		return Vector3.new(0, 0, -1)
	elseif zone == "Rear" then
		return Vector3.new(0, 0, 1)
	elseif zone == "Left" then
		return Vector3.new(-1, 0, 0)
	elseif zone == "Right" then
		return Vector3.new(1, 0, 0)
	elseif zone == "Top" then
		return Vector3.new(0, 1, 0)
	end
	return Vector3.new(0, 0, 0)
end

local function debrisFolder(): Folder
	local found = Workspace:FindFirstChild("ClientVehicleFx")
	if found ~= nil and found:IsA("Folder") then
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientVehicleFx"
	folder.Parent = Workspace
	return folder
end

-- A loose copy of a part that has fallen off: it tumbles away from its zone and is gone after a few seconds.
local function spawnDebris(rec: CarRec, p: PartRec, cframe: CFrame)
	if debrisAlive >= MAX_DEBRIS then
		return
	end
	local copy = p.part:Clone()
	for _, child in copy:GetChildren() do
		child:Destroy()
	end
	copy.Anchored = false
	copy.CanCollide = false -- on after a moment, so it does not shove the car it came off
	copy.Massless = false
	copy.Size = p.restSize
	copy.Color = p.restColor
	copy.Transparency = p.restTransparency
	copy.CFrame = cframe
	copy.Parent = debrisFolder()
	local push = rec.root.CFrame:VectorToWorldSpace(outward(p.zone))
	copy.AssemblyLinearVelocity = rec.root.AssemblyLinearVelocity * 0.6 + push * 12 + Vector3.new(0, 10, 0)
	debrisAlive += 1
	task.delay(DEBRIS_COLLIDE_DELAY, function()
		copy.CanCollide = true
	end)
	task.delay(DEBRIS_SECONDS, function()
		debrisAlive -= 1
		copy:Destroy()
	end)
end

-- Property writes on welded parts are costly, so only changed values are assigned.
local function writePart(p: PartRec, size: Vector3, c0: CFrame, transparency: number, color: Color3)
	if p.part.Size ~= size then
		p.part.Size = size
	end
	if p.weld.C0 ~= c0 then
		p.weld.C0 = c0
	end
	if p.part.Transparency ~= transparency then
		p.part.Transparency = transparency
	end
	if p.part.Color ~= color then
		p.part.Color = color
	end
end

local function restorePart(p: PartRec)
	writePart(p, p.restSize, p.restC0, p.restTransparency, p.restColor)
	p.fallen = false
end

-- Size scaled per car axis. With onlyBelow, an axis whose scale is above 0.97 is left alone.
local function scaledSize(p: PartRec, scale: Vector3, onlyBelow: boolean): Vector3
	local factor = { 1, 1, 1 }
	for i = 1, 3 do
		local s = component(scale, i)
		if not onlyBelow or s < 0.97 then
			local j = p.align[i]
			factor[j] *= s
		end
	end
	return Vector3.new(p.restSize.X * factor[1], p.restSize.Y * factor[2], p.restSize.Z * factor[3])
end

-- quiet: the car was already wrecked when first seen, so nothing falls off in front of the player.
local function poseCar(rec: CarRec, s: Crumple.State, quiet: boolean)
	local peak = peakLevel(s)
	local hw, hl, ys = rec.halfWidth, rec.halfLength, rec.yStart
	for _, p in rec.parts do
		if peak < 0.0005 then
			restorePart(p)
			continue
		end
		local lo = p.centre - p.half
		local hi = p.centre + p.half
		local x0 = Crumple.warpX(lo.X, hw, s.Left, s.Right)
		local x1 = Crumple.warpX(hi.X, hw, s.Left, s.Right)
		local y0 = Crumple.warpY(lo.Y, ys, s.Top)
		local y1 = Crumple.warpY(hi.Y, ys, s.Top)
		local z0 = Crumple.warpZ(lo.Z, hl, s.Front, s.Rear)
		local z1 = Crumple.warpZ(hi.Z, hl, s.Front, s.Rear)
		local newCentre = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		local restExtent = p.half * 2
		local scale = Vector3.new(
			if restExtent.X > 0 then (x1 - x0) / restExtent.X else 1,
			if restExtent.Y > 0 then (y1 - y0) / restExtent.Y else 1,
			if restExtent.Z > 0 then (z1 - z0) / restExtent.Z else 1
		)
		if p.isCover then
			-- A cover stays on the mark it hides: it takes its host's move, bend and squash. Without a host it
			-- sits at its own warped spot.
			local host = p.host
			local follow = CFrame.new(newCentre) * p.restRot
			local plate = p.restSize
			local hostLevel = peak
			if host ~= nil then
				local offset = (p.centre - host.centre) * host.nowScale
				follow = CFrame.new(host.nowPos) * host.nowBend * CFrame.new(offset) * p.restRot
				plate = scaledSize(p, host.nowScale, false)
				if host.kind == "piece" then
					hostLevel = level(s, host.zone)
				end
			end
			local tint = if p.isPaint then p.restColor:Lerp(SCUFF_COLOR, 0.3 * hostLevel) else p.restColor
			writePart(p, plate, follow, p.restTransparency, tint)
			continue
		end
		local zoneLevel = if p.kind == "shell" then peak else level(s, p.zone)

		local c0: CFrame
		local size: Vector3
		if p.kind == "shell" then
			size = scaledSize(p, scale, false)
			c0 = CFrame.new(newCentre - p.centre) * p.restC0
			p.nowPos, p.nowBend, p.nowScale = newCentre, CFrame.identity, scale
		else
			size = scaledSize(p, scale, true)
			local sag = Vector3.new(0, 0, 0)
			if p.centre.Y < rec.midY then
				sag = Vector3.new(0, -0.45 * zoneLevel, 0)
			end
			local bend = CFrame.Angles(
				math.rad(Crumple.jitter(p.seed, 1) * 22 * zoneLevel),
				math.rad(Crumple.jitter(p.seed, 2) * 14 * zoneLevel),
				math.rad(Crumple.jitter(p.seed, 3) * 18 * zoneLevel)
			)
			c0 = CFrame.new(newCentre + sag) * bend * p.restRot
			p.nowPos, p.nowBend = newCentre + sag, bend
			p.nowScale = Vector3.new(
				if scale.X < 0.97 then scale.X else 1,
				if scale.Y < 0.97 then scale.Y else 1,
				if scale.Z < 0.97 then scale.Z else 1
			)
		end

		local falling = p.kind == "piece" and p.falls and p.zone ~= "Core" and zoneLevel >= FALL_LEVEL
		local transparency = p.restTransparency
		if p.isGlass and zoneLevel >= GLASS_BREAK then
			transparency = 1
		end
		if falling then
			transparency = 1
			if not p.fallen then
				p.fallen = true
				if not quiet then
					spawnDebris(rec, p, rec.root.CFrame * c0)
				end
			end
		else
			p.fallen = false
		end
		local color = p.restColor
		if p.isPaint then
			color = p.restColor:Lerp(SCUFF_COLOR, 0.3 * zoneLevel)
		end
		writePart(p, size, c0, transparency, color)
	end
end

local function buildRecord(model: Model, root: BasePart, skin: Model): CarRec?
	local parts: { PartRec } = {}
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for _, inst in skin:GetDescendants() do
		if not inst:IsA("BasePart") then
			continue
		end
		local weld = inst:FindFirstChild("SkinWeld")
		if weld == nil or not weld:IsA("Weld") then
			-- A part whose weld has not replicated yet: build later, from the whole skin.
			return nil
		end
		local c0 = weld.C0
		local size = inst.Size
		local axes = {
			c0:VectorToWorldSpace(UNIT_AXES[1]),
			c0:VectorToWorldSpace(UNIT_AXES[2]),
			c0:VectorToWorldSpace(UNIT_AXES[3]),
		}
		local halfParts = { 0, 0, 0 }
		local align = { 1, 1, 1 }
		for i = 1, 3 do
			local best = -1
			for j = 1, 3 do
				local r = math.abs(component(axes[j], i))
				halfParts[i] += r * component(size, j) / 2
				if r > best then
					best = r
					align[i] = j
				end
			end
		end
		local half = Vector3.new(halfParts[1], halfParts[2], halfParts[3])
		local centre = c0.Position
		minX, maxX = math.min(minX, centre.X - half.X), math.max(maxX, centre.X + half.X)
		minY, maxY = math.min(minY, centre.Y - half.Y), math.max(maxY, centre.Y + half.Y)
		minZ, maxZ = math.min(minZ, centre.Z - half.Z), math.max(maxZ, centre.Z + half.Z)
		table.insert(parts, {
			part = inst,
			weld = weld,
			restC0 = c0,
			restRot = CFrame.new(-centre) * c0,
			restSize = size,
			restTransparency = inst.Transparency,
			restColor = inst.Color,
			centre = centre,
			half = half,
			align = align,
			kind = "piece",
			zone = "Core",
			isGlass = inst.Transparency >= GLASS_TRANSPARENCY,
			isPaint = inst:GetAttribute("Paint") == true,
			falls = false,
			reach = 0,
			seed = math.floor(centre.X * 37 + centre.Y * 53 + centre.Z * 71),
			fallen = false,
			isCover = inst:GetAttribute("Cover") == true,
			host = nil,
			nowPos = centre,
			nowBend = CFrame.identity,
			nowScale = Vector3.new(1, 1, 1),
		})
	end
	if #parts == 0 then
		return nil
	end

	local id = model:GetAttribute("VehicleId")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	local halfWidth = if spec ~= nil then spec.size.X / 2 else (maxX - minX) / 2
	local halfLength = if spec ~= nil then spec.size.Z / 2 else (maxZ - minZ) / 2
	local yStart = minY + 0.62 * (maxY - minY)
	local midY = (minY + maxY) / 2

	local byZone: { [string]: { PartRec } } = {}
	for _, p in parts do
		local section = p.part:GetAttribute("Section")
		if type(section) == "string" then
			p.zone = Crumple.SECTION_ZONE[section] or "Core"
		elseif p.half.Z * 2 > SHELL_FRACTION * (halfLength * 2) then
			p.kind = "shell"
		else
			p.zone = Crumple.zoneOf(p.centre.X, p.centre.Y, p.centre.Z, halfWidth, halfLength, yStart)
		end
		if p.kind == "piece" and p.zone ~= "Core" and not p.isCover then
			p.reach = p.centre:Dot(outward(p.zone))
			local list = byZone[p.zone] or {}
			byZone[p.zone] = list
			table.insert(list, p)
		end
	end
	-- Outermost first: those fall off first.
	for _, list in byZone do
		table.sort(list, function(a, b)
			if a.reach ~= b.reach then
				return a.reach > b.reach
			end
			if a.centre.X ~= b.centre.X then
				return a.centre.X < b.centre.X
			end
			return a.seed < b.seed
		end)
		for rank, p in list do
			p.falls = (rank - 1) / #list < FALL_SHARE
		end
	end
	-- Each cover finds the smallest part around it; that part never falls off, and covers are posed last.
	local ordered: { PartRec } = {}
	for _, p in parts do
		if not p.isCover then
			table.insert(ordered, p)
		end
	end
	for _, p in parts do
		if not p.isCover then
			continue
		end
		local bestVolume = math.huge
		local on = p.part:GetAttribute("On")
		for _, other in ordered do
			if other.isCover then
				continue
			end
			if on ~= nil and other.part:GetAttribute("Marked") == on then
				-- The importer named the host.
				p.host = other
				break
			end
			local d = p.centre - other.centre
			local reachX, reachY, reachZ = other.half.X + 0.3, other.half.Y + 0.3, other.half.Z + 0.3
			local volume = other.half.X * other.half.Y * other.half.Z
			local inside = math.abs(d.X) <= reachX and math.abs(d.Y) <= reachY and math.abs(d.Z) <= reachZ
			if inside and not other.isGlass and volume < bestVolume then
				bestVolume = volume
				p.host = other
			end
		end
		local host = p.host
		if host ~= nil then
			host.falls = false
		end
		table.insert(ordered, p)
	end
	parts = ordered

	local target = Crumple.decode(model:GetAttribute("Crumple"))
	return {
		root = root,
		parts = parts,
		halfWidth = halfWidth,
		halfLength = halfLength,
		yStart = yStart,
		midY = midY,
		target = target,
		shown = copyState(target),
		applied = Crumple.new(),
		primed = false,
		connections = {},
	}
end

local function dropRecord(entry: Entry)
	local rec = entry.rec
	if rec ~= nil then
		for _, connection in rec.connections do
			connection:Disconnect()
		end
	end
	entry.rec = nil
end

-- Builds the car's record once it has a root and a skin with SkinWelds.
local function tryReady(entry: Entry)
	if entry.rec ~= nil then
		return
	end
	local model = entry.model
	local root = model.PrimaryPart
	if root == nil or root.Anchored then
		return
	end
	local skin = model:FindFirstChild("Skin")
	if skin == nil or not skin:IsA("Model") then
		return
	end
	local rec = buildRecord(model, root, skin)
	if rec == nil then
		return
	end
	table.insert(
		rec.connections,
		model:GetAttributeChangedSignal("Crumple"):Connect(function()
			rec.target = Crumple.decode(model:GetAttribute("Crumple"))
		end)
	)
	table.insert(
		rec.connections,
		skin.AncestryChanged:Connect(function()
			if skin.Parent ~= model then
				dropRecord(entry)
			end
		end)
	)
	entry.rec = rec
end

local function track(model: Model)
	if entries[model] ~= nil then
		return
	end
	local entry: Entry = { model = model, connections = {}, rec = nil, nextTry = 0 }
	entries[model] = entry
	-- The skin may arrive after the car.
	table.insert(
		entry.connections,
		model.ChildAdded:Connect(function()
			tryReady(entry)
		end)
	)
	tryReady(entry)
end

local function untrack(model: Model)
	local entry = entries[model]
	if entry == nil then
		return
	end
	dropRecord(entry)
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	entries[model] = nil
end

local function watch(folder: Instance)
	folder.ChildAdded:Connect(function(child)
		if child:IsA("Model") then
			track(child)
		end
	end)
	folder.ChildRemoved:Connect(function(child)
		if child:IsA("Model") then
			untrack(child)
		end
	end)
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			track(child)
		end
	end
end

local function stepCar(rec: CarRec, k: number)
	-- The first look at a car in range is quiet: a wreck seen for the first time sheds no debris.
	local quiet = not rec.primed
	rec.primed = true
	for _, zone in Crumple.ZONES do
		local goal = level(rec.target, zone)
		local current = level(rec.shown, zone)
		if goal < current then
			current = goal -- repaired: snap
		elseif goal > current then
			current = if goal - current < 0.002 then goal else current + (goal - current) * k
		end
		setLevel(rec.shown, zone, current)
	end
	if differs(rec.shown, rec.applied) then
		poseCar(rec, rec.shown, quiet)
		rec.applied = copyState(rec.shown)
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local now = os.clock()
	local k = math.min(1, EASE_RATE * dt)
	for _, entry in entries do
		local rec = entry.rec
		if rec == nil then
			if now >= entry.nextTry then
				entry.nextTry = now + RETRY_SECONDS
				tryReady(entry)
			end
			continue
		end
		if (rec.root.Position - eye).Magnitude > RANGE then
			continue
		end
		local ok, err = pcall(stepCar, rec, k)
		if not ok then
			warn(`[Crumple] car {entry.model.Name} failed: {err}`)
			rec.applied = copyState(rec.shown) -- not retried every frame
		end
	end
end

function CrumpleController:Start()
	task.spawn(function()
		watch(Workspace:WaitForChild("Vehicles"))
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(step, dt)
		if not ok then
			warn(`[Crumple] step failed: {err}`)
		end
	end)
end

return CrumpleController
