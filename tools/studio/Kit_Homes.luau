-- Studio tool: homes, farms and nature for the city kit (built with MeshKit).
--   local H = require(ServerStorage.Tools.Kit_Homes:Clone())
--   H.build("HS_A", MeshKit):preview(cf)   or   :finish()
-- Layers used here: paint = house walls, trim = everything solid, lit = windows and lamps, leaf = foliage (no collision),
-- (Tested: the precise decomposition of trim incl. the lot slab matches the visible faces.)

local V = Vector3.new
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi

local C = {
	white = "#f3f0e8", cream = "#e9dfc8", stone = "#a8a399", stoneD = "#7f7b74", conc = "#c6c2b8", asphalt = "#5d6168",
	drive = "#bdb8ac", path = "#d6ccb8", pave = "#cbb89a", wood = "#a9744a", woodD = "#70492f", woodL = "#cc9c68", dark = "#30343b",
	metal = "#8d949c", steel = "#c4cad0", soil = "#6b4a33", water = "#46bfe0", brick = "#a9533f", red = "#c23b32", terra = "#c8623c",
	slate = "#4d5663", char = "#3e4249", brown = "#6d4a37", green = "#4f7d46", blue = "#3f6d9e", yellow = "#f2b632", orange = "#e8803a",
	bark = "#7a5438", hedge = "#3f8a45", hedgeT = "#54a352", glassy = "#b9d6e2", rubber = "#26282c",
}
local WARM = { "#ffd592", "#ffe2ae", "#ffcc80", "#ffe9c4", "#ffd9a0", "#cfe2ff" }

local M, List = {}, {}
local function def(name, fn)
	table.insert(List, name)
	M[name] = fn
end

-- Drawing helpers ---------------------------------------------------------------------------------------------------

-- Solid things go into trim, or into K.tl (the field tiles keep their slab alone in trim so that it can be a plain box).
local function T(K, c)
	return K:layer(K.tl or "trim"):color(c)
end
local function P(K, c)
	return K:layer("paint"):color(c or "#ffffff")
end
local function G(K, c)
	return K:layer("leaf"):color(c)
end
local function Lit(K, c)
	K.wc = (K.wc or 0) + 1
	return K:layer("lit"):color(c or WARM[K.wc * 7 % #WARM + 1])
end
local function tb(K, c, x, y, z, w, h, d, o)
	return T(K, c):box(x, y, z, w, h, d, o)
end
local function shade(c, k)
	local col = if type(c) == "string" then Color3.fromHex(c) else c
	return if k < 0 then col:Lerp(Color3.new(), -k) else col:Lerp(Color3.new(1, 1, 1), k)
end

-- A box-shaped part of a building centred on x, z; walls are then addressed by side (f k l r) and position along them.
local function mass(K, x, z, w, d, fn, yaw)
	local ow, od = K.mw, K.md
	K.mw, K.md = w, d
	K:at(CFrame.new(x, 0, z) * CFrame.Angles(0, rad(yaw or 0), 0), fn)
	K.mw, K.md = ow, od
end

local function wall(K, side, u, y, fn)
	local cf
	if side == "f" then
		cf = CFrame.new(u, y, -K.md / 2)
	elseif side == "k" then
		cf = CFrame.new(u, y, K.md / 2) * CFrame.Angles(0, pi, 0)
	elseif side == "l" then
		cf = CFrame.new(-K.mw / 2, y, u) * CFrame.Angles(0, pi / 2, 0)
	else
		cf = CFrame.new(K.mw / 2, y, u) * CFrame.Angles(0, -pi / 2, 0)
	end
	K:at(cf, fn)
end

-- A picture-frame ring around an opening w x h (bottom centre at the origin, facing -Z), standing out by `out`.
local function ring(K, w, h, t, out, g)
	local O = { { w / 2 + t, -t }, { -w / 2 - t, -t }, { -w / 2 - t, h + t }, { w / 2 + t, h + t } }
	local I = { { w / 2, 0 }, { -w / 2, 0 }, { -w / 2, h }, { w / 2, h } }
	for i = 1, 4 do
		local j = i % 4 + 1
		local a, b, c, d = O[i], O[j], I[j], I[i]
		K:quad(V(a[1], a[2], -out), V(b[1], b[2], -out), V(c[1], c[2], -out), V(d[1], d[2], -out))
		K:quad(V(a[1], a[2], 0), V(b[1], b[2], 0), V(b[1], b[2], -out), V(a[1], a[2], -out))
		K:quad(V(d[1], d[2], -out), V(c[1], c[2], -out), V(c[1], c[2], -g), V(d[1], d[2], -g))
	end
end

-- Window. o: fc frame colour, t, out, m = mullions ("c" cross, "v", "h", "vv", "vvh"), sill = false, shut = colour, night = colour
local function win(K, side, u, y, w, h, o)
	o = o or {}
	local fc, t, out = o.fc or K.fc or C.white, o.t or 0.6, o.out or 0.6
	wall(K, side, u, y, function()
		T(K, fc)
		ring(K, w, h, t, out, 0.2)
		local m = o.m or K.mull or "c"
		local _, nv = m:gsub("v", "")
		if m == "c" then
			nv = 1
		end
		for i = 1, nv do
			K:panel("f", -w / 2 + w * i / (nv + 1), 0, 0.45, h, 0, 0.42)
		end
		if m == "c" or m:find("h") then
			K:panel("f", 0, h * 0.55, w, 0.45, 0, 0.46)
		end
		if o.sill ~= false and not K.nosill then
			K:box(0, -t - 0.55, -0.5, w + 2 * t + 1, 0.65, 1, { skip = "k", bottom = true })
		end
		if o.shut then
			T(K, o.shut)
			local sw = math.min(2.2, w * 0.45)
			for s = -1, 1, 2 do
				K:box(s * (w / 2 + t + sw / 2 + 0.1), -t, -0.2, sw, h + 2 * t, 0.4, { skip = "k" })
			end
		end
		if o.box then
			T(K, C.woodD):box(0, -t - 1.7, -0.9, w + 1, 1.4, 1.5, { skip = "k", bottom = true })
			G(K, C.hedgeT):box(0, -t - 0.4, -0.9, w + 0.6, 0.8, 1.3, { taper = 0.8 })
		end
		Lit(K, o.night):panel("f", 0, 0, w, h, 0, 0.2)
	end)
end

-- Row of equal windows centred on the wall positions listed.
local function wins(K, side, us, y, w, h, o)
	for _, u in us do
		win(K, side, u, y, w, h, o)
	end
end

-- Door with frame. o: fc, step = number of steps, sw = step width, glass (top part), lamp = false, dbl (two leaves)
local function door(K, side, u, y, w, h, c, o)
	o = o or {}
	wall(K, side, u, y, function()
		T(K, o.fc or K.fc or C.white)
		ring(K, w, h, 0.8, 0.8, 0.25)
		T(K, c):panel("f", 0, 0, w, h, 0, 0.25)
		local hi = shade(c, -0.22)
		if o.glass then
			Lit(K):panel("f", 0, h * 0.42, w * (if o.dbl then 0.84 else 0.62), h * 0.48, 0, 0.45)
		else
			T(K, hi):panel("f", 0, h * 0.54, w * 0.62, h * 0.36, 0, 0.45)
		end
		T(K, hi):panel("f", 0, h * 0.09, w * (if o.dbl then 0.84 else 0.62), h * 0.26, 0, 0.45)
		if o.dbl then
			T(K, o.fc or K.fc or C.white):panel("f", 0, 0, 0.35, h, 0, 0.6)
		end
		tb(K, C.yellow, if o.dbl then 0.8 else -w * 0.4, h * 0.42, -0.5, 0.45, 0.7, 0.6, { skip = "k", bottom = true })
		if o.lamp ~= false then
			local lx = w / 2 + 2
			tb(K, C.dark, lx, h * 0.86, -0.5, 0.9, 0.35, 1, { skip = "k", bottom = true })
			Lit(K, "#ffdc9c"):box(lx, h * 0.86 - 1.1, -0.55, 0.8, 1.1, 0.8, { bottom = true })
		end
		for i = 1, o.step or 0 do
			local n = o.step
			tb(K, o.stepc or C.conc, 0, 0.4 - y, -(n - i + 1) * 1.6 - (o.land or 0) + 0.8 - 0.01 * i, (o.sw or w + 3), (y - 0.4) * i / (n + 1), 1.6, { skip = "k" })
		end
	end)
end

local function garage(K, side, u, y, w, h, c, o)
	o = o or {}
	wall(K, side, u, y, function()
		T(K, o.fc or K.fc or C.white)
		ring(K, w, h, 0.9, 0.8, 0.25)
		T(K, c):panel("f", 0, 0, w, h, 0, 0.25)
		T(K, shade(c, -0.25))
		for i = 1, 3 do
			K:panel("f", 0, h * i / 4 - 0.15, w, 0.3, 0, 0.45)
		end
		if o.glass ~= false then
			local n = math.max(2, math.floor(w / 4.5))
			for i = 1, n do
				Lit(K, "#ffe2ae"):panel("f", -w / 2 + w * (i - 0.5) / n, h * 0.8, w / n * 0.62, h * 0.14, 0, 0.45)
			end
		end
	end)
end

-- Walls of the current mass.
local function body(K, y, h, c, o)
	o = o or {}
	o.skip = o.skip or "t"
	P(K, c):box(0, y, 0, K.mw, h, K.md, o)
end

local function plinth(K, h, c, out)
	tb(K, c, 0, 0.3, 0, K.mw + 2 * (out or 0.35), h, K.md + 2 * (out or 0.35))
end

local function band(K, y, h, c, out)
	tb(K, c, 0, y, 0, K.mw + 2 * (out or 0.4), h, K.md + 2 * (out or 0.4), { bottom = true })
end

local function corners(K, y, h, c, s)
	s = s or 1.3
	for _, p in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		tb(K, c, p[1] * (K.mw / 2 - s / 2 + 0.25), y, p[2] * (K.md / 2 - s / 2 + 0.25), s, h, s, { skip = "t" })
	end
end

-- Gable roof over a w x d room, ridge along X (yaw 90: along Z). y = wall top, h = rise.
-- o: roof, trim, oe eave overhang, og gable overhang, yaw, fill ("paint", a colour, or false), thick
local function gable(K, x, y, z, w, h, d, o)
	local s, e, g = h / (d / 2), o.oe or 2, o.og or 1.5
	K:at(CFrame.new(x, y, z) * CFrame.Angles(0, rad(o.yaw or 0), 0), function()
		T(K, o.roof):gable(0, -e * s, 0, w + 2 * g, h + e * s, d + 2 * e, { soffit = o.trim or C.white, thick = o.thick or 1 })
		if o.fill ~= false then
			if not o.fill or o.fill == "paint" then
				P(K)
			else
				T(K, o.fill)
			end
			K:tri(V(-w / 2, 0, -d / 2), V(-w / 2, 0, d / 2), V(-w / 2, h, 0))
			K:tri(V(w / 2, 0, d / 2), V(w / 2, 0, -d / 2), V(w / 2, h, 0))
		end
		if o.cap then
			T(K, o.cap):box(0, h + (o.thick or 1) - 0.25, 0, w + 2 * g + 0.2, 0.6, 1.4, { bottom = true })
		end
	end)
end

-- Hipped roof with a flat soffit. o: roof, trim, oe, ridge (half length), thick
local function hip(K, x, y, z, w, h, d, o)
	local e, t = o.oe or 2, o.thick or 1
	local yaw = 0
	if d > w then
		w, d, yaw = d, w, 90
	end
	K:at(CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0), function()
		local W, D = w + 2 * e, d + 2 * e
		tb(K, o.trim or C.white, 0, 0, 0, W, t, D, { skip = "t", bottom = true })
		T(K, o.roof)
		local hw, hd = W / 2, D / 2
		local rg = o.ridge or (w - d) / 2
		local fl, fr, br, bl = V(-hw, t, -hd), V(hw, t, -hd), V(hw, t, hd), V(-hw, t, hd)
		local l, r = V(-rg, h + t, 0), V(rg, h + t, 0)
		if rg > 0.05 then
			K:quad(fr, fl, l, r)
			K:quad(bl, br, r, l)
		else
			K:tri(fr, fl, l)
			K:tri(bl, br, l)
		end
		K:tri(br, fr, r, shade(o.roof, -0.06))
		K:tri(fl, bl, l, shade(o.roof, -0.06))
	end)
end

-- An open tray: outer walls, rim and a floor at fy above y (pools, parapets, planters). Uses the current layer/colour.
local function tray(K, x, y, z, w, d, h, t, floor, fy, rim)
	local X, Z, i, j = w / 2, d / 2, w / 2 - t, d / 2 - t
	local O = { { X, -Z }, { -X, -Z }, { -X, Z }, { X, Z } }
	local I = { { i, -j }, { -i, -j }, { -i, j }, { i, j } }
	for a = 1, 4 do
		local b = a % 4 + 1
		local p, q, r, s = O[a], O[b], I[b], I[a]
		K:quad(V(x + p[1], y, z + p[2]), V(x + q[1], y, z + q[2]), V(x + q[1], y + h, z + q[2]), V(x + p[1], y + h, z + p[2]))
		K:quad(V(x + p[1], y + h, z + p[2]), V(x + q[1], y + h, z + q[2]), V(x + r[1], y + h, z + r[2]), V(x + s[1], y + h, z + s[2]), rim)
		K:quad(V(x + s[1], y + h, z + s[2]), V(x + r[1], y + h, z + r[2]), V(x + r[1], y + fy, z + r[2]), V(x + s[1], y + fy, z + s[2]))
	end
	K:quad(V(x - i, y + fy, z - j), V(x - i, y + fy, z + j), V(x + i, y + fy, z + j), V(x + i, y + fy, z - j), floor)
end

-- Flat roof with parapet over the current mass.
local function flat(K, y, h, c, floor, out)
	local o = out or 0.5
	T(K, c)
	tray(K, 0, y, 0, K.mw + 2 * o, K.md + 2 * o, h, 1.2, floor or "#8f9196", h * 0.45)
	K:quad(V(-K.mw / 2 - o, y, -K.md / 2 - o), V(K.mw / 2 + o, y, -K.md / 2 - o), V(K.mw / 2 + o, y, K.md / 2 + o), V(-K.mw / 2 - o, y, K.md / 2 + o))
end

-- A straight beam between two points.
local function beam(K, a, b, w, h, c)
	if c then
		T(K, c)
	end
	local d = (b - a).Unit
	local up = if math.abs(d.Y) > 0.95 then V(0, 0, 1) else V(0, 1, 0)
	K:at(CFrame.lookAt((a + b) / 2, b, up), function()
		K:box(0, -h / 2, 0, w, h, (b - a).Magnitude, { bottom = true })
	end)
end

-- A convex side profile { {z, y}, ... } pulled along X from x0 to x1.
local function extr(K, pts, x0, x1, side)
	local area = 0
	for i, p in pts do
		local q = pts[i % #pts + 1]
		area += p[1] * q[2] - q[1] * p[2]
	end
	if area < 0 then
		local r = {}
		for i = #pts, 1, -1 do
			table.insert(r, pts[i])
		end
		pts = r
	end
	local a, b = {}, {}
	for i, p in pts do
		a[i] = V(x0, p[2], p[1])
		b[#pts - i + 1] = V(x1, p[2], p[1])
	end
	K:poly(a, side)
	K:poly(b, side)
	for i, p in pts do
		local q = pts[i % #pts + 1]
		K:quad(V(x0, q[2], q[1]), V(x0, p[2], p[1]), V(x1, p[2], p[1]), V(x1, q[2], q[1]))
	end
end

-- A tapering round tube through points (trunks, pipes).
local function tube(K, pts, rs, n, cap)
	local d0 = (pts[#pts] - pts[1]).Unit
	local up = if math.abs(d0.Y) > 0.7 then V(0, 0, 1) else V(0, 1, 0)
	local rings = {}
	for i, p in pts do
		local a, b = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
		local cf = CFrame.lookAt(p, p + (b - a), up)
		rings[i] = {}
		for j = 1, n do
			local t = (j - 0.5) / n * 2 * pi
			rings[i][j] = cf * V(cos(t) * rs[i], sin(t) * rs[i], 0)
		end
	end
	K:loft(rings, { K.col }, { caps = cap })
end

-- Is this colour a lawn? Lawns are not drawn: the lot is marked K.lawn and Tools.BlendGround raises the real grass there.
local function isLawn(c)
	local col = if type(c) == "string" then Color3.fromHex(c) else c
	return col.G > col.R * 1.08 and col.G > col.B * 1.6
end

-- The lot: a slab with skirt whose top is one flat plane cut into coloured rectangles { x0, z0, x1, z1, colour } (later ones
-- win, colour = false leaves a hole), so drives and paths never z-fight with the lawn.
local function ground(K, W, D, grass, rects, o)
	o = o or {}
	local y, bot = o.y or 0.4, o.bottom or -6
	local lawn = isLawn(grass)
	K.lawn = K.lawn or lawn
	K:layer(o.layer or "trim"):color(o.side or shade(grass, -0.22)):box(0, bot, 0, W, (if lawn then y - 0.6 else y) - bot, D, { skip = "t" })
	local xs, zs = { -W / 2, W / 2 }, { -D / 2, D / 2 }
	for _, r in rects do
		for _, i in { 1, 3 } do
			table.insert(xs, math.clamp(r[i], -W / 2, W / 2))
			table.insert(zs, math.clamp(r[i + 1], -D / 2, D / 2))
		end
	end
	local function uniq(t)
		table.sort(t)
		local u = { t[1] }
		for _, v in t do
			if v - u[#u] > 0.01 then
				table.insert(u, v)
			end
		end
		return u
	end
	xs, zs = uniq(xs), uniq(zs)
	local grid = {}
	for i = 1, #zs - 1 do
		grid[i] = {}
		for j = 1, #xs - 1 do
			local cx, cz, col = (xs[j] + xs[j + 1]) / 2, (zs[i] + zs[i + 1]) / 2, grass
			for _, r in rects do
				if cx > r[1] and cx < r[3] and cz > r[2] and cz < r[4] then
					col = r[5]
				end
			end
			grid[i][j] = col
		end
	end
	for i = 1, #zs - 1 do
		for j = 1, #xs - 1 do
			local col = grid[i][j]
			if col then
				local j2, i2 = j, i
				while grid[i][j2 + 1] == col do
					j2 += 1
				end
				while grid[i2 + 1] do
					local same = true
					for k = j, j2 do
						same = same and grid[i2 + 1][k] == col
					end
					if not same then
						break
					end
					i2 += 1
				end
				for a = i, i2 do
					for b = j, j2 do
						grid[a][b] = false
					end
				end
				local x0, x1, z0, z1 = xs[j], xs[j2 + 1], zs[i], zs[i2 + 1]
				if not lawn then
					K:quad(V(x0, y, z0), V(x0, y, z1), V(x1, y, z1), V(x1, y, z0), col)
				elseif not isLawn(col) then -- a paved piece of its own, standing in the grass
					K:color(col):box((x0 + x1) / 2, y - 1.4, (z0 + z1) / 2, x1 - x0, 1.4, z1 - z0)
				end
			end
		end
	end
end

-- Plants ------------------------------------------------------------------------------------------------------------

-- Turns a profile { {y, radius}, ... } (bottom to top) into a faceted solid. o: jit, rng, cols (per section), bottom, turn, sink
local function lathe(K, x, z, prof, n, o)
	o = o or {}
	local rng = o.rng or Random.new(1)
	local jit = o.jit or 0
	local rings = {}
	for i, p in prof do
		rings[i] = {}
		for j = 1, n do
			local a = -(j + (if o.twist then i * 0.5 else 0)) / n * 2 * pi + rad(o.turn or 0)
			local r = p[2] * (1 + rng:NextNumber(-jit, jit))
			rings[i][j] = V(x + cos(a) * r, p[1], z + sin(a) * r)
		end
	end
	local base = K.col
	for i = 1, #prof - 1 do
		local c = if o.cols then Color3.fromHex(o.cols[math.min(i, #o.cols)]) else base
		for j = 1, n do
			local k = j % n + 1
			local cc = if o.facet then c:Lerp(if j % 2 == 0 then Color3.new() else Color3.new(1, 1, 1), o.facet) else c
			if prof[i + 1][2] < 0.01 then
				K:tri(rings[i][j], rings[i][k], rings[i + 1][j], cc)
			elseif prof[i][2] < 0.01 then
				K:tri(rings[i][j], rings[i + 1][k], rings[i + 1][j], cc)
			else
				K:quad(rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j], cc)
			end
		end
	end
	if o.bottom then
		local c = V(x, prof[1][1] + (o.sink or 0), z)
		for j = 1, n do
			K:tri(rings[1][j % n + 1], rings[1][j], c, base:Lerp(Color3.new(), 0.3))
		end
	end
end

-- A plant crown goes into o.layer ("leaf") in colour o.c; for the stand-alone trees that is "paint" and near-white.
local function crown(K, o, c, k)
	K:layer(o.layer or "leaf"):color(shade(o.c or c, k or 0))
end

local function trunk(K, x, z, y0, y1, r0, r1, n, c, dx, dz)
	T(K, c)
	tube(K, { V(x, y0, z), V(x + (dx or 0) * 0.3, y0 + (y1 - y0) * 0.45, z + (dz or 0) * 0.3), V(x + (dx or 0), y1, z + (dz or 0)) }, { r0, (r0 + r1) / 2 * 0.92, r1 }, n)
end

local function oak(K, x, z, h, r, seed, o)
	o = o or {}
	local rng = Random.new(seed)
	local y0, a = o.y0 or -0.5, rng:NextNumber(0, 6.28)
	local tr = math.clamp(h * 0.045, 0.6, 1.6)
	trunk(K, x, z, y0, h * 0.55, tr * 1.25, tr * 0.7, 5, o.bark or C.bark)
	local n = o.n or 3
	crown(K, o, C.hedgeT)
	K:blob(x, h * 0.68, z, r * 0.74, h * 0.32, r * 0.74, seed, 0.13)
	for i = 1, n - 1 do
		local b = a + (i - 1) / (n - 1) * 2 * pi + rng:NextNumber(-0.3, 0.3)
		local q = rng:NextNumber(0.5, 0.6)
		crown(K, o, C.hedgeT, if i % 2 == 0 then 0.05 else -0.07)
		K:blob(x + cos(b) * r * (0.96 - q), h * rng:NextNumber(0.5, 0.66), z + sin(b) * r * (0.96 - q), r * q, h * 0.21, r * q, seed + i, 0.12)
		if o.limbs then
			beam(K, V(x, h * 0.3, z), V(x + cos(b) * r * 0.45, h * 0.52, z + sin(b) * r * 0.45), tr * 0.8, tr * 0.8, o.bark or C.bark)
		end
	end
end

local function pine(K, x, z, h, r, seed, o)
	o = o or {}
	local rng = Random.new(seed)
	local tiers, n = o.tiers or 3, o.sides or 7
	local y1 = h * (o.bare or 0.2)
	trunk(K, x, z, o.y0 or -0.5, y1 + 2, h * 0.035, h * 0.026, 5, o.bark or C.woodD)
	local step = (h - y1) / (tiers + 0.35)
	for i = 1, tiers do
		local f = (i - 1) / tiers
		local rr = r * (1 - f * 0.78)
		local yb = y1 + step * (i - 1)
		local top = if i == tiers then h else yb + step * 1.75
		crown(K, o, "#3b7a4c", (i - 1) * 0.05)
		lathe(K, x + rng:NextNumber(-0.02, 0.02) * h, z + rng:NextNumber(-0.02, 0.02) * h, { { yb, rr }, { top, 0 } }, n, { jit = 0.12, rng = rng, facet = 0.05, turn = rng:NextNumber(0, 60), bottom = true, sink = step * 0.35 })
	end
end

local function palm(K, x, z, h, r, seed, o)
	o = o or {}
	local rng = Random.new(seed)
	local dir, lean = o.dir or rng:NextNumber(0, 6.28), o.lean or 0.16
	local segs, y0 = o.segs or 4, o.y0 or -0.6
	local function at(t)
		local k = lean * h * (t * t * 1.25 - t * 0.25)
		return V(x + cos(dir) * k, y0 + (h * 0.86 - y0) * t, z + sin(dir) * k)
	end
	local tr = o.tr or h * 0.027
	for i = 1, segs do
		T(K, if i % 2 == 0 then "#a88a66" else "#94765a")
		local f = 1 - 0.38 * (i - 1) / segs
		tube(K, { at((i - 1) / segs), at(i / segs) }, { tr * f * (if i == 1 then 1.5 else 0.92), tr * f * 1.12 }, 5)
	end
	local top = at(1)
	local n, a0 = o.fronds or 8, rng:NextNumber(0, 6.28)
	local base = Color3.fromHex(o.c or "#4f9a48")
	K:layer(o.layer or "leaf")
	for i = 1, n do
		local a = a0 + (i + rng:NextNumber(-0.2, 0.2)) / n * 2 * pi
		local d, s = V(cos(a), 0, sin(a)), V(-sin(a), 0, cos(a))
		local up = if i % 2 == 0 then 1 else 0.55
		local rr = r * rng:NextNumber(0.88, 1.04)
		local w = r * 0.17
		local k = if i % 2 == 0 then 0.1 else 0
		local col = base:Lerp(Color3.new(1, 1, 1), k)
		local pts = { { 0.02, 0, 0.35 }, { 0.42, 0.24 * up, 1 }, { 0.8, 0.02 - 0.2 * (1 - up), 0.8 }, { 1, -0.3 - 0.25 * (1 - up), 0 } }
		if o.short then
			pts = { { 0.02, 0, 0.45 }, { 0.55, 0.2 * up, 1.1 }, { 1, -0.32 - 0.2 * (1 - up), 0 } }
		end
		local rings = {}
		for j, p in pts do
			local c = top + d * p[1] * rr + V(0, p[2] * rr, 0)
			local hw, dr = w * p[3], w * p[3] * 0.55
			rings[j] = { c + s * hw - V(0, dr, 0), c, c - s * hw - V(0, dr, 0) }
		end
		for j = 1, #rings - 1 do
			local p, q = rings[j], rings[j + 1]
			local c1, c2, c3 = col, col:Lerp(Color3.new(), 0.1), col:Lerp(Color3.new(), 0.3)
			if j == #rings - 1 then
				K:tri(p[1], q[2], p[2], c1)
				K:tri(p[2], q[2], p[3], c2)
				K:tri(p[3], q[2], p[1], c3)
			else
				K:quad(p[1], q[1], q[2], p[2], c1)
				K:quad(p[2], q[2], q[3], p[3], c2)
				K:quad(p[3], q[3], q[1], p[1], c3)
			end
		end
	end
	if o.nuts then
		for i = 1, 2 do
			local a = a0 + i * 1.5
			tb(K, C.woodD, top.X + cos(a) * tr * 1.3, top.Y - tr * 1.6, top.Z + sin(a) * tr * 1.3, tr * 1.3, tr * 1.3, tr * 1.3, { bottom = true })
		end
	end
end

local function cypress(K, x, z, h, r, seed, o)
	o = o or {}
	trunk(K, x, z, o.y0 or -0.5, h * 0.12, r * 0.24, r * 0.2, 5, C.woodD)
	crown(K, o, "#3f7446")
	lathe(K, x, z, { { h * 0.07, r * 0.55 }, { h * 0.24, r }, { h * 0.6, r * 0.78 }, { h, 0 } }, 7, { jit = 0.1, rng = Random.new(seed), facet = 0.05, twist = true, bottom = true })
end

local function bush(K, x, z, r, seed, c, ry, y)
	G(K, c or C.hedge):blob(x, (y or 0.4) + (ry or r * 0.8) * 0.6, z, r, ry or r * 0.8, r, seed or 1, 0.14)
end

local function hedge(K, x, z, w, d, h, c)
	G(K, c or C.hedge):box(x, 0.3, z, w, h, d, { taper = { (w - 0.7) / w, (d - 0.7) / d }, top = shade(c or C.hedge, 0.13) })
end

-- Flower bed: a kerb with earth, a low green mat and n bright cones.
local function bed(K, x, z, w, d, cols, n, seed)
	tb(K, C.soil, x, 0.3, z, w, 0.5, d)
	G(K, C.hedgeT):box(x, 0.7, z, w - 0.8, 0.9, d - 0.8, { taper = { 0.92, 0.75 } })
	local rng = Random.new(seed or 3)
	for i = 1, n do
		local long = w > d
		local u, v = ((i - 0.5) / n - 0.5) * ((if long then w else d) - 2), rng:NextNumber(-0.25, 0.25) * ((if long then d else w) - 1.4)
		G(K, cols[i % #cols + 1])
		lathe(K, x + (if long then u else v), z + (if long then v else u), { { 1.3, 0.95 }, { 2.5 + rng:NextNumber(0, 0.7), 0 } }, 5, { turn = i * 40 })
	end
end

-- Garden things ------------------------------------------------------------------------------------------------------

-- Straight fence along X or Z. style: "board" (closed), "rail" (ranch), "picket", "iron"
local function fence(K, x0, z0, x1, z1, h, c, style, step)
	local along = math.abs(x1 - x0) > math.abs(z1 - z0)
	local len = if along then math.abs(x1 - x0) else math.abs(z1 - z0)
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local y = 0.3
	local function bar(col, u, yy, l, hh, t, o)
		if along then
			tb(K, col, cx + u, yy, cz, l, hh, t, o)
		else
			tb(K, col, cx, yy, cz + u, t, hh, l, o)
		end
	end
	local n = math.max(1, math.floor(len / (step or 14) + 0.5))
	if style == "board" then
		bar(c, 0, y, len, h - 0.6, 0.5, { skip = "t" })
		bar(shade(c, -0.12), 0, y + h - 0.6, len, 0.6, 0.9, { bottom = true })
	elseif style == "rail" then
		for _, f in { 0.36, 0.78 } do
			bar(c, 0, y + h * f, len, 0.6, 0.4, { bottom = true })
		end
	elseif style == "iron" then
		bar(c, 0, y + 0.8, len, 0.4, 0.4, { bottom = true })
		bar(c, 0, y + h - 0.8, len, 0.4, 0.4, { bottom = true })
		local m = math.floor(len / 2.6)
		for i = 1, m do
			bar(c, len * ((i - 0.5) / m - 0.5), y, 0.35, h, 0.35, { skip = "t" })
		end
	else
		bar(c, 0, y + h * 0.3, len, 0.5, 0.35, { bottom = true })
		bar(c, 0, y + h * 0.68, len, 0.5, 0.35, { bottom = true })
		local m = math.floor(len / 2)
		for i = 1, m do
			bar(c, len * ((i - 0.5) / m - 0.5), y + 0.3, 1.1, h - 0.3, 0.6, { taper = { 0.6, 1 } })
		end
	end
	if style ~= "picket" then
		for i = 0, n do
			bar(shade(c, -0.18), len * (i / n - 0.5), y, 1, h + 0.5, 1)
		end
	end
end

-- The usual back garden fence: both sides from z0 to the back edge and along the back.
local function yard(K, W, D, z0, h, c, style, step)
	local x, z = W / 2 - 0.6, D / 2 - 0.6
	fence(K, -x, z0, -x, z, h, c, style, step)
	fence(K, x, z0, x, z, h, c, style, step)
	fence(K, -x, z, x, z, h, c, style, step)
end

local function mailbox(K, x, z, c)
	tb(K, C.woodD, x, 0.3, z, 0.6, 3.4, 0.6, { skip = "t" })
	tb(K, c, x, 3.7, z, 1.3, 1.4, 2.2, { bottom = true, taper = { 0.75, 1 } })
	tb(K, C.red, x - 0.9, 4.2, z + 0.3, 0.25, 1.4, 0.7, { bottom = true })
end

local function bins(K, x, z, c)
	for i, col in { c or C.green, C.char } do
		tb(K, col, x, 0.4, z + (i - 1) * 3, 2.3, 3.4, 2.3, { taper = 1.12, skip = "t" })
		tb(K, shade(col, -0.25), x, 3.8, z + (i - 1) * 3, 2.8, 0.5, 2.8, { bottom = true })
	end
end

local function pool(K, x, z, w, d, o)
	o = o or {}
	T(K, o.rim or "#ece6d8")
	tray(K, x, 0.35, z, w, d, 0.75, 1.6, o.water or C.water, 0.4)
	if o.ladder ~= false then
		for s = -1, 1, 2 do
			beam(K, V(x + w / 2 - 2.4, 0.8, z + s * 0.9), V(x + w / 2 - 2.4, 3.4, z + s * 0.9), 0.3, 0.3, C.steel)
			beam(K, V(x + w / 2 - 2.4, 3.3, z + s * 0.9), V(x + w / 2 - 0.6, 3.3, z + s * 0.9), 0.3, 0.3)
		end
	end
	if o.board then
		tb(K, C.stone, x - w / 2 - 1.4, 0.4, z, 1.6, 1.6, 2.4)
		tb(K, C.white, x - w / 2 + 0.8, 2, z, 7, 0.4, 2, { bottom = true })
	end
end

local function lounger(K, x, z, yaw, c)
	K:at(CFrame.new(x, 0.4, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		tb(K, C.white, 0, 0.5, -0.6, 2.4, 0.5, 4.6, { bottom = true })
		tb(K, c, 0, 1, -0.6, 2.2, 0.35, 4.4)
		T(K, c)
		extr(K, { { 1.6, 0.6 }, { 2.1, 0.6 }, { 3.6, 2.9 }, { 3.1, 3 } }, -1.1, 1.1)
	end)
end

local function umbrella(K, x, z, r, c, tbl)
	tb(K, C.white, x, 0.4, z, 0.4, 7.4, 0.4, { skip = "t" })
	T(K, c)
	lathe(K, x, z, { { 6.6, r }, { 8.6, 0 } }, 8, { bottom = true, sink = 0.9, facet = 0.1 })
	if tbl then
		T(K, tbl):cyl(x, 2.6, z, 2.4, 0.4, 8, { bottom = true })
		for i = 1, 4 do
			local a = i * pi / 2 + 0.6
			tb(K, tbl, x + cos(a) * 3.6, 0.4, z + sin(a) * 3.6, 1.5, 1.6, 1.5)
		end
	end
end

local function picnic(K, x, z, c, yaw)
	K:at(CFrame.new(x, 0.4, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		tb(K, c, 0, 2.6, 0, 6.5, 0.4, 3, { bottom = true })
		for s = -1, 1, 2 do
			tb(K, c, 0, 1.4, s * 2.8, 6.5, 0.4, 1.2, { bottom = true })
			tb(K, shade(c, -0.2), s * 2.2, 0, 0, 0.5, 2.6, 5.6, { taper = { 1, 0.45 }, skip = "t" })
		end
	end)
end

local function bbq(K, x, z)
	tb(K, C.char, x, 0.4, z, 3.6, 2.6, 2)
	T(K, C.red):wheel(x, 3.3, z, 1.2, 3.6, 8)
	tb(K, C.woodL, x + 2.8, 2.7, z, 2, 0.35, 2, { bottom = true })
end

local function trampoline(K, x, z, r)
	T(K, C.blue):cyl(x, 2.4, z, r, 0.5, 10, { bottom = true, top = "#3b7bc4" })
	T(K, C.rubber):cyl(x, 2.75, z, r * 0.78, 0.4, 10)
	for i = 1, 5 do
		local a = i / 5 * 2 * pi
		tb(K, C.metal, x + cos(a) * (r - 0.6), 0.4, z + sin(a) * (r - 0.6), 0.5, 7.2, 0.5)
	end
end

-- Swing frame with a tower and slide, about 20 x 10.
local function playset(K, x, z, yaw, c1, c2)
	K:at(CFrame.new(x, 0.4, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		for s = -1, 1, 2 do
			beam(K, V(-10, 0, s * 3), V(-10, 9.6, 0), 0.6, 0.6, C.woodL)
			beam(K, V(-6.5, 9.2, 0) + V(s * 1, 0, 0), V(-6.5 + s, 2, 0), 0.2, 0.2, C.metal)
			beam(K, V(-1.5, 9.2, 0) + V(s * 1, 0, 0), V(-1.5 + s, 2, 0), 0.2, 0.2, C.metal)
		end
		beam(K, V(-10.4, 9.5, 0), V(3, 9.5, 0), 0.7, 0.7, C.woodL)
		tb(K, C.red, -6.5, 1.7, 0, 2.4, 0.4, 1.2, { bottom = true })
		tb(K, C.red, -1.5, 1.7, 0, 2.4, 0.4, 1.2, { bottom = true })
		for _, p in { { 3, -2.6 }, { 8, -2.6 }, { 8, 2.6 }, { 3, 2.6 } } do
			tb(K, C.woodL, p[1], 0, p[2], 0.7, 11, 0.7, { skip = "t" })
		end
		tb(K, C.wood, 5.5, 5, 0, 5.6, 0.5, 5.8, { bottom = true })
		tb(K, c1, 5.5, 5.5, 2.7, 5, 2.4, 0.4)
		tb(K, c1, 5.5, 5.5, -2.7, 5, 2.4, 0.4)
		gable(K, 5.5, 10.6, 0, 5.6, 3, 5.2, { roof = c2, trim = c2, oe = 0.8, og = 0.5, thick = 0.4, fill = false })
		beam(K, V(8.2, 5.2, 0), V(16, 0.5, 0), 2.6, 0.4, C.yellow)
		beam(K, V(8.2, 5.8, 1.4), V(16, 1.1, 1.4), 0.3, 1.2, C.yellow)
		beam(K, V(8.2, 5.8, -1.4), V(16, 1.1, -1.4), 0.3, 1.2, C.yellow)
	end)
end

local function shed(K, x, z, w, d, h, c, roof, yaw)
	mass(K, x, z, w, d, function()
		tb(K, c, 0, 0.3, 0, w, h, d, { skip = "t" })
		gable(K, 0, h + 0.3, 0, w, d * 0.32, d, { roof = roof, fill = c, oe = 1, og = 0.8, thick = 0.6 })
		door(K, "f", 0, 0.6, w * 0.42, h * 0.78, shade(c, -0.25), { lamp = false })
		win(K, "l", 0, h * 0.45, 2.4, 2.4, { t = 0.4, out = 0.45 })
	end, yaw)
end

local function firepit(K, x, z, r)
	T(K, C.stoneD):cyl(x, 0.4, z, r, 1.3, 8, { top = C.dark })
	T(K, C.orange)
	lathe(K, x, z, { { 1.6, r * 0.5 }, { 4, 0 } }, 5, {})
	T(K, C.yellow)
	lathe(K, x + r * 0.35, z - r * 0.2, { { 1.6, r * 0.3 }, { 3, 0 } }, 4, {})
end

local function hottub(K, x, z, r)
	T(K, C.wood):cyl(x, 0.4, z, r, 3, 8, { top = C.woodL })
	T(K, C.water):cyl(x, 3.2, z, r - 0.8, 0.35, 8)
end

-- Raised vegetable rows.
local function veg(K, x, z, w, d, rows, seed)
	local cols = { "#5fae4e", "#8cc456", "#3f8f52", "#d8553c", "#74b04a" }
	local rng = Random.new(seed or 1)
	for i = 1, rows do
		local zz = z + d * ((i - 0.5) / rows - 0.5)
		tb(K, C.woodL, x, 0.3, zz, w, 1.1, d / rows - 1.4, { top = C.soil })
		local n = math.floor(w / 2.6)
		for j = 1, n do
			G(K, cols[(i + (seed or 0)) % #cols + 1])
			lathe(K, x + w * ((j - 0.5) / n - 0.5), zz, { { 1.3, 1.15 }, { 2.4 + rng:NextNumber(0, 0.5), 0 } }, 5, { turn = j * 31 })
		end
	end
end

local function hoop(K, x, z, yaw)
	K:at(CFrame.new(x, 0.4, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		tb(K, C.dark, 0, 0, 0, 0.7, 11, 0.7)
		tb(K, C.white, 0, 9.6, -1.2, 5.6, 3.8, 0.4, { bottom = true })
		tb(K, C.dark, 0, 10.6, -0.6, 0.6, 0.6, 1.2, { bottom = true })
		tb(K, C.red, 0, 10.3, -1.5, 2, 1.5, 0.3, { bottom = true })
		tb(K, C.orange, 0, 9.9, -2.5, 1.9, 0.3, 1.9, { bottom = true })
	end)
end

local function chimney(K, x, z, y0, y1, w, d, c)
	tb(K, c, x, y0, z, w, y1 - y0, d, { skip = "t" })
	tb(K, shade(c, 0.25), x, y1, z, w + 0.8, 0.9, d + 0.8, { bottom = true })
	tb(K, C.dark, x, y1 + 0.9, z, w * 0.5, 0.9, d * 0.5)
end

local function acunit(K, x, y, z, s)
	s = s or 3
	tb(K, C.steel, x, y, z, s, s * 0.8, s)
	T(K, C.char):cyl(x, y + s * 0.8, z, s * 0.38, 0.25, 6)
end

-- Chunky posts along a line, y0 to y1.
local function posts(K, list, y0, y1, s, c, base)
	for _, p in list do
		tb(K, c, p[1], y0, p[2], s, y1 - y0, s, { skip = "t" })
		if base then
			tb(K, base, p[1], y0, p[2], s + 0.8, 1, s + 0.8)
		end
	end
end

-- Railing between two points at floor height y.
local function rail(K, x0, z0, x1, z1, y, h, c, style, gap)
	local a, b = V(x0, y, z0), V(x1, y, z1)
	local len = (b - a).Magnitude
	local alongX = math.abs(x1 - x0) > math.abs(z1 - z0)
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local function bar(col, u, yy, l, hh, t, o)
		tb(K, col, if alongX then cx + u else cx, yy, if alongX then cz else cz + u, if alongX then l else t, hh, if alongX then t else l, o)
	end
	bar(c, 0, y + h - 0.5, len, 0.5, 0.7, { bottom = true })
	if style == "glass" then
		bar(C.glassy, 0, y, len, h - 0.5, 0.3, { skip = "t" })
	elseif style == "solid" then
		bar(shade(c, -0.05), 0, y, len, h - 0.5, 0.5, { skip = "t" })
	else
		local m = math.max(1, math.floor(len / (gap or 2.4)))
		for i = 0, m do
			bar(c, (len - 0.6) * (i / m - 0.5), y, 0.45, h - 0.5, 0.45, { skip = "t" })
		end
	end
end

-- Solid steps climbing from z0 (low, towards -Z) for n steps; top landing at y1.
local function steps(K, x, z1, w, y0, y1, n, run, c, yaw)
	K:at(CFrame.new(x, 0, z1) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		for i = 1, n do
			tb(K, c, 0, y0, -(n - i + 0.5) * run, w, (y1 - y0) * i / (n + 1), run, { skip = "k" })
		end
	end)
end

-- House parts ---------------------------------------------------------------------------------------------------------

-- Dormer whose front face stands at z, running back d. o: roof, trim, m, shed (flat sloped roof)
local function dormer(K, x, y, z, w, h, d, o)
	mass(K, x, z + d / 2, w, d, function()
		body(K, y, h)
		if o.shed then
			K:at(CFrame.new(0, y + h - 0.2, -d / 2) * CFrame.Angles(rad(-(o.pitch or 14)), 0, 0), function()
				tb(K, o.trim or C.white, 0, 0, d / 2 - 0.6, w + 2.4, 0.9, d + 3, { bottom = true, top = o.roof })
			end)
		else
			gable(K, 0, y + h, 0, d, w * 0.42, w, { yaw = 90, roof = o.roof, trim = o.trim, oe = 0.9, og = 0.9, thick = 0.6 })
		end
		local n = o.n or 1
		for i = 1, n do
			win(K, "f", w * ((i - 0.5) / n - 0.5) * 0.94, y + 1.6, (w - 2.2) / n - (if n > 1 then 0.9 else 0), h - 2.6, { sill = false, t = 0.5, m = o.m })
		end
	end)
end

-- Outline of an arched opening, bottom right, bottom left, then over the arch back to the right.
local function archpts(w, h, n, t)
	local r, pts = w / 2, { { w / 2 + t, 0 }, { -w / 2 - t, 0 } }
	for i = 0, n do
		local a = pi - i / n * pi
		table.insert(pts, { cos(a) * (r + t), h - r + sin(a) * (r + t) })
	end
	return pts
end

-- Arched window (or door with fill = colour). h = height to the top of the arch.
local function archwin(K, side, u, y, w, h, o)
	o = o or {}
	wall(K, side, u, y, function()
		local n = K.archn or 6
		local I, O = archpts(w, h, n, 0), archpts(w, h, n, o.t or 0.7)
		local out = o.out or 0.6
		T(K, o.fc or K.fc or C.white)
		for i = 2, #I do
			local j = i % #I + 1
			if j ~= 1 then
				local a, b, c, d = O[i], O[j], I[j], I[i]
				K:quad(V(a[1], a[2], -out), V(b[1], b[2], -out), V(c[1], c[2], -out), V(d[1], d[2], -out))
				K:quad(V(a[1], a[2], 0), V(b[1], b[2], 0), V(b[1], b[2], -out), V(a[1], a[2], -out))
			end
		end
		local a, b, c, d = O[#O], O[1], I[1], I[#I]
		K:quad(V(a[1], a[2], -out), V(b[1], b[2], -out), V(c[1], c[2], -out), V(d[1], d[2], -out))
		K:quad(V(a[1], a[2], 0), V(b[1], b[2], 0), V(b[1], b[2], -out), V(a[1], a[2], -out))
		if o.sill ~= false then
			K:box(0, -0.6, -0.5, w + 2.6, 0.7, 1, { skip = "k", bottom = true })
		end
		local pts = {}
		for i, p in I do
			pts[i] = V(p[1], p[2], -0.2)
		end
		if o.fill then
			T(K, o.fill):poly(pts)
			T(K, shade(o.fill, -0.3))
			for i = -1, 1 do
				K:panel("f", i * w / 4, 0, 0.3, h - (if i == 0 then 0.3 else w * 0.12), 0, 0.4)
			end
		else
			T(K, o.fc or K.fc or C.white)
			K:panel("f", 0, 0, 0.45, h, 0, 0.4)
			K:panel("f", 0, h - w / 2 - 0.2, w, 0.45, 0, 0.44)
			Lit(K):poly(pts)
		end
	end)
end

-- A free-standing wall with n arched openings along X, front face at z, thickness t; piers pw wide. Uses paint.
local function arcade(K, x, y, z, n, bw, h, pw, t)
	local total = n * bw + pw
	local r = (bw - pw) / 2
	P(K)
	for i = 0, n do
		K:box(x - total / 2 + pw / 2 + i * bw, y, z + t / 2, pw, h, t, { skip = "t" })
	end
	local seg = 6
	for i = 1, n do
		local cx, sp = x - total / 2 + pw / 2 + (i - 0.5) * bw, y + h - r - 1.4
		for s = 1, seg do
			local a, b = pi - (s - 1) / seg * pi, pi - s / seg * pi
			local x0, y0, x1, y1 = cx + cos(a) * r, sp + sin(a) * r, cx + cos(b) * r, sp + sin(b) * r
			K:quad(V(x1, y1, z), V(x0, y0, z), V(x0, y + h, z), V(x1, y + h, z))
			K:quad(V(x0, y0, z + t), V(x1, y1, z + t), V(x1, y + h, z + t), V(x0, y + h, z + t))
			K:quad(V(x0, y0, z), V(x1, y1, z), V(x1, y1, z + t), V(x0, y0, z + t), "#d8d8d8")
		end
	end
end

-- Cladding: a board field on a wall with darker joints.
local function planks(K, side, u, y, w, h, c, n, across)
	wall(K, side, u, y, function()
		tb(K, c, 0, 0, -0.2, w, h, 0.4, { skip = "k", bottom = true })
		T(K, shade(c, -0.25))
		for i = 1, n - 1 do
			if across then
				K:panel("f", 0, h * i / n - 0.12, w, 0.25, 0, 0.6)
			else
				K:panel("f", w * (i / n - 0.5), 0, 0.25, h, 0, 0.6)
			end
		end
	end)
end

local function pergola(K, x, z, w, d, h, c, n)
	for _, p in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		tb(K, c, x + p[1] * (w / 2 - 1), 0.4, z + p[2] * (d / 2 - 1), 0.9, h - 0.4, 0.9, { skip = "t" })
	end
	for s = -1, 1, 2 do
		tb(K, c, x, h, z + s * (d / 2 - 1), w + 1, 0.9, 0.7, { bottom = true })
	end
	for i = 1, n or 6 do
		tb(K, shade(c, 0.12), x + (w - 1) * ((i - 0.5) / (n or 6) - 0.5), h + 0.9, z, 0.6, 0.7, d + 1, { bottom = true })
	end
end

local function deck(K, x, z, w, d, y, c)
	tb(K, shade(c, -0.25), x, 0.3, z, w, y - 0.3, d, { top = c })
end

local function planter(K, x, z, w, d, h, c, plant, seed)
	T(K, c)
	tray(K, x, 0.3, z, w, d, h, 0.6, C.soil, h - 0.4)
	G(K, plant or C.hedgeT):box(x, h - 0.2, z, w - 1.6, 1.8, d - 1.6, { taper = 0.86 })
end

-- Tuft of ornamental grass.
local function grass(K, x, z, s, c, seed)
	local rng = Random.new(seed or 2)
	for i = 1, 5 do
		G(K, shade(c or "#9dbb5e", (i % 3 - 1) * 0.08))
		K:at(CFrame.new(x, 0.2, z) * CFrame.Angles(0, i * 1.257 + rng:NextNumber(0, 0.5), 0) * CFrame.Angles(rng:NextNumber(0.3, 0.6), 0, 0), function()
			lathe(K, 0, 0, { { 0, s * 0.22 }, { s * rng:NextNumber(1, 1.4), 0 } }, 4)
		end)
	end
end

-- A flat polygon { {x, z}, ... } facing up at height y.
local function polyUp(K, pts, y, c)
	local area = 0
	for i, p in pts do
		local q = pts[i % #pts + 1]
		area += p[1] * q[2] - q[1] * p[2]
	end
	local out = {}
	for i, p in pts do
		out[if area > 0 then #pts - i + 1 else i] = V(p[1], y, p[2])
	end
	K:poly(out, c)
end

local function annulus(K, x, z, y, r1, r2, n, c, turn)
	for i = 1, n do
		local a, b = (i - 0.5) / n * 2 * pi + (turn or 0), (i + 0.5) / n * 2 * pi + (turn or 0)
		polyUp(K, { { x + cos(a) * r1, z + sin(a) * r1 }, { x + cos(a) * r2, z + sin(a) * r2 }, { x + cos(b) * r2, z + sin(b) * r2 }, { x + cos(b) * r1, z + sin(b) * r1 } }, y, c)
	end
end

-- Round drive that fills a square hole (half side R) left in the ground: 16-sided, flat edges R*0.4 wide meet the drives.
local function circleDrive(K, x, z, R, r, drive, inner, grass0)
	T(K, drive)
	local y, k = 0.4, 1 / cos(pi / 16)
	annulus(K, x, z, y, r * k, R * k, 16, drive)
	local pts = {}
	for i = 1, 16 do
		local a = (i - 0.5) / 16 * 2 * pi
		pts[i] = { x + cos(a) * r * k, z + sin(a) * r * k }
	end
	if not isLawn(inner) then
		polyUp(K, pts, y, inner)
	end
	for q = 0, 3 do
		local sx, sz = if q == 0 or q == 3 then 1 else -1, if q < 2 then 1 else -1
		local p = { { x + sx * R, z + sz * R } }
		for i = 1, 4 do
			local a = q * pi / 2 + (i - 0.5) / 16 * 2 * pi
			table.insert(p, { x + cos(a) * R * k, z + sin(a) * R * k })
		end
		for i = 2, if isLawn(grass0) then 1 else 4 do
			polyUp(K, { p[1], p[i], p[i + 1] }, y, grass0)
		end
	end
end

-- Estate wall with pillars.
local function estate(K, x0, z0, x1, z1, h, c, cap, n)
	local alongX = math.abs(x1 - x0) > math.abs(z1 - z0)
	local len, cx, cz = math.abs(x1 - x0) + math.abs(z1 - z0), (x0 + x1) / 2, (z0 + z1) / 2
	tb(K, c, cx, 0.3, cz, if alongX then len else 1.4, h, if alongX then 1.4 else len, { skip = "t" })
	tb(K, cap, cx, h + 0.3, cz, if alongX then len else 2.2, 0.7, if alongX then 2.2 else len, { bottom = true })
	for i = 0, n do
		local t = i / n
		local px, pz = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
		tb(K, c, px, 0.3, pz, 2.6, h + 1.2, 2.6, { skip = "t" })
		tb(K, cap, px, h + 1.5, pz, 3.2, 0.8, 3.2, { bottom = true, taper = 0.7 })
	end
end

local function gatePost(K, x, z, h, c, cap)
	tb(K, c, x, 0.3, z, 4, h, 4, { skip = "t" })
	tb(K, cap, x, h + 0.3, z, 5, 1, 5, { bottom = true })
	tb(K, C.dark, x, h + 1.3, z, 1.2, 0.4, 1.2)
	Lit(K, "#ffdc9c"):box(x, h + 1.7, z, 1.8, 2.2, 1.8, { bottom = true, taper = 0.8 })
	tb(K, C.dark, x, h + 3.9, z, 2.2, 0.8, 2.2, { bottom = true, taper = 0.4 })
end

local function column(K, x, z, y0, y1, r, c, n)
	tb(K, c, x, y0, z, r * 2.6, 0.9, r * 2.6)
	T(K, c):cyl(x, y0 + 0.9, z, r, y1 - y0 - 2, n or 8, { r2 = r * 0.84, noTop = true })
	tb(K, c, x, y1 - 1.1, z, r * 2.5, 1.1, r * 2.5, { bottom = true })
end

local function gazebo(K, x, z, r, c, roof)
	T(K, C.conc):cyl(x, 0.4, z, r + 1, 1, 8)
	for i = 1, 8 do
		local a = (i - 0.5) / 8 * 2 * pi
		tb(K, c, x + cos(a) * r * 0.92, 1.4, z + sin(a) * r * 0.92, 0.9, 9, 0.9, { skip = "t" })
	end
	T(K, c):cyl(x, 10.2, z, r + 0.6, 1, 8, { bottom = true })
	T(K, roof)
	lathe(K, x, z, { { 11.2, r + 1.6 }, { 16, 0 } }, 8, { turn = 22.5, facet = 0.04, bottom = true })
	tb(K, C.yellow, x, 15.6, z, 0.6, 1.8, 0.6)
end

local function fountain(K, x, z, r, c, h)
	T(K, c):cyl(x, 0.4, z, r, 2, 12, { top = c })
	T(K, C.water):cyl(x, 2.2, z, r - 1, 0.45, 12)
	T(K, c):cyl(x, 2.6, z, 1.3, h * 0.35, 6)
	T(K, c):cyl(x, 2.6 + h * 0.35, z, 1.6, 1.3, 8, { r2 = r * 0.5, bottom = true, top = C.water })
	T(K, c):cyl(x, 3.9 + h * 0.35, z, 0.7, h * 0.22, 6)
	T(K, c):cyl(x, 3.9 + h * 0.57, z, 0.8, 0.8, 8, { r2 = r * 0.26, bottom = true, top = C.water })
	T(K, "#d3f0f7")
	lathe(K, x, z, { { 4.7 + h * 0.57, 0.7 }, { 4.7 + h, 0 } }, 5)
end

-- Lines, net and cage of a tennis court (long side along Z); its colour comes from the ground() rectangles.
local function tennis(K, x, z, w, d)
	T(K, C.white)
	local function ln(x0, z0, x1, z1)
		K:quad(V(x + x0, 0.62, z + z0), V(x + x0, 0.62, z + z1), V(x + x1, 0.62, z + z1), V(x + x1, 0.62, z + z0))
	end
	local a, b, i = w / 2 - 5, d / 2 - 8, w / 2 - 8
	for s = -1, 1, 2 do
		ln(s * a - 0.3, -b, s * a + 0.3, b)
		ln(s * i - 0.3, -b, s * i + 0.3, b)
		ln(-a, s * b - 0.3, a, s * b + 0.3)
		ln(-i, s * b * 0.5 - 0.3, i, s * b * 0.5 + 0.3)
	end
	ln(-0.3, -b * 0.5, 0.3, b * 0.5)
	tb(K, C.white, x, 0.4, z, w - 8, 3, 0.4)
	for s = -1, 1, 2 do
		tb(K, C.dark, x + s * (w / 2 - 4), 0.4, z, 0.7, 3.4, 0.7)
	end
	for s = -1, 1, 2 do
		for _, f in { 0.1, 5, 9.6 } do
			tb(K, C.green, x, 0.3 + f, z + s * d / 2, w, 0.35, 0.35, { bottom = true })
			tb(K, C.green, x + s * w / 2, 0.3 + f, z, 0.35, 0.35, d, { bottom = true })
		end
		for j = 0, 4 do
			tb(K, C.green, x + w * (j / 4 - 0.5), 0.3, z + s * d / 2, 0.6, 10.4, 0.6)
			tb(K, C.green, x + s * w / 2, 0.3, z + d * (j / 4 - 0.5), 0.6, 10.4, 0.6)
		end
	end
end

local function helipad(K, x, z, r)
	T(K, C.conc):cyl(x, 0.3, z, r, 1.5, 12, { top = "#565b63" })
	T(K, C.white)
	annulus(K, x, z, 2, r * 0.72, r * 0.8, 12, C.white)
	for s = -1, 1, 2 do
		K:quad(V(x + s * r * 0.26 - 1.2, 2, z - r * 0.4), V(x + s * r * 0.26 - 1.2, 2, z + r * 0.4), V(x + s * r * 0.26 + 1.2, 2, z + r * 0.4), V(x + s * r * 0.26 + 1.2, 2, z - r * 0.4))
	end
	K:quad(V(x - r * 0.26 + 1.2, 2, z - 1.2), V(x - r * 0.26 + 1.2, 2, z + 1.2), V(x + r * 0.26 - 1.2, 2, z + 1.2), V(x + r * 0.26 - 1.2, 2, z - 1.2))
	for i = 1, 6 do
		local a = i / 6 * 2 * pi
		Lit(K, "#9fe8ff"):box(x + cos(a) * r * 0.92, 1.8, z + sin(a) * r * 0.92, 1, 0.6, 1)
	end
end

-- Homes ----------------------------------------------------------------------------------------------------------------

def("HS_A", function(K) -- ranch
	K:size(90, 120, 26)
	K.tints = { "#d9cdb0", "#c9d3cf", "#b7c4a9", "#d8b79a", "#a9bccb", "#e6ddcb", "#c7a98c" }
	local roof = "#5b5149"
	ground(K, 90, 120, "#6fae5a", {
		{ 15, -60, 37, -19, C.drive }, { -1, -42, 15, -37, C.path }, { -1, -37, 5, -16, C.path }, { -34, 16, 12, 50, C.pave },
	})
	mass(K, -9, 2, 52, 28, function()
		body(K, 0, 12.4)
		plinth(K, 3.2, C.stone, 0.5)
		corners(K, 3.5, 9, C.white)
		gable(K, 0, 12.4, 0, 52, 7.5, 28, { roof = roof, oe = 2.4, cap = "#4a423b" })
		win(K, "f", -15, 4.6, 13, 6, { m = "vv", box = true })
		win(K, "f", -0.5, 4.6, 6, 6, { shut = C.slate })
		door(K, "f", 11, 1.4, 5, 8.4, C.red, { glass = true })
		door(K, "k", 0, 1.4, 10, 8.2, "#dfe4e6", { glass = true, dbl = true, step = 1 })
		wins(K, "k", { -17, 16 }, 4.8, 7, 5, { shut = C.slate })
		wins(K, "l", { -8, 8 }, 4.8, 5, 5, { shut = C.slate })
		chimney(K, -28, 0, 0, 24, 4.4, 8, C.stone)
	end)
	mass(K, 26, -1, 26, 36, function()
		body(K, 0, 12.4)
		plinth(K, 1.2, C.stone, 0.4)
		corners(K, 1.4, 11, C.white)
		gable(K, 0, 12.4, 0, 36, 7.8, 26, { yaw = 90, roof = roof, oe = 2.4, og = 2, cap = "#4a423b" })
		garage(K, "f", 0, 0.4, 18, 9, "#e8e4da")
		win(K, "f", 0, 14, 4, 3.4, { m = "v", sill = false })
		win(K, "r", 6, 5, 6, 4.6, { shut = C.slate })
		win(K, "k", 0, 5, 7, 4.6, { shut = C.slate })
	end)
	-- porch
	tb(K, C.conc, 1.5, 0.3, -15.6, 21, 1.1, 7.4)
	tb(K, C.conc, 2, 0.3, -20.2, 8, 0.6, 2)
	K:at(CFrame.new(1.5, 11.9, -12) * CFrame.Angles(rad(-9), 0, 0), function()
		tb(K, C.white, 0, 0, -3.9, 22.6, 1, 10.4, { bottom = true, top = roof })
	end)
	posts(K, { { -7.6, -18.4 }, { 1, -18.4 }, { 10.6, -18.4 } }, 1.2, 11.4, 1.3, C.white, C.stone)
	pool(K, -11, 37, 34, 17, { board = true })
	lounger(K, -16, 23.5, 180, C.orange)
	lounger(K, -11, 23.5, 180, C.orange)
	umbrella(K, 4, 23, 4, C.orange, C.white)
	yard(K, 90, 120, 8, 6.4, C.woodL, "board", 17)
	fence(K, 39.5, 8, 44.4, 8, 6.4, C.woodL, "board")
	fence(K, -44.4, 8, -37, 8, 6.4, C.woodL, "board")
	bed(K, -22, -17, 24, 3.2, { C.yellow, C.red, "#f2f0f0" }, 8)
	hedge(K, -43, -30, 2.6, 56, 3.4)
	hedge(K, 42.6, -30, 2.6, 56, 3.4)
	mailbox(K, 12.2, -56, C.blue)
	oak(K, -27, -40, 25, 10, 5)
	oak(K, 31, 41, 22, 9, 8)
	bush(K, 38, 22, 2.6, 4)
	bush(K, 24, 21, 2.2, 6, C.hedgeT)
	bins(K, 42, -8, C.green)
end)

def("HS_B", function(K) -- two-storey colonial
	K:size(90, 120, 42)
	K.tints = { "#eee9dc", "#cfd8dc", "#e8d9a8", "#b9c7b4", "#c9a08a", "#a8b8c8" }
	local roof, sh = "#46505c", "#2f4a40"
	ground(K, 90, 120, "#74b45c", {
		{ 20, -60, 39, -9, C.drive }, { -12, -60, -6, -20, "#c0705a" }, { -12, -20, 20, -16, "#c0705a" }, { -30, 15, 12, 30, C.pave },
	})
	mass(K, -9, 0, 50, 30, function()
		body(K, 0, 26)
		plinth(K, 1.8, C.brick, 0.5)
		band(K, 24.8, 1.3, C.white, 0.7)
		corners(K, 2, 23, C.white, 1.5)
		gable(K, 0, 26, 0, 50, 9.5, 30, { roof = roof, oe = 1.8, og = 1.2 })
		for _, u in { -19, -10, 10, 19 } do
			win(K, "f", u, 4, 4.4, 7, { shut = sh })
		end
		for _, u in { -19, -10, 0, 10, 19 } do
			win(K, "f", u, 16.4, 4.4, 6.2, { shut = sh })
		end
		for _, u in { -14, 0, 14 } do
			dormer(K, u, 27, -11, 5.6, 5.4, 9, { roof = roof })
		end
		door(K, "f", 0, 1.6, 5, 8.4, "#8c2f2c", { lamp = false })
		wins(K, "k", { -17, 17 }, 4, 7, 6.4, { m = "vvh" })
		K.nosill = true
		wins(K, "k", { -17, 0, 17 }, 16.4, 5, 6)
		door(K, "k", 0, 1.6, 10, 8.4, C.white, { glass = true, dbl = true, step = 1 })
		wins(K, "l", { -8, 8 }, 4, 4.4, 6.6)
		wins(K, "l", { -8, 8 }, 16.4, 4.4, 6)
		wins(K, "r", { -8, 8 }, 16.4, 4.4, 6)
		chimney(K, -26.4, 0, 0, 40, 3.6, 7, C.brick)
		chimney(K, 26.4, 0, 0, 40, 3.6, 7, C.brick)
		-- portico
		tb(K, C.conc, 0, 0.3, -18.6, 14, 1.4, 7.4)
		tb(K, C.conc, 0, 0.3, -23, 11, 0.7, 1.8)
		for _, u in { -5.6, -2.9, 2.9, 5.6 } do
			T(K, C.white):cyl(u, 1.7, -20.8, 0.8, 10.4, 6, { noTop = true })
		end
		tb(K, C.white, 0, 12, -18.6, 14, 1.4, 7.6, { bottom = true })
		gable(K, 0, 13.4, -18.6, 7.6, 3.4, 13.4, { yaw = 90, roof = roof, oe = 0.7, og = 0.6, thick = 0.7, fill = C.white })
		Lit(K, "#ffe2ae"):box(0, 9.6, -18.6, 1.2, 1.6, 1.2, { bottom = true })
	end)
	mass(K, 28.6, 4, 25, 26, function()
		body(K, 0, 12)
		plinth(K, 1.6, C.brick, 0.5)
		corners(K, 1.8, 10.4, C.white)
		gable(K, 0, 12, 0, 25, 7, 26, { roof = roof, oe = 1.6, og = 1 })
		garage(K, "f", 1, 0.4, 17, 9, C.white)
		win(K, "k", 0, 4.4, 7, 5)
		T(K, C.white):box(0, 18.6, 0, 4, 2.6, 4)
		hip(K, 0, 21.2, 0, 4, 2.6, 4, { roof = roof, oe = 0.7, thick = 0.4 })
	end)
	for s = -1, 1, 2 do
		hedge(K, -9 + s * 15.5, -18.2, 14, 3, 2.8)
		bush(K, -9 + s * 5.6, -27, 2.2, 5 + s, C.hedgeT, 2.6)
		bed(K, -9 + s * 5, -42, 2.6, 16, { "#e8e4f0", "#d9546a" }, 5, 4 + s)
	end
	oak(K, -31, -40, 28, 11, 21)
	oak(K, 10, -44, 22, 8, 23)
	yard(K, 90, 120, 10, 6, C.white, "board", 15)
	fence(K, -44.4, 10, -34, 10, 6, C.white, "board")
	fence(K, 41, 10, 44.4, 10, 6, C.white, "board")
	trampoline(K, 26, 42, 8)
	bbq(K, 5, 27)
	shed(K, -32, 49, 13, 11, 8, "#8c3d36", roof, 0)
	oak(K, -6, 47, 24, 9.5, 31, { n = 2 })
	hedge(K, 41.5, 38, 3, 40, 4)
	mailbox(K, 17.4, -56, C.dark)
end)

def("HS_C", function(K) -- craftsman
	K:size(90, 120, 32)
	K.tints = { "#8fa081", "#a7886a", "#7f95a3", "#c2a878", "#9c6b57", "#6f8580" }
	K.fc = C.cream
	local roof, wd = "#5a4438", "#7d5538"
	ground(K, 90, 120, "#69a854", {
		{ 22, -60, 38, 24, C.drive }, { -14, -60, -8, -28, C.path }, { 14, 24, 42, 28, C.drive }, { -30, 24, 8, 34, C.pave },
	})
	mass(K, -10, 4, 46, 36, function()
		body(K, 0, 13)
		plinth(K, 2.6, C.stoneD, 0.5)
		corners(K, 2.8, 10.4, C.cream)
		gable(K, 0, 13, 0, 46, 13, 36, { roof = roof, trim = C.cream, oe = 3, og = 2.6, thick = 1.1 })
		for s = -1, 1, 2 do -- knee braces and gable windows
			for _, z in { -14, 0, 14 } do
				local y = 13 + 13 * (1 - math.abs(z) / 18) - 1
				beam(K, V(s * 23, y - 3, z), V(s * 25.2, y, z), 0.8, 0.8, wd)
			end
			local side = if s < 0 then "l" else "r"
			wins(K, side, { -4, 4 }, 15.4, 4.6, 5)
			wins(K, side, { -10, 9 }, 4.8, 5.4, 5.6)
		end
		dormer(K, 0, 17, -13, 22, 6.6, 12, { roof = roof, trim = C.cream, shed = true, n = 4, m = "h", pitch = 12 })
		dormer(K, 0, 0, 0, 0.1, 0.1, 0.1, { roof = roof, n = 0, shed = true })
		win(K, "f", -13, 4.8, 12, 6, { m = "vvh" })
		win(K, "f", 12, 4.8, 8, 6, { m = "vh" })
		door(K, "f", 1, 2.4, 5, 8.4, "#8a4a2c", { glass = true, fc = C.cream })
		wins(K, "k", { -15, 15 }, 4.8, 7, 5.6, { m = "vh" })
		door(K, "k", 0, 2.4, 9, 8.2, C.cream, { glass = true, dbl = true, step = 2 })
		dormer(K, 0, 0, 0, 0.1, 0.1, 0.1, { roof = roof, n = 0, shed = true })
		chimney(K, -12, 9, 14, 30, 4, 4, C.stoneD)
	end)
	-- deep porch
	tb(K, C.stoneD, -10, 0.3, -20, 40, 2.1, 12, { top = "#a88a6c" })
	steps(K, -10, -26, 9, 0.3, 2.4, 2, 1.8, C.conc)
	gable(K, -10, 13, -21, 14, 7.4, 38, { yaw = 90, roof = roof, trim = C.cream, oe = 2.2, og = 1.4, thick = 1, fill = wd })
	tb(K, C.cream, -10, 11.8, -26.4, 40, 1.4, 1.6, { bottom = true })
	for _, x in { -28.4, -15.6, -4.4, 8.4 } do
		tb(K, C.stoneD, x, 0.3, -26.2, 3, 5.4, 3, { top = C.conc })
		tb(K, C.cream, x, 5.7, -26.2, 2.2, 6.2, 2.2, { taper = 0.68, skip = "t" })
	end
	for s = -1, 1, 2 do
		rail(K, -10 + s * 7, -26.2, -10 + s * 17, -26.2, 2.4, 3, C.cream, nil, 2.2)
	end
	mass(K, -10, -21, 38, 14, function()
		win(K, "f", 0, 14.6, 5, 3, { m = "vv", sill = false, out = 0.5 })
	end)
	-- detached garage
	mass(K, 28, 40, 24, 24, function()
		body(K, 0, 11)
		plinth(K, 1.2, C.stoneD, 0.4)
		gable(K, 0, 11, 0, 24, 8, 24, { yaw = 90, roof = roof, trim = C.cream, oe = 2, og = 2 })
		garage(K, "f", 0, 0.4, 16, 8.8, wd)
		win(K, "f", 0, 12.4, 4, 3, { m = "v", sill = false })
		win(K, "l", 0, 4.4, 5, 4.6)
	end)
	veg(K, -30, 48, 20, 15, 4, 0)
	bbq(K, 2, 31)
	picnic(K, -20, 30, C.wood, 0)
	yard(K, 90, 120, 22, 6, wd, "board", 16)
	fence(K, -44.4, 22, -33, 22, 6, wd, "board")
	oak(K, -34, -42, 30, 12, 41)
	oak(K, 4, 50, 22, 9, 43)
	bush(K, -28, -30, 2.6, 7)
	bush(K, -22.6, -30, 2, 9, C.hedgeT)
	bush(K, 2, -30, 2.2, 3, C.hedgeT)
	bush(K, 7, -30, 2.7, 2)
	bed(K, 10, -48, 16, 5, { C.orange, C.yellow, "#c04a7a" }, 8, 5)
	pine(K, 40, -30, 24, 5, 3)
	mailbox(K, 19.4, -56, wd)
	bins(K, 19, 28, C.green)
end)

def("HS_D", function(K) -- modern cube
	K:size(90, 120, 33)
	K.tints = { "#f2f1ec", "#dcdcd8", "#e9e2d4", "#c9d0d4", "#b9b4aa" }
	K.fc, K.nosill = C.char, true
	local wd, cc = "#9a6a43", "#a5a7a8"
	ground(K, 90, 120, "#7ab560", {
		{ 14, -60, 38, -16, "#a9abad" }, { 0, -60, 7, -16, "#c9cbcb" }, { -40, -18, 7, -12, "#d9d2c2" }, { -40, 20, 40, 32, "#c4c0b6" }, { -36, 32, 20, 50, "#c4c0b6" },
	})
	mass(K, -11, 4, 50, 32, function() -- ground floor
		body(K, 0, 13)
		plinth(K, 0.8, C.char, 0.3)
		flat(K, 13, 1.6, C.char, cc, 0.5)
		win(K, "f", -14, 1.6, 18, 9.4, { m = "vv" })
		planks(K, "f", 2, 0.4, 12, 12.6, wd, 8)
		win(K, "k", -13, 1, 20, 10, { m = "vv" })
		win(K, "k", 11, 1, 20, 10, { m = "vv" })
		win(K, "l", 2, 5, 14, 5, { m = "v" })
	end)
	mass(K, -19, 0, 40, 32, function() -- floating upper box
		body(K, 14.4, 12.6, nil, { bottom = true })
		flat(K, 27, 1.8, C.white, cc, 0.3)
		tb(K, C.white, 0, 13.9, 0, 41, 0.9, 33, { bottom = true })
		win(K, "f", -8, 17, 18, 7.4, { m = "vv", out = 1, t = 0.8 })
		win(K, "f", 12, 17, 6, 7.4, { m = "h", out = 1, t = 0.8 })
		planks(K, "l", 0, 15.6, 14, 10.4, wd, 9)
		win(K, "l", -11, 17, 5, 7, { m = "" })
		win(K, "k", -8, 17, 16, 7.4, { m = "vv" })
		win(K, "k", 11, 17, 8, 7.4, { m = "v" })
		win(K, "r", 6, 17, 10, 7.4, { m = "v" })
		acunit(K, 9, 27.8, 6, 4)
		T(K, C.steel):box(-9, 27.8, 4, 9, 1.2, 14)
		K:layer("lit"):color("#ffe9c4"):box(-9, 29, 4, 7.6, 0.5, 12.6)
	end)
	-- stone fin by the entry
	tb(K, C.stoneD, 5.6, 0.3, -9, 4, 31.5, 14)
	tb(K, shade(C.stoneD, 0.15), 5.6, 31.8, -9, 4.8, 0.8, 14.8, { bottom = true })
	mass(K, 0.4, 4, 6.6, 32, function()
		door(K, "f", 0, 0.8, 5, 9, C.yellow, { fc = C.char, lamp = false, step = 0 })
		tb(K, C.char, 0, 11, -18.6, 8, 0.8, 6, { bottom = true })
	end)
	mass(K, 26, 1, 24, 32, function() -- garage with roof terrace
		body(K, 0, 11.6)
		plinth(K, 0.8, C.char, 0.3)
		tb(K, C.char, 0, 11.6, 0, 25.4, 1.4, 33.4, { bottom = true, top = "#b08a64" })
		garage(K, "f", 0, 0.4, 19, 9, wd, { fc = C.char })
		rail(K, -12, -16, 12, -16, 13, 3.4, C.char, "glass")
		rail(K, 12, -16, 12, 16, 13, 3.4, C.char, "glass")
		rail(K, -12, 16, 12, 16, 13, 3.4, C.char, "glass")
		win(K, "r", 0, 5, 12, 4, { m = "vv" })
		door(K, "k", 0, 0.8, 9, 9, C.char, { glass = true, dbl = true, fc = C.char })
	end)
	K:at(CFrame.new(28, 12.6, 6), function()
		umbrella(K, 0, 0, 4.4, C.white, C.char)
	end)
	pool(K, -8, 41, 48, 13, { rim = "#e6e4de" })
	for i = 0, 2 do
		lounger(K, -24 + i * 6, 28.5, 180, C.char)
	end
	pergola(K, 31, 41, 16, 16, 10, C.char, 6)
	tb(K, C.white, 31, 0.4, 45.6, 12, 2, 3)
	tb(K, "#6d8fa6", 31, 2.4, 45.6, 11.6, 0.6, 2.8)
	firepit(K, 31, 38, 2.2)
	planter(K, -24, -20.6, 28, 4, 2.6, "#8f9296", C.hedgeT)
	planter(K, 10.4, -40, 4, 26, 2, "#8f9296", "#8fb65c")
	for i = 1, 5 do
		grass(K, -40 + i * 6, -29 - i % 2 * 4, 3.4, nil, i)
	end
	cypress(K, -42, -10, 24, 3.4, 4)
	cypress(K, -42, 0, 26, 3.4, 7)
	oak(K, -28, -46, 24, 9.5, 52)
	yard(K, 90, 120, 12, 7, "#6e5a48", "board", 22)
	fence(K, 38, 12, 44.4, 12, 7, "#6e5a48", "board")
	mailbox(K, 11, -57, C.char)
end)

def("HS_E", function(K) -- split-level
	K:size(90, 120, 32)
	K.tints = { "#d8c9a4", "#a9b8a2", "#cdb39a", "#b5c3cb", "#d9d4c8", "#c7a57e" }
	local roof, br = "#6a4a40", "#a4604a"
	ground(K, 90, 120, "#6bac57", {
		{ -34, -60, -14, -16, C.drive }, { -14, -38, 6, -33, C.path }, { 1, -33, 6, -22, C.path }, { -8, 17, 34, 32, C.pave },
	})
	mass(K, -20, 1, 40, 32, function() -- garage below, bedrooms above
		tb(K, br, 0, 0.3, 0.6, 39, 11, 30.8, { skip = "t" })
		body(K, 11, 11.6, nil, { bottom = true })
		band(K, 10.8, 0.9, C.white, 0.5)
		corners(K, 11.6, 11, C.white)
		gable(K, 0, 22.6, 0, 40, 7.6, 32, { roof = roof, oe = 2.2, cap = "#573b33" })
		wins(K, "f", { -12, 0, 12 }, 14, 6, 5.6, { shut = "#5e6f52" })
		wins(K, "k", { -12, 0, 12 }, 14, 5, 5.6)
		wins(K, "l", { -8, 8 }, 14, 5, 5.6)
		wins(K, "k", { -10, 10 }, 3.4, 6, 4.6)
	end)
	mass(K, -20, 1.6, 39, 30.8, function()
		garage(K, "f", -4, 0.4, 18, 8.6, C.cream)
		door(K, "f", 13, 0.6, 4.4, 8, "#5e6f52", { lamp = false })
	end)
	mass(K, 19, 3, 38, 28, function() -- living level
		tb(K, br, 0, 0.3, 0, 38.8, 5, 28.8)
		body(K, 5, 12)
		corners(K, 5.3, 11.8, C.white)
		gable(K, 0, 17, 0, 38, 7, 28, { roof = roof, oe = 2.2, cap = "#573b33" })
		door(K, "f", -15, 5.4, 5, 8.4, "#c98a2b", { glass = true })
		wins(K, "r", { -6, 6 }, 8, 5, 5.6)
		door(K, "k", -8, 5.4, 10, 8.4, C.white, { glass = true, dbl = true })
		win(K, "k", 9, 8.2, 8, 5.6, { m = "vv" })
		chimney(K, 20.6, 0, 0, 29, 3.6, 7, br)
		-- bow window
		P(K):prism({ { -1, -14 }, { 1, -17 }, { 13, -17 }, { 15, -14 } }, 5, 14.6, { noTop = true, bottom = true })
		T(K, roof):prism({ { -2, -13.6 }, { 0, -18 }, { 14, -18 }, { 16, -13.6 } }, 14.6, 17, { bottom = true, scale = 0.75, about = { 7, -13 } })
	end)
	mass(K, 26, -9, 12, 10, function()
		wins(K, "f", { -3.6, 3.6 }, 8, 5.4, 5.2, { m = "h" })
	end)
	-- entry stairs
	tb(K, C.conc, 4, 0.3, -14.4, 8, 5, 6.8)
	steps(K, 4, -17.8, 8, 0.3, 5.3, 4, 1.7, C.conc)
	rail(K, 7.8, -17.6, 7.8, -11, 5.3, 3.2, C.white, nil, 2)
	tb(K, C.white, 4, 14.8, -14, 9.6, 0.9, 7.6, { bottom = true, top = roof })
	posts(K, { { 0.2, -17.2 }, { 7.8, -17.2 } }, 5.3, 14.8, 0.9, C.white)
	-- deck behind
	deck(K, 11, 22.4, 24, 11, 5, C.woodL)
	rail(K, -0.6, 27.6, 22.6, 27.6, 5, 3.2, C.white, nil, 2.6)
	rail(K, 22.6, 17.4, 22.6, 27.6, 5, 3.2, C.white, nil, 2.6)
	steps(K, -1, 22, 6, 0.3, 5, 4, 1.6, C.woodL, 90)
	K:at(CFrame.new(14, 4.6, 0), function()
		umbrella(K, 0, 22, 4, C.red, C.woodL)
	end)
	playset(K, -22, 44, 12, C.blue, C.red)
	T(K, C.woodL)
	tray(K, 14, 0.3, 46, 11, 11, 1.4, 0.8, "#ead9a6", 0.8)
	tb(K, C.red, 12, 1.1, 47, 1.6, 1.4, 1.6, { taper = 0.7 })
	tb(K, C.blue, 16, 1.1, 44, 1.4, 1.2, 1.4, { taper = 0.7 })
	yard(K, 90, 120, 14, 6, "#b98a5c", "board", 15)
	fence(K, -44.4, 14, -40, 14, 6, "#b98a5c", "board")
	fence(K, 38, 14, 44.4, 14, 6, "#b98a5c", "board")
	oak(K, 26, -42, 28, 11, 61)
	oak(K, 34, 46, 24, 9.5, 64)
	hedge(K, 25, -17.6, 22, 3, 3)
	bush(K, -40, -20, 2.8, 8)
	bush(K, -40, -27, 2.2, 2, C.hedgeT)
	bed(K, 13, -30, 18, 4, { "#d9546a", "#f0e8f0", C.yellow }, 8, 9)
	mailbox(K, -11, -56, C.red)
	bins(K, -42.4, -6, C.blue)
end)

def("HS_F", function(K) -- A-frame
	K:size(90, 120, 42)
	K.tints = { "#b98352", "#8d6242", "#c79a63", "#7a5a48", "#a4694a" }
	K.fc = C.cream
	local roof, top = "#3f5a55", 37.4
	ground(K, 90, 120, "#64a052", {
		{ 20, -60, 38, 16, "#c9b48c" }, { -11, -60, -5, -31, C.path },
	})
	mass(K, -8, 2, 36, 42, function()
		P(K):box(0, 0, 0, 36, 1.4, 42, { skip = "t" })
		gable(K, 0, 1.4, 0, 42, 36, 36, { yaw = 90, roof = roof, trim = C.cream, oe = 0.9, og = 3, thick = 2, cap = "#2f4541" })
		for _, side in { "f", "k" } do
			wall(K, side, 0, 0, function()
				tb(K, C.cream, 0, 12.8, -0.4, 24, 1.1, 0.8, { skip = "k", bottom = true })
				if side == "f" then
					K:layer("lit")
					K:poly({ V(0, 15, -0.2), V(-8.8, 15, -0.2), V(0, 32.8, -0.2) }, "#ffd592")
					K:poly({ V(8.8, 15, -0.2), V(0, 15, -0.2), V(0, 32.8, -0.2) }, "#ffe2ae")
					for s = -1, 1, 2 do
						beam(K, V(s * 9.4, 14.6, -0.4), V(0, 33.8, -0.4), 0.8, 0.9, C.cream)
					end
					tb(K, C.cream, 0, 15, -0.4, 0.7, 18, 0.8, { skip = "k" })
					tb(K, C.cream, 0, 22, -0.4, 10.6, 0.7, 0.8, { skip = "k", bottom = true })
					tb(K, C.cream, 0, 14.3, -0.4, 18.8, 0.8, 0.8, { skip = "k", bottom = true })
				end
			end)
		end
		door(K, "f", 0, 2.2, 5.4, 8.4, "#2f6f78", { glass = true, lamp = false })
		wins(K, "f", { -8, 8 }, 3.8, 6.6, 6.8, { m = "v" })
		door(K, "k", 0, 2.2, 10, 8.4, C.cream, { glass = true, dbl = true, step = 1 })
		win(K, "k", 0, 16.4, 9, 6, { m = "vv" })
		win(K, "k", 0, 25.4, 3.4, 3.4, { m = "v" })
		-- balcony
		tb(K, C.woodD, 0, 12.6, -24, 23, 0.9, 6.4, { bottom = true, top = C.woodL })
		rail(K, -11.2, -26.8, 11.2, -26.8, 13.5, 3.2, C.cream, nil, 2.4)
		for s = -1, 1, 2 do
			tb(K, C.cream, s * 10.8, 2.2, -26.6, 0.9, 10.4, 0.9, { skip = "t" })
			-- roof windows
			for _, z in { -8, 8 } do
				K:at(CFrame.new(s * 9.5, top + 2 - 19, z) * CFrame.Angles(0, 0, -s * math.atan(2)), function()
					tb(K, C.cream, 0, -0.4, 0, 6.6, 0.9, 5.4)
					Lit(K):box(0, 0.4, 0, 5.2, 0.35, 4)
				end)
			end
		end
		T(K, C.char):cyl(6, 26, 12, 1.1, 14, 6)
		T(K, C.char)
		lathe(K, 6, 12, { { 40.4, 1.8 }, { 41.6, 0 } }, 6, { bottom = true })
	end)
	deck(K, -8, -25.4, 40, 12, 2.2, C.woodL)
	steps(K, -8, -31.4, 9, 0.3, 2.2, 1, 1.8, C.wood)
	deck(K, -8, 28.6, 34, 11, 1.9, C.woodL)
	hottub(K, -20, 29, 4.4)
	lounger(K, -2, 29, 200, C.cream)
	lounger(K, 4, 29, 160, C.cream)
	-- carport with firewood
	posts(K, { { 21, -6 }, { 37, -6 }, { 21, 14 }, { 37, 14 } }, 0.4, 11.4, 1.2, C.wood)
	tb(K, C.woodD, 29, 11.4, 4, 21, 1.3, 25, { bottom = true, top = roof })
	for i = 0, 2 do
		for j = 0, 3 - i do
			T(K, if (i + j) % 2 == 0 then C.wood else C.woodD):wheel(26 + j * 2.1 + i * 1.05, 1.5 + i * 1.75, 13, 1.05, 0.1, 6)
		end
	end
	for i = 0, 2 do
		for j = 0, 3 - i do
			K:at(CFrame.new(26 + j * 2.1 + i * 1.05, 1.5 + i * 1.75, 13) * CFrame.Angles(0, pi / 2, 0), function()
				T(K, C.woodL):wheel(0, 0, 0, 1.05, 4, 6)
			end)
		end
	end
	firepit(K, 18, 42, 2.6)
	for i = 1, 3 do
		local a = i * 2.1 + 0.4
		K:at(CFrame.new(18 + cos(a) * 7, 1.4, 42 + sin(a) * 7) * CFrame.Angles(0, pi / 2 - a, 0), function()
			T(K, C.woodD):wheel(0, 0, 0, 1.1, 6, 6)
		end)
	end
	pine(K, -36, -38, 34, 7.5, 71)
	pine(K, -30, -50, 24, 6, 72)
	pine(K, -40, -12, 28, 4.6, 73)
	pine(K, -34, 48, 36, 8, 74)
	pine(K, 38, 50, 30, 6.5, 75)
	pine(K, 40, 32, 22, 5, 76)
	fence(K, -44.4, -59.4, -11, -59.4, 3.6, C.wood, "rail", 11)
	fence(K, -5, -59.4, 20, -59.4, 3.6, C.wood, "rail", 12)
	yard(K, 90, 120, -59, 3.6, C.wood, "rail", 17)
	T(K, C.stone):blob(-36, 1, -20, 3, 2, 2.6, 5, 0.15)
	T(K, C.stoneD):blob(-32, 0.8, -23, 1.8, 1.3, 1.6, 8, 0.15)
	mailbox(K, 17, -56, "#2f6f78")
end)

def("HS_G", function(K) -- Mediterranean
	K:size(90, 120, 42)
	K.tints = { "#ecdcb8", "#e8c391", "#f2ece0", "#e3b08a", "#dcc9a4", "#e9cfc0" }
	K.fc = "#efe3cb"
	local roof, wd = "#c4623e", "#7a4a30"
	ground(K, 90, 120, "#7bb25a", {
		{ 18, -60, 38, -12, "#d3bd98" }, { -34, -42, 18, -18, "#dcc9a6" }, { -12, -60, -4, -42, "#dcc9a6" }, { -34, 20, 20, 54, "#dcc9a6" },
	})
	mass(K, -8, 6, 32, 28, function()
		body(K, 0, 25)
		plinth(K, 1.4, "#b99a74", 0.4)
		band(K, 13.4, 0.9, "#efe3cb", 0.4)
		hip(K, 0, 25, 0, 32, 7, 28, { roof = roof, trim = wd, oe = 2.4 })
		for _, u in { -10, 0, 10 } do
			archwin(K, "f", u, 16.4, 4.4, 7)
		end
		wins(K, "k", { -10, 0, 10 }, 16.4, 5, 6, { sill = false })
		archwin(K, "k", -9, 1.4, 7, 10, { sill = false })
		archwin(K, "k", 0, 1.4, 7, 10, { sill = false })
		archwin(K, "k", 9, 1.4, 7, 10, { sill = false })
		win(K, "l", 4, 16.4, 4.4, 6)
		archwin(K, "f", 0, 1.4, 6, 9.4, { fill = wd, sill = false })
		wins(K, "f", { -10, 10 }, 4, 5, 6)
		arcade(K, 0, 0.4, -22.6, 3, 10, 13, 2, 1.6)
		P(K):box(-15.2, 0.4, -17.4, 1.6, 13, 9, { skip = "t" })
		tb(K, "#efe3cb", 0, 13.4, -18.4, 33.6, 1.2, 10, { bottom = true, top = "#cf9a74" })
		rail(K, -15.8, -22.6, 15.8, -22.6, 14.6, 3, "#efe3cb", nil, 3.4)
		tb(K, "#cf9a74", 0, 0.3, -18, 32, 1, 10)
	end)
	mass(K, -31, 6, 18, 24, function()
		body(K, 0, 13)
		plinth(K, 1.4, "#b99a74", 0.4)
		hip(K, 0, 13, 0, 18, 5, 24, { roof = roof, trim = wd, oe = 2 })
		archwin(K, "f", 0, 3, 7, 8)
		win(K, "l", 0, 4, 7, 5.4)
		win(K, "k", 0, 4, 7, 5.4)
	end)
	mass(K, 13, -6, 13, 13, function() -- tower
		body(K, 0, 31)
		plinth(K, 1.4, "#b99a74", 0.5)
		band(K, 21.6, 1, "#efe3cb", 0.5)
		hip(K, 0, 31, 0, 13, 7, 13, { roof = roof, trim = wd, oe = 1.8 })
		for _, s in { "f", "l", "r", "k" } do
			archwin(K, s, 0, 23.6, 4.4, 5.6)
		end
		archwin(K, "f", 0, 4, 4.4, 8)
		win(K, "f", 0, 15, 3.6, 4)
		tb(K, C.yellow, 0, 39, 0, 0.5, 2.6, 0.5)
	end)
	mass(K, 30, 4, 22, 28, function() -- garage
		body(K, 0, 12)
		plinth(K, 1.4, "#b99a74", 0.4)
		hip(K, 0, 12, 0, 22, 6, 28, { roof = roof, trim = wd, oe = 2 })
		garage(K, "f", 1, 0.4, 16, 8.6, wd, { glass = false })
		wins(K, "r", { -7, 7 }, 4, 5, 5)
		win(K, "k", 0, 4, 7, 5)
	end)
	-- fountain
	T(K, "#e3d6bb"):cyl(-8, 0.4, -31, 5.4, 1.8, 10, { top = C.water })
	T(K, "#e3d6bb"):cyl(-8, 2.2, -31, 0.9, 2.4, 6)
	T(K, "#e3d6bb"):cyl(-8, 4.4, -31, 1.4, 1, 8, { r2 = 2.6, bottom = true, top = C.water })
	T(K, "#bfeaf4")
	lathe(K, -8, -31, { { 5.4, 0.7 }, { 8, 0 } }, 5)
	pool(K, -8, 39, 34, 16, { rim = "#efe3cb" })
	lounger(K, -29, 36, 270, "#d8794a")
	lounger(K, -29, 42, 270, "#d8794a")
	pergola(K, 32, 38, 18, 18, 10, wd, 6)
	picnic(K, 32, 38, wd, 90)
	palm(K, -30, -36, 28, 9, 81, { short = true, fronds = 7 })
	palm(K, 12, -46, 24, 8, 82, { short = true, fronds = 7 })
	palm(K, 15, 49, 26, 8.5, 83, { short = true, fronds = 7, dir = 4.7 })
	for i, x in { -40, -34, -28 } do
		cypress(K, x, 24.5, 20 + i * 2, 2.6, i)
	end
	-- walls round the lot
	for s = -1, 1, 2 do
		P(K):box(s * 44.2, 0.3, 36, 1.2, 6, 47.4)
		tb(K, roof, s * 44.2, 6.3, 36, 1.6, 0.6, 47.6, { bottom = true })
	end
	P(K):box(0, 0.3, 59.2, 87.6, 6, 1.2)
	tb(K, roof, 0, 6.3, 59.2, 87, 0.6, 1.6, { bottom = true })
	hedge(K, -26, -57, 26, 3, 3)
	hedge(K, 6, -57, 18, 3, 3)
	bed(K, -39.5, -28, 5, 22, { "#d8407a", "#e8803a", "#f0d050" }, 7, 7)
	mailbox(K, 15.6, -56, roof)
end)

def("HS_H", function(K) -- modern farmhouse with wraparound porch
	K:size(90, 120, 40)
	K.tints = { "#f4f2ec", "#dfe3df", "#c7cfc3", "#a4473c", "#d9ceb8", "#8e9ba3" }
	K.fc, K.nosill = "#2c2f34", true
	local roof, blk = "#3a3f46", "#2c2f34"
	ground(K, 90, 120, "#79ad54", {
		{ -40, -60, -20, 12, "#c8b892" }, { 9, -60, 15, -27, "#c8b892" }, { -20, -34, 15, -29, "#c8b892" },
	})
	mass(K, 12, 4, 44, 30, function()
		body(K, 0, 24)
		plinth(K, 1.8, C.stone, 0.4)
		corners(K, 2, 22, C.white, 1.2)
		gable(K, 0, 24, 0, 44, 11, 30, { roof = roof, trim = C.white, oe = 1.6, og = 1.6 })
		for _, u in { -17, -8, 1 } do
			win(K, "f", u, 16, 4.6, 6, { m = "c" })
		end
		wins(K, "f", { -16, -8 }, 4, 4.8, 7, { m = "c" })
		door(K, "f", 1, 1.9, 5, 8.6, "#c23b32", { glass = true })
		wins(K, "r", { -8, 8 }, 4, 5, 7)
		wins(K, "r", { -8, 0, 8 }, 16, 4.6, 6)
		wins(K, "l", { -8, 8 }, 16, 4.6, 6)
		wins(K, "k", { -14, 0, 14 }, 16, 5, 6)
		door(K, "k", -6, 1.9, 10, 8.6, blk, { glass = true, dbl = true, step = 1 })
		win(K, "k", 12, 4.4, 10, 6, { m = "vv" })
		chimney(K, -23, 2, 0, 38, 3.4, 6, C.stone)
	end)
	mass(K, 25, -15.6, 18, 11, function() -- gabled front wing
		body(K, 0, 24)
		plinth(K, 1.8, C.stone, 0.4)
		corners(K, 2, 22, C.white, 1.2)
		gable(K, 0, 24, 6, 22, 9.6, 18, { yaw = 90, roof = roof, trim = C.white, oe = 1.4, og = 1.6 })
		win(K, "f", 0, 3.6, 11, 7.6, { m = "vvh" })
		win(K, "f", 0, 15.6, 8, 6.4, { m = "vh" })
		win(K, "f", 0, 26, 2.8, 3.6, { m = "" })
		tb(K, blk, 0, 12.6, -6.4, 13.4, 0.8, 2.8, { bottom = true })
	end)
	-- porch round the left front corner
	deck(K, 1, -16.4, 30.4, 11, 1.9, "#a98a68")
	deck(K, -15, 2.6, 10, 27.4, 1.9, "#a98a68")
	K:at(CFrame.new(1, 14.4, -11) * CFrame.Angles(rad(-13), 0, 0), function()
		tb(K, C.white, 0, 0, -5.8, 31.4, 0.8, 11.8, { bottom = true, top = roof })
	end)
	K:at(CFrame.new(-10, 14.4, 2.6) * CFrame.Angles(0, 0, rad(13)), function()
		tb(K, C.white, -5.8, -0.1, 0.5, 11.8, 0.8, 28, { bottom = true, top = roof })
	end)
	posts(K, { { -19.4, -21.2 }, { -9.6, -21.2 }, { 1, -21.2 }, { 14.6, -21.2 }, { -19.4, -8 }, { -19.4, 4 }, { -19.4, 15.6 } }, 1.9, 12.3, 1.1, C.white)
	tb(K, C.white, -2.4, 11.4, -21.2, 35, 1, 1, { bottom = true })
	tb(K, C.white, -19.4, 11.4, -2.6, 1, 1, 37, { bottom = true })
	rail(K, -19.4, -21.2, 8, -21.2, 1.9, 3, C.white, nil, 3)
	rail(K, -19.4, -21, -19.4, 16, 1.9, 3, C.white, nil, 3)
	steps(K, 11.6, -21.9, 7, 0.3, 1.9, 1, 1.8, "#a98a68")
	-- barn garage
	mass(K, -30, 28, 24, 28, function()
		local rd = "#a63d34"
		T(K, rd):box(0, 0.3, 0, 24, 11, 28, { skip = "t" })
		corners(K, 0.3, 11, C.white)
		gable(K, 0, 11.3, 0, 28, 10, 24, { yaw = 90, roof = roof, trim = C.white, oe = 1.6, og = 1.6, fill = rd })
		garage(K, "f", 0, 0.4, 16, 9, C.white, { fc = C.white, glass = false })
		wall(K, "f", 0, 0.4, function()
			beam(K, V(-7.6, 0.4, -0.7), V(7.6, 8.6, -0.7), 0.3, 0.9, rd)
			beam(K, V(7.6, 0.4, -0.75), V(-7.6, 8.6, -0.75), 0.3, 0.9, rd)
		end)
		win(K, "f", 0, 13, 4, 4, { fc = C.white })
		wins(K, "r", { -7, 7 }, 4, 4, 4, { fc = C.white })
	end)
	veg(K, 26, 45, 26, 18, 4, 1)
	-- hen house
	shed(K, -4, 50, 8, 7, 5.4, C.woodL, "#a63d34", 0)
	fence(K, -10, 40, 4, 40, 3.4, C.white, "rail", 7)
	T(K, C.white):blob(-2, 1.6, 43, 1, 0.9, 1.3, 3, 0.1)
	tb(K, C.red, -2, 2.4, 41.9, 0.4, 0.7, 0.6)
	T(K, C.wood):blob(-6, 1.6, 44, 1, 0.9, 1.3, 5, 0.1)
	tb(K, C.red, -6, 2.4, 42.9, 0.4, 0.7, 0.6)
	oak(K, 34, -44, 32, 12, 91)
	oak(K, 35, 27, 24, 9, 92)
	yard(K, 90, 120, 18, 4, C.white, "rail", 14)
	fence(K, -18, -59.4, 9, -59.4, 4, C.white, "rail", 13)
	fence(K, 15, -59.4, 44.4, -59.4, 4, C.white, "rail", 14)
	bed(K, 25, -24, 18, 3.4, { "#8d6bb8", "#f2f0f0", "#8d6bb8" }, 8, 4)
	bush(K, -8, -25, 2.4, 5)
	bush(K, -14, -25, 2.8, 7, C.hedgeT)
	mailbox(K, -17, -56, C.red)
end)

def("HS_I", function(K) -- L-shape with a three-car garage wing
	K:size(90, 120, 38)
	K.tints = { "#cbb594", "#b3bdb4", "#d9cfc0", "#a8a39a", "#c4937a", "#9fb0bd" }
	local roof, st = "#4a4f58", "#9b9488"
	ground(K, 90, 120, "#70b05b", {
		{ -42, -60, -4, -26, C.drive }, { -4, -40, 13, -34, C.path }, { 7, -34, 13, -8, C.path }, { 6, 26, 40, 40, C.pave }, { -41, 31, -7, 56, "#4f7f9e" },
	})
	mass(K, 4, 12, 76, 26, function() -- main block across the lot
		body(K, 0, 12.6)
		plinth(K, 3, st, 0.5)
		corners(K, 3.2, 9.4, C.white)
		wins(K, "r", { -6, 6 }, 4.6, 5, 5.4)
		win(K, "l", 0, 4.6, 7, 5.4)
		wins(K, "k", { -27, -12 }, 4.6, 8, 5.4, { m = "vv" })
		door(K, "k", 10, 1.2, 12, 8.6, C.white, { glass = true, dbl = true })
		win(K, "k", 27, 4.6, 8, 5.4, { m = "vv" })
	end)
	hip(K, 4, 12.6, 12, 76, 7, 26, { roof = roof, oe = 2 })
	mass(K, 23, 10, 34, 28, function() -- two-storey part
		body(K, 12, 13)
		band(K, 12.4, 1, C.white, 0.5)
		corners(K, 13.4, 11.6, C.white)
		hip(K, 0, 25, 0, 34, 8, 28, { roof = roof, oe = 2 })
		wins(K, "f", { -10, 0, 10 }, 16, 5.4, 6)
		wins(K, "k", { -9, 9 }, 16, 6, 6)
		wins(K, "r", { -7, 7 }, 16, 5, 6)
		win(K, "l", 4, 17.4, 4, 4.6)
	end)
	mass(K, 27, -5.5, 20, 9, function() -- front gable bay
		body(K, 0, 12)
		plinth(K, 3, st, 0.5)
		gable(K, 0, 12, 2, 13, 7, 20, { yaw = 90, roof = roof, oe = 1.6, og = 1.6, fill = st })
		win(K, "f", 0, 4.4, 12, 6, { m = "vv" })
		win(K, "f", 0, 13.4, 3, 3, { m = "", sill = false })
	end)
	mass(K, -23, -13, 42, 26, function() -- garage wing
		body(K, 0, 12.6)
		plinth(K, 1.4, st, 0.4)
		hip(K, 0, 12.6, -0.6, 42, 7.6, 26, { roof = roof, oe = 1.8 })
		for i = -1, 1 do
			garage(K, "f", i * 13.4, 0.4, 10.4, 8.8, C.white)
			dormer(K, i * 13.4, 14.4, -11, 5.4, 3.6, 7, { roof = roof, m = "v" })
		end
		wins(K, "l", { -6, 6 }, 4.6, 4.6, 5)
	end)
	-- entrance: stone porch in the corner
	mass(K, 9, -5.5, 13, 10, function()
		tb(K, C.conc, 0, 0.3, 0, 13, 1, 10)
		for s = -1, 1, 2 do
			tb(K, st, s * 5.2, 1.3, -3.6, 2.4, 11.4, 2.4, { skip = "t" })
		end
		hip(K, 0, 12.7, 0, 12.8, 5, 10, { roof = roof, oe = 0.9 })
	end)
	mass(K, 9, 12, 13, 26, function()
		door(K, "f", 0, 1.4, 7.6, 9, "#6e3f2a", { glass = true, dbl = true, lamp = false })
	end)
	chimney(K, 41.4, 16, 0, 35, 3, 6.5, st)
	hoop(K, -2, -33, 90)
	-- half court
	T(K, C.white)
	local function line(x0, z0, x1, z1)
		K:quad(V(x0, 0.62, z0), V(x0, 0.62, z1), V(x1, 0.62, z1), V(x1, 0.62, z0))
	end
	line(-40, 32, -39.4, 55)
	line(-8.6, 32, -8, 55)
	line(-40, 32, -8, 32.6)
	line(-40, 54.4, -8, 55)
	line(-30, 45, -29.4, 54.4)
	line(-18.6, 45, -18, 54.4)
	line(-30, 44.4, -18, 45)
	hoop(K, -24, 57, 0)
	pergola(K, 23, 33, 22, 12, 10.4, C.white, 7)
	umbrella(K, 34, 45, 4.4, "#3f8f8a", C.woodL)
	picnic(K, 23, 33, C.woodL, 0)
	bbq(K, 11, 30)
	yard(K, 90, 120, 24, 6.4, "#a58d74", "board", 16)
	hedge(K, 28, -13, 20, 3, 3)
	bed(K, 1, -28, 3, 9, { C.red, C.yellow }, 4, 6)
	oak(K, 30, -40, 30, 12, 101)
	oak(K, 36, 52, 20, 7, 102)
	oak(K, 5, 50, 24, 8.5, 103, { n = 2 })
	bush(K, 41, -4, 2.6, 5)
	bush(K, 41, -10, 2.1, 6, C.hedgeT)
	mailbox(K, -1, -56, C.char)
end)

def("HS_J", function(K) -- cottage bungalow with a big garden
	K:size(90, 120, 31)
	K.tints = { "#efb8b0", "#a9d3c8", "#f1dc9a", "#b7cbe6", "#e8c6a0", "#cdbfe0" }
	local roof = "#7a5b4b"
	ground(K, 90, 120, "#76b65f", {
		{ 22, -60, 36, 8, C.drive }, { -11, -60, -5, -26, C.path }, { -26, 18, 10, 32, C.pave }, { -11, 32, -6, 46, C.path },
	})
	mass(K, -8, 0, 42, 34, function()
		body(K, 0, 12)
		plinth(K, 1.8, C.stoneD, 0.4)
		corners(K, 2, 10, C.white)
		hip(K, 0, 12, 0, 42, 12, 34, { roof = roof, oe = 3.4, ridge = 6 })
		dormer(K, 0, 15, -13, 11, 5, 9, { roof = roof, n = 2, m = "v" })
		wins(K, "l", { -9, 5 }, 4.4, 6, 5.4, { shut = C.white, box = true })
		win(K, "r", 6, 4.4, 6, 5.4, { shut = C.white })
		wins(K, "k", { -13, 13 }, 4.4, 6, 5.4, { shut = C.white })
		door(K, "k", 0, 1.8, 5, 8.4, C.white, { glass = true, step = 1 })
		chimney(K, 11, 6, 14, 29, 4, 4, C.brick)
		-- sun room
		P(K):prism({ { 4, -17 }, { 6, -21.5 }, { 16, -21.5 }, { 18, -17 } }, 0, 11, { noTop = true })
		T(K, C.white):prism({ { 3.4, -17 }, { 5.6, -22.3 }, { 16.4, -22.3 }, { 18.6, -17 } }, 11, 12, { bottom = true })
	end)
	mass(K, 3, -16.5, 10, 10, function()
		wins(K, "f", { -2.6, 2.6 }, 3.6, 4, 5.8, { m = "h", shut = false })
	end)
	for s = -1, 1, 2 do -- slanted sides of the bay
		K:at(CFrame.new(3 + s * 6, 0, -19.25) * CFrame.Angles(0, -s * math.atan2(4.5, 2), 0), function()
			T(K, C.white)
			K:at(CFrame.new(0, 3.6, 0), function()
				ring(K, 2.6, 5.8, 0.5, 0.5, 0.2)
				Lit(K):panel("f", 0, 0, 2.6, 5.8, 0, 0.2)
			end)
		end)
	end
	-- porch
	tb(K, C.stoneD, -17, 0.3, -21, 22, 1.5, 8, { top = "#b99c78" })
	steps(K, -8.6, -24.8, 5, 0.3, 1.8, 1, 1.8, C.conc)
	K:at(CFrame.new(-17, 11.4, -18) * CFrame.Angles(rad(-10), 0, 0), function()
		tb(K, C.white, 0, 0, -3.6, 23.6, 0.9, 9, { bottom = true, top = roof })
	end)
	posts(K, { { -27, -24.2 }, { -17, -24.2 }, { -7, -24.2 } }, 1.8, 10.2, 1.2, C.white)
	rail(K, -27, -24.2, -11.6, -24.2, 1.8, 3, C.white, nil, 2.2)
	mass(K, -8, 0, 42, 34, function()
		door(K, "f", -2, 1.8, 5, 8.4, "#2f7f79", { glass = true })
		win(K, "f", -14, 4.4, 7, 5.2, { m = "vh", shut = C.white })
	end)
	-- carport
	posts(K, { { 21, -10 }, { 37, -10 }, { 37, 8 }, { 21, 8 } }, 0.4, 10.6, 1.1, C.white)
	tb(K, C.white, 29, 10.6, -1, 20, 1.2, 22, { bottom = true, top = roof })
	-- front garden
	fence(K, -44.4, -58.6, -12, -58.6, 3.8, C.white, "picket")
	fence(K, -4, -58.6, 21, -58.6, 3.8, C.white, "picket")
	for s = -1, 1, 2 do
		tb(K, C.white, -8 + s * 4, 0.3, -58.6, 0.9, 8, 0.9, { skip = "t" })
	end
	tb(K, C.white, -8, 8.3, -58.6, 11, 0.8, 1.4, { bottom = true })
	G(K, C.hedgeT):box(-8, 9, -58.6, 9.4, 1.3, 1.6, { taper = 0.8 })
	bed(K, -21, -40, 14, 7, { "#e85d75", "#f4c542", "#f7f3ee", "#9c6bd0" }, 7, 21)
	bed(K, 6, -40, 14, 7, { "#f4c542", "#e85d75", "#9c6bd0" }, 7, 22)
	oak(K, -34, -30, 24, 9, 111)
	-- back garden
	picnic(K, -17, 25, C.woodL, 0)
	bbq(K, 3, 24)
	T(K, C.white)
	for s = -1, 1, 2 do -- clothes line
		tb(K, C.metal, 26 + s * 9, 0.3, 30, 0.5, 8.4, 0.5)
		tb(K, C.metal, 26 + s * 9, 7.9, 30, 0.5, 0.5, 5, { bottom = true })
	end
	for i, c in { "#f3f0e8", "#4f8fd0", "#e85d75", "#f4c542" } do
		tb(K, c, 14.5 + i * 4.4, 4.2, 30 + (i % 2 * 2 - 1) * 1.8, 3.2, 4, 0.2, { bottom = true })
	end
	for s = -1, 1, 2 do
		tb(K, C.dark, 26, 8.1, 30 + s * 1.8, 18, 0.15, 0.15, { bottom = true })
	end
	mass(K, -26, 47, 15, 12, function() -- little greenhouse
		tb(K, C.white, 0, 0.3, 0, 15, 1.2, 12)
		T(K, "#bfe3df"):box(0, 1.5, 0, 14, 6, 11, { skip = "t" })
		corners(K, 1.4, 6.4, C.white, 0.8)
		gable(K, 0, 7.7, 0, 14, 4, 11, { roof = "#a9d5d6", trim = C.white, oe = 0.6, og = 0.5, thick = 0.5, fill = "#bfe3df" })
		door(K, "r", 0, 0.8, 3.6, 6.6, C.white, { lamp = false })
	end)
	veg(K, 10, 48, 24, 13, 3, 2)
	oak(K, 36, 47, 22, 8.4, 112, { n = 2 })
	yard(K, 90, 120, 18, 5, C.white, "board", 15)
	mailbox(K, 19, -55, "#2f7f79")
end)

def("HS_K", function(K) -- narrow Victorian
	K:size(60, 120, 48)
	K.tints = { "#8fb0b8", "#d99a8f", "#b7a2c9", "#d8c07a", "#9db58f", "#7f8fa8" }
	local roof, acc = "#4b4654", "#8c4a56"
	ground(K, 60, 120, "#6cad58", {
		{ 14, -60, 26, 34, C.drive }, { -1, -60, 5, -30, "#b8705a" }, { -20, 24, 10, 36, C.pave },
	})
	mass(K, -6, 2, 32, 42, function()
		body(K, 0, 26)
		plinth(K, 2.8, C.brick, 0.4)
		band(K, 14, 1, C.white, 0.5)
		corners(K, 3, 23, C.white, 1.2)
		gable(K, 0, 26, 0, 42, 18, 32, { yaw = 90, roof = roof, oe = 1.8, og = 2.2, fill = acc, cap = "#36323d" })
		gable(K, 0, 26, 5, 34, 13, 18, { roof = roof, oe = 1.4, og = 1.4, fill = acc })
		archwin(K, "f", 1, 29, 4.6, 8)
		win(K, "f", 6, 17, 5, 7)
		win(K, "f", 11, 4.6, 4.4, 7.4, { m = "h" })
		door(K, "f", 4, 3, 5, 9, acc, { glass = true, lamp = false })
		wins(K, "r", { -14, 5, 15 }, 4.6, 4.4, 7)
		wins(K, "r", { -14, 5, 15 }, 17, 4.4, 6.4)
		wins(K, "l", { 3, 14 }, 4.6, 4.4, 7)
		wins(K, "l", { 3, 14 }, 17, 4.4, 6.4)
		wins(K, "k", { -9, 9 }, 17, 4.6, 6.4)
		win(K, "k", 0, 30, 4, 5, { m = "v" })
		door(K, "k", -6, 3, 5, 8.6, C.white, { glass = true, step = 2 })
		win(K, "k", 7, 4.8, 8, 6.4, { m = "vv" })
		for s = -1, 1, 2 do -- gable trim
			beam(K, V(s * 5.4, 38, -22.6), V(0, 38.6, -22.6), 0.5, 0.8, C.white)
		end
		tb(K, C.white, 0, 38, -22.6, 0.8, 6, 0.6, { bottom = true })
		chimney(K, 10, 8, 28, 46, 3.4, 3.4, C.brick)
	end)
	-- corner turret
	K:at(CFrame.new(-20, 0, -18), function()
		P(K):cyl(0, 0, 0, 7, 31, 8, { noTop = true })
		T(K, C.brick):cyl(0, 0.3, 0, 7.5, 2.6, 8)
		T(K, C.white):cyl(0, 14, 0, 7.6, 1, 8, { bottom = true })
		T(K, C.white):cyl(0, 30, 0, 8.4, 1.2, 8, { bottom = true })
		T(K, roof)
		lathe(K, 0, 0, { { 31.2, 8.6 }, { 34, 6 }, { 45.4, 0 } }, 8, { turn = 22.5, facet = 0.04 })
		tb(K, C.yellow, 0, 45, 0, 0.5, 2, 0.5)
		local r = 14 * cos(pi / 8)
		for _, a in { 0, 45, 90 } do
			mass(K, 0, 0, r, r, function()
				win(K, "f", 0, 4.6, 3, 7, { m = "h", t = 0.5, sill = false })
				win(K, "f", 0, 17.4, 3, 7, { m = "h", t = 0.5, sill = false })
			end, a)
		end
	end)
	-- porch
	tb(K, "#b99c78", 0.6, 0.3, -24, 22, 2.7, 10)
	K:at(CFrame.new(0.6, 14.2, -19) * CFrame.Angles(rad(-9), 0, 0), function()
		tb(K, C.white, 0, 0, -5.2, 23, 0.9, 11, { bottom = true, top = roof })
	end)
	posts(K, { { -9.6, -28 }, { -1.4, -28 }, { 5.6, -28 }, { 10.8, -28 } }, 3, 12.6, 1, C.white, acc)
	tb(K, C.white, 0.6, 11.4, -28, 21.4, 0.8, 0.6, { bottom = true })
	rail(K, -9.6, -28, -1.6, -28, 3, 3, C.white, nil, 2)
	rail(K, 5.8, -28, 10.8, -28, 3, 3, C.white, nil, 2)
	steps(K, 2.1, -29, 6, 0.3, 3, 2, 1.8, C.conc)
	-- small garage behind
	mass(K, 18, 45, 18, 20, function()
		body(K, 0, 10.4)
		plinth(K, 1.2, C.brick, 0.4)
		gable(K, 0, 10.4, 0, 20, 8, 18, { yaw = 90, roof = roof, oe = 1.4, og = 1.6, fill = acc })
		garage(K, "f", 0, 0.4, 11, 8.4, C.white)
	end)
	picnic(K, -8, 30, C.woodL, 0)
	bbq(K, 5, 27)
	shed(K, -22, 50, 8, 8, 6, acc, roof, 0) -- dog house sized shed
	oak(K, -6, 50, 24, 8.6, 121)
	oak(K, -20, -44, 26, 8.6, 122)
	fence(K, -29.4, -59.2, -2, -59.2, 4, C.dark, "iron", 9)
	fence(K, 6, -59.2, 13.4, -59.2, 4, C.dark, "iron", 9)
	yard(K, 60, 120, 22, 6, C.white, "board", 13)
	bed(K, 9.6, -36, 4, 10, { "#d9546a", "#f0e8f0" }, 5, 5)
	hedge(K, 27.8, -20, 2.6, 60, 4)
	mailbox(K, 11.6, -56, acc)
end)

def("HS_L", function(K) -- narrow modern with single-pitch roof
	K:size(60, 120, 37)
	K.tints = { "#e6e2d8", "#8fa3ad", "#c96f4a", "#5f7f78", "#d9b65c", "#b8b3a8" }
	K.fc, K.nosill = C.char, true
	local roof, wd = "#454a52", "#a8744a"
	ground(K, 60, 120, "#7db561", {
		{ 0, -60, 20, -22, "#a9abad" }, { -16, -60, -10, -22, "#cfcfca" }, { -24, 30, 24, 40, C.woodL },
	})
	mass(K, 0, 4, 46, 52, function() -- dark base
		tb(K, "#5b5f66", 0, 0.3, 0, 46, 12.1, 52, { skip = "t" })
		tb(K, C.char, 0, 12.4, 0, 47, 1.2, 53, { bottom = true, top = "#b08a64" })
		garage(K, "f", 10, 0.4, 18, 9.2, wd)
		door(K, "f", -13, 0.8, 5, 9, "#e0a52e", { glass = true })
		win(K, "f", -6.6, 1.4, 2.6, 8.4, { m = "" })
		planks(K, "f", -19.4, 0.4, 5, 11.8, wd, 4)
		wins(K, "l", { -12, 4, 18 }, 6, 8, 3, { m = "v" })
		win(K, "r", 10, 6, 14, 3, { m = "vv" })
		win(K, "k", -9, 1, 22, 9.6, { m = "vvv" })
		door(K, "k", 13, 0.8, 5, 9, C.char, { glass = true })
	end)
	mass(K, 0, 8, 44, 42, function() -- living floor under the slanted roof
		body(K, 13.6, 13)
		P(K)
		extr(K, { { -21, 26.6 }, { 21, 26.6 }, { -21, 33.6 } }, -22, 22)
		T(K, C.white)
		local s = 7 / 42
		extr(K, { { -25, 33.6 + 4 * s }, { 23, 26.6 - 2 * s }, { 23, 28.4 - 2 * s }, { -25, 35.4 + 4 * s } }, -24, 24)
		T(K, roof)
		K:quad(V(-23.4, 28.7 - 1.6 * s, 22.6), V(23.4, 28.7 - 1.6 * s, 22.6), V(23.4, 35.7 + 3.6 * s, -24.6), V(-23.4, 35.7 + 3.6 * s, -24.6))
		K:at(CFrame.new(8, 32.5, 3) * CFrame.Angles(math.atan(s), 0, 0), function()
			for i = 0, 2 do
				tb(K, "#27406b", -9 + i * 9, 0, 0, 8.2, 0.5, 15, { top = "#2f5490" })
			end
		end)
		win(K, "f", -6, 14.6, 26, 9.4, { m = "vvv" })
		win(K, "f", -6, 26.6, 26, 4, { m = "vvv" })
		planks(K, "f", 14.8, 13.6, 12, 18.6, wd, 7)
		wins(K, "l", { -10, 8 }, 17, 6, 6, { m = "v" })
		win(K, "r", 0, 17, 14, 6, { m = "vv" })
		wins(K, "k", { -11, 11 }, 16, 10, 7, { m = "vv" })
	end)
	rail(K, -22.6, -21.6, 22.6, -21.6, 13.6, 3.4, C.char, "glass")
	rail(K, -22.6, -21.6, -22.6, -13, 13.6, 3.4, C.char, "glass")
	rail(K, 22.6, -21.6, 22.6, -13, 13.6, 3.4, C.char, "glass")
	K:at(CFrame.new(-14, 13.2, -17.4), function()
		lounger(K, 0, 0, 90, C.orange)
	end)
	planter(K, -5, -30, 4, 14, 2.2, "#8f9296")
	for i = 1, 4 do
		grass(K, -23 - i % 2 * 3, -58 + i * 8, 3.4, nil, i)
	end
	pool(K, -8, 49, 28, 12, { rim = "#e6e4de" })
	lounger(K, 12, 47, 270, C.orange)
	lounger(K, 12, 52, 270, C.orange)
	umbrella(K, 16, 35, 4.2, C.white, C.char)
	for i = 0, 5 do
		cypress(K, 26.4, 28 + i * 5.4, 14 + i % 3 * 2, 2.2, i)
	end
	oak(K, -20, -46, 22, 8, 131)
	cypress(K, 25.6, -28, 20, 2.8, 9)
	cypress(K, 25.6, -36, 18, 2.8, 10)
	yard(K, 60, 120, 28, 7, "#6e5a48", "board", 20)
	mailbox(K, -7.4, -57, "#e0a52e")
end)

def("HS_Duplex", function(K) -- two mirrored homes
	K:size(90, 120, 39)
	K.tints = { "#d3b48c", "#b4bfae", "#d9d2c4", "#c08a72", "#a9b7c4", "#e0cf9f" }
	local roof = "#55504e"
	ground(K, 90, 120, "#6eae59", {
		{ -36, -60, -20, -20, C.drive }, { 20, -60, 36, -20, C.drive }, { -3, -60, 3, -24, C.path }, { -14, -26, 14, -15, C.path },
		{ -34, 21, -8, 34, C.pave }, { 8, 21, 34, 34, C.pave },
	})
	mass(K, 0, 4, 76, 34, function()
		body(K, 0, 24)
		plinth(K, 2, C.brick, 0.4)
		band(K, 12.4, 1, C.white, 0.5)
		corners(K, 2.2, 21.8, C.white)
		gable(K, 0, 24, 0, 76, 10, 34, { roof = roof, oe = 2, og = 1.6 })
		-- party wall
		T(K, C.brick)
		extr(K, { { -17.6, 0.3 }, { 17.6, 0.3 }, { 17.6, 26.6 }, { 0, 36.6 }, { -17.6, 26.6 } }, -0.9, 0.9)
		for s = -1, 1, 2 do
			door(K, "f", s * 7, 1.6, 5, 8.4, if s < 0 then "#2f5d7c" else "#8c3b36", { glass = true, lamp = false })
			win(K, "f", s * 13.4, 5, 4, 5)
			wins(K, "f", { s * 5.6, s * 12.6 }, 15.6, 4.4, 5.8)
			door(K, "k", s * 13, 1.4, 9, 8.4, C.white, { glass = true, dbl = true })
			win(K, "k", s * 28, 4.4, 8, 5.6, { m = "vv" })
			wins(K, "k", { s * 8, s * 20, s * 31 }, 15.6, 4.6, 5.8, { sill = false })
			local side = if s < 0 then "l" else "r"
			win(K, side, 4, 15.6, 5, 5.8)
			win(K, side, 4, 4.4, 5, 5.6)
			chimney(K, s * 22, 6, 26, 37, 3.4, 3.4, C.brick)
		end
	end)
	for s = -1, 1, 2 do
		mass(K, s * 28, -14, 20, 10, function() -- garage bay with a gable
			body(K, 0, 24)
			plinth(K, 2, C.brick, 0.4)
			band(K, 12.4, 1, C.white, 0.5)
			gable(K, 0, 24, 6, 22, 9, 20, { yaw = 90, roof = roof, oe = 1.6, og = 1.6, fill = "#8a8f7e" })
			garage(K, "f", 0, 0.4, 13, 9, C.white)
			win(K, "f", 0, 15.4, 9, 6, { m = "vvh" })
			win(K, "f", 0, 26, 3, 3.4, { m = "", sill = false })
		end)
		bed(K, s * 9.5, -30, 10, 3.4, { C.yellow, "#d9546a", "#f2f0f0" }, 4, 5 + s)
		oak(K, s * 11, -46, 22, 7.6, 141 + s, { n = 2 })
		hedge(K, s * 42.6, -34, 2.8, 48, 3.6)
		mailbox(K, s * 17.4, -56, if s < 0 then "#2f5d7c" else "#8c3b36")
	end
	-- shared porch
	tb(K, C.conc, 0, 0.3, -17, 24, 1.1, 8)
	gable(K, 0, 11.4, -17, 9, 4.4, 22, { yaw = 90, roof = roof, oe = 1.4, og = 1, fill = C.white })
	tb(K, C.white, 0, 10.6, -20.4, 22, 1, 1, { bottom = true })
	posts(K, { { -10.4, -20.4 }, { 0, -20.4 }, { 10.4, -20.4 } }, 1.4, 10.6, 1.2, C.white, C.brick)
	yard(K, 90, 120, 18, 6, C.woodL, "board", 16)
	fence(K, 0, 22, 0, 59, 6, C.woodL, "board", 12)
	trampoline(K, -30, 47, 6.6)
	umbrella(K, -20, 28, 4, C.blue, C.white)
	oak(K, -10, 50, 20, 7, 151, { n = 2 })
	veg(K, 31, 50, 18, 12, 3, 3)
	picnic(K, 17, 27, C.woodL, 0)
	bbq(K, 28, 25)
	oak(K, 11, 47, 22, 8, 152, { n = 2 })
end)

def("HS_Mansion_A", function(K) -- white-columned classical estate
	K:size(200, 200, 60)
	K.archn = 4
	K.tints = { "#f0e6d0", "#eeeae2", "#e6cfae", "#d9b9a0", "#c9d2d6" }
	local roof, st, gr, dr = "#56616e", "#d8cfbd", "#6fae5a", "#d9ccb2"
	ground(K, 200, 200, gr, {
		{ -6, -100, 6, -86, dr }, { 28, -64, 82, -52, dr }, { 42, -64, 78, -2, dr }, { -16, -28, 16, -20, C.path },
		{ -46, 46, 46, 94, "#dccfb4" }, { -90, 40, -50, 96, "#7cb962" }, { -72, 40, -67, 96, C.path }, { -90, 65, -50, 70, C.path },
		{ 60, 60, 82, 82, "#dccfb4" }, { 46, 68, 60, 74, "#dccfb4" }, { -30, -88, 30, -28, false },
	})
	circleDrive(K, 0, -58, 30, 17, dr, "#7cb962", gr)
	fountain(K, 0, -58, 8, st, 9)
	for i = 1, 8 do
		local a = (i - 0.5) / 8 * 2 * pi
		G(K, if i % 2 == 0 then "#d9546a" else "#f0e8f0")
		lathe(K, cos(a) * 13, -58 + sin(a) * 13, { { 0.4, 1.6 }, { 2.4, 1.2 }, { 3, 0 } }, 6)
	end
	local py = 3
	mass(K, 0, 12, 84, 42, function()
		plinth(K, py, st, 0.8)
		body(K, py, 28.4)
		band(K, 17, 1.2, C.white, 0.6)
		band(K, 29.8, 1.8, C.white, 1)
		corners(K, py, 27, C.white, 2.4)
		hip(K, 0, 31.4, 0, 84, 12, 42, { roof = roof, oe = 2.6, ridge = 24 })
		for _, u in { 17, 26, 35 } do
			for s = -1, 1, 2 do
				win(K, "f", s * u, 6, 5, 8.6, { m = "vh" })
				wall(K, "f", s * u, 15.6, function()
					tb(K, C.white, 0, 0, -0.5, 7.6, 0.8, 1.4, { skip = "k", bottom = true })
				end)
				win(K, "f", s * u, 20, 4.6, 7.4)
			end
		end
		door(K, "f", 0, py, 8, 10.6, "#4a2f25", { glass = true, dbl = true, lamp = false })
		for s = -1, 1, 2 do
			archwin(K, "f", s * 8.6, 5, 4, 8.6)
			win(K, "f", s * 7, 20, 4.6, 7.4)
		end
		archwin(K, "f", 0, 19.6, 5, 8.6)
		for i = -2, 2 do
			archwin(K, "k", i * 9, py + 0.4, 5.6, 11, { sill = false })
		end
		K.nosill = true
		for s = -1, 1, 2 do
			wins(K, "k", { s * 27, s * 36 }, 6, 5, 8, { m = "vh" })
			wins(K, "k", { s * 12, s * 24, s * 36 }, 20, 4.6, 7)
			local side = if s < 0 then "l" else "r"
			wins(K, side, { -9, 9 }, 20, 4.6, 7)
			chimney(K, s * 30, 6, 34, 49, 4.4, 5, C.brick)
			dormer(K, s * 20, 33, -20, 7, 5.6, 10, { roof = roof })
		end
		win(K, "k", 0, 20, 5, 7)
		-- cupola
		tb(K, C.white, 0, 42, 0, 11, 3.4, 11)
		T(K, C.white):cyl(0, 45, 0, 4.4, 6, 8, { noTop = true })
		for i = 0, 3 do
			K:at(CFrame.Angles(0, i * pi / 2, 0) * CFrame.new(0, 45.8, 0), function()
				Lit(K):panel("f", 0, 0, 2.4, 4, 4.06, 0.25)
			end)
		end
		T(K, C.white):cyl(0, 51, 0, 5.2, 0.8, 8, { bottom = true })
		T(K, roof)
		lathe(K, 0, 0, { { 51.8, 4.8 }, { 54.4, 3.6 }, { 56.4, 0 } }, 8, { turn = 22.5 })
		tb(K, C.yellow, 0, 56, 0, 0.6, 3.4, 0.6)
	end)
	-- portico
	mass(K, 0, -14, 30, 10, function()
		tb(K, st, 0, 0.3, 0, 32, py - 0.3, 11, { top = C.white })
		for _, u in { -13, -7.8, -2.9, 2.9, 7.8, 13 } do
			column(K, u, -3, py, 29.4, 1.25, C.white, 7)
		end
		tb(K, C.white, 0, 29.4, 0, 31, 2.6, 11, { bottom = true })
		gable(K, 0, 32, 2, 14, 7, 30, { yaw = 90, roof = roof, oe = 1.2, og = 1, fill = C.white })
		K:at(CFrame.new(0, 34.6, -5.2) * CFrame.Angles(-pi / 2, 0, 0), function()
			T(K, st):cyl(0, 0, 0, 1.9, 0.5, 10, { top = C.yellow })
		end)
		tb(K, C.white, 0, 17.4, 1, 13, 0.9, 7.6, { bottom = true })
		rail(K, -6.4, -2.6, 6.4, -2.6, 18.3, 3, C.white, nil, 2)
		Lit(K, "#ffe2ae"):box(0, 13, -0.6, 1.8, 2.6, 1.8, { bottom = true, taper = 1.3 })
		tb(K, C.dark, 0, 15.6, -0.6, 0.3, 1.8, 0.3)
	end)
	steps(K, 0, -19.4, 24, 0.3, py, 3, 1.8, C.white)
	-- wings
	for s = -1, 1, 2 do
		mass(K, s * 60, 14, 36, 32, function()
			plinth(K, 2, st, 0.6)
			body(K, 0, 16)
			corners(K, 2, 13.6, C.white, 2)
			flat(K, 15.6, 1.8, C.white, "#b9b2a4", 1)
			local a, b = 18.4, 16.4
			rail(K, -a, -b, a, -b, 17.4, 2.8, C.white, nil, 5.6)
			rail(K, -a, b, a, b, 17.4, 2.8, C.white, nil, 9)
			rail(K, s * a, -b, s * a, b, 17.4, 2.8, C.white, nil, 9)
			if s < 0 then
				for i = -1, 1 do
					archwin(K, "f", i * 11, 4, 5.6, 9)
				end
			else
				for i = -1, 1 do
					garage(K, "f", i * 11.4, 0.4, 8.6, 9.4, "#efe8d8")
				end
			end
			for i = -1, 1, 2 do
				archwin(K, "k", i * 8, 4, 5.6, 9, { sill = false })
			end
			wins(K, if s < 0 then "l" else "r", { -8, 8 }, 4.6, 5, 8, { m = "vh" })
		end)
	end
	-- garden terrace and pool
	tb(K, st, 0, 0.3, 40, 84, py - 0.3, 14, { top = "#e3d8c2" })
	for s = -1, 1, 2 do
		rail(K, s * 9, 46.6, s * 41.6, 46.6, py, 3, C.white, nil, 4.4)
		rail(K, s * 41.6, 34, s * 41.6, 46.6, py, 3, C.white, nil, 4.4)
		cypress(K, s * 13, 50, 17, 2.4, 5 + s, {})
	end
	steps(K, 0, 47, 16, 0.3, py, 2, 1.8, st, 180)
	pool(K, 0, 73, 56, 24, { rim = "#efe6d4", board = true })
	for i = 0, 2 do
		lounger(K, -14 + i * 14 + 2.5, 57, 180, "#4b7fa8")
		umbrella(K, -14 + i * 14, 55.4, 3.6, C.white)
	end
	gazebo(K, 71, 71, 9, C.white, roof)
	-- parterre
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			local cx, cz = -69.5 + sx * 11, 67.5 + sz * 14
			for s = -1, 1, 2 do
				hedge(K, cx, cz + s * 8.4, 15, 2, 2.4)
				hedge(K, cx + s * 6.5, cz, 2, 14.8, 2.4)
			end
			bed(K, cx, cz, 9, 12, if sx == sz then { "#d9546a", "#f3a9bb" } else { "#f2c13c", "#fff3cf" }, 3, sx + sz * 2)
		end
	end
	T(K, st):cyl(-69.5, 0.4, 67.5, 1.6, 4, 6)
	T(K, st):cyl(-69.5, 4.4, 67.5, 1.4, 1.6, 8, { r2 = 2.6, bottom = true, top = C.soil })
	bush(K, -69.5, 67.5, 2.4, 3, "#d9546a", 1.8, 5.6)
	-- boundary
	local wc, cap = "#e4dccb", "#bfb5a1"
	estate(K, -98.6, -98, -10, -98, 6, wc, cap, 3)
	estate(K, 10, -98, 98.6, -98, 6, wc, cap, 3)
	estate(K, -98.6, -98, -98.6, 98.6, 6, wc, cap, 4)
	estate(K, 98.6, -98, 98.6, 98.6, 6, wc, cap, 4)
	estate(K, -98.6, 98.6, 98.6, 98.6, 6, wc, cap, 4)
	for s = -1, 1, 2 do
		gatePost(K, s * 8.6, -98, 11, wc, cap)
		fence(K, s * 7, -96, s * 7, -89, 8, C.dark, "iron", 7)
		hedge(K, s * 55, -93.6, 78, 3.4, 4.4)
		cypress(K, s * 14, -90, 16, 2.4, 3)
		oak(K, s * 62, -76, 32, 13, 201 + s)
		oak(K, s * 88, 0, 28, 10, 205 + s, { n = 2 })
		oak(K, s * 88, 34, 30, 10.4, 209 + s, { n = 2 })
		bed(K, s * 29, -11.6, 24, 3.4, { "#d9546a", "#fff3cf", "#9c6bd0" }, 7, 30 + s)
	end
	oak(K, -58, -34, 30, 12, 213, { n = 2 })
	oak(K, 90, 88, 28, 9, 215, { n = 2 })
end)

def("HS_Mansion_B", function(K) -- modern estate with helipad
	K:size(200, 200, 50)
	K.tints = { "#f4f3ef", "#e2ddd2", "#d3d6d8", "#c8bba6" }
	K.fc, K.nosill = C.char, true
	local gr, dr, wd, cc, pv = "#79b45f", "#9ea1a6", "#a06d45", "#a9abad", "#d6d3ca"
	ground(K, 200, 200, gr, {
		{ -6, -100, 6, -86, dr }, { -84, -64, -28, -52, dr }, { -84, -64, -48, -10, dr }, { -12, -28, 12, -12, pv },
		{ -60, 26, 60, 92, pv }, { -30, -88, 30, -28, false },
	})
	circleDrive(K, 0, -58, 30, 17, dr, "#8cc46c", gr)
	-- steel sculpture on the island
	T(K, C.char):cyl(0, 0.4, -58, 4, 1.4, 8)
	for i = 0, 5 do
		K:at(CFrame.new(0, 2 + i * 2.6, -58) * CFrame.Angles(0, i * 0.35, 0), function()
			tb(K, if i % 2 == 0 then "#e0a52e" else "#c98a24", 0, 0, 0, 5.4 - i * 0.5, 2.2, 1.6, { bottom = true })
		end)
	end
	for i = 1, 9 do
		local a = i / 9 * 2 * pi
		grass(K, cos(a) * 11, -58 + sin(a) * 11, 3.6, nil, i)
	end
	mass(K, 6, 8, 100, 38, function() -- ground floor
		body(K, 0, 14)
		plinth(K, 1, C.char, 0.4)
		flat(K, 14, 1.8, C.white, cc, 2.4)
		win(K, "f", -34, 1.4, 26, 10.6, { m = "vvv" })
		planks(K, "f", -14, 0.4, 10, 13.6, wd, 7)
		door(K, "f", -4, 0.8, 8, 11, "#33373d", { glass = true, dbl = true, fc = C.char, lamp = false })
		win(K, "f", 14, 1.4, 20, 10.6, { m = "vvv" })
		planks(K, "f", 32, 0.4, 10, 13.6, wd, 7)
		win(K, "f", 43, 4, 8, 7, { m = "v" })
		for i = -1, 1 do
			win(K, "k", i * 32, 1, 28, 11, { m = "vvvv" })
		end
		wins(K, "r", { -9, 9 }, 4, 11, 7, { m = "v" })
		acunit(K, 40, 14.8, 10, 5)
		acunit(K, 33, 14.8, 10, 5)
	end)
	mass(K, -14, 1, 74, 36, function() -- floating first floor
		tb(K, C.char, 0, 15.8, 3, 60, 1.2, 28)
		body(K, 17, 13, nil, { bottom = true })
		flat(K, 30, 1.8, C.white, cc, 0.6)
		tb(K, C.white, 0, 16.6, 0, 76, 1, 38, { bottom = true })
		win(K, "f", -20, 19, 28, 8.4, { m = "vvv", out = 1.2, t = 1 })
		planks(K, "f", 3, 17.6, 14, 12.2, wd, 9)
		win(K, "f", 22, 19, 22, 8.4, { m = "vv", out = 1.2, t = 1 })
		win(K, "l", 0, 19, 24, 8.4, { m = "vv", out = 1, t = 0.9 })
		win(K, "r", 4, 19, 18, 8.4, { m = "vv", out = 1, t = 0.9 })
		wins(K, "k", { -22, 6 }, 19, 24, 8.4, { m = "vvv", out = 1 })
	end)
	mass(K, -28, 4, 34, 24, function() -- penthouse
		tb(K, wd, 0, 31, 0, 34, 11.6, 24, { skip = "t" })
		flat(K, 42.6, 1.6, C.char, cc, 1.8)
		win(K, "f", 0, 33, 26, 7.4, { m = "vvv" })
		win(K, "r", 0, 32, 16, 8.4, { m = "vv" })
		win(K, "k", 0, 33, 24, 7.4, { m = "vvv" })
		T(K, C.steel):cyl(-10, 43, 0, 0.5, 6, 5)
	end)
	rail(K, -10, -16.4, 22.4, -16.4, 31.6, 3.4, C.char, "glass")
	rail(K, 22.4, -16.4, 22.4, 18.4, 31.6, 3.4, C.char, "glass")
	rail(K, -10, 18.4, 22.4, 18.4, 31.6, 3.4, C.char, "glass")
	K:at(CFrame.new(8, 30.6, 0), function()
		hottub(K, 8, 8, 4.6)
		umbrella(K, 0, -8, 4.6, C.white, C.char)
		planter(K, 12, -13, 14, 3, 2, C.char)
	end)
	rail(K, 25, -10.6, 56, -10.6, 15, 3.4, C.char, "glass")
	rail(K, 57.6, -10.6, 57.6, 28, 15, 3.4, C.char, "glass")
	rail(K, 25, 28.6, 56, 28.6, 15, 3.4, C.char, "glass")
	K:at(CFrame.new(38, 14.4, 0), function()
		lounger(K, 0, 4, 0, C.orange)
		lounger(K, 5, 4, 0, C.orange)
		lounger(K, 10, 4, 0, C.orange)
	end)
	-- stone core
	tb(K, C.stoneD, 24.6, 0.3, 2, 5, 40, 20)
	tb(K, C.stone, 24.6, 40.3, 2, 6, 1, 21, { bottom = true })
	-- garage
	mass(K, -66, 8, 38, 36, function()
		tb(K, C.stoneD, 0, 0.3, 0, 38, 13.7, 36, { skip = "t" })
		flat(K, 14, 1.6, C.char, "#7fae63", 0.8)
		for i = -1, 1 do
			garage(K, "f", i * 12.2, 0.4, 9.4, 10, C.char, { fc = C.steel, glass = false })
		end
		win(K, "l", 0, 6, 20, 5, { m = "vvv", fc = C.steel })
		win(K, "k", 0, 4, 22, 7, { m = "vvv", fc = C.steel })
		for i = 1, 7 do
			grass(K, -16 + i * 4 + 0.5, (i % 3 - 1) * 9, 3, nil, i)
		end
	end)
	tb(K, C.char, 2, 13, -18, 14, 1, 12, { bottom = true })
	tb(K, C.stoneD, 8.4, 0.3, -22.6, 1.4, 12.7, 2.4, { skip = "t" })
	tb(K, C.stoneD, -4.4, 0.3, -22.6, 1.4, 12.7, 2.4, { skip = "t" })
	-- pool garden
	pool(K, -6, 66, 92, 22, { rim = "#ecebe6" })
	tb(K, C.wood, 20, 0.6, 66, 12, 0.7, 22.4, { top = C.woodL })
	firepit(K, 20, 66, 2.6)
	for i = 0, 5 do
		lounger(K, -46 + i * 8, 47, 180, C.char)
	end
	umbrella(K, -42, 44, 4.6, C.orange)
	umbrella(K, -26, 44, 4.6, C.orange)
	pergola(K, 48, 42, 20, 16, 11, C.char, 8)
	tb(K, C.white, 48, 0.4, 47, 16, 2, 3.4)
	tb(K, C.orange, 48, 2.4, 47, 15.4, 0.7, 3)
	picnic(K, 48, 40, C.char, 0)
	helipad(K, 78, 72, 18)
	-- boundary
	local wc, cap = "#e9e7e1", C.char
	estate(K, -98.6, -98, -10, -98, 6, wc, cap, 3)
	estate(K, 10, -98, 98.6, -98, 6, wc, cap, 3)
	estate(K, -98.6, -98, -98.6, 98.6, 6, wc, cap, 5)
	estate(K, 98.6, -98, 98.6, 98.6, 6, wc, cap, 5)
	estate(K, -98.6, 98.6, 98.6, 98.6, 6, wc, cap, 5)
	for s = -1, 1, 2 do
		gatePost(K, s * 9, -98, 9, C.stoneD, C.char)
		planter(K, s * 30, -93, 36, 4, 2.4, "#8f9296", "#8fb65c")
		palm(K, s * 20, -80, 32, 10, 220 + s, { fronds = 7 })
		palm(K, s * 44, -76, 38, 11, 222 + s, { fronds = 7 })
	end
	tb(K, C.char, 0, 0.6, -98, 13, 7, 0.6, { bottom = true })
	for i = -2, 2 do
		tb(K, C.metal, i * 2.4, 0.9, -98, 0.5, 6.4, 0.9)
	end
	palm(K, 74, -34, 36, 11, 231, { fronds = 7 })
	palm(K, 86, -20, 30, 9.6, 232, { fronds = 7 })
	palm(K, 62, -52, 30, 10, 233, { fronds = 7 })
	palm(K, -72, 56, 34, 11, 234, { fronds = 7 })
	palm(K, -82, 72, 40, 11, 235, { fronds = 7 })
	palm(K, -70, 84, 30, 10, 236, { fronds = 7 })
	for i = 0, 6 do
		cypress(K, 94, -4 + i * 7, 22 + i % 2 * 3, 3, i)
	end
	for i = 1, 6 do
		bush(K, -92 + (i % 2) * 5, -30 + i * 9, 3.4, i, if i % 2 == 0 then C.hedge else C.hedgeT)
	end
	oak(K, 76, 20, 28, 11, 241)
	oak(K, -74, -80, 28, 11, 243)
	planter(K, 34, -15, 40, 4, 2.4, "#8f9296")
end)

def("HS_Mansion_C", function(K) -- stone chateau with towers and a tennis court
	K:size(200, 200, 62)
	K.archn = 4
	K.tints = { "#dccba6", "#cfc6b6", "#d9b48f", "#b9b8b2", "#e6ddc8" }
	K.fc = "#f1e9d8"
	local roof, st, gr, dr = "#46546b", "#a79a84", "#69a955", "#d3c4a6"
	ground(K, 200, 200, gr, {
		{ -6, -100, 6, -86, dr }, { 28, -64, 92, -52, dr }, { 76, -52, 92, 45, dr }, { -30, -28, 30, 0, "#cbbb9c" },
		{ -95, 36, -53, 96, "#3f7f5a" }, { -90, 44, -58, 88, "#b85c40" }, { -26, 42, 26, 96, "#d8cbb0" }, { -30, -88, 30, -28, false },
	})
	circleDrive(K, 0, -58, 30, 17, dr, "#7cb962", gr)
	tennis(K, -74, 66, 42, 60)
	oak(K, 0, -58, 34, 13, 301, { limbs = true, n = 4 })
	T(K, st):cyl(0, 0.3, -58, 5, 1.6, 10, { top = C.soil })
	-- centre
	mass(K, 0, 20, 68, 30, function()
		plinth(K, 2.6, st, 0.7)
		body(K, 0, 27)
		band(K, 14.4, 1, K.fc, 0.5)
		band(K, 25.8, 1.4, K.fc, 0.9)
		hip(K, 0, 27, 0, 68, 18, 30, { roof = roof, trim = K.fc, oe = 1.4, ridge = 25 })
		for _, u in { -20, -11, 11, 20 } do
			win(K, "f", u, 4.4, 4.8, 8, { m = "vh" })
			dormer(K, u, 27.4, -14.6, 6, 6.6, 9, { roof = roof, trim = K.fc })
		end
		for _, u in { -20, -11, 0, 11, 20 } do
			win(K, "f", u, 17, 4.8, 7, { m = "vh" })
		end
		K.nosill = true
		for i = -3, 3 do
			archwin(K, "k", i * 9, 2.8, 5.4, 10, { sill = false })
			win(K, "k", i * 9, 17, 4.6, 6.6, { m = "vh" })
		end
		for _, u in { -13, 13 } do
			K:at(CFrame.Angles(0, pi, 0), function()
				dormer(K, u, 27.4, -14.6, 6, 6.6, 9, { roof = roof, trim = K.fc })
			end)
		end
		chimney(K, -27, 0, 30, 52, 4, 6, C.brick)
		chimney(K, 27, 0, 30, 52, 4, 6, C.brick)
		-- entrance
		tb(K, st, 0, 0.3, -19.4, 15, 2.3, 9)
		P(K):box(0, 2.6, -17.6, 12, 11.4, 5.4, { skip = "t" })
		tb(K, K.fc, 0, 14, -17.6, 13.4, 1.2, 6.6, { bottom = true })
		rail(K, -6.2, -20.4, 6.2, -20.4, 15.2, 2.8, K.fc, nil, 2)
	end)
	mass(K, 0, 2.4, 12, 5.4, function()
		archwin(K, "f", 0, 2.6, 6.4, 9.6, { fill = "#6b3d28", sill = false, t = 1.1 })
		tb(K, C.dark, 5, 8.6, -3.2, 0.6, 1.6, 0.8, { bottom = true })
		Lit(K, "#ffdc9c"):box(5, 6.8, -3.5, 1, 1.8, 1, { bottom = true })
		Lit(K, "#ffdc9c"):box(-5, 6.8, -3.5, 1, 1.8, 1, { bottom = true })
	end)
	steps(K, 0, -4, 13, 0.3, 2.6, 2, 1.8, st)
	-- side wings and towers
	for s = -1, 1, 2 do
		K.nosill = false
		mass(K, s * 44, 10, 22, 56, function()
			plinth(K, 2.6, st, 0.7)
			body(K, 0, 23)
			band(K, 13, 1, K.fc, 0.5)
			gable(K, 0, 23, 0, 56, 15, 22, { yaw = 90, roof = roof, trim = K.fc, oe = 1.2, og = 1.2 })
			win(K, "f", -s * 1.6, 4.4, 9, 7, { m = "vvh" })
			win(K, "f", -s * 1.6, 15.4, 8, 5.6, { m = "vv" })
			archwin(K, "f", 0, 25.4, 3.6, 6.4)
			local ins, outs = if s < 0 then "r" else "l", if s < 0 then "l" else "r"
			wins(K, ins, { -20, -10 }, 4.4, 4.6, 7, { m = "vh" })
			wins(K, ins, { -20, -10 }, 15.4, 4.4, 5.6)
			K.nosill = true
			wins(K, outs, { -4, 14 }, 4.4, 6, 7, { m = "vh" })
			wins(K, outs, { -4, 14 }, 15.4, 5.4, 5.6)
			win(K, "k", 0, 4.4, 9, 7, { m = "vvh" })
			win(K, "k", 0, 15.4, 8, 5.6, { m = "vv" })
		end)
		K:at(CFrame.new(s * 56, 0, -18), function()
			T(K, st):cyl(0, 0.3, 0, 9.4, 3, 12)
			P(K):cyl(0, 0, 0, 8.6, 36, 12, { noTop = true })
			T(K, K.fc):cyl(0, 13, 0, 9.1, 1, 12, { bottom = true })
			T(K, K.fc):cyl(0, 34.6, 0, 9.8, 1.6, 12, { bottom = true })
			T(K, roof)
			lathe(K, 0, 0, { { 36.2, 10.4 }, { 40, 7 }, { 58, 0 } }, 12, { turn = 15, facet = 0.04 })
			tb(K, C.yellow, 0, 57, 0, 0.7, 4, 0.7)
			local ap = 17.2 * cos(pi / 12)
			for _, a in { 0, -90 * s } do
				mass(K, 0, 0, ap, ap, function()
					win(K, "f", 0, 5, 3, 6.6, { m = "h", t = 0.5 })
					win(K, "f", 0, 16, 3, 6.6, { m = "h", t = 0.5 })
					archwin(K, "f", 0, 26, 3, 6, { t = 0.5, sill = false })
				end, a)
			end
		end)
		hedge(K, s * 21, -1.6, 22, 3, 3)
		for i = 0, 1 do
			local x, z = s * (14 + i * 14), -9
			T(K, st):cyl(x, 0.4, z, 1.6, 2.2, 6, { r2 = 2 })
			G(K, C.hedge)
			lathe(K, x, z, { { 2.6, 2 }, { 9, 0 } }, 6, { facet = 0.05 })
		end
	end
	-- coach house
	K.nosill = true
	mass(K, 74, 60, 44, 28, function()
		plinth(K, 2, st, 0.6)
		body(K, 0, 13)
		gable(K, 0, 13, 0, 44, 14, 28, { roof = roof, trim = K.fc, oe = 1.4, og = 1.4 })
		for _, u in { -10, 3, 16 } do
			archwin(K, "f", u, 0.4, 9.4, 11, { fill = "#6b3d28", sill = false })
		end
		for _, u in { -4, 10 } do
			dormer(K, u, 14.6, -12, 6, 5, 8, { roof = roof, trim = K.fc })
		end
		wins(K, "k", { -13, 0, 13 }, 4.4, 5, 6)
		wins(K, "l", { -6, 6 }, 4.4, 5, 6)
		chimney(K, 14, 8, 16, 32, 3.6, 3.6, C.brick)
	end)
	-- round pool
	T(K, "#efe6d4"):cyl(0, 0.35, 70, 19, 0.8, 16, { noTop = true })
	annulus(K, 0, 70, 1.15, 17, 19, 16, "#efe6d4")
	T(K, C.water):cyl(0, 0.4, 70, 17.2, 0.5, 16)
	T(K, st):cyl(0, 0.8, 70, 1.6, 2.6, 8)
	T(K, "#d3f0f7")
	lathe(K, 0, 70, { { 3.4, 0.9 }, { 8, 0 } }, 5)
	for s = -1, 1, 2 do
		lounger(K, s * 23, 66, 90 * s, C.cream)
		umbrella(K, s * 23, 78, 4, "#8a3a44", C.white)
		hedge(K, s * 28, 70, 3, 50, 4)
	end
	bed(K, 0, 39, 40, 4, { "#8a5fc0", "#f0e8f0", "#d9546a" }, 10, 40)
	-- boundary
	local cap = "#8d8270"
	estate(K, -98.6, -98, -10, -98, 6, st, cap, 3)
	estate(K, 10, -98, 98.6, -98, 6, st, cap, 3)
	estate(K, -98.6, -98, -98.6, 98.6, 6, st, cap, 4)
	estate(K, 98.6, -98, 98.6, 98.6, 6, st, cap, 4)
	estate(K, -98.6, 98.6, 98.6, 98.6, 6, st, cap, 4)
	for s = -1, 1, 2 do
		gatePost(K, s * 8.6, -98, 12, st, cap)
		fence(K, s * 7, -96, s * 7, -89, 8, C.dark, "iron", 7)
		oak(K, s * 78, -80, 34, 13, 310 + s)
	end
	oak(K, -80, -30, 30, 11, 315, { n = 2 })
	oak(K, -84, 10, 32, 11, 316, { n = 2 })
	oak(K, 88, 86, 26, 9, 318, { n = 2 })
	oak(K, 50, -78, 26, 9, 319, { n = 2 })
	for i = 0, 4 do
		cypress(K, 70, -44 + i * 9, 20, 2.8, i)
	end
end)

-- Cabins ---------------------------------------------------------------------------------------------------------------

-- Log walls: every second course stands out, log ends cross at the corners.
local function logs(K, y, h, n)
	local s = h / n
	P(K, "#b4aca4"):box(0, y, 0, K.mw - 0.6, h, K.md - 0.6, { skip = "t" })
	for i = 0, n - 1 do
		P(K, if i % 2 == 0 then "#ffffff" else "#ece6e0"):box(0, y + i * s + s * 0.1, 0, K.mw + 0.5, s * 0.8, K.md + 0.5, { bottom = true })
	end
	for i = 0, n - 1, 2 do
		for _, c in { -1, 1 } do
			P(K, "#e2d4c2"):box(0, y + i * s + s * 0.1, c * (K.md / 2 - 0.8), K.mw + 3.2, s * 0.8, 1.2, { bottom = true })
		end
	end
end

def("HS_Cabin_A", function(K) -- small log cabin
	K:size(80, 80, 38)
	K.tints = { "#a8713f", "#8a5a36", "#b98550", "#74503a" }
	K.fc = "#e8d9b8"
	local roof, dirt = "#4d6b4a", "#a98d62"
	ground(K, 80, 80, "#64994e", { { -8, -40, 4, -12, dirt }, { -30, -22, 16, -12, dirt }, { 14, -30, 36, 12, dirt }, { 4, -30, 14, -20, dirt } })
	mass(K, -8, 4, 38, 26, function()
		tb(K, C.stoneD, 0, 0.3, 0, 39, 1.8, 27)
		logs(K, 2, 11, 6)
		gable(K, 0, 13, 0, 38, 12, 26, { roof = roof, trim = C.woodD, oe = 2.6, og = 2.4, thick = 1.1 })
		door(K, "f", 4, 2.1, 5, 8.2, "#7f3b2c", { glass = true })
		wins(K, "f", { -10, 13.4 }, 5, 5.4, 5, { shut = "#7f3b2c" })
		wins(K, "l", { 6 }, 5, 5, 5)
		win(K, "r", 0, 5, 6, 5)
		wins(K, "k", { -10, 8 }, 5, 5.4, 5, { shut = "#7f3b2c" })
		wall(K, "r", 0, 0, function()
			K:at(CFrame.new(0, 15.6, 0), function()
				T(K, K.fc)
				ring(K, 4, 4, 0.5, 0.5, 0.2)
				Lit(K):panel("f", 0, 0, 4, 4, 0, 0.2)
			end)
		end)
		-- stone chimney, wide at the foot
		tb(K, C.stone, -21, 0.3, -3, 5, 12, 9)
		T(K, C.stone):box(-21, 12.3, -3, 5, 3, 9, { taper = { 0.8, 0.55 } })
		tb(K, C.stone, -21, 15.3, -3, 4, 13, 5, { skip = "t" })
		tb(K, C.stoneD, -21, 28.3, -3, 5, 1, 6, { bottom = true })
		tb(K, C.dark, -21, 29.3, -3, 2, 1, 2.6)
		for i = 0, 4 do
			tb(K, C.stoneD, -21.2 - (i % 2) * 0.1, 1.6 + i * 2.2, -3 + (i % 2 * 2 - 1) * 2, 5, 1.1, 2.6, { bottom = true })
		end
	end)
	-- porch
	tb(K, shade(C.wood, -0.2), -8, 0.3, -13, 38, 1.8, 8, { top = C.wood })
	K:at(CFrame.new(-8, 12.4, -9.6) * CFrame.Angles(rad(-14), 0, 0), function()
		tb(K, C.woodD, 0, 0, -4.2, 42, 0.9, 10.4, { bottom = true, top = roof })
	end)
	for _, x in { -26, -14, -1, 10 } do
		T(K, C.woodD):cyl(x, 2.1, -16.2, 0.75, 8.2, 6, { noTop = true })
	end
	rail(K, -26, -16.2, -8, -16.2, 2.1, 3, C.woodD, nil, 3)
	rail(K, 0, -16.2, 10, -16.2, 2.1, 3, C.woodD, nil, 3)
	steps(K, -4, -17, 6, 0.3, 2.1, 1, 1.8, C.wood)
	tb(K, C.wood, -20, 3.4, -11.6, 5, 0.5, 2.4, { bottom = true })
	tb(K, C.wood, -20, 3.9, -10.4, 5, 2.2, 0.4)
	-- woodpile, chopping block, fire
	for i = 0, 2 do
		for j = 0, 4 - i do
			K:at(CFrame.new(20 + j * 1.9 + i * 0.95, 1.4 + i * 1.6, 9) * CFrame.Angles(0, pi / 2, 0), function()
				T(K, if (i + j) % 2 == 0 then C.woodL else C.wood):wheel(0, 0, 0, 0.95, 4.4, 6)
			end)
		end
	end
	T(K, C.woodL):cyl(30, 0.4, 2, 1.5, 1.9, 7)
	beam(K, V(30, 2, 2), V(32.4, 5.4, 2.6), 0.35, 0.35, C.woodD)
	tb(K, C.steel, 30.2, 2.2, 2, 1.4, 1, 0.4)
	firepit(K, 24, -18, 2.4)
	for i = 1, 3 do
		local a = i * 1.9 - 0.4
		K:at(CFrame.new(24 + cos(a) * 6.4, 1.3, -18 + sin(a) * 6.4) * CFrame.Angles(0, pi / 2 - a, 0), function()
			T(K, C.woodD):wheel(0, 0, 0, 1, 5, 6)
		end)
	end
	mass(K, 30, 31, 8, 8, function() -- outhouse
		tb(K, C.wood, 0, 0.3, 0, 7, 10, 7, { skip = "t" })
		K:at(CFrame.new(0, 10.2, 0) * CFrame.Angles(rad(-10), 0, 0), function()
			tb(K, roof, 0, 0, 0, 9, 0.8, 9.6, { bottom = true })
		end)
		K.md = 7
		door(K, "f", 0, 0.8, 3.6, 7, C.woodD, { lamp = false, fc = C.woodL })
	end)
	pine(K, -32, -28, 34, 7.5, 401)
	pine(K, -33, 31, 38, 7, 402)
	pine(K, -16, 32, 28, 6.4, 403)
	pine(K, 6, 33, 34, 6.6, 404)
	pine(K, 33, -33, 26, 6, 405)
	T(K, C.stone):blob(-24, 0.9, -32, 2.6, 1.9, 2.2, 5, 0.15)
	T(K, C.stoneD):blob(12, 0.7, 22, 2, 1.4, 2.4, 7, 0.15)
	bush(K, -30, -10, 2.2, 3)
	mailbox(K, 6.6, -37, roof)
end)

def("HS_Cabin_B", function(K) -- tall lodge with a loft and a glass gable
	K:size(80, 80, 42)
	K.tints = { "#8f5e38", "#b07a48", "#6f4d38", "#a5653c" }
	K.fc = "#33473f"
	local roof, dirt = "#8a4034", "#b39768"
	ground(K, 80, 80, "#5f9449", { { 12, -40, 28, 4, dirt }, { -10, -40, -3, -20, dirt }, { -26, -26, 12, -18, dirt } })
	mass(K, -8, 5, 34, 36, function()
		tb(K, C.stone, 0, 0.3, 0, 35.4, 4.2, 37.4)
		logs(K, 4.4, 13.2, 7)
		gable(K, 0, 17.6, 0, 36, 18, 34, { yaw = 90, roof = roof, trim = C.woodD, oe = 2.4, og = 3, thick = 1.2 })
		wall(K, "f", 0, 0, function() -- glazed gable
			K:layer("lit")
			K:poly({ V(0, 19.4, -0.5), V(-11.4, 19.4, -0.5), V(0, 31.4, -0.5) }, "#ffe2ae")
			K:poly({ V(11.4, 19.4, -0.5), V(0, 19.4, -0.5), V(0, 31.4, -0.5) }, "#ffd592")
			for s = -1, 1, 2 do
				beam(K, V(s * 12.4, 19, -0.6), V(0, 32.4, -0.6), 0.9, 1, C.woodD)
				tb(K, C.woodD, s * 5.6, 19, -0.6, 0.7, 6.6, 0.9, { skip = "k" })
			end
			tb(K, C.woodD, 0, 19, -0.6, 0.9, 13, 1, { skip = "k" })
			tb(K, C.woodD, 0, 18.4, -0.7, 27, 1, 1.2, { skip = "k", bottom = true })
		end)
		door(K, "f", 1.6, 4.5, 6, 8.6, "#33473f", { glass = true })
		wins(K, "f", { -10, 12 }, 7, 6, 6, { m = "v" })
		wins(K, "l", { -10, 10 }, 7.4, 6, 5.6, { m = "v" })
		wins(K, "r", { -12, 0, 12 }, 7.4, 5, 5.6, { m = "v" })
		wins(K, "k", { -9, 9 }, 7.4, 6, 5.6, { m = "v" })
		win(K, "k", 0, 21, 7, 5.6, { m = "vv" })
		tb(K, C.stone, -18.8, 0.3, 4, 4.4, 35, 7, { skip = "t" })
		tb(K, C.stoneD, -18.8, 35.3, 4, 5.4, 1, 8, { bottom = true })
		tb(K, C.dark, -18.8, 36.3, 4, 2, 1.2, 4)
	end)
	-- raised deck in front
	for _, x in { -24, -12, 0, 8 } do
		tb(K, C.stoneD, x, 0.3, -21.6, 1.8, 3.4, 1.8, { skip = "t" })
	end
	tb(K, C.woodD, -8, 3.4, -18, 36, 1.1, 10, { bottom = true, top = C.wood })
	rail(K, -25.6, -22.6, -11, -22.6, 4.5, 3.2, C.woodD, nil, 3)
	rail(K, -2, -22.6, 9.6, -22.6, 4.5, 3.2, C.woodD, nil, 3)
	rail(K, -25.6, -22.6, -25.6, -13.6, 4.5, 3.2, C.woodD, nil, 3)
	rail(K, 9.6, -22.6, 9.6, -13.6, 4.5, 3.2, C.woodD, nil, 3)
	steps(K, -6.5, -23, 7, 0.3, 4.5, 3, 1.7, C.wood)
	-- lean-to woodshed and canoe
	posts(K, { { 13.6, 8 }, { 24, 8 }, { 24, 22 }, { 13.6, 22 } }, 0.4, 9.6, 1, C.woodD)
	K:at(CFrame.new(18.4, 10.4, 15) * CFrame.Angles(0, 0, rad(-12)), function()
		tb(K, C.woodD, 0, 0, 0, 15, 0.9, 18, { bottom = true, top = roof })
	end)
	for i = 0, 2 do
		for j = 0, 5 do
			T(K, if (i + j) % 2 == 0 then C.woodL else C.wood):wheel(15.4, 1.3 + i * 1.7, 9.6 + j * 2, 0.95, 3.4, 6)
		end
	end
	K:at(CFrame.new(30, 1.6, -26) * CFrame.Angles(0, rad(20), 0), function()
		local function sec(z, w, h)
			return { V(w, h, z), V(0, 0.2 + (h - 2.2) * 0.4, z), V(-w, h, z) }
		end
		T(K, C.red)
		local a, b, c, d = sec(-8, 0.05, 3.2), sec(-4, 1.7, 2.2), sec(4, 1.7, 2.2), sec(8, 0.05, 3.2)
		K:loft({ a, b, c, d }, { C.red, C.red, "#d9b27a" })
		tb(K, C.woodD, 0, -1.2, -4, 4, 1.8, 0.7)
		tb(K, C.woodD, 0, -1.2, 4, 4, 1.8, 0.7)
	end)
	firepit(K, 28, 32, 2.2)
	picnic(K, 14, 32, C.wood, 0)
	pine(K, -33, -30, 38, 7, 411)
	pine(K, -20, -33, 26, 6, 412)
	pine(K, -34, 0, 30, 5.6, 413)
	pine(K, -32, 32, 42, 7.6, 414)
	pine(K, -8, 34, 32, 6, 415)
	pine(K, 34, 6, 40, 6, 416)
	T(K, C.stone):blob(-14, 0.8, -34, 2.4, 1.6, 2, 5, 0.15)
	T(K, C.stoneD):blob(34, 1.2, -10, 3, 2.4, 2.6, 9, 0.15)
	mailbox(K, 9.6, -37, C.red)
end)

-- Trailers -------------------------------------------------------------------------------------------------------------

local function flamingo(K, x, z, yaw)
	K:at(CFrame.new(x, 0.4, z) * CFrame.Angles(0, rad(yaw), 0), function()
		tb(K, C.dark, 0, 0, 0, 0.2, 2, 0.2)
		T(K, "#ef7fa6"):box(0, 1.8, 0, 1, 1.1, 1.8, { taper = 0.6, bottom = true })
		beam(K, V(0, 2.4, -0.8), V(0, 4.1, -1.2), 0.35, 0.35, "#ef7fa6")
		tb(K, "#ef7fa6", 0, 3.9, -1.5, 0.5, 0.5, 0.9, { bottom = true })
	end)
end

def("HS_Trailer_A", function(K) -- single-wide with an awning deck
	K:size(60, 60, 20)
	K.tints = { "#e9e2d0", "#a9cfd0", "#efc3a4", "#d9d07f", "#b8c7a0", "#d6dade" }
	local stripe = "#3f8f8a"
	ground(K, 60, 60, "#86ae5e", { { 13, -30, 27, 0, "#b8a27c" }, { -14, -30, -9, -10, "#b8a27c" }, { -22, -12, 6, -8, "#b8a27c" } })
	mass(K, -2, 8, 50, 14, function()
		tb(K, "#8d8f8c", 0, 0.3, 0, 49, 2.4, 13, { skip = "t" })
		for i = -5, 5 do
			tb(K, "#75777a", i * 4.4, 0.3, 0, 0.6, 2.4, 13.6)
		end
		body(K, 2.6, 10, nil, { bottom = true })
		band(K, 4.6, 1.6, stripe, 0.2)
		T(K, C.steel)
		extr(K, { { -7.8, 12.6 }, { 7.8, 12.6 }, { 7.4, 13.6 }, { 4, 15 }, { -4, 15 }, { -7.4, 13.6 } }, -25.8, 25.8, "#aeb4ba")
		wins(K, "f", { -18, 18 }, 7, 7, 4.2, { m = "v" })
		win(K, "f", 8, 7.4, 4, 3.6, { m = "" })
		door(K, "f", -5, 3, 4.4, 8.2, stripe, { glass = true })
		wins(K, "k", { -18, -4, 12 }, 7, 5.4, 4, { m = "v" })
		win(K, "l", 0, 7, 6, 4.2, { m = "v" })
		win(K, "r", 0, 7, 6, 4.2, { m = "v" })
		acunit(K, 12, 14.8, 0, 3.4)
		T(K, C.metal):cyl(-16, 14.8, 2, 0.6, 2.4, 6)
		T(K, C.steel) -- hitch
		beam(K, V(25, 2.4, -3), V(28.6, 1.6, 0), 0.5, 0.5, C.metal)
		beam(K, V(25, 2.4, 3), V(28.6, 1.6, 0), 0.5, 0.5, C.metal)
	end)
	-- deck and striped awning
	deck(K, -10, -3.4, 22, 8.8, 2.6, C.woodL)
	steps(K, -11.4, -7.8, 6, 0.3, 2.6, 1, 1.7, C.wood)
	for i = 0, 6 do
		K:at(CFrame.new(-10 + (i - 3) * 3.2, 12.2, 1) * CFrame.Angles(rad(-12), 0, 0), function()
			tb(K, if i % 2 == 0 then C.white else stripe, 0, 0, -4.8, 3.2, 0.5, 10.4, { bottom = true })
		end)
	end
	posts(K, { { -20.4, -7.2 }, { 0.4, -7.2 } }, 2.6, 10.6, 0.6, C.white)
	rail(K, -20.6, -7.4, -14.8, -7.4, 2.6, 2.8, C.white, nil, 1.9)
	rail(K, -8, -7.4, 0.6, -7.4, 2.6, 2.8, C.white, nil, 1.9)
	K:at(CFrame.new(0, 2.2, 0), function()
		lounger(K, -17, -3.4, 90, C.orange)
	end)
	-- gas tank, dish, junk
	T(K, C.white):wheel(20, 2.4, 22, 1.8, 7, 8)
	tb(K, C.stoneD, 17.6, 0.3, 22, 0.8, 1.4, 2.4)
	tb(K, C.stoneD, 22.4, 0.3, 22, 0.8, 1.4, 2.4)
	flamingo(K, -24, -16, 30)
	flamingo(K, -20, -19, -20)
	flamingo(K, 3, -20, 60)
	T(K, C.rubber):cyl(6, 0.3, -14, 2.4, 1.1, 8, { top = C.soil })
	bush(K, 6, -14, 1.7, 4, "#d9546a", 1.5, 0.9)
	picnic(K, -16, 22, C.wood, 10)
	bbq(K, -4, 23)
	oak(K, 6, 24, 20, 5.8, 421)
	fence(K, -29.4, -29.4, -15, -29.4, 3.4, C.white, "picket")
	fence(K, -8, -29.4, 12, -29.4, 3.4, C.white, "picket")
	fence(K, -29.4, -29.4, -29.4, 29.4, 4, C.woodL, "rail", 12)
	fence(K, 29.4, -29.4, 29.4, 29.4, 4, C.woodL, "rail", 12)
	fence(K, -29.4, 29.4, 29.4, 29.4, 4, C.woodL, "rail", 12)
	mailbox(K, 10.8, -26, stripe)
	bins(K, 25.6, 1, C.blue)
end)

def("HS_Trailer_B", function(K) -- rounded silver caravan with a timber lean-to
	K:size(60, 60, 22)
	K.tints = { "#cfd6dc", "#e8d9b0", "#9fc4c8", "#e3a08a", "#d9dfe0" }
	local acc = "#c8553d"
	ground(K, 60, 60, "#7fa858", { { -28, -30, -14, 8, "#b09a74" }, { -14, -14, 18, -7, "#b09a74" }, { 4, -30, 10, -14, "#b09a74" } })
	K:at(CFrame.new(2, 0, 4), function()
		local function sec(x, k, up)
			local p = { { -6, 3 }, { 6, 3 }, { 6.8, 5 }, { 6.8, 10 }, { 5.2, 13 }, { 2.4, 14.4 }, { -2.4, 14.4 }, { -5.2, 13 }, { -6.8, 10 }, { -6.8, 5 } }
			local r = {}
			for i, q in p do
				r[i] = V(x, up + (q[2] - up) * k, q[1] * k)
			end
			return r
		end
		P(K):loft({ sec(-19, 0.62, 8), sec(-16.6, 0.9, 8), sec(-13, 1, 8), sec(13, 1, 8), sec(16.6, 0.9, 8), sec(19, 0.62, 8) }, { "#d0d0d0", "#ffffff", "#ffffff", "#ffffff", "#ffffff", "#ffffff", "#ffffff", "#ffffff", "#ffffff", "#d8d8d8" }, { caps = true })
		mass(K, 0, 0, 26, 13.6, function()
			band(K, 5.4, 1.4, acc, 0.15)
			wins(K, "f", { -8.6, 8 }, 7.4, 6, 3.4, { m = "v", fc = C.dark, sill = false })
			door(K, "f", 0, 3.4, 4, 7, acc, { glass = true, fc = C.dark })
			wins(K, "k", { -8, 0, 8 }, 7.4, 5.4, 3.4, { m = "", fc = C.dark, sill = false })
			tb(K, C.metal, 0, 2.2, 0, 27, 0.9, 11, { bottom = true })
		end)
		for s = -1, 1, 2 do
			for _, x in { 5, 9.4 } do
				T(K, C.rubber):at(CFrame.new(x, 1.9, s * 6.4) * CFrame.Angles(0, pi / 2, 0), function()
					K:wheel(0, 0, 0, 1.9, 1.2, 8)
					T(K, C.steel):wheel(0, 0, 0, 0.9, 1.4, 6)
				end)
			end
			tb(K, C.stoneD, -10, 0.3, s * 4.6, 2.4, 2, 2.4)
			tb(K, C.metal, s * 18.6 - s, 7, 0, 3.4, 3.6, 5.6)
		end
		mass(K, 0, 0, 37.4, 6, function()
			win(K, "l", 0, 7.4, 4.4, 2.6, { m = "", fc = C.dark, sill = false })
			win(K, "r", 0, 7.4, 4.4, 2.6, { m = "", fc = C.dark, sill = false })
		end)
		beam(K, V(-18, 2.7, 0), V(-23.4, 2.2, 0), 0.8, 0.6, C.metal)
		T(K, C.steel):cyl(-20.4, 2.8, 0, 1, 2.6, 7)
		acunit(K, 5, 14.2, 0, 3)
	end)
	-- timber porch roof on poles
	deck(K, 3, -7.4, 24, 9, 1.6, C.wood)
	K:at(CFrame.new(3, 12.8, -2.6) * CFrame.Angles(rad(-8), 0, 0), function()
		tb(K, C.woodD, 0, 0, -4.8, 25, 0.5, 11, { bottom = true, top = "#9aa1a6" })
		for i = -4, 4 do
			tb(K, "#848b91", i * 2.7, 0.5, -4.8, 0.5, 0.35, 11)
		end
	end)
	posts(K, { { -8, -11.4 }, { 3, -11.4 }, { 14, -11.4 } }, 1.6, 11.4, 0.8, C.woodD)
	for i = 0, 5 do -- string of bulbs
		Lit(K, "#ffdf8a"):box(-7 + i * 4, 10.5, -12.2, 0.7, 0.9, 0.7, { bottom = true })
	end
	K:at(CFrame.new(0, 1.2, 0), function()
		lounger(K, 10, -7.6, 200, acc)
	end)
	-- yard
	shed(K, 20, 22, 12, 10, 7.4, "#8d8a80", "#6e4a3c", 0)
	for i, p in { { -24, 16 }, { -21, 18.4 }, { -24.4, 20.4 } } do
		T(K, C.rubber):cyl(p[1], 0.3 + (if i == 2 then 0 else 0), p[2], 1.9, 1.2, 8, { top = C.char })
	end
	T(K, C.rubber):cyl(-24, 1.5, 16.2, 1.9, 1.2, 8, { top = C.char })
	tb(K, C.metal, -4, 0.3, 25, 0.6, 7, 0.6)
	K:at(CFrame.new(-4, 8, 25) * CFrame.Angles(rad(-35), 0, 0), function()
		T(K, C.steel):at(CFrame.Angles(-pi / 2, 0, 0), function()
			K:cyl(0, 0, 0, 0.8, 0.9, 8, { r2 = 2.8, bottom = true, top = C.white })
		end)
	end)
	firepit(K, -12, 21, 2)
	K:at(CFrame.new(-12, 1.2, 26) , function()
		T(K, C.woodD):wheel(0, 0, 0, 0.9, 6, 6)
	end)
	fence(K, -29.4, -29.4, -29.4, 29.4, 5, C.wood, "board", 12)
	fence(K, 29.4, -29.4, 29.4, 29.4, 5, C.wood, "board", 12)
	fence(K, -29.4, 29.4, 29.4, 29.4, 5, C.wood, "board", 12)
	palm(K, 20, -20, 24, 7.4, 431, { short = true, fronds = 7 })
	grass(K, -2, -23, 3.4, nil, 3)
	grass(K, 13, -25, 3, nil, 4)
	T(K, C.stone):blob(24, 0.8, -26, 2, 1.4, 1.8, 6, 0.15)
	flamingo(K, 0, -19, 20)
	mailbox(K, 1.6, -27, acc)
	bins(K, -26.6, 4, C.green)
end)

-- Hillside villas ------------------------------------------------------------------------------------------------------

def("HS_Hill_A", function(K) -- white stacked villa, infinity pool over the edge
	K:size(110, 110, 34)
	K.tints = { "#f3f1ea", "#e5ddcd", "#d5d9dc", "#cbbca4" }
	K.fc, K.nosill = C.char, true
	local wd, pv, side = "#a2703f", "#d8d4ca", "#98938a"
	ground(K, 110, 110, "#73ab5b", {
		{ -48, -55, -20, -8, "#a9abad" }, { 4, -55, 10, -24, "#c9c6bc" }, { -20, -30, 10, -24, "#c9c6bc" }, { -48, 10, 52, 55, pv },
	}, { bottom = -30, side = side })
	-- storey let into the slope, on the back and sides of the slab
	for _, x in { -54, -36, -18, 0, 18, 36, 54 } do
		tb(K, shade(side, -0.12), x, -30, 55.2, 2.4, if x >= 0 and x < 50 then 15 else 29.4, 1.4)
	end
	for _, z in { -30, 0, 30 } do
		for s = -1, 1, 2 do
			tb(K, shade(side, -0.12), s * 55.2, -30, z, 1.4, 29.4, 2.4)
		end
	end
	mass(K, 0, 0, 110, 110, function()
		for _, u in { -45, -27 } do
			win(K, "k", u, -13, 12, 9, { m = "vv" })
		end
	end)
	tb(K, C.char, -34, -14.6, 56, 41, 0.8, 3.4, { bottom = true })
	mass(K, 8, -8, 62, 32, function() -- entrance floor
		body(K, 0, 13)
		plinth(K, 0.9, C.char, 0.3)
		flat(K, 13, 1.6, C.white, "#a9abad", 1.4)
		door(K, "f", -2, 0.8, 6, 10, wd, { glass = true, fc = C.char })
		planks(K, "f", 8, 0.4, 11, 12.6, wd, 8)
		win(K, "f", -18, 7, 18, 3.6, { m = "vv" })
		win(K, "f", 23, 3, 10, 8, { m = "v" })
		win(K, "k", -13, 0.9, 28, 11, { m = "vvv" })
		win(K, "k", 16, 0.9, 26, 11, { m = "vvv" })
		win(K, "r", 0, 3, 18, 8, { m = "vv" })
	end)
	mass(K, 18, 4, 58, 28, function() -- upper box looking out over the terrace
		body(K, 14.6, 13, nil, { bottom = true })
		tb(K, C.white, 0, 14, 0, 59, 0.9, 29, { bottom = true })
		flat(K, 27.6, 1.8, C.white, "#a9abad", 0.8)
		win(K, "k", 0, 16, 50, 10, { m = "vvvvv", out = 1.6, t = 1 })
		win(K, "r", 0, 17, 18, 8, { m = "vv", out = 1 })
		win(K, "f", -14, 17, 20, 7.4, { m = "vv", out = 1 })
		planks(K, "f", 14, 15.6, 20, 11.6, wd, 12)
		win(K, "l", 0, 17, 10, 7.4, { m = "v" })
		acunit(K, -18, 28.4, -4, 4.4)
		K:at(CFrame.new(8, 28.4, 0) * CFrame.Angles(rad(8), 0, 0), function()
			for i = 0, 2 do
				tb(K, "#27406b", i * 7, 0.8, 0, 6.4, 0.5, 12, { top = "#2f5490", bottom = true })
			end
		end)
	end)
	for s = -1, 1, 2 do -- slanted legs under the overhang
		beam(K, V(18 + s * 22, 0.4, 14), V(18 + s * 26, 14, 17), 1.1, 1.1, C.char)
		beam(K, V(18 + s * 22, 0.4, 14), V(18 + s * 18, 14, 17), 1.1, 1.1, C.char)
	end
	tb(K, C.stoneD, -9.6, 0.3, -20, 3.4, 30, 14)
	mass(K, -36, 4, 26, 28, function() -- garage with roof garden
		tb(K, C.stoneD, 0, 0.3, 0, 26, 11.7, 28, { skip = "t" })
		flat(K, 12, 1.8, C.white, "#7fae63", 0.8)
		garage(K, "f", 0, 0.4, 20, 9.4, wd, { fc = C.char, glass = false })
		win(K, "l", 0, 4, 16, 5, { m = "vv" })
		win(K, "k", 0, 3, 18, 7, { m = "vv" })
		for i = 1, 5 do
			grass(K, -11 + i * 3.8, (i % 3 - 1) * 7, 3, nil, i)
		end
	end)
	K:at(CFrame.new(-36, 12.6, 4), function()
		bush(K, 7, 8, 2.4, 3)
		bush(K, -8, -7, 2.2, 5, C.hedgeT)
	end)
	-- terrace
	T(K, "#ecebe6")
	tray(K, 18, 0.35, 46, 60, 17, 0.9, 1.4, C.water, 0.65)
	tb(K, "#7fd6ec", 18, -13, 55.1, 56, 14, 0.8, { bottom = true })
	tb(K, "#ecebe6", 18, -15, 56, 60, 2.4, 3.6, { bottom = true, top = C.water })
	rail(K, -54, 54.2, -12.6, 54.2, 0.4, 3.6, C.char, "glass")
	rail(K, -54.4, 19, -54.4, 54, 0.4, 3.6, C.char, "glass")
	rail(K, 54.4, 10, 54.4, 54, 0.4, 3.6, C.char, "glass")
	for i = 0, 3 do
		lounger(K, 0 + i * 9, 32, 180, C.white)
	end
	umbrella(K, 4.5, 29, 4.4, C.orange)
	umbrella(K, 22.5, 29, 4.4, C.orange)
	umbrella(K, -28, 30, 5, C.white, C.char)
	firepit(K, -34, 44, 2.6)
	tb(K, C.white, -44, 0.4, 44, 3.4, 2, 14)
	tb(K, "#6d8fa6", -44, 2.4, 44, 3, 0.7, 13.4)
	planter(K, 36, -40, 26, 4, 2.4, "#8f9296")
	planter(K, 14, -40, 3.4, 22, 2.4, "#8f9296", "#8fb65c")
	palm(K, 32, -34, 34, 10, 501, { fronds = 7 })
	palm(K, 44, -26, 28, 9, 502, { fronds = 7 })
	palm(K, -12, -44, 30, 9.4, 503, { fronds = 7 })
	for i = 0, 4 do
		cypress(K, 51, -48 + i * 7.4, 20 + i % 2 * 3, 2.7, i)
	end
	estate(K, -20, -53.6, 3, -53.6, 4, "#e9e7e1", C.char, 1)
	estate(K, 11, -53.6, 53.6, -53.6, 4, "#e9e7e1", C.char, 2)
	mailbox(K, -17.4, -50, C.char)
end)

def("HS_Hill_B", function(K) -- timber and stone villa with butterfly roofs and a round terrace
	K:size(110, 110, 38)
	K.tints = { "#e8e1d2", "#b98a5c", "#cfd3d0", "#a5745a" }
	K.fc, K.nosill = "#3a3230", true
	local wd, st, pv, side, roof = "#b07a48", "#8c8579", "#d3c7b0", "#8a7f70", "#474c52"
	ground(K, 110, 110, "#6aa354", {
		{ 20, -55, 46, -10, "#b5aea0" }, { -14, -55, -7, -20, pv }, { -52, 14, 14, 48, pv }, { 14, 14, 24, 24, pv },
	}, { bottom = -30, side = side })
	for i = 0, 4 do -- stepped retaining walls
		tb(K, shade(side, i % 2 * 0.08 - 0.12), -44 + i * 22, -30, 55.4, 20, 16 + (i % 2) * 6, 1.6)
	end
	for s = -1, 1, 2 do
		for i = 0, 2 do
			tb(K, shade(side, i % 2 * 0.08 - 0.12), s * 55.4, -30, -34 + i * 34, 1.6, 18 + (i % 2) * 5, 30)
		end
	end
	mass(K, -16, 0, 56, 30, function() -- living wing, roof rising to the view
		body(K, 0, 12)
		tb(K, st, 0, 0.3, 0, 57, 3, 31)
		P(K)
		extr(K, { { -15, 12 }, { 15, 12 }, { 15, 20 } }, -28, 28)
		local s = 8 / 30
		T(K, wd)
		extr(K, { { -20, 12 - 5 * s }, { 21, 20 + 6 * s }, { 21, 21.4 + 6 * s }, { -20, 13.4 - 5 * s } }, -31, 31)
		T(K, roof)
		K:quad(V(30.4, 13.7 - 4.6 * s, -19.6), V(-30.4, 13.7 - 4.6 * s, -19.6), V(-30.4, 21.7 + 5.6 * s, 20.6), V(30.4, 21.7 + 5.6 * s, 20.6))
		door(K, "f", 6, 0.8, 6, 9, "#c98a2b", { glass = true })
		win(K, "f", -12, 5, 20, 5, { m = "vvv" })
		win(K, "f", 20, 5, 8, 5, { m = "v" })
		for i = -1, 1 do
			win(K, "k", i * 18, 1.2, 15, 9.6, { m = "vv" })
			win(K, "k", i * 18, 12.6, 15, 6, { m = "vv" })
		end
		planks(K, "l", 2, 3.6, 20, 8.4, wd, 12)
		for _, u in { -26, -9, 9, 26 } do
			beam(K, V(u, 12, 15.6), V(u, 20.4, 19.6), 0.9, 1, wd)
		end
	end)
	mass(K, 27, 0, 30, 34, function() -- bedroom tower, roof the other way
		tb(K, st, 0, 0.3, 0, 30, 12.2, 34, { skip = "t" })
		tb(K, wd, 0, 12.4, 0, 32, 1.2, 36, { bottom = true })
		body(K, 13.6, 12)
		P(K)
		extr(K, { { -17, 25.6 }, { 17, 25.6 }, { -17, 31.6 } }, -15, 15)
		local s = 6 / 34
		T(K, wd)
		extr(K, { { -22, 31.6 + 5 * s }, { 20, 25.6 - 3 * s }, { 20, 27 - 3 * s }, { -22, 33 + 5 * s } }, -18, 18)
		T(K, roof)
		K:quad(V(17.4, 33.3 + 4.6 * s, -21.6), V(-17.4, 33.3 + 4.6 * s, -21.6), V(-17.4, 27.3 - 2.6 * s, 19.6), V(17.4, 27.3 - 2.6 * s, 19.6))
		garage(K, "f", 4, 0.4, 18, 9.4, wd, { fc = K.fc })
		win(K, "f", -6, 16, 12, 8, { m = "vv" })
		planks(K, "f", 8, 14, 11, 15, wd, 7)
		win(K, "r", 0, 16.4, 20, 7, { m = "vvv" })
		win(K, "r", 0, 5, 16, 4, { m = "vv" })
		win(K, "l", 6, 17, 8, 6, { m = "v" })
		win(K, "k", 0, 15, 22, 9, { m = "vvv" })
		win(K, "k", 0, 1.2, 18, 9, { m = "vvv" })
		tb(K, wd, 0, 13, 20.6, 26, 0.9, 7.4, { bottom = true })
		rail(K, -12.6, 24, 12.6, 24, 13.9, 3.2, C.char, "glass")
		for s2 = -1, 1, 2 do
			rail(K, s2 * 12.8, 17.4, s2 * 12.8, 24, 13.9, 3.2, C.char, "glass")
		end
	end)
	-- round stone chimney tower
	T(K, st):cyl(9, 0.3, -12, 5, 34, 10, { r2 = 4.2 })
	T(K, shade(st, 0.2)):cyl(9, 34.3, -12, 5, 1.2, 10, { bottom = true })
	T(K, C.dark):cyl(9, 35.5, -12, 2.4, 1.4, 8)
	-- round terrace
	T(K, st):cyl(34, -30, 38, 16.4, 31.4, 16, { top = pv })
	for i = 0, 9 do
		local a, b = (i / 15.6 * 2 - 0.36) * pi, ((i + 1) / 15.6 * 2 - 0.36) * pi
		local p, q = V(34 + cos(a) * 15.6, 1.4, 38 + sin(a) * 15.6), V(34 + cos(b) * 15.6, 1.4, 38 + sin(b) * 15.6)
		K:at(CFrame.lookAt((p + q) / 2, q), function()
			tb(K, C.glassy, 0, 0, 0, 0.3, 3, (q - p).Magnitude, { skip = "t" })
			tb(K, C.char, 0, 3, 0, 0.8, 0.5, (q - p).Magnitude + 0.2, { bottom = true })
		end)
	end
	K:at(CFrame.new(34, 1, 38), function()
		firepit(K, 0, 0, 3)
		for i = 0, 4 do
			K:at(CFrame.Angles(0, rad(-60 - i * 34), 0) * CFrame.new(0, 0.4, -8.4), function()
				tb(K, wd, 0, 0, 0, 5, 1.6, 2.6)
				tb(K, C.cream, 0, 1.6, 0, 4.8, 0.6, 2.4)
			end)
		end
	end)
	pool(K, -22, 36, 48, 14, { rim = "#e8e0cf" })
	hottub(K, 10, 35, 5)
	for i = 0, 2 do
		lounger(K, -40 + i * 8, 23, 180, "#c98a2b")
	end
	umbrella(K, -12, 22, 4.6, C.cream, wd)
	rail(K, -54.4, 14, -54.4, 54.4, 0.4, 3.6, C.char, "glass")
	rail(K, -54.4, 54.4, 20, 54.4, 0.4, 3.6, C.char, "glass")
	for i = 0, 3 do
		planter(K, -48 + i * 17, 51, 12, 3.4, 2, st, if i % 2 == 0 then C.hedgeT else "#9d7bc0")
	end
	pine(K, -44, -40, 36, 8, 511)
	pine(K, -30, -46, 28, 6.4, 512)
	pine(K, -48, -16, 30, 6, 513)
	oak(K, 2, -42, 26, 8.6, 514)
	pine(K, 50, -44, 30, 5, 515)
	T(K, C.stone):blob(-24, 1.2, -30, 4, 2.6, 3, 5, 0.15)
	T(K, C.stoneD):blob(-18, 0.8, -26, 2, 1.6, 2, 8, 0.15)
	T(K, C.stone):blob(12, 0.9, -34, 2.4, 2, 2, 11, 0.15)
	for i = 1, 5 do
		grass(K, -20 - i * 3 % 7, -50 + i * 4, 3, nil, i)
	end
	mailbox(K, 17, -51, "#c98a2b")
end)

-- Farm -----------------------------------------------------------------------------------------------------------------

-- extr along Z: profile { {x, y}, ... } from z0 to z1.
local function extrZ(K, pts, z0, z1, side)
	local p = {}
	for i, q in pts do
		p[i] = { -q[1], q[2] }
	end
	K:at(CFrame.Angles(0, -pi / 2, 0), function()
		extr(K, p, z0, z1, side)
	end)
end

-- A big gambrel barn: gable to the front, walls in paint. eh = eaves, th = ridge.
local function barn(K, x, z, w, len, eh, th, o)
	o = o or {}
	local roof, wh, dr = o.roof or "#5a6068", C.white, o.door or "#7d2f29"
	mass(K, x, z, w, len, function()
		tb(K, C.stoneD, 0, 0.3, 0, w + 1, 2.2, len + 1)
		if o.red then
			T(K, o.red)
		else
			P(K)
		end
		local hw, kx, ky = w / 2, w * 0.32, eh + (th - eh) * 0.62
		K:box(0, 0, 0, w, eh, len, { skip = "t" })
		local pf = { { hw, eh }, { -hw, eh }, { -kx, ky }, { 0, th }, { kx, ky } }
		local f, b = {}, {}
		for i, p in pf do
			f[i] = V(p[1], p[2], -len / 2)
			b[i] = V(-p[1], p[2], len / 2)
		end
		K:poly(f)
		K:poly(b)
		local sl = (ky - eh) / (hw - kx)
		local l2, oh = len / 2 + 2.6, 1.8
		for s = -1, 1, 2 do
			T(K, roof)
			extrZ(K, { { s * (hw + oh), eh - oh * sl }, { s * kx, ky }, { s * (kx + 0.3), ky + 1.2 }, { s * (hw + oh + 1), eh - oh * sl + 0.7 } }, -l2, l2, wh)
			T(K, shade(roof, 0.08))
			extrZ(K, { { s * kx, ky }, { 0, th }, { 0, th + 1.3 }, { s * (kx + 0.3), ky + 1.2 } }, -l2, l2, wh)
			for _, e in { -1, 1 } do
				local zz = e * (len / 2 + 0.35)
				beam(K, V(s * hw, eh, zz), V(s * kx, ky, zz), 0.7, 1.4, wh)
				beam(K, V(s * kx, ky, zz), V(0, th, zz), 0.7, 1.4, wh)
			end
		end
		tb(K, wh, 0, eh - 0.6, 0, w + 0.9, 1.2, len + 0.9, { bottom = true })
		corners(K, 2.4, eh - 2.8, wh, 1.6)
		local dw, dh = w * 0.42, eh * 0.84
		for _, side in { "f", "k" } do
			wall(K, side, 0, 0.5, function()
				T(K, wh)
				ring(K, dw, dh, 1.2, 1, 0.3)
				T(K, dr):panel("f", 0, 0, dw, dh, 0, 0.3)
				tb(K, wh, 0, 0, -0.5, 0.9, dh, 0.6, { skip = "k" })
				for s = -1, 1, 2 do
					beam(K, V(s * 0.6, 0.6, -0.45), V(s * (dw / 2 - 0.2), dh - 0.6, -0.45), 0.4, 0.9, wh)
					beam(K, V(s * (dw / 2 - 0.2), 0.6, -0.5), V(s * 0.6, dh - 0.6, -0.5), 0.4, 0.9, wh)
				end
			end)
		end
		local lw, lh = w * 0.18, (th - eh) * 0.42
		wall(K, "f", 0, eh + (th - eh) * 0.16, function() -- hay loft with hoist
			T(K, wh)
			ring(K, lw, lh, 0.8, 0.8, 0.25)
			T(K, dr):panel("f", 0, 0, lw, lh, 0, 0.25)
			beam(K, V(-lw / 2, 0.2, -0.4), V(lw / 2, lh - 0.2, -0.4), 0.3, 0.7, wh)
			beam(K, V(lw / 2, 0.2, -0.45), V(-lw / 2, lh - 0.2, -0.45), 0.3, 0.7, wh)
		end)
		tb(K, C.woodD, 0, th - 3, -len / 2 - 2.6, 1, 1, 6, { bottom = true })
		tb(K, C.dark, 0, th - 6, -len / 2 - 4.6, 0.3, 3, 0.3, { bottom = true })
		win(K, "k", 0, eh + 3, 5, 5, { fc = wh })
		for i = 1, o.n or 4 do
			local u = len * ((i - 0.5) / (o.n or 4) - 0.5)
			win(K, "l", u, eh * 0.42, 4.4, 4.4, { fc = wh })
			win(K, "r", u, eh * 0.42, 4.4, 4.4, { fc = wh })
		end
		-- cupolas
		for _, u in o.cup or { 0 } do
			tb(K, wh, 0, th - 0.4, u, 5, 5, 5, { skip = "t" })
			for _, sd in { 0, 90, 180, 270 } do
				K:at(CFrame.new(0, th + 1.6, u) * CFrame.Angles(0, rad(sd), 0), function()
					T(K, dr):panel("f", 0, 0, 3, 2.2, 2.5, 0.2)
				end)
			end
			hip(K, 0, th + 4.6, u, 5, 3, 5, { roof = roof, trim = wh, oe = 0.8, thick = 0.5 })
		end
		local u = (o.cup or { 0 })[1]
		tb(K, C.dark, 0, th + 7.6, u, 0.3, 3, 0.3)
		tb(K, C.dark, 0, th + 9.6, u, 0.3, 0.8, 3, { bottom = true })
	end, o.yaw)
end

local function bale(K, x, y, z, yaw)
	K:at(CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		T(K, "#e2bb58"):wheel(0, 2.4, 0, 2.4, 4, 9, { top = "#c99e3f" })
	end)
end

local function squareBales(K, x, z, n, yaw)
	K:at(CFrame.new(x, 0.4, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		for r = 0, n - 1 do
			for i = 0, n - 1 - r do
				tb(K, if (i + r) % 2 == 0 then "#e2bb58" else "#d1a848", (i - (n - 1 - r) / 2) * 4.3, r * 2.3, 0, 4.1, 2.2, 3)
			end
		end
	end)
end

local function silo(K, x, z, r, h, c, dome)
	T(K, C.conc):cyl(x, 0.3, z, r + 1, 1.4, 12)
	T(K, c):cyl(x, 1.7, z, r, h, 12, { noTop = true })
	for i = 1, 3 do
		T(K, shade(c, -0.16)):cyl(x, 1.7 + h * i / 4, z, r + 0.35, 0.9, 12, { bottom = true })
	end
	T(K, dome or "#c9484a")
	lathe(K, x, z, { { 1.7 + h, r + 0.7 }, { 1.7 + h + r * 0.55, r * 0.72 }, { 1.7 + h + r * 0.85, 0 } }, 12, { turn = 15, bottom = true })
	tb(K, C.metal, x, 1.4 + h + r * 0.8, z, 1.6, 1.4, 1.6)
	-- ladder on the front
	for s = -1, 1, 2 do
		tb(K, C.char, x + s * 0.9, 2, z - r - 0.5, 0.3, h, 0.3)
	end
	for i = 1, math.floor(h / 4) do
		tb(K, C.char, x, 1.4 + i * 4, z - r - 0.5, 1.8, 0.3, 0.3, { bottom = true })
	end
end

local function wheelSide(K, x, y, z, r, w, hub) -- a road wheel with its axle along X
	T(K, C.rubber):wheel(x, y, z, r, w, if r > 2.4 then 10 else 8)
	T(K, hub):wheel(x, y, z, r * 0.55, w + 0.3, 6)
end

local function tractor(K, x, z, yaw, c)
	K:at(CFrame.new(x, 0.4, z) * CFrame.Angles(0, rad(yaw), 0), function()
		for s = -1, 1, 2 do
			wheelSide(K, s * 3.6, 3, 3, 3, 1.8, C.yellow)
			wheelSide(K, s * 2.9, 1.9, -5, 1.9, 1.3, C.yellow)
			T(K, c)
			extr(K, { { 0.2, 5 }, { 1.6, 6.6 }, { 4.6, 6.6 }, { 6, 5 }, { 6, 4.4 }, { 0.2, 4.4 } }, s * 3.6 - 1.1, s * 3.6 + 1.1)
		end
		tb(K, C.char, 0, 2.2, -1, 2.6, 2, 11, { bottom = true })
		T(K, c)
		extr(K, { { -7.4, 3.4 }, { 0, 3.4 }, { 0, 7 }, { -6.6, 6.4 }, { -7.4, 5.6 } }, -1.7, 1.7)
		tb(K, C.char, 0, 3.8, -7.5, 2.6, 1.9, 0.4, { bottom = true })
		tb(K, c, 0, 4, 3, 5, 2.4, 6, { bottom = true })
		tb(K, "#24344d", 0, 6.4, 3, 4.6, 3.8, 5.4, { taper = 0.9 })
		for _, p in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			tb(K, c, p[1] * 2.3, 6.4, 3 + p[2] * 2.7, 0.5, 3.9, 0.5)
		end
		tb(K, c, 0, 10.2, 3, 5.8, 0.7, 6.8, { bottom = true })
		tb(K, C.char, 1, 6.6, -3.6, 0.5, 4, 0.5)
		tb(K, C.yellow, 0, 10.9, 4.6, 0.9, 0.8, 0.9)
	end)
end

-- Low-poly animals. kind: "cow", "horse", "sheep", "pig"
local function animal(K, x, z, yaw, kind, c)
	K:at(CFrame.new(x, 0.4, z) * CFrame.Angles(0, rad(yaw), 0), function()
		if kind == "sheep" then
			T(K, "#f1ece0"):blob(0, 2.5, 0, 1.7, 1.5, 2.3, 3, 0.08)
			tb(K, C.dark, 0, 2.6, -2.6, 1.1, 1.3, 1.5, { bottom = true, taper = 0.8 })
			for _, p in { { -0.8, -1.2 }, { 0.8, -1.2 }, { 0.8, 1.2 }, { -0.8, 1.2 } } do
				tb(K, C.dark, p[1], 0, p[2], 0.5, 1.6, 0.5, { skip = "t" })
			end
			return
		end
		if kind == "pig" then
			tb(K, "#eda9a4", 0, 1, 0, 2.2, 2.2, 4, { bottom = true, taper = 0.85 })
			tb(K, "#eda9a4", 0, 1.4, -2.5, 1.7, 1.6, 1.4, { bottom = true })
			tb(K, "#d98a87", 0, 1.6, -3.4, 0.9, 0.8, 0.5, { bottom = true })
			for _, p in { { -0.7, -1.4 }, { 0.7, -1.4 }, { 0.7, 1.4 }, { -0.7, 1.4 } } do
				tb(K, "#d98a87", p[1], 0, p[2], 0.6, 1.2, 0.6, { skip = "t" })
			end
			return
		end
		local horse = kind == "horse"
		c = c or (if horse then "#8a5a38" else "#f2ede2")
		local leg, dk = if horse then 3.4 else 2.4, if horse then "#3a2a22" else "#3b3634"
		tb(K, c, 0, leg, 0, if horse then 2 else 2.8, if horse then 2.4 else 3, 6, { bottom = true, taper = { 0.8, 0.94 } })
		for _, p in { { -0.8, -2.4 }, { 0.8, -2.4 }, { 0.8, 2.4 }, { -0.8, 2.4 } } do
			tb(K, if horse then shade(c, -0.15) else c, p[1], 0, p[2], 0.7, leg + 0.2, 0.7, { skip = "t" })
		end
		if horse then
			beam(K, V(0, leg + 1.6, -2.4), V(0, leg + 4.6, -4.4), 1, 1.6, c)
			beam(K, V(0, leg + 4.4, -4), V(0, leg + 3.4, -6.6), 0.9, 1.3, c)
			beam(K, V(0, leg + 2.8, -2.2), V(0, leg + 5.6, -4), 0.4, 0.8, dk)
			beam(K, V(0, leg + 2, 3), V(0, leg - 1.2, 3.9), 0.5, 0.7, dk)
		else
			tb(K, dk, 0.4, leg + 0.7, 1, 2.75, 2.35, 2, { taper = { 0.84, 0.9 } })
			tb(K, dk, -0.3, leg + 1.1, -1.8, 2.75, 1.95, 1.2, { taper = { 0.86, 0.9 } })
			tb(K, c, 0, leg + 1.2, -3.9, 1.6, 1.9, 2.2, { bottom = true, taper = 0.85 })
			tb(K, "#e3a9a0", 0, leg + 1.1, -5.1, 1.4, 1.1, 0.7, { bottom = true })
			tb(K, dk, 0, leg + 2.6, -3.4, 3, 0.4, 0.6, { bottom = true })
			tb(K, "#e3a9a0", 0, leg - 0.6, 1.6, 1.2, 0.7, 1.4, { bottom = true })
			beam(K, V(0, leg + 2.6, 3.1), V(0, leg - 0.4, 3.4), 0.3, 0.3, dk)
		end
	end)
end

local function trough(K, x, z, w, yaw)
	K:at(CFrame.new(x, 0.4, z) * CFrame.Angles(0, rad(yaw or 0), 0), function()
		T(K, C.wood)
		tray(K, 0, 0, 0, w, 3, 2, 0.4, C.water, 1.5)
	end)
end

def("FM_Barn", function(K)
	K:size(80, 110, 51)
	K.tints = { "#b23a31", "#a5483a", "#5d7f6a", "#e8e2d4", "#8c5a3c", "#4f6f8c" }
	local dirt = "#b39768"
	ground(K, 80, 110, "#86a957", { { -14, -55, 14, 55, dirt }, { -38, -38, 38, -26, dirt }, { 26, -38, 38, 48, dirt } })
	barn(K, -3, 8, 48, 74, 19, 40, { n = 5, cup = { -22, 14 } })
	-- lean-to for machines on the right
	mass(K, 28, 10, 14, 60, function()
		posts(K, { { 6, -28 }, { 6, -10 }, { 6, 8 }, { 6, 28 } }, 0.4, 11, 1.2, C.woodD)
		K:at(CFrame.new(-6.6, 16, 0) * CFrame.Angles(0, 0, rad(-18)), function()
			tb(K, C.white, 7.6, 0, 0, 16.4, 0.9, 62, { bottom = true, top = "#5a6068" })
		end)
	end)
	squareBales(K, 28, 34, 3, 90)
	squareBales(K, 28, 25, 2, 90)
	tractor(K, 28, 4, 0, "#3f8f4a")
	bale(K, -20, 0.4, -40, 20)
	bale(K, -27, 0.4, -36, 70)
	bale(K, -23.6, 4.6, -38, 40)
	trough(K, 26, -36, 9, 0)
	fence(K, -39.4, -54.4, -15, -54.4, 5, C.white, "rail", 12)
	fence(K, 15, -54.4, 39.4, -54.4, 5, C.white, "rail", 12)
	fence(K, -39.4, -54.4, -39.4, 54.4, 5, C.white, "rail", 14)
	fence(K, 39.4, -54.4, 39.4, 54.4, 5, C.white, "rail", 14)
	fence(K, -39.4, 54.4, 39.4, 54.4, 5, C.white, "rail", 14)
	T(K, C.red):cyl(20, 0.4, -29, 1.4, 3.6, 8)
	T(K, C.blue):cyl(23, 0.4, -29.6, 1.4, 3.6, 8)
	oak(K, -34, 46, 26, 8, 601)
end)

def("FM_Silos", function(K)
	K:size(50, 30, 60)
	ground(K, 50, 30, "#b9b3a4", { { -25, -15, 25, -11, "#a39c8c" } }, { side = "#8f8a7d" })
	silo(K, -14, 2, 8, 40, "#dfe2e2", "#b23a31")
	silo(K, 5, 2, 8, 34, "#dfe2e2", "#b23a31")
	silo(K, 19, 5, 4.6, 22, "#a9b4ba", C.steel)
	-- elevator leg with chutes and a catwalk
	tb(K, C.metal, -4.6, 0.3, 11.6, 2.6, 56, 2.6)
	tb(K, C.red, -4.6, 53, 11.6, 4.4, 4.6, 4.4, { bottom = true })
	K:at(CFrame.new(-4.6, 57.6, 11.6), function()
		hip(K, 0, 0, 0, 4.4, 1.6, 4.4, { roof = C.char, trim = C.char, oe = 0.4, thick = 0.4 })
	end)
	beam(K, V(-5.4, 54, 11), V(-13, 48.4, 3), 1.4, 1.4, C.metal)
	beam(K, V(-3.8, 54, 11), V(4.6, 42.4, 3), 1.4, 1.4, C.metal)
	beam(K, V(-3.6, 40, 11.8), V(17.6, 27.6, 6), 1.2, 1.2, C.metal)
	for i = 0, 4 do
		tb(K, C.char, -4.6, 8 + i * 10, 11.6, 3.6, 0.6, 3.6, { bottom = true })
	end
	tb(K, C.char, -4.6, 42.4, 2, 5, 0.7, 5, { bottom = true })
	-- control hut and hopper
	mass(K, 19, -8, 9, 8, function()
		tb(K, C.cream, 0, 0.3, 0, 9, 9, 8, { skip = "t" })
		K:at(CFrame.new(0, 9.2, 0) * CFrame.Angles(rad(-7), 0, 0), function()
			tb(K, C.red, 0, 0, 0, 10.6, 0.8, 10.4, { bottom = true })
		end)
		door(K, "f", -1.8, 0.6, 3.6, 7, C.red, {})
		win(K, "l", 0, 4, 3.6, 3)
		win(K, "r", 0, 4, 3.6, 3)
	end)
	T(K, "#a39c8c")
	tray(K, 0, 0.35, -9, 12, 8, 1.6, 0.8, "#e2bb58", 1.2)
	T(K, "#e2bb58")
	lathe(K, 0, -9, { { 1.5, 3.4 }, { 4.2, 0 } }, 8, { jit = 0.12 })
	tb(K, C.char, -20, 0.3, -9.4, 3, 4.6, 3)
	T(K, C.steel):cyl(-12, 0.3, -9.4, 1.6, 4, 8)
end)

def("FM_Greenhouses", function(K)
	K:size(140, 120, 18)
	local gravel, film, rib = "#c9bea6", "#cfe9e4", "#f3f5f3"
	ground(K, 140, 120, "#8aab58", { { -66, -60, 66, 56, gravel }, { -64, -40, -28, 52, C.soil }, { -18, -40, 18, 52, C.soil }, { 28, -40, 64, 52, C.soil } })
	local prof = {}
	for i = 0, 6 do
		local a = i / 6 * pi
		prof[i + 1] = { cos(a) * 17, 3 + sin(a) * 13.4 }
	end
	local function arch(x, z, c, t)
		T(K, c)
		for i = 1, 6 do
			beam(K, V(x + prof[i][1], prof[i][2], z), V(x + prof[i + 1][1], prof[i + 1][2], z), t, t)
		end
		for s = -1, 1, 2 do
			tb(K, c, x + s * 17, 0.3, z, t, 3, t)
		end
	end
	for g = -1, 0 do
		local x = g * 46
		T(K, film)
		for i = 1, 6 do
			local p, q = prof[i], prof[i + 1]
			K:quad(V(x + p[1], p[2], -40), V(x + q[1], q[2], -40), V(x + q[1], q[2], 50), V(x + p[1], p[2], 50), if i % 2 == 0 then film else "#bfe0db")
		end
		for s = -1, 1, 2 do
			tb(K, C.conc, x + s * 17, 0.3, 5, 1.4, 2.9, 90)
		end
		for _, e in { -1, 1 } do
			local pts = {}
			for i, p in prof do
				pts[i] = V(x + p[1], p[2], if e < 0 then -39.8 else 49.8)
			end
			if e < 0 then
				local r = {}
				for i = #pts, 1, -1 do
					table.insert(r, pts[i])
				end
				pts = r
			end
			T(K, "#dff1ee"):poly(pts)
		end
		mass(K, x, 5, 34, 90, function()
			tb(K, C.conc, 0, 0.3, 0, 34, 2.8, 89.4, { skip = "t" })
			for _, sd in { "f", "k" } do
				garage(K, sd, 0, 0.6, 11, 9.4, "#7fae8f", { fc = rib, glass = false })
				wall(K, sd, 0, 12, function()
					tb(K, C.metal, 0, 0, -0.4, 3.6, 2.8, 0.8, { skip = "k", bottom = true })
					T(K, C.dark):panel("f", 0, 0.4, 2.8, 2, 0.8, 0.2)
				end)
				for s = -1, 1, 2 do
					wall(K, sd, s * 10.6, 3.6, function()
						Lit(K, "#d7f5b8"):panel("f", 0, 0, 5, 5.4, 0, 0.35)
						T(K, rib):panel("f", 0, 0, 0.5, 5.4, 0, 0.6)
					end)
				end
			end
		end)
		for i = 0, 6 do
			arch(x, -40 + i * 15, rib, 0.9)
		end
	end
	-- third tunnel: bare hoops over open beds
	for i = 0, 6 do
		arch(46, -40 + i * 15, rib, 0.8)
	end
	tb(K, rib, 46, 16, 5, 0.7, 0.7, 90, { bottom = true })
	local cols = { "#5fae4e", "#d8553c", "#8cc456", "#f2b632" }
	for r = 0, 3 do
		local x = 46 + (r - 1.5) * 8
		tb(K, C.woodL, x, 0.3, 5, 4.6, 1.4, 86, { top = "#59402c" })
		for i = 0, 13 do
			G(K, if (i + r) % 3 == 0 then cols[r + 1] else "#5fae4e")
			lathe(K, x, -34 + i * 6, { { 1.6, 1.9 }, { 4.2, 0 } }, 5, { turn = i * 40 })
		end
	end
	-- tank, crates, truck pad
	T(K, "#4b8f6a"):cyl(-60, 0.3, -50, 5, 11, 12)
	T(K, "#3f7a5a")
	lathe(K, -60, -50, { { 11.3, 5.4 }, { 13.6, 0 } }, 12, { turn = 15, bottom = true })
	for i = 0, 3 do
		tb(K, C.woodL, -44 + i * 5, 0.3, -52, 4, 2.6, 4, { top = cols[i + 1] })
	end
	tb(K, C.woodL, -41.6, 2.9, -52, 4, 2.6, 4, { top = cols[1] })
	shed(K, 54, -51, 16, 11, 8, "#7fae8f", C.char, 0)
	fence(K, -69.4, -59.4, -69.4, 59.4, 5, C.woodL, "rail", 17)
	fence(K, 69.4, -59.4, 69.4, 59.4, 5, C.woodL, "rail", 17)
	fence(K, -69.4, 59.4, 69.4, 59.4, 5, C.woodL, "rail", 17)
end)

def("FM_Windmill", function(K) -- farm wind pump
	K:size(40, 40, 62)
	ground(K, 40, 40, "#86a957", { { -14, -20, 14, 14, "#b39768" } })
	local function leg(sx, sz, y)
		local k = 9 - (y / 46) * 7.4
		return V(sx * k, y, sz * k)
	end
	local cs = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
	for i, c in cs do
		beam(K, leg(c[1], c[2], 0.3), leg(c[1], c[2], 46), 1, 1, "#8a8f94")
		tb(K, C.conc, c[1] * 9, 0.3, c[2] * 9, 2.6, 1.4, 2.6)
		local d = cs[i % 4 + 1]
		for _, lv in { { 1, 14 }, { 14, 26 }, { 26, 37 } } do
			beam(K, leg(c[1], c[2], lv[2]), leg(d[1], d[2], lv[2]), 0.6, 0.6, "#8a8f94")
			beam(K, leg(c[1], c[2], lv[1]), leg(d[1], d[2], lv[2]), 0.45, 0.45, "#9aa0a5")
		end
	end
	tb(K, C.woodL, 0, 44.4, 0, 7, 0.8, 7, { bottom = true })
	tb(K, C.metal, 0, 45.2, 0, 2, 4.4, 2)
	T(K, C.red):at(CFrame.new(0, 50, 0) * CFrame.Angles(0, pi / 2, 0), function()
		K:wheel(0, 0, 0, 1.5, 6, 8)
	end)
	for i = 1, 14 do -- wheel
		K:at(CFrame.new(0, 50, -4) * CFrame.Angles(0, 0, i / 14 * 2 * pi), function()
			T(K, if i % 2 == 0 then "#e9ecec" else C.red)
			K:at(CFrame.new(0, 2.6, 0) * CFrame.Angles(0, rad(28), 0), function()
				K:box(0, 0, 0, 1.5, 8, 0.3, { taper = { 1.9, 1 }, bottom = true })
			end)
		end)
	end
	beam(K, V(0, 50, 3), V(0, 50.4, 12), 0.6, 0.6, C.metal)
	T(K, C.red)
	extr(K, { { 9, 48.6 }, { 17, 46.4 }, { 17, 54.4 }, { 9, 52.2 } }, -0.25, 0.25)
	tb(K, C.metal, 0, 0.3, 0, 0.6, 45, 0.6)
	-- tank and trough
	T(K, C.wood):cyl(-12, 0.3, 12, 5.4, 7, 10, { top = C.water })
	for _, y in { 2, 5.4 } do
		T(K, C.char):cyl(-12, y, 12, 5.7, 0.6, 10, { bottom = true })
	end
	beam(K, V(0, 3, 0), V(-8, 7.6, 8), 0.5, 0.5, C.metal)
	trough(K, 12, 13, 9, 0)
	for i = 1, 6 do
		grass(K, cos(i * 1.1) * 16, sin(i * 1.1) * 16.6, 3, nil, i)
	end
	T(K, C.stone):blob(15, 1, -8, 2.2, 1.5, 1.8, 5, 0.15)
end)

def("FM_Stable", function(K)
	K:size(120, 80, 32)
	K.tints = { "#d8c7a4", "#a5483a", "#e8e2d4", "#7f9a86", "#8d6a4c" }
	local roof, grn, dirt = "#59513f", "#3f6b4f", "#bda578"
	ground(K, 120, 80, "#7fae55", { { -60, -8, 60, 4, dirt }, { -8, -40, 8, 40, dirt } })
	mass(K, 0, 20, 108, 28, function()
		body(K, 0, 13)
		plinth(K, 2.4, C.stoneD, 0.5)
		corners(K, 2.6, 10.4, C.white)
		gable(K, 0, 13, 0, 108, 8.6, 28, { roof = roof, oe = 3, og = 2, cap = "#453f31" })
		for i = 1, 4 do
			for s = -1, 1, 2 do -- stall doors, upper half open
				local u = s * (4 + i * 11)
				wall(K, "f", u, 0.6, function()
					T(K, C.white)
					ring(K, 5.4, 9, 0.8, 0.8, 0.2)
					T(K, "#2b2520"):panel("f", 0, 4.6, 5.4, 4.4, 0, 0.2)
					tb(K, grn, 0, 0, -0.3, 5.4, 4.6, 0.6, { skip = "k" })
					beam(K, V(-2.5, 0.4, -0.7), V(2.5, 4.2, -0.7), 0.3, 0.7, C.white)
					beam(K, V(2.5, 0.4, -0.75), V(-2.5, 4.2, -0.75), 0.3, 0.7, C.white)
					tb(K, grn, 4.9, 4.8, -0.35, 2.6, 4.2, 0.5, { skip = "k", bottom = true })
				end)
				if (i + s) % 3 == 0 then -- a horse looking out
					local hc = if i % 2 == 0 then "#8a5a38" else "#cfc4b4"
					beam(K, V(u, 5.4, -13), V(u, 8.4, -15.4), 1, 1.6, hc)
					beam(K, V(u, 8.3, -15), V(u, 7.1, -17.6), 0.9, 1.3, hc)
				end
				win(K, "k", u, 5.4, 4, 3.6, { m = "v" })
			end
		end
		wins(K, "l", { -7, 7 }, 5, 4.4, 4.4)
		wins(K, "r", { -7, 7 }, 5, 4.4, 4.4)
	end)
	mass(K, 0, 17, 18, 36, function() -- gate house
		body(K, 0, 17)
		plinth(K, 2.4, C.stoneD, 0.5)
		corners(K, 2.6, 14.4, C.white)
		gable(K, 0, 17, 0, 36, 8, 18, { yaw = 90, roof = roof, oe = 2, og = 2 })
		for _, sd in { "f", "k" } do
			archwin(K, sd, 0, 0.4, 11, 13, { fill = grn, sill = false, t = 1.1, out = 0.8 })
		end
		K:at(CFrame.new(0, 19.4, -18.2) * CFrame.Angles(-pi / 2, 0, 0), function()
			T(K, C.dark):cyl(0, 0, 0, 2, 0.5, 10, { top = C.white })
		end)
	end)
	mass(K, 0, 20, 6, 6, function()
		T(K, C.white):box(0, 23.6, 0, 6, 4.6, 6, { skip = "t" })
		for _, sd in { "f", "k", "l", "r" } do
			wall(K, sd, 0, 25, function()
				T(K, grn):panel("f", 0, 0, 3.4, 2.4, 0, 0.2)
			end)
		end
		hip(K, 0, 28.2, 0, 6, 3.4, 6, { roof = roof, oe = 1, thick = 0.5 })
	end)
	-- paddocks either side of the drive
	for s = -1, 1, 2 do
		fence(K, s * 59.4, -39.4, s * 9, -39.4, 5.4, C.white, "rail", 12.6)
		fence(K, s * 59.4, -9, s * 9, -9, 5.4, C.white, "rail", 12.6)
		fence(K, s * 59.4, -39.4, s * 59.4, -9, 5.4, C.white, "rail", 15)
		fence(K, s * 9, -39.4, s * 9, -9, 5.4, C.white, "rail", 15)
		bush(K, s * 11.4, -4, 2.2, 3 + s, C.hedgeT)
	end
	animal(K, 30, -24, 60, "horse")
	animal(K, 44, -30, -30, "horse", "#3f3530")
	animal(K, -24, -28, 120, "horse", "#d9cdbb")
	trough(K, 50, -13, 9, 0)
	bale(K, 18, 0.4, -14, 0)
	for i = 0, 1 do -- jumps
		local x = -34 - i * 13
		for s = -1, 1, 2 do
			tb(K, C.white, x, 0.3, -24 + s * 5, 1.2, 5, 1.2)
		end
		tb(K, C.red, x, 1.8, -24, 0.6, 0.6, 10, { bottom = true })
		tb(K, C.white, x, 3.4, -24, 0.6, 0.6, 10, { bottom = true })
	end
	squareBales(K, 50, 0, 3, 0)
end)

def("FM_Yard", function(K) -- the whole farmyard; the house walls take the tint
	K:size(240, 240, 53)
	K.tints = { "#f0ead9", "#dfe3df", "#e6cf9a", "#b9cbd3", "#d9b79a" }
	local gr, dirt, roof = "#7dab55", "#b79c6c", "#4d5561"
	ground(K, 240, 240, gr, {
		{ -8, -120, 8, -40, dirt }, { -50, -44, 44, 56, dirt }, { -88, -56, -36, -28, dirt }, { 28, 20, 108, 56, dirt }, { 8, -70, 40, -62, dirt },
		{ -30, 56, 0, 120, dirt }, { 44, 74, 112, 112, C.soil }, { -112, 74, -40, 112, "#a3875c" },
	})
	-- farmhouse
	mass(K, 66, -56, 44, 30, function()
		body(K, 0, 24)
		plinth(K, 2, C.stone, 0.4)
		corners(K, 2.2, 21.8, C.white)
		band(K, 12.6, 0.9, C.white, 0.4)
		gable(K, 0, 24, 0, 44, 11, 30, { roof = roof, oe = 2, og = 2 })
		gable(K, 0, 24, -8, 20, 8, 14, { yaw = 90, roof = roof, oe = 1.4, og = 1.4 })
		P(K):box(0, 0, -16, 14, 24, 4, { skip = "tk" })
		wins(K, "f", { -15, 15 }, 16, 5, 6, { shut = "#3f6b4f" })
		wins(K, "f", { -15, 15 }, 4.4, 6, 6.4, { shut = "#3f6b4f" })
		wins(K, "l", { -7, 7 }, 16, 4.6, 6)
		wins(K, "l", { -7, 7 }, 4.4, 5, 6.4)
		wins(K, "r", { -7, 7 }, 16, 4.6, 6, { sill = false })
		wins(K, "k", { -14, 0, 14 }, 16, 5, 6, { sill = false })
		wins(K, "k", { -14, 14 }, 4.4, 6, 6, { sill = false })
		door(K, "k", 0, 2, 5, 8.4, C.white, { glass = true, step = 1 })
		chimney(K, 23.6, 4, 0, 39, 3.4, 6, C.brick)
	end)
	mass(K, 66, -56, 14, 36, function()
		win(K, "f", 0, 16, 7, 6, { m = "vv" })
		win(K, "f", 0, 25.6, 3, 3.4, { m = "", sill = false })
		door(K, "f", 0, 2, 5, 8.6, "#b23a31", { glass = true, lamp = false })
	end)
	deck(K, 66, -79, 46, 10, 2, C.woodL)
	K:at(CFrame.new(66, 14, -74) * CFrame.Angles(rad(-9), 0, 0), function()
		tb(K, C.white, 0, 0, -5, 48, 0.9, 12, { bottom = true, top = roof })
	end)
	posts(K, { { 44.4, -83 }, { 58, -83 }, { 74, -83 }, { 87.6, -83 } }, 2, 12.4, 1.1, C.white)
	rail(K, 44.4, -83, 61, -83, 2, 3, C.white, nil, 3.4)
	rail(K, 71, -83, 87.6, -83, 2, 3, C.white, nil, 3.4)
	steps(K, 66, -84, 8, 0.3, 2, 1, 1.8, C.wood)
	bed(K, 48, -88, 14, 4, { C.yellow, "#d9546a", "#f2f0f0" }, 6, 3)
	bed(K, 84, -88, 14, 4, { "#9c6bd0", C.yellow }, 6, 4)
	-- barn and silos
	barn(K, -62, 10, 48, 74, 18, 38, { red = "#b23a31", n = 3, cup = { 0 } })
	silo(K, -100, -14, 8, 38, "#dfe2e2", "#b23a31")
	silo(K, -100, 8, 8, 32, "#dfe2e2", "#b23a31")
	beam(K, V(-100, 46, -14), V(-100, 40, 8), 1.4, 1.4, C.metal)
	-- open machine shed
	mass(K, 72, 54, 64, 26, function()
		tb(K, "#8b7355", 0, 0.3, 12.4, 64, 14, 1.2, { skip = "t" })
		tb(K, "#8b7355", -31.4, 0.3, 0, 1.2, 14, 26, { skip = "t" })
		tb(K, "#8b7355", 31.4, 0.3, 0, 1.2, 14, 26, { skip = "t" })
		posts(K, { { -31, -12.4 }, { -10.4, -12.4 }, { 10.4, -12.4 }, { 31, -12.4 } }, 0.4, 16, 1.4, C.woodD)
		K:at(CFrame.new(0, 16.4, -12) * CFrame.Angles(rad(5.4), 0, 0), function()
			tb(K, C.white, 0, 0, 12, 68, 1.1, 32, { bottom = true, top = "#8a4a3c" })
		end)
	end)
	tractor(K, 50, 48, 0, "#3f8f4a")
	-- red harvester in the next bay
	K:at(CFrame.new(72, 0.4, 50), function()
		for s = -1, 1, 2 do
			wheelSide(K, s * 4.4, 3, -3, 3, 2, C.yellow)
			wheelSide(K, s * 3.6, 1.8, 7, 1.8, 1.4, C.yellow)
		end
		tb(K, C.red, 0, 3, 1.6, 7, 5.6, 15, { bottom = true })
		tb(K, C.red, 0, 8.6, 4, 7.6, 2.4, 9, { bottom = true, taper = 1.1, top = "#e2bb58" })
		tb(K, "#24344d", 0, 6.4, -6.6, 5.2, 4.8, 4.4, { bottom = true })
		tb(K, C.red, 0, 11.2, -6.6, 6, 0.7, 5.4, { bottom = true })
		tb(K, C.char, 0, 1, -9.6, 3, 3, 4, { bottom = true })
		tb(K, C.red, 0, 0.6, -13, 17, 3.4, 1.4, { bottom = true })
		T(K, C.yellow):wheel(0, 2, -15, 1.8, 16.4, 6)
	end)
	squareBales(K, 94, 50, 3, 0)
	-- second tractor with trailer in the yard
	tractor(K, 14, -8, 24, C.red)
	K:at(CFrame.new(10, 0.4, 0.4) * CFrame.Angles(0, rad(24), 0), function()
		K:at(CFrame.new(-1.8, 0, 9), function()
			for s = -1, 1, 2 do
				wheelSide(K, s * 3.6, 1.6, 2, 1.6, 1.2, C.yellow)
			end
			T(K, C.blue)
			tray(K, 0, 2.4, 0, 7, 13, 3, 0.5, "#e2bb58", 2.4)
			K:quad(V(-3.5, 2.4, -6.5), V(3.5, 2.4, -6.5), V(3.5, 2.4, 6.5), V(-3.5, 2.4, 6.5))
			beam(K, V(0, 2.4, -6.4), V(0.4, 2, -9.6), 0.5, 0.5, C.metal)
		end)
	end)
	-- water tower
	K:at(CFrame.new(20, 0, 84), function()
		for i, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			beam(K, V(c[1] * 8, 0.3, c[2] * 8), V(c[1] * 5, 32, c[2] * 5), 1.2, 1.2, C.metal)
			local d = ({ { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } })[i]
			beam(K, V(c[1] * 6.6, 15, c[2] * 6.6), V(d[1] * 6.6, 15, d[2] * 6.6), 0.7, 0.7, C.metal)
		end
		T(K, C.woodD):cyl(0, 32, 0, 8.6, 1, 10, { bottom = true })
		T(K, C.woodL):cyl(0, 33, 0, 7.6, 13, 10, { noTop = true })
		for _, y in { 35.6, 41.6 } do
			T(K, C.char):cyl(0, y, 0, 7.9, 0.8, 10, { bottom = true })
		end
		T(K, "#8a4a3c")
		lathe(K, 0, 0, { { 46, 8.8 }, { 53, 0 } }, 10, { turn = 18, bottom = true })
	end)
	-- pig pen, hens, animals
	fence(K, -112, 74, -40, 74, 4.4, C.wood, "rail", 14)
	fence(K, -112, 112, -40, 112, 4.4, C.wood, "rail", 14)
	fence(K, -112, 74, -112, 112, 4.4, C.wood, "rail", 13)
	fence(K, -40, 74, -40, 112, 4.4, C.wood, "rail", 13)
	shed(K, -98, 100, 16, 12, 7, C.wood, "#8a4a3c", 0)
	animal(K, -76, 86, 40, "pig")
	animal(K, -66, 98, 160, "pig")
	animal(K, -54, 84, 90, "cow")
	animal(K, -52, 102, -20, "cow", "#a56a42")
	trough(K, -70, 78, 11, 0)
	-- vegetable garden
	for r = 0, 3 do
		for i = 0, 9 do
			G(K, ({ "#5fae4e", "#8cc456", "#3f8f52", "#d8863c" })[r + 1])
			lathe(K, 50 + i * 6.2, 79 + r * 9.4, { { 0.4, 1.8 }, { 2.8, 0 } }, 5, { turn = i * 33 })
		end
	end
	fence(K, 42, 72, 114, 72, 4, C.white, "rail", 14)
	-- scarecrow
	tb(K, C.woodD, 80, 0.3, 93, 0.6, 9, 0.6)
	tb(K, C.red, 80, 4.6, 93, 2.6, 3.4, 1.4, { bottom = true })
	tb(K, C.red, 80, 6.6, 93, 8, 1, 1, { bottom = true })
	T(K, "#e6cf9a"):blob(80, 9.4, 93, 1.2, 1.3, 1.2, 2, 0.05)
	T(K, C.woodL)
	lathe(K, 80, 93, { { 10, 2.2 }, { 10.3, 1 }, { 12, 0 } }, 7, { bottom = true })
	-- hay, fuel tank, drums
	for i, p in { { -24, 44, 0.4 }, { -18, 44, 0.4 }, { -21, 44, 4.6 }, { -30, 46, 0.4 } } do
		bale(K, p[1], p[3], p[2], i * 6 + 80)
	end
	K:at(CFrame.new(38, 0, -34), function()
		T(K, C.red):wheel(0, 5.4, 0, 2.4, 9, 8)
		for s = -1, 1, 2 do
			tb(K, C.char, s * 3, 0.3, 0, 0.7, 3.4, 3.6)
		end
	end)
	-- boundary and trees
	fence(K, -119.4, -119.4, -11, -119.4, 5, C.white, "rail", 30)
	fence(K, 11, -119.4, 119.4, -119.4, 5, C.white, "rail", 30)
	for s = -1, 1, 2 do
		fence(K, s * 119.4, -119.4, s * 119.4, 119.4, 5, C.white, "rail", 30)
		tb(K, C.woodD, s * 9.4, 0.3, -119, 1.8, 17, 1.8)
	end
	fence(K, -119.4, 119.4, -32, 119.4, 5, C.white, "rail", 30)
	fence(K, 2, 119.4, 119.4, 119.4, 5, C.white, "rail", 30)
	tb(K, C.woodD, 0, 15.6, -119, 22, 2, 1.4, { bottom = true })
	K:sign("SUNFOLD FARM", 0, 13.2, -119, 15, 3.6, "f", { ink = "#f6ead0", board = "#6d4a30" })
	for _, u in { -6.4, 6.4 } do
		tb(K, C.dark, u, 14.9, -119, 0.3, 0.9, 0.3)
	end
	oak(K, 100, -96, 34, 14, 701)
	oak(K, 30, -98, 28, 11, 702, { n = 2 })
	oak(K, 104, -34, 30, 11, 703, { n = 2 })
	oak(K, -34, -94, 32, 12, 704)
	oak(K, -96, -90, 36, 14, 705)
	oak(K, -70, -76, 26, 9, 706, { n = 2 })
	mailbox(K, 13, -115, C.red)
end)

-- Fields ---------------------------------------------------------------------------------------------------------------
-- 200 x 200 tiles; rows run along Z. The slab is alone in trim (box collision); K.tl holds posts and trunks.

local function soil(K, base, stripe, rows, w, o)
	o = o or {}
	local r, step = {}, 200 / rows
	for i = 1, rows do
		local x = -100 + step * (i - 0.5)
		table.insert(r, { x - w / 2, -100, x + w / 2, 100, stripe })
	end
	K.collide = { trim = "box", leaf = "none", wood = "precise", paint = "none" }
	ground(K, 200, 200, base, r, { side = o.side or "#6a4d35" })
	K.tl = "wood"
end

def("FM_Corn", function(K)
	K:size(200, 200, 14)
	soil(K, "#8a6444", "#75523a", 16, 6)
	local rng = Random.new(7)
	for i = 1, 16 do
		local x = -100 + 12.5 * (i - 0.5)
		-- one folded strip per row: broad pointed plants and low narrow gaps in turn
		local prev
		local green = { "#6da843", "#5c9a3a", "#83b54c", "#4f8c38" }
		K:layer("leaf")
		for j = 0, 32 do
			local e = j == 0 or j == 32
			local peak = j % 2 == 1
			local z = -100 + 6.25 * j + (if e then 0 else rng:NextNumber(-0.7, 0.7))
			local h = if peak then rng:NextNumber(9.6, 12) else (if e then 5.4 else rng:NextNumber(4.4, 6.4))
			local w = if peak then rng:NextNumber(2.7, 3.4) else 1.5
			local cur = { V(x - w, 0.3, z), V(x + (if e then 0 else rng:NextNumber(-0.4, 0.4)), h, z), V(x + w, 0.3, z) }
			if prev then
				local a = if peak then 0 else 1
				K:tri(prev[1], cur[1], cur[2], green[1 + a])
				K:tri(prev[1], cur[2], prev[2], green[3 + a])
				K:tri(prev[2], cur[2], cur[3], green[3 + a])
				K:tri(prev[2], cur[3], prev[3], green[1 + a])
			else
				K:tri(cur[3], cur[1], cur[2], green[2])
			end
			prev = cur
			if peak then
				K:color("#ecc04a")
				lathe(K, cur[2].X, z, { { h - 1.6, 0.9 }, { h + 1.9, 0 } }, 4, { turn = 45 })
				if j % 8 == (if i % 2 == 0 then 1 else 5) then -- a cob here and there
					local s = if j % 16 < 8 then -1 else 1
					lathe(K, x + s * 1.9, z, { { 3.6, 0.7 }, { 6.6, 0 } }, 4, { turn = 10 })
				end
			end
		end
		K:tri(prev[1], prev[3], prev[2], green[2])
	end
end)

def("FM_Wheat", function(K)
	K:size(200, 200, 8)
	soil(K, "#9a7648", "#866440", 8, 20)
	local gold = { "#e8c05a", "#dfb24a", "#efcb6c", "#d9a842" }
	local rng = Random.new(11)
	local nz = 20
	for i = 1, 8 do
		local x = -100 + 25 * (i - 0.5)
		local rows = {}
		for j = 0, nz do
			rows[j] = {}
			local edge = j == 0 or j == nz
			for k = 0, 3 do
				local side = k == 0 or k == 3
				local jx = if edge or side then 0 else rng:NextNumber(-1.4, 1.4)
				rows[j][k] = V(x - 10.4 + k * 6.93 + jx, if side then 3.7 else (if edge then 4.6 else rng:NextNumber(4.1, 5.8)), -100 + 200 * j / nz + (if edge then 0 else rng:NextNumber(-1.8, 1.8)))
			end
		end
		K:layer("leaf")
		for j = 0, nz - 1 do
			local p, q = rows[j], rows[j + 1]
			for k = 0, 2 do
				K:tri(p[k], q[k], q[k + 1], gold[rng:NextInteger(1, 4)])
				K:tri(p[k], q[k + 1], p[k + 1], gold[rng:NextInteger(1, 4)])
			end
			local function low(v, s)
				return V(v.X + s * 0.8, 0.3, v.Z)
			end
			K:quad(low(p[0], -1), low(q[0], -1), q[0], p[0], "#c9973c")
			K:quad(low(q[3], 1), low(p[3], 1), p[3], q[3], "#c9973c")
		end
		for _, e in { { rows[0], -1 }, { rows[nz], 1 } } do
			local r = e[1]
			for k = 0, 2 do
				local a, b = r[k], r[k + 1]
				local a0, b0 = V(a.X, 0.3, a.Z), V(b.X, 0.3, b.Z)
				if e[2] < 0 then
					K:quad(b0, a0, a, b, "#d3a245")
				else
					K:quad(a0, b0, b, a, "#d3a245")
				end
			end
		end
		-- a few taller ears catch the light
		for j = 1, 16 do
			G(K, if j % 2 == 0 then "#f4d77f" else "#cf9c38")
			lathe(K, x + rng:NextNumber(-8.4, 8.4), -100 + 12.5 * (j - 0.5) + rng:NextNumber(-3, 3), { { 3.4, 1.5 }, { rng:NextNumber(6.4, 7.6), 0 } }, 4, { turn = j * 20 })
		end
	end
end)

def("FM_Cabbage", function(K)
	K:size(200, 200, 5)
	soil(K, "#7d5a3e", "#956d4a", 12, 9)
	local rng = Random.new(5)
	for i = 1, 12 do
		local x = -100 + 200 / 12 * (i - 0.5)
		local kind = (i - 1) // 3 % 2
		local cols = if kind == 0 then { "#4c8f44", "#7dbb58", "#b9dd80" } else { "#5f7f5c", "#85518f", "#b483bf" }
		for j = 1, 11 do
			local z = -100 + 200 / 11 * (j - 0.5) + rng:NextNumber(-0.8, 0.8)
			local s = rng:NextNumber(0.9, 1.12)
			K:layer("leaf")
			lathe(K, x, z, { { 0.35, 5.6 * s }, { 1.7 * s, 3.5 * s }, { 3.6 * s, 2.8 * s }, { 4.7 * s, 0 } }, 5, { turn = rng:NextNumber(0, 72), jit = 0.1, rng = rng, cols = cols, twist = true, facet = 0.05 })
		end
	end
end)

def("FM_Lavender", function(K)
	K:size(200, 200, 7)
	soil(K, "#b59a72", "#8f7452", 16, 7)
	local rng = Random.new(9)
	local pur = { "#8a63c4", "#7a54b4", "#9c78d2", "#a98adb" }
	for i = 1, 16 do
		local x = -100 + 12.5 * (i - 0.5)
		G(K, "#6f9a5c"):box(x, 0.3, 0, 6.4, 1.7, 199.8, { taper = { 0.8, 1 } })
		local n = 20
		local prev
		for j = 0, n do
			local z = -100 + 200 * j / n
			local e = j == 0 or j == n
			local h, w = if e then 3.6 else rng:NextNumber(3.7, 5), if e then 2.8 else rng:NextNumber(2.7, 3.5)
			local cur = { V(x - w, 1.7, z), V(x + (if e then 0 else rng:NextNumber(-0.5, 0.5)), h, z), V(x + w, 1.7, z) }
			if prev then
				K:layer("leaf")
				K:tri(prev[1], cur[1], cur[2], pur[rng:NextInteger(1, 4)])
				K:tri(prev[1], cur[2], prev[2], pur[rng:NextInteger(1, 4)])
				K:tri(prev[2], cur[2], cur[3], pur[rng:NextInteger(1, 4)])
				K:tri(prev[2], cur[3], prev[3], pur[rng:NextInteger(1, 4)])
			else
				K:layer("leaf"):tri(cur[3], cur[1], cur[2], pur[2])
			end
			prev = cur
		end
		K:layer("leaf"):tri(prev[1], prev[3], prev[2], pur[2])
		for j = 1, 22 do
			G(K, pur[j % 4 + 1])
			lathe(K, x + rng:NextNumber(-1.9, 1.9), -100 + 200 / 22 * (j - 0.5) + rng:NextNumber(-2, 2), { { 2.4, 1.2 }, { rng:NextNumber(5.4, 6.8), 0 } }, 4, { turn = j * 25 })
		end
	end
end)

def("FM_Vines", function(K)
	K:size(200, 200, 9)
	soil(K, "#83a85a", "#94704c", 10, 8, { side = "#6a4d35" })
	local rng = Random.new(13)
	for i = 1, 10 do
		local x = -100 + 20 * (i - 0.5)
		for j = 0, 4 do
			tb(K, C.woodL, x, 0.3, -93.75 + 46.875 * j, 1, 9, 1)
		end
		for j = 0, 4 do
			T(K, C.woodD):prism({ { x - 0.5, -80 + 40 * j }, { x + 0.5, -79.4 + 40 * j }, { x + 0.5, -80.6 + 40 * j } }, 0.3, 3.4, { noTop = true })
		end
		for j = 1, 16 do
			local z = -100 + 12.5 * (j - 0.5)
			G(K, ({ "#5a9a45", "#68a84e", "#4d8c40" })[rng:NextInteger(1, 3)])
			K:box(x + rng:NextNumber(-0.4, 0.4), 2.7 + rng:NextNumber(-0.3, 0.3), z, rng:NextNumber(3.6, 5), rng:NextNumber(3.6, 5.2), 12, { taper = { 0.6, 0.8 }, top = "#8cc05c", yaw = rng:NextNumber(-5, 5) })
			local s = if j % 2 == 0 then 1 else -1
			for k = -1, (if j % 4 < 2 then 1 else -1), 2 do
				G(K, if k < 0 then "#7a3f98" else "#9155ae")
				lathe(K, x + s * 2.1, z + k * 2.6, { { 0.9, 0 }, { 4.6, 1.5 } }, 4, { turn = j * 30 + k * 20 })
			end
		end
	end
end)

def("FM_Orchard", function(K)
	K:size(200, 200, 22)
	soil(K, "#7fb35a", "#94bd66", 5, 15)
	local rng = Random.new(17)
	for i = 1, 5 do
		for j = 1, 5 do
			local x, z = -100 + 40 * (i - 0.5), -100 + 40 * (j - 0.5)
			local h = rng:NextNumber(18, 22)
			T(K, C.soil):cyl(x, 0.2, z, 4.4, 0.5, 6)
			local seed = i * 10 + j
			oak(K, x, z, h, 9.4, seed, { n = 3, c = if (i + j) % 2 == 0 then "#4f9a48" else "#5fa84e" })
			local red = if i % 2 == 0 then "#f0a030" else "#d8382f"
			for k = 1, 5 do
				local a, e = k * 2.4 + seed, rng:NextNumber(-0.35, 0.5)
				local r = 7.4 * cos(e)
				G(K, red)
				local y = h * 0.62 + sin(e) * h * 0.24
				lathe(K, x + cos(a) * r, z + sin(a) * r, { { y - 1, 0 }, { y, 0.95 }, { y + 0.9, 0 } }, 4, { turn = k * 20 })
			end
		end
	end
	-- crates and a ladder between the trees
	for _, p in { { -58, 2 }, { 22, -62 }, { 62, 58 } } do
		for k = 0, 1 do
			tb(K, C.woodL, p[1], 0.3, p[2] + k * 4.4, 4, 2.4, 3.8, { top = if k == 0 then "#d8382f" else "#f0a030" })
		end
	end
end)

def("FM_Pumpkin", function(K)
	K:size(200, 200, 13)
	soil(K, "#80603f", "#94714c", 10, 11)
	local rng = Random.new(23)
	for i = 1, 10 do
		local x = -100 + 20 * (i - 0.5)
		for j = 1, 14 do
			local z = -100 + 200 / 14 * (j - 0.5)
			G(K, if j % 2 == 0 then "#4f8f42" else "#61a34c")
			lathe(K, x + rng:NextNumber(-2.5, 2.5), z, { { 0.35, 4.4 }, { 1.5, 0 } }, 6, { jit = 0.35, rng = rng, facet = 0.07 })
			if (i * 3 + j * 5) % 8 < 4 then
				local s = rng:NextNumber(0.75, 1.35)
				local px, pz = x + rng:NextNumber(-2.4, 2.4), z + rng:NextNumber(-3, 3)
				G(K, if rng:NextNumber() < 0.3 then "#f09a3c" else "#e67e28")
				lathe(K, px, pz, { { 0.35, 1.5 * s }, { 1.7 * s, 2.5 * s }, { 3.2 * s, 1.3 * s }, { 2.9 * s, 0 } }, 6, { turn = rng:NextNumber(0, 60), facet = 0.05 })
				G(K, "#5a7a34")
				lathe(K, px, pz, { { 2.7 * s, 0.55 * s }, { 4.4 * s, 0 } }, 4)
			end
		end
	end
	-- scarecrow in the middle
	tb(K, C.woodD, 0, 0.3, 0, 0.8, 9, 0.8)
	tb(K, C.blue, 0, 4.6, 0, 3, 3.8, 1.6, { bottom = true })
	tb(K, C.blue, 0, 7, 0, 10, 1.2, 1.2, { bottom = true })
	T(K, "#e6cf9a"):blob(0, 10, 0, 1.4, 1.4, 1.4, 2, 0.05)
	T(K, C.woodD)
	lathe(K, 0, 0, { { 10.8, 2.6 }, { 11.1, 1.2 }, { 13, 0 } }, 7, { bottom = true })
end)

def("FM_Pasture", function(K)
	K:size(200, 200, 32)
	ground(K, 200, 200, "#7cb457", {
		{ -60, -40, 10, 40, "#86bd5f" }, { 34, -84, 84, -30, "#74ab51" }, { 26, 40, 58, 70, "#b39768" }, { -90, 60, -50, 90, "#86bd5f" },
	})
	fence(K, -99.4, -99.4, 99.4, -99.4, 5, C.woodL, "rail", 14)
	fence(K, -99.4, 99.4, 99.4, 99.4, 5, C.woodL, "rail", 14)
	fence(K, -99.4, -99.4, -99.4, 99.4, 5, C.woodL, "rail", 14)
	fence(K, 99.4, -99.4, 99.4, 99.4, 5, C.woodL, "rail", 14)
	-- pond
	T(K, "#a99a78")
	lathe(K, -44, 46, { { 0.35, 22 }, { 0.9, 19 } }, 12, { jit = 0.06, rng = Random.new(4) })
	T(K, C.water):cyl(-44, 0.3, 46, 19.4, 0.55, 12)
	for i = 1, 5 do
		grass(K, -44 + cos(i * 1.2) * 21, 46 + sin(i * 1.2) * 21, 4, "#7fa648", i)
	end
	T(K, C.stone):blob(-22, 1, 34, 2.6, 1.8, 2.2, 5, 0.15)
	-- shelter
	mass(K, 62, 72, 40, 20, function()
		tb(K, C.wood, 0, 0.3, 9.4, 40, 11, 1, { skip = "t" })
		tb(K, C.wood, -19.5, 0.3, 0, 1, 11, 19, { skip = "t" })
		tb(K, C.wood, 19.5, 0.3, 0, 1, 11, 19, { skip = "t" })
		posts(K, { { -19, -9.4 }, { 0, -9.4 }, { 19, -9.4 } }, 0.4, 13.4, 1.2, C.woodD)
		K:at(CFrame.new(0, 13.6, -9) * CFrame.Angles(rad(8), 0, 0), function()
			tb(K, C.woodD, 0, 0, 9, 43, 0.9, 25, { bottom = true, top = "#8a4a3c" })
		end)
	end)
	squareBales(K, 70, 76, 3, 0)
	local cows = { { -20, -40, 30 }, { 4, -56, 120, "#a56a42" }, { -46, -14, -70 }, { 30, 10, 200 }, { 58, -14, 80, "#a56a42" }, { -66, -62, 10 }, { 42, 50, 150 } }
	for _, c in cows do
		animal(K, c[1], c[2], c[3], "cow", c[4])
	end
	for i, c in { { 60, -58 }, { 70, -50 }, { 52, -48 }, { 78, -64 }, { 64, -70 }, { 46, -66 } } do
		animal(K, c[1], c[2], i * 67, "sheep")
	end
	trough(K, 20, 54, 13, 90)
	bale(K, 84, 0.4, 20, 30)
	bale(K, 78, 0.4, 27, 60)
	oak(K, -76, -20, 32, 14, 801)
	oak(K, 82, 40, 26, 10, 802)
	oak(K, -20, 84, 28, 11, 803)
	bush(K, -88, -88, 3, 4)
	bush(K, -82, -91, 2.4, 6, C.hedgeT)
end)

-- Trees and rocks --------------------------------------------------------------------------------------------------------
-- Crowns are white-based paint (tinted per copy), trunks trim. W and D are the crown's width.

local GREEN = { "#5aa653", "#4a9148", "#6fb55a", "#86b84e", "#3f8550", "#9bb84c" }
local PINE = { "#3b7a4c", "#2f6b48", "#4a8a58", "#3f7a62", "#557f45" }
local PALM = { "#4f9a48", "#63a84f", "#3f8a4c", "#7aac4a" }

local function fit(K, tints, h, collide)
	local r = 0
	local lo, hi = Vector3.one * 1e6, -Vector3.one * 1e6
	for _, p in K.layers.paint.verts do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	K:size(math.ceil(hi.X - lo.X), math.ceil(hi.Z - lo.Z), h or math.ceil(hi.Y))
	K.tints = tints
	K.collide = { trim = collide or "hull", paint = "none", leaf = "none" }
end

local PW = { layer = "paint", c = "#ededed", y0 = -2.5 }
local function pw(o)
	local t = table.clone(PW)
	for k, v in o or {} do
		t[k] = v
	end
	return t
end

def("TR_Oak_A", function(K)
	oak(K, 0, 0, 22, 9, 11, pw({ n = 4 }))
	fit(K, GREEN)
end)
def("TR_Oak_B", function(K)
	oak(K, 0, 0, 28, 11.5, 25, pw({ n = 4, limbs = true }))
	fit(K, GREEN, nil, "precise")
end)
def("TR_Oak_C", function(K)
	oak(K, 0, 0, 34, 15, 37, pw({ n = 6 }))
	fit(K, GREEN, nil, "precise")
end)
def("TR_Pine_A", function(K)
	pine(K, 0, 0, 24, 6.4, 5, pw({ tiers = 3 }))
	fit(K, PINE)
end)
def("TR_Pine_B", function(K)
	pine(K, 0, 0, 34, 8, 8, pw({ tiers = 4 }))
	fit(K, PINE)
end)
def("TR_Pine_C", function(K)
	pine(K, 0, 0, 46, 9.6, 14, pw({ tiers = 5, bare = 0.24, sides = 8 }))
	fit(K, PINE)
end)
def("TR_Palm_A", function(K)
	palm(K, 0, 0, 25.4, 9, 3, pw({ fronds = 7, dir = 0.6, lean = 0.12, segs = 3 }))
	fit(K, PALM)
end)
def("TR_Palm_B", function(K)
	palm(K, 0, 0, 33, 10.4, 6, pw({ fronds = 7, dir = 2.4, lean = 0.2, segs = 3, nuts = true }))
	fit(K, PALM, nil, "precise")
end)
def("TR_Palm_C", function(K)
	palm(K, 0, 0, 40.6, 11.4, 9, pw({ fronds = 8, dir = 4.2, lean = 0.15 }))
	fit(K, PALM, nil, "precise")
end)
def("TR_Cypress", function(K)
	cypress(K, 0, 0, 30, 3.6, 4, pw())
	fit(K, { "#3f7446", "#35663f", "#4a8050", "#55803f" })
end)
def("TR_Cherry", function(K)
	local bark = "#6b4a42"
	trunk(K, 0, 0, -2.5, 6.6, 1.15, 0.8, 6, bark, 0.6, 0)
	for i = 1, 4 do
		local a = i * 1.57 + 0.5
		T(K, bark)
		tube(K, { V(0.5, 5.4, 0), V(cos(a) * 4.4, 11, sin(a) * 4.4) }, { 0.5, 0.36 }, 4)
		K:layer("paint"):color(shade("#ededed", if i % 2 == 0 then 0.06 else -0.06))
		K:blob(cos(a) * 4.8, 12.6 + i % 2, sin(a) * 4.8, 4.8, 3.3, 4.8, 60 + i, 0.12)
	end
	K:layer("paint"):color("#f4f4f4"):blob(0.3, 16, 0, 5.4, 3.8, 5.4, 71, 0.12)
	fit(K, { "#f2a7c0", "#f7c3d3", "#e98cab", "#f5b3cc" }, 20, "precise")
end)
def("TR_Birch", function(K)
	trunk(K, 0, 0, -2.5, 15, 0.95, 0.6, 6, "#eceae3", 0.6, 0.3)
	for i, p in { { 2.2, 0.05 }, { 5, 0.12 }, { 8, 0.25 } } do
		tb(K, C.dark, p[2] + (i % 2 - 0.5) * 0.9, p[1], (i % 2 - 0.5) * -0.8, 0.9, 0.5, 0.9, { bottom = true })
	end
	for i, b in { { 0.6, 21, 0, 4, 5.2 }, { 2.2, 14.4, 1.4, 4.4, 4.4 }, { -2, 16, -1.6, 4, 4.6 }, { 0.8, 12.4, -3, 3, 3 } } do
		K:layer("paint"):color(shade("#ededed", (i % 3 - 1) * 0.06))
		K:blob(b[1], b[2], b[3], b[4], b[5], b[4], 80 + i, 0.12)
	end
	fit(K, { "#a9c455", "#8fbb55", "#d9b84a", "#7fb35a", "#c4c457" }, 26)
end)
def("TR_Bush_A", function(K)
	K:layer("paint"):color("#ededed"):blob(0, 1.7, 0, 3, 2.5, 3, 4, 0.13)
	K:layer("paint"):color("#e2e2e2"):blob(2.3, 1.2, 0.9, 2, 1.8, 2, 7, 0.13)
	K:layer("paint"):color("#f4f4f4"):blob(-1.9, 1.1, 1.3, 1.9, 1.6, 1.9, 9, 0.13)
	fit(K, GREEN)
end)
def("TR_Bush_B", function(K)
	for i, b in { { 0, 0, 2.4, 3.2 }, { 2.6, 0.4, 2, 2.4 }, { -2.5, 0.5, 2.1, 2.6 }, { 0.4, -1.7, 1.8, 1.8 } } do
		K:layer("paint"):color(shade("#ededed", (i % 3 - 1) * 0.06))
		K:blob(b[1], b[4] * 0.55, b[2], b[3], b[4], b[3], 20 + i, 0.12)
	end
	K:layer("leaf")
	for i = 1, 9 do
		local a = i * 2.4
		K:color(if i % 2 == 0 then "#f2f0ea" else "#ec6f93")
		local x, z, y = cos(a) * (1.2 + i * 0.3), sin(a) * (0.8 + i * 0.12), 3.1 - i * 0.14
		lathe(K, x, z, { { y - 0.2, 0 }, { y + 0.35, 0.6 }, { y + 0.9, 0 } }, 4, { turn = i * 30 })
	end
	fit(K, GREEN)
end)
def("TR_Flowers", function(K) -- 8 x 8 bed, blossoms take the tint
	tb(K, C.stone, 0, -2, 0, 8, 2.8, 8, { top = C.soil })
	G(K, "#4f9a48"):box(0, 0.8, 0, 6.8, 0.8, 6.8, { taper = 0.92, top = "#5fae52" })
	local rng = Random.new(6)
	for i = 0, 3 do
		for j = 0, 3 do
			if not ((i == 0 or i == 3) and (j == 0 or j == 3) and (i + j) % 6 == 0) then
				local x, z, y = -2.5 + i * 1.67 + rng:NextNumber(-0.25, 0.25), -2.5 + j * 1.67 + rng:NextNumber(-0.25, 0.25), rng:NextNumber(1.9, 2.8)
				K:layer("paint"):color(shade("#f2f2f2", ((i + j) % 3 - 1) * 0.1))
				lathe(K, x, z, { { y - 0.7, 0 }, { y, 0.95 }, { y + 0.3, 0 } }, 5, { turn = i * 40 + j * 25 })
			end
		end
	end
	fit(K, { "#ec5f7f", "#f4c542", "#f7f3ee", "#9c6bd0", "#ef8a3a", "#5f8fe0" }, 3)
	K:size(8, 8, 3)
	K.collide = { trim = "box", paint = "none", leaf = "none" }
end)

local function cluster(K, fn, tints, w, h)
	fn()
	K:size(w, w, h)
	K.tints = tints
	K.collide = { trim = "precise", paint = "none", leaf = "none" }
end

def("TR_ClusterPine", function(K)
	cluster(K, function()
		for i, t in { { -4, 2, 44, 9 }, { 18, -14, 36, 8 }, { -22, -16, 34, 8 }, { 20, 16, 40, 8.4 }, { -20, 20, 30, 7.4 }, { 2, -25, 28, 7 }, { 3, 25, 26, 6.6 }, { 29, 1, 22, 5.6 }, { -29, 1, 24, 5.8 } } do
			pine(K, t[1], t[2], t[3], t[4], 30 + i, pw({ tiers = if t[3] > 33 then 4 else 3, y0 = -8, sides = 7, c = if i % 2 == 0 then "#e4e4e4" else "#f0f0f0" }))
		end
	end, PINE, 70, 44)
end)
def("TR_ClusterOak", function(K)
	cluster(K, function()
		for i, t in { { -3, 1, 34, 14 }, { 20, -16, 28, 12 }, { -22, -17, 26, 11 }, { 21, 17, 30, 12 }, { -20, 21, 24, 10.6 }, { 1, -26, 20, 8 }, { 3, 27, 18, 7 } } do
			oak(K, t[1], t[2], t[3], t[4], 50 + i, pw({ n = 4, y0 = -8, c = if i % 2 == 0 then "#e4e4e4" else "#f0f0f0" }))
		end
	end, GREEN, 70, 34)
end)
def("TR_ClusterPalm", function(K)
	cluster(K, function()
		for i, t in { { -2, 0, 38, 10, 0.4 }, { 7, -8, 30, 9, 5.6 }, { -10, -7, 27, 8.4, 3.8 }, { 9, 8, 33, 9, 0.9 }, { -9, 10, 24, 8, 2.4 }, { 1, -15, 20, 7, 4.7 }, { 2, 16, 22, 7.4, 1.6 } } do
			palm(K, t[1], t[2], t[3], t[4], 70 + i, pw({ fronds = 6, short = true, dir = t[5], segs = 3, y0 = -8, c = if i % 2 == 0 then "#e4e4e4" else "#f0f0f0" }))
		end
	end, PALM, 50, 38)
end)

local ROCK = { "#a5a199", "#8f9196", "#b8a888", "#a98a72", "#7f7f86" }

-- One boulder: an uneven ring of upright faces, a sloping shoulder and a tilted flat top.
local function rock(K, x, z, w, h, d, seed, o)
	o = o or {}
	local rng = Random.new(seed)
	local n, c = o.n or 7, o.c or "#dadada"
	local lx, lz = rng:NextNumber(-0.09, 0.09) * w, rng:NextNumber(-0.09, 0.09) * d
	local a0, tilt = rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28)
	local levels = { { o.y0 or -2, 0.98, 0 }, { h * 0.46, 1, 0.09 }, { h * 0.88, 0.62, 0.07 } }
	local rings = {}
	local ang, rad0 = {}, {}
	for i = 1, n do
		ang[i] = a0 + (i + rng:NextNumber(-0.28, 0.28)) / n * 2 * pi
		rad0[i] = rng:NextNumber(0.84, 1.08)
	end
	for l, lv in levels do
		rings[l] = {}
		for i = 1, n do
			local r = rad0[i] * lv[2] * rng:NextNumber(0.94, 1.06)
			local slope = cos(ang[i] - tilt) * (if l == 3 then 0.13 else 0) * h
			rings[l][i] = V(x + cos(ang[i]) * r * w / 2 + lx * (l - 1), lv[1] + rng:NextNumber(-1, 1) * lv[3] * h + slope, z + sin(ang[i]) * r * d / 2 + lz * (l - 1))
		end
	end
	K:layer("paint")
	for l = 1, 2 do
		for i = 1, n do
			local j = i % n + 1
			local p, q = rings[l], rings[l + 1]
			local k = rng:NextNumber(-0.09, 0.05) + (l - 1) * 0.1
			if l == 1 and i % 2 == 0 then
				K:tri(p[j], p[i], q[j], shade(c, k))
				K:tri(p[i], q[i], q[j], shade(c, k + 0.05))
			else
				K:tri(p[j], p[i], q[i], shade(c, k))
				K:tri(p[j], q[i], q[j], shade(c, k + 0.05))
			end
		end
	end
	local mid = Vector3.zero
	for i = 1, n do
		mid += rings[3][i] / n
	end
	for i = 1, n do
		K:tri(rings[3][i % n + 1], rings[3][i], mid + V(0, h * 0.05, 0), shade(c, 0.24 + (i % 2) * 0.04))
	end
end

local function rocks(K, list, w, d, h)
	for i, r in list do
		rock(K, r[1], r[2], r[3], r[4], r[5], r[6], { n = r[7], c = shade("#d6d6d6", (i % 3 - 1) * 0.06) })
	end
	K:size(w, d, h)
	K.tints = ROCK
	K.collide = { paint = "precise", leaf = "none" }
end
def("RK_A", function(K)
	rocks(K, { { -0.5, 0, 5, 3.8, 4.4, 3, 6 }, { 2.3, -1, 2.2, 1.5, 2, 5, 5 } }, 7, 6, 4)
end)
def("RK_B", function(K)
	rocks(K, { { -1.4, 0.6, 9, 7.6, 8, 12, 7 }, { 3.8, -1.6, 5.4, 4.2, 5, 15, 6 }, { 2.2, 3.6, 4, 2.2, 3.4, 18, 6 } }, 13, 11, 8)
	grass(K, -4.4, -4, 2, "#74ab51", 2)
end)
def("RK_C", function(K)
	rocks(K, { { -2.4, 1.4, 13, 13.6, 12, 22, 8 }, { 5.8, -1.8, 8.4, 8.4, 8.4, 25, 7 }, { -5.8, -5.4, 6, 4, 5.4, 28, 6 }, { 4.6, 5.8, 6, 3.2, 4.8, 31, 6 } }, 21, 19, 14)
	grass(K, 0.6, -6.6, 2.6, "#74ab51", 2)
end)
def("RK_Cliff", function(K) -- stacked, broken ledges with grass on top; can stand alone or lean against a hill
	local rng = Random.new(41)
	-- one ledge: upright faces broken at mid height, flat top; `g` = grass on it
	local function ledge(x, z, w, d, y0, y1, s, c, n, g)
		local ang, r0 = {}, {}
		for i = 1, n do
			ang[i] = (i + rng:NextNumber(-0.2, 0.2)) / n * 2 * pi
			r0[i] = rng:NextNumber(0.93, 1.04) / math.max(math.abs(cos(ang[i])), math.abs(sin(ang[i]))) ^ 0.72
		end
		local ym = y0 + (y1 - math.max(y0, 0)) * 0.55 + math.max(-y0, 0)
		local rings = {}
		for l, lv in { { y0, 1, 0 }, { ym, 1 - (1 - s) * 0.3, 1.8 }, { y1, s, 0.9 } } do
			rings[l] = {}
			for i = 1, n do
				local k = r0[i] * lv[2] * (if l == 2 then rng:NextNumber(0.93, 1.03) else 1)
				rings[l][i] = V(x + cos(ang[i]) * w / 2 * k, lv[1] + rng:NextNumber(-1, 1) * lv[3], z + sin(ang[i]) * d / 2 * k)
			end
		end
		local mid = Vector3.zero
		for i = 1, n do
			mid += rings[3][i] / n
		end
		K:layer("paint")
		for l = 1, 2 do
			for i = 1, n do
				local j = i % n + 1
				local p, q = rings[l], rings[l + 1]
				local k = rng:NextNumber(-0.1, 0.03) + (l - 1) * 0.07
				if (i + l) % 2 == 0 then
					K:tri(p[j], p[i], q[j], shade(c, k))
					K:tri(p[i], q[i], q[j], shade(c, k + 0.06))
				else
					K:tri(p[j], p[i], q[i], shade(c, k))
					K:tri(p[j], q[i], q[j], shade(c, k + 0.06))
				end
			end
		end
		local top = rings[3]
		for i = 1, n do
			K:tri(top[i % n + 1], top[i], mid, shade(c, 0.22 + (i % 2) * 0.04))
		end
		if g then
			K:layer("leaf")
			local out = {}
			for i = 1, n do
				out[i] = V(mid.X + (top[i].X - mid.X) * g, top[i].Y + 0.5, mid.Z + (top[i].Z - mid.Z) * g)
			end
			for i = 1, n do
				local j = i % n + 1
				K:tri(out[j], out[i], mid + V(0, 1.6, 0), if i % 2 == 0 then "#74ab51" else "#7db558")
				K:quad(out[j] - V(0, 1.7, 0), out[i] - V(0, 1.7, 0), out[i], out[j], "#5f9443")
			end
		end
	end
	ledge(0, 0.6, 56, 26, -8, 13, 0.93, "#c6c6c6", 11)
	ledge(-5, 2.6, 43, 20, 10, 27, 0.92, "#d0d0d0", 10)
	ledge(-2, 3.6, 31, 16, 24, 38, 0.9, "#d8d8d8", 9, 1.06)
	ledge(20, -6.4, 15, 13, -8, 21, 0.8, "#cccccc", 7, 1.05)
	ledge(-20, -8, 14, 11, -8, 17.5, 0.8, "#d2d2d2", 7)
	ledge(2, -10.4, 12, 8, -8, 8.4, 0.78, "#cdcdcd", 6)
	bush(K, -20, -8, 2.2, 5, C.hedgeT, nil, 17)
	bush(K, 5, 3, 2.6, 7, nil, nil, 38.6)
	K:size(60, 30, 42)
	K.tints = ROCK
	K.collide = { paint = "precise", leaf = "none", trim = "none" }
end)

-- Country patches: 74 x 74 tiles without ground, everything baked into one trim mesh without collision. Pieces reach far
-- below y = 0 so that a level tile can stand on a slope; low plants stay near the middle, trees go right to the edge.

local DEEP = -14
local ROOT = -8

local function patch(K)
	local trim = K:layer("trim") and K.layers.trim
	for name, l in K.layers do
		if name ~= "trim" then
			local n = #trim.verts
			for _, p in l.verts do
				table.insert(trim.verts, p)
			end
			for _, f in l.faces do
				table.insert(trim.faces, { f[1] + n, f[2] + n, f[3] + n, f[4] })
			end
			l.verts, l.faces = {}, {}
		end
	end
	local top = 0
	for _, p in trim.verts do
		top = math.max(top, p.Y)
	end
	K:size(74, 74, math.ceil(top))
	K.tints = nil
	K.collide = { trim = "none" }
end

local function wpine(K, x, z, h, r, c, seed, n)
	local rng = Random.new(seed)
	n = n or 6
	local t = if h > 27 then 4 elseif h > 18 then 3 else 2
	T(K, "#6e4c36")
	lathe(K, x, z, { { DEEP, 0.55 + h * 0.022 }, { h * 0.45, 0.3 + h * 0.008 } }, 4, { turn = rng:NextNumber(0, 90) })
	local y, turn = h * 0.2, rng:NextNumber(0, 60)
	local step = h * 0.8 / (t + 0.75)
	for i = 1, t do
		T(K, shade(c, (i - 1) * 0.055 - 0.05))
		lathe(K, x, z, { { y, r * (1 - 0.66 * (i - 1) / t) }, { if i == t then h else y + step * 1.7, 0 } }, n, { turn = turn + i * 24, jit = 0.07, rng = rng, bottom = true, sink = h * 0.03, facet = 0.045 })
		y += step
	end
end

local function woak(K, x, z, h, r, c, seed, blobs, bark)
	local rng = Random.new(seed)
	T(K, bark or "#74523a")
	lathe(K, x, z, { { DEEP, 0.6 + h * 0.035 }, { h * 0.55, 0.3 + h * 0.016 } }, 4, { turn = rng:NextNumber(0, 90) })
	local a = rng:NextNumber(0, 6.28)
	blobs = blobs or 2
	local k = if blobs == 1 then 1 else 0.8
	T(K, c):blob(x, h * 0.67, z, r * k, h * 0.33, r * k, seed, 0.13)
	for i = 2, blobs do
		local b = a + (i - 2) * 2.6
		T(K, shade(c, if i % 2 == 0 then -0.07 else 0.05))
		K:blob(x + cos(b) * r * 0.46, h * (0.5 + 0.06 * i % 0.13), z + sin(b) * r * 0.46, r * 0.6, h * 0.22, r * 0.6, seed + i, 0.12)
	end
end

local function shrub(K, x, z, r, h, c, seed, y0)
	T(K, c)
	lathe(K, x, z, { { y0 or DEEP, r * 0.5 }, { h * 0.28, r }, { h * 0.84, r * 0.64 }, { h, 0 } }, 5, { turn = seed * 31, jit = 0.13, rng = Random.new(seed), facet = 0.06 })
end

local function fern(K, x, z, r, c, seed)
	T(K, c)
	lathe(K, x, z, { { DEEP, 0.3 }, { 1.1, r }, { 2.5, 0 } }, 5, { turn = seed * 37, jit = 0.2, rng = Random.new(seed), facet = 0.09 })
end

-- a clump of tall grass: leaning blades from one root
local function tuft(K, x, z, h, n, c, seed, y0)
	local rng = Random.new(seed)
	y0 = y0 or ROOT
	for i = 1, n do
		local a = i / n * 2 * pi + rng:NextNumber(-0.4, 0.4)
		local d = V(cos(a), 0, sin(a))
		local s = V(-sin(a), 0, cos(a))
		local hh = h * rng:NextNumber(0.68, 1.08)
		local base, tip = V(x, y0, z) + d * 0.4, V(x, hh, z) + d * hh * rng:NextNumber(0.24, 0.5)
		local w = 0.75 * (hh - y0) / hh
		local p, q, o = base + s * w, base - s * w, base + d * w * 0.9
		T(K, shade(c, rng:NextNumber(-0.12, 0.1)))
		K:tri(p, tip, o)
		K:tri(o, tip, q)
		K:tri(q, tip, p)
	end
end

-- flowers scattered along a soft band
local function drift(K, x, z, w, d, yaw, n, cols, seed, h)
	local rng = Random.new(seed)
	local a = rad(yaw)
	for i = 1, n do
		local t = i * 2.4
		local k = math.sqrt((i - 0.5) / n)
		local u, v = cos(t) * k * w / 2 + rng:NextNumber(-0.7, 0.7), sin(t) * k * d / 2 + rng:NextNumber(-0.7, 0.7)
		local px, pz = x + u * cos(a) - v * sin(a), z + u * sin(a) + v * cos(a)
		local y, r = (h or 2) * rng:NextNumber(0.75, 1.2), rng:NextNumber(0.95, 1.35)
		T(K, if i % 2 == 0 then "#5a9c48" else "#6aab4f")
		lathe(K, px, pz, { { ROOT, 0 }, { y, r * 0.34 } }, 4, { turn = i * 41 })
		local col = cols[rng:NextInteger(1, #cols)]
		T(K, shade(col, -0.16))
		lathe(K, px, pz, { { y - 0.6, 0 }, { y, r } }, 4, { turn = i * 41 })
		T(K, col)
		lathe(K, px, pz, { { y, r }, { y + 0.55, 0 } }, 4, { turn = i * 41, facet = 0.05 })
	end
end

local STONE = { "#a4a29b", "#93958f", "#b0aa9c" }

def("TR_WoodPine_A", function(K) -- tall, dark and dense
	local c = { "#2f6d4a", "#377a4d", "#2a6350" }
	for i, t in {
		{ -28, -28, 30, 9 }, { -6, -30, 21, 7.4 }, { 16, -26, 34, 10 }, { 31, -13, 19, 7 }, { -30, -4, 25, 8 }, { -9, -7, 33, 9.6 },
		{ 14, 1, 24, 8 }, { -19, 17, 20, 7 }, { 3, 25, 31, 9.4 }, { 28, 24, 27, 9 }, { -31, 32, 15, 6.4 },
	} do
		wpine(K, t[1], t[2], t[3], t[4], c[i % 3 + 1], 200 + i)
	end
	fern(K, 4, -13, 2.6, "#5d9c4c", 1)
	fern(K, -1, 9, 2.3, "#6ba751", 2)
	shrub(K, -20, 4, 2.8, 3.4, "#3f8547", 3)
	rock(K, 6, 11, 6, 3.6, 5, 41, { n = 6, y0 = DEEP, c = STONE[1] })
	patch(K)
end)

def("TR_WoodPine_B", function(K) -- broad, lighter pines around a clearing with boulders and a stump
	local c = { "#4b8b4c", "#5d9a50", "#3f8058" }
	for i, t in {
		{ -26, -22, 34, 12 }, { 3, -30, 17, 8 }, { 28, -26, 26, 10.5 }, { -30, 9, 21, 9 }, { 29, 6, 32, 11.5 }, { -13, 28, 28, 10.5 }, { 12, 31, 18, 8 }, { 32, 32, 14, 6.6 }, { -3, -11, 14, 6.4 },
	} do
		wpine(K, t[1], t[2], t[3], t[4], c[i % 3 + 1], 230 + i, if t[4] > 10 then 7 else 6)
	end
	rock(K, 3, 7, 8.5, 5.4, 7, 43, { n = 7, y0 = DEEP, c = STONE[3] })
	rock(K, 9.4, 4.4, 4.4, 2.6, 4, 44, { n = 5, y0 = DEEP, c = STONE[1] })
	T(K, "#7a573c"):cyl(-9, DEEP, 9, 1.8, 16, 6, { top = "#d9b27c" })
	shrub(K, -13, -1, 3, 3.6, "#6ca14a", 6)
	fern(K, 13, 14, 2.8, "#7fb352", 4)
	fern(K, 12, -8, 2.5, "#74ab4f", 5)
	patch(K)
end)

def("TR_WoodOak_A", function(K) -- full round crowns, closed canopy
	local c = { "#4f9a49", "#428946", "#66a950" }
	for i, t in {
		{ -25, -26, 24, 12, 3 }, { 3, -29, 18, 9.6, 2 }, { 28, -24, 26, 12, 3 }, { -28, 2, 19, 10, 2 }, { 1, -1, 26, 12.6, 3 }, { 28, 5, 20, 10.4, 2 },
		{ -20, 27, 25, 12, 2 }, { 8, 28, 17, 9.4, 2 }, { 31, 30, 22, 8.6, 1 },
	} do
		woak(K, t[1], t[2], t[3], t[4], c[i % 3 + 1], 300 + i, t[5])
	end
	shrub(K, 13, -13, 3.4, 4, "#3f8547", 11)
	shrub(K, -13, -12, 2.8, 3.2, "#5a9e4b", 12)
	shrub(K, 14, 14, 3, 3.6, "#4c9147", 13)
	patch(K)
end)

def("TR_WoodOak_B", function(K) -- slimmer, taller trees in fresh greens with a glade
	local c = { "#86b447", "#5f9f45", "#a0bd50" }
	for i, t in {
		{ -29, -29, 17, 8.4, 2 }, { -7, -24, 26, 9.6, 3 }, { 19, -30, 20, 8.6, 2 }, { 31, -8, 25, 9, 3 }, { -28, -4, 24, 9.6, 2 }, { 22, 17, 22, 10, 2 }, { -27, 25, 26, 10.4, 3 }, { -2, 30, 15, 8.4, 2 }, { 32, 33, 17, 7.4, 1 },
	} do
		woak(K, t[1], t[2], t[3], t[4], c[i % 3 + 1], 330 + i, t[5], "#7d5c42")
	end
	shrub(K, 6, -8, 4, 4.6, "#6ea348", 15)
	shrub(K, -10, 9, 3.2, 3.6, "#89b34b", 16)
	rock(K, 3, 5, 6, 3.8, 5, 45, { n = 6, y0 = DEEP, c = STONE[3] })
	patch(K)
end)

def("TR_WoodMixed", function(K) -- oaks and birches with one golden tree in the middle
	for i, t in { { -26, -25, 25, 12, 3, "#4f9a49" }, { 27, 3, 24, 11.6, 3, "#438a46" }, { -4, 29, 22, 11, 2, "#5fa34c" }, { 3, -30, 16, 8.6, 1, "#67a950" }, { 5, -3, 23, 10.6, 3, "#e3a834" } } do
		woak(K, t[1], t[2], t[3], t[4], t[6], 360 + i, t[5])
	end
	for i, t in { { 28, -27, 27, 7.4 }, { -29, 4, 25, 7 }, { -20, 13, 20, 6.4 }, { 27, 29, 26, 7.6 }, { -30, 31, 21, 7 } } do
		local x, z, h, r = t[1], t[2], t[3], t[4]
		T(K, "#ecebe4")
		lathe(K, x, z, { { DEEP, 1 }, { h * 0.55, 0.5 } }, 4, { turn = i * 20 })
		T(K, "#45403c"):box(x, h * 0.16, z, 1.75, 0.6, 1.1, { skip = "tk" })
		local col = if i % 2 == 0 then "#a8c253" else "#8dba52"
		T(K, col):blob(x, h * 0.78, z, r * 0.74, h * 0.23, r * 0.74, 370 + i, 0.12)
		T(K, shade(col, -0.08)):blob(x + (i % 2 - 0.5) * r * 0.9, h * 0.54, z + r * 0.2, r * 0.68, h * 0.17, r * 0.68, 380 + i, 0.12)
	end
	shrub(K, 14, 14, 3.2, 3.8, "#4c9147", 21)
	shrub(K, -9, -12, 2.8, 3.2, "#6ca14a", 22)
	patch(K)
end)

def("TR_WoodPalm", function(K)
	for i, t in {
		{ -28, -28, 28, 12, 0.6 }, { 0, -31, 34, 13, 1.4 }, { 30, -23, 24, 11.4, 2.6 }, { -30, 3, 34, 13, 5.8 }, { 4, 1, 30, 12.4, 3.6 }, { 32, 8, 32, 12.6, 3 }, { -16, 30, 25, 11.6, 5 }, { 18, 31, 30, 12.4, 4.4 },
	} do
		palm(K, t[1], t[2], t[3], t[4], 400 + i, { fronds = 6, short = true, dir = t[5], lean = 0.13, segs = 2, y0 = DEEP, layer = "trim", c = ({ "#58a24a", "#469250", "#76ae4c" })[i % 3 + 1] })
	end
	shrub(K, -10, -12, 3.6, 4.4, "#4c9a4b", 25)
	shrub(K, 14, -9, 3, 3.4, "#7fb24c", 26)
	patch(K)
end)

def("TR_Meadow_A", function(K) -- yellow, white and poppy red
	drift(K, -17, -16, 32, 17, 24, 14, { "#f4c93f", "#f7d968", "#ffffff" }, 1)
	drift(K, 18, 14, 34, 15, 38, 13, { "#e2503f", "#ea6a4a", "#f7f3ea" }, 2, 2.3)
	drift(K, -22, 25, 18, 12, -20, 5, { "#ffffff", "#f4c93f" }, 3)
	for i, t in { { 4, -8, 6 }, { 24, -22, 5.4 }, { -31, 4, 5.6 }, { 30, -4, 5 }, { -4, 30, 5.6 }, { -6, 9, 6.4 }, { 8, -31, 5 }, { 33, 32, 5.4 }, { -33, -33, 5 } } do
		tuft(K, t[1], t[2], t[3], 5, if i % 2 == 0 then "#8dbb50" else "#74aa49", 10 + i)
	end
	shrub(K, 13, -18, 3.2, 3.6, "#4c9147", 31, ROOT)
	shrub(K, 9, -14.6, 2.2, 2.4, "#63a34d", 32, ROOT)
	rock(K, -7, 17, 4.4, 2.6, 3.8, 51, { n = 6, y0 = ROOT, c = STONE[1] })
	rock(K, -11, 15, 2.6, 1.5, 2.4, 52, { n = 5, y0 = ROOT, c = STONE[2] })
	patch(K)
end)

def("TR_Meadow_B", function(K) -- violet and pink between tall straw-coloured grass
	drift(K, 14, -17, 36, 14, -18, 14, { "#8f63cf", "#a987de", "#6f7fe0" }, 5, 2.6)
	drift(K, -19, 12, 22, 24, 10, 13, { "#ee7fae", "#f4a6c6", "#ffffff" }, 6)
	for i, t in { { -22, -24, 8 }, { -17, -20, 6.6 }, { -26, -18, 6.4 }, { 20, 20, 8 }, { 26, 17, 6.6 }, { 22, 27, 6.8 }, { -2, 30, 6 }, { 31, -31, 6 }, { -33, 32, 6 }, { 0, -2, 7 } } do
		tuft(K, t[1], t[2], t[3], 6, ({ "#d6bd62", "#b9bd58", "#c8a94f" })[i % 3 + 1], 40 + i)
	end
	shrub(K, 6, 11, 3.6, 4.2, "#5f9f45", 34, ROOT)
	rock(K, -4, -13, 5.4, 3.6, 4.6, 54, { n = 6, y0 = ROOT, c = STONE[3] })
	rock(K, 33, 3, 3.4, 2, 3, 55, { n = 5, y0 = ROOT, c = STONE[1] })
	patch(K)
end)

def("TR_Rocky", function(K) -- boulders, two wind-bent pines, shrubs
	for i, t in { { -20, -18, 17, 11, 14, 8 }, { -9, -23, 9, 5.6, 8, 6 }, { 21, 12, 15, 14, 13, 8 }, { 27, 22, 9, 7, 8, 6 }, { 11, 18, 7, 4, 6, 6 }, { -25, 22, 11, 6, 9.6, 7 }, { 25, -26, 10, 5, 9, 6 }, { 1, 2, 6, 3, 5, 5 } } do
		rock(K, t[1], t[2], t[3], t[4], t[5], 60 + i, { n = t[6], y0 = DEEP, c = STONE[i % 3 + 1] })
	end
	for i, t in { { 4, -14, 25, 1 }, { -12, 14, 20, -1 } } do
		local x, z, h, s = t[1], t[2], t[3], t[4]
		T(K, "#7b5640")
		tube(K, { V(x, DEEP, z), V(x + s * 0.6, h * 0.3, z), V(x + s * 4.4, h * 0.62, z + 1.4), V(x + s * 4, h * 0.88, z + 2) }, { 1.2, 0.95, 0.7, 0.4 }, 4)
		T(K, "#437f4e"):blob(x + s * 4.4, h * 0.88, z + 2, 6.4, h * 0.11, 5.4, 70 + i, 0.13)
		T(K, "#38734a"):blob(x - s * 1.4, h * 0.6, z - 0.8, 5, h * 0.09, 4.2, 75 + i, 0.13)
		T(K, "#4f8c50"):blob(x + s * 9, h * 0.66, z + 1.6, 4.4, h * 0.08, 3.8, 80 + i, 0.13)
	end
	shrub(K, 9, -3, 2.8, 3, "#7d9f4a", 35)
	shrub(K, -6, 3, 2.4, 2.6, "#5f9348", 36)
	shrub(K, 16, -9, 2.2, 2.4, "#96a84e", 37)
	for i, t in { { -3, 26 }, { 32, -6 }, { -31, 3 } } do
		tuft(K, t[1], t[2], 5, 5, "#a9ad52", 90 + i, DEEP)
	end
	patch(K)
end)
--@MODELS

local function build(name, MK)
	local K = MK.new(name)
	K.collide = { paint = "precise", trim = "precise", leaf = "none" }
	assert(M[name], "no such model: " .. tostring(name))(K)
	return K
end

-- Lays throwaway copies out in a row at `at` (a CFrame) and says how big they are.
local function show(names, gap, MK, at, night)
	local folder = workspace:FindFirstChild("__Preview_Kit_Homes") or Instance.new("Folder")
	folder.Name = "__Preview_Kit_Homes"
	folder.Parent = workspace
	folder:ClearAllChildren()
	local out = {}
	for i, name in names do
		local ok, K = xpcall(build, debug.traceback, name, MK)
		if not ok then
			table.insert(out, name .. " ERROR " .. K)
			continue
		end
		local m = K:preview(at * CFrame.new((i - 1) * gap, 0, 0))
		m.Parent = folder
		if m:FindFirstChild("paint") and K.tints then
			m.paint.Color = Color3.fromHex(K.tints[(i - 1) % #K.tints + 1])
		end
		if night and m:FindFirstChild("lit") then
			m.lit.Material, m.lit.Color = Enum.Material.Neon, Color3.new(1, 1, 1)
		end
		local lo, hi = Vector3.one * 1e6, -Vector3.one * 1e6
		for _, p in m:GetChildren() do
			local c = at:PointToObjectSpace(p.Position) - Vector3.new((i - 1) * gap, 0, 0)
			lo, hi = lo:Min(c - p.Size / 2), hi:Max(c + p.Size / 2)
		end
		table.insert(out, string.format("%s tris %d | x %.1f..%.1f  z %.1f..%.1f  y %.1f..%.1f | size %s x %s x %s | %d parts", name, m:GetAttribute("Tris"), lo.X, hi.X, lo.Z, hi.Z, lo.Y, hi.Y, tostring(K.foot and K.foot[1]), tostring(K.foot and K.foot[2]), tostring(K.tall), #m:GetChildren()))
		task.wait()
	end
	return table.concat(out, "\n")
end

return { List = List, build = build, show = show }
