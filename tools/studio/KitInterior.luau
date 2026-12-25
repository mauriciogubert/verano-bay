-- KitInterior: furniture and fittings for the insides of the heist buildings, drawn with MeshKit.
--   local I = require(...KitInterior:Clone())      every function takes the kit K first; y is always the floor it stands on
-- Layers it draws in: "deco" (no collisions), "solid" (collisions), "neon", "clear" (see-through glass). A kit using it
-- starts with I.begin(MK, name). I.own(K, "door", fn) puts what fn draws into a mesh of its own, so that it can glow.
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local I = {}

I.GOLD, I.GOLD2, I.GOLD3 = "#c2923a", "#e6bf6a", "#8f6824"
I.CREAM, I.STONE, I.DARK, I.INK = "#ece4d6", "#cdc3b2", "#1f2836", "#14181f"
I.WALNUT, I.OAK = "#54351f", "#7a5230"
I.GREEN, I.NAVY, I.WINE = "#1f5a4b", "#24386a", "#7c2434"
I.STEEL, I.STEEL2 = "#8d97a5", "#c3cad3"
I.WARM = "#ffe2b4"

function I.begin(MK, name, smooth)
	local K = MK.new(name)
	K.collide = { deco = "none", clear = "none", solid = "precise" }
	K.smooth = smooth or 32
	return K
end

-- A mesh holds 20,000 triangles: bigger layers are cut into slices along the longer side ("deco", "deco_2", ...).
function I.split(K, most)
	most = most or 15000
	for _, name in table.clone(K.order) do
		local layer = K.layers[name]
		local count = #layer.faces
		if count <= most then
			continue
		end
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, p in layer.verts do
			lo, hi = lo:Min(p), hi:Max(p)
		end
		local axis = if hi.X - lo.X > hi.Z - lo.Z then "X" else "Z"
		local at = {}
		for i, f in layer.faces do
			local a, b = layer.verts[f[1]], layer.verts[f[3]]
			at[f] = a[axis] + b[axis] + i * 1e-7
		end
		table.sort(layer.faces, function(a, b)
			return at[a] < at[b]
		end)
		local parts = math.ceil(count / most)
		local all, verts = layer.faces, layer.verts
		for k = 1, parts do
			local id = if k == 1 then name else `{name}_{k}`
			local new = { name = id, verts = {}, faces = {} }
			local map = {}
			for i = math.floor(count * (k - 1) / parts) + 1, math.floor(count * k / parts) do
				local f = all[i]
				local g = { 0, 0, 0, f[4] }
				for c = 1, 3 do
					local v = f[c]
					if not map[v] then
						table.insert(new.verts, verts[v])
						map[v] = #new.verts
					end
					g[c] = map[v]
				end
				new.faces[#new.faces + 1] = g
			end
			K.layers[id] = new
			K.collide[id] = K.collide[name]
			if k > 1 then
				table.insert(K.order, id)
			end
		end
	end
	return K
end

function I.own(K, name, fn)
	local layer = K.layer
	K.layer = function(self, n)
		return layer(self, if n == "neon" or n == "clear" then n else name)
	end
	fn()
	K.layer = nil
end

local function box(K, col, x, y, z, w, h, d, o, layer)
	K:layer(layer or "deco"):color(col):box(x, y, z, w, h, d, o)
end
I.box = box
-- the same with its underside
local function hang(K, col, x, y, z, w, h, d, layer)
	K:layer(layer or "deco"):color(col):box(x, y, z, w, h, d, { bottom = true })
end
I.hang = hang
local function solid(K, col, x, y, z, w, h, d, o)
	K:layer("solid"):color(col):box(x, y, z, w, h, d, o)
end
I.solid = solid
local function neon(K, col, x, y, z, w, h, d)
	K:layer("neon"):color(col):box(x, y, z, w, h, d, { bottom = true })
end
I.neon = neon
local function glass(K, x, y, z, w, h, d, col)
	K:layer("clear"):color(col or "#cfe6f2"):box(x, y, z, w, h, d, { bottom = true })
end
I.glass = glass
local function cyl(K, col, x, y, z, r, h, n, o, layer)
	K:layer(layer or "deco"):color(col):cyl(x, y, z, r, h, n or 16, o)
end
I.cyl = cyl
local function lerp(a, b, t)
	return Color3.fromHex(a):Lerp(Color3.fromHex(b), t)
end
I.lerp = lerp

-- Round things ------------------------------------------------------------------------------------------------------

-- A flat ring lying at height y.
function I.flat(K, col, x, y, z, r1, r2, n, a0, a1, layer)
	K:layer(layer or "deco"):color(col)
	a0, a1 = rad(a0 or 0), rad(a1 or 360)
	for i = 0, n - 1 do
		local a, b = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
		local function p(r, t)
			return V(x + sin(t) * r, y, z - cos(t) * r)
		end
		if r1 < 0.01 then
			K:tri(p(0, a), p(r2, b), p(r2, a))
		else
			K:quad(p(r1, b), p(r2, b), p(r2, a), p(r1, a))
		end
	end
end

-- A hoop: radius r (its middle), w wide, h high.
function I.hoop(K, col, x, y, z, r, w, h, n, layer)
	K:layer(layer or "deco"):color(col)
	for i = 0, n - 1 do
		local a, b = i / n * 2 * pi, (i + 1) / n * 2 * pi
		local function p(rr, t, yy)
			return V(x + sin(t) * rr, yy, z - cos(t) * rr)
		end
		local o, q = r + w / 2, r - w / 2
		K:quad(p(o, b, y), p(o, a, y), p(o, a, y + h), p(o, b, y + h))
		K:quad(p(q, a, y), p(q, b, y), p(q, b, y + h), p(q, a, y + h))
		K:quad(p(q, a, y + h), p(q, b, y + h), p(o, b, y + h), p(o, a, y + h))
		K:quad(p(o, a, y), p(o, b, y), p(q, b, y), p(q, a, y))
	end
end

-- A toothed wheel lying flat, h thick, with spokes.
function I.gear(K, col, x, y, z, r, h, teeth, spokes, turn)
	local out = {}
	I.hoop(K, col, x, y, z, r * 0.86, r * 0.2, h, teeth * 2)
	for i = 0, teeth - 1 do
		local a = (i / teeth) * 360 + (turn or 0)
		K:at(CF(x, y, z) * ANG(0, rad(a), 0), function()
			K:color(col):box(0, 0, r * 1.02, r * 2.6 / teeth, h, r * 0.16, { bottom = true })
		end)
	end
	for i = 0, spokes - 1 do
		K:at(CF(x, y, z) * ANG(0, rad(i * 360 / spokes + (turn or 0)), 0), function()
			K:color(col):box(0, h * 0.15, r * 0.42, r * 0.13, h * 0.7, r * 0.72, { bottom = true })
		end)
	end
	K:color(col):cyl(x, y - h * 0.15, z, r * 0.2, h * 1.3, 14, { bottom = true })
	return out
end

-- Rooms -------------------------------------------------------------------------------------------------------------

-- Square tiles in two tones with a dark border and a gold line, x0..x1, z0..z1.
function I.tiles(K, x0, x1, z0, z1, y, step, a, b, border, line)
	local bw = 2.4
	K:layer("deco")
	local function sheet(col, ax, bx, az, bz, yy)
		K:color(col):quad(V(ax, yy, az), V(ax, yy, bz), V(bx, yy, bz), V(bx, yy, az))
	end
	sheet(border or I.DARK, x0, x1, z0, z1, y)
	sheet(line or I.GOLD, x0 + bw - 0.3, x1 - bw + 0.3, z0 + bw - 0.3, z1 - bw + 0.3, y + 0.015)
	local X0, X1, Z0, Z1 = x0 + bw, x1 - bw, z0 + bw, z1 - bw
	local nx, nz = math.max(1, math.floor((X1 - X0) / step + 0.5)), math.max(1, math.floor((Z1 - Z0) / step + 0.5))
	for i = 0, nx - 1 do
		for k = 0, nz - 1 do
			local ax, az = X0 + (X1 - X0) * i / nx, Z0 + (Z1 - Z0) * k / nz
			sheet(if (i + k) % 2 == 0 then a else b, ax, ax + (X1 - X0) / nx, az, az + (Z1 - Z0) / nz, y + 0.03)
		end
	end
end

-- Herringbone-like planks along z.
function I.planks(K, x0, x1, z0, z1, y, w, cols, seed)
	local rng = Random.new(seed or 1)
	K:layer("deco")
	local x = x0
	while x < x1 - 0.01 do
		local ww = math.min(w, x1 - x)
		local z = z0
		local first = rng:NextNumber(4, 12)
		while z < z1 - 0.01 do
			local l = math.min(first, z1 - z)
			K:color(cols[rng:NextInteger(1, #cols)]):quad(V(x, y, z), V(x, y, z + l), V(x + ww, y, z + l), V(x + ww, y, z))
			z += l
			first = rng:NextNumber(10, 16)
		end
		x += ww
	end
end

-- A dressed wall in its own frame: runs from -l/2 to l/2 along x and looks to -z, back at z = 0. Dado, framed fields,
-- fluted pilasters, cornice with a hidden light. holes = { {x0, x1}, ... } stay free up to o.free (13).
function I.wall(K, l, h, o)
	o = o or {}
	local field, dado, metal = o.field or I.GREEN, o.dado or I.DARK, o.metal or I.GOLD
	local n = o.n or math.max(1, math.floor(l / 11 + 0.5))
	local holes, free = o.holes or {}, o.free or 13
	local function blocked(a, b)
		for _, q in holes do
			if b > q[1] and a < q[2] then
				return true
			end
		end
		return false
	end
	local function run(col, y, hh, d, layer)
		-- a strip along the wall that stops at holes when it is low
		local at = -l / 2
		if y < free then
			for _, q in holes do
				if q[1] > at then
					hang(K, col, (at + q[1]) / 2, y, -d / 2, q[1] - at, hh, d, layer)
				end
				at = math.max(at, q[2])
			end
		end
		if at < l / 2 then
			hang(K, col, (at + l / 2) / 2, y, -d / 2, l / 2 - at, hh, d, layer)
		end
	end
	run(dado, 0, 3.4, 0.5)
	run(I.INK, 0, 0.8, 0.7)
	run(metal, 3.4, 0.25, 0.65)
	-- the wall behind it all
	local at = -l / 2
	for _, q in holes do
		if q[1] > at then
			hang(K, o.back or I.CREAM, (at + q[1]) / 2, 3.6, -0.1, q[1] - at, h - 3.6, 0.2)
		end
		hang(K, o.back or I.CREAM, (q[1] + q[2]) / 2, free, -0.1, q[2] - q[1], h - free, 0.2)
		at = q[2]
	end
	if at < l / 2 then
		hang(K, o.back or I.CREAM, (at + l / 2) / 2, 3.6, -0.1, l / 2 - at, h - 3.6, 0.2)
	end
	local w = l / n
	for i = 0, n do
		local x = -l / 2 + i * w
		if not blocked(x - 1, x + 1) then
			local e = if i == 0 then 0.8 elseif i == n then -0.8 else 0
			box(K, o.pilaster or I.STONE, x + e, 3.6, -0.35, 1.6, h - 5.4, 0.7)
			for f = -1, 1 do
				box(K, o.back or I.CREAM, x + e + f * 0.45, 4.4, -0.76, 0.26, h - 7.4, 0.14)
			end
			box(K, metal, x + e, h - 3, -0.5, 1.9, 0.35, 1)
			box(K, metal, x + e, h - 2.4, -0.55, 2.2, 0.5, 1.1)
		end
		if i < n then
			local c = x + w / 2
			if not blocked(c - w / 2 + 0.5, c + w / 2 - 0.5) and not o.plain then
				local fw, fh, fy = w - 3, h - 8, 4.6
				box(K, metal, c, fy, -0.15, fw, fh, 0.3)
				box(K, field, c, fy + 0.25, -0.22, fw - 0.5, fh - 0.5, 0.44)
				box(K, metal, c, fy + 0.8, -0.29, fw - 1.6, fh - 1.6, 0.58)
				box(K, field, c, fy + 0.92, -0.36, fw - 1.84, fh - 1.84, 0.72)
			end
		end
	end
	run(I.STONE, h - 1.8, 0.9, 1.1)
	run(metal, h - 0.9, 0.3, 1.5)
	run(I.CREAM, h - 0.6, 0.6, 1.9)
	run(o.glow or I.WARM, h - 0.95, 0.12, 1.9, "neon")
end

-- A coffered ceiling hanging at y (its underside), x0..x1, z0..z1: beams, recessed fields, a round lamp in each.
function I.coffers(K, x0, x1, z0, z1, y, step, o)
	o = o or {}
	local nx, nz = math.max(1, math.floor((x1 - x0) / step + 0.5)), math.max(1, math.floor((z1 - z0) / step + 0.5))
	local wx, wz = (x1 - x0) / nx, (z1 - z0) / nz
	hang(K, o.field or "#d9cfbd", (x0 + x1) / 2, y + 1.1, (z0 + z1) / 2, x1 - x0, 0.3, z1 - z0)
	for i = 0, nx do
		hang(K, o.beam or I.CREAM, x0 + i * wx, y, (z0 + z1) / 2, 1.4, 1.2, z1 - z0)
	end
	for k = 0, nz do
		hang(K, o.beam or I.CREAM, (x0 + x1) / 2, y, z0 + k * wz, x1 - x0, 1.15, 1.4)
	end
	for i = 0, nx - 1 do
		for k = 0, nz - 1 do
			local cx, cz = x0 + (i + 0.5) * wx, z0 + (k + 0.5) * wz
			if o.skip and o.skip(cx, cz) then
				continue
			end
			local m = math.min(wx, wz)
			I.hoop(K, o.metal or I.GOLD, cx, y + 0.86, cz, m * 0.2, 0.3, 0.26, 20)
			K:layer("neon"):color(o.glow or I.WARM):cyl(cx, y + 0.98, cz, m * 0.19, 0.14, 20, { bottom = true })
		end
	end
end

-- A round column: dark foot, fluted shaft, gold capital. (solid)
function I.column(K, x, y, z, h, r, o)
	o = o or {}
	local metal = o.metal or I.GOLD
	solid(K, o.foot or I.DARK, x, y, z, r * 3, 1, r * 3)
	cyl(K, metal, x, y + 1, z, r * 1.35, 0.4, 20)
	local out, n = {}, 36
	for i = 1, n do
		local a = i / n * 2 * pi
		local rr = if i % 2 == 0 then r else r * 0.9
		table.insert(out, { x + cos(a) * rr, z + sin(a) * rr })
	end
	K:layer("solid"):color(o.col or I.CREAM):cyl(x, y + 1, z, r * 0.9, h - 1, 8)
	K:layer("deco"):color(o.col or I.CREAM):prism(out, y + 1.4, y + h - 3, { noTop = true })
	cyl(K, metal, x, y + h - 3.2, z, r * 1.12, 0.4, 20, { bottom = true })
	cyl(K, metal, x, y + h - 2.6, z, r, 1.6, 20, { r2 = r * 1.6 })
	for i = 0, 7 do
		K:at(CF(x, y + h - 2.7, z) * ANG(0, i * pi / 4, 0), function()
			K:color(I.GOLD2):poly({ V(r * 0.28, 0, -r * 1.02), V(-r * 0.28, 0, -r * 1.02), V(-r * 0.4, 1.3, -r * 1.52), V(0, 1.75, -r * 1.7), V(r * 0.4, 1.3, -r * 1.52) })
		end)
	end
	hang(K, o.foot or I.DARK, x, y + h - 1, z, r * 3.4, 1, r * 3.4)
end

-- Doors of a lift in a stepped gold portal; stands at z = 0 and looks to -z. The leaves are 8 wide, 10 high.
function I.lift(K, name, o)
	o = o or {}
	local metal = o.metal or I.GOLD
	for i = 0, 2 do
		local w, h, d = 12.6 - i * 1.4, 13.2 - i * 0.9, 0.9 + i * 0.35
		local col = if i == 1 then I.INK else metal
		for _, s in { -1, 1 } do
			box(K, col, s * (w / 2 - 0.35), 0, -d / 2, 0.7, h, d)
		end
		hang(K, col, 0, h - 0.6, -d / 2, w, 0.6, d)
	end
	box(K, I.INK, 0, 10.2, -0.3, 8.6, 1.9, 0.6)
	-- the dial over the doors
	K:at(CF(0, 10.45, -0.62) * ANG(rad(-90), 0, 0), function()
		I.flat(K, metal, 0, 0, 0, 1.15, 1.45, 20, 90, 270)
		I.flat(K, I.CREAM, 0, 0.01, 0, 0, 1.15, 20, 90, 270)
		for i = 0, 6 do
			K:at(ANG(0, rad(90 - i * 30), 0), function()
				box(K, I.INK, 0, 0.01, 0.95, 0.07, 0.03, 0.26)
			end)
		end
		K:at(ANG(0, rad(o.floor or 40), 0), function()
			box(K, "#b3261e", 0, 0.04, 0.45, 0.1, 0.05, 1)
		end)
	end)
	I.own(K, name, function()
		for _, s in { -1, 1 } do
			box(K, o.leaf or "#b98f45", s * 2, 0, -0.2, 3.94, 10, 0.4)
			-- a sunburst across both leaves
			for i = 0, 6 do
				local a, b = rad(8 + i * 12.5), rad(8 + i * 12.5 + 6)
				local function p(t)
					local r = math.min(3.7 / math.max(sin(t), 0.01), 8.8 / math.max(cos(t), 0.01))
					return V(s * sin(t) * r + s * 0.05, 0.6 + cos(t) * r, -0.45)
				end
				local o0, pa, pb = V(s * 0.05, 0.6, -0.45), p(a), p(b)
				K:color(if i % 2 == 0 then I.GOLD2 else I.GOLD3)
				if s > 0 then
					K:tri(o0, pb, pa)
					K:tri(o0, pa, pb)
				else
					K:tri(o0, pa, pb)
					K:tri(o0, pb, pa)
				end
			end
			box(K, I.GOLD2, s * 3.8, 0, -0.3, 0.2, 10, 0.4)
			box(K, I.INK, s * 0.06, 0, -0.3, 0.1, 10, 0.34)
		end
		box(K, I.GOLD2, 0, 0, -0.35, 7.8, 0.4, 0.4)
	end)
	box(K, metal, 7.4, 4, -0.2, 0.9, 2, 0.4)
	neon(K, "#ffb347", 7.4, 5.2, -0.42, 0.34, 0.34, 0.08)
	neon(K, "#5a3a14", 7.4, 4.5, -0.42, 0.34, 0.34, 0.08)
end

-- Light -------------------------------------------------------------------------------------------------------------

-- Tiered hoops with glass rods hanging from the ceiling at y1 down to y0.
function I.chandelier(K, x, y0, y1, z, r, tiers, o)
	o = o or {}
	local metal = o.metal or I.GOLD
	cyl(K, metal, x, y1 - 0.5, z, r * 0.3, 0.5, 20, { bottom = true })
	for t = 0, tiers - 1 do
		local rr = r * (1 - t * 0.27)
		local y = y0 + 1.6 + (tiers - 1 - t) * -0 + t * ((y1 - y0) * 0.22)
		I.hoop(K, metal, x, y, z, rr, 0.5, 0.45, 40)
		I.hoop(K, "#fff0cf", x, y - 0.08, z, rr, 0.3, 0.1, 40, "neon")
		local n = math.floor(rr * 3.4)
		for i = 0, n - 1 do
			local a = i / n * 2 * pi
			local len = 1.5 + 0.9 * ((i * 7) % 5) / 4
			K:layer(if i % 3 == 0 then "neon" else "clear"):color(if i % 3 == 0 then "#ffe7bd" else "#ffffff")
			K:box(x + cos(a) * rr, y - len, z + sin(a) * rr, 0.16, len, 0.16, { bottom = true })
		end
		for i = 0, 3 do
			local a = (i + t * 0.5) / 4 * 2 * pi
			box(K, metal, x + cos(a) * rr, y + 0.4, z + sin(a) * rr, 0.08, y1 - y - 0.4, 0.08)
		end
	end
end

function I.floorLamp(K, x, y, z, h)
	cyl(K, I.GOLD, x, y, z, 0.9, 0.2, 16)
	cyl(K, I.GOLD, x, y + 0.2, z, 0.09, (h or 6.4) - 1.6, 8)
	K:layer("neon"):color("#ffdca6"):cyl(x, y + (h or 6.4) - 1.7, z, 1.15, 1.5, 18, { r2 = 0.75, bottom = true })
end
function I.tableLamp(K, x, y, z, col)
	cyl(K, col or I.GREEN, x, y, z, 0.32, 0.9, 12, { r2 = 0.18 })
	cyl(K, I.GOLD, x, y + 0.9, z, 0.06, 0.4, 6)
	K:layer("neon"):color("#ffdca6"):cyl(x, y + 1.2, z, 0.7, 0.8, 14, { r2 = 0.42, bottom = true })
end
-- A banker's lamp.
function I.deskLamp(K, x, y, z, yaw)
	K:at(CF(x, y, z) * ANG(0, rad(yaw or 0), 0), function()
		cyl(K, I.GOLD, 0, 0, 0, 0.45, 0.12, 14)
		cyl(K, I.GOLD, 0, 0.1, 0, 0.06, 1.1, 6)
		K:layer("deco"):color("#1f7a4d"):wheel(0, 1.25, -0.2, 0.32, 1.5, 12)
		neon(K, "#fff0c8", 0, 0.93, -0.2, 1.3, 0.06, 0.3)
	end)
end
function I.sconce(K, x, y, z)
	box(K, I.GOLD, x, y, z - 0.15, 0.5, 1.6, 0.3)
	K:layer("neon"):color("#ffe2b0"):cyl(x, y + 0.5, z - 0.7, 0.28, 1.4, 12, { r2 = 0.42, bottom = true })
	cyl(K, I.GOLD, x, y + 0.2, z - 0.7, 0.16, 0.3, 12, { r2 = 0.34, bottom = true })
end

-- Seats and tables --------------------------------------------------------------------------------------------------

local function pillow(K, col, x, y, z, w, h, d, tilt)
	K:at(CF(x, y, z) * ANG(rad(tilt or 0), 0, 0), function()
		-- a box with its long edges cut off
		local a, b, c = w / 2, d / 2, math.min(h, d) * 0.22
		local o = { { -a, -b + c }, { -a + c, -b }, { a - c, -b }, { a, -b + c }, { a, b - c }, { a - c, b }, { -a + c, b }, { -a, b - c } }
		K:layer("deco"):color(col):prism(o, 0, h * 0.75, { noTop = true, bottom = true })
		K:prism(o, h * 0.75, h, { scale = 1 - c / math.max(a, b) * 1.1 })
	end)
end
I.pillow = pillow
-- A sofa for n, facing -z.
function I.sofa(K, x, y, z, yaw, n, col, o)
	o = o or {}
	local dark = Color3.fromHex(col):Lerp(Color3.new(), 0.25)
	local w = n * 2.7 + 1.8
	K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
		solid(K, dark, 0, 0.5, 0.2, w, 1, 3.4, { bottom = true })
		solid(K, dark, 0, 1.5, 1.6, w, 2.1, 0.9)
		for _, s in { -1, 1 } do
			solid(K, dark, s * (w / 2 - 0.45), 1.5, 0.1, 0.9, 1.1, 3.2)
			K:layer("deco"):color(col):at(CF(s * (w / 2 - 0.45), 2.6, 0.1) * ANG(0, rad(90), 0), function()
				K:wheel(0, 0, 0, 0.5, 3.4, 12)
			end)
			for _, zz in { -1.2, 1.6 } do
				cyl(K, I.GOLD, s * (w / 2 - 0.6), 0, zz, 0.1, 0.5, 6, { r2 = 0.17 })
			end
		end
		for i = 0, n - 1 do
			local cx = (i - (n - 1) / 2) * 2.7
			pillow(K, col, cx, 1.5, -0.25, 2.62, 0.75, 2.7)
			pillow(K, col, cx, 2.15, 1.25, 2.6, 1.9, 0.8, 8)
		end
		if o.throw then
			pillow(K, o.throw, -w / 2 + 1.7, 2.3, 0.65, 1.5, 1.5, 0.5, 14)
			pillow(K, o.throw, w / 2 - 1.7, 2.3, 0.65, 1.5, 1.5, 0.5, 14)
		end
	end)
end
function I.armchair(K, x, y, z, yaw, col, throw)
	I.sofa(K, x, y, z, yaw, 1, col, { throw = nil })
	if throw then
		K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
			pillow(K, throw, 0, 2.3, 0.7, 1.4, 1.4, 0.5, 14)
		end)
	end
end
-- A swivel chair facing -z.
function I.officeChair(K, x, y, z, yaw, col)
	K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
		for i = 0, 4 do
			K:at(ANG(0, rad(i * 72), 0), function()
				box(K, I.STEEL, 0, 0.25, -0.65, 0.18, 0.16, 1.2)
				K:layer("deco"):color(I.INK):wheel(0, 0.16, -1.2, 0.16, 0.2, 8)
			end)
		end
		cyl(K, I.STEEL2, 0, 0.3, 0, 0.12, 1.4, 8)
		pillow(K, col, 0, 1.7, 0, 2.1, 0.5, 2.1)
		pillow(K, col, 0, 2.4, 1.05, 2, 2.6, 0.45, 8)
		for _, s in { -1, 1 } do
			hang(K, I.INK, s * 1.15, 2.7, 0.1, 0.25, 0.18, 1.3)
			box(K, I.STEEL, s * 1.15, 1.8, 0.5, 0.14, 0.95, 0.2)
		end
	end)
end
function I.chair(K, x, y, z, yaw, col, wood)
	K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
		wood = wood or I.WALNUT
		for _, s in { -1, 1 } do
			box(K, wood, s * 0.75, 0, -0.75, 0.18, 1.6, 0.18)
			box(K, wood, s * 0.75, 0, 0.8, 0.2, 4.2, 0.2)
		end
		pillow(K, col, 0, 1.6, 0, 1.8, 0.4, 1.8)
		pillow(K, col, 0, 2.5, 0.75, 1.4, 1.6, 0.25)
		hang(K, wood, 0, 4, 0.8, 1.7, 0.3, 0.22)
	end)
end
function I.stool(K, x, y, z, col)
	cyl(K, I.GOLD, x, y, z, 0.75, 0.14, 16)
	cyl(K, I.GOLD, x, y + 0.14, z, 0.12, 2.3, 8)
	I.hoop(K, I.GOLD, x, y + 0.9, z, 0.6, 0.1, 0.1, 14)
	cyl(K, col, x, y + 2.4, z, 0.8, 0.45, 18, { bottom = true })
end
function I.roundTable(K, x, y, z, r, h, top, leg)
	cyl(K, leg or I.GOLD, x, y, z, r * 0.6, 0.18, 20)
	cyl(K, leg or I.GOLD, x, y + 0.18, z, r * 0.16, h - 0.4, 12, { r2 = r * 0.1 })
	cyl(K, leg or I.GOLD, x, y + h - 0.32, z, r * 0.98, 0.12, 28, { bottom = true })
	K:layer("solid"):color(top or I.CREAM):cyl(x, y + h - 0.2, z, r, 0.2, 28, { bottom = true })
end
function I.rug(K, x, y, z, w, d, cols)
	for i, c in cols do
		local k = (i - 1) * 0.55
		K:layer("deco"):color(c):box(x, y, z, w - k * 2, 0.04 + i * 0.012, d - k * 2)
	end
	for i = 0, math.floor(w / 0.5) do
		for _, s in { -1, 1 } do
			box(K, cols[2] or cols[1], x - w / 2 + 0.2 + i * 0.5, y, z + s * (d / 2 + 0.2), 0.12, 0.05, 0.45)
		end
	end
end
function I.bench(K, x, y, z, yaw, l, col)
	K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
		for _, s in { -1, 1 } do
			box(K, I.GOLD, s * (l / 2 - 0.7), 0, 0, 0.25, 1.3, 1.5)
		end
		hang(K, I.GOLD, 0, 1.2, 0, l, 0.2, 1.7)
		pillow(K, col, 0, 1.4, 0, l, 0.5, 1.8)
		solid(K, col, 0, 0.9, 0, l - 0.6, 0.6, 1.4)
	end)
end

-- Green -------------------------------------------------------------------------------------------------------------

local function leafArc(K, len, w, lift, col)
	local n, p = 5, {}
	for i = 0, n do
		local t = i / n
		p[i] = { z = -len * t, y = lift * sin(t * pi * 0.72) * 1.2 - len * 0.35 * t * t, w = w * sin(math.max(0.12, t) * pi) ^ 0.7 * (1 - t * 0.35) }
	end
	for i = 0, n - 1 do
		local a, b = p[i], p[i + 1]
		K:color(Color3.fromHex(col):Lerp(Color3.new(1, 1, 0.6), i * 0.05))
		for _, s in { -1, 1 } do
			local A, B = V(0, a.y, a.z), V(0, b.y, b.z)
			local C, D = V(s * a.w, a.y + a.w * 0.35, a.z), V(s * b.w, b.y + b.w * 0.35, b.z)
			K:quad(A, C, D, B)
			K:quad(B, D, C, A)
		end
	end
end
-- A potted palm, h tall.
function I.palm(K, x, y, z, h, pot, seed)
	local rng = Random.new(seed or 3)
	solid(K, pot or I.DARK, x, y, z, 2.6, 2, 2.6, { taper = 1.18 })
	hang(K, I.GOLD, x, y + 1.9, z, 3.2, 0.25, 3.2)
	box(K, "#3b2a1c", x, y + 2.1, z, 2.8, 0.1, 2.8)
	for k = 0, 2 do
		local a = k * 2.1 + rng:NextNumber(0, 1)
		local tall = h * (0.42 + k * 0.1)
		local bx, bz = x + cos(a) * 0.5, z + sin(a) * 0.5
		K:layer("deco"):color("#7d6242"):cyl(bx, y + 2, bz, 0.2, tall - 2, 7, { r2 = 0.13 })
		for i = 0, 6 do
			K:at(CF(bx, y + tall, bz) * ANG(0, i / 7 * 2 * pi + a, 0) * ANG(rad(rng:NextNumber(5, 38)), 0, 0), function()
				K:layer("deco")
				leafArc(K, h * rng:NextNumber(0.34, 0.46), 0.42, 1.1, if i % 2 == 0 then "#2f7a3d" else "#418f4a")
			end)
		end
	end
end
-- A bunch of flowers standing on y.
function I.flowers(K, x, y, z, s, cols, seed)
	local rng = Random.new(seed or 5)
	cyl(K, "#e9edf2", x, y, z, 0.42 * s, 1.5 * s, 16, { r2 = 0.68 * s })
	cyl(K, I.GOLD, x, y + 1.4 * s, z, 0.7 * s, 0.12 * s, 16)
	for i = 0, 15 do
		local a = i * 2.4
		local lean, len = rad(8 + (i % 5) * 13), (1.3 + rng:NextNumber(0, 1)) * s
		K:at(CF(x, y + 1.4 * s, z) * ANG(0, a, 0) * ANG(-lean, 0, 0), function()
			box(K, "#3f7a3c", 0, 0, 0, 0.07 * s, len, 0.07 * s)
			local c = cols[i % #cols + 1]
			K:layer("deco"):color(c)
			K:blob(0, len + 0.18 * s, 0, 0.42 * s, 0.32 * s, 0.42 * s, i + 1, 0.2)
			K:color("#ffe28a"):blob(0, len + 0.45 * s, 0, 0.13 * s, 0.1 * s, 0.13 * s, 2, 0)
			if i % 2 == 0 then
				leafArc(K, 1.1 * s, 0.2 * s, 0.3 * s, "#4a8f45")
			end
		end)
	end
end

-- Walls and shelves -------------------------------------------------------------------------------------------------

-- A framed picture on a wall that looks to -z. style 1..6
function I.picture(K, x, y, z, w, h, style, frame)
	box(K, frame or I.GOLD, x, y, z - 0.2, w + 0.9, h + 0.9, 0.4)
	box(K, I.INK, x, y + 0.3, z - 0.24, w + 0.3, h + 0.3, 0.4)
	local cy = y + 0.45 + h / 2
	local function sheet(col, cx, dy, ww, hh, k)
		K:layer("deco"):color(col):box(x + cx * w, cy + dy * h - hh * h / 2, z - 0.45 - k * 0.012, ww * w, hh * h, 0.02)
	end
	local function disc(col, cx, dy, r, k, a0, a1)
		K:at(CF(x + cx * w, cy + dy * h, z - 0.47 - k * 0.012) * ANG(rad(-90), 0, 0), function()
			I.flat(K, col, 0, 0, 0, 0, r * math.min(w, h), 24, a0, a1)
		end)
	end
	if style == 1 then -- a low sun over water
		sheet("#f2a65a", 0, 0, 1, 1, 0)
		sheet("#f7c873", 0, 0.32, 1, 0.36, 1)
		disc("#fff0c2", 0.12, 0.04, 0.22, 2)
		sheet("#2b5f80", 0, -0.3, 1, 0.4, 3)
		for i = 0, 4 do
			sheet("#f7d08a", 0.12, -0.15 - i * 0.075, 0.42 - i * 0.07, 0.02, 4)
		end
		sheet("#1d3c50", -0.34, -0.12, 0.3, 0.1, 5)
	elseif style == 2 then -- blocks and a circle
		sheet("#ece2cf", 0, 0, 1, 1, 0)
		sheet("#c4502f", -0.2, 0.1, 0.42, 0.6, 1)
		sheet("#1f4a63", 0.2, -0.18, 0.4, 0.46, 2)
		disc("#e0a93b", 0.12, 0.16, 0.2, 3)
		sheet("#16181d", -0.05, -0.35, 0.8, 0.04, 4)
		sheet("#16181d", 0.38, 0, 0.03, 0.8, 4)
	elseif style == 3 then -- city at night
		sheet("#161c3d", 0, 0, 1, 1, 0)
		disc("#f3ead0", -0.28, 0.27, 0.12, 1)
		local hs = { 0.35, 0.6, 0.42, 0.74, 0.5, 0.66, 0.38, 0.55 }
		for i, hh in hs do
			sheet(if i % 2 == 0 then "#2c3a72" else "#233060", -0.44 + (i - 1) * 0.125, -0.5 + hh / 2, 0.115, hh, 2)
			for k = 1, 4 do
				sheet("#f2c45a", -0.46 + (i - 1) * 0.125 + (k % 2) * 0.04, -0.46 + hh * k / 5, 0.02, 0.03, 3)
			end
		end
	elseif style == 4 then -- rings
		sheet("#22313a", 0, 0, 1, 1, 0)
		for i, c in { "#e6bf6a", "#22313a", "#d9d2c0", "#22313a", "#b4483a" } do
			disc(c, 0, 0, 0.46 - (i - 1) * 0.09, i)
		end
	elseif style == 5 then -- a kingfisher's colours, diagonal
		sheet("#f0e8d8", 0, 0, 1, 1, 0)
		disc("#1c9ab8", -0.5, -0.5, 0.95, 1, 90, 180)
		disc("#f0e8d8", -0.5, -0.5, 0.72, 2, 90, 180)
		disc("#e0762c", -0.5, -0.5, 0.55, 3, 90, 180)
		disc("#f0e8d8", -0.5, -0.5, 0.36, 4, 90, 180)
		disc("#16324a", -0.5, -0.5, 0.24, 5, 90, 180)
	else -- hills
		sheet("#bcd6dc", 0, 0, 1, 1, 0)
		disc("#e9e2c4", 0.25, 0.25, 0.12, 1)
		sheet("#7ba08c", 0, -0.12, 1, 0.3, 2)
		sheet("#4f7f68", 0, -0.24, 1, 0.24, 3)
		sheet("#2f5a4a", 0, -0.38, 1, 0.24, 4)
	end
end

-- Shelves full of books, looking to -z, back at z.
function I.library(K, x, y, z, w, h, seed, wood)
	local rng = Random.new(seed or 1)
	wood = wood or I.WALNUT
	local COL = { "#7c2434", "#24386a", "#1f5a4b", "#a86f2c", "#3b2a4a", "#c9b48a", "#5a2a1c", "#2a3a44" }
	solid(K, wood, x, y, z - 1, w, h, 2)
	hang(K, wood, x, y + h, z - 1.1, w + 0.8, 0.7, 2.6)
	box(K, I.GOLD, x, y + h + 0.1, z - 2.42, w + 0.8, 0.2, 0.1)
	local bays = math.max(1, math.floor(w / 6 + 0.5))
	local rows = math.floor((h - 1) / 2.3)
	local bw, rh = w / bays, (h - 1) / rows
	for b = 0, bays - 1 do
		local bx = x - w / 2 + (b + 0.5) * bw
		for r = 0, rows - 1 do
			local by = y + 0.8 + r * rh
			box(K, "#2e1c11", bx, by, z - 1.95, bw - 0.7, rh - 0.3, 0.14)
			hang(K, lerp("#54351f", "#ffffff", 0.08), bx, by - 0.14, z - 2.3, bw - 0.6, 0.14, 0.9)
			local at, stop = bx - bw / 2 + 0.45, bx + bw / 2 - 0.5
			if rng:NextNumber() < 0.22 then -- something else on the shelf
				cyl(K, I.GOLD, bx, by, z - 2.3, 0.3, 0.25, 12)
				K:layer("deco"):color(COL[rng:NextInteger(1, 3)]):blob(bx, by + 0.75, z - 2.3, 0.5, 0.55, 0.35, r + b, 0.05)
				continue
			end
			while at < stop - 0.3 do
				local t = rng:NextNumber(0.22, 0.46)
				local bh = (rh - 0.45) * rng:NextNumber(0.66, 0.95)
				if rng:NextNumber() < 0.07 then
					at += 0.7
				end
				if at + t > stop then
					break
				end
				local c = COL[rng:NextInteger(1, #COL)]
				box(K, c, at + t / 2, by, z - 2.25, t - 0.03, bh, 0.6)
				if rng:NextNumber() < 0.5 then
					box(K, I.GOLD2, at + t / 2, by + bh * 0.7, z - 2.56, t - 0.05, 0.09, 0.02)
				end
				at += t
			end
		end
		box(K, wood, x - w / 2 + b * bw + 0.15, y, z - 2.2, 0.4, h, 0.6)
	end
	box(K, wood, x + w / 2 - 0.15, y, z - 2.2, 0.4, h, 0.6)
	box(K, wood, x, y, z - 2.3, w, 0.7, 0.8)
end

local BOTTLE = { "#2f6b3a", "#8a4a1c", "#c8d6dc", "#1c3f66", "#a8322c", "#d8a63a", "#4c2a5c" }
function I.bottle(K, x, y, z, i, s)
	s = s or 1
	local c = BOTTLE[i % #BOTTLE + 1]
	local h = (0.7 + (i % 3) * 0.14) * s
	cyl(K, c, x, y, z, 0.17 * s, h, 9)
	cyl(K, c, x, y + h, z, 0.17 * s, 0.16 * s, 9, { r2 = 0.06 * s })
	cyl(K, c, x, y + h + 0.16 * s, z, 0.06 * s, 0.32 * s, 7)
	cyl(K, if i % 2 == 0 then I.GOLD2 else "#e8e2d2", x, y + h * 0.3, z, 0.176 * s, h * 0.4, 9, { noTop = true })
end
-- Lit shelves of bottles, looking to -z.
function I.backbar(K, x, y, z, w, h)
	solid(K, I.WALNUT, x, y, z - 1.3, w, 3, 2.6)
	hang(K, I.CREAM, x, y + 3, z - 1.35, w + 0.2, 0.25, 2.8)
	for i = 0, math.floor(w / 3) - 1 do
		local cx = x - w / 2 + 1.5 + i * 3 + (w % 3) / 2
		box(K, I.OAK, cx, y + 0.4, z - 2.66, 2.6, 2.2, 0.14)
		box(K, I.GOLD2, cx + 0.9, y + 1.4, z - 2.76, 0.14, 0.6, 0.1)
	end
	box(K, I.INK, x, y + 3.2, z - 0.15, w, h - 3.2, 0.3)
	K:layer("mirror"):color("#cfd9e2"):box(x, y + 3.6, z - 0.34, w - 1, h - 4.4, 0.06)
	for r = 0, 2 do
		local yy = y + 4.6 + r * 2
		glass(K, x, yy, z - 0.95, w - 1, 0.12, 1.2)
		neon(K, "#ffc36b", x, yy - 0.12, z - 0.45, w - 1, 0.12, 0.12)
		for i = 0, math.floor((w - 1.6) / 0.55) do
			I.bottle(K, x - w / 2 + 0.9 + i * 0.55, yy + 0.12, z - 0.95, i * 5 + r * 3)
		end
	end
	for _, s in { -1, 1 } do
		box(K, I.GOLD, x + s * (w / 2), y, z - 0.6, 0.4, h, 1.2)
	end
	hang(K, I.GOLD, x, y + h - 0.5, z - 0.7, w + 0.4, 0.5, 1.4)
end
-- A bar counter, guests at -z.
function I.bar(K, x, y, z, w, front)
	solid(K, I.WALNUT, x, y, z, w, 3.4, 2)
	for i = 0, math.floor(w / 2) - 1 do
		box(K, front or I.GREEN, x - w / 2 + 1 + i * 2 + (w % 2) / 2, y + 0.6, z - 1.05, 1.7, 2.4, 0.14)
	end
	K:layer("solid"):color(I.CREAM):box(x, y + 3.4, z - 0.3, w + 0.6, 0.3, 3.2, { bottom = true })
	neon(K, "#ffc36b", x, y + 3.28, z - 1.7, w, 0.1, 0.14)
	K:layer("deco"):color(I.GOLD):wheel(x, y + 0.7, z - 1.6, 0.12, w, 8)
	for i = 0, 2 do
		cyl(K, "#dfeaf0", x - 1 + i * 0.6, y + 3.7, z, 0.14, 0.4, 8, { r2 = 0.2 })
	end
end

-- Things ------------------------------------------------------------------------------------------------------------

function I.screen(K, x, y, z, yaw, w, h, look)
	K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
		cyl(K, I.INK, 0, 0, 0, 0.5, 0.08, 12)
		box(K, I.INK, 0, 0, 0.1, 0.18, h * 0.6, 0.18)
		hang(K, I.INK, 0, h * 0.35, 0, w, h, 0.18)
		neon(K, look or "#2a6f9c", 0, h * 0.35 + 0.08, -0.1, w - 0.16, h - 0.16, 0.04)
		for i = 0, 3 do
			neon(K, if i == 0 then "#bfe9ff" else "#6db4d8", -w * 0.12, h * 1.1 - i * h * 0.17, -0.13, w * (0.6 - (i % 3) * 0.13), 0.09, 0.03)
		end
	end)
end
function I.keyboard(K, x, y, z, yaw)
	K:at(CF(x, y, z) * ANG(0, rad(yaw or 0), 0), function()
		box(K, I.INK, 0, 0, 0, 1.5, 0.1, 0.55)
		for r = 0, 2 do
			box(K, "#4a505c", 0, 0.1, -0.16 + r * 0.16, 1.36, 0.04, 0.12)
		end
	end)
end
-- Brass posts with a velvet rope through the points { {x, z}, ... }.
function I.ropes(K, y, pts, col)
	for i, p in pts do
		cyl(K, I.GOLD, p[1], y, p[2], 0.55, 0.16, 16)
		cyl(K, I.GOLD, p[1], y + 0.16, p[2], 0.1, 2.9, 8)
		K:layer("deco"):color(I.GOLD2):blob(p[1], y + 3.2, p[2], 0.2, 0.2, 0.2, 1, 0)
		local q = pts[i + 1]
		if q then
			local a, b = V(p[1], y + 2.8, p[2]), V(q[1], y + 2.8, q[2])
			local last = a
			for k = 1, 7 do
				local t = k / 7
				local c = a:Lerp(b, t) - V(0, sin(t * pi) * 0.75, 0)
				local mid = (last + c) / 2
				K:at(CFrame.lookAt(mid, c), function()
					K:layer("deco"):color(col or I.WINE):box(0, -0.13, 0, 0.26, 0.26, (c - last).Magnitude + 0.06, { bottom = true })
				end)
				last = c
			end
		end
	end
end
-- A glass case on a plinth, open for something to be put in at y + 3.5 (3 x 3 inside).
function I.vitrine(K, x, y, z, w, d, h, o)
	o = o or {}
	solid(K, o.base or I.DARK, x, y, z, w, 2.7, d)
	box(K, I.GOLD, x, y, z, w + 0.24, 0.35, d + 0.24)
	box(K, I.GOLD, x, y + 2.7, z, w + 0.24, 0.3, d + 0.24)
	box(K, o.cloth or I.CREAM, x, y + 3, z, w - 0.2, 0.12, d - 0.2)
	for _, s in { -1, 1 } do
		box(K, I.GOLD2, x + s * w * 0.3, y + 0.8, z - d / 2 - 0.04, 0.08, 1.5, 0.08)
		glass(K, x + s * (w / 2 - 0.05), y + 3, z, 0.1, h, d)
		glass(K, x, y + 3, z + s * (d / 2 - 0.05), w, h, 0.1)
		for _, q in { -1, 1 } do
			box(K, I.GOLD, x + s * (w / 2 - 0.05), y + 3, z + q * (d / 2 - 0.05), 0.16, h, 0.16)
		end
		hang(K, I.GOLD, x + s * (w / 2 - 0.05), y + 3 + h, z, 0.2, 0.2, d + 0.1)
		hang(K, I.GOLD, x, y + 3 + h, z + s * (d / 2 - 0.05), w + 0.1, 0.2, 0.2)
		neon(K, "#fff0d0", x, y + 2.92 + h, z + s * (d / 2 - 0.25), w - 0.5, 0.1, 0.12)
	end
	glass(K, x, y + 3.05 + h, z, w - 0.1, 0.1, d - 0.1)
	box(K, I.GOLD2, x, y + 1.7, z - d / 2 - 0.05, 1.5, 0.6, 0.08)
end
function I.camera(K, x, y, z, yaw)
	K:at(CF(x, y, z) * ANG(0, rad(yaw), 0) * ANG(rad(-18), 0, 0), function()
		hang(K, "#d9dde2", 0, -0.3, 0, 0.7, 0.6, 1.5)
		hang(K, I.INK, 0, -0.22, -0.8, 0.5, 0.44, 0.14)
		neon(K, "#ff3b30", 0.2, 0.05, -0.88, 0.08, 0.08, 0.04)
	end)
	hang(K, "#d9dde2", x, y + 0.2, z, 0.2, 0.9, 0.2)
end

-- Watches -----------------------------------------------------------------------------------------------------------

-- A wrist watch on its cushion, looking to -z, about 1.8 high; the middle of the dial is the origin.
function I.watch(K, o)
	local metal, light = o.metal, Color3.fromHex(o.metal):Lerp(Color3.new(1, 1, 1), 0.35)
	local dark = Color3.fromHex(o.metal):Lerp(Color3.new(), 0.35)
	K:at(CF(0, 0, 0) * ANG(rad(-90), 0, 0), function()
		-- here y comes out of the dial and z points up
		cyl(K, metal, 0, -0.16, 0, 0.62, 0.26, 32, { bottom = true })
		cyl(K, o.bezel or light, 0, 0.1, 0, 0.62, 0.09, 32, { r2 = 0.52 })
		if o.dive then
			for i = 0, 23 do
				K:at(ANG(0, rad(i * 15), 0), function()
					box(K, if i % 6 == 0 then "#ffffff" else light, 0, 0.13, 0.565, 0.035, 0.03, if i % 2 == 0 then 0.07 else 0.04)
				end)
			end
		end
		cyl(K, o.dial, 0, 0.17, 0, 0.5, 0.03, 32)
		if o.sub then
			for _, p in { { 0.2, 0 }, { -0.2, 0 }, { 0, -0.2 } } do
				I.flat(K, o.sub, p[1], 0.206, p[2], 0, 0.12, 16)
				box(K, o.hand or "#ffffff", p[1], 0.21, p[2] + 0.04, 0.015, 0.012, 0.09)
			end
		end
		for i = 0, 11 do
			K:at(ANG(0, rad(i * 30), 0), function()
				box(K, o.hand or "#ffffff", 0, 0.2, 0.41, if i % 3 == 0 then 0.06 else 0.03, 0.025, if i % 3 == 0 then 0.13 else 0.09)
			end)
		end
		for _, q in { { 52, 0.26, 0.05 }, { -58, 0.38, 0.035 }, { 175, 0.4, 0.014 } } do
			K:at(ANG(0, rad(q[1]), 0), function()
				box(K, if q[3] < 0.02 then "#e8402c" else o.hand or "#ffffff", 0, 0.225 + q[2] * 0.03, q[2] / 2 - 0.04, q[3], 0.018, q[2] + 0.08)
			end)
		end
		cyl(K, light, 0, 0.225, 0, 0.035, 0.03, 10)
		K:color(light):at(CF(0.7, -0.03, 0), function()
			K:wheel(0, 0, 0, 0.09, 0.16, 10)
		end)
		if o.sub then
			for _, s in { -1, 1 } do
				K:color(light):at(CF(0.66, -0.03, s * 0.24), function()
					K:wheel(0, 0, 0, 0.055, 0.14, 8)
				end)
			end
		end
	end)
	-- the strap round the cushion
	local n = 30
	for i = 0, n - 1 do
		local a = i / n * 2 * pi
		if cos(a) > 0.62 then
			continue -- under the case
		end
		local rz, ry = 0.72, 0.86
		local y, z = sin(a) * ry, 0.78 - cos(a) * rz
		local nxt = (i + 1) / n * 2 * pi
		local t = math.atan2(sin(nxt) * ry - y, (0.78 - cos(nxt) * rz) - z)
		K:at(CF(0, y, z) * ANG(-t, 0, 0), function()
			if o.strap then
				hang(K, o.strap, 0, -0.05, 0, 0.56, 0.1, 0.19)
				if i % 2 == 0 then
					for _, s in { -1, 1 } do
						hang(K, "#e8dcc0", s * 0.24, -0.06, 0, 0.02, 0.12, 0.09)
					end
				end
			else
				hang(K, metal, 0, -0.06, 0, 0.3, 0.12, 0.145)
				for _, s in { -1, 1 } do
					hang(K, if i % 2 == 0 then light else dark, s * 0.235, -0.05, 0, 0.15, 0.1, 0.145)
				end
			end
		end)
	end
	-- cushion
	K:layer("deco"):color(o.cushion or "#efe6d4"):at(CF(0, 0, 0.8), function()
		K:wheel(0, 0, 0, 0.6, 0.78, 18)
	end)
end
I.WATCHES = {
	{ metal = "#aeb6bf", dial = "#1c3f86", dive = true, bezel = "#17306a" },
	{ metal = "#d0a040", dial = "#f3ecdc", hand = "#2a2f38" },
	{ metal = "#c58a68", dial = "#22262e", sub = "#e2d8c6", hand = "#f4e9d6", strap = "#5a2f1c" },
	{ metal = "#d0a040", dial = "#135a44", dive = true, bezel = "#0e4434" },
	{ metal = "#aeb6bf", dial = "#f2f3f5", sub = "#20242c", hand = "#20242c", strap = "#1b1d22" },
	{ metal = "#3a3f48", dial = "#7c1f2b", hand = "#f0e2c8", bezel = "#24282f", strap = "#26282d" },
}

local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
	-- a grand piano, keys towards -z
	function I.piano(K, x, y, z, yaw)
		K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
			local out = { { -2.6, -2.2 }, { 2.6, -2.2 }, { 2.6, 0.4 }, { 1.9, 2 }, { 1.2, 3.6 }, { 0, 4.8 }, { -1.4, 5.2 }, { -2.6, 4.6 } }
			K:layer("solid"):color("#14161b"):prism(out, 2.2, 3.4, { bottom = true })
			K:layer("deco"):color("#c49a48")
			K:prism(out, 3.4, 3.42, { scale = 0.94, about = { 0, 1 } })
			hang(K, "#14161b", 0, 2.4, -2.7, 5.2, 0.35, 1.2)
			box(K, "#f4f1e8", 0, 2.75, -2.75, 4.6, 0.1, 0.95)
			for i = 0, 20 do
				if i % 7 ~= 2 and i % 7 ~= 6 then
					box(K, "#101216", -2.2 + i * 0.22, 2.84, -2.6, 0.11, 0.08, 0.6)
				end
			end
			K:at(CF(-2.6, 3.45, 0) * ANG(0, 0, rad(38)), function() -- the lid
				local lid = {}
				for i, p in out do
					lid[i] = { p[1] + 2.6, p[2] }
				end
				K:layer("deco"):color("#1a1d23"):prism(lid, 0, 0.14, { bottom = true })
			end)
			box(K, I.GOLD, 1.7, 3.4, 0.6, 0.1, 2.5, 0.1)
			for _, p in { { -2.1, -1.8 }, { 2.1, -1.8 }, { -1, 4.2 } } do
				cyl(K, "#14161b", p[1], 0.3, p[2], 0.2, 1.9, 10, { r2 = 0.34 })
				cyl(K, I.GOLD, p[1], 0, p[2], 0.18, 0.3, 10)
			end
			box(K, "#e8e2d2", 0, 3.45, -1.4, 1.8, 0.9, 0.06)
			I.bench(K, 0, 0, -5, 0, 3, "#1b1d22")
		end)
	end


return I
