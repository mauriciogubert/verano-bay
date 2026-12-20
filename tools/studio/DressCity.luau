--!strict
-- Studio tool (docs/plans/island-city-art.md): the art pass over the graybox city. Run from the Edit command bar
-- after GenerateGraybox (and BuildIsland), then save the place:
--   require(game.ServerStorage.Tools.DressCity).build()
-- Re-running is safe: every block's "Art" model is rebuilt from scratch.
--   * Downtown towers: dark glass, metal fins and floor bands, neon corner edges and a roof crown (tagged
--     NightNeon), a spire with a beacon on the tallest tower of a block, now and then a helipad.
--   * Eastside low-rises: Mediterranean stucco with a clay-tile roof, windows with shutters, awnings.
--   * Site shells (shops, bank...): pastel plaster walls.
--   * Streets: lamps at block corners (tagged NightLight) and palms along Eastside and the plazas.
--   * Second pass: tower podiums, crown tiers and night windows (NightWindow), searchlight anchors on the two tallest
--     towers, low-rise balconies / chimneys / corner domes, street furniture, cafe sets and harbor warehouse dressing.
-- The building parts themselves stay where they are: they are still the collision and line-of-sight blocks.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)

local DressCity = {}

local GLASS = Color3.fromRGB(22, 30, 52)
local FIN = Color3.fromRGB(58, 64, 80)
local NEON_BLUE = Color3.fromRGB(70, 150, 255)
local NEON_CYAN = Color3.fromRGB(90, 230, 255)
local STUCCO = {
	Color3.fromRGB(242, 228, 200),
	Color3.fromRGB(248, 214, 178),
	Color3.fromRGB(250, 246, 236),
	Color3.fromRGB(246, 226, 150),
	Color3.fromRGB(236, 200, 170),
	Color3.fromRGB(214, 232, 226),
}
local TERRACOTTA = Color3.fromRGB(196, 98, 58)
local SHUTTERS = { Color3.fromRGB(46, 110, 90), Color3.fromRGB(52, 92, 150), Color3.fromRGB(150, 70, 50) }
local AWNINGS = { Color3.fromRGB(190, 40, 40), Color3.fromRGB(30, 110, 160), Color3.fromRGB(40, 130, 80), Color3.fromRGB(220, 160, 40) }
local WINDOW = Color3.fromRGB(40, 52, 66)

local function deco(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = collide == true
	p.CastShadow = collide == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function wedge(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = "Roof"
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.CanTouch = false
	w.Parent = parent
	return w
end

local function neon(p: BasePart)
	CollectionService:AddTag(p, "NightNeon")
	p:SetAttribute("DayColor", p.Color)
end

local FACES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local WINDOW_OFF = Color3.fromRGB(30, 40, 64)
local WINDOWS_PER_FACE = 5
local DARK_METAL = Color3.fromRGB(40, 44, 50)
local FURNITURE: { [string]: boolean } = {
	BenchSeat = true,
	BenchBack = true,
	BenchLeg = true,
	Bin = true,
	Planter = true,
	Bush = true,
	Hydrant = true,
	HydrantCap = true,
	CafeTable = true,
	CafeLeg = true,
	CafeChair = true,
	Umbrella = true,
	UmbrellaPole = true,
}

type Counts = { towers: number, lowRises: number, sites: number, parts: number, windows: number, furniture: number }

-- deco() for the second pass: small parts never cast shadows.
local function prop(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	collide: boolean?
): Part
	local p = deco(parent, name, size, cf, color, material, collide)
	if math.max(size.X, size.Y, size.Z) < 6 then
		p.CastShadow = false
	end
	return p
end

-- An upright cylinder whose bottom centre is `base` (a Cylinder's axis is X, so it is rotated).
local function pillar(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	base: Vector3,
	color: Color3,
	material: Enum.Material,
	collide: boolean?
): Part
	local cf = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local p = prop(parent, name, Vector3.new(height, diameter, diameter), cf, color, material, collide)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function sphere(
	parent: Instance,
	name: string,
	size: Vector3,
	pos: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local p = prop(parent, name, size, CFrame.new(pos), color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

-- Size of a flat plate lying on a face with outward normal `face` (width along the face, thickness outward).
local function faceSize(face: { number }, width: number, height: number, thick: number): Vector3
	return if face[1] ~= 0 then Vector3.new(thick, height, width) else Vector3.new(width, height, thick)
end

-- A point on (or `off` outside) the face of a box centred `c` with half extents hx, hz; `u` runs along the face.
local function facePoint(
	face: { number },
	c: Vector3,
	hx: number,
	hz: number,
	off: number,
	u: number,
	y: number
): Vector3
	local right = Vector3.new(-face[2], 0, face[1])
	return Vector3.new(c.X + face[1] * (hx + off), y, c.Z + face[2] * (hz + off)) + right * u
end

local function lightHead(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	local head = deco(parent, name, size, cf, Color3.fromRGB(255, 226, 170), Enum.Material.SmoothPlastic)
	local light = Instance.new("PointLight")
	light.Range = 28
	light.Brightness = 1.6
	light.Color = Color3.fromRGB(255, 214, 150)
	light.Shadows = false
	light.Enabled = false
	light.Parent = head
	CollectionService:AddTag(head, "NightLight")
	return head
end

local function artFor(block: Instance): Model
	local old = block:FindFirstChild("Art")
	if old then
		old:Destroy()
	end
	local art = Instance.new("Model")
	art.Name = "Art"
	return art
end

-- A glass tower over `b` (a Building part, axis-aligned).
-- `xr` supplies the second-pass random numbers so the first-pass draws (and geometry) never shift.
-- Returns the Y of the highest crown tier (the tower roof when there are no tiers).
local function tower(art: Model, b: BasePart, rng: Random, tallest: boolean, xr: Random): number
	b.Material = Enum.Material.Glass
	b.Color = GLASS
	b.Reflectance = 0.12
	local s, c = b.Size, b.Position
	local bottom, top = c.Y - s.Y / 2, c.Y + s.Y / 2
	-- Fins: one part crosses the whole tower, so it shows on two opposite faces.
	local spacing = 14
	local nx = math.max(1, math.floor(s.X / spacing))
	for i = 1, nx - 1 do
		local x = c.X - s.X / 2 + i * s.X / nx
		deco(art, "Fin", Vector3.new(0.8, s.Y, s.Z + 1), CFrame.new(x, c.Y, c.Z), FIN, Enum.Material.Metal)
	end
	local nz = math.max(1, math.floor(s.Z / spacing))
	for i = 1, nz - 1 do
		local z = c.Z - s.Z / 2 + i * s.Z / nz
		deco(art, "Fin", Vector3.new(s.X + 1, s.Y, 0.8), CFrame.new(c.X, c.Y, z), FIN, Enum.Material.Metal)
	end
	-- Floor bands every few storeys; some glow at night.
	local y = bottom + 24
	while y < top - 8 do
		local band = deco(art, "Band", Vector3.new(s.X + 1.2, 1.2, s.Z + 1.2), CFrame.new(c.X, y, c.Z), FIN, Enum.Material.Metal)
		if rng:NextNumber() < 0.35 then
			band.Color = NEON_BLUE
			neon(band)
		end
		y += rng:NextInteger(18, 30)
	end
	-- Neon corner edges and a roof crown.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local edge = deco(art, "Edge", Vector3.new(1, s.Y, 1), CFrame.new(c.X + sx * (s.X / 2 + 0.2), c.Y, c.Z + sz * (s.Z / 2 + 0.2)), NEON_BLUE, Enum.Material.SmoothPlastic)
			neon(edge)
		end
	end
	for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local len = if side[1] ~= 0 then s.Z + 2 else s.X + 2
		local size = if side[1] ~= 0 then Vector3.new(1, 3, len) else Vector3.new(len, 3, 1)
		local crown = deco(art, "Crown", size, CFrame.new(c.X + side[1] * (s.X / 2 + 0.5), top + 1.5, c.Z + side[2] * (s.Z / 2 + 0.5)), NEON_CYAN, Enum.Material.SmoothPlastic)
		neon(crown)
	end
	-- Roof: a setback box and plant units, or a helipad.
	local helipad = rng:NextNumber() < 0.15 and s.Y > 120
	local tiers = not helipad and s.Y > 140
	local h1 = math.clamp(0.08 * s.Y, 10, 30)
	local h2 = math.clamp(0.05 * s.Y, 6, 20)
	local roof = if tiers then top + h1 + h2 else top
	if helipad then
		local r = math.min(s.X, s.Z) * 0.35
		local pad = deco(art, "Helipad", Vector3.new(0.6, r * 2, r * 2), CFrame.new(c.X, top + 0.3, c.Z) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(30, 32, 38), Enum.Material.Concrete, true)
		pad.Shape = Enum.PartType.Cylinder
		local ring = deco(art, "HelipadRing", Vector3.new(0.4, r * 2 + 2, r * 2 + 2), CFrame.new(c.X, top + 0.2, c.Z) * CFrame.Angles(0, 0, math.pi / 2), NEON_CYAN, Enum.Material.SmoothPlastic)
		ring.Shape = Enum.PartType.Cylinder
		neon(ring)
	else
		-- With crown tiers the roof items must fit on the narrower top tier.
		local spread = if tiers then 0.5 else 1
		local w, d = s.X * rng:NextNumber(0.4, 0.6) * spread, s.Z * rng:NextNumber(0.4, 0.6) * spread
		local h = rng:NextInteger(8, 18)
		deco(art, "Setback", Vector3.new(w, h, d), CFrame.new(c.X, roof + h / 2, c.Z), GLASS, Enum.Material.Glass, true)
		for _ = 1, 3 do
			local u = Vector3.new(rng:NextInteger(4, 8), rng:NextInteger(3, 5), rng:NextInteger(4, 8))
			local px = c.X + rng:NextNumber(-0.4, 0.4) * spread * s.X
			local pz = c.Z + rng:NextNumber(-0.4, 0.4) * spread * s.Z
			deco(art, "RoofUnit", u, CFrame.new(px, roof + u.Y / 2, pz), Color3.fromRGB(120, 124, 130), Enum.Material.DiamondPlate)
		end
		if tallest then
			local spireH = math.floor(s.Y * 0.18)
			local spire = deco(art, "Spire", Vector3.new(1.6, spireH, 1.6), CFrame.new(c.X, roof + h + spireH / 2, c.Z), Color3.fromRGB(230, 240, 255), Enum.Material.SmoothPlastic)
			neon(spire)
			local beacon = deco(art, "Beacon", Vector3.new(3, 3, 3), CFrame.new(c.X, roof + h + spireH + 1.5, c.Z), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
			beacon.Shape = Enum.PartType.Ball
		end
	end

	-- Second pass: podium with storefronts, crown tiers, night windows.
	local podium = Vector3.new(s.X + 3, 14, s.Z + 3)
	local podiumColor = Color3.fromRGB(48, 52, 62)
	prop(art, "Podium", podium, CFrame.new(c.X, bottom + 7, c.Z), podiumColor, Enum.Material.Concrete)
	for _, face in FACES do
		local fw = if face[1] ~= 0 then podium.Z else podium.X
		local front = facePoint(face, c, podium.X / 2, podium.Z / 2, 0.2, 0, bottom + 5.5)
		local glassColor = Color3.fromRGB(120, 170, 200)
		local glass = prop(
			art,
			"Storefront",
			faceSize(face, fw - 6, 8, 0.3),
			CFrame.new(front),
			glassColor,
			Enum.Material.Glass
		)
		glass.Transparency = 0.3
		local lineAt = facePoint(face, c, podium.X / 2, podium.Z / 2, 0.25, 0, bottom + 13.75)
		local line = prop(
			art,
			"PodiumLine",
			faceSize(face, fw, 0.5, 0.5),
			CFrame.new(lineAt),
			NEON_CYAN,
			Enum.Material.SmoothPlastic
		)
		neon(line)
	end
	if tiers then
		local tierTop = top
		for n, spec in { { 0.78, h1 }, { 0.55, h2 } } do
			local tw, td, th = s.X * spec[1], s.Z * spec[1], spec[2]
			local tierCf = CFrame.new(c.X, tierTop + th / 2, c.Z)
			local tier = prop(art, `Tier{n}`, Vector3.new(tw, th, td), tierCf, GLASS, Enum.Material.Glass)
			tier.Reflectance = 0.12
			tierTop += th
			for _, face in FACES do
				local len = if face[1] ~= 0 then td else tw
				local at = Vector3.new(c.X + face[1] * tw / 2, tierTop, c.Z + face[2] * td / 2)
				local bar = prop(
					art,
					"TierEdge",
					faceSize(face, len, 0.6, 0.6),
					CFrame.new(at),
					NEON_BLUE,
					Enum.Material.SmoothPlastic
				)
				neon(bar)
			end
		end
	end
	for _, face in FACES do
		local fw = if face[1] ~= 0 then s.Z else s.X
		local cols = math.clamp(math.floor(fw / 22), 2, 4)
		local rows = math.floor((s.Y - 30) / 24)
		if rows < 1 then
			continue
		end
		local cells: { { number } } = {}
		for col = 1, cols do
			for row = 0, rows - 1 do
				table.insert(cells, { col, row })
			end
		end
		for i = 1, math.min(WINDOWS_PER_FACE, #cells) do
			local j = xr:NextInteger(i, #cells)
			cells[i], cells[j] = cells[j], cells[i]
			local cell = cells[i]
			local along = (cell[1] - (cols + 1) / 2) * (fw / cols)
			local at = facePoint(face, c, s.X / 2, s.Z / 2, 0.25, along, bottom + 22 + cell[2] * 24)
			local winSize = faceSize(face, fw / cols * 0.7, 16, 0.3)
			local win = prop(art, "WinLit", winSize, CFrame.new(at), WINDOW_OFF, Enum.Material.Glass)
			win.CastShadow = false
			CollectionService:AddTag(win, "NightWindow")
			local roll = xr:NextNumber()
			local tint = if roll < 0.55
				then Color3.fromRGB(255, 214, 150)
				elseif roll < 0.85 then Color3.fromRGB(200, 225, 255)
				else Color3.fromRGB(110, 220, 255)
			win:SetAttribute("NightColor", tint)
			win:SetAttribute("NightOn", xr:NextNumber() < 0.62)
		end
	end
	return roof
end

-- A Mediterranean low-rise over `b`: stucco walls, a clay-tile gable roof, windows with shutters, awnings.
local function lowRise(art: Model, b: BasePart, rng: Random, xr: Random)
	b.Material = Enum.Material.Plaster
	b.Color = STUCCO[rng:NextInteger(1, #STUCCO)]
	local s, c = b.Size, b.Position
	local bottom, top = c.Y - s.Y / 2, c.Y + s.Y / 2
	-- Gable roof along the longer side, with a small overhang.
	local alongX = s.X >= s.Z
	local span = if alongX then s.Z + 3 else s.X + 3
	local length = if alongX then s.X + 3 else s.Z + 3
	local rise = math.clamp(span * 0.28, 4, 16)
	local yaw = if alongX then 0 else math.pi / 2
	local base = CFrame.new(c.X, top + rise / 2, c.Z) * CFrame.Angles(0, yaw, 0)
	-- A WedgePart slopes down toward -Z; two back to back make the gable.
	wedge(art, Vector3.new(length, rise, span / 2), base * CFrame.new(0, 0, -span / 4) * CFrame.Angles(0, math.pi, 0), TERRACOTTA, Enum.Material.ClayRoofTiles)
	wedge(art, Vector3.new(length, rise, span / 2), base * CFrame.new(0, 0, span / 4), TERRACOTTA, Enum.Material.ClayRoofTiles)
	deco(art, "Cornice", Vector3.new(s.X + 1.6, 1.2, s.Z + 1.6), CFrame.new(c.X, top - 0.6, c.Z), Color3.fromRGB(250, 248, 240), Enum.Material.Plaster)
	-- Windows on all four faces, ground floor gets an awning instead.
	local shutter = SHUTTERS[rng:NextInteger(1, #SHUTTERS)]
	local awning = AWNINGS[rng:NextInteger(1, #AWNINGS)]
	local floors = math.max(1, math.floor((s.Y - 4) / 11))
	for _, face in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local width = if face[1] ~= 0 then s.Z else s.X
		local cols = math.clamp(math.floor(width / 14), 1, 6)
		local normal = Vector3.new(face[1], 0, face[2])
		local right = Vector3.new(-face[2], 0, face[1])
		local facePos = c + normal * ((if face[1] ~= 0 then s.X else s.Z) / 2)
		local look = CFrame.lookAt(Vector3.zero, normal)
		for col = 1, cols do
			local u = (col - (cols + 1) / 2) * (width / cols)
			for floor = 1, floors do
				local wy = bottom + 4 + (floor - 0.5) * ((s.Y - 4) / floors)
				local at = facePos + right * u + Vector3.new(0, wy - c.Y, 0)
				if floor == 1 then
					local aw = deco(art, "Awning", Vector3.new(width / cols - 2, 0.4, 4), (look + at + normal * 2 + Vector3.new(0, 2.5, 0)) * CFrame.Angles(math.rad(-18), 0, 0), awning, Enum.Material.Fabric)
					aw.CastShadow = true
					deco(art, "Shopfront", Vector3.new(width / cols - 4, 6, 0.4), look + at + normal * 0.2 + Vector3.new(0, -1, 0), WINDOW, Enum.Material.Glass)
				else
					deco(art, "Window", Vector3.new(3.4, 5.5, 0.4), look + at + normal * 0.2, WINDOW, Enum.Material.Glass)
					for _, side in { -1, 1 } do
						deco(art, "Shutter", Vector3.new(1.7, 5.5, 0.3), look + at + normal * 0.25 + right * side * 2.6, shutter, Enum.Material.Wood)
					end
				end
			end
		end
	end

	-- Second pass (xr draws only): pilasters, balconies, chimneys, a corner tower with a dome.
	local floorH = (s.Y - 4) / floors
	local plaster = Color3.fromRGB(250, 246, 236)
	local boxColors = { Color3.fromRGB(220, 90, 140), Color3.fromRGB(210, 60, 60), Color3.fromRGB(240, 200, 70) }
	for _, face in FACES do
		local width = if face[1] ~= 0 then s.Z else s.X
		local cols = math.clamp(math.floor(width / 14), 1, 6)
		local normal = Vector3.new(face[1], 0, face[2])
		for k = 1, cols - 1 do
			local along = (k - cols / 2) * (width / cols)
			local at = facePoint(face, c, s.X / 2, s.Z / 2, 0, along, bottom + floorH / 2)
			prop(art, "Pilaster", faceSize(face, 1.2, floorH, 0.6), CFrame.new(at), plaster, Enum.Material.Plaster)
		end
		for col = 1, cols do
			local along = (col - (cols + 1) / 2) * (width / cols)
			for floor = 2, floors do
				if xr:NextNumber() >= 0.4 then
					continue
				end
				local wy = bottom + 4 + (floor - 0.5) * floorH
				local at = facePoint(face, c, s.X / 2, s.Z / 2, 0, along, wy)
				local bcf = CFrame.lookAt(at, at + normal)
				local slabY = wy - 3.55
				prop(
					art,
					"Balcony",
					Vector3.new(5, 0.4, 2.2),
					bcf * CFrame.new(0, slabY - wy, -1.1),
					Color3.fromRGB(236, 226, 208),
					Enum.Material.Concrete
				)
				local railY = slabY + 1
				prop(
					art,
					"Rail",
					Vector3.new(5, 1.6, 0.2),
					bcf * CFrame.new(0, railY - wy, -2.1),
					DARK_METAL,
					Enum.Material.Metal
				)
				for _, side in { -1, 1 } do
					prop(
						art,
						"Rail",
						Vector3.new(0.2, 1.6, 2.2),
						bcf * CFrame.new(side * 2.4, railY - wy, -1.1),
						DARK_METAL,
						Enum.Material.Metal
					)
				end
				local boxColor = boxColors[xr:NextInteger(1, #boxColors)]
				prop(
					art,
					"FlowerBox",
					Vector3.new(4, 0.6, 0.8),
					bcf * CFrame.new(0, railY - wy + 0.4, -2.6),
					boxColor,
					Enum.Material.Grass
				)
			end
		end
	end
	-- Chimneys sink 1 stud into the ridge, which runs along the longer side.
	for _ = 1, xr:NextInteger(1, 3) do
		local along = xr:NextNumber(-0.35, 0.35) * length
		local at = if alongX then Vector3.new(c.X + along, 0, c.Z) else Vector3.new(c.X, 0, c.Z + along)
		local chimneyY = top + rise - 1 + 2.5
		prop(
			art,
			"Chimney",
			Vector3.new(2, 5, 2),
			CFrame.new(at.X, chimneyY, at.Z),
			Color3.fromRGB(170, 90, 60),
			Enum.Material.Brick
		)
	end
	if xr:NextNumber() < 1 / 6 and s.X >= 60 and s.Z >= 60 then
		local sx = if xr:NextInteger(0, 1) == 0 then -1 else 1
		local sz = if xr:NextInteger(0, 1) == 0 then -1 else 1
		local towerH = s.Y + 22
		local tx, tz = c.X + sx * (s.X / 2 - 7), c.Z + sz * (s.Z / 2 - 7)
		local wallColor = b.Color
		prop(
			art,
			"CornerTower",
			Vector3.new(14, towerH, 14),
			CFrame.new(tx, bottom + towerH / 2, tz),
			wallColor,
			Enum.Material.Plaster
		)
		local domeAt = Vector3.new(tx, bottom + towerH, tz)
		sphere(art, "Dome", Vector3.new(14, 14, 14), domeAt, Color3.fromRGB(70, 150, 130), Enum.Material.Metal)
		pillar(art, "Finial", 0.5, 4, domeAt + Vector3.new(0, 7, 0), Color3.fromRGB(200, 170, 90), Enum.Material.Metal)
	end
end

local function lamp(parent: Instance, pos: Vector3)
	deco(parent, "LampPost", Vector3.new(0.6, 14, 0.6), CFrame.new(pos + Vector3.new(0, 7, 0)), Color3.fromRGB(40, 42, 46), Enum.Material.Metal, true)
	lightHead(parent, "LampHead", Vector3.new(1.6, 1.2, 1.6), CFrame.new(pos + Vector3.new(0, 14.4, 0)))
end

local function palm(parent: Instance, pos: Vector3, rng: Random)
	local h = rng:NextInteger(16, 26)
	local lean = CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), 0, math.rad(rng:NextNumber(-8, 8)))
	local cf = CFrame.new(pos) * lean
	local trunk = deco(parent, "PalmTrunk", Vector3.new(h, 1.4, 1.4), cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(130, 100, 70), Enum.Material.Wood, true)
	trunk.Shape = Enum.PartType.Cylinder
	local crown = cf * CFrame.new(0, h, 0)
	for i = 1, 7 do
		local yaw = (i / 7) * math.pi * 2 + rng:NextNumber(0, 0.4)
		local leaf = crown * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -4.5) * CFrame.Angles(math.rad(-25), 0, 0)
		deco(parent, "PalmLeaf", Vector3.new(2.2, 0.3, 9), leaf, Color3.fromRGB(60, 140, 60), Enum.Material.Grass)
	end
end

-- Benches, bins, planters and hydrants every 48 studs along the pad edges (interleaved with the palms).
local function furnish(art: Model, pad: BasePart, xr: Random, palms: boolean)
	local s, c = pad.Size, pad.Position
	local y = c.Y + s.Y / 2
	local wood = Color3.fromRGB(120, 80, 50)
	for _, side in FACES do
		local len = if side[1] ~= 0 then s.Z else s.X
		local normal = Vector3.new(side[1], 0, side[2])
		local along = Vector3.new(-side[2], 0, side[1])
		local edge = Vector3.new(c.X + side[1] * (s.X / 2 - 2.5), y, c.Z + side[2] * (s.Z / 2 - 2.5))
		local u = -len / 2 + 24
		while u <= len / 2 - 24 do
			local pos = edge + along * u
			u += 48
			local roll = xr:NextNumber()
			if roll < 0.35 then
				-- Local -Z faces the road, so the back sits at -Z.
				local bcf = CFrame.lookAt(pos, pos + normal)
				prop(
					art,
					"BenchSeat",
					Vector3.new(6, 0.5, 1.8),
					bcf * CFrame.new(0, 1.4, 0),
					wood,
					Enum.Material.Wood,
					true
				)
				prop(
					art,
					"BenchBack",
					Vector3.new(6, 1.6, 0.3),
					bcf * CFrame.new(0, 2.45, -0.75),
					wood,
					Enum.Material.Wood
				)
				for _, lx in { -2.5, 2.5 } do
					prop(
						art,
						"BenchLeg",
						Vector3.new(0.4, 1.4, 1.6),
						bcf * CFrame.new(lx, 0.7, 0),
						DARK_METAL,
						Enum.Material.Metal
					)
				end
			elseif roll < 0.6 or (roll >= 0.85 and not palms) then
				pillar(art, "Bin", 1.6, 2.6, pos, Color3.fromRGB(50, 70, 60), Enum.Material.Metal, true)
			elseif roll < 0.85 then
				local top = pos + Vector3.new(0, 1.8, 0)
				prop(
					art,
					"Planter",
					Vector3.new(5, 1.8, 5),
					CFrame.new(pos + Vector3.new(0, 0.9, 0)),
					Color3.fromRGB(200, 195, 185),
					Enum.Material.Concrete,
					true
				)
				sphere(
					art,
					"Bush",
					Vector3.new(5, 5, 5),
					top + Vector3.new(0, 1, 0),
					Color3.fromRGB(70, 140, 70),
					Enum.Material.Grass
				)
			else
				local red = Color3.fromRGB(200, 40, 40)
				pillar(art, "Hydrant", 1.2, 2.4, pos, red, Enum.Material.Metal, true)
				sphere(
					art,
					"HydrantCap",
					Vector3.new(1.3, 1.3, 1.3),
					pos + Vector3.new(0, 2.4, 0),
					red,
					Enum.Material.Metal
				)
			end
		end
	end
end

-- A cafe set (table, two chairs, umbrella) near the pad-side face of some buildings.
local function cafes(art: Model, pad: BasePart, buildings: { BasePart }, xr: Random)
	local s, c = pad.Size, pad.Position
	local y = c.Y + s.Y / 2
	for _, b in buildings do
		if xr:NextNumber() >= 0.3 then
			continue
		end
		local dx, dz = b.Position.X - c.X, b.Position.Z - c.Z
		local gapX = s.X / 2 - (math.abs(dx) + b.Size.X / 2)
		local gapZ = s.Z / 2 - (math.abs(dz) + b.Size.Z / 2)
		local normal: Vector3
		local halfFace: number
		if gapX <= gapZ then
			normal = Vector3.new(if dx >= 0 then 1 else -1, 0, 0)
			halfFace = b.Size.X / 2
		else
			normal = Vector3.new(0, 0, if dz >= 0 then 1 else -1)
			halfFace = b.Size.Z / 2
		end
		local spot = b.Position + normal * (halfFace + 6)
		if math.abs(spot.X - c.X) > s.X / 2 - 6 or math.abs(spot.Z - c.Z) > s.Z / 2 - 6 then
			continue
		end
		local pos = Vector3.new(spot.X, y, spot.Z)
		local along = Vector3.new(-normal.Z, 0, normal.X)
		pillar(art, "CafeLeg", 0.4, 2.6, pos, DARK_METAL, Enum.Material.Metal)
		local tableCf = CFrame.new(pos + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
		local top = prop(
			art,
			"CafeTable",
			Vector3.new(0.3, 3, 3),
			tableCf,
			Color3.fromRGB(235, 232, 225),
			Enum.Material.Metal
		)
		top.Shape = Enum.PartType.Cylinder
		for _, side in { -1, 1 } do
			local chairAt = pos + along * (side * 2.4) + Vector3.new(0, 0.7, 0)
			prop(
				art,
				"CafeChair",
				Vector3.new(1.4, 1.4, 1.4),
				CFrame.new(chairAt),
				Color3.fromRGB(150, 110, 70),
				Enum.Material.Wood
			)
		end
		pillar(art, "UmbrellaPole", 0.3, 7, pos, DARK_METAL, Enum.Material.Metal)
		local cloth = AWNINGS[xr:NextInteger(1, #AWNINGS)]
		sphere(art, "Umbrella", Vector3.new(8, 2, 8), pos + Vector3.new(0, 7, 0), cloth, Enum.Material.Fabric)
	end
end

-- Lamps at the four corners of a block pad, palms along its edges, then furniture and cafe sets from `xr`.
local function streets(art: Model, pad: BasePart, rng: Random, palms: boolean, xr: Random, buildings: { BasePart })
	local s, c = pad.Size, pad.Position
	local y = c.Y + s.Y / 2
	local inset = 4
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			lamp(art, Vector3.new(c.X + sx * (s.X / 2 - inset), y, c.Z + sz * (s.Z / 2 - inset)))
		end
	end
	if palms then
		local step = 48
		for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local len = if side[1] ~= 0 then s.Z else s.X
			local n = math.floor((len - 30) / step)
			for i = 1, n do
				local u = -len / 2 + 15 + i * ((len - 30) / (n + 1))
				local p = if side[1] ~= 0
					then Vector3.new(c.X + side[1] * (s.X / 2 - 3), y, c.Z + u)
					else Vector3.new(c.X + u, y, c.Z + side[2] * (s.Z / 2 - 3))
				palm(art, p, rng)
			end
		end
	end
	furnish(art, pad, xr, palms)
	if palms then
		cafes(art, pad, buildings, xr)
	end
end

local WAREHOUSE_COLORS = { Color3.fromRGB(120, 130, 140), Color3.fromRGB(150, 90, 70), Color3.fromRGB(90, 110, 120) }

-- Corrugated cladding, roll doors, a stripe and flood lights on the longest face, roof vents.
local function warehouse(art: Model, w: BasePart, padPos: Vector3?, xr: Random)
	w.Material = Enum.Material.CorrugatedMetal
	w.Color = WAREHOUSE_COLORS[xr:NextInteger(1, #WAREHOUSE_COLORS)]
	local s, c = w.Size, w.Position
	local bottom, top = c.Y - s.Y / 2, c.Y + s.Y / 2
	-- The longest face looks along the shorter horizontal axis, away from the block centre.
	local alongZ = s.Z >= s.X
	local width = if alongZ then s.Z else s.X
	local ref = if padPos then padPos else c
	local away = if alongZ then c.X - ref.X else c.Z - ref.Z
	local dir = if away >= 0 then 1 else -1
	local face = if alongZ then { dir, 0 } else { 0, dir }
	local hx, hz = s.X / 2, s.Z / 2
	local doors = xr:NextInteger(2, 3)
	for i = 1, doors do
		local at = facePoint(face, c, hx, hz, 0.2, (i - (doors + 1) / 2) * (width / doors), bottom + 6)
		prop(
			art,
			"RollDoor",
			faceSize(face, 10, 12, 0.4),
			CFrame.new(at),
			Color3.fromRGB(70, 75, 80),
			Enum.Material.Metal
		)
	end
	local stripeAt = facePoint(face, c, hx, hz, 0.2, 0, bottom + s.Y * 0.7)
	local stripeColor = AWNINGS[xr:NextInteger(1, #AWNINGS)]
	prop(art, "Stripe", faceSize(face, width, 2, 0.3), CFrame.new(stripeAt), stripeColor, Enum.Material.SmoothPlastic)
	for _, side in { -1, 1 } do
		local at = facePoint(face, c, hx, hz, 1, side * (width / 2 - 3), top - 2)
		lightHead(art, "FloodLight", Vector3.new(1.6, 1.2, 1.6), CFrame.new(at))
	end
	for _ = 1, 2 do
		local vx = c.X + xr:NextNumber(-0.3, 0.3) * s.X
		local vz = c.Z + xr:NextNumber(-0.3, 0.3) * s.Z
		prop(
			art,
			"Vent",
			Vector3.new(6, 3, 6),
			CFrame.new(vx, top + 1.5, vz),
			Color3.fromRGB(150, 155, 160),
			Enum.Material.Metal
		)
	end
end

local function tally(art: Model, counts: Counts)
	for _, p in art:GetChildren() do
		if p.Name == "WinLit" then
			counts.windows += 1
		elseif FURNITURE[p.Name] then
			counts.furniture += 1
		end
	end
end

local SITE_WALLS = { WallBack = true, WallBackL = true, WallBackR = true, WallFrontL = true, WallFrontR = true, WallLeft = true, WallRight = true, Lintel = true }

function DressCity.build(): string
	local map = Workspace:FindFirstChild("Map")
	assert(map, "Workspace.Map is missing: run GenerateGraybox first")
	local counts: Counts = { towers = 0, lowRises = 0, sites = 0, parts = 0, windows = 0, furniture = 0 }
	-- Downtown towers that can carry a searchlight: the tower, its block's Art model and the Y above its crown.
	local lightSpots: { { height: number, art: Model, x: number, z: number, roof: number } } = {}

	local function blocksOf(district: string): { Instance }
		local folder = map:FindFirstChild(district)
		local blocks = if folder then folder:FindFirstChild("Blocks") else nil
		return if blocks then blocks:GetChildren() else {}
	end

	for i, block in blocksOf("Downtown") do
		local rng = Random.new(5000 + i)
		-- Second-pass randomness is separate so the first-pass geometry never changes.
		local xr = Random.new(105000 + i)
		local art = artFor(block)
		local buildings: { BasePart } = {}
		local pad: BasePart? = nil
		for _, child in block:GetChildren() do
			if child:IsA("BasePart") and child.Name == "Building" then
				table.insert(buildings, child)
			elseif child:IsA("BasePart") and child.Name == "Sidewalk" then
				pad = child
			elseif child:IsA("BasePart") and child.Name == "PlazaFloor" then
				child.Material = Enum.Material.Cobblestone
				child.Color = Color3.fromRGB(205, 190, 170)
			end
		end
		table.sort(buildings, function(a, b)
			return a.Size.Y > b.Size.Y
		end)
		for k, b in buildings do
			local roof = tower(art, b, rng, k == 1 and b.Size.Y > 200, xr)
			table.insert(lightSpots, { height = b.Size.Y, art = art, x = b.Position.X, z = b.Position.Z, roof = roof })
			counts.towers += 1
		end
		if pad then
			streets(art, pad, rng, block:FindFirstChild("PlazaFloor") ~= nil, xr, buildings)
		end
		counts.parts += #art:GetChildren()
		tally(art, counts)
		art.Parent = block
		task.wait()
	end

	-- The two tallest Downtown towers, in different blocks, get a searchlight anchor above their crowns.
	table.sort(lightSpots, function(a, b)
		return a.height > b.height
	end)
	local searchlights = 0
	local lit: { Model } = {}
	for _, spot in lightSpots do
		if searchlights >= 2 or table.find(lit, spot.art) then
			continue
		end
		local anchor = prop(
			spot.art,
			"Searchlight",
			Vector3.new(1, 1, 1),
			CFrame.new(spot.x, spot.roof + 8, spot.z),
			GLASS,
			Enum.Material.SmoothPlastic
		)
		anchor.Transparency = 1
		CollectionService:AddTag(anchor, "NightSearchlight")
		table.insert(lit, spot.art)
		searchlights += 1
	end

	for i, block in blocksOf("Eastside") do
		local rng = Random.new(6000 + i)
		local xr = Random.new(106000 + i)
		local art = artFor(block)
		local buildings: { BasePart } = {}
		for _, child in block:GetChildren() do
			if child:IsA("BasePart") and child.Name == "Building" then
				table.insert(buildings, child)
			end
		end
		for _, child in block:GetChildren() do
			if child:IsA("BasePart") and child.Name == "Building" then
				lowRise(art, child, rng, xr)
				counts.lowRises += 1
			elseif child:IsA("BasePart") and child.Name == "Sidewalk" then
				streets(art, child, rng, true, xr, buildings)
			end
		end
		counts.parts += #art:GetChildren()
		tally(art, counts)
		art.Parent = block
		task.wait()
	end

	for i, block in blocksOf("Harborside") do
		local rng = Random.new(7000 + i)
		local xr = Random.new(107000 + i)
		local art = artFor(block)
		local padPos: Vector3? = nil
		local warehouses: { BasePart } = {}
		for _, child in block:GetChildren() do
			if child:IsA("BasePart") and child.Name == "Sidewalk" then
				padPos = child.Position
				streets(art, child, rng, false, xr, {})
			elseif child:IsA("BasePart") and child.Name == "Warehouse" then
				table.insert(warehouses, child)
			end
		end
		for _, w in warehouses do
			warehouse(art, w, padPos, xr)
		end
		counts.parts += #art:GetChildren()
		tally(art, counts)
		art.Parent = block
		task.wait()
	end

	-- Site shells (shops, bank, police, safehouses): pastel plaster, clay roofs off Downtown.
	local index = 0
	for _, site in map:GetDescendants() do
		if site:IsA("Model") and site:FindFirstChild("WallLeft") ~= nil then
			index += 1
			local color = STUCCO[(index % #STUCCO) + 1]
			local pos = site:GetPivot().Position
			local downtown = math.abs(pos.X) < City.halfExtent() and math.abs(pos.Z) < City.halfExtent()
			for _, p in site:GetChildren() do
				if p:IsA("BasePart") and SITE_WALLS[p.Name] then
					p.Material = Enum.Material.Plaster
					p.Color = color
				elseif p:IsA("BasePart") and p.Name == "Roof" and not downtown then
					p.Material = Enum.Material.ClayRoofTiles
					p.Color = TERRACOTTA
				end
			end
			counts.sites += 1
		end
	end
	local head = `dressed {counts.towers} towers, {counts.lowRises} low-rises, {counts.sites} sites`
	return `{head}, {counts.parts} art parts, {counts.windows} night windows, {counts.furniture} furniture, `
		.. `{searchlights} searchlights`
end

return DressCity
