-- Studio tool: builds low-poly, flat-shaded meshes in code and publishes them as mesh assets, so a whole building is
-- two to four MeshParts instead of hundreds of parts.
--
--   local K = MeshKit.new("HouseA")
--   K:layer("paint")            what follows goes into this layer (one MeshPart per layer)
--   K:color("#c8d0d8")          colour baked into the faces that follow (Color3 or hex)
--   K:box(x, y, z, w, h, d)     x, z = centre, y = BOTTOM; opts { yaw, skip = "b", top = colour, taper = 0..1, bottom = true }
--   K:finish()                  -> Model in ServerStorage.Kit (published), or K:preview() for a throwaway look
--
-- Layers: "paint" white-based, tinted per copy by Part.Color; "trim" baked colours; "glass" windows, dark by day;
--   "lit" windows that glow at night; "neon" always glowing; "night" neon that is on at night only.
--   K:size(w, d, h)             lot footprint and height; K.tints = { "#..", ... } colours the paint layer may take
--   K:sign(text, x, y, z, w, h, "f", { ink, board, glow })   real text on a building
--   K.smooth = 40               smooth shading: edges flatter than this many degrees are rounded off by light
--   K.rig = { x = {...}, y = {...}, z = {...} }   bones the published meshes can be bent with
--   K.collide = { paint = "hull", trim = "none" }   per layer: "precise" (default), "hull", "box", "none"
-- Space: front of a building faces -Z, ground is y = 0, studs. Faces are given counter-clockwise seen from outside.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local MeshKit = {}
local B = {}
B.__index = B

local function toColor(c)
	if type(c) == "string" then
		return Color3.fromHex(c)
	end
	return c
end

function MeshKit.new(name)
	return setmetatable({ name = name, layers = {}, order = {}, cur = nil, col = Color3.new(1, 1, 1), cf = CFrame.new(), signs = {} }, B)
end

function B:layer(name)
	local l = self.layers[name]
	if not l then
		l = { name = name, verts = {}, faces = {} }
		self.layers[name] = l
		table.insert(self.order, name)
	end
	self.cur = l
	return self
end

function B:color(c)
	self.col = toColor(c)
	return self
end

-- Runs fn with everything it makes moved by cf (a CFrame relative to the current one).
function B:at(cf, fn)
	local old = self.cf
	self.cf = old * cf
	fn(self)
	self.cf = old
	return self
end

local function vert(self, p)
	local v = self.cur.verts
	table.insert(v, self.cf * p)
	return #v
end

function B:tri(a, b, c, color)
	table.insert(self.cur.faces, { vert(self, a), vert(self, b), vert(self, c), toColor(color) or self.col })
	return self
end

function B:quad(a, b, c, d, color)
	local i, j, k, l = vert(self, a), vert(self, b), vert(self, c), vert(self, d)
	local col = toColor(color) or self.col
	table.insert(self.cur.faces, { i, j, k, col })
	table.insert(self.cur.faces, { i, k, l, col })
	return self
end

-- A flat convex polygon, counter-clockwise seen from its front.
function B:poly(pts, color)
	local col = toColor(color) or self.col
	local ids = {}
	for i, p in pts do
		ids[i] = vert(self, p)
	end
	for i = 2, #pts - 1 do
		table.insert(self.cur.faces, { ids[1], ids[i], ids[i + 1], col })
	end
	return self
end

local V = Vector3.new

-- x, z = centre, y = bottom. opts.skip: letters of faces to leave out (l -X, r +X, f -Z, k +Z, t top, b bottom; the
-- bottom is left out unless opts.bottom). opts.taper: the top is this fraction of the bottom (or {x, z}).
function B:box(x, y, z, w, h, d, opts)
	opts = opts or {}
	local skip = opts.skip or ""
	local hw, hd = w / 2, d / 2
	local tx, tz = 1, 1
	if type(opts.taper) == "table" then
		tx, tz = opts.taper[1], opts.taper[2]
	elseif opts.taper then
		tx, tz = opts.taper, opts.taper
	end
	local cf = CFrame.new(x, y, z)
	if opts.yaw then
		cf *= CFrame.Angles(0, math.rad(opts.yaw), 0)
	end
	local ox, oz = (opts.shift and opts.shift[1]) or 0, (opts.shift and opts.shift[2]) or 0
	self:at(cf, function()
		local a, b, c, e = V(-hw, 0, -hd), V(hw, 0, -hd), V(hw, 0, hd), V(-hw, 0, hd)
		local A, B2, C, E = V(-hw * tx + ox, h, -hd * tz + oz), V(hw * tx + ox, h, -hd * tz + oz), V(hw * tx + ox, h, hd * tz + oz), V(-hw * tx + ox, h, hd * tz + oz)
		if not skip:find("f") then
			self:quad(b, a, A, B2)
		end
		if not skip:find("k") then
			self:quad(e, c, C, E)
		end
		if not skip:find("l") then
			self:quad(a, e, E, A)
		end
		if not skip:find("r") then
			self:quad(c, b, B2, C)
		end
		if not skip:find("t") then
			self:quad(A, E, C, B2, opts.top)
		end
		if opts.bottom then
			self:quad(a, b, c, e)
		end
	end)
	return self
end

-- An upright prism over a convex outline { {x, z}, ... } from y0 to y1. scale shrinks the top outline about `about`.
function B:prism(outline, y0, y1, opts)
	opts = opts or {}
	local area = 0
	for i, p in outline do
		local q = outline[i % #outline + 1]
		area += p[1] * q[2] - q[1] * p[2]
	end
	local pts = outline
	if area > 0 then -- make it run so that the side faces point outwards
		pts = {}
		for i = #outline, 1, -1 do
			table.insert(pts, outline[i])
		end
	end
	local s = opts.scale or 1
	local ax, az = (opts.about and opts.about[1]) or 0, (opts.about and opts.about[2]) or 0
	local n = #pts
	local lo, hi = {}, {}
	for i, p in pts do
		lo[i] = V(p[1], y0, p[2])
		hi[i] = V(ax + (p[1] - ax) * s, y1, az + (p[2] - az) * s)
	end
	for i = 1, n do
		local j = i % n + 1
		if s < 1e-3 then
			self:tri(lo[i], lo[j], hi[i])
		else
			self:quad(lo[i], lo[j], hi[j], hi[i])
		end
	end
	if s >= 1e-3 and not opts.noTop then
		self:poly(hi, opts.top)
	end
	if opts.bottom then
		local rev = {}
		for i = n, 1, -1 do
			table.insert(rev, lo[i])
		end
		self:poly(rev)
	end
	return self
end

-- An n-sided upright cylinder or cone frustum; y = bottom. opts { r2 = top radius, bottom, top = colour, turn = degrees }.
function B:cyl(x, y, z, r, h, n, opts)
	opts = opts or {}
	local outline = {}
	for i = 1, n do
		local a = (i - 0.5) / n * math.pi * 2 + math.rad(opts.turn or 0)
		table.insert(outline, { x + math.cos(a) * r, z + math.sin(a) * r })
	end
	return self:prism(outline, y, y + h, { scale = (opts.r2 or r) / r, about = { x, z }, bottom = opts.bottom, top = opts.top, noTop = opts.noTop })
end

-- A cylinder lying along X (wheels, tanks, logs), centred on (x, y, z).
function B:wheel(x, y, z, r, w, n, opts)
	return self:at(CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.new(0, -w / 2, 0), function()
		self:cyl(0, 0, 0, r, w, n, { bottom = true, r2 = opts and opts.r2, top = opts and opts.top })
	end)
end

-- Joins cross-sections (lists of the same number of points, each counter-clockwise seen from the first section's
-- outside end). colors[j] = colour of the strip between points j and j+1. opts { caps = true, open = true }.
function B:loft(rings, colors, opts)
	opts = opts or {}
	local n = #rings[1]
	for i = 1, #rings - 1 do
		local p, q = rings[i], rings[i + 1]
		for j = 1, if opts.open then n - 1 else n do
			local k = j % n + 1
			local c = colors and (colors[j] or colors[1])
			if (p[j] - p[k]).Magnitude < 1e-4 then
				self:tri(p[j], q[j], q[k], c)
			elseif (q[j] - q[k]).Magnitude < 1e-4 then
				self:tri(p[j], q[j], p[k], c)
			else
				self:quad(p[j], q[j], q[k], p[k], c)
			end
		end
	end
	if opts.caps then
		self:poly(rings[1], colors and colors[1])
		local last, rev = rings[#rings], {}
		for i = #last, 1, -1 do
			table.insert(rev, last[i])
		end
		self:poly(rev, colors and colors[1])
	end
	return self
end

-- A gable roof: ridge along X, eaves at y, w and d include the overhang. opts { soffit = colour, gable = colour, thick }.
function B:gable(x, y, z, w, h, d, opts)
	opts = opts or {}
	local t = opts.thick or 0.6
	self:at(CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(opts.yaw or 0), 0), function()
		local hw, hd = w / 2, d / 2
		local fl, fr, bl, br = V(-hw, 0, -hd), V(hw, 0, -hd), V(-hw, 0, hd), V(hw, 0, hd)
		local rl, rr = V(-hw, h, 0), V(hw, h, 0)
		local up = V(0, t, 0)
		self:quad(fr + up, fl + up, rl + up, rr + up)
		self:quad(bl + up, br + up, rr + up, rl + up)
		local soffit = toColor(opts.soffit) or self.col
		self:quad(fl, fr, rr, rl, soffit)
		self:quad(br, bl, rl, rr, soffit)
		for _, e in { { fr, fl }, { bl, br }, { fl, rl }, { rl, bl }, { rr, fr }, { br, rr } } do
			self:quad(e[1], e[2], e[2] + up, e[1] + up, soffit)
		end
		if opts.gable then
			local i = opts.inset or 1.5
			local gd = hd - (opts.eave or i)
			local gh = h * gd / hd
			local gl, gr = -hw + i, hw - i
			self:tri(V(gl, h - gh, -gd), V(gl, h - gh, gd), V(gl, h, 0), opts.gable)
			self:tri(V(gr, h - gh, gd), V(gr, h - gh, -gd), V(gr, h, 0), opts.gable)
		end
	end)
	return self
end

-- A hipped (or, with ridge = 0, pyramid) roof.
function B:hip(x, y, z, w, h, d, opts)
	opts = opts or {}
	local t = opts.thick or 0.6
	self:at(CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(opts.yaw or 0), 0), function()
		local hw, hd = w / 2, d / 2
		local ridge = opts.ridge or math.max(0, hw - hd)
		local fl, fr, br, bl = V(-hw, t, -hd), V(hw, t, -hd), V(hw, t, hd), V(-hw, t, hd)
		local l, r = V(-ridge, h + t, 0), V(ridge, h + t, 0)
		if ridge > 0.01 then
			self:quad(fr, fl, l, r)
			self:quad(bl, br, r, l)
		else
			self:tri(fr, fl, l)
			self:tri(bl, br, l)
		end
		self:tri(br, fr, r)
		self:tri(fl, bl, l)
		self:box(0, 0, 0, w, t, d, { skip = "t", bottom = true })
	end)
	return self
end

-- An upright rectangle on a wall. side: "f" -Z, "k" +Z, "l" -X, "r" +X. u = centre along the wall (x or z), y = bottom,
-- at = the wall's distance from the axis, out = how far it stands off the wall (0.15+).
function B:panel(side, u, y, w, h, at, out, color)
	local o = at + (out or 0.2)
	local a, b, c, d
	if side == "f" then
		a, b, c, d = V(u + w / 2, y, -o), V(u - w / 2, y, -o), V(u - w / 2, y + h, -o), V(u + w / 2, y + h, -o)
	elseif side == "k" then
		a, b, c, d = V(u - w / 2, y, o), V(u + w / 2, y, o), V(u + w / 2, y + h, o), V(u - w / 2, y + h, o)
	elseif side == "l" then
		a, b, c, d = V(-o, y, u - w / 2), V(-o, y, u + w / 2), V(-o, y + h, u + w / 2), V(-o, y + h, u - w / 2)
	else
		a, b, c, d = V(o, y, u + w / 2), V(o, y, u - w / 2), V(o, y + h, u - w / 2), V(o, y + h, u + w / 2)
	end
	return self:quad(a, b, c, d, color)
end

-- A low-poly blob (tree crowns, bushes, rocks): an icosahedron, squashed and jittered. y = centre.
local PHI = (1 + math.sqrt(5)) / 2
local ICO = { { -1, PHI, 0 }, { 1, PHI, 0 }, { -1, -PHI, 0 }, { 1, -PHI, 0 }, { 0, -1, PHI }, { 0, 1, PHI }, { 0, -1, -PHI }, { 0, 1, -PHI }, { PHI, 0, -1 }, { PHI, 0, 1 }, { -PHI, 0, -1 }, { -PHI, 0, 1 } }
local ICO_F = { { 1, 12, 6 }, { 1, 6, 2 }, { 1, 2, 8 }, { 1, 8, 11 }, { 1, 11, 12 }, { 2, 6, 10 }, { 6, 12, 5 }, { 12, 11, 3 }, { 11, 8, 7 }, { 8, 2, 9 }, { 4, 10, 5 }, { 4, 5, 3 }, { 4, 3, 7 }, { 4, 7, 9 }, { 4, 9, 10 }, { 5, 10, 6 }, { 3, 5, 12 }, { 7, 3, 11 }, { 9, 7, 8 }, { 10, 9, 2 } }
function B:blob(x, y, z, rx, ry, rz, seed, jitter)
	local rng = Random.new(seed or 1)
	local j = jitter or 0.12
	local turn = CFrame.Angles(0, rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4))
	local pts = {}
	for i, p in ICO do
		local d = turn * V(p[1], p[2], p[3]).Unit * rng:NextNumber(1 - j, 1 + j)
		pts[i] = V(x + d.X * rx, y + d.Y * ry, z + d.Z * rz)
	end
	local base = self.col
	for _, f in ICO_F do
		local mid = (pts[f[1]] + pts[f[2]] + pts[f[3]]) / 3
		local k = math.clamp((mid.Y - y) / ry, -1, 1) * 0.12
		self:tri(pts[f[1]], pts[f[2]], pts[f[3]], if k > 0 then base:Lerp(Color3.new(1, 1, 1), k) else base:Lerp(Color3.new(), -k * 1.6))
	end
	return self
end

-- Lot footprint (width along X, depth along Z) and height, stored as attributes W, D, H for the city builder.
function B:size(w, d, h)
	self.foot = { w, d }
	self.tall = h
	return self
end

-- A sign with text: centred on (x, y, z), facing `side` ("f" -Z, "k" +Z, "l" -X, "r" +X, or a yaw in degrees).
-- opts { ink, board (nil = no board, letters only), glow = true for letters that ignore shade, font, stroke, upright }.
local YAW = { f = 0, k = 180, l = 90, r = -90 }
function B:sign(text, x, y, z, w, h, side, opts)
	local yaw = if type(side) == "number" then side else YAW[side or "f"]
	table.insert(self.signs, { text = text, cf = self.cf * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0), w = w, h = h, opts = opts or {} })
	return self
end

function MeshKit.sign(model, s)
	local opts = s.opts
	local p = Instance.new("Part")
	p.Name = "Sign"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = Vector3.new(s.w, s.h, 0.3)
	p.CFrame = s.cf
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = if opts.board then 0 else 1
	p.Color = toColor(opts.board or "#101010")
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = math.clamp(math.floor(300 / math.max(s.w, s.h)), 4, 30)
	gui.LightInfluence = if opts.glow then 0 else 0.6
	gui.Brightness = if opts.glow then 2 else 1
	gui.MaxDistance = 1200
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = s.text
	t.TextScaled = true
	t.TextWrapped = true
	t.Font = opts.font or Enum.Font.GothamBlack
	t.TextColor3 = toColor(opts.ink or "#ffffff")
	if opts.stroke then
		local k = Instance.new("UIStroke")
		k.Color = toColor(opts.stroke)
		k.Thickness = 2
		k.Parent = t
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.06, 0), UDim.new(0.06, 0)
	pad.Parent = gui
	t.Parent = gui
	gui.Parent = p
	p.Parent = model
	return p
end

-- Output -----------------------------------------------------------------------------------------------------------

local LOOK = {
	paint = { material = Enum.Material.SmoothPlastic },
	trim = { material = Enum.Material.SmoothPlastic },
	glass = { material = Enum.Material.SmoothPlastic, reflect = 0.12, ghost = true },
	lit = { material = Enum.Material.Glass, tag = "NightWindow", ghost = true },
	neon = { material = Enum.Material.Neon, ghost = true },
	night = { material = Enum.Material.SmoothPlastic, tag = "NightNeon", ghost = true },
}

local FIDELITY = {
	none = Enum.CollisionFidelity.Box,
	box = Enum.CollisionFidelity.Box,
	hull = Enum.CollisionFidelity.Hull,
	precise = Enum.CollisionFidelity.PreciseConvexDecomposition,
}

-- Corner normals for smooth shading: every corner averages the faces that meet there, except across a sharper edge.
local function smoothNormals(layer, angle)
	local limit = math.cos(math.rad(angle))
	local normals, at = {}, {}
	local function key(p)
		return `{math.round(p.X * 400)},{math.round(p.Y * 400)},{math.round(p.Z * 400)}`
	end
	local keys = table.create(#layer.verts)
	for i, p in layer.verts do
		keys[i] = key(p)
	end
	for i, f in layer.faces do
		local a, b, c = layer.verts[f[1]], layer.verts[f[2]], layer.verts[f[3]]
		local n = (b - a):Cross(c - a)
		normals[i] = { n, if n.Magnitude > 1e-9 then n.Unit else Vector3.yAxis }
		for k = 1, 3 do
			local id = keys[f[k]]
			local list = at[id]
			if list == nil then
				list = {}
				at[id] = list
			end
			table.insert(list, i)
		end
	end
	return function(i, corner)
		local own = normals[i][2]
		local sum = Vector3.zero
		for _, other in at[keys[layer.faces[i][corner]]] do
			if normals[other][2]:Dot(own) >= limit then
				sum += normals[other][1]
			end
		end
		return if sum.Magnitude > 1e-9 then sum.Unit else own
	end
end

-- A skeleton: a grid of bones "i_j_k" at the crossings of rig.x, rig.y and rig.z. Every point hangs between four corners
-- of its cell (the simplex it lies in), so moving bones bends the mesh like sheet metal, the same in every mesh of the
-- model. Only bones that hold something are made. (CrumpleController moves them.)
local function skeleton(em, layer, ids, mid, rig)
	local bones = {}
	local function bone(i, j, k)
		local name = `{i}_{j}_{k}`
		if not bones[name] then
			bones[name] = em:AddBone({ Name = name, CFrame = CFrame.new(Vector3.new(rig.x[i], rig.y[j], rig.z[k]) - mid), Virtual = false })
		end
		return bones[name]
	end
	local function span(list, v)
		for i = 1, #list - 1 do
			if v <= list[i + 1] or i == #list - 1 then
				return i, math.clamp((v - list[i]) / (list[i + 1] - list[i]), 0, 1)
			end
		end
		return 1, 0
	end
	local done = {}
	for i, p in layer.verts do
		if done[ids[i]] then
			continue
		end
		done[ids[i]] = true
		local at = {}
		local steps = {}
		for axis, list in { rig.x, rig.y, rig.z } do
			local cell, share = span(list, if axis == 1 then p.X elseif axis == 2 then p.Y else p.Z)
			at[axis] = cell
			steps[axis] = { axis, share }
		end
		table.sort(steps, function(a, b)
			return a[2] > b[2] or a[2] == b[2] and a[1] < b[1]
		end)
		local held, weights = {}, {}
		local last = 1
		for n = 1, 4 do
			local nextShare = if n <= 3 then steps[n][2] else 0
			if last - nextShare > 1e-4 then
				table.insert(held, bone(at[1], at[2], at[3]))
				table.insert(weights, last - nextShare)
			end
			if n <= 3 then
				at[steps[n][1]] += 1
				last = nextShare
			end
		end
		em:SetVertexBones(ids[i], held)
		em:SetVertexBoneWeights(ids[i], weights)
	end
end

local function editable(layer, smooth, rig)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in layer.verts do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local mid = (lo + hi) / 2
	local em = AssetService:CreateEditableMesh()
	local ids = table.create(#layer.verts)
	local shared = {}
	for i, p in layer.verts do
		if smooth then -- corners at the same spot share one vertex (a mesh holds 60,000 at most)
			local key = `{math.round(p.X * 400)},{math.round(p.Y * 400)},{math.round(p.Z * 400)}`
			ids[i] = shared[key] or em:AddVertex(p - mid)
			shared[key] = ids[i]
		else
			ids[i] = em:AddVertex(p - mid)
		end
	end
	local colors, directions = {}, {}
	local function normalId(n)
		local key = `{math.round(n.X * 500)},{math.round(n.Y * 500)},{math.round(n.Z * 500)}`
		directions[key] = directions[key] or em:AddNormal(n)
		return directions[key]
	end
	local normalOf = if smooth then smoothNormals(layer, smooth) else nil
	for i, f in layer.faces do
		local ok, id = pcall(em.AddTriangle, em, ids[f[1]], ids[f[2]], ids[f[3]])
		if ok and id then
			local key = f[4]:ToHex()
			local c = colors[key]
			if not c then
				c = em:AddColor(f[4], 1)
				colors[key] = c
			end
			em:SetFaceColors(id, { c, c, c })
			if normalOf then
				em:SetFaceNormals(id, { normalId(normalOf(i, 1)), normalId(normalOf(i, 2)), normalId(normalOf(i, 3)) })
			end
		end
	end
	if rig then
		skeleton(em, layer, ids, mid, rig)
	end
	return em, mid, hi - lo
end

local function output(self, publish)
	local model = Instance.new("Model")
	model.Name = self.name
	model.WorldPivot = CFrame.new()
	local tris = 0
	for _, name in self.order do
		local layer = self.layers[name]
		if #layer.faces == 0 then
			continue
		end
		tris += #layer.faces
		local em, mid, size = editable(layer, self.smooth, self.rig)
		local kind = LOOK[name] or LOOK[name:match("^%a+")] or LOOK.trim
		local content
		if publish then
			local id
			for try = 1, 4 do
				local ok, result, value = pcall(AssetService.CreateAssetAsync, AssetService, em, Enum.AssetType.Mesh, { Name = `{self.name} {name}`, Description = "Low-poly model" })
				if ok and result == Enum.CreateAssetResult.Success then
					id = value
					break
				end
				warn(`[MeshKit] {self.name} {name}: try {try}: {tostring(result)} {tostring(value)}`)
				task.wait(3 * try)
			end
			assert(id, `could not publish {self.name} {name}`)
			content = Content.fromUri(`rbxassetid://{id}`)
		else
			content = Content.fromObject(em)
		end
		local how = if kind.ghost then "none" else ((self.collide and self.collide[name]) or "precise")
		local fidelity = FIDELITY[how]
		local part
		for try = 1, 5 do
			local ok, made = pcall(AssetService.CreateMeshPartAsync, AssetService, content, { CollisionFidelity = fidelity })
			if ok then
				part = made
				break
			end
			assert(try < 5, tostring(made))
			task.wait(try)
		end
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.CFrame = CFrame.new(mid)
		part.Material = kind.material
		part.Reflectance = kind.reflect or 0
		part.Color = Color3.new(1, 1, 1)
		part.CanCollide = how ~= "none"
		part.CanTouch = false
		part.CanQuery = how ~= "none"
		part.CastShadow = not kind.ghost
		if kind.tag then
			CollectionService:AddTag(part, kind.tag)
			if kind.tag == "NightWindow" then
				part.Color = Color3.fromRGB(30, 40, 64)
				part:SetAttribute("NightOn", true)
				part:SetAttribute("NightColor", Color3.new(1, 1, 1))
			else
				part:SetAttribute("DayColor", Color3.new(1, 1, 1))
			end
		end
		part.Parent = model
		if publish then
			em:Destroy()
		end
	end
	for _, s in self.signs do
		MeshKit.sign(model, s)
	end
	model:SetAttribute("Tris", tris)
	if self.tints then
		model:SetAttribute("Tints", table.concat(self.tints, ","))
	end
	if self.foot then
		model:SetAttribute("W", self.foot[1])
		model:SetAttribute("D", self.foot[2])
	end
	if self.tall then
		model:SetAttribute("H", self.tall)
	end
	return model
end

-- A throwaway copy at cf (shown in workspace.__Preview); its meshes are not saved with the place.
function B:preview(cf)
	local model = output(self, false)
	local folder = workspace:FindFirstChild("__Preview") or Instance.new("Folder")
	folder.Name = "__Preview"
	folder.Parent = workspace
	model:PivotTo(cf or CFrame.new())
	model.Parent = folder
	return model
end

-- Publishes the layers and keeps the finished model in ServerStorage.Kit.<name>, replacing an older one.
function B:finish()
	local model = output(self, true)
	local kit = ServerStorage:FindFirstChild("Kit") or Instance.new("Folder")
	kit.Name = "Kit"
	kit.Parent = ServerStorage
	local old = kit:FindFirstChild(self.name)
	if old then
		old:Destroy()
	end
	model.Parent = kit
	return model
end

return MeshKit
