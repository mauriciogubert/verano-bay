--!strict
-- Studio tool (docs/plans/island-city-art.md): turns free Creator Store car models into skins for
-- ReplicatedStorage.Assets.Vehicles (see src/shared/Vehicles/Skins.luau). Insert the models into
-- ServerStorage.Staging (Toolbox or insert_asset), name them as in SOURCES, then run from the Edit command bar:
--   require(game.ServerStorage.Tools.ImportSkins).run()
-- and save the place. To re-apply only the brand-mark rules (DEBADGE) to the skins already imported:
--   require(game.ServerStorage.Tools.ImportSkins).debadgeAll()
-- Each model is:
--   * stripped of scripts, sounds, seats, joints, constraints, values, prompts, GUIs (licence plates), particles,
--     lights, invisible parts and every real brand mark: anything named like a plate, logo, badge or emblem,
--     every Decal and Texture, and the small parts that carried one (emblem pieces)
--   * renamed all the way down: no part, group or attribute keeps the name of a real make or model
--   * stripped of its wheels, after measuring them: wheels are the "Wheels" group and parts or models named
--     FL/FR/RL/RR (or containing wheel/tire/rim/brake); their positions give the forward direction and wheelbase
--   * turned to face -Z with its pivot on the ground between the axles, and its body colour tagged Paint = true
-- Guns (GUN_SOURCES) go to ReplicatedStorage.Assets.Weapons.<weapon id> the same way, minus the wheels: the barrel
-- line is the geometry's longest axis, "up" its second axis (the grip and magazine hang below), the muzzle end is
-- the part named like a muzzle when there is one; the pivot is the centre, facing -Z, with a "Length" attribute.
-- Re-running replaces the skins it makes. Staged models are left where they are.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ImportSkins = {}

-- Staged model name -> our vehicle asset name, with where the model came from (all free Creator Store models).
ImportSkins.SOURCES = {
	C_Compact = { asset = "KaitoMino", from = 8594131646 }, -- a small hatchback
	C_Hatch = { asset = "BrandtArlo", from = 12124518377 }, -- a family hatchback
	C_Muscle = { asset = "HaldenBrawler", from = 133114059439793 }, -- a muscle car
	C_Patrol = { asset = "HaldenSentinel", from = 6349078812 }, -- a police muscle car
	C_Pickup = { asset = "HaldenHauler", from = 9562232802 }, -- an off-road pickup
	C_Suv = { asset = "BrandtKestrel", from = 18358281130, paint = Color3.fromRGB(40, 44, 52) }, -- a tall SUV
}

ImportSkins.GUN_SOURCES = {
	G_Pistol = { asset = "P9", from = 123185446486334 }, -- a polymer pistol
	G_Smg = { asset = "MX", from = 15629898310 }, -- a compact SMG
	G_Pump = { asset = "R12", from = 35731695 }, -- a pump shotgun
	G_Carbine = { asset = "K7", from = 10117965159 }, -- a carbine
	G_Stun = { asset = "STUN", from = 5592452077, flipUp = true }, -- a stun gun (the guess lands upside down)
}

-- Brand marks the name and decal rules cannot see, per vehicle asset.
--   drop:   mesh ids of parts that are nothing but a mark (an emblem, lettering)
--   covers: plain plates over marks modelled into a bigger mesh. Positions are in skin space (pivot on the
--           ground between the axles, facing -Z) at the skin's stored scale; tilt is degrees about X. A plate
--           with paint = true takes the body colour. `on` is the mesh id of the part that carries the mark:
--           CrumpleController moves the plate with that part, so a wreck never shows the mark.
type Cover = {
	pos: Vector3,
	size: Vector3,
	tilt: number?,
	color: Color3?,
	material: Enum.Material?,
	paint: boolean?,
	on: string?,
}
local GREY = Color3.fromRGB(163, 162, 165)
ImportSkins.DEBADGE = {
	BrandtArlo = {
		drop = { "696507301" }, -- lettering on the hatch
		covers = {
			-- oval on the grille
			{ pos = Vector3.new(0, 2.5, -7.95), size = Vector3.new(0.9, 0.36, 0.2), color = GREY, on = "696503399" },
			-- oval on the hatch
			{ pos = Vector3.new(0, 3.45, 7.55), size = Vector3.new(0.8, 0.4, 0.2), paint = true, on = "696507422" },
		},
	},
	HaldenHauler = {
		drop = { "3214984199", "3214971775" }, -- tailgate oval and lettering strip
		covers = {
			{ -- lettering across the grille
				pos = Vector3.new(0, 4.28, -11.05),
				size = Vector3.new(4.7, 0.7, 0.25),
				color = Color3.fromRGB(50, 50, 50),
				on = "3213866756",
			},
		},
	},
	BrandtKestrel = {
		drop = {},
		covers = {
			{ -- round emblem on the grille post
				pos = Vector3.new(0.09, 3.72, -9.52),
				size = Vector3.new(0.5, 0.5, 0.08),
				color = Color3.fromRGB(55, 60, 58),
				material = Enum.Material.Metal,
				on = "10352837291",
			},
		},
	},
	KaitoMino = {
		drop = {},
		covers = {
			{ -- emblem on the hatch
				pos = Vector3.new(0, 3.17, 7.86),
				size = Vector3.new(0.5, 0.55, 0.08),
				tilt = -13,
				paint = true,
				on = "6396916208",
			},
		},
	},
} :: { [string]: { drop: { string }, covers: { Cover } } }

local JUNK_CLASSES = {
	"LuaSourceContainer",
	"Sound",
	"Seat",
	"VehicleSeat",
	"JointInstance",
	"WeldConstraint",
	"NoCollisionConstraint",
	"Constraint",
	"ValueBase",
	"ProximityPrompt",
	"ClickDetector",
	"BillboardGui",
	"SurfaceGui",
	"ParticleEmitter",
	"Light",
	"Humanoid",
	"BodyMover",
	"Fire",
	"Smoke",
	"Sparkles",
	"Trail",
	"Beam",
}

local function isA(inst: Instance, classes: { string }): boolean
	for _, c in classes do
		if inst:IsA(c) then
			return true
		end
	end
	return false
end

-- Words that mark a brand mark or a plate, matched anywhere in a lower-cased name.
local BRAND_WORDS = { "plate", "logo", "badge", "embl", "licen", "srt", "sticker" }
-- A part this small (largest side, in studs, at the source model's scale) that carries a Decal or Texture is a
-- piece of an emblem, not bodywork.
local EMBLEM_SIZE = 1

local function branded(name: string): boolean
	local n = name:lower()
	for _, word in BRAND_WORDS do
		if n:find(word, 1, true) ~= nil then
			return true
		end
	end
	return false
end

-- Removes what could still show or name a real brand: every Decal and Texture, the small parts that carried one,
-- and every leftover instance that is not geometry. Then gives every descendant a plain name.
local function debrand(model: Model)
	for _, inst in model:GetDescendants() do
		if inst.Parent == nil then
			continue
		end
		if inst:IsA("Decal") or inst:IsA("Texture") then
			local host = inst.Parent
			if host:IsA("BasePart") and math.max(host.Size.X, host.Size.Y, host.Size.Z) < EMBLEM_SIZE then
				host:Destroy()
			else
				inst:Destroy()
			end
		end
	end
	for _, inst in model:GetDescendants() do
		if inst.Parent == nil then
			continue
		end
		local keep = inst:IsA("BasePart")
			or inst:IsA("Model")
			or inst:IsA("Folder")
			or inst:IsA("DataModelMesh")
			or inst:IsA("SurfaceAppearance")
		if not keep then
			inst:Destroy()
		end
	end
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.Name = "Body"
		elseif inst:IsA("Model") or inst:IsA("Folder") then
			inst.Name = "Group"
		else
			inst.Name = inst.ClassName
		end
	end
end

local function wheelish(inst: Instance): boolean
	local n = inst.Name
	local l = n:lower()
	if l:find("steer", 1, true) ~= nil then
		return false -- the steering wheel stays in the cabin
	end
	if n == "Wheels" then
		return true
	end
	if n == "FL" or n == "FR" or n == "RL" or n == "RR" or n:match("^[FR][LR][_%l]") ~= nil then
		return true
	end
	return l:find("wheel") ~= nil or l:find("tire") ~= nil or l:find("tyre") ~= nil or (l:find("rim") ~= nil and l:find("trim") == nil) or l:find("brake") ~= nil
end

local function centerOf(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		return inst:GetBoundingBox().Position
	end
	return nil
end

-- Applies ImportSkins.DEBADGE to a finished skin (pivot at the ground centre). Safe to run again.
function ImportSkins.debadge(skin: Model, asset: string): string
	local rule = ImportSkins.DEBADGE[asset]
	if rule == nil then
		return "no rule"
	end
	local dropped, paint = 0, nil :: Color3?
	for _, inst in skin:GetDescendants() do
		if inst.Parent == nil or not inst:IsA("BasePart") then
			continue
		end
		if inst:GetAttribute("Cover") == true then
			inst:Destroy()
		elseif inst:IsA("MeshPart") and table.find(rule.drop, inst.MeshId:match("%d+") or "") ~= nil then
			inst:Destroy()
			dropped += 1
		elseif inst:GetAttribute("Paint") == true then
			paint = inst.Color
		end
	end
	for index, cover in rule.covers do
		local plate = Instance.new("Part")
		plate.Name = "Cover"
		plate.Anchored = true
		plate.CanCollide = false
		plate.CanQuery = false
		plate.CanTouch = false
		plate.Massless = true
		plate.CastShadow = false
		plate.TopSurface = Enum.SurfaceType.Smooth
		plate.BottomSurface = Enum.SurfaceType.Smooth
		plate.Size = cover.size
		plate.Material = cover.material or Enum.Material.SmoothPlastic
		plate.Color = if cover.paint then paint or GREY else cover.color or GREY
		plate.CFrame = skin:GetPivot() * CFrame.new(cover.pos) * CFrame.Angles(math.rad(cover.tilt or 0), 0, 0)
		plate:SetAttribute("Cover", true)
		for _, inst in skin:GetDescendants() do
			if cover.on ~= nil and inst:IsA("MeshPart") and inst.MeshId:match("%d+") == cover.on then
				inst:SetAttribute("Marked", index)
				plate:SetAttribute("On", index)
			end
		end
		if cover.paint then
			plate:SetAttribute("Paint", true)
		end
		plate.Parent = skin
	end
	return `dropped {dropped}, covered {#rule.covers}`
end

-- Runs debadge on every skin already in ReplicatedStorage.Assets.Vehicles.
function ImportSkins.debadgeAll(): string
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vehicles = if assets ~= nil then assets:FindFirstChild("Vehicles") else nil
	assert(vehicles, "ReplicatedStorage.Assets.Vehicles is missing")
	local report = {}
	for _, skin in vehicles:GetChildren() do
		if skin:IsA("Model") then
			table.insert(report, `{skin.Name}: {ImportSkins.debadge(skin, skin.Name)}`)
		end
	end
	table.sort(report)
	return table.concat(report, "\n")
end

-- One staged model -> a skin, or an error string.
local function prepare(source: Model, def: { asset: string, from: number, paint: Color3? }): (Model?, string)
	local model = source:Clone()
	-- Measure the wheels: front = names starting with F (FL, FR...), rear = R.
	local front, rear, nf, nr = Vector3.zero, Vector3.zero, 0, 0
	local wheelBottom = math.huge
	local doomed: { Instance } = {}
	for _, inst in model:GetDescendants() do
		if (inst:IsA("BasePart") or inst:IsA("Model") or inst:IsA("Folder")) and wheelish(inst) then
			table.insert(doomed, inst)
			local c = centerOf(inst)
			-- Only a wheel's outermost group counts: some models name the parts inside every wheel "FL...".
			local nested = inst.Parent ~= nil and inst.Parent.Name:match("^[FR][LR]") ~= nil and wheelish(inst.Parent)
			if c ~= nil and not nested and inst.Name:match("^[FR][LR]") ~= nil then
				if inst.Name:sub(1, 1) == "F" then
					front += c
					nf += 1
				else
					rear += c
					nr += 1
				end
			end
		end
	end
	-- The ground is the lowest point of any wheel part, measured along the world Y axis. (A group's own bounding
	-- box is in the group's orientation, which is often not upright, so it is not used.)
	local function lower(part: BasePart)
		local cf, s = part.CFrame, part.Size
		local x = math.abs(cf.RightVector.Y) * s.X
		local y = math.abs(cf.UpVector.Y) * s.Y
		local z = math.abs(cf.LookVector.Y) * s.Z
		wheelBottom = math.min(wheelBottom, cf.Y - (x + y + z) / 2)
	end
	for _, inst in doomed do
		if inst:IsA("BasePart") then
			lower(inst)
		end
		for _, sub in inst:GetDescendants() do
			if sub:IsA("BasePart") then
				lower(sub)
			end
		end
	end
	if nf == 0 or nr == 0 then
		model:Destroy()
		return nil, "no FL/FR/RL/RR wheels found"
	end
	front /= nf
	rear /= nr
	local forward = Vector3.new(front.X - rear.X, 0, front.Z - rear.Z)
	local wheelbase = forward.Magnitude
	forward = forward.Unit
	local groundCenter = Vector3.new((front.X + rear.X) / 2, wheelBottom, (front.Z + rear.Z) / 2)
	for _, inst in doomed do
		if inst.Parent ~= nil then
			inst:Destroy()
		end
	end

	-- Strip everything that is not visible body.
	for _, inst in model:GetDescendants() do
		if inst.Parent == nil then
			continue
		end
		if isA(inst, JUNK_CLASSES) or branded(inst.Name) then
			inst:Destroy()
		end
	end
	debrand(model)
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") and inst.Transparency >= 0.99 then
			inst:Destroy()
		end
	end

	-- Face -Z with the ground centre at the origin: rotate about the ground centre, then move it to the origin.
	local look = CFrame.lookAt(groundCenter, groundCenter + forward)
	model.WorldPivot = look
	model:PivotTo(CFrame.identity)

	-- Body colour: the colour covering the most area, among opaque non-glass parts.
	local area: { [string]: number } = {}
	local colors: { [string]: Color3 } = {}
	local parts = 0
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") then
			parts += 1
			inst.Anchored = true
			inst.CanCollide = false
			inst.CanQuery = false
			inst.CanTouch = false
			inst.Massless = true
			if inst.Transparency < 0.1 and inst.Material ~= Enum.Material.Glass and inst.Material ~= Enum.Material.Neon then
				local key = inst.Color:ToHex()
				local s = inst.Size
				area[key] = (area[key] or 0) + s.X * s.Y + s.Y * s.Z + s.X * s.Z
				colors[key] = inst.Color
			end
		end
	end
	local best, bestArea = nil, 0
	for key, a in area do
		local c = colors[key]
		local grey = math.abs(c.R - c.G) + math.abs(c.G - c.B) < 0.06 and c.R < 0.2 -- black trim and tyres are not paint
		if a > bestArea and not grey then
			best, bestArea = key, a
		end
	end
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") and best ~= nil and inst.Color:ToHex() == best then
			inst:SetAttribute("Paint", true)
			if def.paint ~= nil then
				inst.Color = def.paint
			end
		end
	end

	model.Name = def.asset
	model:SetAttribute("Wheelbase", wheelbase)
	local marks = ImportSkins.debadge(model, def.asset)
	return model, `{parts} parts, wheelbase {math.round(wheelbase * 10) / 10}, marks: {marks}`
end

-- Largest-eigenvalue axis of a symmetric 3x3 matrix (rows a, b, c) by power iteration, kept perpendicular to `off`.
local function mainAxis(a: Vector3, b: Vector3, c: Vector3, seed: Vector3, off: Vector3?): Vector3
	local function keep(v: Vector3): Vector3
		return if off ~= nil then v - off * v:Dot(off) else v
	end
	local v = keep(seed).Unit
	for _ = 1, 60 do
		local w = keep(Vector3.new(a:Dot(v), b:Dot(v), c:Dot(v)))
		if w.Magnitude < 1e-9 then
			break
		end
		v = w.Unit
	end
	return v
end

local MUZZLE_NAMES = { "smoke", "muzzle", "flash", "cano", "barrel" }

local function prepareGun(source: Model, def: { asset: string, from: number, flipUp: boolean? }): (Model?, string)
	local model = source:Clone()
	for _, inst in model:GetDescendants() do
		if inst.Parent ~= nil and (isA(inst, JUNK_CLASSES) or branded(inst.Name)) then
			inst:Destroy()
		end
	end
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") and inst.Transparency >= 0.99 and inst:FindFirstChildWhichIsA("Decal") == nil then
			local lower = inst.Name:lower()
			local isMuzzle = false
			for _, key in MUZZLE_NAMES do
				isMuzzle = isMuzzle or lower:find(key) ~= nil
			end
			if not isMuzzle then
				inst:Destroy()
			end
		end
	end
	-- Sample every visible part's eight corners, weighted by its volume; note a muzzle-named part.
	local pts: { Vector3 } = {}
	local wts: { number } = {}
	local muzzle: Vector3? = nil
	local total, mean = 0, Vector3.zero
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") then
			local lower = inst.Name:lower()
			for _, key in MUZZLE_NAMES do
				if muzzle == nil and lower:find(key) ~= nil then
					muzzle = inst.Position
				end
			end
			if inst.Transparency >= 0.99 then
				inst:Destroy()
				continue
			end
			local s = inst.Size
			local w = math.max(s.X * s.Y * s.Z, 1e-4) / 8
			for _, sx in { -0.5, 0.5 } do
				for _, sy in { -0.5, 0.5 } do
					for _, sz in { -0.5, 0.5 } do
						local p = (inst.CFrame * CFrame.new(s.X * sx, s.Y * sy, s.Z * sz)).Position
						table.insert(pts, p)
						table.insert(wts, w)
						total += w
						mean += p * w
					end
				end
			end
		end
	end
	if total == 0 then
		model:Destroy()
		return nil, "no parts"
	end
	mean /= total
	local xx, xy, xz, yy, yz, zz = 0, 0, 0, 0, 0, 0
	for i, p in pts do
		local d = p - mean
		local w = wts[i]
		xx += w * d.X * d.X
		xy += w * d.X * d.Y
		xz += w * d.X * d.Z
		yy += w * d.Y * d.Y
		yz += w * d.Y * d.Z
		zz += w * d.Z * d.Z
	end
	local a, b, c = Vector3.new(xx, xy, xz), Vector3.new(xy, yy, yz), Vector3.new(xz, yz, zz)
	local forward = mainAxis(a, b, c, Vector3.new(0.3, 0.2, 1))
	local up = mainAxis(a, b, c, Vector3.new(0.1, 1, 0.2), forward)
	-- Signs: the muzzle end is forward (else the thin barrel's tail); the long tail (grip, magazine) hangs down.
	local skewF, skewU = 0, 0
	for i, p in pts do
		local d = p - mean
		skewF += wts[i] * d:Dot(forward) ^ 3
		skewU += wts[i] * d:Dot(up) ^ 3
	end
	if muzzle ~= nil then
		if (muzzle - mean):Dot(forward) < 0 then
			forward = -forward
		end
	elseif skewF < 0 then
		forward = -forward
	end
	if skewU > 0 then
		up = -up
	end
	if def.flipUp == true then
		up = -up
	end
	local length = 0
	for _, p in pts do
		length = math.max(length, math.abs((p - mean):Dot(forward)))
	end
	model.WorldPivot = CFrame.lookAt(mean, mean + forward, up)
	model:PivotTo(CFrame.identity)
	debrand(model) -- after the muzzle part has been found by its name
	local parts = 0
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") then
			parts += 1
			inst.Anchored = true
			inst.CanCollide = false
			inst.CanQuery = false
			inst.CanTouch = false
			inst.Massless = true
		end
	end
	model.Name = def.asset
	model:SetAttribute("Length", length * 2)
	return model, `{parts} parts, length {math.round(length * 20) / 10}, muzzle {if muzzle then "named" else "guessed"}`
end

function ImportSkins.run(): string
	local staging = ServerStorage:FindFirstChild("Staging")
	assert(staging, "ServerStorage.Staging is missing")
	local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
	assets.Name = "Assets"
	assets.Parent = ReplicatedStorage
	local vehicles = assets:FindFirstChild("Vehicles") or Instance.new("Folder")
	vehicles.Name = "Vehicles"
	vehicles.Parent = assets
	local report = {}
	for name, def in ImportSkins.SOURCES do
		local source = staging:FindFirstChild(name)
		if source == nil or not source:IsA("Model") then
			table.insert(report, `{name}: not staged`)
			continue
		end
		local skin, note = prepare(source, def)
		if skin ~= nil then
			local old = vehicles:FindFirstChild(def.asset)
			if old then
				old:Destroy()
			end
			skin.Parent = vehicles
		end
		table.insert(report, `{name} -> {def.asset}: {note}`)
	end
	local weapons = assets:FindFirstChild("Weapons") or Instance.new("Folder")
	weapons.Name = "Weapons"
	weapons.Parent = assets
	for name, def in ImportSkins.GUN_SOURCES do
		local source = staging:FindFirstChild(name)
		if source == nil or not source:IsA("Model") then
			table.insert(report, `{name}: not staged`)
			continue
		end
		local skin, note = prepareGun(source, def)
		if skin ~= nil then
			local old = weapons:FindFirstChild(def.asset)
			if old then
				old:Destroy()
			end
			skin.Parent = weapons
		end
		table.insert(report, `{name} -> {def.asset}: {note}`)
	end
	table.sort(report)
	return table.concat(report, "\n")
end

return ImportSkins
