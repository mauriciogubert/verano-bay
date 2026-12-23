--!strict
-- Studio tool: shared building helpers for the heist sites (BuildSites, BuildRailway, DressLots).
-- A Site has an origin (its floor level, front = local -Z), a Robbery model for the parts RobberyService and
-- GuardService read, and a decor model for everything else.

local CollectionService = game:GetService("CollectionService")

local HeistKit = {}

HeistKit.C = {
	CREAM = Color3.fromRGB(226, 218, 202),
	CHARCOAL = Color3.fromRGB(44, 46, 52),
	BRASS = Color3.fromRGB(190, 152, 84),
	WALNUT = Color3.fromRGB(86, 58, 40),
	STEEL = Color3.fromRGB(150, 154, 160),
	CONCRETE = Color3.fromRGB(168, 166, 160),
	ASPHALT = Color3.fromRGB(62, 62, 66),
	GLASS = Color3.fromRGB(150, 178, 190),
	WINE = Color3.fromRGB(110, 32, 42),
	TEAL = Color3.fromRGB(36, 108, 112),
	RUST = Color3.fromRGB(150, 76, 44),
	WHITE = Color3.fromRGB(238, 238, 234),
	LEAF = Color3.fromRGB(70, 118, 66),
	WARM = Color3.fromRGB(255, 226, 184),
	GOLD = Color3.fromRGB(222, 176, 60),
}
local C = HeistKit.C
local M = Enum.Material

export type Opts = { solid: boolean?, clear: number?, yaw: number?, tilt: CFrame?, shape: Enum.PartType?, parent: Instance? }

local Site = {}
Site.__index = Site

function HeistKit.site(name: string, origin: CFrame, kind: string?, label: string?): any
	local self: any = setmetatable({}, Site)
	self.origin = origin
	self.model = Instance.new("Model")
	self.model.Name = name
	if kind then
		self.model:SetAttribute("RobberyId", name)
		self.model:SetAttribute("Kind", kind)
		self.model:SetAttribute("Label", label)
		CollectionService:AddTag(self.model, "Robbery")
	end
	self.decor = Instance.new("Model")
	self.decor.Name = name .. "Decor"
	self.count = 0
	self.index = 0
	return self
end

-- A box standing on height y (its bottom), centred on x, z.
function Site:box(name: string, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?, opts: Opts?): Part
	local o: Opts = opts or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.shape then
		p.Shape = o.shape
	end
	p.Size = Vector3.new(w, h, d)
	local cf = CFrame.new(x, y + h / 2, z)
	if o.yaw then
		cf *= CFrame.Angles(0, math.rad(o.yaw), 0)
	end
	if o.tilt then
		cf *= o.tilt
	end
	p.CFrame = self.origin * cf
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.CanCollide = o.solid ~= false
	p.CanTouch = false
	p.Transparency = o.clear or 0
	if w * h * d < 6 then
		p.CastShadow = false
	end
	p.Parent = o.parent or self.decor
	self.count += 1
	return p
end

-- An upright cylinder: radius r, height h.
function Site:post(name: string, r: number, h: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?, opts: Opts?): Part
	local p = self:box(name, h, r * 2, r * 2, x, y, z, color, material, opts)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = self.origin * CFrame.new(x, y + h / 2, z) * CFrame.Angles(0, 0, math.rad(90))
	return p
end

-- A wall along X (or Z when alongZ) from a to b, with door gaps { {at, width, height}, ... }.
function Site:wall(name: string, a: number, b: number, at: number, y: number, h: number, thick: number, color: Color3, material: Enum.Material, alongZ: boolean?, gaps: { { number } }?, clear: number?)
	local function piece(p0: number, p1: number, y0: number, y1: number)
		if p1 - p0 < 0.05 or y1 - y0 < 0.05 then
			return
		end
		local mid, len = (p0 + p1) / 2, p1 - p0
		if alongZ then
			self:box(name, thick, y1 - y0, len, at, y0, mid, color, material, { clear = clear })
		else
			self:box(name, len, y1 - y0, thick, mid, y0, at, color, material, { clear = clear })
		end
	end
	local list = gaps or {}
	table.sort(list, function(m, n)
		return m[1] < n[1]
	end)
	local from = a
	for _, g in list do
		piece(from, g[1] - g[2] / 2, y, y + h)
		piece(g[1] - g[2] / 2, g[1] + g[2] / 2, y + g[3], y + h)
		from = g[1] + g[2] / 2
	end
	piece(from, b, y, y + h)
end

function Site:light(part: BasePart, range: number, brightness: number, color: Color3?)
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color, l.Shadows = range, brightness, color or C.WARM, false
	l.Parent = part
end

-- A lit ceiling panel.
function Site:panel(w: number, d: number, x: number, y: number, z: number, range: number?)
	local p = self:box("LightPanel", w, 0.3, d, x, y, z, C.WARM, M.Neon, { solid = false })
	if range then
		self:light(p, math.min(60, range * 1.2), 0.9)
	end
	return p
end

-- Lettering on the front (-Z) of a thin board.
function Site:sign(text: string, w: number, h: number, x: number, y: number, z: number, ink: Color3, board: Color3?, yaw: number?)
	local p = self:box("Sign", w, h, 0.6, x, y, z, board or C.CHARCOAL, M.SmoothPlastic, { solid = false, yaw = yaw, clear = if board then 0 else 1 })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0.2
	gui.Brightness = 1.4
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = ink
	t.Text = text
	t.Parent = gui
	return p
end

-- Edge light that NightController turns on after dark.
function Site:neon(name: string, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3)
	local p = self:box(name, w, h, d, x, y, z, color, M.SmoothPlastic, { solid = false })
	p:SetAttribute("DayColor", color)
	CollectionService:AddTag(p, "NightNeon")
	return p
end

function Site:palm(x: number, y: number, z: number, height: number)
	local seed = math.abs(math.sin(x * 12.9 + z * 78.2))
	self:post("PalmTrunk", 0.8, height, x, y, z, Color3.fromRGB(132, 106, 78), M.Wood)
	for k = 0, 6 do
		local a = (k / 7 + seed) * math.pi * 2
		local p = self:box("PalmLeaf", 1.8, 0.3, 10, x, y + height, z, C.LEAF, M.Grass, { solid = false })
		p.CFrame = self.origin * CFrame.new(x, y + height, z) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-22), 0, 0) * CFrame.new(0, 1.2, -4.4) * CFrame.Angles(math.rad(-14), 0, 0)
	end
end

function Site:tree(x: number, y: number, z: number, height: number)
	local seed = math.abs(math.sin(x * 3.7 + z * 9.1))
	self:post("TreeTrunk", 0.7, height * 0.5, x, y, z, Color3.fromRGB(96, 74, 56), M.Wood)
	for k = 0, 2 do
		local r = height * (0.42 - k * 0.07)
		local a = (seed + k / 3) * math.pi * 2
		self:box("TreeCrown", r * 1.4, r * 1.2, r * 1.4, x + math.cos(a) * r * 0.3, y + height * 0.4 + k * height * 0.13, z + math.sin(a) * r * 0.3, C.LEAF:Lerp(Color3.fromRGB(104, 140, 72), seed * 0.6), M.Grass, { solid = false, shape = Enum.PartType.Ball })
	end
end

function Site:planter(x: number, y: number, z: number, w: number, d: number)
	self:box("Planter", w, 1.8, d, x, y, z, C.CONCRETE, M.Concrete)
	self:box("Hedge", w - 1, 1.6, d - 1, x, y + 1.6, z, C.LEAF, M.Grass, { solid = false })
end

function Site:bench(x: number, y: number, z: number, yaw: number)
	local keep = self.origin
	self.origin = keep * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
	self:box("BenchSeat", 6, 0.4, 1.8, 0, 1.4, 0, C.WALNUT, M.WoodPlanks)
	self:box("BenchBack", 6, 1.6, 0.3, 0, 2, 0.9, C.WALNUT, M.WoodPlanks)
	self:box("BenchLeg", 0.4, 1.4, 1.6, -2.4, 0, 0, C.CHARCOAL, M.Metal)
	self:box("BenchLeg", 0.4, 1.4, 1.6, 2.4, 0, 0, C.CHARCOAL, M.Metal)
	self.origin = keep
end

function Site:lamp(x: number, y: number, z: number)
	self:post("LampPost", 0.3, 15, x, y, z, C.CHARCOAL, M.Metal)
	local head = self:box("Head", 2.4, 0.6, 2.4, x, y + 15, z, C.WARM, M.SmoothPlastic, { solid = false })
	self:light(head, 34, 1.2)
	;(head:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = false
	CollectionService:AddTag(head, "NightLight")
end

-- Robbery parts ---------------------------------------------------------------------------------

function Site:step(step: string, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?, opts: Opts?): Part
	self.index += 1
	local o: Opts = opts or {}
	o.parent = self.model
	local p = self:box("Step_" .. step, w, h, d, x, y, z, color, material, o)
	p:SetAttribute("Step", step)
	p:SetAttribute("Index", self.index)
	CollectionService:AddTag(p, "RobberyStep")
	return p
end

function Site:volume(w: number, h: number, d: number, x: number, y: number, z: number)
	local p = self:box("Volume", w, h, d, x, y, z, C.WHITE, nil, { solid = false, clear = 1, parent = self.model })
	p.CanQuery = false
	p.CastShadow = false
	CollectionService:AddTag(p, "RobberyVolume")
	self.model.PrimaryPart = p
	return p
end

function Site:guard(x: number, y: number, z: number, yaw: number, patrol: Vector3?)
	local p = self:box("GuardPost", 2, 0.2, 2, x, y, z, C.WHITE, nil, { solid = false, clear = 1, yaw = yaw, parent = self.model })
	p.CanQuery = false
	if patrol then
		p:SetAttribute("Patrol", patrol)
	end
	CollectionService:AddTag(p, "GuardPost")
	return p
end

-- Car skins (see Shared.Vehicles.Skins): face -Z, ground at y = 0, midway between the axles.
function HeistKit.skins(): number
	local folder = game:GetService("ReplicatedStorage").Assets.Vehicles
	local made = 0
	local function begin(name: string, wheelbase: number): any
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		local s = HeistKit.site(name, CFrame.identity)
		s.decor.Name = name
		s.decor:SetAttribute("Wheelbase", wheelbase)
		return s
	end
	local function wedge(s: any, name: string, w: number, h: number, d: number, cf: CFrame, color: Color3, material: Enum.Material, paint: boolean?, clear: number?)
		local p = Instance.new("WedgePart")
		p.Name, p.Size, p.CFrame, p.Color, p.Material = name, Vector3.new(w, h, d), cf, color, material
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Transparency = clear or 0
		if paint then
			p:SetAttribute("Paint", true)
		end
		p.Parent = s.decor
	end
	local function paint(p: Part): Part
		p:SetAttribute("Paint", true)
		return p
	end
	local function done(s: any)
		s.decor.WorldPivot = CFrame.identity
		s.decor.Parent = folder
		made += 1
	end

	local ORANGE = Color3.fromRGB(232, 92, 32)
	local GLOSS = M.SmoothPlastic
	local BACK = CFrame.Angles(0, math.pi, 0)
	local v = begin("CorsoVento", 9.6)
	paint(v:box("Body", 6.9, 1.1, 8.6, 0, 1, 0.3, ORANGE, GLOSS))
	paint(v:box("Sill", 7.1, 0.5, 5.6, 0, 0.6, 0, C.CHARCOAL, GLOSS)):SetAttribute("Paint", nil)
	v:box("Floor", 6.4, 0.3, 14.6, 0, 0.5, 0, C.CHARCOAL, GLOSS)
	wedge(v, "Nose", 6.7, 1.3, 4.2, CFrame.new(0, 1.45, -5.9), ORANGE, GLOSS, true)
	wedge(v, "Splitter", 6.9, 0.3, 1.2, CFrame.new(0, 0.6, -7.7), C.CHARCOAL, GLOSS)
	wedge(v, "Windscreen", 5.2, 1.5, 3.6, CFrame.new(0, 2.85, -2.1), Color3.fromRGB(30, 36, 44), M.Glass, false, 0.35)
	paint(v:box("Roof", 4.9, 0.25, 2.4, 0, 3.5, 0.9, ORANGE, GLOSS))
	v:box("SideGlass", 5.1, 1.4, 2.4, 0, 2.1, 0.9, Color3.fromRGB(30, 36, 44), M.Glass, { clear = 0.35 })
	wedge(v, "EngineCover", 5.2, 1.5, 4.4, CFrame.new(0, 2.85, 4.3) * BACK, C.CHARCOAL, GLOSS)
	for k = 0, 3 do
		v:box("Louvre", 3.8, 0.12, 0.35, 0, 3.2 - k * 0.3, 3.1 + k * 0.9, C.STEEL, M.Metal)
	end
	paint(v:box("Tail", 6.8, 1.4, 2.6, 0, 1, 5.9, ORANGE, GLOSS))
	for _, side in { -1, 1 } do
		paint(v:box("Haunch", 1.1, 0.8, 4.2, side * 3, 2, 4.6, ORANGE, GLOSS))
		wedge(v, "FrontArch", 1.1, 0.7, 2.6, CFrame.new(side * 3, 2.2, -4.6), ORANGE, GLOSS, true)
		v:box("Intake", 0.3, 0.9, 1.8, side * 3.45, 1.3, 2.2, C.CHARCOAL, GLOSS)
		v:box("Headlight", 1.5, 0.18, 0.5, side * 2.3, 1.75, -7, C.WHITE, M.Neon)
		v:box("Mirror", 0.7, 0.35, 0.4, side * 3, 2.6, -2.3, C.CHARCOAL, GLOSS)
		v:box("WingPost", 0.25, 1.1, 0.8, side * 2.1, 2.4, 6.6, C.CHARCOAL, GLOSS)
		v:box("Exhaust", 0.7, 0.5, 0.3, side * 0.7, 1.2, 7.25, C.STEEL, M.Metal)
	end
	v:box("TailStrip", 6, 0.2, 0.15, 0, 2, 7.2, Color3.fromRGB(220, 30, 30), M.Neon)
	v:box("Diffuser", 5.6, 0.5, 0.5, 0, 0.6, 7.2, C.CHARCOAL, GLOSS)
	v:box("Wing", 6.6, 0.2, 1.5, 0, 3.5, 6.7, C.CHARCOAL, GLOSS)
	done(v)

	local GREEN = Color3.fromRGB(38, 122, 88)
	local b = begin("KaitoRush", 5.6)
	b:box("Engine", 1.3, 1.3, 1.9, 0, 0.9, 0, C.STEEL, M.Metal)
	b:box("Frame", 0.6, 0.5, 3.6, 0, 2, 0.2, C.CHARCOAL, M.Metal)
	paint(b:box("Tank", 1.2, 0.9, 1.9, 0, 2.4, -0.7, GREEN, GLOSS))
	wedge(b, "Fairing", 1.3, 1.5, 1.7, CFrame.new(0, 2.5, -2.3), GREEN, GLOSS, true)
	wedge(b, "Screen", 1, 0.8, 0.8, CFrame.new(0, 3.6, -1.9), C.GLASS, M.Glass, false, 0.5)
	b:box("Seat", 1, 0.35, 2.1, 0, 2.35, 1.3, C.CHARCOAL, M.Leather)
	wedge(b, "Tail", 0.9, 0.8, 1.5, CFrame.new(0, 2.8, 2.9) * BACK, GREEN, GLOSS, true)
	b:box("Taillight", 0.7, 0.2, 0.15, 0, 2.5, 3.65, Color3.fromRGB(220, 30, 30), M.Neon)
	b:box("Headlight", 0.9, 0.35, 0.2, 0, 2.2, -3.1, C.WHITE, M.Neon)
	b:box("Handlebar", 2.8, 0.2, 0.2, 0, 3.4, -1.5, C.CHARCOAL, M.Metal)
	for _, side in { -1, 1 } do
		b:box("Fork", 0.2, 2.4, 0.25, side * 0.65, 1, -2.5, C.STEEL, M.Metal, { tilt = CFrame.Angles(math.rad(22), 0, 0) })
		b:box("Swingarm", 0.2, 0.35, 2.4, side * 0.65, 1.1, 1.8, C.CHARCOAL, M.Metal)
		b:box("Grip", 0.6, 0.3, 0.3, side * 1.3, 3.35, -1.5, C.CHARCOAL, M.Fabric)
	end
	b:box("Muffler", 0.45, 0.45, 2.4, 0.95, 1.1, 1.9, C.STEEL, M.Metal, { tilt = CFrame.Angles(math.rad(10), 0, 0) })
	done(b)
	return made
end

return HeistKit
