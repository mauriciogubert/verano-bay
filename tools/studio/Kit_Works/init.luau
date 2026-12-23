-- Kit_Works: industry, harbour, airport, leisure, parks, beach and street furniture for the city kit.
--   local W = require(game.ServerStorage.Tools.Kit_Works:Clone())
--   W.build("ST_Lamp", require(game.ServerStorage.Tools.MeshKit:Clone())):finish()
-- One function per model in M; helpers first. Front is -Z, ground y = 0, studs.

local CollectionService = game:GetService("CollectionService")

local V, CF = Vector3.new, CFrame.new
local rad, sin, cos, pi, abs = math.rad, math.sin, math.cos, math.pi, math.abs

local C = {
	conc = "#c3bbaa", concM = "#a29a8b", concD = "#7d776d", asph = "#575048", asphD = "#46413b",
	dark = "#3a3734", metal = "#66615b", steel = "#a5a19a", white = "#f5f0e4", cream = "#f1e4c6",
	wood = "#b98250", woodD = "#8a5c38", woodL = "#d2a06c",
	red = "#d5453a", orange = "#ee8833", yellow = "#f3c03b", green = "#4b9f58", teal = "#2e9f98", blue = "#2f73bd", navy = "#24395e", pink = "#ec7fa3",
	glass = "#1f2d47", grass = "#74b04e", grassD = "#5f9c43", leaf = "#4f9c48", leafL = "#6cb552", leafD = "#3f8443", trunk = "#7a5638",
	sand = "#ead6a4", water = "#3a90bf", waterL = "#84c4dc", soil = "#5d4433", tyre = "#24272c", hub = "#c3c9cf", gold = "#e6b23e", brick = "#b5593f",
}
local WARM = { "#ffd98a", "#ffe7b0", "#ffcf73", "#fff0cf" }

local M, List = {}, {}
local function def(name, w, d, h, fn, tints)
	table.insert(List, name)
	M[name] = function(K)
		K:size(w, d, h)
		K.tints = tints
		fn(K)
	end
end

local function col3(c)
	return if type(c) == "string" then Color3.fromHex(c) else c
end
-- Lighter (k > 0) or darker (k < 0) version of a colour.
local function sh(c, k)
	c = col3(c)
	return if k > 0 then c:Lerp(Color3.new(1, 1, 1), k) else c:Lerp(Color3.new(), -k)
end

local function upFor(a, b)
	return if abs((b - a).Unit.Y) > 0.99 then V(1, 0, 0) else V(0, 1, 0)
end
-- A square bar from a to b; skip "fk" leaves the end faces out.
local function beam(K, a, b, w, h, skip)
	local len = (b - a).Magnitude
	K:at(CFrame.lookAt(a, b, upFor(a, b)), function()
		K:box(0, -(h or w) / 2, -len / 2, w, h or w, len, { bottom = true, skip = skip })
	end)
end
-- A round pipe from a to b.
local function pipe(K, a, b, r, n, caps, r2)
	local len = (b - a).Magnitude
	K:at(CFrame.lookAt(a, b, upFor(a, b)) * CFrame.Angles(-pi / 2, 0, 0), function()
		K:cyl(0, 0, 0, r, len, n or 6, { noTop = not caps, bottom = caps, r2 = r2 })
	end)
end
-- Convex profile { {z, y}, ... } pushed along X, and { {x, y}, ... } pushed along Z.
local function exX(K, prof, x0, x1, opts)
	opts = opts or {}
	opts.bottom = opts.bottom ~= false
	K:at(CFrame.fromMatrix(Vector3.zero, V(0, 0, 1), V(1, 0, 0), V(0, 1, 0)), function()
		K:prism(prof, x0, x1, opts)
	end)
end
local function exZ(K, prof, z0, z1, opts)
	opts = opts or {}
	opts.bottom = opts.bottom ~= false
	K:at(CFrame.fromMatrix(Vector3.zero, V(1, 0, 0), V(0, 0, -1), V(0, 1, 0)), function()
		K:prism(prof, -z1, -z0, opts)
	end)
end
-- Wall panel, but `wall` is the wall's real x or z coordinate.
local function pan(K, side, u, y, w, h, wall, out, col)
	K:panel(side, u, y, w, h, if side == "f" or side == "l" then -wall else wall, out or 0.25, col)
end
-- A box standing t off a wall (frames, doors, awnings, bands).
local function wbox(K, side, u, y, w, h, wall, t, col, opts)
	if col then
		K:color(col)
	end
	local o = { bottom = true, top = opts and opts.top }
	if side == "f" then
		o.skip = "k"
		K:box(u, y, wall - t / 2, w, h, t, o)
	elseif side == "k" then
		o.skip = "f"
		K:box(u, y, wall + t / 2, w, h, t, o)
	elseif side == "l" then
		o.skip = "r"
		K:box(wall - t / 2, y, u, t, h, w, o)
	else
		o.skip = "l"
		K:box(wall + t / 2, y, u, t, h, w, o)
	end
end
local winN = 0
-- A framed window: o { frame, f = frame width, t = depth, layer = "lit"|"glass", col, sill, cols, rows }.
local function win(K, side, u, y, w, h, wall, o)
	o = o or {}
	local f, t = o.f or 0.7, o.t or 0.5
	winN += 1
	K:layer("trim")
	if f > 0 then
		wbox(K, side, u, y - f, w + 2 * f, h + 2 * f, wall, t, o.frame or C.white)
	end
	if o.sill then
		wbox(K, side, u, y - f - 0.5, w + 2 * f + 1.2, 0.8, wall, t + 0.6, o.sill)
	end
	K:layer(o.layer or "lit")
	pan(K, side, u, y, w, h, wall, t + 0.25, o.col or (if o.layer == "glass" then C.glass else WARM[winN % 4 + 1]))
	if o.cols or o.rows then
		K:layer("trim")
		local fc = o.frame or C.white
		for i = 1, (o.cols or 1) - 1 do
			pan(K, side, u - w / 2 + w * i / o.cols, y, 0.5, h, wall, t + 0.5, fc)
		end
		for i = 1, (o.rows or 1) - 1 do
			pan(K, side, u, y + h * i / o.rows - 0.25, w, 0.5, wall, t + 0.5, fc)
		end
	end
	K:layer("trim")
end
-- A roller door with slats.
local function roller(K, side, u, y, w, h, wall, col, frame)
	K:layer("trim")
	wbox(K, side, u, y, w + 2.4, h + 1.2, wall, 0.6, frame or C.dark)
	local n = math.max(3, math.floor(h / 2.6))
	for i = 0, n - 1 do
		pan(K, side, u, y + h * i / n, w, h / n, wall, 0.9, if i % 2 == 0 then col else sh(col, -0.12))
	end
end
-- A person-sized door.
local function door(K, side, u, y, wall, col, frame, w, h)
	w, h = w or 4.4, h or 8
	K:layer("trim")
	wbox(K, side, u, y, w + 1.2, h + 0.6, wall, 0.4, frame or C.dark)
	pan(K, side, u, y, w, h, wall, 0.7, col or C.teal)
	pan(K, side, u, y + h * 0.55, w * 0.55, h * 0.28, wall, 0.95, C.glass)
end
-- Corners of a (tapered, shifted) box as quads to lay windows on: q.f, q.k, q.l, q.r.
local function boxq(x, y, z, w, h, d, tx, tz, ox, oz)
	tx, tz, ox, oz = tx or 1, tz or 1, ox or 0, oz or 0
	local hw, hd = w / 2, d / 2
	local a, b, c, e = V(x - hw, y, z - hd), V(x + hw, y, z - hd), V(x + hw, y, z + hd), V(x - hw, y, z + hd)
	local A, B, D, E = V(x - hw * tx + ox, y + h, z - hd * tz + oz), V(x + hw * tx + ox, y + h, z - hd * tz + oz), V(x + hw * tx + ox, y + h, z + hd * tz + oz), V(x - hw * tx + ox, y + h, z + hd * tz + oz)
	return { f = { b, a, A, B }, k = { e, c, D, E }, l = { a, e, E, A }, r = { c, b, B, D } }
end
-- Part of a quad (u along its bottom edge, v up), lifted `out` off it.
local function inq(K, q, u0, u1, v0, v1, out, color)
	local a, b, c, d = q[1], q[2], q[3], q[4]
	local n = (b - a):Cross(d - a).Unit * out
	local function p(u, v)
		return a:Lerp(b, u):Lerp(d:Lerp(c, u), v) + n
	end
	K:quad(p(u0, v0), p(u1, v0), p(u1, v1), p(u0, v1), color)
end
-- Ground slab: top at 0.4, sides down to -4.
local function slab(K, w, d, col, x, z, top)
	K:layer("trim"):color(col or C.conc)
	K:box(x or 0, -4, z or 0, w, (top or 0.4) + 4, d)
end
-- A flat rectangle or line on the ground.
local function flat(K, x, y, z, w, d, col, yaw)
	K:at(CF(x, y, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		K:quad(V(-w / 2, 0, d / 2), V(w / 2, 0, d / 2), V(w / 2, 0, -d / 2), V(-w / 2, 0, -d / 2), col)
	end)
end
-- A flat n-gon facing up.
local function disc(K, x, y, z, r, n, col, rz, turn)
	local pts = {}
	for i = n, 1, -1 do
		local a = (i - 0.5) / n * 2 * pi + rad(turn or 0)
		table.insert(pts, V(x + cos(a) * r, y, z + sin(a) * (rz or r)))
	end
	K:poly(pts, col)
end
-- Rectangular rim (parapet, kerb): outer w x d, thickness t. lip = draw the underside too.
local function rim(K, x, z, w, d, y, h, t, col, lip, top)
	if col then
		K:color(col)
	end
	local s = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
	local function o(i, yy, inn)
		local p = s[(i - 1) % 4 + 1]
		return V(x + p[1] * (w / 2 - inn), yy, z + p[2] * (d / 2 - inn))
	end
	for i = 1, 4 do
		K:quad(o(i + 1, y, 0), o(i, y, 0), o(i, y + h, 0), o(i + 1, y + h, 0))
		K:quad(o(i + 1, y + h, 0), o(i, y + h, 0), o(i, y + h, t), o(i + 1, y + h, t), top)
		K:quad(o(i, y, t), o(i + 1, y, t), o(i + 1, y + h, t), o(i, y + h, t))
		if lip then
			K:quad(o(i, y, 0), o(i + 1, y, 0), o(i + 1, y, t), o(i, y, t))
		end
	end
end
-- Round ring wall with n sides.
local function tube(K, x, y, z, r, rin, h, n, col, top, inner)
	if col then
		K:color(col)
	end
	local function p(i, rr, yy)
		local a = (i - 0.5) / n * 2 * pi
		return V(x + cos(a) * rr, yy, z + sin(a) * rr)
	end
	for i = 1, n do
		K:quad(p(i + 1, r, y), p(i, r, y), p(i, r, y + h), p(i + 1, r, y + h))
		K:quad(p(i + 1, r, y + h), p(i, r, y + h), p(i, rin, y + h), p(i + 1, rin, y + h), top)
		K:quad(p(i, rin, y), p(i + 1, rin, y), p(i + 1, rin, y + h), p(i, rin, y + h), inner)
	end
end
-- Parasol: striped cone with a valance. y = edge height.
local function parasol(K, x, y, z, r, rise, c1, c2, n)
	n = n or 8
	local top = V(x, y + rise, z)
	local under = V(x, y + rise - 0.4, z)
	for i = 1, n do
		local a, b = (i - 1) / n * 2 * pi, i / n * 2 * pi
		local p, q = V(x + cos(a) * r, y, z + sin(a) * r), V(x + cos(b) * r, y, z + sin(b) * r)
		local c = if i % 2 == 1 then c1 else c2
		K:tri(q, p, top, c)
		K:quad(q - V(0, 0.6, 0), p - V(0, 0.6, 0), p, q, sh(c, -0.1))
		K:tri(p - V(0, 0.6, 0), q - V(0, 0.6, 0), under, sh(c, -0.25))
	end
end
-- Trees and bushes.
local function tree(K, x, y, z, h, r, seed, col)
	K:color(C.trunk)
	K:cyl(x, y - 1, z, r * 0.17, h * 0.6 + 1, 5, { r2 = r * 0.11, noTop = true })
	col = col or C.leaf
	K:color(col):blob(x, y + h * 0.62, z, r, h * 0.3, r, seed)
	K:color(sh(col, 0.08)):blob(x + r * 0.25, y + h * 0.84, z - r * 0.15, r * 0.66, h * 0.17, r * 0.66, seed + 7)
end
local function pine(K, x, y, z, h, r, col)
	K:color(C.trunk):cyl(x, y - 1, z, r * 0.16, h * 0.3 + 1, 5, { noTop = true })
	col = col or C.leafD
	for i = 0, 2 do
		K:color(sh(col, i * 0.07)):cyl(x, y + h * (0.2 + i * 0.24), z, r * (1 - i * 0.26), h * 0.34, 7, { r2 = if i == 2 then 0.001 else r * (0.36 - i * 0.1), bottom = true, turn = i * 20 })
	end
end
local function palm(K, x, y, z, h, r, turn)
	K:color("#a57c50")
	local top = V(x + h * 0.08, y + h, z)
	pipe(K, V(x, y - 1, z), V(x + h * 0.02, y + h * 0.5, z), r * 0.11, 5, false, r * 0.09)
	pipe(K, V(x + h * 0.02, y + h * 0.48, z), top, r * 0.09, 5, false, r * 0.075)
	for i = 1, 7 do
		local a = i / 7 * 2 * pi + (turn or 0)
		local d, s = V(cos(a), 0, sin(a)), V(-sin(a), 0, cos(a)) * r * 0.17
		local m, e = top + d * r * 0.55 + V(0, r * 0.18, 0), top + d * r - V(0, r * 0.35, 0)
		local c1, c2 = C.leaf, C.leafL
		K:tri(top, m + s, m, c1)
		K:tri(top, m, m - s, c2)
		K:tri(m + s, e, m, c1)
		K:tri(m, e, m - s, c2)
		K:tri(top, m - s, m + s, C.leafD)
		K:tri(m + s, m - s, e, C.leafD)
	end
	K:color("#7c5232"):blob(top.X, top.Y - r * 0.06, top.Z, r * 0.13, r * 0.12, r * 0.13, 3)
end
-- Post-and-rail fence from a to b (Vector3 on the ground).
local function fence(K, a, b, h, step, col, rails, t)
	K:color(col)
	t = t or 0.5
	local len = (b - a).Magnitude
	local n = math.max(1, math.floor(len / step + 0.5))
	local yaw = math.deg(math.atan2(-(b - a).Z, (b - a).X))
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		K:box(p.X, p.Y - 1, p.Z, t, h + 1.2, t, { yaw = yaw })
	end
	for i = 1, rails or 2 do
		local y = h * i / (rails or 2) - t * 0.4
		beam(K, a + V(0, y, 0), b + V(0, y, 0), t * 0.6, t * 0.6, "fk")
	end
end
-- Roof things.
local function ac(K, x, y, z, s, yaw)
	s = s or 1
	K:at(CF(x, y, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		K:color("#c4c9cc"):box(0, 0, 0, 7 * s, 4 * s, 5 * s, { top = "#dde0e1" })
		disc(K, 0, 4 * s + 0.2, 0, 1.9 * s, 8, C.dark)
		pan(K, "f", 0, 0.8 * s, 5.4 * s, 2.4 * s, -2.5 * s, 0.2, C.metal)
		pan(K, "k", 0, 0.8 * s, 5.4 * s, 2.4 * s, 2.5 * s, 0.2, C.metal)
	end)
end
local function vent(K, x, y, z, r, h, col)
	K:color(col or C.steel):cyl(x, y, z, r, h, 6, { noTop = true })
	K:color(sh(col or C.steel, -0.15)):cyl(x, y + h, z, r * 1.7, r * 0.5, 6, { bottom = true })
	K:cyl(x, y + h + r * 0.5, z, r * 1.7, r * 0.7, 6, { r2 = 0.001 })
end
-- Wheels: the outer face looks to side s (-1 or 1) on X.
local function tyre(K, x, z, r, w, s, hub)
	K:at(CF(x, r * 0.924, z) * CFrame.Angles(0, 0, if s < 0 then pi / 2 else -pi / 2), function()
		K:color(C.tyre):cyl(0, -w / 2, 0, r, w, 8)
		disc(K, 0, w / 2 + 0.08, 0, r * 0.56, 6, hub or C.hub)
	end)
end
local function arch(K, x, z, r, s, y0)
	local pts = {}
	for i = 0, 4 do
		local a = i / 4 * pi
		table.insert(pts, V(x, y0 + sin(a) * r, z - s * cos(a) * r))
	end
	K:poly(pts, C.tyre)
end
-- Body cross-section for lofts along Z: bottom, widest line, shoulder.
local function sec(z, y0, wb, ym, wm, yt, wt)
	return { V(-wb, y0, z), V(-wm, ym, z), V(-wt, yt, z), V(wt, yt, z), V(wm, ym, z), V(wb, y0, z) }
end
-- Shipping container, long side along X unless yaw.
local function box40(K, x, y, z, col, yaw, len)
	len = len or 36
	K:at(CF(x, y, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		K:color(col):box(0, 0, 0, len, 8.8, 8.4, { top = sh(col, 0.1) })
		local d = sh(col, -0.17)
		local n = math.floor(len / 5)
		for i = 1, n do
			local u = -len / 2 + len * (i - 0.5) / n
			pan(K, "f", u, 1, 2.2, 6.8, -4.2, 0.22, d)
			pan(K, "k", u, 1, 2.2, 6.8, 4.2, 0.22, d)
		end
		pan(K, "r", -1.95, 0.9, 3.5, 7, len / 2, 0.22, d)
		pan(K, "r", 1.95, 0.9, 3.5, 7, len / 2, 0.22, d)
		pan(K, "r", -0.8, 0.9, 0.4, 7, len / 2, 0.5, C.hub)
		pan(K, "r", 0.8, 0.9, 0.4, 7, len / 2, 0.5, C.hub)
		pan(K, "l", 0, 0.9, 7, 7, -len / 2, 0.22, d)
	end)
end
local BOXES = { "#d2503f", "#2f74b5", "#e39a35", "#3c9a6b", "#e9e4d6", "#7a4b8f", "#2a8f95", "#c9793a", "#3b4d75" }

-- STREET ------------------------------------------------------------------------------------------------------------

-- Adds a real light to a lamp after it is previewed or finished.
local function withHead(K, at)
	for _, fn in { "preview", "finish" } do
		local base = K[fn]
		K[fn] = function(self, ...)
			local model = base(self, ...)
			local p = Instance.new("Part")
			p.Name = "Head"
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			p.Transparency = 1
			p.Size = V(1, 0.5, 2)
			p.CFrame = model:GetPivot() * CF(at)
			local l = Instance.new("PointLight")
			l.Range, l.Brightness, l.Color, l.Enabled = 34, 0.9, Color3.fromRGB(255, 226, 180), false
			l.Parent = p
			CollectionService:AddTag(p, "NightLight")
			p.Parent = model
			return model
		end
	end
end

def("ST_Lamp", 3, 9, 24, function(K)
	K:layer("trim"):color(C.dark)
	K:cyl(0, -1, 3.2, 1.2, 1.8, 8)
	K:cyl(0, 0.8, 3.2, 0.95, 2.6, 8, { r2 = 0.55 })
	K:cyl(0, 3.4, 3.2, 0.42, 17.2, 8, { r2 = 0.3, noTop = true })
	K:color(C.metal):cyl(0, 12.6, 3.2, 0.62, 0.8, 8, { bottom = true })
	K:color(C.dark)
	beam(K, V(0, 20.2, 3.3), V(0, 22.6, 1.2), 0.55, 0.6)
	beam(K, V(0, 22.5, 1.4), V(0, 23, -1.6), 0.55, 0.55)
	K:box(0, 22.5, -2.6, 1.9, 1, 3.8, { taper = { 0.6, 0.8 }, bottom = true })
	K:layer("night"):color("#ffe6b0")
	K:box(0, 22.05, -2.7, 1.4, 0.5, 3, { bottom = true, skip = "t" })
	withHead(K, V(0, 21.9, -2.7))
end)

def("ST_LampNeon", 4, 4, 22, function(K)
	K:layer("trim"):color("#262a38")
	K:cyl(0, -1, 0, 1.9, 1.8, 6)
	K:color("#343a4e"):cyl(0, 0.8, 0, 1.5, 1, 6, { r2 = 1 })
	K:color("#262a38"):box(0, 1.6, 0, 1.3, 18.6, 1.3, { taper = 0.7 })
	K:box(0.9, 13, 0, 0.5, 8.2, 1.7, { bottom = true })
	K:box(-0.9, 10, 0, 0.5, 8.2, 1.7, { bottom = true })
	K:color("#343a4e"):box(0, 20, 0, 3.4, 0.7, 2.6, { bottom = true })
	K:box(0, 20.7, 0, 2, 0.9, 1.6, { taper = 0.4 })
	for _, y in { 5, 7.6 } do
		K:box(0, y, 0, 1.7, 0.6, 1.7, { bottom = true })
	end
	K:layer("neon"):color("#27e3ff")
	K:box(1.3, 13.4, 0, 0.35, 7.4, 1, { bottom = true })
	K:box(0, 1.9, -0.72, 0.4, 7.8, 0.3, { skip = "k" })
	K:box(0, 1.9, 0.72, 0.4, 7.8, 0.3, { skip = "f" })
	K:color("#ff3fb4")
	K:box(-1.3, 10.4, 0, 0.35, 7.4, 1, { bottom = true })
	K:box(0, 19.7, 0, 3, 0.3, 2.2, { bottom = true, skip = "t" })
	K:box(0, 6.4, 0, 1.4, 0.7, 1.4, { skip = "t" })
end)

def("ST_LampPark", 2, 2, 13, function(K)
	K:layer("trim"):color("#2c4a43")
	K:cyl(0, -1, 0, 1, 1.5, 8)
	K:cyl(0, 0.5, 0, 0.75, 1.4, 8, { r2 = 0.35 })
	K:cyl(0, 1.9, 0, 0.26, 7.9, 6, { noTop = true })
	K:cyl(0, 5.4, 0, 0.42, 0.5, 6, { bottom = true })
	K:cyl(0, 9.6, 0, 0.4, 0.6, 6, { r2 = 0.85, bottom = true })
	K:cyl(0, 12, 0, 1, 0.3, 6, { bottom = true })
	K:cyl(0, 12.3, 0, 0.85, 0.7, 6, { r2 = 0.2 })
	for i = 1, 6, 2 do
		local a = (i - 0.5) / 6 * 2 * pi
		beam(K, V(cos(a) * 0.76, 10.1, sin(a) * 0.76), V(cos(a) * 0.86, 12.1, sin(a) * 0.86), 0.16, 0.16, "fk")
	end
	K:layer("night"):color("#fff0c4")
	K:cyl(0, 10.2, 0, 0.62, 1.8, 6, { r2 = 0.74, noTop = true })
end)

def("ST_Bench", 8, 3, 4, function(K)
	K:layer("trim")
	for _, x in { -3.2, 3.2 } do
		K:color(C.dark)
		K:box(x, -0.6, -0.9, 0.5, 2.3, 0.5)
		beam(K, V(x, -0.6, 0.8), V(x, 4, 1.35), 0.5, 0.5)
		K:box(x, 1.5, 0, 0.5, 0.35, 2.3, { bottom = true })
		K:box(x, 2.7, -0.2, 0.55, 0.3, 2.2, { bottom = true })
		K:box(x, 1.8, -1.1, 0.4, 0.9, 0.4)
	end
	K:color(C.wood)
	for i, z in { -0.95, -0.2, 0.55 } do
		K:color(if i == 2 then C.woodL else C.wood):box(0, 1.85, z, 7.8, 0.3, 0.6, { bottom = true })
	end
	for i, y in { 2.6, 3.4 } do
		K:color(if i == 2 then C.woodL else C.wood)
		K:at(CF(0, y, 0.85 + y * 0.09) * CFrame.Angles(rad(7), 0, 0), function()
			K:box(0, 0, 0, 7.8, 0.6, 0.28, { bottom = true })
		end)
	end
end)

def("ST_Bin", 2, 2, 4, function(K)
	K:layer("trim"):color("#2f7a63")
	K:cyl(0, -0.6, 0, 0.75, 3.4, 8, { r2 = 0.95, noTop = true })
	K:color(C.white):cyl(0, 1.7, 0, 0.96, 0.45, 8, { bottom = true })
	K:color(C.dark):cyl(0, 2.8, 0, 1.05, 0.3, 8, { bottom = true })
	K:cyl(0, 3.1, 0, 0.7, 0.35, 8, { noTop = true })
	K:color("#25614f"):cyl(0, 3.4, 0, 1.05, 0.25, 8, { bottom = true })
	K:cyl(0, 3.65, 0, 0.95, 0.35, 8, { r2 = 0.4 })
end)

def("ST_BusStop", 18, 7, 11, function(K)
	K:layer("trim"):color(C.dark)
	for _, x in { -7.4, -2.5, 2.4, 6 } do
		K:box(x, -1, 2.4, 0.5, 10.6, 0.5, { skip = "t" })
	end
	K:box(-7.4, -1, -1.6, 0.5, 10.6, 0.5, { skip = "t" })
	K:box(-0.7, 1.2, 2.4, 13.4, 0.5, 0.4, { bottom = true })
	K:box(-0.7, 8.2, 2.4, 13.4, 0.5, 0.4, { bottom = true })
	K:color(C.teal):box(-0.4, 9.6, 0, 16.4, 0.9, 6.8, { bottom = true })
	K:color(C.white):box(-0.4, 10.5, 0, 15.2, 0.4, 5.6)
	K:color("#e9e6dc"):box(-0.4, 9.45, 0, 14.6, 0.2, 5, { bottom = true, skip = "t" })
	-- advert box closes the right end
	K:color(C.dark):box(6.6, 0.2, 0.4, 0.9, 8.4, 5, { bottom = true })
	pan(K, "l", 0.4, 0.9, 4.2, 7, 6.15, 0.2, "#ff9a3d")
	pan(K, "l", 0.4, 0.9, 4.2, 2.4, 6.15, 0.3, "#e2553f")
	pan(K, "r", 0.4, 0.9, 4.2, 7, 7.05, 0.2, "#37b3c4")
	pan(K, "r", 0.4, 0.9, 4.2, 2.6, 7.05, 0.3, "#24627f")
	K:color(C.woodL):box(-2, 2, 1.4, 8.4, 0.4, 1.5, { bottom = true })
	K:color(C.metal):box(-5.2, -1, 1.5, 0.4, 3, 1)
	K:box(1.2, -1, 1.5, 0.4, 3, 1)
	-- stop flag
	K:color(C.metal):box(8.5, -1, -2.4, 0.35, 11.6, 0.35)
	K:color(C.teal):box(8.5, 8, -2.4, 0.5, 2.4, 2, { bottom = true })
	K:color(C.white):box(8.5, 5.4, -2.4, 0.45, 2.2, 1.5, { bottom = true })
	K:sign("BUS", 8.2, 9.2, -2.4, 1.8, 1.5, "l", { ink = "#ffffff" })
	K:sign("BUS", 8.8, 9.2, -2.4, 1.8, 1.5, "r", { ink = "#ffffff" })
	K:sign("FIZZA\nLIME", 6.05, 5.6, 0.4, 3.8, 3.4, "l", { ink = "#ffffff", glow = true })
	K:sign("HALCYON\nBEACH", 7.35, 5.6, 0.4, 3.8, 3.4, "r", { ink = "#ffffff", glow = true })
	K:layer("glass")
	for _, u in { -4.95, -0.05, 4.2 } do
		K:color("#8fc3d6"):box(u, 1.7, 2.4, if u > 4 then 3.1 else 4.4, 6.5, 0.15, { skip = "tlr" })
	end
	K:box(-7.4, 1.7, 0.4, 0.15, 6.5, 3.5, { skip = "tfk" })
end)

def("ST_Planter", 10, 4, 4, function(K)
	K:layer("trim"):color("#d6cfbf")
	K:box(0, -1, 0, 8.8, 2.7, 3, { taper = { 1.08, 1.2 }, skip = "t" })
	rim(K, 0, 0, 10, 4, 1.7, 0.6, 0.6, "#e6e0d2", true)
	flat(K, 0, 1.95, 0, 8.8, 2.8, C.soil)
	K:color(C.leaf):blob(-2.9, 2.6, 0, 1.6, 1.3, 1.35, 4)
	K:color(C.leafL):blob(0, 2.5, 0.1, 1.5, 1.1, 1.3, 9)
	K:color(C.leaf):blob(2.9, 2.6, 0, 1.6, 1.35, 1.35, 13)
	local cols = { "#f06b8f", "#f7c944", "#ffffff", "#f06b8f", "#f7c944", "#ffffff" }
	for i, p in { { -1.4, -0.9, 2.5 }, { 1.5, -0.9, 2.6 }, { -4.1, -0.7, 2.6 }, { 4.1, -0.6, 2.7 }, { -1.5, 1, 2.6 }, { 1.4, 1, 2.6 } } do
		K:color(cols[i]):cyl(p[1], p[3], p[2], 0.42, 0.4, 5, { r2 = 0.2 })
		K:color(C.leafD):cyl(p[1], 1.9, p[2], 0.14, p[3] - 1.9, 3, { noTop = true })
	end
end)

def("ST_TreePit", 7, 7, 20, function(K)
	K:layer("trim")
	K:color(C.concM):box(0, -1, 0, 7, 1.25, 7)
	rim(K, 0, 0, 6, 6, 0.2, 0.25, 0.9, C.metal)
	flat(K, 0, 0.32, 0, 4.4, 4.4, C.soil)
	for i = -1, 1 do
		if i ~= 0 then
			K:color(C.metal):box(i * 1.3, 0.2, 0, 0.35, 0.22, 4.4, { skip = "fk" })
		end
	end
	K:color(C.trunk):cyl(0, 0.2, 0, 0.62, 8.2, 6, { r2 = 0.42, noTop = true })
	beam(K, V(0, 7, 0), V(1.8, 10.5, 0.6), 0.5, 0.5, "fk")
	beam(K, V(0, 6.6, 0), V(-1.7, 10, -0.8), 0.45, 0.45, "fk")
	K:color(C.leaf):blob(-0.6, 11.4, -0.5, 3.3, 3.2, 3.2, 5)
	K:color(sh(C.leaf, 0.05)):blob(0.8, 12.9, 0.6, 3.1, 3.4, 3.1, 11)
	K:color(C.leafL):blob(-0.1, 15.1, 0, 3.15, 4.6, 3.15, 8)
end)

def("ST_Bollard", 1, 1, 3.4, function(K)
	K:layer("trim"):color(C.dark)
	K:cyl(0, -0.8, 0, 0.5, 1.1, 8)
	K:cyl(0, 0.3, 0, 0.36, 2.1, 8, { noTop = true })
	K:color(C.yellow):cyl(0, 2.1, 0, 0.42, 0.5, 8, { bottom = true })
	K:color(C.dark):cyl(0, 2.6, 0, 0.36, 0.3, 8, { noTop = true })
	K:cyl(0, 2.9, 0, 0.46, 0.2, 8, { bottom = true })
	K:cyl(0, 3.1, 0, 0.42, 0.3, 8, { r2 = 0.15 })
end)

def("ST_Phone", 4, 4, 9, function(K)
	K:layer("trim"):color(C.dark):box(0, -1, 0, 3.9, 1.4, 3.9)
	K:color("#e8663d")
	for _, p in { { -1.65, -1.65 }, { 1.65, -1.65 }, { -1.65, 1.65 }, { 1.65, 1.65 } } do
		K:box(p[1], 0.4, p[2], 0.5, 7.2, 0.5, { skip = "t" })
	end
	K:box(0, 0.4, 1.7, 2.8, 7.2, 0.3, { skip = "t" })
	for _, x in { -1.7, 1.7 } do
		K:box(x, 0.4, 0, 0.35, 1.5, 2.8)
	end
	K:box(0, 7.6, 0, 3.9, 0.5, 3.9, { bottom = true })
	K:color("#f3efe4"):box(0, 8.1, 0, 3.2, 0.75, 3.2, { taper = 0.86, top = "#e8663d" })
	K:color(C.steel):box(0, 3.4, 1.3, 1.5, 2.6, 0.6, { bottom = true })
	K:color(C.dark):box(-0.35, 4, 0.9, 0.4, 1.6, 0.35, { bottom = true })
	pan(K, "f", 0.4, 4.4, 0.6, 0.8, 1, 0.1, C.white)
	K:color(C.metal):box(0, 2.9, 1.1, 2.4, 0.25, 1, { bottom = true })
	K:sign("PHONE", 0, 8.48, -1.62, 2.6, 0.6, "f", { ink = "#d5453a" })
	K:sign("PHONE", 0, 8.48, 1.62, 2.6, 0.6, "k", { ink = "#d5453a" })
	K:layer("glass"):color("#a9d3e0")
	for _, x in { -1.7, 1.7 } do
		K:box(x, 1.9, 0, 0.14, 5.7, 2.8, { skip = "tfk" })
	end
end)

def("ST_News", 9, 5, 10, function(K)
	K:layer("trim"):color(C.concD):box(0, -1, 0.3, 8.6, 1.4, 4.2)
	K:color("#2c6e62")
	K:box(0, 0.4, 2, 8.2, 8, 0.6, { skip = "t" })
	K:box(-3.9, 0.4, 0.3, 0.5, 8, 3.6, { skip = "t" })
	K:box(3.9, 0.4, 0.3, 0.5, 8, 3.6, { skip = "t" })
	K:box(0, 0.4, -1.1, 7.4, 2.7, 0.8, { skip = "t" })
	K:color(C.woodL):box(0, 3.1, -1.2, 8.4, 0.4, 1.6, { bottom = true })
	K:color("#235a50"):box(0, 8.4, 0.2, 8.9, 0.5, 4.8, { bottom = true })
	K:color("#2c6e62"):box(0, 8.9, 0.2, 7.6, 1.1, 3.6, { taper = { 0.8, 0.55 } })
	K:color(C.gold):box(0, 9.85, 0.2, 1, 0.5, 1, { taper = 0.3 })
	-- magazines
	local cols = { "#d5453a", "#f3c03b", "#2f73bd", "#f3f1ea", "#ec7fa3", "#4b9f58", "#ee8833" }
	for r = 0, 1 do
		for i = 0, 5 do
			pan(K, "f", -3 + i * 1.2, 4.2 + r * 1.9, 0.95, 1.5, 1.7, 0.2, cols[(i * 2 + r * 3) % 7 + 1])
		end
	end
	for i = 0, 4 do
		pan(K, "f", -2.8 + i * 1.4, 0.9, 1.05, 1.7, -1.5, 0.2, cols[(i * 3 + 1) % 7 + 1])
		K:color(cols[(i * 4) % 7 + 1]):box(-3 + i * 1.5, 3.5, -1.2, 1.1, 0.3, 0.9)
	end
	-- striped awning
	for i = 0, 5 do
		local x0, x1 = -4.2 + i * 1.4, -2.8 + i * 1.4
		local c = if i % 2 == 0 then C.red else C.white
		K:quad(V(x1, 7, -2.7), V(x0, 7, -2.7), V(x0, 8.3, -1.9), V(x1, 8.3, -1.9), c)
		K:quad(V(x1, 6.4, -2.7), V(x0, 6.4, -2.7), V(x0, 7, -2.7), V(x1, 7, -2.7), sh(c, -0.1))
		K:quad(V(x0, 6.95, -2.65), V(x1, 6.95, -2.65), V(x1, 8.2, -1.9), V(x0, 8.2, -1.9), sh(c, -0.3))
	end
	K:sign("NEWS", 0, 9.42, -1.55, 3.6, 0.9, "f", { ink = "#ffe9b0" })
	K:sign("DAILY VERANO", 0, 5.4, 2.5, 6.6, 1.8, "k", { ink = "#ffe9b0" })
end)

local function chair(K, x, z, yaw, col)
	K:at(CF(x, 0, z) * CFrame.Angles(0, rad(yaw), 0), function()
		K:color(col)
		K:box(0, 1.8, 0, 1.6, 0.25, 1.6, { bottom = true })
		K:box(0, 2.05, 0.72, 1.6, 1.7, 0.2)
		K:color(sh(col, -0.25))
		K:box(-0.65, -0.4, 0, 0.18, 2.2, 1.4, { skip = "t" })
		K:box(0.65, -0.4, 0, 0.18, 2.2, 1.4, { skip = "t" })
	end)
end

def("ST_Cafe", 16, 12, 9, function(K)
	K:layer("trim")
	for i, x in { -4.1, 4.1 } do
		local z = if i == 1 then 0.8 else -0.8
		K:color(C.dark):cyl(x, -0.5, z, 1, 0.8, 8)
		K:cyl(x, 0.3, z, 0.18, 2.7, 6, { noTop = true })
		K:color(C.white):cyl(x, 2.8, z, 1.7, 0.25, 8, { bottom = true })
		K:color(C.woodL):cyl(x, 3, z, 0.14, 5.8, 5, { noTop = true })
		parasol(K, x, 7, z, 3.7, 1.6, if i == 1 then C.red else C.teal, C.white)
		K:color(C.white):cyl(x, 8.5, z, 0.22, 0.4, 5)
		local col = if i == 1 then C.woodL else C.yellow
		chair(K, x, z - 2.7, 180, col)
		chair(K, x, z + 2.7, 0, col)
		chair(K, x + (if i == 1 then -2.7 else 2.7), z, if i == 1 then -90 else 90, col)
		K:color(if i == 1 then C.orange else C.blue):cyl(x - 0.7, 3.05, z - 0.6, 0.28, 0.55, 5, { r2 = 0.32 })
		K:color(C.cream):cyl(x + 0.6, 3.05, z + 0.5, 0.5, 0.2, 6)
	end
end)

def("ST_Billboard", 50, 8, 44, function(K)
	K:layer("trim")
	for _, x in { -13, 13 } do
		K:color(C.concM):cyl(x, -4, 0.6, 2.6, 5.4, 8)
		K:color(C.metal):cyl(x, 1.4, 0.6, 1.4, 18.6, 8, { r2 = 1.1, noTop = true })
		K:cyl(x, 1.4, 0.6, 2, 0.6, 8)
	end
	K:color(C.metal)
	beam(K, V(-13, 12, 0.6), V(13, 19.4, 0.6), 0.7, 0.7, "fk")
	beam(K, V(13, 12, 0.6), V(-13, 19.4, 0.6), 0.7, 0.7, "fk")
	-- board and frame
	K:color("#4a525c"):box(0, 20, 0.6, 49, 23.4, 1.6, { bottom = true })
	for i = 0, 5 do
		K:color(C.metal):box(-22.5 + i * 9, 20, 1.9, 0.9, 23.4, 1, { bottom = true })
	end
	K:box(0, 25, 1.7, 49, 0.8, 0.7, { bottom = true })
	K:box(0, 37, 1.7, 49, 0.8, 0.7, { bottom = true })
	local function bar(x, y, w, h)
		K:color(C.white):box(x, y, -0.6, w, h, 1.4, { bottom = true })
	end
	bar(0, 19.4, 50, 1.2)
	bar(0, 42.6, 50, 1.2)
	bar(-24.4, 20.6, 1.2, 22)
	bar(24.4, 20.6, 1.2, 22)
	-- picture: sunset bands, sun and bottle
	local f = -0.2
	for i, c in { "#ef6a3a", "#f58a3c", "#fbaa45", "#ffc857" } do
		pan(K, "f", 0, 20.6 + (i - 1) * 5.5, 47.6, 5.5, f, 0.2, c)
	end
	local pts = {}
	for i = 1, 16 do
		local a = i / 16 * 2 * pi
		table.insert(pts, V(13.5 - cos(a) * 8.4, 31 + sin(a) * 8.4, f - 0.45))
	end
	K:poly(pts, "#fff0b5")
	local function bot(y, r, h, r2, col)
		K:color(col):cyl(13.5, y, -1.9, r, h, 8, { r2 = r2, bottom = true })
	end
	bot(21.4, 2, 8, 2, "#8e2f22")
	bot(29.4, 2, 3.6, 0.9, "#a63a29")
	bot(33, 0.9, 3.6, 0.8, "#a63a29")
	bot(36.6, 1.05, 1.1, 1.05, "#fff6dc")
	bot(23.6, 2.12, 3.6, 2.12, "#fff6dc")
	K:sign("SOLARA\nCOLA", -8, 34, -0.75, 27, 14, "f", { ink = "#ffffff", glow = true })
	K:sign("TASTE THE SUN", -8, 24, -0.75, 27, 4.6, "f", { ink = "#8e2f22", glow = true })
	-- catwalk and lamps
	K:color(C.metal):box(0, 18.4, -2, 46, 0.5, 3.2, { bottom = true })
	for i = 0, 3 do
		local x = -18 + i * 12
		K:color(C.dark)
		beam(K, V(x, 18.7, -3.2), V(x, 20, -3.7), 0.4, 0.4, "fk")
		K:box(x, 19.8, -3.4, 3, 0.8, 1, { bottom = true })
	end
	K:color(C.dark):box(12.2, 1.4, 2, 0.3, 17, 0.3, { skip = "t" })
	K:box(13.8, 1.4, 2, 0.3, 17, 0.3, { skip = "t" })
	for i = 0, 6 do
		K:box(13, 3 + i * 2.3, 2, 1.4, 0.3, 0.25, { skip = "lr" })
	end
	K:layer("night"):color("#fff3cf")
	for i = 0, 3 do
		flat(K, -18 + i * 12, 20.75, -3.4, 2.6, 0.8)
	end
end)

def("ST_PowerPole", 12, 2, 40, function(K)
	K:layer("trim"):color("#80603f")
	K:cyl(0, -4, 0, 0.8, 44, 7, { r2 = 0.5 })
	K:color("#6d5033")
	K:box(0, 36, -0.6, 12, 0.8, 0.7, { bottom = true })
	K:box(0, 31.4, -0.6, 8.4, 0.7, 0.7, { bottom = true })
	K:color(C.metal)
	beam(K, V(-3.4, 36.1, -0.7), V(0, 33.6, -0.6), 0.3, 0.3, "fk")
	beam(K, V(3.4, 36.1, -0.7), V(0, 33.6, -0.6), 0.3, 0.3, "fk")
	for _, p in { { -5.4, 36.8 }, { -2.6, 36.8 }, { 2.6, 36.8 }, { 5.4, 36.8 }, { -3.7, 32.1 }, { 3.7, 32.1 } } do
		K:color("#5fa8a0"):cyl(p[1], p[2], -0.6, 0.4, 0.45, 6)
		K:color("#8fd0c6"):cyl(p[1], p[2] + 0.45, -0.6, 0.27, 0.6, 6)
	end
	K:color(C.steel):cyl(1.5, 25, 0, 1.05, 3.6, 8, { bottom = true })
	K:color(C.metal):cyl(1.5, 28.6, 0, 1.15, 0.3, 8, { bottom = true })
	K:cyl(1.5, 28.9, 0, 0.25, 0.8, 5)
	K:box(0.4, 26.4, 0, 1, 0.5, 0.8, { bottom = true })
	K:color(C.yellow):cyl(0, 6, 0, 0.8, 1, 7, { noTop = true })
end)

def("ST_Barrier", 12, 2, 3, function(K)
	K:layer("trim"):color("#d2cec3")
	exX(K, { { -1, -0.8 }, { 1, -0.8 }, { 1, 0.5 }, { 0.5, 1.2 }, { -0.5, 1.2 }, { -1, 0.5 } }, -6, 6)
	K:box(0, 1.2, 0, 12, 1.8, 1, { taper = { 1, 0.6 } })
	local q = boxq(0, 1.2, 0, 12, 1.8, 1, 1, 0.6)
	for i = 0, 5 do
		local u = 0.03 + i * 0.16
		local c = if i % 2 == 0 then C.red else C.white
		inq(K, q.f, u, u + 0.14, 0.3, 0.85, 0.12, c)
		inq(K, q.k, u, u + 0.14, 0.3, 0.85, 0.12, c)
	end
	K:color(C.dark):box(-4, -0.3, 0, 1.4, 0.7, 2.1, { bottom = true })
	K:box(4, -0.3, 0, 1.4, 0.7, 2.1, { bottom = true })
end)

def("ST_Dumpster", 9, 5, 5, function(K)
	K:layer("trim"):color("#33805a")
	K:box(0, 0.7, 0, 7.8, 3.2, 3.6, { taper = { 1.06, 1.2 }, bottom = true })
	rim(K, 0, 0, 8.7, 4.8, 3.7, 0.5, 0.6, "#29694a", true)
	local q = boxq(0, 0.7, 0, 7.8, 3.2, 3.6, 1.06, 1.2)
	for i = 0, 3 do
		inq(K, q.f, 0.12 + i * 0.22, 0.2 + i * 0.22, 0.02, 0.98, 0.16, "#29694a")
		inq(K, q.k, 0.12 + i * 0.22, 0.2 + i * 0.22, 0.02, 0.98, 0.16, "#29694a")
	end
	K:color(C.dark)
	for _, x in { -2.1, 2.1 } do
		K:at(CF(x, 4.25, 2.1) * CFrame.Angles(rad(if x > 0 then 9 else 3), 0, 0), function()
			K:box(0, 0, -2.2, 4, 0.35, 4.5, { bottom = true, taper = 0.94 })
		end)
	end
	K:color("#29694a"):box(-4.25, 2.6, 0, 0.5, 0.6, 2.6, { bottom = true })
	K:box(4.25, 2.6, 0, 0.5, 0.6, 2.6, { bottom = true })
	for _, p in { { -3, -1.2 }, { 3, -1.2 }, { -3, 1.2 }, { 3, 1.2 } } do
		K:color(C.tyre):wheel(p[1], 0.4, p[2], 0.42, 0.4, 6)
	end
	K:color("#8d6b4c"):box(-1.2, 4.6, -0.2, 1.3, 0.35, 1, { yaw = 25 })
end)

def("ST_Mailbox", 2, 2, 4, function(K)
	K:layer("trim"):color(C.dark)
	for _, p in { { -0.7, -0.7 }, { 0.7, -0.7 }, { -0.7, 0.7 }, { 0.7, 0.7 } } do
		K:box(p[1], -0.6, p[2], 0.35, 1.2, 0.35, { skip = "t" })
	end
	K:color("#f0b73a")
	exX(K, { { -0.95, 0.6 }, { 0.95, 0.6 }, { 0.95, 3 }, { 0.7, 3.6 }, { 0.25, 3.95 }, { -0.25, 3.95 }, { -0.7, 3.6 }, { -0.95, 3 } }, -0.9, 0.9)
	K:color("#d39a26"):box(0, 0.6, 0, 1.98, 0.35, 2, { bottom = true })
	K:color(C.dark):box(0, 2.95, -0.95, 1.3, 0.35, 0.25, { bottom = true })
	K:color("#d39a26"):box(0, 3.3, -0.92, 1.6, 0.2, 0.4, { bottom = true })
	K:sign("POST", 0, 2.1, -1, 1.5, 0.7, "f", { ink = "#3a2b14" })
end)

-- Parked cars: a loft body in paint, a tapered cabin, everything else in trim, dark windows in glass.
local CAR_TINTS = { "#d5453a", "#2f73bd", "#f3f1ea", "#3b4048", "#f0b73a", "#3f8f6b", "#9aa3ab", "#e5793a" }
local function car(K, o)
	K:layer("paint"):color("#ffffff")
	local rings = {}
	for i, s in o.body do
		rings[i] = sec(table.unpack(s))
	end
	K:loft(rings, nil, { open = true, caps = true })
	local cabs = o.cabs
	for _, c in cabs do
		-- { z, y, w, h, d, tx, tz, oz, sideWindows, noFront }
		K:layer("paint")
		K:box(0, c[2], c[1], c[3], c[4], c[5], { taper = { c[6], c[7] }, shift = { 0, c[8] } })
		local q = boxq(0, c[2], c[1], c[3], c[4], c[5], c[6], c[7], 0, c[8])
		K:layer("glass")
		inq(K, q.f, 0.07, 0.93, 0.12, 0.88, 0.12, C.glass)
		inq(K, q.k, 0.07, 0.93, 0.18, 0.88, 0.12, C.glass)
		local n = c[9] or 2
		for i = 1, n do
			local u0, u1 = 0.05 + (i - 1) * 0.9 / n + 0.02, 0.05 + i * 0.9 / n - 0.02
			inq(K, q.l, u0, u1, 0.12, 0.86, 0.12, C.glass)
			inq(K, q.r, 1 - u1, 1 - u0, 0.12, 0.86, 0.12, C.glass)
		end
	end
	K:layer("trim")
	local a, b = o.body[1], o.body[#o.body]
	local zf, zb = a[1], b[1]
	local y = o.lightY or 2
	pan(K, "f", 0, y - 0.15, 2.5, 0.65, zf, 0.12, C.dark)
	for _, s in { -1, 1 } do
		pan(K, "f", s * (a[6] - 0.75), y - 0.15, 1.2, 0.65, zf, 0.14, "#fff6d6")
		pan(K, "k", s * (b[6] - 0.7), y + 0.1, 1.1, 0.6, zb, 0.14, "#c5281f")
		for _, z in { o.zf, o.zr } do
			arch(K, s * (o.w / 2 - 0.1), z, o.r + 0.42, s, o.body[1][2] + 0.05)
			tyre(K, s * (o.w / 2 - 0.4), z, o.r, 0.9, s, o.hub)
		end
	end
	K:color(C.dark)
	K:box(0, a[2] - 0.25, zf + 0.15, a[4] * 2 - 0.2, 0.75, 0.8, { bottom = true })
	K:box(0, b[2] - 0.25, zb - 0.15, b[4] * 2 - 0.2, 0.75, 0.8, { bottom = true })
	pan(K, "k", 0, y - 0.25, 1.4, 0.55, zb, 0.14, C.white)
end

def("ST_ParkedCar_A", 7, 17, 5, function(K) -- saloon
	car(K, {
		w = 7, r = 1.4, zf = -5.2, zr = 5.2, lightY = 1.85,
		body = {
			{ -8.3, 0.95, 2.8, 1.8, 3, 2.5, 2.6 },
			{ -7, 0.75, 3.1, 2.05, 3.35, 2.95, 2.95 },
			{ -2.8, 0.75, 3.1, 2.15, 3.4, 3.25, 3 },
			{ 5.8, 0.75, 3.1, 2.2, 3.4, 3.3, 3 },
			{ 8.3, 0.95, 2.8, 2, 3.1, 3, 2.7 },
		},
		cabs = { { 1.3, 3.15, 5.9, 1.8, 8.6, 0.78, 0.55, 0.35 } },
	})
end, CAR_TINTS)

def("ST_ParkedCar_B", 7, 17, 5, function(K) -- small hatchback
	car(K, {
		w = 6.8, r = 1.35, zf = -4.7, zr = 4.7, lightY = 1.95, hub = "#f5f0e4",
		body = {
			{ -7.3, 0.95, 2.7, 1.9, 2.9, 2.6, 2.5 },
			{ -6.1, 0.75, 3, 2.1, 3.25, 3.05, 2.8 },
			{ -3.6, 0.75, 3, 2.2, 3.3, 3.35, 2.9 },
			{ 6.4, 0.75, 3, 2.3, 3.3, 3.45, 2.9 },
			{ 7.3, 0.95, 2.7, 2.1, 3.05, 3.2, 2.7 },
		},
		cabs = { { 1.5, 3.25, 5.75, 1.75, 10.4, 0.82, 0.66, 0.75 } },
	})
	K:layer("trim"):color(C.dark):box(0, 4.75, 5.9, 4.4, 0.25, 1, { bottom = true })
end, CAR_TINTS)

def("ST_ParkedCar_C", 7, 17, 5, function(K) -- off-roader with roof rails
	car(K, {
		w = 7.1, r = 1.6, zf = -5.1, zr = 5.1, lightY = 2.25, hub = C.steel,
		body = {
			{ -8.1, 1.2, 2.9, 2.1, 3.1, 2.95, 2.9 },
			{ -7.3, 1, 3.1, 2.3, 3.4, 3.35, 3.1 },
			{ -3, 1, 3.1, 2.3, 3.4, 3.45, 3.1 },
			{ 7.5, 1, 3.1, 2.3, 3.4, 3.45, 3.1 },
			{ 8.1, 1.2, 2.9, 2.1, 3.2, 3.3, 3 },
		},
		cabs = { { 2.2, 3.4, 6.1, 1.6, 10.6, 0.86, 0.82, 0.55, 3 } },
	})
	K:layer("trim"):color(C.dark)
	for _, s in { -1, 1 } do
		K:box(s * 2.2, 5, 2.8, 0.25, 0.3, 7, { bottom = true })
	end
	K:at(CF(0, 2.9, 8.2) * CFrame.Angles(pi / 2, 0, 0), function()
		K:color(C.tyre):cyl(0, 0, 0, 1.15, 0.5, 8)
		disc(K, 0, 0.58, 0, 0.65, 6, C.steel)
	end)
end, CAR_TINTS)

def("ST_ParkedCar_D", 7, 17, 5, function(K) -- pick-up
	car(K, {
		w = 7.1, r = 1.55, zf = -5.3, zr = 5, lightY = 2.15,
		body = {
			{ -8.4, 1.15, 2.9, 2, 3.1, 2.8, 2.8 },
			{ -7.4, 0.95, 3.1, 2.2, 3.4, 3.2, 3.05 },
			{ -3.9, 0.95, 3.1, 2.2, 3.4, 3.4, 3.05 },
			{ 8.2, 0.95, 3.1, 2.2, 3.4, 3.4, 3.05 },
			{ 8.4, 1.15, 2.9, 2.1, 3.3, 3.3, 3 },
		},
		cabs = { { -1.6, 3.3, 6, 1.7, 6, 0.8, 0.66, 0.35, 1 } },
	})
	K:layer("trim")
	K:color("#4b4744"):box(0, 3.4, 4.9, 5.2, 0.12, 6.2)
	K:layer("paint"):color("#ffffff")
	rim(K, 0, 4.9, 6.1, 6.9, 3.4, 0.55, 0.45)
	K:layer("trim"):color(C.woodL):box(-1.1, 3.5, 4.6, 2, 0.9, 2.4, { top = C.wood })
	K:color(C.orange):cyl(1.3, 3.5, 6.2, 0.65, 1, 6)
	K:color(C.dark):box(0, 4.6, 2.2, 5, 0.3, 0.4, { bottom = true })
	for _, s in { -1, 1 } do
		K:box(s * 2.35, 3.5, 2.2, 0.3, 1.2, 0.4)
	end
end, CAR_TINTS)

def("ST_ParkedTruck", 9, 22, 8, function(K)
	K:layer("paint"):color("#ffffff")
	-- cab
	K:box(0, 1.6, -7.9, 8, 2.6, 5.6, { taper = { 0.98, 0.94 }, shift = { 0, 0.1 } })
	K:box(0, 4.2, -7.5, 7.8, 2.9, 4.8, { taper = { 0.88, 0.72 }, shift = { 0, 0.5 } })
	local q = boxq(0, 4.2, -7.5, 7.8, 2.9, 4.8, 0.88, 0.72, 0, 0.5)
	K:layer("glass")
	inq(K, q.f, 0.07, 0.93, 0.08, 0.86, 0.13, C.glass)
	inq(K, q.l, 0.12, 0.8, 0.08, 0.84, 0.13, C.glass)
	inq(K, q.r, 0.2, 0.88, 0.08, 0.84, 0.13, C.glass)
	K:layer("trim")
	-- box body
	K:color(C.white):box(0, 2.1, 2.9, 8.8, 5.6, 15.6, { bottom = true })
	rim(K, 0, 2.9, 9, 15.8, 7.4, 0.6, 0.5, "#dcd6c8", true)
	for _, s in { "l", "r" } do
		pan(K, s, 2.9, 2.5, 14.4, 1.4, if s == "l" then -4.4 else 4.4, 0.15, C.teal)
		K:sign("QUICKFREIGHT", if s == "l" then -4.6 else 4.6, 5.5, 2.9, 12.5, 2.2, s, { ink = "#24395e" })
	end
	for _, x in { -2, 2 } do
		pan(K, "k", x, 2.5, 3.6, 4.7, 10.7, 0.12, "#dcd6c8")
		pan(K, "k", x * 1.95, 2.2, 0.5, 0.3, 10.7, 0.2, C.red)
	end
	pan(K, "k", 0.35, 2.5, 0.25, 4.7, 10.7, 0.3, C.metal)
	K:color(C.dark):box(0, 1.1, 0.2, 6.6, 1, 20.4, { bottom = true })
	K:box(0, 1, -10.6, 8.2, 1, 0.8, { bottom = true })
	K:box(0, 1, 10.5, 8, 0.7, 0.6, { bottom = true })
	pan(K, "f", 0, 2.4, 3.6, 1.2, -10.7, 0.12, C.dark)
	for _, s in { -1, 1 } do
		pan(K, "f", s * 2.9, 2.4, 1.3, 0.9, -10.7, 0.14, "#fff6d6")
		K:color(C.dark):box(s * 4.35, 4.6, -9.2, 0.6, 1.4, 0.3, { bottom = true })
		for _, z in { -7.4, 6.6 } do
			if z < 0 then
				arch(K, s * 4.08, z, 2, s, 1.65)
			end
			tyre(K, s * 3.8, z, 1.65, 1.1, s, C.steel)
		end
	end
end, { "#2f73bd", "#d5453a", "#f0b73a", "#3f8f6b", "#f3f1ea", "#e5793a" })

-- PARKS -------------------------------------------------------------------------------------------------------------

def("PK_Fountain", 50, 50, 20, function(K)
	local stone, stoneL = "#d8c8a6", "#eadfc6"
	K:layer("trim"):color("#c4a37d"):cyl(0, -4, 0, 25, 4.4, 12)
	tube(K, 0, 0.4, 0, 25, 23.4, 0.35, 12, stoneL)
	tube(K, 0, 0.4, 0, 18.6, 17, 0.9, 12, "#c9bfa9")
	tube(K, 0, 0.4, 0, 17, 15, 2.7, 12, stone, stoneL, C.waterL)
	disc(K, 0, 2.4, 0, 15.2, 12, C.water)
	K:color(stone):cyl(0, 0.4, 0, 4.4, 2.8, 8, { r2 = 3.4 })
	K:cyl(0, 3.2, 0, 2.3, 3.4, 8, { r2 = 1.9, noTop = true })
	K:cyl(0, 6.2, 0, 2.6, 2, 12, { r2 = 7.6, bottom = true })
	tube(K, 0, 8.2, 0, 7.8, 6.8, 0.8, 12, stoneL, nil, C.waterL)
	disc(K, 0, 8.6, 0, 6.9, 12, C.water)
	K:color(stone):cyl(0, 8.4, 0, 1.6, 4, 8, { r2 = 1.1, noTop = true })
	K:cyl(0, 12, 0, 1.3, 1.6, 8, { r2 = 3.9, bottom = true })
	tube(K, 0, 13.6, 0, 4.1, 3.4, 0.6, 8, stoneL, nil, C.waterL)
	disc(K, 0, 13.9, 0, 3.5, 8, C.water)
	K:color(stone):cyl(0, 13.6, 0, 0.8, 2.6, 6, { r2 = 0.6 })
	K:color(C.gold):blob(0, 17.4, 0, 1.5, 1.5, 1.5, 2, 0)
	K:cyl(0, 18.7, 0, 0.35, 1.3, 5, { r2 = 0.01 })
	-- falling water and jets
	for i = 1, 8 do
		local a = i / 8 * 2 * pi
		local c, s = cos(a), sin(a)
		K:color(C.waterL)
		beam(K, V(c * 3.9, 14, s * 3.9), V(c * 4.9, 8.4, s * 4.9), 0.9, 0.4, "k")
		beam(K, V(c * 7.5, 8.9, s * 7.5), V(c * 8.6, 2.2, s * 8.6), 1.3, 0.5, "k")
		local b = a + pi / 8
		K:color("#c8edf7"):cyl(cos(b) * 12, 2.3, sin(b) * 12, 0.7, 3.4, 5, { r2 = 0.05 })
	end
	for i = 0, 3 do
		K:at(CFrame.Angles(0, rad(45 + i * 90), 0), function()
			K:color(stone):box(0, 0.4, -21, 9, 1.7, 3, { top = C.soil })
			rim(K, 0, -21, 9.6, 3.6, 1.7, 0.6, 0.6, stoneL, true)
			K:color(C.leaf):blob(-2.4, 2.8, -21, 2, 1.3, 1.3, i + 2)
			K:color(C.leafL):blob(0.2, 2.9, -21, 1.8, 1.5, 1.3, i + 5)
			K:color("#f06b8f"):blob(2.6, 2.7, -21, 1.8, 1.2, 1.3, i + 9)
		end)
	end
end)

def("PK_Gazebo", 26, 26, 18, function(K)
	local w = "#f7f2e6"
	K:layer("trim"):color(C.concM):cyl(0, -4, 0, 12.6, 5.2, 8)
	K:color(C.woodL):cyl(0, 1.2, 0, 13, 0.6, 8, { bottom = true, top = C.wood })
	K:color(C.concM):box(0, -1, -12.4, 6.4, 1.6, 1.4)
	local function at(i, r, y)
		local a = (i - 0.5) / 8 * 2 * pi
		return V(cos(a) * r, y, sin(a) * r)
	end
	for i = 1, 8 do
		local p = at(i, 11.4, 1.8)
		local yaw = -((i - 0.5) / 8 * 360)
		K:color(w):box(p.X, 1.8, p.Z, 1, 10, 1, { yaw = yaw, skip = "t" })
		K:box(p.X, 1.8, p.Z, 1.5, 0.9, 1.5, { yaw = yaw })
		K:box(p.X, 10.4, p.Z, 1.6, 0.7, 1.6, { yaw = yaw, bottom = true })
		beam(K, at(i, 11.4, 11.4), at(i + 1, 11.4, 11.4), 1, 1.2, "fk")
		if i ~= 6 then -- the open side is the front
			beam(K, at(i, 11.4, 5), at(i + 1, 11.4, 5), 0.7, 0.5, "fk")
			beam(K, at(i, 11.4, 2.8), at(i + 1, 11.4, 2.8), 0.45, 0.4, "fk")
			for k = 1, 4 do
				local q = at(i, 11.4, 2.8):Lerp(at(i + 1, 11.4, 2.8), k / 5)
				K:box(q.X, 2.8, q.Z, 0.35, 2.1, 0.35, { skip = "t", yaw = yaw - 22.5 })
			end
			if i ~= 5 and i ~= 7 then
				beam(K, at(i, 9.6, 3.6), at(i + 1, 9.6, 3.6), 1.8, 0.4)
			end
		end
	end
	parasol(K, 0, 12, 0, 13.6, 3.6, "#2f8f86", "#277a73")
	K:color(w):cyl(0, 14.9, 0, 3, 1.3, 8, { noTop = true })
	parasol(K, 0, 16.4, 0, 4, 1.4, "#2f8f86", "#277a73")
	K:color(C.gold):cyl(0, 17.5, 0, 0.45, 1.5, 5, { r2 = 0.05 })
end)

def("PK_Statue", 16, 16, 26, function(K)
	local st, sl, b, bd = "#cfc0a1", "#e0d4ba", "#5da48f", "#4a8c7a"
	K:layer("trim"):color(st):box(0, -4, 0, 16, 4.8, 16)
	K:color(sl):box(0, 0.8, 0, 12, 0.9, 12)
	K:color(st):box(0, 1.7, 0, 8.4, 1.4, 8.4)
	K:color(sl):box(0, 3.1, 0, 6.8, 6.4, 6.8, { taper = 0.92, skip = "t" })
	K:color(st):box(0, 9.5, 0, 7.8, 1, 7.8, { bottom = true })
	K:box(0, 10.5, 0, 6.2, 0.6, 6.2)
	for _, s in { "f", "k", "l", "r" } do
		wbox(K, s, 0, 4.4, 4.4, 3.4, if s == "f" or s == "l" then -3.2 else 3.2, 0.35, C.gold)
	end
	K:sign("SOL DE VERANO", 0, 6.1, -3.75, 4, 2.6, "f", { ink = "#5d4433" })
	-- figure: robe, waist, shoulders, head, arms, sun
	K:color(b):cyl(0, 11.1, 0, 2.7, 5.4, 7, { r2 = 1.25, noTop = true })
	K:color(bd):cyl(0, 16.3, 0, 1.4, 0.5, 7, { bottom = true })
	K:color(b):box(0, 16.7, 0, 2, 2.6, 1.5, { taper = { 1.5, 1.05 } })
	K:cyl(0, 19.2, 0, 0.5, 0.8, 6, { noTop = true })
	K:blob(0, 20.5, 0, 0.95, 1.15, 1, 3, 0.03)
	K:color(bd):blob(0, 20.8, 0.55, 1.05, 1, 0.8, 8, 0.05)
	K:box(0, 11.3, 1.7, 3.2, 7.6, 0.8, { taper = { 0.8, 0.5 }, shift = { 0, -0.7 } })
	K:color(b)
	beam(K, V(1.3, 18.9, 0), V(2.4, 20.4, -0.5), 0.75, 0.75)
	beam(K, V(2.4, 20.2, -0.5), V(2, 22.4, -0.7), 0.65, 0.65)
	beam(K, V(-1.4, 18.9, 0), V(-2.3, 17.2, -0.3), 0.75, 0.75)
	beam(K, V(-2.3, 17.3, -0.3), V(-1, 16.2, -1.4), 0.65, 0.65)
	K:color(bd):box(-0.7, 15.4, -1.6, 1.5, 2, 0.5, { bottom = true, yaw = 10 })
	K:color(C.gold)
	local ring = {}
	for i = 1, 8 do
		local a = i / 8 * 2 * pi
		ring[i] = { 1.8 + cos(a) * 1.25, 23.9 + sin(a) * 1.25 }
		local c, s = cos(a + pi / 8), sin(a + pi / 8)
		exZ(K, { { 1.8 + c * 2.1, 23.9 + s * 2.1 }, { 1.8 + c * 1.1 - s * 0.35, 23.9 + s * 1.1 + c * 0.35 }, { 1.8 + c * 1.1 + s * 0.35, 23.9 + s * 1.1 - c * 0.35 } }, -0.95, -0.45)
	end
	exZ(K, ring, -1.1, -0.3)
end)

def("PK_Pond", 120, 100, 8, function(K)
	local pts = { { -58, 0 }, { -55, -20 }, { -45, -36 }, { -30, -46 }, { -16, -40 }, { -4, -24 }, { 6, -19 }, { 18, -27 }, { 32, -37 }, { 46, -31 }, { 55, -14 }, { 58, 4 }, { 51, 22 }, { 36, 35 }, { 20, 33 }, { 8, 21 }, { -4, 20 }, { -14, 31 }, { -28, 46 }, { -44, 39 }, { -55, 20 } }
	local n = #pts
	local function p(i, k, y)
		local q = pts[(i - 1) % n + 1]
		local m = V(q[1], 0, q[2])
		return m - m.Unit * k + V(0, y, 0)
	end
	K:layer("trim")
	for i = 1, n do
		-- points run clockwise seen from below, so i -> i+1 is outward-facing
		local c = if i % 3 == 0 then "#b9b09c" elseif i % 3 == 1 then "#cbc2ae" else "#c2b8a4"
		K:quad(p(i + 1, 0, -4), p(i, 0, -4), p(i, 0.6, 0.9), p(i + 1, 0.6, 0.9), c)
		K:quad(p(i + 1, 0.6, 0.9), p(i, 0.6, 0.9), p(i, 3.2, 0.8), p(i + 1, 3.2, 0.8), sh(c, 0.12))
		K:quad(p(i + 1, 3.2, 0.8), p(i, 3.2, 0.8), p(i, 3.6, 0.35), p(i + 1, 3.6, 0.35), sh(c, -0.12))
		K:quad(p(i + 1, 3.6, 0.35), p(i, 3.6, 0.35), p(i, 7.5, 0.35), p(i + 1, 7.5, 0.35), C.waterL)
		K:tri(p(i + 1, 7.5, 0.35), p(i, 7.5, 0.35), V(0, 0.35, 0), C.water)
	end
	for i, b in { { -52, -30, 3.4 }, { -40, -42, 2.6 }, { 53, -24, 3 }, { 44, 31, 3.6 }, { 50, 26, 2.2 }, { -48, 34, 3 }, { 25, 35, 2.4 }, { -20, -44, 2.8 } } do
		K:color(if i % 2 == 0 then "#a59c8b" else "#968d7e"):blob(b[1], 1, b[2], b[3], b[3] * 0.75, b[3] * 0.9, i, 0.2)
	end
	for i, b in { { -36, -44, 3 }, { -52, 28, 3.4 }, { 56, -8, 3 }, { 30, 36, 3.2 }, { 12, -25, 2.6 }, { -10, 28, 2.8 } } do
		K:color(if i % 2 == 0 then C.leaf else C.leafL):blob(b[1], 1.6, b[2], b[3], b[3] * 0.85, b[3], i + 30, 0.15)
	end
	local rng = Random.new(5)
	for _, g in { { -47, -22 }, { 45, -22 }, { 40, 25 }, { -36, 33 }, { -50, 8 } } do
		for k = 1, 7 do
			local x, z, h = g[1] + rng:NextNumber(-3.5, 3.5), g[2] + rng:NextNumber(-3, 3), rng:NextNumber(3.5, 6.5)
			K:color(if k % 2 == 0 then "#5f9f45" else "#79b653"):cyl(x, 0.2, z, 0.42, h, 3, { r2 = 0.02, turn = k * 40 })
			if k % 3 == 0 then
				K:color("#7c5232"):cyl(x + 0.5, h * 0.7, z, 0.32, 1.6, 5, { bottom = true })
				K:color("#5f9f45"):cyl(x + 0.5, 0.2, z, 0.1, h * 0.7, 3, { noTop = true })
			end
		end
	end
	for i, l in { { -30, -16 }, { -25, -20 }, { -34, -10 }, { 28, 14 }, { 34, 10 }, { 24, -14 }, { -24, 20 } } do
		disc(K, l[1], 0.6, l[2], 1.9 + i % 3 * 0.4, 7, if i % 2 == 0 then "#58a14b" else "#6cb552", nil, i * 30)
		if i % 3 == 1 then
			K:color("#f29bc0"):cyl(l[1], 0.65, l[2], 0.4, 0.8, 6, { r2 = 0.8, top = "#fbe08a" })
		end
	end
	-- bridge along Z over the waist
	local function by(z)
		return 0.6 + 4.6 * cos(z / 27 * pi / 2)
	end
	for i = 0, 5 do
		local z0, z1 = -27 + i * 9, -18 + i * 9
		local a, b = V(1.5, by(z0), z0), V(1.5, by(z1), z1)
		K:color(if i % 2 == 0 then C.woodL else "#c79560")
		beam(K, a, b, 8, 0.9)
		for _, s in { -1, 1 } do
			K:color("#c8473b")
			beam(K, a + V(s * 3.7, 3.4, 0), b + V(s * 3.7, 3.4, 0), 0.6, 0.6)
			beam(K, a + V(s * 3.7, 1.9, 0), b + V(s * 3.7, 1.9, 0), 0.4, 0.4, "fk")
		end
	end
	for i = 0, 6 do
		local z = -27 + i * 9
		for _, s in { -1, 1 } do
			K:color("#b03c32"):box(1.5 + s * 3.7, by(z) - (if i == 0 or i == 6 then 2 else 0.4), z, 0.8, if i == 0 or i == 6 then 6.4 else 4.4, 0.8)
		end
	end
end)

-- INDUSTRY ----------------------------------------------------------------------------------------------------------

-- Loading dock bay on a wall: raised roller door, bumper, side lamps.
local function dock(K, side, u, wall, col, w)
	w = w or 10
	roller(K, side, u, 4.4, w, 10.5, wall, col, "#4a4642")
	wbox(K, side, u, 15.6, w + 4, 0.8, wall, 3.4, sh(col, -0.2))
	wbox(K, side, u - w * 0.36, 2.6, 1, 1.6, wall, 0.8, C.tyre)
	wbox(K, side, u + w * 0.36, 2.6, 1, 1.6, wall, 0.8, C.tyre)
end
-- Parking or bay lines on the ground, running along Z.
local function lines(K, x0, x1, n, z, len, col)
	for i = 0, n do
		flat(K, x0 + (x1 - x0) * i / n, 0.6, z, 0.7, len, col or C.white)
	end
end
-- Slanted roof tooth from x0 (low) to x1 (high) with a glazed face looking to +X.
local function saw(K, x0, x1, z0, z1, y, h, roof, n)
	K:layer("paint"):color("#ffffff")
	K:tri(V(x1, y, z0), V(x0, y, z0), V(x1, y + h, z0))
	K:tri(V(x0, y, z1), V(x1, y, z1), V(x1, y + h, z1))
	K:quad(V(x1, y, z1), V(x1, y, z0), V(x1, y + h, z0), V(x1, y + h, z1))
	K:layer("trim"):color(roof)
	exZ(K, { { x0, y }, { x1 + 1, y + h }, { x1 + 1, y + h + 1.1 }, { x0, y + 1.3 } }, z0 - 1.2, z1 + 1.2)
	local w = (z1 - z0) / (n or 4)
	for i = 1, n or 4 do
		win(K, "r", z0 + w * (i - 0.5), y + 2.4, w - 3, h - 3.6, x1, { f = 0.6, t = 0.3, frame = C.dark, cols = 3 })
	end
end
-- Barrel vault along Z between z0 and z1 on a base of width w at height y.
local function barrel(K, x, z0, z1, w, y, h, n, col, t)
	t = t or 1.4
	local function p(i, k, z)
		local a = i / n * pi
		return V(x + cos(a) * (w / 2 + k), y + sin(a) * (h + k), z)
	end
	for i = 0, n - 1 do
		local c = if i % 2 == 0 then col3(col) else sh(col, -0.07)
		K:quad(p(i, t, z1), p(i, t, z0), p(i + 1, t, z0), p(i + 1, t, z1), c)
		K:quad(p(i, 0, z0), p(i, 0, z1), p(i + 1, 0, z1), p(i + 1, 0, z0), sh(col, -0.3))
		K:quad(p(i, t, z0), p(i, 0, z0), p(i + 1, 0, z0), p(i + 1, t, z0), sh(col, 0.25))
		K:quad(p(i, 0, z1), p(i, t, z1), p(i + 1, t, z1), p(i + 1, 0, z1), sh(col, 0.25))
	end
	for _, z in { z0, z1 } do
		K:quad(p(0, 0, z), p(0, t, z), p(0, t, z), p(0, 0, z), col)
	end
end
-- Half-round end wall for a barrel at depth z, facing side s (-1 front, 1 back).
local function barrelEnd(K, x, z, w, y, h, n, s)
	local pts = {}
	for i = 0, n do
		local a = i / n * pi
		table.insert(pts, V(x + s * cos(a) * w / 2, y + sin(a) * h, z))
	end
	K:poly(pts)
end
-- Chimney with warning rings; top opening is dark.
local function stack(K, x, y, z, r, h, col, band, n)
	n = n or 10
	K:color(col):cyl(x, y, z, r, h * 0.78, n, { r2 = r * 0.72, noTop = true })
	local y1 = y + h * 0.78
	for i = 0, 3 do
		K:color(if i % 2 == 0 then band else C.white):cyl(x, y1 + h * 0.055 * i, z, r * (0.72 - i * 0.02), h * 0.055, n, { r2 = r * (0.7 - i * 0.02), noTop = true })
	end
	K:color(C.dark):cyl(x, y + h, z, r * 0.72, h * 0.018, n, { bottom = true })
	disc(K, x, y + h * 1.018 + 0.15, z, r * 0.52, n, "#1d1b1a")
end
-- Upright storage tank or silo with a cone lid and bands.
local function silo(K, x, y, z, r, h, col, cap, n)
	n = n or 10
	K:color(col):cyl(x, y, z, r, h, n, { noTop = true })
	K:color(sh(col, -0.15))
	K:cyl(x, y + h * 0.33, z, r + 0.3, 0.7, n, { bottom = true })
	K:cyl(x, y + h * 0.68, z, r + 0.3, 0.7, n, { bottom = true })
	K:color(cap or C.steel):cyl(x, y + h, z, r + 0.4, 0.8, n, { bottom = true })
	K:cyl(x, y + h + 0.8, z, r + 0.4, r * 0.35, n, { r2 = r * 0.25 })
	K:color(C.dark):cyl(x, y + h + 0.8 + r * 0.35, z, r * 0.25, 1.2, 6)
end
-- Articulated lorry, front to -Z, centred. o { cab, box, layer = cab layer, text }
local function lorry(K, x, y, z, yaw, o)
	K:at(CF(x, y, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		K:layer(o.layer or "trim"):color(o.cab or "#ffffff")
		K:box(0, 2, -13.4, 8.2, 4, 7, { taper = { 0.97, 0.95 }, shift = { 0, 0.1 } })
		K:box(0, 6, -13.1, 7.95, 4.2, 6.4, { taper = { 0.9, 0.82 }, shift = { 0, 0.5 } })
		K:box(0, 10.2, -11.6, 7, 2.3, 3.2, { taper = { 0.9, 0.4 }, shift = { 0, 0.9 } })
		local q = boxq(0, 6, -13.1, 7.95, 4.2, 6.4, 0.9, 0.82, 0, 0.5)
		K:layer(if o.glass then "glass" else "trim")
		inq(K, q.f, 0.06, 0.94, 0.14, 0.82, 0.14, C.glass)
		inq(K, q.l, 0.1, 0.55, 0.14, 0.8, 0.14, C.glass)
		inq(K, q.r, 0.45, 0.9, 0.14, 0.8, 0.14, C.glass)
		K:layer("trim")
		pan(K, "f", 0, 2.9, 4, 2.4, -16.9, 0.16, C.dark)
		K:color(C.steel):box(0, 1.2, -16.7, 8.4, 1.3, 0.9, { bottom = true })
		for _, s in { -1, 1 } do
			pan(K, "f", s * 3, 3, 1.4, 1, -16.9, 0.18, "#fff6d6")
			K:color(C.steel):cyl(s * 3.4, 2.4, -9.2, 0.35, 9, 6)
		end
		K:color(C.dark):box(0, 2.2, 1, 3.4, 1, 28, { bottom = true })
		if o.box then
			if o.container then
				box40(K, 0, 3.4, 4.3, o.box, 90, 25)
			else
				K:color(o.box):box(0, 3.2, 4.3, 8.6, 9.5, 25, { bottom = true })
				rim(K, 0, 4.3, 8.8, 25.2, 12.2, 0.6, 0.5, sh(o.box, -0.12), true)
				if o.stripe then
					pan(K, "l", 4.3, 4, 24, 2, -4.3, 0.18, o.stripe)
					pan(K, "r", 4.3, 4, 24, 2, 4.3, 0.18, o.stripe)
				end
				pan(K, "k", 2, 3.6, 3.7, 8.2, 16.8, 0.16, sh(o.box, -0.12))
				pan(K, "k", -2, 3.6, 3.7, 8.2, 16.8, 0.16, sh(o.box, -0.12))
			end
		end
		for _, s in { -1, 1 } do
			for _, az in { -13.2, -5.4, 11.2, 14.6 } do
				tyre(K, s * 3.6, az, 1.7, 1.2, s, C.steel)
			end
		end
		K:color(C.dark):box(0, 1, 16.4, 8, 0.7, 0.5, { bottom = true })
	end)
end
-- Ribbed boundary wall panels.
local function sheetFence(K, a, b, h, c1, c2)
	local len = (b - a).Magnitude
	local n = math.max(1, math.floor(len / 10 + 0.5))
	for i = 0, n - 1 do
		K:color(if i % 2 == 0 then c1 else c2)
		local p, q = a:Lerp(b, i / n), a:Lerp(b, (i + 1) / n)
		beam(K, p + V(0, h / 2 - 1, 0), q + V(0, h / 2 - 1, 0), if i % 2 == 0 then 0.8 else 0.5, h + 2 + i % 3 * 0.3, if i % 2 == 0 then nil else "fk")
	end
end

local WALLS = { "#d9c9a8", "#b9c3c4", "#c8785a", "#8fa7b5", "#e3d9c3", "#a7b59a", "#d2a25c" }

def("IN_Warehouse_A", 150, 100, 38, function(K) -- brick works with a sawtooth roof
	slab(K, 150, 100, C.asph)
	flat(K, 0, 0.55, -38, 146, 20, "#5b5855")
	lines(K, -58, 26, 7, -38, 18, C.yellow)
	local z0, z1 = -24, 47
	local zc, d = (z0 + z1) / 2, z1 - z0
	K:layer("paint"):color("#ffffff"):box(-5, 0.4, zc, 125, 23.6, d, { skip = "t" })
	for i = 0, 4 do
		saw(K, -67.5 + i * 25, -42.5 + i * 25, z0, z1, 24, 11, "#7a4a3d", 4)
	end
	K:color("#8a817a"):box(-5, 0, zc, 126.4, 3.2, d + 1.4, { skip = "t" })
	rim(K, -5, zc, 126.4, d + 1.4, 2.9, 0.5, 0.7, "#a29a8b")
	rim(K, -5, zc, 126.6, d + 1.6, 22.8, 1.4, 0.8, C.cream, true)
	for i = 0, 5 do
		local x = -67.2 + i * 24.9
		K:layer("paint"):color("#ece6e2")
		K:box(x, 3.2, z0 - 0.7, 2.4, 19.6, 1.6)
		K:box(x, 3.2, z1 + 0.7, 2.4, 19.6, 1.6)
	end
	for i = 0, 3 do
		dock(K, "f", -55 + i * 25, z0, C.teal, 11)
	end
	K:color("#a29a8b"):box(-17.5, -4, z0 - 3, 90, 8, 5)
	for i = 0, 3 do
		K:color("#a29a8b"):box(30.4 + i * 1.8, -4, z0 - 3, 1.8, 7.2 - i * 1.6, 5)
	end
	for i = 0, 4 do
		win(K, "k", -55 + i * 25, 8, 14, 11, z1, { frame = C.cream, sill = C.concM, cols = 4, rows = 2 })
	end
	for i = 0, 2 do
		win(K, "l", zc - 22 + i * 22, 8, 13, 11, -67.5, { frame = C.cream, sill = C.concM, cols = 4, rows = 2 })
	end
	-- office wing on the right
	K:layer("trim"):color("#8a817a"):box(64, 0, -6, 17.4, 2, 40.8)
	K:color(C.cream):box(64, 2, -6, 16.6, 24, 40, { skip = "t" })
	flat(K, 64, 25, -6, 16, 39.4, C.concD)
	rim(K, 64, -6, 17.6, 41, 25, 2, 1, "#7a4a3d", true)
	for _, y in { 5, 15.5 } do
		for i = 0, 2 do
			if not (y == 5 and i == 0) then
				win(K, "r", -19 + i * 13, y, 8.6, 6.6, 72.3, { frame = "#7a4a3d", cols = 2 })
			end
		end
		win(K, "k", 65, y, 8, 6.6, 14, { frame = "#7a4a3d", cols = 2 })
	end
	win(K, "f", 64, 15.5, 11, 6.6, -26, { frame = "#7a4a3d", cols = 3 })
	door(K, "f", 64, 2, -26, C.teal, "#7a4a3d", 6, 8.6)
	wbox(K, "f", 64, 11.4, 11, 0.9, -26, 4, "#7a4a3d")
	K:color(C.concM):box(64, -1, -28.4, 9, 2.2, 3.6)
	door(K, "r", -19, 2, 72.3, C.teal, "#7a4a3d")
	ac(K, 64, 25, -14, 1.1)
	ac(K, 64, 25, 2, 1.1, 90)
	K:sign("DOCKSIDE WORKS", -17.5, 19.9, -26, 46, 5, "f", { ink = "#f5f0e4", board = "#7a4a3d" })
	for i = 0, 4 do
		K:color(C.yellow):cyl(-67.5 + i * 25, 0.4, z0 - 7, 0.6, 3.6, 6)
	end
	K:color(C.wood):box(52, 0.5, -36, 5, 3, 5, { yaw = 8 })
	K:color(C.woodL):box(46.5, 0.5, -38, 4.4, 2.4, 4.4, { yaw = -12 })
	K:color(C.woodL):box(51.6, 3.5, -36, 4, 2.4, 4, { yaw = 20 })
end, { "#b5664d", "#c78a5e", "#a9564a", "#c9b08a", "#8f9aa0" })

def("IN_Warehouse_B", 150, 100, 42, function(K) -- big barrel vault
	slab(K, 150, 100, C.asph)
	lines(K, -30, 30, 4, -40, 18, C.white)
	local z0, z1, y = -28, 47, 14
	local zc, d = (z0 + z1) / 2, z1 - z0
	K:layer("paint"):color("#ffffff"):box(0, 0.4, zc, 112, y - 0.4, d, { skip = "t" })
	barrelEnd(K, 0, z0, 112, y, 26, 10, -1)
	barrelEnd(K, 0, z1, 112, y, 26, 10, 1)
	K:layer("trim")
	barrel(K, 0, z0 - 2, z1 + 2, 112, y, 26, 10, "#8d989c", 1.4)
	for i = 0, 4 do -- roof ribs
		barrel(K, 0, z0 + 5 + i * 15.8, z0 + 6.6 + i * 15.8, 114.8, y, 27.4, 10, "#a9b2b4", 0.7)
	end
	K:color("#4c5a60"):box(0, 0, zc, 113.6, 3, d + 1.6, { skip = "t" })
	rim(K, 0, zc, 113.6, d + 1.6, 3, 0.5, 0.8, "#5e6c72")
	-- front: fan window, big doors, band
	wbox(K, "f", 0, 17.4, 104, 1.4, z0, 0.8, C.orange)
	local pts, ptf = {}, {}
	for i = 0, 6 do
		local a = i / 6 * pi
		table.insert(pts, V(-cos(a) * 24, 20.6 + sin(a) * 14, z0 - 0.9))
		table.insert(ptf, { -cos(a) * 25.4, 19.8 + sin(a) * 16 })
	end
	K:color(C.white)
	exZ(K, ptf, z0 - 0.6, z0)
	K:layer("lit"):poly(pts, "#ffe2a0")
	K:layer("trim")
	for i = 1, 5 do
		local a = i / 6 * pi
		K:color(C.white)
		beam(K, V(-cos(a) * 6, 20.6 + sin(a) * 3.6, z0 - 1.1), V(-cos(a) * 23.6, 20.6 + sin(a) * 13.8, z0 - 1.1), 0.8, 0.5, "fk")
	end
	for _, x in { -20, 0, 20 } do
		roller(K, "f", x, 0.5, 14, 13.4, z0, if x == 0 then C.orange else "#dfe3e2", "#4c5a60")
	end
	door(K, "f", 34, 0.5, z0, C.orange, "#4c5a60")
	win(K, "f", 45, 5, 9, 6, z0, { frame = "#4c5a60", cols = 2 })
	win(K, "f", -40, 5, 14, 6, z0, { frame = "#4c5a60", cols = 3 })
	for _, s in { "l", "r" } do
		for i = 0, 4 do
			win(K, s, z0 + 9 + i * 14.2, 6, 9.6, 5, if s == "l" then -56 else 56, { frame = "#4c5a60", cols = 3 })
		end
	end
	roller(K, "k", -24, 0.5, 16, 13, z1, C.orange, "#4c5a60")
	door(K, "k", 4, 0.5, z1, C.orange, "#4c5a60")
	for i = 0, 2 do
		win(K, "k", 20 + i * 12, 6, 8, 5, z1, { frame = "#4c5a60", cols = 2 })
	end
	win(K, "k", 0, 21, 44, 7, z1, { frame = C.white, cols = 6 })
	wbox(K, "k", 0, 17.4, 104, 1.4, z1, 0.8, C.orange)
	-- vents on the ridge
	for i = 0, 2 do
		vent(K, 0, 40.4, z0 + 14 + i * 23, 1.9, 2.4)
	end
	K:sign("TIDELINE STORAGE", 0, 16.4, z0 - 1.2, 40, 4, "f", { ink = "#ffffff", board = "#33506a" })
	-- side lean-to with racks, containers on the other side
	K:color("#a9b2b4")
	K:at(CF(-64, 13, 12) * CFrame.Angles(0, 0, rad(12)), function()
		K:box(0, 0, 0, 16, 0.8, 50, { bottom = true })
	end)
	for i = 0, 3 do
		K:color("#4c5a60"):box(-71, 0.4, -11 + i * 15.4, 1, 11, 1, { skip = "t" })
	end
	for i, c in { C.wood, C.blue, C.woodL, C.red, C.wood } do
		K:color(c):box(-63 + (i % 2) * 3, 0.4, -8 + i * 8, 6, 3 + i % 3 * 1.6, 5.4)
	end
	box40(K, 65.5, 0.4, 24, BOXES[1], 90)
	box40(K, 65.5, 9.2, 22, BOXES[2], 90)
	box40(K, 65.5, 0.4, -14, BOXES[3], 90)
end, { "#d9c9a8", "#b8c4c4", "#8fb0bd", "#e4dccb", "#c98a63", "#a8bb9f" })

def("IN_Warehouse_C", 150, 100, 36, function(K) -- modern flat box with a glazed office corner
	slab(K, 150, 100, C.asph)
	local z0, z1 = -22, 47
	local zc, d = (z0 + z1) / 2, z1 - z0
	lines(K, -66, 30, 8, -37, 18, C.white)
	K:layer("paint"):color("#ffffff"):box(-6, 0.4, zc, 126, 29.6, d, { skip = "t" })
	K:layer("trim")
	rim(K, -6, zc, 127, d + 1, 29, 3.4, 1.4, "#2c5f8a", true)
	flat(K, -6, 30, zc, 125, d - 1, "#8b857a")
	K:color("#6d675f"):box(-6, 0, zc, 127, 2.6, d + 1, { skip = "t" })
	rim(K, -6, zc, 127, d + 1, 2.6, 0.4, 0.6, "#7d776d")
	wbox(K, "f", -18, 20.6, 100, 1.6, z0, 0.6, "#2c5f8a")
	wbox(K, "l", zc, 20.6, d, 1.6, -69, 0.6, "#2c5f8a")
	wbox(K, "k", -6, 20.6, 126, 1.6, z1, 0.6, "#2c5f8a")
	for i = 0, 5 do
		dock(K, "f", -60 + i * 16, z0, "#e8e2d4", 10)
		K:sign(tostring(i + 1), -60 + i * 16, 18.4, z0 - 0.35, 4, 2.6, "f", { ink = "#2c5f8a" })
	end
	K:color("#a29a8b"):box(-20, -4, z0 - 2.4, 98, 8, 4)
	for i = 1, 6 do -- wall joints
		pan(K, "k", -69 + i * 18, 3, 0.6, 17.6, z1, 0.25, "#8b857a")
	end
	for i = 0, 5 do
		win(K, "k", -60 + i * 18, 23, 12, 4, z1, { frame = C.dark, f = 0.5, cols = 3 })
	end
	for i = 0, 3 do
		win(K, "l", z0 + 9 + i * 17, 23, 11, 4, -69, { frame = C.dark, f = 0.5, cols = 3 })
	end
	roller(K, "l", 30, 0.5, 14, 14, -69, "#2c5f8a")
	door(K, "k", 44, 0.5, z1, "#2c5f8a")
	-- office corner, two storeys of glass
	local ox, oz, ow, od = 56, -16, 34, 40
	K:color("#2c5f8a"):box(ox, 0, oz, ow, 3, od)
	K:color(C.dark):box(ox, 3, oz, ow - 2, 28, od - 2, { skip = "t" })
	K:color(C.white):box(ox, 15.4, oz, ow, 2.4, od, { bottom = true })
	K:box(ox, 29.6, oz, ow + 2, 1.6, od + 2, { bottom = true })
	K:color("#2c5f8a"):box(ox, 31.2, oz, ow, 3.6, od, { top = "#8b857a" })
	for _, y in { 4, 18.8 } do
		for i = 0, 3 do
			if not (y == 4 and i == 1) then
				win(K, "f", ox - 12 + i * 8, y, 7, 10, -35, { f = 0, t = 0.2 })
			end
		end
		for i = 0, 4 do
			win(K, "r", oz - 15.2 + i * 7.6, y, 6.6, 10, 72, { f = 0, t = 0.2 })
		end
	end
	for _, y in { 4, 18.8 } do
		win(K, "k", ox + 5, y, 16, 10, 3, { f = 0, t = 0.2 })
		win(K, "l", -29, y, 11, 10, 40, { f = 0, t = 0.2 })
	end
	door(K, "f", ox - 4, 3, -35, C.orange, C.white, 6, 9)
	wbox(K, "f", ox - 4, 13, 12, 1, -36, 5, C.orange)
	K:color(C.concM):box(ox - 4, -1, -38, 11, 2.7, 4)
	K:color(C.concM):box(ox - 4, -1, -40.6, 11, 1.9, 1.4)
	K:sign("MERIDIAN\nLOGISTICS", ox, 33, -36.4, 24, 3.4, "f", { ink = "#ffffff" })
	K:sign("MERIDIAN LOGISTICS", 73.4, 33, oz, 30, 3.2, "r", { ink = "#ffffff" })
	-- roof: skylights and plant
	for i = 0, 5 do
		for k = 0, 1 do
			local x, z = -58 + i * 16, 4 + k * 24
			K:layer("trim"):color(C.white):box(x, 30, z, 7, 1.6, 14)
			K:layer("lit"):color("#fff0cf"):box(x, 31.6, z, 6, 1.4, 13, { taper = { 0.3, 0.9 } })
		end
	end
	K:layer("trim")
	ac(K, 44, 30, 16, 1.6)
	ac(K, 44, 30, 30, 1.6)
	vent(K, 34, 30, 38, 1.4, 3)
	vent(K, -62, 30, -14, 1.4, 3)
	lorry(K, -34, 0.4, -41, 90, { cab = "#d5453a", box = "#e9e4d6", stripe = "#d5453a" })
end, { "#e4dccb", "#cfd4d2", "#b9c9d3", "#d8c39a", "#c4ceb8", "#e0b99c" })

def("IN_Warehouse_D", 150, 100, 40, function(K) -- twin gabled sheds with a covered loading deck
	slab(K, 150, 100, "#6a645c")
	local z0, z1 = -20, 47
	local zc, d = (z0 + z1) / 2, z1 - z0
	for i, x in { -36, 36 } do
		local wy = if i == 1 then 24 else 20
		K:layer("paint"):color(if i == 1 then "#ffffff" else "#e6dfd8")
		K:box(x, 0.4, zc, 68, wy - 0.4, d, { skip = "t" })
		local rh = 14
		K:tri(V(x + 34, wy, z0), V(x - 34, wy, z0), V(x, wy + rh, z0))
		K:tri(V(x - 34, wy, z1), V(x + 34, wy, z1), V(x, wy + rh, z1))
		K:layer("trim"):color(if i == 1 then "#5f6e73" else "#6e5148")
		local roof = if i == 1 then "#66777d" else "#7c5a4f"
		K:color(roof):gable(x, wy - 0.8, zc, d + 5, rh + 1, 73, { yaw = 90, thick = 1.5, soffit = sh(roof, -0.2) })
		K:color(sh(roof, 0.15)):box(x, wy + rh + 0.6, zc, 6, 2.6, d - 14, { taper = { 0.4, 1 } })
		K:color(C.concD):box(x, 0, zc, 69.4, 2.8, d + 1.4, { skip = "t" })
		rim(K, x, zc, 69.4, d + 1.4, 2.8, 0.4, 0.7, C.concM)
		-- battens
		for k = 0, 6 do
			if k ~= 3 then
				local bx = -30 + k * 10
				K:layer("paint"):color("#cfc8c0"):box(x + bx, wy - 1.6, z0 - 0.3, 1.1, (34 - abs(bx)) / 34 * rh + 0.6, 0.6, { skip = "k" })
			end
		end
		K:layer("trim")
		wbox(K, "f", x, wy - 2, 68, 1.2, z0, 0.6, C.cream)
		wbox(K, "k", x, wy - 2, 68, 1.2, z1, 0.6, C.cream)
		win(K, "f", x, wy + 2.4, 9, 6, z0, { frame = C.cream, cols = 3, t = 0.8 })
		win(K, "k", x, wy + 2.4, 9, 6, z1, { frame = C.cream, cols = 3 })
		for k = 0, 2 do
			roller(K, "f", x - 21 + k * 21, 4.4, 12, 10.6, z0, if i == 1 then "#c4553f" else "#4d7f8a")
		end
		for k = 0, 3 do
			win(K, "k", x - 24 + k * 16, 7, 9, 7, z1, { frame = C.cream, sill = C.concM, cols = 3 })
		end
	end
	for k = 0, 3 do
		win(K, "l", z0 + 10 + k * 15.6, 8, 9, 8, -70, { frame = C.cream, sill = C.concM, cols = 3 })
		win(K, "r", z0 + 10 + k * 15.6, 7, 9, 7, 70, { frame = C.cream, sill = C.concM, cols = 3 })
	end
	-- valley between the sheds, loading deck and its roof on posts
	K:color("#5a5650"):box(0, 0.4, zc, 5, 17, d - 3)
	K:color(C.concM):box(0, -4, z0 - 5, 140, 8, 10)
	K:color(C.yellow):box(0, 3.2, z0 - 10.1, 140, 0.9, 0.4)
	K:color("#5f6e73")
	K:at(CF(0, 17.2, z0 - 6) * CFrame.Angles(rad(-9), 0, 0), function()
		K:box(0, 0, 0, 143, 1, 13.6, { bottom = true })
	end)
	for i = 0, 7 do
		local x = -68 + i * 136 / 7
		K:color(C.cream):box(x, 4, z0 - 9, 1.2, 12, 1.2, { skip = "t" })
		beam(K, V(x, 12.4, z0 - 8.8), V(x, 16.4, z0 - 4), 0.8, 0.8, "fk")
	end
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			K:color(C.concM):box(s * (70.8 + i * 1.6), -4, z0 - 5, 1.6, 7 - i * 1.5, 7)
		end
	end
	for i, p in { { -52, 0, C.wood }, { -46, 0, C.woodL }, { 15, 0, C.blue }, { 22, 0, C.wood }, { 56, 0, C.woodL } } do
		K:color(p[3]):box(p[1], 4, z0 - 6.4, 4.4, 3.4, 4.4, { yaw = i * 9 })
	end
	K:sign("COPPER CREEK FREIGHT", 0, 18.6, z0 - 12.4, 56, 4.6, "f", { ink = "#f1e4c6", board = "#46352f" })
	for i = 0, 4 do
		flat(K, -56 + i * 28, 0.6, -40, 0.8, 16, C.white)
	end
	lorry(K, 42, 0.4, -40 + 1, 90, { cab = "#2f73bd", box = BOXES[4], container = true })
end, { "#c98a63", "#d9c9a8", "#a65b4a", "#8fa7b5", "#a7b59a", "#d2b06c" })

def("IN_Truck", 9, 34, 13, function(K)
	lorry(K, 0, 0, 0, 0, { layer = "paint", cab = "#ffffff", box = "#f5f0e4", stripe = "#2e9f98", glass = true })
	K:sign("COSTA FRESH", -4.5, 9, 4.3, 21, 4, "l", { ink = "#24395e" })
	K:sign("COSTA FRESH", 4.5, 9, 4.3, 21, 4, "r", { ink = "#24395e" })
end, CAR_TINTS)

local function rail(K, pts, h, col, step)
	for i = 1, #pts - 1 do
		fence(K, pts[i], pts[i + 1], h or 3.4, step or 9, col or C.yellow, 2, 0.4)
	end
end
-- Perimeter fence: posts, rails and thin mesh-like bars; gate = { x, width } leaves a gap in the front.
local function yardFence(K, w, d, h, col, gate, step)
	local x, z = w / 2, d / 2
	local function run(a, b)
		fence(K, a, b, h, step or 12, col, 3, 0.6)
	end
	run(V(-x, 0.4, z), V(x, 0.4, z))
	run(V(-x, 0.4, -z), V(-x, 0.4, z))
	run(V(x, 0.4, -z), V(x, 0.4, z))
	if gate then
		run(V(-x, 0.4, -z), V(gate[1] - gate[2] / 2, 0.4, -z))
		run(V(gate[1] + gate[2] / 2, 0.4, -z), V(x, 0.4, -z))
	else
		run(V(-x, 0.4, -z), V(x, 0.4, -z))
	end
end

def("IN_Factory", 220, 150, 90, function(K)
	slab(K, 220, 150, C.asph)
	flat(K, 0, 0.55, -64, 214, 18, "#635c53")
	-- sawtooth hall
	local z0, z1 = -8, 68
	K:layer("paint"):color("#ffffff"):box(-35, 0.4, 30, 140, 27.6, 76, { skip = "t" })
	for i = 0, 4 do
		saw(K, -105 + i * 28, -77 + i * 28, z0, z1, 28, 13, "#5f6b70", 4)
	end
	K:color(C.concD):box(-35, 0, 30, 141.6, 4, 77.6, { skip = "t" })
	rim(K, -35, 30, 141.6, 77.6, 4, 0.5, 0.8, C.concM)
	rim(K, -35, 30, 141.6, 77.6, 26.4, 1.8, 0.8, C.cream, true)
	for i = 0, 4 do
		win(K, "k", -91 + i * 28, 9, 17, 12, z1, { frame = C.cream, sill = C.concM, cols = 4, rows = 2 })
	end
	for i = 0, 2 do
		win(K, "l", 6 + i * 24, 9, 16, 12, -105, { frame = C.cream, sill = C.concM, cols = 4, rows = 2 })
	end
	roller(K, "r", 40, 0.5, 18, 18, 35, C.orange)
	door(K, "r", 60, 0.5, 35, C.orange)
	-- front block, three storeys
	K:layer("paint"):color("#f1ebe5"):box(-60, 0.4, -29, 90, 43.6, 42, { skip = "t" })
	K:layer("trim")
	flat(K, -60, 44, -29, 90, 42, C.concM)
	K:color(C.concD):box(-60, 0, -29, 91.6, 3.4, 43.6, { skip = "t" })
	rim(K, -60, -29, 91.6, 43.6, 3.4, 0.5, 0.8, C.concM)
	rim(K, -60, -29, 92.4, 44.4, 43, 3, 1.6, C.cream, true)
	rim(K, -60, -29, 91.2, 43.2, 29.6, 1.2, 0.6, C.cream, true)
	rim(K, -60, -29, 91.2, 43.2, 16.4, 1.2, 0.6, C.cream, true)
	for r, y in { 5.6, 19.4, 32.4 } do
		for i = 0, 4 do
			if not (r == 1 and i == 4) then
				win(K, "f", -96 + i * 18, y, 11.6, 8.4, -50, { frame = C.cream, cols = 3, rows = 2, sill = if r > 1 then C.cream else nil })
			end
		end
		for i = 0, 1 do
			win(K, "l", -39 + i * 19, y, 11.6, 8.4, -105, { frame = C.cream, cols = 3, rows = 2 })
		end
	end
	K:color(C.concM):box(-24, -1, -52.4, 13, 2.4, 5)
	door(K, "f", -24, 1.4, -50, C.orange, C.dark, 8, 9.4)
	wbox(K, "f", -24, 12.4, 13, 1.2, -50, 5.4, C.orange)
	K:sign("HALCYON FOUNDRY", -60, 50, -50.4, 74, 7, "f", { ink = "#ffffff", board = "#c8472f" })
	for _, x in { -88, -60, -32 } do
		K:color(C.metal):box(x, 45, -49.4, 1, 8, 1)
	end
	ac(K, -86, 44, -24, 1.7)
	ac(K, -66, 44, -24, 1.7)
	vent(K, -44, 44, -18, 1.8, 4)
	-- furnace tower with a crown
	K:color("#c96f43"):box(10, 0.4, -29, 50, 65.6, 42, { top = C.concM })
	K:color(C.concD):box(10, 0, -29, 51.6, 3.6, 43.6)
	for _, x in { -13.4, 33.4 } do
		for _, z in { -48.6, -9.4 } do
			K:color("#a8562f"):box(x, 3.6, z, 5, 65, 5)
		end
	end
	rim(K, 10, -29, 52, 44, 62, 3, 1.4, C.cream, true)
	for i = 0, 2 do
		win(K, "f", -4 + i * 14, 24, 7, 32, -50, { frame = "#a8562f", rows = 5 })
		win(K, "r", -42 + i * 13, 24, 6.6, 32, 35, { frame = "#a8562f", rows = 5 })
		win(K, "l", -42 + i * 13, 47, 6.6, 12, -15, { frame = "#a8562f", rows = 2 })
		win(K, "k", -4 + i * 14, 45, 7, 14, -8, { frame = "#a8562f", rows = 2 })
	end
	roller(K, "f", 10, 0.5, 20, 17, -50, "#e8e2d4")
	K:color("#5f6b70"):box(10, 66, -29, 32, 8, 26, { top = "#7a868b" })
	for i = 0, 2 do
		pan(K, "f", 0 + i * 10, 67.5, 7, 4, -42, 0.3, C.dark)
		pan(K, "k", 0 + i * 10, 67.5, 7, 4, -16, 0.3, C.dark)
	end
	-- three chimneys on a plinth
	K:color(C.concM):box(56, -1, 42, 22, 7.4, 60)
	for i = 0, 2 do
		stack(K, 56, 6, 22 + i * 20, 7, 82 - i * 9, "#d9c6a4", C.red, 10)
	end
	K:color(C.steel)
	pipe(K, V(56, 14, 14), V(56, 14, -4), 2.6, 8)
	pipe(K, V(56, 14, -3), V(30, 14, -3), 2.6, 8, true)
	-- silos, conveyor and pipe bridge
	for i = 0, 3 do
		silo(K, 92, 0.4, -34 + i * 21, 9.4, 38, if i % 2 == 0 then C.white else "#d5dad8", if i % 2 == 0 then C.orange else C.steel)
	end
	K:color(C.yellow):box(92, 44, -2.5, 4, 1, 72, { bottom = true })
	K:color(C.metal)
	beam(K, V(92, 47, -38), V(30, 60, -38), 6, 6)
	K:color(sh(C.metal, 0.15))
	beam(K, V(92, 50.4, -38), V(30, 63.4, -38), 6.8, 0.8)
	for _, x in { 52, 74 } do
		for _, s in { -1, 1 } do
			beam(K, V(x + s * 4, 0.4, -38 + s * 0), V(x + s, 47 + (92 - x) * 0.21, -38), 1.2, 1.2, "fk")
		end
		K:box(x, 22, -38, 6, 1, 1, { bottom = true })
	end
	for i, c in { C.teal, C.steel, C.yellow } do
		K:color(c)
		pipe(K, V(35, 20 + i * 2.6, -14 - i * 0.4), V(83, 20 + i * 2.6, -14 - i * 0.4), 1, 6)
	end
	for _, x in { 46, 70 } do
		K:color(C.metal):box(x, 0.4, -14.6, 1.4, 28, 1.4)
		K:box(x, 20.8, -14.6, 1.6, 0.8, 5, { bottom = true })
	end
	lorry(K, 62, 0.4, -62, 90, { cab = C.orange, box = "#e9e4d6", stripe = C.orange })
	for i = 0, 4 do
		flat(K, -100 + i * 13, 0.7, -64, 0.8, 16, C.white)
	end
	for i, p in { { 84, 60 }, { 92, 58 }, { 100, 61 }, { 88, 66 } } do
		K:color(if i % 2 == 0 then C.wood else C.blue):box(p[1], 0.4, p[2], 5.4, 4 + i % 2 * 2, 5.4, { yaw = i * 15 })
	end
end, { "#c9b48e", "#a9b8bd", "#bf7a56", "#d8cdb8", "#93a58b" })

-- Round storage tank with a spiral stair and railing; the shell is painted.
local function bigTank(K, x, z, r, h, name, turn)
	local n = 16
	K:layer("paint"):color("#ffffff"):cyl(x, 0.4, z, r, h, n, { noTop = true })
	K:color("#dedbd6")
	K:cyl(x, 0.4 + h * 0.34, z, r + 0.35, 0.9, n, { bottom = true })
	K:cyl(x, 0.4 + h * 0.67, z, r + 0.35, 0.9, n, { bottom = true })
	K:layer("trim"):color(C.concM):cyl(x, -1, z, r + 1.4, 2.2, n)
	K:color("#cfcabd"):cyl(x, h, z, r + 0.7, 1, n, { bottom = true })
	K:cyl(x, h + 1, z, r + 0.7, r * 0.16, n, { r2 = r * 0.12 })
	K:color(C.metal):cyl(x, h + 1 + r * 0.16, z, r * 0.1, 1.6, 6)
	-- stair
	local steps = 16
	local prev
	for i = 0, steps do
		local a = rad(turn) + i / steps * 2.7
		local y = 0.4 + (h + 0.4) * i / steps
		local c, s = cos(a), sin(a)
		K:color(C.metal):box(x + c * (r + 1.8), y - 0.7, z + s * (r + 1.8), 3.2, 0.7, r * 0.2, { yaw = -math.deg(a), bottom = true })
		local top = V(x + c * (r + 3.2), y + 3, z + s * (r + 3.2))
		K:color(C.yellow)
		if prev then
			beam(K, prev, top, 0.45, 0.45, "fk")
		end
		if i % 2 == 0 then
			K:box(top.X, y - 0.4, top.Z, 0.35, 3.4, 0.35, { skip = "t" })
		end
		prev = top
	end
	if name then
		K:sign(name, x, h * 0.5, z - r - 0.5, r * 0.36, h * 0.24, "f", { ink = "#46413b" })
	end
end

def("IN_Tanks", 130, 130, 50, function(K)
	slab(K, 130, 130, C.concM)
	rim(K, 0, 20, 126, 86, 0.4, 3, 1.2, C.conc)
	bigTank(K, -31, 34, 22, 36, "T1", 200)
	bigTank(K, 31, 34, 22, 30, "T2", 215)
	K:layer("trim")
	for i = 0, 2 do
		silo(K, -47 + i * 22, 0.4, -8, 8, 40, if i == 1 then "#e6ddca" else C.white, C.red, 10)
	end
	K:color(C.yellow):box(-25, 41, -8, 46, 0.8, 4, { bottom = true })
	rail(K, { V(-48, 41.8, -10), V(-2, 41.8, -10) }, 3.2, C.yellow, 11)
	-- sphere pair
	for _, x in { 20, 46 } do
		K:color("#e6ddca"):cyl(x, 6, -8, 6, 4, 10, { r2 = 10, bottom = true })
		K:cyl(x, 10, -8, 10, 6, 10, { noTop = true })
		K:cyl(x, 16, -8, 10, 4.4, 10, { r2 = 5.4 })
		K:color(C.red):cyl(x, 12.4, -8, 10.3, 1.2, 10, { bottom = true })
		for i = 1, 5 do
			local a = i / 5 * 2 * pi
			K:color(C.metal):box(x + cos(a) * 9, 0.4, -8 + sin(a) * 9, 1.1, 11, 1.1, { skip = "t" })
		end
	end
	-- pipe rack along the front
	local cols = { C.teal, C.steel, C.yellow, C.steel, C.red }
	for i, c in cols do
		K:color(c)
		pipe(K, V(-60, 3.4, -28 - i * 2.4), V(60, 3.4, -28 - i * 2.4), 0.85, 6, true)
	end
	for i = 0, 6 do
		K:color(C.concD):box(-57 + i * 19, 0.4, -35.2, 1.6, 2.2, 14)
	end
	for i, p in { { -47, 1 }, { -25, 2 }, { -3, 3 }, { 20, 4 }, { 46, 5 } } do
		K:color(cols[p[2]])
		pipe(K, V(p[1], 3.4, -28 - p[2] * 2.4), V(p[1], 3.4, -12), 0.85, 6)
		K:color(C.red):cyl(p[1], 4, -22.6, 0.4, 2.4, 6)
		K:cyl(p[1], 6.2, -22.6, 1.5, 0.4, 8, { bottom = true })
		K:color(C.dark):cyl(p[1], 1.8, -22.6, 1.4, 3.2, 6)
	end
	for _, x in { -31, 31 } do
		K:color(C.steel)
		pipe(K, V(x, 5, 14), V(x, 5, -24), 1.3, 8)
		pipe(K, V(x, 5.6, -24), V(x, 1, -24), 1.3, 8, true)
	end
	-- pump house and loading gantry
	K:color("#e6ddca"):box(-44, 0.4, -53, 28, 13, 14, { top = C.concM })
	rim(K, -44, -53, 30, 16, 13, 1.4, 1.2, C.red, true)
	roller(K, "f", -50, 0.5, 9, 9, -60, C.red)
	door(K, "f", -37, 0.5, -60, C.red)
	win(K, "r", -53, 5, 6, 5, -30, { frame = C.dark })
	win(K, "l", -53, 5, 6, 5, -58, { frame = C.dark })
	ac(K, -40, 13.4, -52, 0.9)
	for _, x in { 8, 48 } do
		for _, z in { -60, -46 } do
			K:color(C.metal):box(x, 0.4, z, 1.6, 16, 1.6, { skip = "t" })
		end
	end
	K:color(C.red):box(28, 16.4, -53, 46, 3.6, 19, { bottom = true, top = C.white })
	for _, x in { 20, 36 } do
		K:color(C.yellow)
		pipe(K, V(x, 16.4, -46), V(x, 9, -46), 0.7, 6, true)
		K:color(C.concM):box(x, 0.4, -46, 4, 5, 2.4)
	end
	K:sign("BLUE HERON FUELS", 28, 18.2, -62.8, 42, 3.2, "f", { ink = "#ffffff" })
	yardFence(K, 128, 128, 7, C.metal, { 28, 44 }, 16)
end, { "#f3f1ea", "#d9c9a8", "#b9ccd2", "#c9d3b8", "#e0b48e" })

def("IN_Power", 260, 220, 150, function(K)
	slab(K, 260, 220, "#7f796e")
	flat(K, 0, 0.55, -98, 256, 20, C.asph)
	-- cooling towers
	for t, x in { -80, 18 } do
		local z, n = 58, 16
		local prof = { { 11, 41 }, { 34, 35 }, { 64, 29.4 }, { 90, 27 }, { 110, 27.4 }, { 122, 29 } }
		local function p(i, q, inn)
			local a = (i - 0.5) / n * 2 * pi
			return V(x + cos(a) * (q[2] - (inn or 0)), q[1], z + sin(a) * (q[2] - (inn or 0)))
		end
		K:color(C.concM):cyl(x, -1, z, 46, 2.4, n)
		K:color("#3f7e96"):cyl(x, 1.4, z, 38, 10, n, { noTop = true })
		for i = 1, n do
			for k = 1, #prof - 1 do
				local c = if k == #prof - 1 then C.red elseif k == #prof - 2 then "#efe9dc" else (if i % 2 == 0 then "#d8d0c0" else "#cfc6b5")
				K:quad(p(i + 1, prof[k]), p(i, prof[k]), p(i, prof[k + 1]), p(i + 1, prof[k + 1]), c)
			end
			local top = prof[#prof]
			K:quad(p(i + 1, top), p(i, top), p(i, top, 1.8), p(i + 1, top, 1.8), C.white)
			K:quad(p(i, prof[4], 1.8), p(i + 1, prof[4], 1.8), p(i + 1, top, 1.8), p(i, top, 1.8), "#8d8576")
			local a, b = p(i, { 0.8, 44.5 }), p(i + 0.5, { 12, 41 })
			local c = p(i + 1, { 0.8, 44.5 })
			K:color("#d8d0c0")
			beam(K, a, b, 1.5, 1.5, "fk")
			beam(K, c, b, 1.5, 1.5, "fk")
		end
		disc(K, x, 96, z, 25.4, n, "#e9eef0")
	end
	-- turbine hall
	K:layer("paint"):color("#ffffff"):box(-45, 0.4, -48, 150, 41.6, 46, { skip = "t" })
	K:layer("trim")
	flat(K, -45, 42, -48, 149, 45, C.concM)
	rim(K, -45, -48, 152, 48, 41, 3.6, 1.6, "#2f6f8a", true)
	K:color(C.concD):box(-45, 0, -48, 151.6, 4, 47.6, { skip = "t" })
	rim(K, -45, -48, 151.6, 47.6, 4, 0.5, 0.8, C.concM)
	for i = 0, 8 do
		local x = -111 + i * 16.5
		if i ~= 7 then
			win(K, "f", x, 10, 9, 24, -71, { frame = C.white, rows = 4, cols = 2 })
		end
		if i % 2 == 0 then
			win(K, "k", x, 22, 9, 13, -25, { frame = C.white, rows = 2, cols = 2 })
		end
	end
	for i = 0, 1 do
		win(K, "l", -59 + i * 22, 10, 12, 24, -120, { frame = C.white, rows = 4, cols = 2 })
	end
	roller(K, "f", 4.5, 0.5, 13, 17, -71, C.orange)
	for i = 0, 5 do
		K:color("#2f6f8a"):box(-106 + i * 24, 42, -48, 10, 4.6, 24, { taper = { 0.7, 0.95 }, top = "#3f86a3" })
	end
	K:sign("VERANO POWER & LIGHT", -58, 38, -71.5, 80, 5, "f", { ink = "#2f6f8a" })
	-- boiler house
	K:color("#2f6f8a"):box(70, 0.4, -44, 62, 62, 58, { skip = "t" })
	K:color(C.white):box(70, 26, -44, 63.2, 2, 59.2, { bottom = true })
	K:color(C.concM):box(70, 62.4, -44, 62, 2, 58)
	K:color("#2b6076"):box(76, 64.4, -44, 44, 20, 42, { top = C.concM })
	rim(K, 76, -44, 46, 44, 83, 2.6, 1.4, C.white, true)
	rim(K, 70, -44, 63.6, 59.6, 62, 3, 1.4, C.white, true)
	for i = 0, 3 do
		win(K, "f", 48 + i * 14.6, 32, 9, 24, -73, { frame = C.white, rows = 5 })
		win(K, "r", -64 + i * 13.4, 32, 8.4, 24, 101, { frame = C.white, rows = 5 })
		win(K, "k", 48 + i * 14.6, 38, 9, 16, -15, { frame = C.white, rows = 3 })
	end
	win(K, "f", 76, 69, 32, 8, -65, { frame = C.white, cols = 6 })
	win(K, "r", -44, 69, 30, 8, 98, { frame = C.white, cols = 6 })
	for _, x in { 50, 70, 90 } do
		roller(K, "f", x, 0.5, 12, 15, -73, C.orange)
	end
	ac(K, 84, 84.4, -40, 2)
	ac(K, 68, 84.4, -46, 2, 90)
	-- chimney and flue
	K:color(C.concM):cyl(100, -1, 36, 15, 5, 8)
	stack(K, 100, 4, 36, 9.6, 143, "#d8cdb8", C.red, 12)
	K:color(C.steel)
	beam(K, V(90, 34, -16), V(97, 34, 30), 9, 9, "k")
	K:color(C.metal):box(92, 0.4, 2, 5, 30, 3, { skip = "t" })
	-- big pipes between hall and towers
	for i, x in { -96, -64, 2, 34 } do
		K:color(if i % 2 == 0 then "#3f86a3" else C.steel)
		pipe(K, V(x, 7, -26), V(x, 7, 20), 2.8, 8)
		K:color(C.concD):box(x, 0.4, -6, 7, 5, 3)
	end
	-- transformer yard on the right
	for i = 0, 2 do
		local z = 66 + i * 16
		if z < 100 then
			K:color("#7d8f86"):box(104, 0.4, z + 2, 12, 9, 8)
			for k = -1, 1 do
				K:color("#b4573f"):cyl(104 + k * 3.6, 9.4, z + 2, 0.7, 4, 6, { r2 = 0.4 })
			end
		end
	end
	silo(K, 76, 0.4, 76, 11, 24, C.white, "#2f6f8a", 12)
	silo(K, 76, 0.4, 100 - 2, 7, 18, C.white, "#2f6f8a", 10)
	yardFence(K, 257, 217, 8, C.metal, { 5, 36 }, 21)
	K:color(C.white):box(32, 0.4, -100, 12, 10, 9, { top = C.concM })
	rim(K, 32, -100, 14, 11, 10, 1.2, 1, "#2f6f8a", true)
	win(K, "l", -100, 4, 5, 4, 26, { frame = C.dark })
	win(K, "f", 32, 4, 6, 4, -104.5, { frame = C.dark })
end, { "#e4dccb", "#d9c9a8", "#c9d6da", "#d8b79a", "#c5cdb5" })

def("IN_Substation", 90, 70, 30, function(K)
	slab(K, 90, 70, "#a89e8c")
	yardFence(K, 88, 68, 8, C.metal, { -26, 14 }, 11)
	flat(K, -26, 0.6, -17, 14, 34, C.asph)
	-- transformers
	for _, x in { 4, 30 } do
		K:layer("trim"):color(C.concM):box(x, 0.4, -4, 20, 1.6, 14)
		K:color("#76938a"):box(x, 2, -4, 13, 9, 7.6, { taper = 0.97, top = "#8aa69d" })
		for _, s in { -1, 1 } do
			for i = 0, 4 do
				K:color("#648077"):box(x - 4.8 + i * 2.4, 3, -4 + s * 5, 1.2, 7, 2.2, { bottom = true })
			end
		end
		K:color("#8aa69d"):wheel(x, 13.4, -1.4, 1.5, 9, 8)
		for i = -1, 1 do
			K:color("#b4573f"):cyl(x + i * 4, 11, -5.4, 0.9, 2, 6, { r2 = 0.6 })
			K:cyl(x + i * 4, 13, -5.4, 0.8, 2, 6, { r2 = 0.45 })
			K:color(C.steel):cyl(x + i * 4, 15, -5.4, 0.3, 1, 5)
		end
		pan(K, "f", x, 4, 2.6, 2.4, -10.1, 0.2, C.yellow)
	end
	-- gantries with bus bars
	for _, z in { 10, 26 } do
		for _, x in { -10, 16, 42 } do
			K:color(C.steel)
			for _, s in { -1, 1 } do
				beam(K, V(x, 0.4, z + s * 2.6), V(x, 27, z + s * 0.6), 0.9, 0.9, "f")
			end
			for i = 1, 4 do
				local y = i * 5.4
				K:box(x, y, z, 0.7, 0.7, 2 * (2.6 - 2 * y / 26.6) + 0.6, { bottom = true, skip = "fk" })
			end
			K:box(x, 27, z, 1.6, 1.2, 3, { bottom = true })
			K:cyl(x, 28.2, z, 0.3, 1.8, 4, { r2 = 0.05 })
		end
		K:color(C.steel):box(16, 24.4, z, 54, 1.4, 1.4, { bottom = true })
		for i = 0, 5 do
			local x = -5.5 + i * 8.6
			K:color("#b4573f"):cyl(x, 20.6, z, 0.7, 3.8, 6, { bottom = true })
			K:color(C.dark):cyl(x, 20, z, 0.35, 0.6, 5, { bottom = true })
		end
	end
	for i = 0, 5 do
		local x = -5.5 + i * 8.6
		K:color(C.dark)
		beam(K, V(x, 20.2, 26), V(x, 20.2, 10), 0.35, 0.35, "fk")
		if i < 3 then
			beam(K, V(x, 20.2, 10), V(4 + (i - 1) * 4, 15.9, -5.4), 0.3, 0.3, "fk")
		else
			beam(K, V(x, 20.2, 10), V(30 + (i - 4) * 4, 15.9, -5.4), 0.3, 0.3, "fk")
		end
	end
	-- control hut
	K:layer("paint"):color("#ffffff"):box(-28, 0.4, 16, 22, 11.6, 20, { skip = "t" })
	K:layer("trim"):color(C.concD):box(-28, 0, 16, 23, 2, 21, { skip = "t" })
	flat(K, -28, 12, 16, 22, 20, C.concM)
	rim(K, -28, 16, 24.4, 22.4, 11.4, 1.8, 1.4, "#2f6f8a", true)
	door(K, "f", -32, 0.5, 6, "#2f6f8a")
	win(K, "f", -23, 5, 7, 4, 6, { frame = C.dark, cols = 2 })
	win(K, "l", 16, 5, 9, 4, -39, { frame = C.dark, cols = 2 })
	win(K, "k", -28, 5, 12, 4, 26, { frame = C.dark, cols = 3 })
	ac(K, -26, 12.4, 18, 1)
	K:color("#7d8f86"):box(-9, 0.4, -18, 5, 7, 3.4)
	K:box(-9, 0.4, -24, 5, 6, 3.4)
	K:sign("DANGER\nHIGH VOLTAGE", 6, 5, -34.6, 9, 4, "f", { ink = "#2a2622", board = "#f3c03b" })
end, { "#e4dccb", "#c9d6da", "#d9c9a8", "#c98a63" })

-- A flattened car for the scrapyard, long side along Z.
local function wreck(K, x, y, z, yaw, col, k)
	K:at(CF(x, y, z) * CFrame.Angles(0, rad(yaw), rad(k % 3 - 1)), function()
		K:color(col):box(0, 0, 0, 7, 1.5, 15, { taper = { 0.94, 0.97 }, bottom = true })
		K:color(sh(col, -0.12)):box(0, 1.5, 0.6 + k % 2, 6, 0.9, 7.6, { taper = { 0.8, 0.7 }, shift = { (k % 3 - 1) * 0.4, 0 } })
		K:color(C.dark):box(0, 0.3, 0, 7.3, 0.5, 11, { skip = "t" })
	end)
end

def("IN_Scrap", 140, 120, 24, function(K)
	slab(K, 140, 120, "#8a7a64")
	local c1, c2 = "#4f8a86", "#a5623f"
	sheetFence(K, V(-69, 0.4, 59), V(69, 0.4, 59), 11, c1, c2)
	sheetFence(K, V(-69, 0.4, -59), V(-69, 0.4, 59), 11, c1, c2)
	sheetFence(K, V(69, 0.4, -59), V(69, 0.4, 59), 11, c1, c2)
	sheetFence(K, V(-69, 0.4, -59), V(-14, 0.4, -59), 11, c1, c2)
	sheetFence(K, V(18, 0.4, -59), V(69, 0.4, -59), 11, c1, c2)
	-- gate frame with sign
	for _, x in { -15, 19 } do
		K:color(C.dark):box(x, -1, -59, 2, 17.4, 2)
	end
	K:color(C.yellow):box(2, 16.4, -59, 38, 5, 1.4, { bottom = true })
	K:sign("RUSTY PELICAN SCRAP", 2, 18.9, -59.95, 35, 4, "f", { ink = "#2a2622" })
	K:sign("RUSTY PELICAN SCRAP", 2, 18.9, -58.05, 35, 4, "k", { ink = "#2a2622" })
	flat(K, 2, 0.6, -28, 30, 60, "#6f6352")
	-- stacks of flattened cars
	local cols = { "#d5453a", "#2f73bd", "#e0a530", "#4b9f58", "#d9d3c4", "#7a4b8f", "#c9793a", "#2a8f95" }
	local k = 0
	for i, s in { { -60, 44, 5 }, { -50, 45, 3 }, { -40, 44, 4 }, { -30, 45, 5 }, { -60, 24, 3 }, { -50, 24, 4 }, { -40, 25, 2 }, { 62, 4, 4 }, { 62, -14, 5 }, { 62, -32, 3 }, { 52, -13, 3 }, { -50, 6 + 0, 0 } } do
		for n = 0, s[3] - 1 do
			k += 1
			wreck(K, s[1] + (k * 7 % 5 - 2) * 0.35, 0.5 + n * 2.45, s[2] + (k * 3 % 5 - 2) * 0.4, (if i > 7 then 0 else 0) + (k * 5 % 7 - 3) * 2.4, cols[(k * 5) % 8 + 1], k)
		end
	end
	-- scrap heaps
	local rng = Random.new(4)
	for i, h in { { 33, 42, 14, 11 }, { 53, 45, 13, 15 }, { 50, 24, 9, 8 }, { -20, -46, 8, 6 } } do
		local base = ({ "#7d5a45", "#6b625c", "#8a6446", "#6b625c" })[i]
		K:color(base):cyl(h[1], -1, h[2], h[3], h[4] * 0.55 + 1, 8, { r2 = h[3] * 0.62, turn = i * 17 })
		K:color(sh(base, 0.08)):cyl(h[1] + 0.6, h[4] * 0.5, h[2], h[3] * 0.62, h[4] * 0.5, 7, { r2 = h[3] * 0.12, turn = i * 31 })
		for n = 1, math.floor(h[3] * 0.75) do
			local a, t = n * 2.4, rng:NextNumber(0.15, 0.9)
			local r = h[3] * (1 - 0.82 * t)
			K:color(cols[(n * 3 + i) % 8 + 1])
			K:at(CF(h[1] + cos(a) * r, h[4] * t, h[2] + sin(a) * r) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -rng:NextNumber(0.5, 0.95)) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), function()
				K:box(0, -0.2, 0, rng:NextNumber(3, 6), 0.9, rng:NextNumber(2.4, 5), { bottom = true })
			end)
		end
	end
	-- crawler crane with claw
	K:at(CF(6, 0.4, 20) * CFrame.Angles(0, rad(-52), 0), function()
		for _, s in { -1, 1 } do
			K:color(C.tyre)
			exX(K, { { -8, 1.4 }, { -6.8, 0 }, { 6.8, 0 }, { 8, 1.4 }, { 7, 3 }, { -7, 3 } }, s * 5 - 1.4, s * 5 + 1.4)
		end
		K:color(C.dark):cyl(0, 2.6, 0, 4, 1.4, 8)
		K:color(C.yellow):box(0, 4, 2, 9, 4.6, 10, { bottom = true })
		K:color(sh(C.yellow, -0.15)):box(0, 4.6, 7.6, 8, 5, 2.4, { bottom = true })
		K:color(C.yellow):box(-2.7, 8.6, -1.4, 3.6, 5, 4.4, { taper = { 0.9, 0.8 } })
		local q = boxq(-2.7, 8.6, -1.4, 3.6, 5, 4.4, 0.9, 0.8)
		for _, n in { "f", "l", "r" } do
			inq(K, q[n], 0.1, 0.9, 0.2, 0.9, 0.12, C.glass)
		end
		K:color(C.yellow)
		beam(K, V(1.8, 7, -1), V(1.8, 22.5, -20), 2, 2.4)
		K:color(sh(C.yellow, -0.15))
		beam(K, V(1.8, 22.8, -19.4), V(1.8, 18.6, -31), 1.6, 1.8)
		K:color(C.steel)
		beam(K, V(1.8, 6, -4), V(1.8, 14.6, -12), 0.9, 0.9, "fk")
		K:color(C.dark):box(1.8, 13, -30.6, 0.5, 6, 0.5, { bottom = true })
		K:cyl(1.8, 11.6, -30.6, 1.4, 1.6, 6, { bottom = true })
		for i = 1, 5 do
			local a = i / 5 * 2 * pi
			local c, s = cos(a), sin(a)
			K:color(C.red)
			beam(K, V(1.8 + c, 12, -30.6 + s), V(1.8 + c * 3.4, 9.6, -30.6 + s * 3.4), 0.7, 0.7, "k")
			beam(K, V(1.8 + c * 3.4, 9.8, -30.6 + s * 3.4), V(1.8 + c * 1.6, 6.8, -30.6 + s * 1.6), 0.6, 0.6)
		end
	end)
	-- crusher and office
	K:color("#c8472f"):box(-52, 0.4, -6, 20, 3, 18)
	for _, p in { { -61, -14 }, { -43, -14 }, { -61, 2 }, { -43, 2 } } do
		K:color(C.metal):box(p[1], 3.4, p[2], 1.6, 13, 1.6)
	end
	K:color("#c8472f"):box(-52, 13.4, -6, 20, 3.6, 18, { bottom = true })
	K:color(C.steel):cyl(-52, 9.6, -6, 2, 4, 8)
	K:color(C.metal):box(-52, 7.6, -6, 16, 2, 14, { bottom = true })
	wreck(K, -52, 3.5, -6, 0, "#2f73bd", 2)
	K:color("#d9c9a8"):box(-52, 0.4, -44, 26, 11, 14, { top = C.concM })
	rim(K, -52, -44, 28, 16, 11, 1.2, 1.4, "#4f8a86", true)
	door(K, "r", -47, 0.5, -39, C.orange)
	win(K, "r", -41, 5, 4, 4, -39, { frame = C.dark, layer = "trim", col = C.glass })
	win(K, "k", -54, 5, 14, 4, -37, { frame = C.dark, layer = "trim", col = C.glass, cols = 3 })
	ac(K, -56, 11.4, -44, 1)
	-- tyre piles
	for i, t in { { 30, -46, 5 }, { 35, -46, 4 }, { 32.6, -41.6, 3 }, { 40, -47, 2 }, { 38, -41, 1 } } do
		for n = 0, t[3] - 1 do
			K:color(if (n + i) % 2 == 0 then C.tyre else "#33363c"):cyl(t[1], 0.4 + n * 1.3, t[2], 2.2, 1.3, 8, { turn = n * 20 })
		end
		disc(K, t[1], 0.55 + t[3] * 1.3, t[2], 1.2, 6, "#7d776d")
	end
end)

def("IN_Brewery", 130, 100, 60, function(K)
	slab(K, 130, 100, "#a08a70")
	flat(K, 0, 0.55, -40, 126, 16, C.asph)
	local cop, copD = "#c9763f", "#a85c2d"
	local cr = "#efe3c8"
	-- main hall, gabled
	K:layer("paint"):color("#ffffff"):box(-22, 0.4, 6, 70, 27.6, 66, { skip = "t" })
	K:tri(V(13, 28, -27), V(-57, 28, -27), V(-22, 43, -27))
	K:tri(V(-57, 28, 39), V(13, 28, 39), V(-22, 43, 39))
	K:layer("trim"):color("#4e5f62"):gable(-22, 27.2, 6, 71, 16, 76, { yaw = 90, thick = 1.6, soffit = "#3f4d50" })
	K:color(C.concM):box(-22, 0, 6, 71.6, 3.4, 67.6, { skip = "t" })
	rim(K, -22, 6, 71.6, 67.6, 3.4, 0.5, 0.8, C.conc)
	wbox(K, "f", -22, 25.6, 70, 1.6, -27, 0.7, cr)
	wbox(K, "k", -22, 25.6, 70, 1.6, 39, 0.7, cr)
	-- arched windows on the front, kettles behind bright glass in the middle
	local function archWin(side, u, y, w, h, wall)
		win(K, side, u, y, w, h, wall, { frame = cr, cols = 2, rows = 2, sill = cr })
		local s = if side == "f" or side == "l" then -1 else 1
		local pts = {}
		for i = 0, 6 do
			local a = i / 6 * pi
			local e, yy = s * cos(a) * (w / 2 + 0.7), y + h + 0.6 + sin(a) * w * 0.32
			if side == "f" or side == "k" then
				table.insert(pts, V(u + e, yy, wall + s * 0.5))
			else
				table.insert(pts, V(wall + s * 0.5, yy, u - e))
			end
		end
		K:poly(pts, cr)
	end
	for _, x in { -48, 4 } do
		archWin("f", x, 7, 11, 12, -27)
	end
	for i = 0, 3 do
		archWin("l", -18 + i * 16, 7, 9, 11, -57)
		archWin("k", -48 + i * 17.4, 7, 9, 11, 39)
	end
	K:color(cr):box(-22, 0.4, -28, 36, 24, 2.4)
	K:layer("lit")
	pan(K, "f", -22, 9.6, 31, 12.4, -29.2, 0.25, "#ffd98a")
	K:layer("trim")
	for i = 1, 3 do
		pan(K, "f", -37.5 + i * 7.75, 9.6, 0.7, 12.4, -29.2, 0.45, cr)
	end
	door(K, "f", -25, 0.5, -29.2, "#2c6e62", C.dark, 5, 8.2)
	door(K, "f", -19, 0.5, -29.2, "#2c6e62", C.dark, 5, 8.2)
	K:color("#2c6e62"):box(-22, 9, -31.4, 20, 0.9, 5, { bottom = true })
	win(K, "k", -22, 30.4, 9, 6, 39, { frame = cr, cols = 2, rows = 2 })
	-- copper kettles outside on the terrace
	for _, x in { -46, 2 } do
		K:color(C.concM):cyl(x, 0.4, -34, 5.2, 1.2, 8)
	end
	K:sign("GOLDEN GULL\nBREWERY", -22, 33, -27.5, 30, 9, "f", { ink = "#ffe2a0", board = "#2c4a43" })
	for _, x in { -46, 2 } do
		K:color(cop):cyl(x, 1.6, -34, 4.2, 4, 10, { r2 = 4.6 })
		K:cyl(x, 5.6, -34, 4.6, 2.6, 10, { r2 = 1.4 })
		K:color(copD):cyl(x, 5, -34, 4.8, 0.7, 10, { bottom = true })
		K:cyl(x, 8.2, -34, 1, 4, 6, { r2 = 0.7 })
	end
	-- grain tower with copper roof
	K:layer("paint"):color("#efe6df"):box(26, 0.4, 14, 26, 43.6, 26, { skip = "t" })
	K:layer("trim"):color(C.concM):box(26, 0, 14, 27.6, 3.4, 27.6)
	rim(K, 26, 14, 28.4, 28.4, 41.6, 2.6, 2, cr, true)
	K:color(cop):hip(26, 44.2, 14, 27, 12, 27, { ridge = 0, thick = 0.8 })
	K:color(cr):box(26, 53, 14, 6, 4, 6)
	K:color(copD):hip(26, 57, 14, 7.6, 3, 7.6, { ridge = 0, thick = 0.4 })
	for _, s in { "f", "r", "k" } do
		local wall = if s == "f" then 1 elseif s == "r" then 39 else 27
		local u = if s == "r" then 14 else 26
		archWin(s, u, 28, 8, 7, wall)
		if s ~= "k" then
			win(K, s, u, 15, 7, 7, wall, { frame = cr, cols = 2, rows = 2, sill = cr })
		end
	end
	roller(K, "f", 26, 0.5, 11, 11, 1, "#2c6e62")
	-- steel fermenters and chimney
	for i = 0, 3 do
		silo(K, 54, 0.4, -12 + i * 16, 6.4, 26, "#b9c0bf", "#d3d8d7", 10)
	end
	K:color(C.yellow):box(54, 29.4, 12, 2.4, 0.8, 54, { bottom = true })
	K:color(cop)
	pipe(K, V(39, 24, 12), V(54, 24, 12), 0.9, 6)
	stack(K, 6, 26, 26, 3.4, 32, C.brick, cr, 8)
	ac(K, -30, 0.4, 44, 1.1)
	-- yard: barrels, crates, van
	for i, p in { { 40, -33 }, { 43.6, -33 }, { 47.2, -33 }, { 41.8, -30 }, { 45.4, -30 } } do
		K:color(if i % 2 == 0 then C.wood else C.woodD):cyl(p[1], 0.4, p[2], 1.4, 3.6, 8, { r2 = 1.4 })
		K:color(C.dark):cyl(p[1], 1.6, p[2], 1.5, 0.6, 8, { noTop = true })
	end
	for i = 0, 2 do
		K:color(if i == 1 then C.yellow else C.woodL):box(56, 0.4 + i * 2.2, -33, 6 - i, 2.2, 5 - i, { yaw = i * 14 })
	end
end, { "#b5664d", "#c78a5e", "#a9564a", "#d0b286", "#9a6a58" })

-- Lumber or pipe pile lying along X: rows of n, n-1, ... logs.
local function pile(K, x, y, z, len, r, n, col, sides, hollow)
	for row = 0, n - 1 do
		for i = 1, n - row do
			local cz = z + (i - (n - row + 1) / 2) * r * 2
			local cy = y + r + row * r * 1.74
			K:color(if (i + row) % 2 == 0 then col else sh(col, -0.08))
			K:wheel(x, cy, cz, r, len, sides or 6)
			if hollow then
				for _, s in { -1, 1 } do
					K:at(CF(x + s * (len / 2 + 0.12), cy, cz) * CFrame.Angles(0, 0, -s * pi / 2), function()
						disc(K, 0, 0, 0, r * 0.68, sides or 6, "#2a2725")
					end)
				end
			end
		end
	end
end
local function pallet(K, x, y, z, yaw, col, h)
	K:at(CF(x, y, z) * CFrame.Angles(0, rad(yaw), 0), function()
		K:color(C.woodD):box(0, 0, 0, 5, 0.7, 5)
		K:color(col):box(0, 0.7, 0, 4.6, h, 4.6, { top = sh(col, 0.12) })
		K:color(sh(col, -0.2)):box(0, 0.7 + h * 0.45, 0, 4.8, 0.4, 4.8, { skip = "t" })
	end)
end
local function forklift(K, x, y, z, yaw)
	K:at(CF(x, y, z) * CFrame.Angles(0, rad(yaw), 0), function()
		K:color(C.yellow):box(0, 1, 0.6, 3.6, 2.4, 6)
		K:color(C.dark):box(0, 3.4, 2.6, 3.4, 1.4, 1.8)
		K:box(0, 3.4, 0.2, 1.8, 0.8, 1.8)
		K:box(0, 4.2, 1, 1.8, 1.8, 0.4)
		for _, s in { -1, 1 } do
			K:color(C.dark):box(s * 1.5, 3.4, -1.6, 0.35, 4.4, 0.35)
			K:box(s * 1.5, 3.4, 2.6, 0.35, 4.4, 0.35)
			K:color(C.metal):box(s * 1, 0.6, -2.9, 0.5, 9, 0.5)
			K:color(C.steel):box(s * 1, 0.8, -5, 0.6, 0.3, 4.2, { bottom = true })
			tyre(K, s * 1.5, -1.4, 1.1, 0.8, s)
			tyre(K, s * 1.5, 2.4, 1.1, 0.8, s)
		end
		K:color(C.yellow):box(0, 7.7, 0.5, 3.8, 0.4, 5, { bottom = true })
	end)
end

def("IN_Yard", 150, 100, 16, function(K)
	slab(K, 150, 100, "#988c78")
	flat(K, 0, 0.6, -8, 146, 26, "#7d7364")
	flat(K, 20, 0.62, -34, 26, 26, "#7d7364")
	yardFence(K, 148, 98, 8, C.metal, { 20, 26 }, 18)
	for _, x in { 6.4, 33.6 } do
		K:color(C.orange):box(x, -1, -49, 1.8, 13, 1.8)
	end
	-- racks along the back: pipes, logs, beams
	pile(K, -52, 0.4, 34, 30, 2.6, 3, "#c8733f", 7, true)
	pile(K, -14, 0.4, 35, 30, 2.1, 4, C.wood, 6)
	pile(K, 22, 0.4, 34, 28, 3.2, 2, "#4f9aa8", 8, true)
	for i = 0, 2 do
		for n = 0, 3 do
			K:color(if (i + n) % 2 == 0 then C.woodL else "#c79560"):box(56, 0.9 + n * 2.6, 24 + i * 8, 24, 2, 6, { bottom = true })
			if n < 3 then
				for _, s in { -1, 1 } do
					K:color(C.woodD):box(56 + s * 8, 2.9 + n * 2.6, 24 + i * 8, 0.8, 0.6, 6, { skip = "tb" })
				end
			end
		end
	end
	for _, x in { -66, -38, -28, 0, 9, 35 } do
		for _, z in { 25.6, 43.4 } do
			K:color(C.yellow):box(x, 0.4, z, 0.9, 9, 0.9)
		end
	end
	-- pallets in the front left corner
	local pc = { "#d0603f", "#5b8fb0", "#d9c9a8", "#79a05f", C.woodL }
	for i = 0, 4 do
		for k = 0, 1 do
			pallet(K, -66 + i * 7.6, 0.4, -42 + k * 8, (i * 7 + k * 5) % 9 - 4, pc[(i * 2 + k) % 5 + 1], 3 + (i + k) % 3 * 1.4)
		end
	end
	pallet(K, -58.4, 5.6, -42, 5, "#d9c9a8", 3)
	-- cable reels
	for i, p in { { -22, -42 }, { -14, -41 }, { -18, -33 } } do
		K:color(C.wood):cyl(p[1], 0.4, p[2], 3.2, 0.8, 9, { bottom = true })
		K:color(({ C.dark, C.red, C.blue })[i]):cyl(p[1], 1.2, p[2], 2.2, 3, 9, { noTop = true })
		K:color(C.woodL):cyl(p[1], 4.2, p[2], 3.2, 0.8, 9, { bottom = true })
	end
	-- container office on two levels
	K:layer("trim")
	box40(K, 56, 0.4, -40, "#e9e4d6", 0, 30)
	box40(K, 56, 9.2, -40, C.orange, 0, 30)
	for _, y in { 0.4, 9.2 } do
		door(K, "k", 62, y + 0.2, -35.6, C.teal, C.dark, 4, 7.4)
		win(K, "k", 50, y + 3, 10, 4, -35.7, { frame = C.dark, cols = 2 })
		win(K, "f", 56, y + 3, 14, 4, -44.3, { frame = C.dark, cols = 3 })
	end
	K:color(C.metal):box(54, 8.8, -33.4, 30, 0.6, 4.4, { bottom = true })
	rail(K, { V(40, 9.4, -31.4), V(69, 9.4, -31.4) }, 3, C.yellow, 7)
	for i = 0, 6 do
		K:color(C.metal):box(38.5 - i * 1.5, 7.6 - i * 1.25, -33.4, 1.7, 0.4, 4, { bottom = true })
	end
	for _, x in { 41, 68 } do
		K:box(x, 0.4, -31.8, 0.6, 8.4, 0.6, { skip = "t" })
	end
	K:sign("SOLWAY SUPPLY YARD", 56, 16.6, -44.7, 26, 2.8, "f", { ink = "#ffffff" })
	lorry(K, -30, 0.4, -8, -90, { cab = "#2f73bd", box = "#e9e4d6", stripe = "#2f73bd" })
	lorry(K, 40, 0.4, -8, 90, { cab = "#d5453a" })
	pile(K, 35.6, 3.6, -8, 22, 1.5, 3, C.wood, 6)
	forklift(K, -6, 0.4, 14, 160)
	pallet(K, -4.2, 1.5, 19, 160, "#5b8fb0", 3)
	for _, p in { { 0, -46 }, { 4, -46 } } do
		K:color(C.blue):cyl(p[1], 0.4, p[2], 1.4, 4, 8)
	end
end)

def("IN_Containers_A", 90, 40, 36, function(K) -- block of four rows, stepped
	slab(K, 90, 40, C.concM)
	local hs = { { 4, 3 }, { 3, 4 }, { 2, 3 }, { 1, 2 } }
	local k = 0
	for r, row in hs do
		for c, h in row do
			for n = 0, h - 1 do
				k += 1
				box40(K, (c - 1.5) * 38 + (k * 5 % 3 - 1) * 0.4, 0.4 + n * 8.85, 14 - (r - 1) * 9.3, BOXES[(k * 4) % 9 + 1], if k % 2 == 0 then 180 else 0)
			end
		end
	end
	K:sign("VERANO LINE", -19, 5.2, -18.4, 22, 4.4, "f", { ink = "#ffffff" })
end)

def("IN_Containers_B", 90, 40, 36, function(K) -- loose group round an open container
	slab(K, 90, 40, C.concM)
	for i, b in { { -25, 0, 14, 1 }, { -25, 1, 14, 3 }, { -24, 2, 14, 5 }, { 13, 0, 14, 4 }, { 13.6, 1, 14, 8 }, { -25, 0, 4.6, 6 }, { -25.6, 1, 4.6, 2 } } do
		box40(K, b[1], 0.4 + b[2] * 8.85, b[3], BOXES[b[4]], if i % 2 == 0 then 180 else 0)
	end
	box40(K, 38, 0.4, 0, BOXES[7], 90)
	box40(K, 38, 9.25, 1, BOXES[3], 90)
	box40(K, 38, 18.1, 0, BOXES[9], -90)
	box40(K, 38, 26.95, 0.6, BOXES[1], 90)
	-- open box facing the street
	local c = "#d2503f"
	K:color(c):box(6, 0.4, -4.2, 0.5, 8.8, 26, { bottom = true })
	K:box(14.4, 0.4, -4.2, 0.5, 8.8, 26)
	K:box(10.2, 8.7, -4.2, 8.4, 0.5, 26, { bottom = true })
	K:color(sh(c, -0.25)):box(10.2, 0.4, 8.6, 8.4, 8.3, 0.5)
	K:color(C.wood):box(10.2, 0.4, -4.2, 8, 0.4, 26)
	for _, s in { -1, 1 } do
		K:at(CF(10.2 + s * 4.3, 0.5, -17.2) * CFrame.Angles(0, rad(-s * 28), 0), function()
			K:color(sh(c, -0.1)):box(s * 0, 0, -2, 0.4, 8.4, 4)
		end)
	end
	for i, p in { { 8.4, 4, 3.4 }, { 12.2, 5, 5 }, { 11.6, -1, 3 }, { 8.2, -3, 2.4 } } do
		K:color(if i % 2 == 0 then C.woodL else "#5b8fb0"):box(p[1], 0.8, p[2], 3.4, p[3], 3.4, { yaw = i * 6 })
	end
	pallet(K, -6, 0.4, -10, 8, "#d9c9a8", 3.6)
	pallet(K, -13, 0.4, -12, -6, "#79a05f", 3)
	pallet(K, 22, 0.4, -12, 12, "#5b8fb0", 4.2)
	forklift(K, -28, 0.4, -9, 75)
	K:sign("VERANO LINE", 33.4, 13.6, 1, 20, 4.4, "l", { ink = "#ffffff" })
end)

def("IN_Containers_C", 90, 40, 36, function(K) -- wall with a gateway you can drive through
	slab(K, 90, 40, C.concM)
	local k = 2
	local function put(x, n, z, yaw, len)
		k += 1
		box40(K, x, 0.4 + n * 8.85, z, BOXES[(k * 5) % 9 + 1], yaw, len)
	end
	for n = 0, 1 do
		for i, x in { -40, -31.4, 31.4, 40 } do
			if not (n == 1 and i == 1) then
				put(x, n, (n * 2 - 1) * 0.5, if i % 2 == 0 then 90 else -90)
			end
		end
	end
	for i, z in { -12, -2.8, 6.4 } do
		put(0, 2, z, 0, 72)
		if i == 2 then
			put(-15, 3, z, 180)
		end
	end
	put(-18.2, 0, 1, 90, 30)
	put(19, 0, 4, 90, 24)
	K:color(C.yellow):box(-11.4, 0.4, -16, 1, 5, 1)
	K:box(13, 0.4, -16, 1, 5, 1)
	K:sign("HARBOUR GATE 4", 0, 22.6, -16.7, 34, 4.6, "f", { ink = "#ffffff" })
end)

-- HARBOUR -----------------------------------------------------------------------------------------------------------

-- A quad on side s of something symmetric: points given for the left (-X) side, front bottom first.
local function sq(K, s, a, b, c, d, col)
	if s < 0 then
		K:quad(a, b, c, d, col)
	else
		K:quad(d, c, b, a, col)
	end
end
-- Boat hull, bow to -Z. st = { { z, keel half-width, keel y, waterline half-width, deck y, deck half-width }, ... }
-- o { low, side (nil = paint layer), stripe, deck, wy = top of the low band, well = deck depth below the edge, rim }
local function hull(K, st, o)
	local wy = o.wy or 0.6
	local well = o.well or 0.8
	local st1 = o.stripeH or 0.8
	for i = 1, #st - 1 do
		local p, q = st[i], st[i + 1]
		local function mid(r) -- half-width where the stripe starts
			local t = math.clamp((r[5] - st1 - wy) / (r[5] - wy), 0, 1)
			return r[4] + (r[6] - r[4]) * t, r[5] - st1
		end
		local pw, py = mid(p)
		local qw, qy = mid(q)
		for _, s in { -1, 1 } do
			K:layer("trim")
			sq(K, s, V(s * p[2], p[3], p[1]), V(s * q[2], q[3], q[1]), V(s * q[4], wy, q[1]), V(s * p[4], wy, p[1]), o.low)
			K:layer(if o.side then "trim" else "paint")
			sq(K, s, V(s * p[4], wy, p[1]), V(s * q[4], wy, q[1]), V(s * qw, qy, q[1]), V(s * pw, py, p[1]), o.side or "#ffffff")
			K:layer("trim")
			sq(K, s, V(s * pw, py, p[1]), V(s * qw, qy, q[1]), V(s * q[6], q[5], q[1]), V(s * p[6], p[5], p[1]), o.stripe)
			local t = o.rim or 0.5
			local pi6, qi6 = math.max(0.02, p[6] - t), math.max(0.02, q[6] - t)
			sq(K, s, V(s * p[6], p[5], p[1]), V(s * q[6], q[5], q[1]), V(s * qi6, q[5], q[1]), V(s * pi6, p[5], p[1]), o.rimCol or C.white)
			sq(K, -s, V(s * pi6, p[5] - well, p[1]), V(s * qi6, q[5] - well, q[1]), V(s * qi6, q[5], q[1]), V(s * pi6, p[5], p[1]), o.rimCol or C.white)
		end
		local a, b = math.max(0.02, p[6] - 0.1), math.max(0.02, q[6] - 0.1)
		K:quad(V(-a, p[5] - well, p[1]), V(-b, q[5] - well, q[1]), V(b, q[5] - well, q[1]), V(a, p[5] - well, p[1]), o.deck)
	end
	-- stem
	local b = st[1]
	K:layer("trim")
	K:quad(V(b[2], b[3], b[1]), V(-b[2], b[3], b[1]), V(-b[4], wy, b[1]), V(b[4], wy, b[1]), o.low)
	K:quad(V(b[6], b[5] - well, b[1] + 0.3), V(-b[6], b[5] - well, b[1] + 0.3), V(-b[6], b[5], b[1]), V(b[6], b[5], b[1]), o.stripe)
	K:layer(if o.side then "trim" else "paint")
	K:quad(V(b[4], wy, b[1]), V(-b[4], wy, b[1]), V(-b[6], b[5], b[1]), V(b[6], b[5], b[1]), o.side or "#ffffff")
	-- transom
	local e = st[#st]
	K:layer("trim")
	K:quad(V(-e[2], e[3], e[1]), V(e[2], e[3], e[1]), V(e[4], wy, e[1]), V(-e[4], wy, e[1]), o.low)
	K:layer(if o.side then "trim" else "paint")
	K:quad(V(-e[4], wy, e[1]), V(e[4], wy, e[1]), V(e[6], e[5], e[1]), V(-e[6], e[5], e[1]), o.side or "#ffffff")
	K:layer("trim")
	K:quad(V(-e[6], e[5], e[1]), V(e[6], e[5], e[1]), V(e[6], e[5], e[1] - 0.5), V(-e[6], e[5], e[1] - 0.5), o.rimCol or C.white)
	K:quad(V(e[6], e[5] - well, e[1] - 0.5), V(-e[6], e[5] - well, e[1] - 0.5), V(-e[6], e[5], e[1] - 0.5), V(e[6], e[5], e[1] - 0.5), o.rimCol or C.white)
end
local BOAT_TINTS = { "#f5f0e4", "#24395e", "#d5453a", "#2e9f98", "#f3c03b", "#3b4048" }

def("HB_Crane", 70, 130, 140, function(K)
	K:layer("trim")
	local function P()
		K:layer("paint"):color("#ffffff")
	end
	local zf, zr = 6, 50
	for _, z in { zf, zr } do
		-- bogies and sill
		K:layer("trim")
		for _, x in { -26, 26 } do
			K:color(C.dark):box(x, 1.6, z, 16, 3, 4.4, { bottom = true })
			for i = 0, 3 do
				K:color(C.metal)
				K:wheel(x - 6 + i * 4, 1.5, z, 1.5, 2.2, 8)
			end
			K:color(C.yellow):box(x, 4.6, z, 8, 2, 5)
		end
		P()
		K:box(0, 6.6, z, 60, 5, 4.6, { bottom = true })
		K:box(0, 40, z, 56, 5, 4.2, { bottom = true })
		K:box(0, 74, z, 56, 6, 4.6, { bottom = true })
		for _, x in { -26, 26 } do
			K:box(x, 11.6, z, 5.4, 62.6, 5.4, { taper = 0.85 })
		end
		K:color("#dcd8d2")
		beam(K, V(-24, 45, z), V(0, 73, z), 2, 2, "fk")
		beam(K, V(24, 45, z), V(0, 73, z), 2, 2, "fk")
	end
	for _, x in { -26, 26 } do
		P()
		beam(K, V(x, 42.5, zf), V(x, 42.5, zr), 3.6, 5, "fk")
		beam(K, V(x, 77, zf), V(x, 77, zr), 3.6, 5, "fk")
		K:color("#dcd8d2")
		beam(K, V(x, 45, zr - 2), V(x, 74, zf + 2), 1.8, 1.8, "fk")
		beam(K, V(x, 12, zr - 2), V(x, 40, zf + 2), 1.8, 1.8, "fk")
	end
	-- twin girder: back reach to boom tip
	for _, x in { -6, 6 } do
		P()
		K:box(x, 80, 0, 3, 5, 128, { bottom = true })
	end
	K:layer("trim")
	for i = 0, 10 do
		K:color(C.steel):box(0, 81, -62 + i * 12.3, 10, 1.6, 1.6, { bottom = true, skip = "lr" })
	end
	for _, x in { -8.6, 8.6 } do -- walkways
		K:color(C.metal):box(x, 80.6, 0, 2.4, 0.5, 126, { bottom = true })
		fence(K, V(x * 1.12, 81, -62), V(x * 1.12, 81, 62), 3.4, 18, C.yellow, 2, 0.5)
	end
	-- A-frame and stays
	P()
	for _, x in { -6, 6 } do
		beam(K, V(x * 2.6, 80, zf), V(x, 135, zf + 8), 3, 3)
		beam(K, V(x * 2.6, 80, zr - 6), V(x, 135, zf + 9), 2.2, 2.2)
	end
	K:box(0, 133, zf + 8, 17, 4, 5, { bottom = true })
	K:box(0, 106, zf + 4, 22, 2.4, 2.4, { bottom = true })
	K:layer("trim"):color(C.dark)
	for _, x in { -6, 6 } do
		beam(K, V(x, 135, zf + 6), V(x, 85, -56), 1, 1, "fk")
		beam(K, V(x, 135, zf + 6), V(x, 85, -24), 1, 1, "fk")
		beam(K, V(x, 135, zf + 10), V(x, 85, 60), 1, 1, "fk")
	end
	-- machine house
	K:color(C.white):box(0, 85, 42, 20, 12, 28, { top = "#d8d2c4" })
	rim(K, 0, 42, 21, 29, 96, 1.6, 1, C.red, true)
	for _, s in { "l", "r" } do
		for i = 0, 2 do
			pan(K, s, 33 + i * 9, 88, 5, 5, if s == "l" then -10 else 10, 0.3, C.metal)
		end
		K:sign("VERANO PORT", if s == "l" then -10.5 else 10.5, 94.6, 42, 24, 2.4, s, { ink = "#24395e" })
	end
	ac(K, 0, 97, 42, 1.4)
	-- trolley, cab, spreader and box
	K:color(C.yellow):box(0, 76.6, -34, 15, 3.4, 12, { bottom = true })
	K:color(C.white):box(0, 68.4, -20, 7, 8, 7, { bottom = true, taper = 1 })
	K:color(C.metal):box(0, 76.4, -20, 14, 1.4, 8, { bottom = true })
	local q = boxq(0, 68.4, -20, 7, 8, 7)
	for _, n in { "f", "l", "r" } do
		inq(K, q[n], 0.08, 0.92, 0.12, 0.72, 0.25, C.glass)
	end
	for _, x in { -5, 5 } do
		for _, z in { -37, -31 } do
			K:color(C.dark):box(x, 47, z, 0.5, 30, 0.5, { skip = "t" })
		end
	end
	K:color(C.yellow):box(0, 45.4, -34, 34, 1.8, 7, { bottom = true })
	K:box(0, 47, -34, 13, 1.6, 7)
	box40(K, 0, 36.4, -34, BOXES[1], 0)
	K:color(sh(BOXES[1], -0.3))
	K:quad(V(-18, 36.4, -38.2), V(18, 36.4, -38.2), V(18, 36.4, -29.8), V(-18, 36.4, -29.8))
	-- stairs up the rear left leg
	for i = 0, 4 do
		local a, b = V(-31, 7 + i * 14, if i % 2 == 0 then 38 else 50), V(-31, 21 + i * 14, if i % 2 == 0 then 50 else 38)
		K:color(C.yellow)
		beam(K, a, b, 2.4, 0.6)
		K:color(C.metal):box(-30.6, b.Y - 0.4, b.Z + (if i % 2 == 0 then 1 else -1), 4.4, 0.6, 4, { bottom = true })
	end
	K:layer("night"):color("#ff4a3d")
	K:box(0, 137, zf + 8, 1.6, 1.6, 1.6)
	K:box(0, 85, -63, 1.6, 1.6, 1.6)
	K:color("#fff0c4")
	for _, z in { -50, -10, 20 } do
		K:box(0, 79.4, z, 5, 0.6, 2.4, { bottom = true, skip = "t" })
	end
end, { "#2f73bd", "#d5453a", "#2e9f98", "#ee8833", "#f3f1ea" })

def("HB_Ship", 420, 70, 90, function(K) -- bow to +X
	K:at(CFrame.Angles(0, rad(-90), 0), function()
		hull(K, {
			{ -209, 0.3, -2, 0.4, 36, 5 },
			{ -196, 2, -9, 5, 35, 15 },
			{ -172, 11, -10, 17, 33.5, 27 },
			{ -150, 20, -10, 26, 32, 32 },
			{ -148, 21, -10, 26.4, 23, 32.2 },
			{ -110, 27, -10, 32, 23, 33.6 },
			{ 130, 27, -10, 32.6, 23, 33.6 },
			{ 176, 18, -9, 30, 23, 33 },
			{ 206, 6, -4, 24, 24, 30 },
		}, { low = "#b23a30", stripe = C.white, deck = "#8a4a3c", wy = 2, stripeH = 2, well = 2.4, rim = 1.2 })
		-- containers: only outside faces are drawn
		local rng = Random.new(12)
		local zs = { -128, -90, -52, -14, 24, 62 }
		local tall = { { 2, 3, 3, 3, 3, 3, 2 }, { 4, 4, 4, 4, 4, 4, 4 }, { 4, 4, 5, 5, 5, 4, 4 }, { 3, 3, 4, 5, 5, 5, 5 }, { 5, 5, 5, 4, 4, 4, 4 }, { 4, 4, 4, 4, 4, 5, 5 } }
		local function hh(b, c)
			return (tall[b] and tall[b][c]) or 0
		end
		local y0, w, h, l = 24, 8.6, 8.8, 36
		for b, z in zs do
			K:color(C.metal):box(0, 20, z, 62, 4, l + 0.6)
			for c = 1, 7 do
				local x = (c - 4) * w
				for t = 0, tall[b][c] - 1 do
					local col = BOXES[rng:NextInteger(1, 9)]
					local y = y0 + t * h
					local skip = ""
					if hh(b, c - 1) > t then
						skip ..= "l"
					end
					if hh(b, c + 1) > t then
						skip ..= "r"
					end
					if hh(b - 1, c) > t then
						skip ..= "f"
					end
					if hh(b + 1, c) > t then
						skip ..= "k"
					end
					if tall[b][c] - 1 > t then
						skip ..= "t"
					end
					K:color(col):box(x, y, z, w - 0.25, h - 0.15, l, { skip = skip, top = sh(col, 0.12) })
					local d = sh(col, -0.17)
					for _, s in { -1, 1 } do
						if (s < 0 and c == 1) or (s > 0 and c == 7) then
							for i = 0, 3 do
								pan(K, if s < 0 then "l" else "r", z - 13.5 + i * 9, y + 1, 4.4, 6.6, x + s * (w - 0.25) / 2, 0.25, d)
							end
						end
					end
				end
			end
		end
		-- lashing bridges
		for _, z in { -109, -71, -33, 5, 43 } do
			for _, s in { -1, 1 } do
				K:color(C.yellow):box(s * 31, 21, z, 1.4, 18, 1.4)
			end
		end
		-- house
		K:color(C.white):box(0, 20, 118, 58, 16, 46, { top = "#d8d2c4" })
		K:box(0, 36, 114, 46, 36, 30, { skip = "t" })
		for i = 0, 3 do
			K:color("#e2dccd"):box(0, 36 + i * 9 - 0.4, 114, 49, 0.9, 33, { bottom = true })
		end
		K:color(C.white):box(0, 72, 113, 64, 1.4, 18, { bottom = true })
		K:color(C.white):box(0, 73.4, 114, 46, 8.6, 20, { taper = { 1, 1.1 } })
		K:box(0, 82, 114, 50, 1.4, 25, { bottom = true })
		for _, s in { -1, 1 } do
			rim(K, s * 27.4, 109, 9, 8, 73.4, 3.4, 0.6, C.white)
		end
		K:layer("lit")
		local q = boxq(0, 73.4, 114, 46, 8.6, 20, 1, 1.1)
		inq(K, q.f, 0.03, 0.97, 0.4, 0.86, 0.3, WARM[4])
		inq(K, q.l, 0.05, 0.95, 0.4, 0.86, 0.3, WARM[4])
		inq(K, q.r, 0.05, 0.95, 0.4, 0.86, 0.3, WARM[4])
		for i = 0, 3 do
			for k = 0, 5 do
				pan(K, "k", -19 + k * 7.6, 39.5 + i * 9, 4, 3.4, 129, 0.3, WARM[(k + i) % 4 + 1])
				if i == 3 then
					pan(K, "f", -19 + k * 7.6, 39.5 + i * 9, 4, 3.4, 99, 0.3, WARM[(k + i) % 4 + 1])
				end
			end
			for k = 0, 2 do
				pan(K, "l", 105 + k * 9, 39.5 + i * 9, 4.4, 3.4, -23, 0.3, WARM[(k + i * 2) % 4 + 1])
				pan(K, "r", 105 + k * 9, 39.5 + i * 9, 4.4, 3.4, 23, 0.3, WARM[(k + i * 3) % 4 + 1])
			end
		end
		K:layer("trim")
		K:color(C.orange)
		for _, s in { -1, 1 } do -- lifeboats
			K:at(CF(s * 27, 38, 112), function()
				K:color(C.orange)
				exX(K, { { -9, 3 }, { -6, 0 }, { 6, 0 }, { 9, 3 }, { 7, 6 }, { -7, 6 } }, -2.6, 2.6)
			end)
			K:color(C.metal):box(s * 27, 36, 106, 1, 10, 1)
			K:box(s * 27, 36, 118, 1, 10, 1)
		end
		-- funnel, masts
		K:color("#d5453a"):box(0, 36, 143, 16, 34, 16, { taper = { 0.8, 0.8 }, shift = { 0, 2 } })
		local f = boxq(0, 36, 143, 16, 34, 16, 0.8, 0.8, 0, 2)
		for _, n in { "f", "k", "l", "r" } do
			inq(K, f[n], 0, 1, 0.5, 0.75, 0.3, C.white)
		end
		K:color(C.dark):box(0, 70, 145, 13.6, 2.4, 13.6, { bottom = true })
		K:cyl(-2.6, 72, 145, 1.4, 5, 6)
		K:cyl(2.6, 72, 145, 1.4, 5, 6)
		K:color(C.white):box(0, 83.4, 116, 2, 8, 2, { taper = 0.6 })
		K:box(0, 87.6, 116, 14, 0.8, 1, { bottom = true })
		K:color(C.white):box(0, 31, -178, 2, 26, 2, { taper = 0.5 })
		K:box(0, 50, -178, 9, 0.8, 0.8, { bottom = true })
		-- forecastle and stern gear
		for _, s in { -1, 1 } do
			K:color(C.yellow):wheel(s * 9, 34, -166, 2.4, 6, 8)
			K:color(C.yellow):wheel(s * 12, 24, 190, 2.4, 6, 8)
			K:color(C.dark):box(s * 14.6, 14, -190, 3, 6, 3)
		end
		K:color(C.white):box(0, 20.6, 168, 40, 7, 16, { top = "#d8d2c4" })
		K:sign("SOLWAY STAR", 34.2, 13, -80, 56, 8, "r", { ink = "#ffffff" })
		K:sign("SOLWAY STAR", -34.2, 13, -80, 56, 8, "l", { ink = "#ffffff" })
		K:sign("SOLWAY STAR\nVERANO", 0, 15, 206.8, 34, 9, "k", { ink = "#ffffff" })
	end)
end, { "#24395e", "#2f73bd", "#2a6b5e", "#3b4048", "#7a2f2a" })

def("HB_Yacht", 18, 60, 24, function(K)
	hull(K, {
		{ -29.8, 0.1, 1, 0.2, 9.4, 0.7 },
		{ -25, 0.6, -2, 2.2, 9, 4.8 },
		{ -16, 2.6, -3, 5.8, 8.2, 7.6 },
		{ -4, 4, -3, 7.6, 7.4, 8.6 },
		{ 16, 4.4, -3, 8, 7, 8.7 },
		{ 27, 4, -2, 7.6, 6.8, 8.2 },
	}, { low = "#24395e", stripe = C.gold, deck = C.woodL, wy = 1.2, stripeH = 0.7, well = 1, rim = 0.6 })
	K:color(C.woodL):box(0, 0.4, 28.4, 14, 1, 3, { bottom = true, top = C.wood })
	-- main cabin
	local w = "#f7f3ea"
	K:color(w):box(0, 6, 3, 14, 5.8, 33, { taper = { 0.9, 0.82 }, shift = { 0, 0.6 } })
	local q = boxq(0, 6, 3, 14, 5.8, 33, 0.9, 0.82, 0, 0.6)
	K:layer("lit")
	inq(K, q.f, 0.08, 0.92, 0.32, 0.88, 0.22, WARM[2])
	inq(K, q.l, 0.06, 0.94, 0.38, 0.84, 0.22, WARM[1])
	inq(K, q.r, 0.06, 0.94, 0.38, 0.84, 0.22, WARM[1])
	inq(K, q.k, 0.14, 0.86, 0.12, 0.86, 0.22, WARM[2])
	K:layer("trim")
	for i = 1, 4 do
		for _, n in { "l", "r" } do
			inq(K, q[n], i * 0.2 - 0.012, i * 0.2 + 0.012, 0.36, 0.86, 0.4, w)
		end
	end
	K:color(w):box(0, 11.8, 5.6, 14.6, 0.9, 33, { bottom = true })
	-- upper deck and wheelhouse
	K:box(0, 12.7, 1.4, 10.6, 4.4, 13, { taper = { 0.86, 0.7 }, shift = { 0, 0.8 } })
	local u = boxq(0, 12.7, 1.4, 10.6, 4.4, 13, 0.86, 0.7, 0, 0.8)
	K:layer("lit")
	for _, n in { "f", "l", "r", "k" } do
		inq(K, u[n], 0.08, 0.92, 0.28, 0.88, 0.22, WARM[2])
	end
	K:layer("trim"):color(w):box(0, 17.1, 3, 11.4, 0.8, 14, { bottom = true })
	K:color("#d9c9a8"):box(0, 12.7, 17, 9, 1.5, 3)
	K:box(0, 14.2, 18, 9, 1.2, 1)
	K:color(C.woodL):box(0, 12.7, 13, 3.4, 1.4, 2.4)
	for _, s in { -1, 1 } do
		fence(K, V(s * 7, 12.7, 10), V(s * 7, 12.7, 21.6), 2.4, 4, C.steel, 1, 0.3)
		beam(K, V(s * 5.2, 17.8, 9), V(s * 3.6, 21, 7.4), 0.9, 1.6)
		fence(K, V(s * 6.5, 7.9, -16), V(s * 3.7, 8.7, -25), 2.2, 4.6, C.steel, 1, 0.3)
		K:color("#d9c9a8"):box(s * 2.4, 7.4, -17.5, 3.6, 1, 6)
	end
	fence(K, V(-7, 12.7, 21.6), V(7, 12.7, 21.6), 2.4, 4.7, C.steel, 1, 0.3)
	K:color(w):box(0, 20.6, 7.4, 8.4, 0.8, 2, { bottom = true })
	K:cyl(0, 21.4, 7.4, 1.3, 1.2, 7, { r2 = 0.7 })
	K:color(C.steel):box(2.6, 21.4, 7.4, 0.25, 2.8, 0.25)
	K:sign("MARISOL", 0, 4.4, 27.4, 9, 1.8, "k", { ink = "#24395e" })
end, { "#f7f3ea", "#24395e", "#e9e0cc", "#3b4048", "#2f6f8a" })

def("HB_Sail", 12, 36, 46, function(K)
	hull(K, {
		{ -17.8, 0.05, 1.4, 0.15, 4.4, 0.5 },
		{ -13, 0.5, -1.6, 2, 4, 3 },
		{ -5, 1.4, -2.4, 4, 3.6, 4.8 },
		{ 6, 1.6, -2.4, 4.4, 3.4, 5.1 },
		{ 15.4, 0.9, -0.4, 3.2, 3.6, 4 },
	}, { low = "#a3372e", stripe = C.white, deck = C.woodL, wy = 0.7, stripeH = 0.6, well = 0.5, rim = 0.45 })
	K:color(C.dark):box(0, -5.6, 0, 0.7, 3.6, 7, { bottom = true })
	K:box(0, -3.4, 14.4, 0.4, 4.2, 1.8, { bottom = true })
	K:color("#f7f3ea"):box(0, 3, -3, 6, 2, 11, { taper = { 0.84, 0.84 } })
	local q = boxq(0, 3, -3, 6, 2, 11, 0.84, 0.84)
	for _, n in { "l", "r" } do
		inq(K, q[n], 0.1, 0.46, 0.3, 0.8, 0.15, C.glass)
		inq(K, q[n], 0.54, 0.9, 0.3, 0.8, 0.15, C.glass)
	end
	inq(K, q.f, 0.2, 0.8, 0.3, 0.8, 0.15, C.glass)
	K:color(C.wood):box(0, 2.95, 8.4, 5.6, 0.25, 8)
	K:color(C.woodD):box(-2.9, 3, 8.4, 1.4, 1, 8)
	K:box(2.9, 3, 8.4, 1.4, 1, 8)
	K:color(C.steel):wheel(0, 5, 10.6, 1.3, 0.3, 8)
	K:box(0, 3, 10.6, 0.4, 2, 0.4)
	K:color("#d9dde0"):cyl(0, 3, -5, 0.38, 43, 6, { r2 = 0.24 })
	beam(K, V(0, 8.4, -5), V(0, 8, 12.4), 0.5, 0.6)
	K:box(0, 31, -5, 6, 0.3, 0.4, { bottom = true })
	-- sails, both sides
	local function sail(a, b, c, col)
		K:tri(a, b, c, col)
		K:tri(a, c, b, sh(col, -0.06))
	end
	local cw = "#fbf6ea"
	local function L(p, r, t)
		return p:Lerp(r, t)
	end
	local t, m, e, belly = V(0, 44, -4.5), V(0, 9, -4.5), V(0, 8.7, 12), V(0.9, 0, 0)
	local cuts = { 0, 0.3, 0.62, 1 }
	for i = 1, 3 do
		local a0, a1 = L(m, t, cuts[i]), L(m, t, cuts[i + 1])
		local b0, b1 = L(e, t, cuts[i]) + belly * (if i == 1 then 0 else 1), L(e, t, cuts[i + 1]) + belly * (if i == 3 then 0 else 1)
		local col = if i == 2 then "#ee8833" else cw
		sail(a0, b0, b1, col)
		if i < 3 then
			sail(a0, b1, a1, col)
		end
	end
	sail(V(0, 5, -17), V(1.2, 6.4, -5.8), V(0, 38, -5.4), cw)
	K:color(C.dark)
	beam(K, V(0, 4.6, -17.4), V(0, 45, -5), 0.14, 0.14, "fk")
	beam(K, V(0, 4, 15), V(0, 45.6, -5), 0.14, 0.14, "fk")
	for _, s in { -1, 1 } do
		beam(K, V(s * 4.6, 3.6, -4), V(s * 2.9, 31.1, -5), 0.14, 0.14, "fk")
		beam(K, V(s * 2.9, 31.1, -5), V(0, 45, -5), 0.14, 0.14, "fk")
	end
end, BOAT_TINTS)

def("HB_Skiff", 7, 18, 7, function(K)
	hull(K, {
		{ -8.6, 0.05, 0.8, 0.2, 3.2, 0.9 },
		{ -5.4, 0.8, -0.8, 1.9, 2.8, 2.7 },
		{ -0.6, 1.7, -1, 2.7, 2.4, 3.3 },
		{ 7, 1.9, -1, 2.7, 2.3, 3.3 },
	}, { low = C.white, stripe = C.white, deck = "#d9c9a8", wy = 0.4, stripeH = 0.5, well = 1.5, rim = 0.4 })
	K:color("#f7f3ea"):box(0, 0.9, 0.6, 2.4, 3, 1.6, { taper = { 0.9, 0.8 } })
	K:color("#8fc3d6"):box(0, 3.9, 0.2, 2.6, 1.4, 0.2, { taper = { 0.8, 1 }, shift = { 0, 0.5 } })
	K:color(C.dark):wheel(0, 3.6, 1.7, 0.6, 0.2, 6)
	K:color(C.woodL):box(0, 0.9, 3.8, 4.8, 1.2, 1.3, { top = C.wood })
	K:box(0, 0.9, -3.6, 4, 1.2, 1.3, { top = C.wood })
	K:color(C.steel)
	for _, s in { -1, 1 } do
		K:box(s * 1.8, 1, 0.2, 0.2, 5.6, 0.2, { skip = "t" })
		K:box(s * 1.8, 1, 3, 0.2, 5.6, 0.2, { skip = "t" })
	end
	K:color("#f3c03b"):box(0, 6.5, 1.6, 4.6, 0.35, 4.4, { bottom = true })
	K:color(C.dark):box(0, 1.6, 7.7, 1.5, 2.2, 1.7, { taper = 0.8, bottom = true })
	K:color(C.metal):box(0, -1.8, 7.8, 0.6, 3.4, 0.9, { bottom = true })
end, BOAT_TINTS)

local function plankDeck(K, x, z, w, d, y, step, c1, c2, alongX)
	if alongX then
		local n = math.floor(w / step + 0.5)
		for i = 0, n - 1 do
			flat(K, x - w / 2 + w * (i + 0.5) / n, y, z, w / n, d, if i % 2 == 0 then c1 else c2)
		end
	else
		local n = math.floor(d / step + 0.5)
		for i = 0, n - 1 do
			flat(K, x, y, z - d / 2 + d * (i + 0.5) / n, w, d / n, if i % 2 == 0 then c1 else c2)
		end
	end
end

def("HB_Pier", 24, 160, 6, function(K)
	K:layer("trim"):color("#8f6843"):box(0, 2.8, 0, 24, 1.2, 160, { bottom = true, skip = "t" })
	plankDeck(K, 0, 0, 24, 160, 4, 4, "#c4915f", "#b7834f")
	for _, s in { -1, 1 } do
		K:color("#8f6843"):box(s * 11.4, 4, 0, 1.2, 0.8, 160)
		K:color("#7a5638"):box(s * 7, 1.6, 0, 1.4, 1.2, 158, { bottom = true })
	end
	for i = 0, 8 do
		local z = -76 + i * 19
		for _, s in { -1, 1 } do
			K:color("#7a5638"):cyl(s * 11.2, -24, z, 1.2, 30, 7, { skip = "" })
			K:color(C.white):cyl(s * 11.2, 5.1, z, 1.3, 1, 7, { bottom = true })
			K:color("#7a5638")
			if i < 8 and i % 2 == 0 then
				beam(K, V(s * 11.2, -9, z), V(s * 11.2, 2.4, z + 19), 0.8, 0.8, "fk")
			end
		end
		K:box(0, 0.4, z, 22, 1.4, 1.4, { bottom = true })
		beam(K, V(-11, -10, z), V(11, 1, z), 0.8, 0.8, "fk")
	end
	for _, z in { -38, 38 } do
		for _, x in { 12.4 } do
			K:color(C.steel):box(x, -8, z - 1.2, 0.4, 14, 0.4)
			K:box(x, -8, z + 1.2, 0.4, 14, 0.4)
			for i = 0, 5 do
				K:box(x, -7 + i * 2, z, 0.35, 0.35, 2.4, { bottom = true, skip = "fk" })
			end
		end
	end
	for i, p in { { -9.6, -50 }, { 9.6, 0 }, { -9.6, 57 } } do
		K:color(C.woodL):box(p[1], 4, p[2], 3, 1.8, 4.4, { yaw = i * 7, top = C.wood })
		disc(K, p[1], 4.3, p[2] + 6, 1.5, 7, "#e9dfc6")
	end
end)

def("HB_Jetty", 60, 120, 9, function(K) -- shore end is the front (-Z)
	K:layer("trim")
	local c1, c2 = "#d3b48a", "#c7a679"
	local function pontoon(x, z, w, d, along)
		K:color("#e8e2d4"):box(x, -1.4, z, w, 3, d, { bottom = true, skip = "t" })
		K:color("#4f7f8e"):box(x, 0.7, z, w + 0.5, 0.6, d + 0.5, { bottom = true })
		plankDeck(K, x, z, w - 0.8, d - 0.8, 1.75, 5, c1, c2, along)
		K:color("#e8e2d4")
		rim(K, x, z, w, d, 1.6, 0.35, 0.5, "#e8e2d4")
	end
	pontoon(0, 6, 9, 106)
	for i, z in { -26, 6, 38 } do
		for _, s in { -1, 1 } do
			pontoon(s * 17, z, 24, 5, true)
			K:color("#f3f1ea"):cyl(s * 28, -20, z, 1, 28, 7, { noTop = true })
			K:color("#2f73bd"):cyl(s * 28, 8, z, 1.15, 1.2, 7, { r2 = 0.2, bottom = true })
			for _, u in { 11, 23 } do
				for _, k in { -1, 1 } do
					K:color(C.dark):box(s * u, 1.9, z + k * 1.9, 1.5, 0.5, 0.4)
				end
			end
			K:color("#f3f1ea"):box(s * 5.4, 1.8, z, 1, 3.2, 1)
			K:color("#2f73bd"):box(s * 5.4, 5, z, 1.3, 0.6, 1.3, { bottom = true })
		end
	end
	pontoon(0, 56, 36, 6, true)
	for _, s in { -1, 1 } do
		K:color("#f3f1ea"):cyl(s * 16, -20, 57, 1, 28, 7, { noTop = true })
		K:color("#2f73bd"):cyl(s * 16, 8, 57, 1.15, 1.2, 7, { r2 = 0.2, bottom = true })
	end
	-- life ring post and gangway to the shore
	K:color(C.white):box(0, 1.8, 57, 0.6, 5, 0.6)
	for i = 1, 8 do
		local a, b = i / 8 * 2 * pi, (i + 1) / 8 * 2 * pi
		K:color(if i % 2 == 0 then C.red else C.white)
		beam(K, V(cos(a) * 1.1, 5.4 + sin(a) * 1.1, 56.5), V(cos(b) * 1.1, 5.4 + sin(b) * 1.1, 56.5), 0.5, 0.5, "fk")
	end
	K:color(C.steel)
	beam(K, V(0, 3.6, -59.4), V(0, 1.9, -44), 7, 0.5)
	for _, s in { -1, 1 } do
		fence(K, V(s * 3.3, 3.8, -59), V(s * 3.3, 2.1, -44.4), 3, 5, "#2f73bd", 2, 0.35)
	end
	K:color(C.concM):box(0, -4, -59.4, 10, 7.8, 1.6)
end)

def("HB_Lighthouse", 40, 40, 100, function(K)
	K:layer("trim")
	K:color("#9c917f"):cyl(0, -4, 0, 20, 6, 10, { r2 = 18.6 })
	for i, r in { { -15, -11, 5 }, { 14, 12, 5.6 }, { -13, 13, 4.6 }, { 17, -3, 3.8 }, { -17, 2, 3.6 } } do
		K:color(if i % 2 == 0 then "#8b8172" else "#a79c89"):blob(r[1], 1, r[2], r[3], r[3] * 0.8, r[3], i + 1, 0.2)
	end
	K:color(C.conc):cyl(0, 2, 0, 13, 1.6, 8, { r2 = 12.4 })
	-- tower in five bands
	local r0, r1, y0, h = 9, 5.6, 3.6, 70
	for i = 0, 4 do
		local a, b = i / 5, (i + 1) / 5
		K:color(if i % 2 == 0 then C.white else "#d5453a")
		K:cyl(0, y0 + h * a, 0, r0 + (r1 - r0) * a, h / 5, 8, { r2 = r0 + (r1 - r0) * b, noTop = true })
	end
	K:color("#d5453a"):cyl(0, y0, 0, 9.8, 2.4, 8)
	door(K, "f", 0, 6, -8, "#24395e", C.white, 4.4, 8)
	K:color(C.concM)
	for i = 0, 2 do
		K:box(0, 2, -9.6 - i * 1.5, 7, 4 - i * 1.3, 1.6)
	end
	K:color("#d5453a"):box(0, 14.8, -8.8, 7, 0.8, 2.6, { bottom = true })
	for i, y in { 26, 41, 56 } do
		local r = (r0 + (r1 - r0) * ((y - y0) / h)) * 0.924
		win(K, if i == 2 then "r" else "f", 0, y, 2.4, 4.6, if i == 2 then r + 0.1 else -r - 0.1, { frame = "#24395e", t = 0.6 })
		win(K, if i == 2 then "l" else "k", 0, y + 6, 2.4, 4.6, if i == 2 then -r else r, { frame = "#24395e", t = 0.6 })
	end
	-- gallery and lantern
	K:color(C.white):cyl(0, 70.6, 0, 5.8, 3, 8, { r2 = 8, bottom = true })
	K:color("#24395e"):cyl(0, 73.6, 0, 8.6, 1.2, 8, { bottom = true })
	for i = 1, 8 do
		local a, b = (i - 0.5) / 8 * 2 * pi, (i + 0.5) / 8 * 2 * pi
		local p, q = V(cos(a) * 8, 74.8, sin(a) * 8), V(cos(b) * 8, 74.8, sin(b) * 8)
		K:color("#24395e"):box(p.X, 74.8, p.Z, 0.5, 3.6, 0.5)
		beam(K, p + V(0, 3.4, 0), q + V(0, 3.4, 0), 0.5, 0.5, "fk")
		beam(K, p + V(0, 1.8, 0), q + V(0, 1.8, 0), 0.35, 0.35, "fk")
		K:box(cos(a) * 4.9, 77, sin(a) * 4.9, 0.6, 9, 0.6, { yaw = -math.deg(a), skip = "t" })
	end
	K:color(C.white):cyl(0, 74.8, 0, 5.4, 2.4, 8)
	K:color("#d5453a"):cyl(0, 86, 0, 6.6, 1, 8, { bottom = true })
	K:cyl(0, 87, 0, 6.4, 3.4, 8, { r2 = 4.2, noTop = true })
	K:cyl(0, 90.4, 0, 4.2, 3, 8, { r2 = 1.4 })
	K:color(C.gold):cyl(0, 93.4, 0, 0.9, 1.8, 6, { r2 = 0.7 })
	K:cyl(0, 95.2, 0, 0.3, 4.6, 5, { r2 = 0.05 })
	K:layer("night"):color("#ffe9a8")
	K:cyl(0, 77.2, 0, 4.5, 8.8, 8, { noTop = true })
	-- keeper's cottage
	K:layer("trim"):color(C.white):box(11.4, 2, 5, 11, 8, 14, { skip = "t" })
	K:tri(V(16.9, 10, -2), V(5.9, 10, -2), V(11.4, 15, -2))
	K:tri(V(5.9, 10, 12), V(16.9, 10, 12), V(11.4, 15, 12))
	K:color("#d5453a"):gable(11.4, 9.4, 5, 16, 5.8, 13.4, { yaw = 90, thick = 0.9, soffit = "#a5372e" })
	K:color(C.white):box(14, 12, 9, 2, 6, 2)
	door(K, "f", 12, 2, -2, "#24395e", "#d8c8a6", 3.6, 7)
	win(K, "r", 1.4, 5, 3.4, 3.2, 16.9, { frame = "#24395e", f = 0.5 })
	win(K, "r", 8.6, 5, 3.4, 3.2, 16.9, { frame = "#24395e", f = 0.5 })
	win(K, "k", 11.4, 5, 4, 3.2, 12, { frame = "#24395e", f = 0.5 })
end)

def("HB_FishMarket", 120, 70, 30, function(K)
	slab(K, 120, 70, "#b9a98d")
	local z0, z1, wy = -10, 31, 15
	local zc, d = (z0 + z1) / 2, z1 - z0
	local tl = "#2b7f8c"
	K:layer("paint"):color("#ffffff"):box(0, 0.4, zc, 108, wy - 0.4, d, { skip = "t" })
	-- gable ends and roof with a raised monitor
	for _, s in { -1, 1 } do
		sq(K, s, V(s * 54, wy, z0), V(s * 54, wy, z1), V(s * 54, wy + 8, zc + 4), V(s * 54, wy + 8, zc - 4))
	end
	K:layer("trim")
	K:color(tl):gable(0, wy - 0.8, zc, 113, 10, d + 7, { thick = 1.4, soffit = "#1f616c" })
	K:color("#f5f0e4"):box(0, 20, zc, 84, 6, 14)
	K:color(tl):gable(0, 25.6, zc, 88, 3.6, 18, { thick = 1, soffit = "#1f616c", gable = "#f5f0e4", inset = 2 })
	for i = 0, 6 do
		win(K, "f", -36 + i * 12, 22.4, 8, 2.6, zc - 7, { frame = C.white, f = 0.4 })
		win(K, "k", -36 + i * 12, 22.4, 8, 2.6, zc + 7, { frame = C.white, f = 0.4 })
	end
	K:color(C.concM):box(0, 0, zc, 109.4, 2.6, d + 1.4, { skip = "t" })
	rim(K, 0, zc, 109.4, d + 1.4, 2.6, 0.4, 0.7, C.conc)
	-- six stalls with awnings, ice counters and fish crates
	local aw = { C.red, tl, C.yellow, C.red, tl, C.yellow }
	local fish = { "#e98a6a", "#8fb4c4", "#d9736a", "#c7d3d6", "#e5a54a" }
	for i = 0, 5 do
		local x = -45 + i * 18
		K:color(C.dark):box(x, 3, z0 - 0.4, 14.4, 9.4, 0.8, { skip = "k" })
		pan(K, "f", x, 3.2, 13.4, 9, z0 - 0.8, 0.12, "#3a4a4e")
		for k = 0, 5 do
			local x0, x1 = x - 8.1 + k * 2.7, x - 5.4 + k * 2.7
			local c = if k % 2 == 0 then aw[i + 1] else C.white
			K:quad(V(x1, 9.6, z0 - 9), V(x0, 9.6, z0 - 9), V(x0, 13, z0 - 0.8), V(x1, 13, z0 - 0.8), c)
			K:quad(V(x1, 8.2, z0 - 9), V(x0, 8.2, z0 - 9), V(x0, 9.6, z0 - 9), V(x1, 9.6, z0 - 9), sh(c, -0.1))
			K:quad(V(x0, 9.5, z0 - 8.9), V(x1, 9.5, z0 - 8.9), V(x1, 12.8, z0 - 0.8), V(x0, 12.8, z0 - 0.8), sh(c, -0.3))
		end
		K:color(C.woodL):box(x, 0.4, z0 - 4.4, 13.6, 3, 5, { taper = { 1, 0.9 } })
		K:at(CF(x, 3.4, z0 - 4.6) * CFrame.Angles(rad(-12), 0, 0), function()
			K:color("#e4f2f6"):box(0, 0.1, 0, 13.4, 0.8, 5)
			for k = 0, 3 do
				K:color(fish[(i + k) % 5 + 1])
				for n = 0, 1 do
					K:box(-4.8 + k * 3.2, 0.9, -1.2 + n * 2.3, 2.4, 0.5, 1, { taper = { 0.6, 0.5 }, yaw = 90 * 0 + n * 14 - 6 })
				end
			end
		end)
		K:color(C.white):box(x - 8.8 + 0, 0.4, z0 - 8.4, 0.7, 9, 0.7, { skip = "t" })
	end
	K:color(C.white):box(53.6, 0.4, z0 - 8.4, 0.7, 9, 0.7, { skip = "t" })
	-- big sign with a fish on the ridge
	K:color(C.metal)
	for _, x in { -24, 24 } do
		K:box(x, 16, z0 - 1, 1, 7, 1)
	end
	K:sign("FISH MARKET", 0, 20.6, z0 - 2, 56, 6.4, "f", { ink = "#ffffff", board = "#1f616c" })
	local fc, fl = "#f08a4b", "#fbd9a5"
	K:at(CF(40, 19, z0 - 2), function()
		K:color(fc)
		exZ(K, { { -7, 4 }, { -4, 1.2 }, { 2, 0.6 }, { 6, 2.6 }, { 7.6, 4.4 }, { 6, 6.2 }, { 2, 7.8 }, { -4, 6.8 } }, -1, 1)
		exZ(K, { { -6.4, 4 }, { -11, 0.6 }, { -10, 4 }, { -11, 7.4 } }, -0.6, 0.6)
		K:color(sh(fc, -0.15))
		exZ(K, { { -3, 6.8 }, { 2.4, 7.4 }, { -1.6, 10 } }, -0.5, 0.5)
		K:color(fl)
		exZ(K, { { -1, 1.6 }, { 4, 1.8 }, { 5, 3 }, { -2, 3 } }, -1.25, 1.25)
		pan(K, "f", 5, 4.6, 1.3, 1.3, -1, 0.2, C.white)
		pan(K, "f", 5.2, 4.8, 0.7, 0.7, -1, 0.35, C.tyre)
		pan(K, "k", 5, 4.6, 1.3, 1.3, 1, 0.2, C.white)
		pan(K, "k", 5.2, 4.8, 0.7, 0.7, 1, 0.35, C.tyre)
	end)
	K:color(C.metal):box(40, 15, z0 - 2, 1, 5, 1)
	-- sides and back
	for _, s in { "l", "r" } do
		local wall = if s == "l" then -54 else 54
		for i = 0, 2 do
			win(K, s, z0 + 8 + i * 12.4, 5, 7, 6, wall, { frame = C.white, sill = C.concM, cols = 2, rows = 2 })
		end
	end
	for i = 0, 2 do
		roller(K, "k", -38 + i * 20, 0.5, 12, 11, z1, tl)
	end
	door(K, "k", 20, 0.5, z1, tl)
	for i = 0, 1 do
		win(K, "k", 31 + i * 13, 5, 8, 6, z1, { frame = C.white, sill = C.concM, cols = 2, rows = 2 })
	end
	for i, p in { { 55.4, -22 }, { 55.4, -27.4 }, { -55, -25 }, { -55.4, -30.4 }, { 50, -30 } } do
		K:color(({ "#4f9aa8", C.woodL, C.woodL, "#4f9aa8", C.orange })[i]):box(p[1], 0.4, p[2], 4.4, 2.2, 4, { yaw = i * 11, top = "#e4f2f6" })
		if i % 2 == 1 then
			K:color(C.woodL):box(p[1], 2.6, p[2], 4.2, 2.2, 3.8, { yaw = i * 17, top = "#e4f2f6" })
		end
	end
	vent(K, -48, 20, zc + 10, 1.4, 5)
	vent(K, 48, 20, zc + 10, 1.4, 5)
end, { "#f1e4c6", "#e6b97e", "#b9d3d3", "#e7a08a", "#dfe3d2" })

-- AIRPORT -----------------------------------------------------------------------------------------------------------

-- Window band made of panes on a wall (lit layer).
local function band(K, side, u0, u1, y, h, wall, n, gap, out, col)
	K:layer("lit")
	local w = (u1 - u0) / n
	for i = 0, n - 1 do
		pan(K, side, u0 + w * (i + 0.5), y, w - gap, h, wall, out or 0.3, col or WARM[(i * 3 + math.floor(y)) % 4 + 1])
	end
	K:layer("trim")
end

def("AP_Terminal", 260, 100, 44, function(K) -- landside is the front, gates at the back
	slab(K, 260, 100, C.conc)
	flat(K, 0, 0.55, -42, 256, 14, C.asph)
	for i = 0, 12 do
		flat(K, -114 + i * 19, 0.7, -42, 8, 0.8, C.white)
	end
	local bl, bd = "#1f6f93", "#f5f0e4"
	-- low wings
	local z0, z1 = -22, 40
	local zc, d = (z0 + z1) / 2, z1 - z0
	for _, s in { -1, 1 } do
		local x = s * 88
		K:layer("paint"):color("#ffffff"):box(x, 0.4, zc, 76, 21.6, d, { skip = "t" })
		K:layer("trim")
		flat(K, x, 22, zc, 76, d, C.concM)
		rim(K, x, zc, 79, d + 3, 21, 2.6, 2, bl, true)
		K:color(C.concD):box(x, 0, zc, 77, 2, d + 1, { skip = "t" })
		rim(K, x, zc, 77, d + 1, 2, 0.4, 0.6, C.concM)
		local u0, u1 = x - 35, x + 35
		wbox(K, "f", x, 3, 71, 7.4, z0, 0.3, C.dark)
		wbox(K, "f", x, 12.4, 71, 6.4, z0, 0.3, C.dark)
		wbox(K, "k", x, 12.4, 71, 6.4, z1, 0.3, C.dark)
		band(K, "f", u0, u1, 3.4, 6.6, z0, 7, 1, 0.6)
		band(K, "f", u0, u1, 12.8, 5.6, z0, 7, 1, 0.6)
		band(K, "k", u0, u1, 12.8, 5.6, z1, 7, 1, 0.6)
		local side, wall = if s < 0 then "l" else "r", s * 126
		wbox(K, side, zc, 12.4, 55, 6.4, wall, 0.3, C.dark)
		band(K, side, zc - 27, zc + 27, 12.8, 5.6, wall, 5, 1, 0.6)
		for i = 0, 2 do
			roller(K, "k", x - 24 + i * 24, 0.5, 13, 9.4, z1, "#d8d2c4")
		end
		for i = 0, 2 do
			ac(K, x - 22 + i * 22, 22, 18, 1.7, if i == 1 then 90 else 0)
		end
		K:color(C.white):box(x, 22, -4, 40, 3, 14)
		K:layer("lit"):color("#fff0cf"):box(x, 25, -4, 38, 1.6, 12, { taper = { 0.94, 0.4 } })
		K:layer("trim")
	end
	-- central hall: swept roof on tall white columns, all glass
	K:color(C.concD):box(0, 0, 8, 104, 3, 70)
	K:color("#cfd6d6"):box(0, 3, 8, 100, 24, 66, { skip = "t" })
	local roof = { { -40, 37 }, { -20, 33 }, { 2, 32 }, { 26, 35 }, { 46, 40 } }
	for i = 1, #roof - 1 do
		local a, b = roof[i], roof[i + 1]
		local tl, tr, bl2, br = V(-60, a[2], a[1]), V(60, a[2], a[1]), V(-60, b[2], b[1]), V(60, b[2], b[1])
		local up = V(0, 2.4, 0)
		K:quad(tl + up, bl2 + up, br + up, tr + up, sh(bl, i * 0.04))
		K:quad(tr, br, bl2, tl, "#dcd6c8")
		for r = -2, 2 do
			K:color(bd)
			beam(K, V(r * 25, a[2] + 2.6, a[1]), V(r * 25, b[2] + 2.6, b[1]), 2, 1.2)
		end
		K:quad(tl, bl2, bl2 + up, tl + up, bd)
		K:quad(br, tr, tr + up, br + up, bd)
		-- walls under the roof
		local za, zb = math.max(a[1], -25), math.min(b[1], 41)
		if zb > za then
			local function hy(z)
				return a[2] + (b[2] - a[2]) * (z - a[1]) / (b[1] - a[1])
			end
			sq(K, -1, V(-50, 27, za), V(-50, 27, zb), V(-50, hy(zb), zb), V(-50, hy(za), za), "#cfd6d6")
			sq(K, 1, V(50, 27, za), V(50, 27, zb), V(50, hy(zb), zb), V(50, hy(za), za), "#cfd6d6")
		end
	end
	local f, k = roof[1], roof[#roof]
	K:quad(V(60, f[2], f[1]), V(-60, f[2], f[1]), V(-60, f[2] + 2.4, f[1]), V(60, f[2] + 2.4, f[1]), bd)
	K:quad(V(-60, k[2], k[1]), V(60, k[2], k[1]), V(60, k[2] + 2.4, k[1]), V(-60, k[2] + 2.4, k[1]), bd)
	K:quad(V(50, 27, -25), V(-50, 27, -25), V(-50, 34, -25), V(50, 34, -25), "#cfd6d6")
	K:quad(V(-50, 27, 41), V(50, 27, 41), V(50, 38.7, 41), V(-50, 38.7, 41), "#cfd6d6")
	band(K, "f", -48, 48, 13.5, 18.5, -25, 8, 1.4, 0.5)
	band(K, "f", -48, 48, 3.6, 8, -25, 8, 1.4, 0.5)
	band(K, "k", -48, 48, 13.5, 22, 41, 8, 1.4, 0.5)
	wbox(K, "f", 0, 12, 101, 1.6, -25, 1.2, bl)
	for i = 0, 4 do
		local x = -48 + i * 24
		K:color(C.white):cyl(x, 0.4, -35, 1.3, 35, 8, { noTop = true })
		beam(K, V(x, 24, -35), V(x, 32.6, -26), 1.2, 1.2, "fk")
	end
	for _, x in { -24, 0, 24 } do
		door(K, "f", x - 3.1, 3, -25.4, C.glass, C.white, 5.4, 8.6)
		door(K, "f", x + 3.1, 3, -25.4, C.glass, C.white, 5.4, 8.6)
		K:color(C.concM):box(x, 0, -28, 16, 2.2, 5)
		K:color(C.concM):box(x, 0, -31, 16, 1.2, 1.6)
	end
	K:sign("VERANO INTERNATIONAL", 0, 42.4, -39, 96, 7, "f", { ink = "#ffffff", board = "#1b4560" })
	K:sign("DEPARTURES", -88, 26.4, -24, 40, 4, "f", { ink = "#ffffff", board = "#1f6f93" })
	K:sign("ARRIVALS", 88, 26.4, -24, 40, 4, "f", { ink = "#ffffff", board = "#1f6f93" })
	K:sign("VERANO", 0, 45.8, 45.6, 46, 6.4, "k", { ink = "#ffffff", board = "#1b4560" })
	K:color(C.metal)
	for _, x in { -34, 0, 34 } do
		K:box(x, 37, -38, 0.8, 3, 0.8)
		K:box(x * 0.6, 42, 44.6, 0.8, 2.4, 0.8)
	end
	-- covered kerb along both wings
	for _, s in { -1, 1 } do
		K:color(C.white):box(s * 92, 11, -28, 66, 1, 11, { bottom = true })
		for i = 0, 3 do
			K:color(bl):box(s * 92 - 27 + i * 18, 0.4, -32, 1, 10.6, 1, { skip = "t" })
		end
	end
	-- three jet bridges
	for _, x in { -84, 0, 84 } do
		K:color(C.white):box(x, 9, 43, 8, 9, 8, { bottom = true })
		K:color(bl):box(x, 18, 43, 9, 1, 9, { bottom = true })
		K:color(C.metal):cyl(x, 0.4, 44, 1.6, 8.6, 8)
	end
	for i, p in { { -108, 45, 0 }, { -58, 45, 90 }, { 60, 45, 90 } } do
		K:color(C.yellow):box(p[1], 1, p[2], 7, 2.2, 3.6, { bottom = true })
		K:color(C.dark):box(p[1] + 2, 3.2, p[2], 1.6, 1.8, 3)
		K:color(({ C.red, C.blue, C.orange })[i]):box(p[1] - 1.4, 3.2, p[2], 3, 1.6, 2.6)
	end
	for i = 0, 5 do
		local x = -115 + i * 46
		K:color("#d8c8a6"):box(x, 0.4, -33, 9, 2, 3, { top = C.soil })
		K:color(C.leaf):blob(x - 2, 3, -33, 2.4, 1.7, 1.6, i)
		K:color(C.leafL):blob(x + 2, 3, -33, 2.4, 1.6, 1.6, i + 6)
	end
end, { "#f3ead8", "#e4ddd0", "#d9e3e6", "#ecd9bd" })

def("AP_Hangar", 150, 120, 46, function(K)
	slab(K, 150, 120, C.concM)
	flat(K, 0, 0.55, -49, 120, 20, "#8f8879")
	flat(K, 0, 0.7, -49, 1, 20, C.yellow)
	local z0, z1, y, w = -34, 54, 16, 124
	local zc, d = (z0 + z1) / 2, z1 - z0
	-- shell: side and back walls, open front you can walk into
	K:layer("paint"):color("#ffffff")
	for _, s in { -1, 1 } do
		K:box(s * (w / 2 - 1.5), 0.4, zc, 3, y - 0.4, d)
	end
	K:box(0, 0.4, z1 - 1.5, w, y - 0.4, 3)
	barrelEnd(K, 0, z1, w, y, 26, 10, 1)
	barrelEnd(K, 0, z1 - 1.5, w, y, 26, 10, -1)
	K:layer("trim")
	barrel(K, 0, z0 - 1.5, z1 + 1.5, w, y, 26, 10, "#8f9da1", 1.6)
	for i = 0, 3 do
		barrel(K, 0, z0 + 8 + i * 22, z0 + 10.4 + i * 22, w + 3.2, y, 27.6, 10, "#aab5b7", 0.8)
	end
	K:color("#4d5d62")
	for _, s in { -1, 1 } do
		K:box(s * (w / 2 + 0.3), 0, zc, 4.4, 3, d + 1.4)
	end
	K:box(0, 0, z1 + 0.3, w + 4, 3, 4)
	-- header over the door opening, folded door leaves at both sides
	local n = 10
	local function a(i, k)
		local t = i / n * pi
		return V(cos(t) * (w / 2 - k), y + sin(t) * (26 - k * 0.5), z0 + 1)
	end
	for i = 0, n - 1 do -- white arch band above y = 24
		local p, q = a(i, 0), a(i + 1, 0)
		if math.max(p.Y, q.Y) > 27 and math.min(p.Y, q.Y) <= 27 then
			local hi, lo = if p.Y > q.Y then p else q, if p.Y > q.Y then q else p
			local m = lo:Lerp(hi, (27 - lo.Y) / (hi.Y - lo.Y))
			local foot = V(hi.X, 27, hi.Z)
			if m.X > foot.X then
				K:tri(m, foot, hi, "#e9e2d3")
			else
				K:tri(foot, m, hi, "#e9e2d3")
			end
		end
		if math.min(p.Y, q.Y) > 27 then
			K:quad(V(p.X, 27, p.Z), V(q.X, 27, q.Z), q, p, "#e9e2d3")
			K:quad(V(q.X, 27, q.Z + 0.6), V(p.X, 27, p.Z + 0.6), p + V(0, 0, 0.6), q + V(0, 0, 0.6), "#c9c2b3")
		end
	end
	K:color(C.orange):box(0, 25.6, z0 + 0.6, 104, 2.4, 3, { bottom = true })
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			local h = 25.4 - i * 3.6
			K:color(if i % 2 == 0 then "#d8d2c4" else "#c6bfb0"):box(s * (45 + i * 6.4), 0.4, z0 + 2 - (i % 2) * 1.2, 6.8, h, 1, {})
			K:layer("lit")
			pan(K, "f", s * (45 + i * 6.4), 9, 3.6, 5, z0 + 1.5 - (i % 2) * 1.2, 0.3, WARM[i + 1])
			K:layer("trim")
		end
	end
	K:sign("AIR VERANO", 0, 33.6, z0 - 0.1, 44, 8, "f", { ink = "#1f6f93" })
	-- inside: floor, light strips, tool benches
	flat(K, 0, 0.7, zc - 2, w - 8, d - 8, "#c2baa9")
	flat(K, 0, 0.85, zc - 4, 2, d - 16, C.yellow)
	for i = 0, 2 do
		K:layer("night"):color("#fff3d6"):box(0, 38.4, -14 + i * 24, 44, 0.7, 2, { bottom = true })
	end
	K:layer("trim")
	for i, x in { -40, -26, 26, 40 } do
		K:color(if i % 2 == 0 then C.red else C.blue):box(x, 0.4, z1 - 6, 10, 4, 4)
		K:color(C.steel):box(x, 4.4, z1 - 5, 10, 3, 1.6)
	end
	K:color(C.yellow):box(-50, 0.4, 0, 6, 9, 14, { taper = { 1, 0.4 } })
	-- side offices, windows, back door
	K:layer("trim"):color("#e9e2d3"):box(68, 0.4, 12, 11, 12, 46, { top = C.concM })
	rim(K, 68, 12, 12.6, 47.6, 12, 1.4, 1, C.orange, true)
	for i = 0, 3 do
		win(K, "r", -4 + i * 11, 5, 6.4, 4.6, 73.5, { frame = C.dark, cols = 2 })
	end
	door(K, "f", 68, 0.5, -11, C.orange)
	for i = 0, 4 do
		win(K, "l", -22 + i * 16, 7, 9, 5, -w / 2, { frame = C.dark, cols = 3 })
	end
	roller(K, "k", -30, 0.5, 18, 14, z1, C.orange)
	door(K, "k", 0, 0.5, z1, C.orange)
	win(K, "k", 0, 22, 46, 7, z1, { frame = C.dark, cols = 6 })
	K:color(C.white):cyl(-68, 0.4, 30, 4, 12, 10)
	K:color(C.orange):cyl(-68, 8, 30, 4.2, 1.6, 10, { bottom = true })
	ac(K, 68, 12.4, 6, 1.2, 90)
	ac(K, 68, 12.4, 22, 1.2, 90)
end, { "#d9c9a8", "#b9c8cc", "#e4dccb", "#a9bb9f", "#c98a63" })

def("AP_Tower", 34, 34, 90, function(K)
	slab(K, 34, 34, C.conc)
	local bl = "#1f6f93"
	-- base building
	K:layer("paint"):color("#ffffff"):box(0, 0.4, 0, 28, 14, 28, { skip = "t" })
	K:layer("trim"):color(C.concD):box(0, 0, 0, 29, 2, 29, { skip = "t" })
	flat(K, 0, 14.4, 0, 28, 28, C.concM)
	rim(K, 0, 0, 30.6, 30.6, 13.6, 2.2, 1.6, bl, true)
	door(K, "f", 0, 0.5, -14, bl, C.white, 6, 8.6)
	wbox(K, "f", 0, 10.2, 10, 0.9, -14, 3, C.white)
	for _, s in { "l", "r", "k" } do
		win(K, s, 0, 5, 18, 5, if s == "l" then -14 else 14, { frame = C.dark, cols = 4 })
	end
	for _, x in { -9, 9 } do
		win(K, "f", x, 5, 5, 5, -14, { frame = C.dark, cols = 2 })
	end
	ac(K, 9, 14.4, 8.6, 1)
	-- shaft with fins
	K:layer("paint"):color("#ffffff"):cyl(0, 14, 0, 7.4, 46, 8, { r2 = 5.8, noTop = true })
	K:layer("trim"):color(bl)
	for i = 0, 3 do
		local a = i / 4 * 2 * pi
		K:box(cos(a) * 6.6, 14.4, sin(a) * 6.6, 2.4, 46, 1.6, { yaw = -math.deg(a), taper = { 0.8, 1 }, shift = { -1, 0 } })
	end
	-- neck, deck and cab
	K:color(C.white):cyl(0, 58, 0, 6, 6, 8, { r2 = 11.6, bottom = true })
	K:cyl(0, 64, 0, 13.4, 1.6, 8, { bottom = true, top = C.concM })
	for i = 1, 8 do
		local a, b = (i - 0.5) / 8 * 2 * pi, (i + 0.5) / 8 * 2 * pi
		local p, q = V(cos(a) * 12.8, 65.6, sin(a) * 12.8), V(cos(b) * 12.8, 65.6, sin(b) * 12.8)
		K:color(C.yellow):box(p.X, 65.6, p.Z, 0.5, 3.2, 0.5)
		beam(K, p + V(0, 3, 0), q + V(0, 3, 0), 0.5, 0.5, "fk")
		K:color(C.white)
		beam(K, V(cos(a) * 9.3, 68.6, sin(a) * 9.3), V(cos(a) * 11.5, 76.6, sin(a) * 11.5), 0.9, 0.9, "fk")
	end
	K:color(bl):cyl(0, 65.6, 0, 9.6, 3.2, 8, { noTop = true })
	K:color(C.white):cyl(0, 76.4, 0, 12.8, 1.8, 8, { bottom = true })
	K:color(bl):cyl(0, 78.2, 0, 11, 2, 8, { r2 = 9, top = C.concM })
	K:layer("lit"):color("#d7ecff"):cyl(0, 68.8, 0, 9.1, 7.7, 8, { r2 = 11.2, noTop = true })
	K:layer("trim"):color(C.metal):cyl(0, 80, 0, 0.8, 3, 6)
	K:color(C.orange):box(0, 83, 0, 9, 1.8, 1.4, { bottom = true, yaw = 25 })
	K:color(C.steel):cyl(-4, 80.2, 3, 0.3, 8.4, 5, { r2 = 0.12 })
	K:cyl(4.4, 80.2, 2.4, 1.5, 1.4, 8, { r2 = 0.8 })
	K:layer("night"):color("#ff4a3d"):box(-4, 88.4, 3, 0.9, 0.9, 0.9, { bottom = true })
	K:box(0, 84.8, 0, 0.9, 0.9, 0.9)
end, { "#f3ead8", "#e4ddd0", "#d9e3e6", "#ecd9bd" })

-- A wing panel on side s: root and tip are { z front, z back, y, thickness } at x0 and x1.
local function wing(K, s, x0, r, x1, t, top, under)
	local function c(x, w, z, k)
		return V(s * x, w[3] + w[4] / 2 * k, w[z])
	end
	local i, o = x0, x1
	sq(K, s, c(o, t, 1, 1), c(o, t, 2, 1), c(i, r, 2, 1), c(i, r, 1, 1), top)
	sq(K, s, c(i, r, 1, -1), c(i, r, 2, -1), c(o, t, 2, -1), c(o, t, 1, -1), under or sh(top, -0.12))
	sq(K, s, c(i, r, 1, -1), c(o, t, 1, -1), c(o, t, 1, 1), c(i, r, 1, 1), sh(top, -0.08))
	sq(K, s, c(o, t, 2, -1), c(i, r, 2, -1), c(i, r, 2, 1), c(o, t, 2, 1), sh(top, -0.08))
	sq(K, s, c(o, t, 1, -1), c(o, t, 2, -1), c(o, t, 2, 1), c(o, t, 1, 1), sh(top, -0.05))
end
-- Fuselage ring with flat sides, 8 points; strip 1 = left flat side, 3 = top, 5 = right flat, 7 = belly.
local function fuse(z, r, cy, k)
	local pts = {}
	for j = 1, 8 do
		local a = (j - 1.5) / 8 * 2 * pi
		pts[j] = V(-cos(a) * r, cy + sin(a) * r * (k or 1), z)
	end
	return pts
end

def("AP_Jet", 90, 90, 26, function(K)
	local w, g = "#f7f3ea", "#c9cdce"
	K:layer("trim")
	local rings = { fuse(-43.6, 0.5, 8), fuse(-41.6, 2.4, 8.3), fuse(-37, 4.3, 9), fuse(-30, 5.5, 9.5), fuse(20, 5.5, 9.5), fuse(33, 3.9, 10.7), fuse(43.5, 1.1, 12.2) }
	K:loft(rings, { w, w, w, w, w, g, g, g }, { caps = true })
	-- cheat line and tail sweep in the livery colour
	K:layer("paint"):color("#ffffff")
	local fx = 5.5 * cos(pi / 8)
	for _, s in { -1, 1 } do
		sq(K, s, V(s * (fx + 0.12), 7.5, -30), V(s * (fx + 0.12), 7.5, 20), V(s * (fx + 0.12), 8.5, 20), V(s * (fx + 0.12), 8.5, -30))
		wing(K, s, 43, { 11.6, 17.6, 9.9, 0.7 }, 44.8, { 14.6, 18.4, 13.6, 0.4 }, "#ffffff")
	end
	local function fin(z0, z1, y0, z2, z3, y1, t, col)
		local a, b, c, d = V(0, y0, z0), V(0, y0, z1), V(0, y1, z3), V(0, y1, z2)
		local o = V(t / 2, 0, 0)
		K:quad(a - o, b - o, c - o, d - o, col)
		K:quad(b + o, a + o, d + o, c + o, col)
		K:quad(a + o, a - o, d - o, d + o, sh(col, -0.08))
		K:quad(b - o, b + o, c + o, c - o, sh(col, -0.08))
		K:quad(d + o, d - o, c - o, c + o, col)
	end
	fin(26, 41.6, 12.6, 37.6, 43.6, 26, 1, "#ffffff")
	for _, s in { -1, 1 } do
		-- engine cowls
		K:color("#ffffff")
		pipe(K, V(s * 15, 4.9, -13.6), V(s * 15, 4.9, -5), 2.7, 8, false, 2.5)
	end
	K:layer("trim")
	for _, s in { -1, 1 } do
		wing(K, s, 4, { -12, 8, 6.6, 1.8 }, 43.4, { 11.4, 17.8, 9.8, 0.7 }, "#e3e4e0", g)
		wing(K, s, 1.4, { 31.4, 40.4, 11.8, 0.9 }, 16.4, { 38.4, 43, 12.8, 0.5 }, "#e3e4e0", g)
		K:color(C.steel)
		pipe(K, V(s * 15, 4.9, -14.4), V(s * 15, 4.9, -13.6), 2.4, 8, false, 2.7)
		pipe(K, V(s * 15, 4.9, -5), V(s * 15, 4.9, -1.6), 2.2, 8, true, 1.3)
		K:at(CF(s * 15, 4.9, -14.2) * CFrame.Angles(-pi / 2, 0, 0), function()
			disc(K, 0, 0, 0, 2.4, 8, "#2b2d31")
		end)
		K:color(C.white)
		pipe(K, V(s * 15, 4.9, -14.3), V(s * 15, 4.9, -15), 0.7, 6, false, 0.05)
		K:color("#e3e4e0"):box(s * 15, 6.6, -6.8, 0.9, 1.8, 9)
		-- main gear
		K:color(C.metal):box(s * 5.6, 1.4, 3.4, 0.8, 5, 0.8, { skip = "t" })
		for _, k in { -1.5, 1.5 } do
			K:color(C.tyre):wheel(s * 5.6, 1.35, 3.4 + k, 1.45, 2, 8)
		end
		-- doors
		sq(K, s, V(s * (fx + 0.2), 7.6, -26.4), V(s * (fx + 0.2), 7.6, -23.6), V(s * (fx + 0.2), 11.4, -23.6), V(s * (fx + 0.2), 11.4, -26.4), g)
		sq(K, s, V(s * (fx + 0.2), 7.6, 15.8), V(s * (fx + 0.2), 7.6, 18.2), V(s * (fx + 0.2), 11.4, 18.2), V(s * (fx + 0.2), 11.4, 15.8), g)
		K:sign("AIR VERANO", s * 4.72, 13.1, -12, 24, 2.3, if s < 0 then "l" else "r", { ink = "#24395e" })
	end
	K:color(C.metal):box(0, 1.2, -31, 0.7, 4, 0.7, { skip = "t" })
	K:color(C.tyre):wheel(0, 1.2, -31, 1.3, 1.8, 8)
	-- cabin windows and windscreen
	K:layer("lit")
	for _, s in { -1, 1 } do
		for i = 0, 13 do
			local z = -21.6 + i * 2.6
			sq(K, s, V(s * (fx + 0.2), 9.3, z), V(s * (fx + 0.2), 9.3, z + 1.2), V(s * (fx + 0.2), 11, z + 1.2), V(s * (fx + 0.2), 11, z), "#ffe7b0")
		end
	end
	K:layer("glass")
	local a, b = rings[2], rings[3]
	for j = 2, 4 do
		inq(K, { a[j], b[j], b[j + 1], a[j + 1] }, 0.35, 0.95, 0.06, 0.94, 0.12, C.glass)
	end
end, { "#2e9f98", "#ee8833", "#2f73bd", "#d5453a" })

def("AP_Prop", 36, 30, 10, function(K)
	local function ring(z, w, y0, y1)
		local m = (y0 + y1) / 2
		return { V(-w, m - (m - y0) * 0.4, z), V(-w * 0.9, m + (y1 - m) * 0.6, z), V(-w * 0.45, y1, z), V(w * 0.45, y1, z), V(w * 0.9, m + (y1 - m) * 0.6, z), V(w, m - (m - y0) * 0.4, z), V(w * 0.5, y0, z), V(-w * 0.5, y0, z) }
	end
	K:layer("paint"):color("#ffffff")
	K:loft({ ring(-11, 1.1, 3.2, 5.2), ring(-9.4, 1.8, 2.7, 5.9), ring(-5, 2.2, 2.4, 6.3), ring(1.6, 2.1, 2.5, 6.4), ring(13.6, 0.5, 4.4, 5.8) }, nil, { caps = true })
	K:box(0, 6, -1.8, 3.7, 1.9, 6, { taper = { 0.86, 0.6 }, shift = { 0, 0.4 } })
	local q = boxq(0, 6, -1.8, 3.7, 1.9, 6, 0.86, 0.6, 0, 0.4)
	K:layer("glass")
	inq(K, q.f, 0.06, 0.94, 0.1, 0.92, 0.12, C.glass)
	inq(K, q.l, 0.06, 0.94, 0.12, 0.9, 0.12, C.glass)
	inq(K, q.r, 0.06, 0.94, 0.12, 0.9, 0.12, C.glass)
	inq(K, q.k, 0.1, 0.9, 0.2, 0.9, 0.12, C.glass)
	K:layer("trim")
	local w = "#f7f3ea"
	for _, s in { -1, 1 } do
		wing(K, s, 0, { -4.2, 1.4, 8.3, 0.7 }, 17.6, { -3.6, 0.6, 9, 0.4 }, w)
		wing(K, s, 0, { 11, 14, 5.6, 0.4 }, 5.8, { 12, 14.2, 5.7, 0.3 }, w)
		K:color(C.steel)
		beam(K, V(s * 2, 3.6, -1.6), V(s * 9.6, 8.3, -1.6), 0.4, 0.5, "fk")
		beam(K, V(s * 1.6, 2.8, -1.4), V(s * 4, 1.2, -1.2), 0.4, 0.6)
		K:color(C.tyre):wheel(s * 4.1, 0.95, -1.2, 1.05, 0.7, 8)
		K:color(C.red):box(s * 17.3, 8.6, -1.5, 1.2, 0.8, 5, { bottom = true })
		sq(K, s, V(s * 2.36, 3.7, -8), V(s * 2.36, 3.7, 1), V(s * 2.36, 4.5, 1), V(s * 2.36, 4.5, -8), C.red)
	end
	K:color(C.red)
	exX(K, { { 9.6, 5.6 }, { 14, 5.4 }, { 14.8, 9.8 }, { 12.8, 9.8 } }, -0.25, 0.25)
	K:color(C.metal):box(0, 1, -8.6, 0.4, 2.2, 0.4, { skip = "t" })
	K:color(C.tyre):wheel(0, 0.8, -8.6, 0.85, 0.6, 8)
	-- spinner and two-blade propeller
	K:color(C.red)
	pipe(K, V(0, 4.2, -11), V(0, 4.2, -12.4), 0.8, 6, false, 0.1)
	K:color(C.dark)
	K:at(CF(0, 4.2, -11.6) * CFrame.Angles(0, 0, rad(28)), function()
		K:box(0, 0, 0, 0.6, 3.4, 0.2, { bottom = true })
		K:box(0, -3.4, 0, 0.6, 3.4, 0.2, { bottom = true })
	end)
end, { "#f3c03b", "#2f73bd", "#f3f1ea", "#2e9f98", "#ee8833" })

-- LEISURE -----------------------------------------------------------------------------------------------------------

-- Painted football pitch, long side along X, centred. s scales the markings.
local function football(K, w, d, y, n, cx, cz)
	cx, cz = cx or 0, cz or 0
	for i = 0, n - 1 do
		flat(K, cx - w / 2 + w * (i + 0.5) / n, y, cz, w / n, d, if i % 2 == 0 then "#62a846" else "#74b953")
	end
	local W, D, yy, t = w * 0.94, d * 0.9, y + 0.15, math.max(0.6, w * 0.005)
	local function box(x, z, bw, bd)
		flat(K, cx + x, yy, cz + z - bd / 2, bw + t, t, C.white)
		flat(K, cx + x, yy, cz + z + bd / 2, bw + t, t, C.white)
		flat(K, cx + x - bw / 2, yy, cz + z, t, bd, C.white)
		flat(K, cx + x + bw / 2, yy, cz + z, t, bd, C.white)
	end
	box(0, 0, W, D)
	flat(K, cx, yy, cz, t, D, C.white)
	for _, s in { -1, 1 } do
		box(s * (W / 2 - W * 0.08), 0, W * 0.16, D * 0.56)
		box(s * (W / 2 - W * 0.03), 0, W * 0.06, D * 0.27)
	end
	local r = D * 0.14
	for i = 1, 12 do
		local a, b = i / 12 * 2 * pi, (i + 1) / 12 * 2 * pi
		local p, q = V(cx + cos(a) * r, yy, cz + sin(a) * r), V(cx + cos(b) * r, yy, cz + sin(b) * r)
		local pi_, qi = V(cx + cos(a) * (r - t), yy, cz + sin(a) * (r - t)), V(cx + cos(b) * (r - t), yy, cz + sin(b) * (r - t))
		K:quad(q, p, pi_, qi, C.white)
	end
	-- goals
	local gw, gh = D * 0.13, D * 0.055 + 2
	for _, s in { -1, 1 } do
		local gx = cx + s * W / 2
		K:color(C.white)
		K:box(gx, y, cz - gw / 2, t, gh, t)
		K:box(gx, y, cz + gw / 2, t, gh, t)
		K:box(gx, y + gh - t, cz, t, t, gw, { bottom = true })
		for _, k in { -1, 1 } do
			beam(K, V(gx, y + gh - t / 2, cz + k * gw / 2), V(gx + s * gh * 0.6, y, cz + k * gw / 2), t * 0.7, t * 0.7, "fk")
		end
		K:box(gx + s * gh * 0.6, y, cz, t * 0.7, t * 0.7, gw)
	end
end

def("LS_Stadium", 460, 380, 90, function(K)
	slab(K, 460, 380, "#b7ab97")
	-- path round the pitch: rounded rectangle, points with outward normals
	local a, b, R = 120, 82, 66
	local pts = {}
	local function add(x, z, nx, nz)
		table.insert(pts, { V(x, 0, z), V(nx, 0, nz) })
	end
	local function corner(sx, sz, from)
		for i = 0, 5 do
			local t = rad(from + i * 18)
			add(sx * (a - R) + cos(t) * R, sz * (b - R) + sin(t) * R, cos(t), sin(t))
		end
	end
	corner(1, -1, -90) -- front side to right side
	corner(1, 1, 0)
	add(30, b, 0, 1)
	add(0, b, 0, 1)
	add(-30, b, 0, 1)
	corner(-1, 1, 90)
	corner(-1, -1, 180)
	add(-30, -b, 0, -1)
	add(-11, -b, 0, -1)
	add(11, -b, 0, -1)
	add(30, -b, 0, -1)
	local n = #pts
	local gate = n - 2 -- the segment between x = -11 and 11 is the way in
	local function P(i, off, y)
		local p = pts[(i - 1) % n + 1]
		return p[1] + p[2] * off + V(0, y, 0)
	end
	-- pitch and run-off
	K:layer("trim")
	local grass = {}
	for i = n, 1, -1 do
		table.insert(grass, P(i, 0, 0.6))
	end
	K:poly(grass, "#c8674a")
	football(K, 206, 130, 0.8, 12)
	-- cross-section of the stands: tier starts, rows
	local prof = {}
	local function row(o0, o1, y, y1, col)
		table.insert(prof, { o0, o1, y, y1, col })
	end
	for r = 0, 4 do
		row(1.5 + r * 6.4, 1.5 + (r + 1) * 6.4, 5 + r * 3.2, 5 + (r + 1) * 3.2, "low")
	end
	row(33.5, 38.5, 21, 30, "walk")
	for r = 0, 4 do
		row(38.5 + r * 6.2, 38.5 + (r + 1) * 6.2, 30 + r * 4.4, if r == 4 then 56 else 30 + (r + 1) * 4.4, "up")
	end
	local back = 73
	local seat = { low = { "#2f73bd", "#2a68ab" }, up = { "#ee8833", "#df7c2b" } }
	for i = 1, n do
		if i == gate then
			continue
		end
		local j = i + 1
		K:layer("trim")
		K:quad(P(i, 0, 0.4), P(j, 0, 0.4), P(j, 0, 5), P(i, 0, 5), if i % 2 == 0 then "#24395e" else "#f5f0e4") -- advert boards
		K:quad(P(i, 0, 5), P(j, 0, 5), P(j, 1.5, 5), P(i, 1.5, 5), C.white)
		for r, s in prof do
			local c
			if s[5] == "walk" then
				c = "#cfc6b5"
			elseif i % 6 == 0 then
				c = "#f5f0e4"
			else
				c = seat[s[5]][r % 2 + 1]
			end
			K:quad(P(i, s[1], s[3]), P(j, s[1], s[3]), P(j, s[2], s[3]), P(i, s[2], s[3]), c)
			K:quad(P(i, s[2], s[3]), P(j, s[2], s[3]), P(j, s[2], s[4]), P(i, s[2], s[4]), if s[5] == "walk" then "#8f8879" else sh(c, -0.22))
		end
		K:quad(P(i, 69.5, 56), P(j, 69.5, 56), P(j, back + 1, 56), P(i, back + 1, 56), C.white)
		-- outside: base, glazed belt, painted top band, fins
		K:quad(P(j, back + 2, -3), P(i, back + 2, -3), P(i, back, 13), P(j, back, 13), "#8f8879")
		K:quad(P(j, back + 1, 13), P(i, back + 1, 13), P(i, back + 1, 15), P(j, back + 1, 15), C.white)
		K:quad(P(j, back, 13), P(i, back, 13), P(i, back + 1, 13), P(j, back + 1, 13), C.white)
		K:quad(P(j, back + 1, 15), P(i, back + 1, 15), P(i, back - 1, 15), P(j, back - 1, 15), C.white)
		K:quad(P(j, back - 1, 15), P(i, back - 1, 15), P(i, back - 1, 36), P(j, back - 1, 36), "#4a4540")
		K:layer("lit")
		local q = { P(j, back - 1, 15), P(i, back - 1, 15), P(i, back - 1, 36), P(j, back - 1, 36) }
		inq(K, q, 0.1, 0.9, 0.08, 0.46, 0.4, WARM[i % 4 + 1])
		inq(K, q, 0.1, 0.9, 0.54, 0.92, 0.4, WARM[(i + 2) % 4 + 1])
		K:layer("paint")
		K:quad(P(j, back + 3, 36), P(i, back + 3, 36), P(i, back + 1, 56), P(j, back + 1, 56), "#ffffff")
		K:quad(P(j, back - 1, 36), P(i, back - 1, 36), P(i, back + 3, 36), P(j, back + 3, 36), "#c8c4be")
		K:layer("trim"):color(C.white)
		beam(K, P(i, back + 1.6, -1), P(i, back + 4, 57.5), 2, 5)
	end
	K:layer("trim"):color(C.white)
	beam(K, P(gate, back + 1.6, -1), P(gate, back + 4, 57.5), 2, 5)
	-- side walls of the way in
	for _, s in { -1, 1 } do
		local idx = if s < 0 then gate else gate + 1
		for _, r in prof do
			sq(K, -s, P(idx, r[2], 0.4), P(idx, r[1], 0.4), P(idx, r[1], r[3]), P(idx, r[2], r[3]), "#d8cfbe")
		end
		sq(K, -s, P(idx, back + 1, 0.4), P(idx, 69.5, 0.4), P(idx, 69.5, 56), P(idx, back + 1, 56), "#d8cfbe")
	end
	flat(K, 0, 0.6, -b - 50, 21, 98, "#8f8879")
	K:color(C.white):box(0, 44, -b - back - 1, 30, 16, 5, { bottom = true })
	K:color("#24395e"):box(0, 43.5, -b - 83.4, 100, 15, 2, { bottom = true })
	K:sign("VERANO ARENA", 0, 51, -b - 84.8, 94, 12, "f", { ink = "#ffffff", glow = true })
	-- roofs over the long sides, hung from a truss
	for _, s in { -1, 1 } do
		local function r(o, y, x)
			return V(x, y, s * (b + o))
		end
		for k = 0, 5 do
			local x0, x1 = -96 + k * 32, -64 + k * 32
			local function lift(x)
				return 5 * cos(x / 96 * pi / 2)
			end
			local i0, i1, o0, o1 = r(32, 66 + lift(x0), x0), r(32, 66 + lift(x1), x1), r(80, 62 + lift(x0), x0), r(80, 62 + lift(x1), x1)
			local up = V(0, 2.2, 0)
			local c = if k % 2 == 0 then "#f5f0e4" else "#e6dfcf"
			sq(K, s, i0 + up, o0 + up, o1 + up, i1 + up, c)
			sq(K, -s, i0, o0, o1, i1, "#b9b09f")
			if s < 0 then
				K:quad(i0, i1, i1 + up, i0 + up, C.orange)
				K:quad(o1, o0, o0 + up, o1 + up, C.white)
			else
				K:quad(i1, i0, i0 + up, i1 + up, C.orange)
				K:quad(o0, o1, o1 + up, o0 + up, C.white)
			end
			if k > 0 then
				K:color(C.metal)
				beam(K, r(70, 56, x0), r(66.6, 62.4 + lift(x0), x0), 1.6, 1.6, "fk")
				beam(K, r(74, 56, x0), r(78, 76 + lift(x0), x0), 1.6, 1.6)
				beam(K, r(78, 76 + lift(x0), x0), r(36, 68.4 + lift(x0), x0), 1.1, 1.1, "fk")
			end
		end
		for _, x in { -96, 96 } do
			local i0, o0, up = r(32, 66, x), r(80, 62, x), V(0, 2.2, 0)
			sq(K, if x < 0 then -1 else 1, if s < 0 then o0 else i0, if s < 0 then i0 else o0, (if s < 0 then i0 else o0) + up, (if s < 0 then o0 else i0) + up, C.white)
		end
		-- scoreboards behind the goals
		local x = s * (a + 56)
		K:color(C.dark):box(x, 52, 0, 4, 22, 46, { bottom = true })
		K:color(C.metal):box(x + s * 3, 40, -14, 2, 30, 2)
		K:box(x + s * 3, 40, 14, 2, 30, 2)
		K:sign("HOME 2 : 1 AWAY", x - s * 2.3, 64, 0, 42, 18, if s < 0 then "r" else "l", { ink = "#ffd34d", board = "#14181f", glow = true })
	end
	-- light masts in the corners
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * 196, sz * 160
			K:layer("trim"):color(C.concM):cyl(x, -2, z, 6, 6, 8)
			K:color(C.steel):cyl(x, 4, z, 2.6, 72, 8, { r2 = 1.6, noTop = true })
			K:at(CF(x, 80, z) * CFrame.Angles(0, math.atan2(x, z), 0) * CFrame.Angles(rad(-18), 0, 0), function()
				K:color(C.metal):box(0, -8, 0, 24, 16, 1.6, { bottom = true })
				K:layer("night")
				for gx = 0, 3 do
					for gy = 0, 2 do
						pan(K, "f", -8.7 + gx * 5.8, -7 + gy * 5, 4.6, 4, -0.8, 0.4, "#fff8e6")
					end
				end
				K:layer("trim")
			end)
		end
	end
	-- plaza: ticket kiosks and trees
	for _, s in { -1, 1 } do
		for i = 0, 1 do
			local x = s * (34 + i * 44)
			K:color(C.white):box(x, 0.4, -176, 14, 9, 8)
			K:color(C.orange):box(x, 9.4, -176, 17, 1.6, 11, { bottom = true })
			pan(K, "f", x, 4, 10, 3.6, -180, 0.3, C.glass)
		end
		for i = 0, 3 do
			tree(K, s * 214, 0.4, -120 + i * 80, 22, 8, i + (if s > 0 then 9 else 2))
		end
	end
end, { "#2f73bd", "#d5453a", "#f3f1ea", "#2e9f98" })

-- The rest (small leisure sites, landmarks, beach) lives in the child module so that this one stays editable.
require(script.Leisure)({
	def = def, V = V, CF = CF, C = C, WARM = WARM, sh = sh, beam = beam, pipe = pipe, exX = exX, exZ = exZ, pan = pan, wbox = wbox, win = win,
	roller = roller, door = door, boxq = boxq, inq = inq, slab = slab, flat = flat, disc = disc, rim = rim, tube = tube, parasol = parasol, tree = tree,
	pine = pine, palm = palm, fence = fence, yardFence = yardFence, rail = rail, ac = ac, vent = vent, tyre = tyre, chair = chair, sq = sq, wing = wing,
	football = football, plankDeck = plankDeck, silo = silo,
})

--@@END

local function build(name, MK)
	local K = MK.new(name)
	assert(M[name], name)(K)
	return K
end

return {
	List = List,
	build = build,
	-- Publishes the models named that are not in the kit yet; stops after `limit` seconds and says what is left.
	publish = function(names, MK, limit)
		local t0, done, left = os.clock(), {}, {}
		local kit = game.ServerStorage:FindFirstChild("Kit")
		for _, name in names do
			if kit and kit:FindFirstChild(name) then
				continue
			end
			if os.clock() - t0 > (limit or 45) then
				table.insert(left, name)
				continue
			end
			local ok, m = pcall(function()
				return build(name, MK):finish()
			end)
			if ok then
				local parts = 0
				for _, p in m:GetChildren() do
					parts += if p:IsA("MeshPart") then 1 else 0
				end
				table.insert(done, `{name} {m:GetAttribute("W")}x{m:GetAttribute("D")}x{m:GetAttribute("H")} {m:GetAttribute("Tris")} tris {parts} meshes`)
			else
				table.insert(done, `{name} FAILED {m}`)
			end
			task.wait()
		end
		return table.concat(done, "\n") .. "\nLEFT: " .. table.concat(left, ", ")
	end,
	-- Lays previews out in a row in my own folder; returns one line per model.
	show = function(names, MK, at, gap, tint)
		local folder = workspace:FindFirstChild("__Preview_Kit_Works") or Instance.new("Folder")
		folder.Name = "__Preview_Kit_Works"
		folder.Parent = workspace
		folder:ClearAllChildren()
		local x, out = 0, {}
		for i, name in names do
			local ok, err = pcall(function()
				local K = build(name, MK)
				x += K.foot[1] / 2
				local m = K:preview(at * CF(x, 0, 0))
				m.Parent = folder
				if K.tints and m:FindFirstChild("paint") then
					m.paint.Color = Color3.fromHex(K.tints[((tint or 0) + i - 1) % #K.tints + 1])
				end
				local e = m:GetExtentsSize()
				table.insert(out, `{name} x={math.floor(x)} tris={m:GetAttribute("Tris")} size={math.floor(e.X * 10) / 10} x {math.floor(e.Z * 10) / 10} x {math.floor(e.Y * 10) / 10} want={K.foot[1]}x{K.foot[2]}x{K.tall}`)
				x += K.foot[1] / 2 + (gap or 6)
			end)
			if not ok then
				table.insert(out, `{name} ERROR {err}`)
			end
			task.wait()
		end
		return table.concat(out, "\n")
	end,
}
