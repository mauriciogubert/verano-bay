-- Kit_Towers: downtown towers, mid-rises and neon street props for Verano, built with MeshKit.
--   local T = require(...Kit_Towers:Clone())   T.List = names   T.build(name, MK) -> K   (then K:preview(cf) or K:finish())
-- Origin = centre of the footprint, ground y = 0, front = -Z. At most four layers per model: "paint" is the plain massing
-- (tinted per copy, the only layer with collisions), "glass" or "trim" holds dark windows and baked-colour details,
-- "lit" the windows that glow at night, "neon" the always-on neon.
-- Facades are drawn in a wall frame: the wall is the plane z = 0, outside is -Z, x runs along the wall, y is up.
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, floor, min, max, sqrt, cos, sin, pi = math.rad, math.floor, math.min, math.max, math.sqrt, math.cos, math.sin, math.pi

-- (Neon shows about 1.6 times brighter than its colour, so these are deeper than they look in the game.)
local N = { mag = "#f01c8c", cyan = "#10b4e6", vio = "#6a2cf0", amb = "#f0680f", lime = "#52e61e", red = "#f0243c", white = "#cfd6e6" }

local function hex(c)
	if type(c) == "string" then
		return Color3.fromHex(N[c] or c)
	end
	return c
end
local function mix(a, b, t)
	return hex(a):Lerp(hex(b), t)
end

-- Night window colours: mostly one mood, some of the others.
local GLOW = {
	warm = { "#b38a58", "#bd9c72", "#ab7c48", "#b38a58", "#bd9c72", "#6f9db0" },
	cool = { "#6496ae", "#86aab8", "#5a86a8", "#6f9db0", "#bd9c72", "#b38a58" },
	pink = { "#ac6a92", "#b487a2", "#8a6eae", "#bd9c72", "#b38a58", "#6f9db0" },
}
-- Body tints for dark towers (faces are baked in light greys, so the tint is the lightest shade).
local DARK = { "#39425c", "#43464f", "#4d3c59", "#2d4e56", "#3c3c5e", "#4d3a44" }

local T = {}

local function begin(MK, name, w, d, h, o)
	local K = MK.new(name)
	K:size(w, d, h)
	K.rng = Random.new(o.seed or 1)
	K.det = o.det or "glass"
	K.glow = GLOW[o.glow or "warm"]
	K.amt = o.lit or 0.45
	K.tints = o.tints
	K.collide = o.collide or { paint = "precise", trim = "none" }
	K.nshop = o.shop or 0
	return K
end

-- Outlines ----------------------------------------------------------------------------------------------------------

local function rect(w, d, x, z)
	x, z = x or 0, z or 0
	return { { x - w / 2, z - d / 2 }, { x + w / 2, z - d / 2 }, { x + w / 2, z + d / 2 }, { x - w / 2, z + d / 2 } }
end
local function cham(w, d, c, x, z)
	x, z = x or 0, z or 0
	local a, b = w / 2, d / 2
	return { { x - a + c, z - b }, { x + a - c, z - b }, { x + a, z - b + c }, { x + a, z + b - c }, { x + a - c, z + b }, { x - a + c, z + b }, { x - a, z + b - c }, { x - a, z - b + c } }
end
local function ngon(r, n, x, z, turn)
	local t = {}
	for i = 1, n do
		local a = (i - 0.5) / n * pi * 2 + rad(turn or 0)
		t[i] = { (x or 0) + cos(a) * r, (z or 0) + sin(a) * r }
	end
	return t
end
local function area(pts)
	local s = 0
	for i, p in pts do
		local q = pts[i % #pts + 1]
		s += p[1] * q[2] - q[1] * p[2]
	end
	return s
end
-- Moves every edge of a convex outline inwards by t (outwards if negative).
local function inset(pts, t)
	local s, n, out = if area(pts) > 0 then 1 else -1, #pts, {}
	for i, c in pts do
		local p, q = pts[(i - 2) % n + 1], pts[i % n + 1]
		local ax, az, bx, bz = c[1] - p[1], c[2] - p[2], q[1] - c[1], q[2] - c[2]
		local la, lb = sqrt(ax * ax + az * az), sqrt(bx * bx + bz * bz)
		local n1x, n1z, n2x, n2z = -az / la * s, ax / la * s, -bz / lb * s, bx / lb * s
		local k = t / (1 + n1x * n2x + n1z * n2z)
		out[i] = { c[1] + (n1x + n2x) * k, c[2] + (n1z + n2z) * k }
	end
	return out
end

-- Wall frames -------------------------------------------------------------------------------------------------------

local YAW = { f = 0, k = 180, l = 90, r = -90 }
local function sides(K, x, z, w, d, which, fn)
	for s in (which or "fkrl"):gmatch(".") do
		local fk = s == "f" or s == "k"
		K:at(CF(x, 0, z) * ANG(0, rad(YAW[s]), 0) * CF(0, 0, -(if fk then d else w) / 2), function()
			fn(if fk then w else d, s)
		end)
	end
end
local function edges(K, pts, fn)
	local cx, cz = 0, 0
	for _, p in pts do
		cx += p[1] / #pts
		cz += p[2] / #pts
	end
	for i, p in pts do
		local q = pts[i % #pts + 1]
		local dx, dz = q[1] - p[1], q[2] - p[2]
		local len = sqrt(dx * dx + dz * dz)
		local nx, nz, mx, mz = dz / len, -dx / len, (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
		if (mx - cx) * nx + (mz - cz) * nz < 0 then
			nx, nz = -nx, -nz
		end
		local yaw = math.atan2(-nx, -nz)
		K:at(CF(mx, 0, mz) * ANG(0, yaw, 0), function()
			fn(len, i, if dx * cos(yaw) - dz * sin(yaw) > 0 then 1 else -1) -- 1: the edge runs towards local +x
		end)
	end
end

-- Wall pieces: x = centre, y = bottom, out = distance from the wall.
local function pane(K, x, y, w, h, out, col)
	K:panel("f", x, y, w, h, 0, out, hex(col))
end
-- A bar from the wall plane (or from `from`) out to `out`. omit: letters of l r t b f faces to leave out.
local function bar(K, x, y, w, h, out, col, omit, from)
	K:color(hex(col))
	from = from or 0
	omit = omit or ""
	K:box(x, y, -(out + from) / 2, w, h, out - from, { skip = omit .. "k", bottom = not omit:find("b") })
end
local function frame(K, x, y, w, h, t, out, col, from)
	local ends = if t < 0.6 then "lr" else ""
	bar(K, x, y - t, w + 2 * t, t, out, col, ends, from)
	bar(K, x, y + h, w + 2 * t, t, out, col, ends, from)
	bar(K, x - w / 2 - t / 2, y, t, h, out, col, "tb", from)
	bar(K, x + w / 2 + t / 2, y, t, h, out, col, "tb", from)
end
local function neon(K, x, y, w, h, out, col, omit, from)
	K:layer("neon")
	bar(K, x, y, w, h, out, N[col] or col, omit, from)
end
-- A straight beam between two points of the wall plane.
local function beam(K, x1, y1, x2, y2, t, out, col, from)
	local dx, dy = x2 - x1, y2 - y1
	K:at(CF((x1 + x2) / 2, (y1 + y2) / 2, 0) * ANG(0, 0, math.atan2(dy, dx)), function()
		bar(K, 0, -t / 2, sqrt(dx * dx + dy * dy), t, out, col, "lr", from)
	end)
end

-- Windows -----------------------------------------------------------------------------------------------------------

local function glowColor(K)
	return K.glow[K.rng:NextInteger(1, #K.glow)]
end
-- One ribbon of glass from x0 to x1 in n cells; runs of lit cells go to the lit layer, the rest is merged dark glass.
local function strip(K, x0, x1, y, h, n, out, gc, o)
	local rng, cw = K.rng, (x1 - x0) / n
	local i, g0 = 1, nil
	local function flush(e)
		if g0 then
			K:layer(K.det)
			pane(K, x0 + (g0 - 1 + e) / 2 * cw, y, (e - g0 + 1) * cw, h, out, gc)
			g0 = nil
		end
	end
	while i <= n do
		local len = min(rng:NextInteger(1, (o and o.run) or 3), n - i + 1)
		if rng:NextNumber() < ((o and o.lit) or K.amt) then
			flush(i - 1)
			K:layer("lit")
			pane(K, x0 + (i - 1 + len / 2) * cw, y, len * cw, h, out, glowColor(K))
		elseif not g0 then
			g0 = i
		end
		i += len
	end
	flush(n)
end
-- Single windows with wall between them.
local function punch(K, x0, x1, y, h, n, ww, out, gc, o)
	local cw = (x1 - x0) / n
	for i = 1, n do
		local on = K.rng:NextNumber() < ((o and o.lit) or K.amt)
		K:layer(if on then "lit" else K.det)
		pane(K, x0 + (i - 0.5) * cw, y, ww, h, out, if on then glowColor(K) else gc)
	end
end
-- Floors of windows on a wall frame of width w. o { n cells, m side margin, wh window height, g1/g2 glass low/high, out,
--   punch = window width, fins = {every, out, thick, colour, extra height}, slab = {out, thick, colour, every} }
local function facade(K, w, y0, floors, fh, o)
	local m, wh = o.m or 3, o.wh or fh * 0.62
	local n = o.n or max(1, floor((w - 2 * m) / 10 + 0.5))
	local x0, x1 = -w / 2 + m, w / 2 - m
	local out = o.out or 0.5
	for f = 0, floors - 1 do
		local gc = mix(o.g1 or "#1b2538", o.g2 or "#2c4a63", if floors > 1 then f / (floors - 1) else 0)
		local y = y0 + f * fh + (fh - wh) * (o.sill or 0.5)
		if o.punch then
			punch(K, x0, x1, y, wh, n, o.punch, out, gc, o)
		else
			strip(K, x0, x1, y, wh, n, out, gc, o)
		end
	end
	local s = o.slab
	if s then
		K:layer(s[5] or K.det)
		for f = 0, floors, s[4] or 1 do
			bar(K, 0, y0 + f * fh - s[2] / 2, w + (s[6] or 0), s[2], s[1], s[3], if s[6] then "" else "lr")
		end
	end
	local fi = o.fins
	if fi then
		K:layer(fi[6] or K.det)
		for i = 0, n, fi[1] do
			bar(K, x0 + (x1 - x0) * i / n, y0, fi[3], floors * fh + (fi[5] or 0), fi[2], fi[4], "b")
		end
	end
end

-- Massing (paint layer) ---------------------------------------------------------------------------------------------

-- The lot: a block that carries the collision (top at 0.4) under a neutral pavement skin 0.2 higher.
local function slab(K, w, d, col)
	K:layer("paint"):color(hex("#808080")):box(0, -4, 0, w - 0.4, 4.4, d - 0.4, { bottom = true })
	K:layer(K.det):color(hex(col or "#3a3f4b")):box(0, -4, 0, w, 4.6, d)
end
-- Walls of a convex outline from y0 to y1 with a projecting lip and a sunken roof behind a parapet.
-- o { col, lip = colour, roof = colour, g = lip overhang, lh = lip height below the roof, ph = parapet height, t, bottom }
local function body(K, pts, y0, y1, o)
	o = o or {}
	local col, lip, roof = hex(o.col or "#c4c8d2"), hex(o.lip or "#ffffff"), hex(o.roof or "#8b8f9a")
	if area(pts) > 0 then -- run it the way MeshKit's prism does: side faces outwards
		local r = {}
		for i = #pts, 1, -1 do
			table.insert(r, pts[i])
		end
		pts = r
	end
	K:layer("paint"):color(col):prism(pts, y0, y1, { noTop = true, bottom = o.bottom })
	local ph, lh = o.ph or 3, o.lh or 3
	local G, I = inset(pts, -(o.g or 1)), inset(pts, o.t or 1.6)
	local n = #pts
	for i = 1, n do
		local j = i % n + 1
		local function at(P, k, y)
			return V(P[k][1], y, P[k][2])
		end
		K:quad(at(G, i, y1 - lh), at(G, j, y1 - lh), at(G, j, y1 + ph), at(G, i, y1 + ph), lip)
		K:quad(at(pts, i, y1 - lh), at(pts, j, y1 - lh), at(G, j, y1 - lh), at(G, i, y1 - lh), lip)
		K:quad(at(G, i, y1 + ph), at(G, j, y1 + ph), at(I, j, y1 + ph), at(I, i, y1 + ph), lip)
		K:quad(at(I, j, y1), at(I, i, y1), at(I, i, y1 + ph), at(I, j, y1 + ph), col)
	end
	local top = {}
	for i, p in I do
		top[i] = V(p[1], y1, p[2])
	end
	K:poly(top, roof)
end
-- A neon band around an outline.
local function ring(K, pts, y, h, g, col)
	K:layer("neon"):color(hex(col)):prism(inset(pts, -g), y, y + h, { bottom = true })
end

-- The same as an open band, for rings above a roof (no lid).
local function band(K, pts, y, h, g, col)
	edges(K, inset(pts, -g), function(w)
		neon(K, 0, y, w, h, 0, col, "lr", -1.2)
	end)
end

-- Roof kit (details layer) ------------------------------------------------------------------------------------------

local function ac(K, x, y, z, w, h, d, fans)
	K:layer(K.det):color(hex("#9aa3b2")):box(x, y, z, w, h, d)
	local n = fans or 1
	for i = 1, n do
		K:color(hex("#2b303c")):cyl(x + (i - (n + 1) / 2) * w / n, y + h, z, min(w / n, d) * 0.36, 0.7, 8)
	end
end
local function tank(K, x, y, z, r, h, col)
	K:layer(K.det):color(hex("#3a3f4c"))
	for _, s in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		K:box(x + s[1] * r * 0.6, y, z + s[2] * r * 0.6, 1, 5, 1, { skip = "t" })
	end
	K:color(hex(col or "#7d5a44")):cyl(x, y + 5, z, r, h, 8, { bottom = true })
	K:color(hex("#4b5262")):cyl(x, y + 5 + h, z, r * 1.12, r * 0.7, 8, { r2 = 0.01, bottom = true })
end
local function mast(K, x, y, z, h, col, t)
	t = t or 1.6
	K:layer(K.det):color(hex("#c3cad8")):box(x, y, z, t, h, t, { taper = 0.5 })
	K:layer("neon"):color(hex(col)):box(x, y + h, z, t * 0.9, t * 1.6, t * 0.9)
end
local function dish(K, x, y, z, r, yaw)
	K:layer(K.det):at(CF(x, y, z) * ANG(0, rad(yaw or 0), 0), function()
		K:color(hex("#6a7180")):box(0, 0, 0, 1.2, r, 1.2, { skip = "t" })
		K:at(CF(0, r, 0) * ANG(rad(-55), 0, 0), function()
			K:color(hex("#e4e8ef")):cyl(0, 0, 0, r * 0.35, r * 0.45, 8, { r2 = r, bottom = true })
		end)
	end)
end
local function heli(K, x, y, z, r, col)
	K:layer(K.det):color(hex("#5a6070")):cyl(x, y, z, r, 1.2, 12, { top = hex("#30343f") })
	K:layer("neon"):color(hex(col))
	for i = 1, 12 do
		local a, b = (i - 0.5) / 12 * pi * 2, (i + 0.5) / 12 * pi * 2
		local r1, r2, yy = r * 0.86, r * 0.76, y + 1.45
		K:quad(V(x + cos(a) * r2, yy, z + sin(a) * r2), V(x + cos(b) * r2, yy, z + sin(b) * r2), V(x + cos(b) * r1, yy, z + sin(b) * r1), V(x + cos(a) * r1, yy, z + sin(a) * r1))
	end
	K:color(hex("#f4f6fa"))
	for _, b in { { -0.28, 0, 0.14, 0.8 }, { 0.28, 0, 0.14, 0.8 }, { 0, 0, 0.44, 0.14 } } do
		K:box(x + b[1] * r, y + 1.2, z, b[3] * r, 0.3, b[4] * r, { skip = "fklr" })
	end
end
local function tree(K, x, y, z, s, leaf, seed)
	K:layer(K.det):color(hex("#5a4638")):box(x, y, z, 1.1 * s, 5 * s, 1.1 * s, { skip = "t", taper = 0.7 })
	K:color(hex(leaf or "#519a3e")):blob(x, y + 7 * s, z, 3.9 * s, 3.4 * s, 3.9 * s, seed or floor(x * 7 + z * 13), 0.14)
end
local function planter(K, x, y, z, w, d, h, leaf, col)
	K:layer(K.det):color(hex(col or "#d6d9e0")):box(x, y, z, w, h, d, { top = hex(leaf or "#519a3e") })
end

-- Block letters made of quads (neon signs that read from far away) --------------------------------------------------

local FONT = {
	A = "111/101/111/101/101", B = "110/101/110/101/110", C = "111/100/100/100/111", D = "110/101/101/101/110", E = "111/100/111/100/111",
	F = "111/100/111/100/100", G = "1111/1000/1011/1001/1111", H = "101/101/111/101/101", I = "1/1/1/1/1", J = "001/001/001/101/111",
	K = "1001/1010/1100/1010/1001", L = "100/100/100/100/111", M = "11111/10101/10101/10101/10101", N = "10001/11001/10101/10011/10001",
	O = "111/101/101/101/111", P = "111/101/111/100/100", Q = "111/101/101/111/001", R = "111/101/110/101/101", S = "111/100/111/001/111",
	T = "111/010/010/010/010", U = "101/101/101/101/111", V = "101/101/101/101/010", W = "10101/10101/10101/10101/11111",
	X = "101/101/010/101/101", Y = "101/101/111/010/010", Z = "111/001/010/100/111", ["0"] = "111/101/101/101/111", ["1"] = "01/11/01/01/01",
	["2"] = "111/001/111/100/111", ["4"] = "101/101/111/001/001", ["5"] = "111/100/111/001/111", ["9"] = "111/101/111/001/111", ["+"] = "000/010/111/010/000",
}
local glyphs = {}
local function glyph(ch)
	local g = glyphs[ch]
	if g then
		return g
	end
	local rows = (FONT[ch] or "000/000/000/000/000"):split("/")
	local w, used = #rows[1], {}
	g = { w = w }
	local function on(r, c)
		return r <= 5 and c <= w and rows[r]:sub(c, c) == "1" and not used[r * 10 + c]
	end
	for r = 1, 5 do
		for c = 1, w do
			if on(r, c) then
				local cw, rh = 1, 1
				while on(r, c + cw) do
					cw += 1
				end
				local function rowOn(rr)
					for k = c, c + cw - 1 do
						if not on(rr, k) then
							return false
						end
					end
					return true
				end
				while rowOn(r + rh) do
					rh += 1
				end
				for rr = r, r + rh - 1 do
					for k = c, c + cw - 1 do
						used[rr * 10 + k] = true
					end
				end
				table.insert(g, { c - 1, r - 1, cw, rh })
			end
		end
	end
	glyphs[ch] = g
	return g
end
local function textWidth(text, h)
	local s = -1
	for ch in text:gmatch(".") do
		s += if ch == " " then 2 else glyph(ch).w + 1
	end
	return s * h / 5
end
-- Neon letters on a wall frame; xc = centre, y = bottom, h = letter height, deep = make them solid. Reads left to right from outside.
local function letters(K, text, xc, y, h, out, col, deep)
	local p = h / 5
	local x = xc + textWidth(text, h) / 2
	col = hex(col)
	K:layer("neon")
	for ch in text:gmatch(".") do
		if ch == " " then
			x -= 2 * p
		else
			local g = glyph(ch)
			for _, r in g do
				if type(r) == "table" then
					local cx, cy = x - (r[1] + r[3] / 2) * p, y + h - (r[2] + r[4]) * p
					if deep then
						bar(K, cx, cy, r[3] * p, r[4] * p, out, col, "", out - deep)
					else
						pane(K, cx, cy, r[3] * p, r[4] * p, out, col)
					end
				end
			end
			x -= (g.w + 1) * p
		end
	end
end
-- The same, one letter under the other, from ytop down. pitch = distance between letters.
local function lettersDown(K, text, xc, ytop, h, pitch, out, col, deep)
	local y = ytop - h
	for ch in text:gmatch(".") do
		if ch == " " then
			y -= pitch * 0.6
		else
			letters(K, ch, xc, y, h, out, col, deep)
			y -= pitch
		end
	end
end

-- Flat neon art -----------------------------------------------------------------------------------------------------

-- A pen on a wall frame area (x centre, y bottom, w, h). P.to(cx, cy) puts the origin at a fraction of the area; shapes are in
-- units of the shorter side, right and up as the viewer sees it, each a little further out than the one before.
local function pen(K, x, y, w, h, out, step, layer)
	local fx, fw, wide = x, w, w / h > 2.1 -- on a wide area the picture goes to the left end, the words to the right
	if wide then
		w = h * 1.2
		x = fx + fw / 2 - w / 2
	end
	local u = min(w, h)
	local P = { o = out, u = u, w = w / u, h = h / u }
	local ox, oy = x, y + h / 2
	function P.to(cx, cy)
		ox, oy = x + w / 2 - cx * w, y + cy * h
		return P
	end
	local function at(p)
		return V(ox - p[1] * u, oy + p[2] * u, -P.o)
	end
	function P.poly(pts, col, flat)
		local vs, ccw = {}, area(pts) > 0
		for i = 1, #pts do
			vs[i] = at(pts[if ccw or i == 1 then i else #pts + 2 - i])
		end
		K:layer(layer or "neon"):poly(vs, if layer then hex(col) else hex(col):Lerp(Color3.new(), 0.33))
		if not flat then
			P.o += step or 0.3
		end
	end
	function P.fan(c, pts, col)
		for i, p in pts do
			P.poly({ c, p, pts[i % #pts + 1] }, col, true)
		end
		P.o += step or 0.3
	end
	function P.rect(rx, ry, rw, rh, col, flat)
		P.poly({ { rx, ry }, { rx + rw, ry }, { rx + rw, ry + rh }, { rx, ry + rh } }, col, flat)
	end
	function P.arc(cx, cy, rx, ry, n, col, a0, a1, flat)
		local pts = {}
		a0, a1 = rad(a0 or 0), rad(a1 or 360)
		local full = a1 - a0 > 6.28
		for i = 0, if full then n - 1 else n do
			local a = a0 + (a1 - a0) * i / n
			table.insert(pts, { cx + cos(a) * rx, cy + sin(a) * ry })
		end
		P.poly(pts, col, flat)
	end
	function P.bg(col, y0, y1)
		local sx, sy = ox, oy
		P.to(0.5, 0)
		P.rect(-P.w / 2, (y0 or 0) * P.h, fw / u, ((y1 or 1) - (y0 or 0)) * P.h, col)
		ox, oy = sx, sy
	end
	function P.text(text, cx, cy, tw, th, ink, stroke)
		if wide then
			K:sign(text, fx - w / 2, y + h / 2, -(P.o + 0.3), (fw - w) * 0.92, h * 0.6, "f", { ink = N[ink] or ink, glow = true, stroke = stroke })
			return
		end
		K:sign(text, x + w / 2 - cx * w, y + cy * h, -(P.o + 0.3), tw * w, th * h, "f", { ink = N[ink] or ink, glow = true, stroke = stroke })
	end
	return P
end

local ADS = {}
function ADS.cola(P)
	P.bg("#e02a63")
	P.bg("#ff7a2e", 0, 0.42)
	P.to(0.5, 0.58)
	P.arc(0, 0, 0.37, 0.37, 14, "#ffc53a")
	P.rect(-0.15, -0.27, 0.3, 0.54, "#b30f3c")
	P.rect(-0.12, 0.27, 0.24, 0.045, "#dfe6f2", true)
	P.rect(-0.12, -0.315, 0.24, 0.045, "#dfe6f2")
	P.poly({ { -0.15, -0.1 }, { 0.15, 0.03 }, { 0.15, 0.12 }, { -0.15, -0.01 } }, "#ffffff")
	P.rect(-0.11, -0.22, 0.035, 0.42, "#ff6f92")
	P.text("SOLARA COLA", 0.5, 0.11, 0.92, 0.17, "#ffffff")
end
function ADS.noodle(P)
	P.bg("#1c1a5e")
	P.to(0.5, 0.56)
	P.arc(0, 0.02, 0.4, 0.4, 14, "#ff9a2b")
	P.poly({ { -0.02, 0.05 }, { 0.02, 0.05 }, { 0.3, 0.42 }, { 0.26, 0.44 } }, "#7c2f1c", true)
	P.poly({ { 0.06, 0.05 }, { 0.1, 0.05 }, { 0.4, 0.38 }, { 0.37, 0.41 } }, "#7c2f1c")
	P.arc(0, 0, 0.27, 0.17, 8, "#ffe58a", 0, 180)
	P.arc(-0.1, 0.05, 0.08, 0.08, 8, "#ffffff")
	P.arc(-0.1, 0.05, 0.04, 0.04, 6, "#ff8a1f")
	P.arc(0, 0, 0.33, 0.31, 10, "#d81f3c", 180, 360)
	P.rect(-0.36, -0.03, 0.72, 0.06, "#fff1d6")
	P.text("NOODLE HAUS", 0.5, 0.11, 0.92, 0.17, "#ffe58a")
end
function ADS.volt(P)
	P.bg("#1a1140")
	P.to(0.5, 0.58)
	P.arc(0, 0, 0.38, 0.38, 14, "#5b2bd6")
	P.arc(0, 0, 0.31, 0.31, 14, "#1a1140")
	P.poly({ { 0.12, 0.36 }, { -0.2, -0.04 }, { 0.02, -0.04 } }, "lime", true)
	P.poly({ { -0.12, -0.36 }, { 0.2, 0.05 }, { -0.02, 0.05 } }, "lime", true)
	P.poly({ { -0.02, 0.05 }, { -0.11, 0.05 }, { 0.02, -0.04 }, { 0.11, -0.04 } }, "lime")
	P.text("VOLT GYM", 0.5, 0.11, 0.86, 0.18, "lime")
end
function ADS.planet(P)
	P.bg("#2a1373")
	for i, s in { { 0.1, 0.9 }, { 0.85, 0.93 }, { 0.2, 0.7 }, { 0.92, 0.66 }, { 0.12, 0.38 }, { 0.8, 0.34 } } do
		P.to(s[1], s[2]).rect(-0.015, -0.015, 0.03, 0.03, "#ffffff", i < 6)
	end
	P.to(0.5, 0.58)
	P.arc(0, 0, 0.27, 0.27, 14, "#ff5fbe")
	P.arc(0, 0, 0.27, 0.27, 7, "#d13aa6", 200, 340)
	P.poly({ { -0.42, -0.17 }, { -0.4, -0.1 }, { 0.42, 0.17 }, { 0.4, 0.1 } }, "#ffd15c")
	P.arc(-0.08, 0.12, 0.05, 0.05, 8, "#ff9bd8")
	P.text("TRAVEL AGENCY", 0.5, 0.11, 0.92, 0.17, "cyan")
end
function ADS.cat(P)
	P.bg("#12b8c9")
	P.to(0.5, 0.56)
	P.arc(0, 0.02, 0.41, 0.41, 14, "#ffe14d")
	P.poly({ { -0.27, 0.05 }, { -0.03, 0.2 }, { -0.23, 0.36 } }, "#211547", true)
	P.poly({ { 0.27, 0.05 }, { 0.03, 0.2 }, { 0.23, 0.36 } }, "#211547", true)
	P.arc(0, -0.03, 0.28, 0.25, 12, "#211547")
	P.arc(-0.11, 0, 0.06, 0.07, 8, "lime", nil, nil, true)
	P.arc(0.11, 0, 0.06, 0.07, 8, "lime")
	P.rect(-0.125, -0.05, 0.03, 0.1, "#211547", true)
	P.rect(0.095, -0.05, 0.03, 0.1, "#211547", true)
	P.poly({ { -0.035, -0.09 }, { 0.035, -0.09 }, { 0, -0.14 } }, "#ff5fbe")
	P.rect(-0.35, -0.14, 0.11, 0.24, "mag", true)
	P.rect(0.24, -0.14, 0.11, 0.24, "mag")
	P.text("PURRWAVE AUDIO", 0.5, 0.1, 0.92, 0.16, "#211547")
end
function ADS.eye(P)
	P.bg("#3b127a")
	P.bg("#ff3fa4", 0.24, 0.3)
	P.to(0.5, 0.6)
	local pts = {}
	for i = 0, 6 do
		pts[i + 1] = { -0.46 + i * 0.92 / 6, sin(i / 6 * pi) * 0.26 }
	end
	for i = 5, 1, -1 do
		table.insert(pts, { -0.46 + i * 0.92 / 6, -sin(i / 6 * pi) * 0.22 })
	end
	P.poly(pts, "#f4f0ff")
	P.arc(0, 0.02, 0.21, 0.21, 12, "#18cfe8")
	P.arc(0, 0.02, 0.12, 0.12, 10, "#120a35")
	P.arc(0.07, 0.1, 0.045, 0.045, 6, "#ffffff")
	P.text("IRISA LENSES", 0.5, 0.12, 0.9, 0.17, "#ffffff")
end
function ADS.fish(P)
	P.bg("#0b3f78")
	P.bg("#0a2c5c", 0, 0.3)
	P.to(0.5, 0.6)
	P.arc(0, 0, 0.38, 0.38, 14, "#ffe9a8")
	P.poly({ { 0.16, 0 }, { 0.42, 0.18 }, { 0.34, 0 }, { 0.42, -0.18 } }, "#ff5a36", true)
	P.poly({ { -0.1, 0.12 }, { 0.12, 0.12 }, { 0.08, 0.26 } }, "#ff5a36", true)
	P.arc(-0.06, 0, 0.29, 0.16, 12, "#ff5a36")
	P.arc(-0.02, 0.02, 0.08, 0.13, 8, "#ffffff")
	P.arc(-0.23, 0.03, 0.03, 0.03, 6, "#1b1240")
	P.text("MOONFISH SUSHI", 0.5, 0.12, 0.92, 0.17, "#ffe9a8")
end
function ADS.sunset(P)
	P.bg("#4a138c")
	P.bg("#c42a8f", 0.24, 0.55)
	P.to(0.5, 0.42)
	P.arc(0, 0, 0.34, 0.34, 9, "#ffc02e", 0, 180)
	P.rect(-0.36, 0.05, 0.72, 0.03, "#c42a8f", true)
	P.rect(-0.36, 0.13, 0.72, 0.022, "#7d2090")
	P.bg("#16104a", 0, 0.42)
	for _, s in { -1, 1 } do
		local x = s * 0.4
		P.poly({ { x - 0.02, 0 }, { x + 0.02, 0 }, { x + 0.01, 0.4 }, { x - 0.01, 0.4 } }, "#16104a", true)
		for _, a in { 20, 75, 125, 170, -20, 200 } do
			local c, k = cos(rad(a)), sin(rad(a))
			P.poly({ { x, 0.42 }, { x + c * 0.1 - k * 0.025, 0.42 + k * 0.1 + c * 0.025 }, { x + c * 0.2, 0.38 + k * 0.17 }, { x + c * 0.1 + k * 0.025, 0.42 + k * 0.1 - c * 0.025 } }, "#16104a", true)
		end
	end
	P.o += 0.3
	P.text("VERANO NIGHTS", 0.5, 0.2, 0.92, 0.2, "#ff9bdc")
end
function ADS.robot(P)
	P.bg("#ffb81f")
	P.to(0.5, 0.58)
	P.arc(0, 0, 0.4, 0.4, 12, "#ff7d1f")
	P.rect(-0.015, 0.2, 0.03, 0.14, "#2a2350", true)
	P.arc(0, 0.35, 0.045, 0.045, 8, "#ff2e63", nil, nil, true)
	P.rect(-0.32, -0.12, 0.64, 0.14, "#2a2350")
	P.rect(-0.26, -0.24, 0.52, 0.46, "#e8eef8")
	P.rect(-0.21, -0.06, 0.42, 0.2, "#2a2350")
	P.arc(-0.1, 0.04, 0.06, 0.06, 8, "cyan", nil, nil, true)
	P.arc(0.1, 0.04, 0.06, 0.06, 8, "cyan")
	for i = -1, 1 do
		P.rect(i * 0.09 - 0.03, -0.18, 0.06, 0.06, "#2a2350", true)
	end
	P.o += 0.3
	P.text("HEXA BOTS", 0.5, 0.11, 0.86, 0.17, "#2a2350")
end
-- A framed advert screen on a wall frame: x centre, y bottom, picture size w x h; the housing sticks out `out`.
local function screen(K, x, y, w, h, out, ad, col, t, from)
	t = t or max(1.2, min(w, h) * 0.03)
	K:layer(K.det)
	bar(K, x, y - 2 * t, w + 4 * t, h + 4 * t, out, "#151823", "", from)
	K:layer("neon")
	frame(K, x, y, w, h, t, out + t * 0.6, col, out)
	ADS[ad](pen(K, x, y, w, h, out + 0.3, max(0.2, min(w, h) * 0.004)))
end

-- Street level ------------------------------------------------------------------------------------------------------

-- name, sign board, ink, neon, awning colours (none = flat canopy or neon-framed window)
local SHOPS = {
	{ "NOODLE HAUS", "#a81d2c", "#ffe7b0", "amb", "#d2303f", "#f4e6d2" },
	{ "PIXEL PIT", "#2a1350", "#ff8df0", "mag" },
	{ "LUMO CAFE", "#1f4a52", "#ffe0a0", "amb", "#2b8f8a", "#eef2f0" },
	{ "SYNTH BAR", "#20104a", "#8ff3ff", "cyan" },
	{ "MOONFISH SUSHI", "#123f5c", "#ffffff", "cyan", "#2a7fb8", "#eef2f0" },
	{ "VOLT GYM", "#15181f", "#b6ff3a", "lime" },
	{ "SABLE HAIR", "#571f3d", "#ffd2e6", "mag", "#a83a73", "#f6dfe9" },
	{ "ECHO KARAOKE", "#3a1768", "#ffe86b", "vio" },
	{ "PLASMA PIZZA", "#8e2a12", "#ffe08a", "red", "#e0562c", "#f6ead2" },
	{ "HEXA REPAIR", "#123c3c", "#7dffe4", "cyan" },
	{ "DR. BOBA", "#b8407e", "#ffffff", "mag", "#f08fc0", "#ffffff" },
	{ "QUARTZ PAWN", "#4a3512", "#ffd257", "amb" },
	{ "KIBO MART 24H", "#0e6b4f", "#ffffff", "lime", "#18a06f", "#f2f6f2" },
	{ "VELA FASHION", "#e7e2da", "#1b1b24", "white" },
	{ "NIGHT PHARMACY", "#0d5a3a", "#d7ffe8", "lime" },
	{ "MOCHI ORBIT", "#d86a2c", "#fff3dd", "amb", "#ff9a3d", "#fff3dd" },
}

-- A sloped awning on a wall frame; y = height where it meets the wall.
local function awning(K, x, y, w, out, drop, c1, c2, n)
	n = n or max(3, floor(w / 7) * 2 + 1)
	K:layer(K.det)
	local a0, b0, yl = x - w / 2, x + w / 2, y - drop
	for i = 0, n - 1 do
		local a, b = a0 + w * i / n, a0 + w * (i + 1) / n
		local c = hex(if i % 2 == 0 then c1 else c2)
		K:quad(V(b, yl, -out), V(a, yl, -out), V(a, y, -0.2), V(b, y, -0.2), c)
		K:quad(V(b, yl - 1, -out), V(a, yl - 1, -out), V(a, yl, -out), V(b, yl, -out), c)
	end
	local d = mix(c1, "#000000", 0.35)
	K:quad(V(a0, yl, -out), V(b0, yl, -out), V(b0, y, -0.2), V(a0, y, -0.2), d)
	K:tri(V(a0, yl, -out), V(a0, yl, -0.2), V(a0, y, -0.2), hex(c1))
	K:tri(V(b0, yl, -0.2), V(b0, yl, -out), V(b0, y, -0.2), hex(c1))
end

-- One shop unit of width w between pillars. h = storey height (14).
local function shop(K, x, w, h, s, o)
	o = o or {}
	local iw = w - 2.6
	local flip = if K.rng:NextNumber() < 0.5 then 1 else -1
	local dx, wx, ww = x + flip * (iw / 2 - 3.4), x - flip * 3, iw - 7.4
	K:layer("lit")
	pane(K, wx, 2.2, ww, 6.8, 0.4, glowColor(K))
	pane(K, dx, 0.5, 4.8, 8, 0.4, "#bd9c72")
	K:layer(K.det)
	bar(K, wx, 0.4, ww + 0.6, 1.8, 1.1, mix(s[2], "#20242e", 0.35), "b")
	bar(K, x, 9, iw, 1.1, 1.1, "#252a36", "lr")
	bar(K, dx - flip * 2.9, 0.4, 1, 8.6, 1.1, "#252a36", "tb")
	if ww > 14 then
		bar(K, wx, 2.2, 0.7, 6.8, 0.9, "#252a36", "tb")
	end
	local sy, sw = 10.4, iw - 1.4
	if s[5] and not o.plain then
		awning(K, x, 10.4, iw - 0.4, 4.6, 2.1, s[5], s[6])
		sy = 10.9
	elseif o.plain or #s[1] % 2 == 0 then
		K:layer(K.det)
		bar(K, x, 9.3, iw, 0.9, 4.2, "#2d3342", "")
		neon(K, x, 9.35, iw, 0.7, 4.6, s[4], "", 4.2)
	else
		K:layer("neon")
		frame(K, wx, 2.3, ww - 0.8, 6.5, 0.45, 0.9, N[s[4]])
	end
	K:layer(K.det)
	bar(K, x, sy, sw, 2.9, 1.4, s[2], "")
	if o.text ~= false then
		K:sign(s[1], x, sy + 1.45, -1.6, min(sw - 1, #s[1] * 2), 2.5, "f", { ink = s[3], glow = true })
	else
		neon(K, x, sy + 1.05, sw * 0.6, 0.8, 1.8, s[4], "lr", 1.4)
	end
end
-- A row of shops across a wall of width w. o { n = units, text = every k-th gets a text sign, pillar = colour, h, skip = {[i] = true} }
local function shops(K, w, o)
	o = o or {}
	local h = o.h or 14
	local n = o.n or max(1, floor(w / 26 + 0.5))
	local uw = w / n
	for i = 1, n do
		if not (o.skip and o.skip[i]) then
			K.nshop += 1
			local s = SHOPS[(K.nshop - 1) % #SHOPS + 1]
			shop(K, -w / 2 + (i - 0.5) * uw, uw, h, s, { text = if o.text and i % o.text ~= 0 then false else nil })
		end
	end
	K:layer(K.det)
	for i = 0, n do
		if not (o.skip and o.skip[i] and o.skip[i + 1]) then
			bar(K, -w / 2 + i * uw, 0.4, 2.6, h, 1.7, o.pillar or "#3a4152", "b")
		end
	end
end
-- A tall lobby entrance: glass, posts, canopy with neon edge, name in letters. o { h glass height, col neon, text, out canopy depth, th text height }
local function entrance(K, x, w, o)
	local h, col, out = o.h or 22, o.col or "cyan", o.out or 7
	K:layer("lit")
	pane(K, x, 10.5, w, h - 10.5, 0.6, o.glow or "#b38a58")
	pane(K, x, 0.5, w, 8.6, 0.6, o.glow or "#bd9c72")
	K:layer(K.det)
	local n = max(2, floor(w / 8))
	for i = 0, n do
		bar(K, x - w / 2 + w * i / n, 0.4, 0.9, h - 0.4, 1.3, "#1b202c", "tb")
	end
	bar(K, x, 9, w, 1.5, 1.4, "#1b202c", "lr")
	for _, s in { -1, 1 } do
		bar(K, x + s * (w / 2 + 2), 0.4, 4, h + 2, 2.6, o.post or "#c9cfdc", "b")
	end
	bar(K, x, h, w, 2.4, 2.2, o.post or "#c9cfdc", "lr")
	bar(K, x, 11.6, w + 5, 1.4, out, "#2a3040", "")
	neon(K, x, 11.7, w + 5.6, 1.1, out + 0.5, col, "", out)
	K:layer("neon")
	K:quad(V(x - w / 2, 11.5, -out + 0.8), V(x + w / 2, 11.5, -out + 0.8), V(x + w / 2, 11.5, -out + 2), V(x - w / 2, 11.5, -out + 2), hex("#ffe9c4"))
	if o.text then
		local th = o.th or 4
		K:layer(K.det)
		bar(K, x, 13, textWidth(o.text, th) + 4, th + 2.4, out - 0.6, "#151823", "", out - 2)
		letters(K, o.text, x, 14.2, th, out - 0.2, o.ink or col)
	end
end
-- A blade sign: a board at right angles to the wall, letters down both faces. x on the wall, y bottom, w = how far it sticks out.
local function blade(K, x, y, w, h, gap, text, col, board, lh)
	K:layer(K.det)
	bar(K, x, y, 1.6, h, gap + w, board or "#161a26", "", gap)
	bar(K, x, y + 1.5, 0.8, 1, gap, "#4a5162", "lr")
	bar(K, x, y + h - 2.5, 0.8, 1, gap, "#4a5162", "lr")
	K:layer("neon")
	bar(K, x, y - 0.7, 2.2, 0.7, gap + w + 0.7, N[col] or col, "", gap - 0.3)
	bar(K, x, y + h, 2.2, 0.7, gap + w + 0.7, N[col] or col, "", gap - 0.3)
	bar(K, x, y, 2.2, h, gap + w + 0.7, N[col] or col, "tb", gap + w)
	lh = lh or w * 0.62
	local pitch = (h - 1.6) / #text
	lh = min(lh, pitch * 0.8)
	for _, s in { 1, -1 } do
		K:at(CF(x + s * 0.8, 0, -(gap + w / 2)) * ANG(0, rad(-90 * s), 0), function()
			lettersDown(K, text, 0, y + h - 0.8 - (pitch - lh) / 2, lh, pitch, 0.4, "#ffffff")
		end)
	end
end
-- Service side: roller door, vents, pipe.
local function service(K, x, w)
	K:layer(K.det)
	bar(K, x, 0.4, w, 11, 0.8, "#8d95a5", "b")
	for i = 1, 4 do
		bar(K, x, 0.6 + i * 2.1, w - 1, 0.6, 1.3, "#6d7585", "lr")
	end
	bar(K, x, 11.4, w + 2, 1, 1.6, "#e0b02c", "")
end

-- Towers ------------------------------------------------------------------------------------------------------------

-- Tallest icon: a stepped shaft with chamfered neon corners, a raised spine on every face and an open crown with a spire.
function T.Tower_A(MK)
	local K = begin(MK, "Tower_A", 140, 140, 620, { seed = 11, tints = DARK, glow = "cool", shop = 0 })
	slab(K, 140, 140)
	body(K, cham(126, 126, 16), 0, 30, { col = "#a4a9b6", roof = "#7d828e", g = 1.4 })
	ring(K, cham(126, 126, 16), 25, 1.6, 1.4, "mag")
	edges(K, cham(126, 126, 16), function(w, i)
		if w > 60 then
			local s = ({ [1] = "f", [3] = "r", [5] = "k", [7] = "l" })[i]
			if s == "f" then
				entrance(K, 0, 34, { h = 26, col = "cyan", text = "ORBITA ONE", th = 4.6, glow = "#58a6c2" })
				K:at(CF(33, 0, 0), function()
					shops(K, 24, { n = 1 })
				end)
				K:at(CF(-33, 0, 0), function()
					shops(K, 24, { n = 1 })
				end)
			else
				shops(K, w - 4, { n = 4, text = if s == "k" then 2 else nil })
				facade(K, w - 4, 15, 1, 10, { n = 8, wh = 6.5 })
			end
		else
			neon(K, 0, 0.4, 3, 24.6, 1, "cyan", "b")
			K:layer(K.det)
			pane(K, 5.5, 4, 5, 18, 0.5, "#2a4a78")
			pane(K, -5.5, 4, 5, 18, 0.5, "#2a4a78")
		end
	end)
	for _, s in { -1, 1 } do
		for _, t in { -1, 1 } do
			tree(K, s * 51, 28, t * 51, 1.1, if s * t > 0 then "#e05aa8" else "#2f9c86")
		end
	end
	local blocks = { { 104, 30, 198, 13, "#c6cad4" }, { 88, 198, 338, 11, "#b2b7c3" }, { 72, 338, 464, 9, "#c6cad4" }, { 56, 464, 548, 7, "#b2b7c3" } }
	for b, d in blocks do
		local s, y0, y1, c = d[1], d[2], d[3], d[4]
		local o = cham(s, s, c)
		body(K, o, y0, y1, { col = d[5], g = 1.6, lh = 5, ph = 3, roof = "#7d828e" })
		ring(K, o, y1 - 8, 1.8, 1.2, "mag")
		local fl = floor((y1 - y0 - 12) / 14)
		local fh = (y1 - y0 - 12) / fl
		edges(K, o, function(w)
			if w > 20 then
				local side = (w - 15) / 2
				for _, q in { -1, 1 } do
					K:at(CF(q * (7.5 + side / 2), 0, 0), function()
						facade(K, side, y0 + 2, fl, fh, { m = 1.2, n = max(2, floor(side / 8)), wh = fh * 0.66, g1 = mix("#18233a", "#2e5878", (b - 1) / 4), g2 = mix("#18233a", "#2e5878", b / 4) })
						K:layer(K.det)
						bar(K, q * (side / 2 - 0.4), y0, 1.8, y1 - y0 - 8, 1.8, "#59627a", "tb")
						if side > 24 then
							bar(K, 0, y0, 1.4, y1 - y0 - 8, 1.6, "#59627a", "tb")
						end
					end)
				end
				-- spine
				K:layer("paint")
				bar(K, 0, y0, 15, y1 - y0 + 9, 3, "#ffffff", "b")
				K:layer(K.det)
				pane(K, 0, y0 + 4, 7, y1 - y0, 3.5, "#1b2f58")
				neon(K, 5.2, y0 + 2, 1.5, y1 - y0 + 5, 4, "cyan", "b", 3)
				neon(K, -5.2, y0 + 2, 1.5, y1 - y0 + 5, 4, "cyan", "b", 3)
			else
				neon(K, 0, y0, 2.4, y1 - y0 - 8, 1.1, "vio", "tb")
			end
		end)
	end
	-- crown
	ring(K, cham(40, 40, 6), 551, 3, 0, "mag")
	K:layer("paint"):color(hex("#c6cad4")):prism(cham(36, 36, 6), 548, 566, { top = hex("#7d828e") })
	K:color(hex("#ffffff")):prism(cham(20, 20, 4), 566, 584, { scale = 0.5, top = hex("#8b8f9a") })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			K:layer("paint"):color(hex("#ffffff"))
			K:box(sx * 23, 548, sz * 23, 9, 50, 9, { taper = 0.3, shift = { -sx * 9, -sz * 9 } })
			K:layer("neon"):color(hex("cyan"))
			K:box(sx * 27.4, 550, sz * 27.4, 1.6, 50, 1.6, { taper = 0.9, shift = { -sx * 12.4, -sz * 12.4 } })
		end
	end
	for i, r in { 19, 15, 11 } do
		local y = 566 + i * 10
		K:layer("neon"):color(hex(if i == 2 then "cyan" else "mag")):prism(ngon(r, 8), y, y + 1.8, { bottom = true })
	end
	K:layer(K.det):color(hex("#dfe5f0")):cyl(0, 584, 0, 3, 30, 6, { r2 = 0.8 })
	K:layer("neon"):color(hex("mag")):cyl(0, 612, 0, 1.4, 8, 6, { r2 = 0.3 })
	ac(K, 47, 198, 20, 6, 4, 10)
	ac(K, -47, 198, -20, 6, 4, 10)
	ac(K, 20, 198, 47, 10, 4, 6)
	return K
end

-- Walls with a roof that slopes from the front height hf to the back height hb (paint layer).
local function wedge(K, x, z, w, d, y, hf, hb, col, top)
	local a, b, c, e = V(x - w / 2, y, z - d / 2), V(x + w / 2, y, z - d / 2), V(x + w / 2, y, z + d / 2), V(x - w / 2, y, z + d / 2)
	local A, B, C, E = a + V(0, hf, 0), b + V(0, hf, 0), c + V(0, hb, 0), e + V(0, hb, 0)
	K:layer("paint"):color(hex(col))
	K:quad(b, a, A, B):quad(e, c, C, E):quad(a, e, E, A):quad(c, b, B, C):quad(A, E, C, B, hex(top or "#8b8f9a"))
end

-- Twin slabs with slanted tops, joined by glowing skybridges over an open arcade.
function T.Tower_B(MK)
	local K = begin(MK, "Tower_B", 140, 140, 540, { seed = 22, tints = { "#43364f", "#39425c", "#43464f", "#2d4e56", "#3c3c5e" }, glow = "pink", shop = 5 })
	slab(K, 140, 140)
	for _, s in { -1, 1 } do
		body(K, rect(48, 126, s * 41, 0), 0, 28, { col = "#a4a9b6", g = 1.4, roof = "#7d828e" })
		sides(K, s * 41, 0, 48, 126, "fkrl", function(w, side)
			local inner = (side == "r" and s < 0) or (side == "l" and s > 0)
			if side == "f" or side == "k" then
				shops(K, w - 2, { n = 2 })
				facade(K, w - 2, 15, 1, 9, { n = 4, wh = 6 })
			else
				shops(K, w - 4, { n = 5, text = if inner then 5 else 3 })
				if not inner then
					facade(K, w - 4, 15, 1, 9, { n = 10, wh = 6 })
				end
			end
			neon(K, 0, 26, w + 2.4, 1.5, 2, "mag", "")
		end)
		-- slab
		local hf, hb = if s < 0 then 486 else 378, if s < 0 then 414 else 440
		local low = min(hf, hb)
		wedge(K, s * 41, 0, 40, 104, 28, hf, hb, if s < 0 then "#c6cad4" else "#a9aebb")
		local fh = 14
		sides(K, s * 41, 0, 40, 104, "lr", function(w, side)
			local fl = floor((low - 6) / fh)
			facade(K, w, 32, fl, fh, { m = 4, n = 9, wh = 8.6, g1 = "#1d2440", g2 = "#35507a" })
			local dir = if side == "l" then 1 else -1 -- the front is at local +x on the left face
			local f = fl
			while true do -- ribbons cut by the slanted roof
				local y = 32 + f * fh
				local k = (y + 14 - 28 - hb) / (hf - hb) -- 0 at the back, 1 at the front
				local long = if hf > hb then 1 - k else k
				if long * w < 16 then
					break
				end
				local e1 = (w / 2 - 4) * (if hf > hb then dir else -dir)
				local e2 = e1 - (long * w - 8) * (if hf > hb then dir else -dir)
				strip(K, min(e1, e2), max(e1, e2), y + 2.7, 8.6, max(1, floor(long * w / 10)), 0.5, "#35507a")
				f += 1
			end
			K:layer(K.det)
			for i = -1, 1 do
				bar(K, i * 32, 28, 2, low, 1.6, "#6c7186", "b")
			end
			local z1, z2 = dir * w / 2, -dir * w / 2
			K:layer("neon")
			beam(K, min(z1, z2), 28 + (if z1 < z2 then hf else hb) - 1.5, max(z1, z2), 28 + (if z1 < z2 then hb else hf) - 1.5, 2.4, 1.2, N.mag)
		end)
		sides(K, s * 41, 0, 40, 104, "fk", function(w, side)
			local h = if side == "f" then hf else hb
			local fl = floor((h - 10) / fh)
			for _, q in { -1, 1 } do
				K:at(CF(q * 11, 0, 0), function()
					facade(K, 14, 32, fl, fh, { m = 0.5, n = 2, wh = 10.6, g1 = "#1d2440", g2 = "#3f6190" })
				end)
			end
			K:layer(K.det)
			bar(K, 19, 28, 2.4, h, 1.6, "#6c7186", "b")
			bar(K, -19, 28, 2.4, h, 1.6, "#6c7186", "b")
			neon(K, 0, 30, 3, h - 2, 2, "vio", "b")
			neon(K, 0, 28 + h - 1.6, w + 2.4, 2.4, 1.2, "mag", "")
		end)
	end
	for _, b in { { 118, -22, 26 }, { 236, 18, 26 }, { 352, -10, 34 } } do
		local y, z, d = b[1], b[2], b[3]
		K:layer("paint"):color(hex("#ffffff")):box(0, y, z, 42, 3, d, { bottom = true, skip = "lr" }):box(0, y + 14, z, 42, 3, d, { bottom = true, skip = "lr" })
		K:color(hex("#8b8f9a")):box(0, y + 3, z, 42, 11, d - 3, { skip = "lrt" })
		sides(K, 0, z, 42, d - 3, "fk", function(w)
			strip(K, -w / 2, w / 2, y + 3.6, 9.8, 6, 0.5, "#35507a", { lit = 0.85 })
			neon(K, 0, y + 1, w, 1.4, 2.1, "vio", "lr")
			neon(K, 0, y + 14.8, w, 1.4, 2.1, "mag", "lr")
		end)
		K:layer("neon"):color(hex("vio"))
		for q = -1, 1 do
			K:box(q * 12, y - 0.5, z, 2, 0.6, d - 4, { bottom = true, skip = "t" })
		end
	end
	-- arcade between the podiums
	for i = 0, 5 do
		local z = -55 + i * 22
		K:layer(K.det):color(hex("#5a6176")):box(0, 24, z, 34, 2, 3, { bottom = true, skip = "lr" })
		K:layer("neon"):color(hex(if i % 2 == 0 then "mag" else "vio")):box(0, 23.2, z, 34, 0.8, 1.6, { bottom = true, skip = "lrt" })
	end
	for _, x in { -11, 11 } do
		K:layer("neon"):color(hex("vio")):box(x, 0.4, 0, 0.8, 0.25, 122, { skip = "" })
	end
	for i = -2, 2 do
		planter(K, 0, 0.4, i * 24, 5, 10, 2, "#2f9c86", "#c9cdd8")
		tree(K, 0, 2.2, i * 24, 0.9, if i % 2 == 0 then "#e05aa8" else "#3fae8c", i + 20)
	end
	sides(K, 0, 0, 34, 128, "fk", function(_, s)
		K:layer(K.det)
		bar(K, 0, 20, 38, 9, 2, "#1a1d2a", "")
		K:layer("neon")
		frame(K, 0, 20.8, 34, 7.4, 0.8, 2.5, N.vio, 2)
		letters(K, if s == "f" then "TWIN ORBIT" else "ARCADE", 0, 22, 4.6, 2.4, "#ffffff")
	end)
	mast(K, -41, 480, -40, 46, "red", 2.4)
	mast(K, 41, 455, 40, 28, "red", 2)
	return K
end

-- Hexagonal shaft cut into segments; a glowing ring sits in every gap and a halo floats over the roof.
function T.Tower_C(MK)
	local K = begin(MK, "Tower_C", 140, 140, 480, { seed = 33, tints = { "#2d4e56", "#39425c", "#43464f", "#4d3c59", "#2f5148" }, glow = "cool", shop = 10 })
	slab(K, 140, 140)
	local P = ngon(66, 6, 0, 0, 30)
	body(K, P, 0, 32, { col = "#a4a9b6", g = 1.2, lh = 4, roof = "#7d828e" })
	ring(K, P, 26, 1.6, 1.2, "amb")
	edges(K, P, function(w, i)
		if i == 4 then
			entrance(K, 0, 30, { h = 23, col = "amb", text = "HEXALUX", th = 4.4 })
			for _, s in { -1, 1 } do
				neon(K, s * 27, 3, 3, 18, 1, "cyan")
			end
		else
			shops(K, w - 6, { n = 2 })
			facade(K, w - 6, 15, 1, 10, { n = 5, wh = 6.4 })
		end
	end)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			planter(K, sx * 60, 0.4, sz * 60, 14, 14, 2, "#2f9c86")
			tree(K, sx * 60, 2, sz * 60, 1.5, if sx > 0 then "#3fae8c" else "#e0a53a")
		end
	end
	local segs = { { 55, 40, 136 }, { 55, 146, 242 }, { 50, 252, 340 }, { 45, 350, 424 } }
	for q, s in segs do
		local r, y0, y1 = s[1], s[2], s[3]
		local o = ngon(r, 6, 0, 0, 30)
		K:layer("paint"):color(hex("#6f7482")):prism(ngon(r - 9, 6, 0, 0, 30), y0 - 10, y0, { noTop = true })
		K:layer("neon"):color(hex("cyan")):prism(ngon(r - 4, 6, 0, 0, 30), y0 - 6.5, y0 - 3, { bottom = true })
		body(K, o, y0, y1, { col = if q % 2 == 1 then "#c6cad4" else "#aeb3bf", bottom = true, g = 1.4, lh = 4, ph = if q < 4 then 0.4 else 3, roof = "#7d828e" })
		local fl = floor((y1 - y0 - 8) / 14)
		local fh = (y1 - y0 - 8) / fl
		edges(K, o, function(w)
			facade(K, w, y0 + 3, fl, fh, { m = 3, n = 6, wh = fh - 2.2, g1 = mix("#17303c", "#2f6a78", (q - 1) / 4), g2 = mix("#17303c", "#2f6a78", q / 4), fins = { 1, 1.7, 1, "#59707a", 1 } })
			K:layer("paint")
			bar(K, 0, y0, w + 1.6, 3, 1.4, "#ffffff", "lr")
		end)
		-- corner posts
		for _, p in ngon(r + 0.6, 6, 0, 0, 30) do
			K:layer(K.det):color(hex("#a7b4bf")):cyl(p[1], y0 + 3, p[2], 2, y1 - y0 - 7, 6, { noTop = true })
		end
	end
	-- crown
	local o = ngon(28, 6, 0, 0, 30)
	body(K, o, 424, 444, { col = "#c6cad4", g = 1.2 })
	edges(K, o, function(w)
		strip(K, -w / 2 + 2, w / 2 - 2, 429, 10, 3, 0.5, "#2f6a78", { lit = 0.8 })
	end)
	for _, p in ngon(43, 6, 0, 0, 30) do
		K:layer("paint"):color(hex("#ffffff")):cyl(p[1], 424, p[2], 1.8, 34, 6, { noTop = true })
	end
	edges(K, ngon(47, 6, 0, 0, 30), function(w)
		K:layer("paint"):color(hex("#ffffff")):box(0, 452, 4, w - 1, 8, 8, { bottom = true, skip = "lr" })
		neon(K, 0, 453.5, w + 0.6, 5, 0.8, "amb", "lr")
	end)
	mast(K, 0, 444, 0, 34, "cyan", 2.6)
	dish(K, 12, 444, 8, 5, 140)
	ac(K, -10, 444, -8, 10, 5, 8, 1)
	return K
end

-- Offset boxes stacked like drawers, neon under every overhang.
function T.Tower_D(MK)
	local K = begin(MK, "Tower_D", 140, 140, 440, { seed = 44, tints = { "#43464f", "#39425c", "#4d3c59", "#4d3a44", "#2d4e56" }, glow = "warm", shop = 2 })
	slab(K, 140, 140)
	body(K, rect(122, 122), 0, 30, { col = "#a4a9b6", roof = "#7d828e", g = 1.4 })
	sides(K, 0, 0, 122, 122, "fkrl", function(w, s)
		if s == "f" then
			K:at(CF(-20, 0, 0), function()
				entrance(K, 0, 36, { h = 24, col = "mag", text = "STACKHAUS", th = 4.4, glow = "#bf6a9c" })
			end)
			K:at(CF(33, 0, 0), function()
				shops(K, 50, { n = 2 })
				screen(K, 0, 17, 42, 9.4, 1.5, "planet", N.mag, 0.8)
			end)
		else
			shops(K, w - 4, { n = 5, text = if s == "k" then 2 else nil })
			facade(K, w - 4, 15, 1, 10, { n = 12, wh = 6.4 })
		end
	end)
	local blocks = {
		{ 98, 98, 62, -8, -6, "#c6cad4" }, { 90, 94, 62, 13, 6, "#8f94a2" }, { 94, 86, 62, -10, 10, "#dfe2ea" },
		{ 82, 84, 62, 13, -10, "#9a9fad" }, { 80, 74, 62, -11, 2, "#c6cad4" }, { 62, 64, 48, 8, 4, "#dfe2ea" },
	}
	local y = 30
	for i, b in blocks do
		local w, d, h, x, z = b[1], b[2], b[3], b[4], b[5]
		K:layer("paint"):color(hex("#5d6270")):box(x * 0.4, y, z * 0.4, min(w, 74) - 14, 6, min(d, 74) - 14, { skip = "t" })
		y += 6
		body(K, rect(w, d, x, z), y, y + h, { col = b[6], roof = "#7d828e", bottom = true, g = 0.9, lh = 2.6, ph = 2 })
		local nc = if i % 2 == 1 then "mag" else "amb"
		sides(K, x, z, w - 5, d - 5, "fkrl", function(l)
			neon(K, 0, y - 1.4, l, 1.6, 0, nc, "t", -1.6)
		end)
		local fl = if h > 50 then 4 else 3
		local fh = (h - 6) / fl
		sides(K, x, z, w, d, "fkrl", function(l)
			if i % 3 == 1 then
				facade(K, l, y + 2, fl, fh, { m = 4, wh = 9, slab = { 1.6, 1.4, "#77809a" } })
			elseif i % 3 == 2 then
				local n = floor(l / 9)
				facade(K, l, y + 2, fl, fh, { m = 3, n = n, wh = fh - 1.6, g1 = "#20293e", g2 = "#36506e", fins = { 1, 2.2, 1.2, "#a4acbd" } })
			else
				facade(K, l, y + 2, fl, fh, { m = 5, n = floor(l / 13), wh = 9.4, punch = 9, g1 = "#20293e", g2 = "#2c4a63" })
			end
		end)
		y += h
	end
	-- roof
	K:layer("paint"):color(hex("#b4b9c6")):box(8, y, 4, 34, 14, 30, { top = hex("#7d828e") })
	sides(K, 8, 4, 34, 30, "fkrl", function(l)
		neon(K, 0, y + 10.5, l + 1.4, 1.8, 0.7, "mag", "")
	end)
	ac(K, -12, y, 14, 8, 5, 14, 1)
	ac(K, 29, y, 20, 10, 5, 8, 1)
	mast(K, 14, y + 14, 8, 22, "red", 1.8)
	mast(K, 2, y + 14, 0, 14, "red", 1.4)
	tree(K, -46, 98, -44, 1.1, "#3fae8c")
	tree(K, -46, 98, -30, 0.9, "#e05aa8")
	ac(K, 47, 98, 40, 6, 4, 14, 1)
	tree(K, 48, 166, 40, 1.1, "#3fae8c")
	tree(K, 48, 302, -42, 1, "#3fae8c")
	return K
end

-- Art deco: a cross-shaped mass that steps in four times, tall piers with glowing slots, a sunburst crown.
function T.Tower_E(MK)
	local K = begin(MK, "Tower_E", 140, 140, 400, { seed = 55, tints = { "#6b5a4c", "#5b5f70", "#6a4f5e", "#4d6166", "#5a5078" }, glow = "warm", shop = 12 })
	slab(K, 140, 140)
	local PIER, DARKGLASS = "#c9b48c", "#1d2434"
	body(K, rect(124, 124), 0, 34, { col = "#a8a8a8", roof = "#7f7f7f", g = 1.6, lh = 4 })
	sides(K, 0, 0, 124, 124, "fkrl", function(w, s)
		neon(K, 0, 28, w + 2.6, 1.2, 1.8, "amb", "")
		if s == "f" then
			entrance(K, 0, 30, { h = 27, col = "amb", text = "THE MERIDIAN", th = 3.8, post = "#c9b48c" })
			for _, q in { -1, 1 } do
				K:at(CF(q * 40, 0, 0), function()
					shops(K, 38, { n = 2, pillar = "#8c7d63" })
					facade(K, 38, 15, 1, 12, { n = 4, wh = 8, punch = 6 })
				end)
			end
		else
			shops(K, w - 4, { n = 5, pillar = "#8c7d63", text = if s == "k" then 2 else nil })
			facade(K, w - 4, 15, 1, 12, { n = 12, wh = 8, punch = 6 })
		end
	end)
	-- one arm of the cross on the f/k or l/r sides; n window slots between piers
	local function mass(aw, ad, y0, y1, n)
		for q = 1, 2 do
			local w, d = if q == 1 then aw else ad, if q == 1 then ad else aw
			K:layer("paint"):color(hex("#c4c4c4")):box(0, y0, 0, w, y1 - y0, d, { top = hex("#7f7f7f") })
			sides(K, 0, 0, w, d, if q == 1 then "fk" else "lr", function(l)
				local fl = floor((y1 - y0 - 6) / 13.5)
				local fh = (y1 - y0 - 6) / fl
				local cw = (l - 5) / n
				for i = 1, n do
					K:at(CF(-l / 2 + 2.5 + (i - 0.5) * cw, 0, 0), function()
						facade(K, cw - 2.4, y0 + 1, fl, fh, { m = 0, n = 1, wh = fh - 2.6, g1 = DARKGLASS, g2 = "#31475c" })
					end)
				end
				K:layer(K.det)
				for i = 0, n do
					local mid = 1 - math.abs(i - n / 2) / (n / 2)
					bar(K, -l / 2 + 2.5 + i * cw, y0, 2.6, y1 - y0 + 3 + mid * 9, 2.4, PIER, "b")
				end
				K:layer("neon")
				for i = 0, n do
					if i % 2 == n % 2 or n < 4 then
						local mid = 1 - math.abs(i - n / 2) / (n / 2)
						bar(K, -l / 2 + 2.5 + i * cw, y1 - 26, 1, 27 + mid * 9, 2.9, N.amb, "b", 2.4)
					end
				end
				-- plain corner of the arm
				K:layer("paint")
				bar(K, 0, y1 - 3, l + 1.4, 3, 1.4, "#ffffff", "")
			end)
			sides(K, 0, 0, w, d, if q == 1 then "lr" else "fk", function(l)
				-- the short returns of the arm: one window column near each end
				local vw, fl = (ad - aw) / 2, floor((y1 - y0 - 6) / 13.5)
				for _, e in { -1, 1 } do
					K:at(CF(e * (ad + aw) / 4, 0, 0), function()
						facade(K, min(vw * 0.55, 8), y0 + 1, fl, (y1 - y0 - 6) / fl, { m = 0, n = 1, wh = 8, g1 = DARKGLASS, g2 = "#31475c" })
					end)
				end
				K:layer("paint")
				bar(K, 0, y1 - 3, l + 1.4, 3, 1.4, "#ffffff", "")
			end)
		end
	end
	mass(76, 110, 34, 150, 6)
	mass(60, 88, 150, 246, 5)
	mass(42, 66, 246, 316, 4)
	mass(26, 44, 316, 352, 3)
	-- crown: ziggurat with sunburst fins
	for i, c in { { 30, 352, 362 }, { 22, 362, 371 }, { 14, 371, 380 } } do
		K:layer("paint"):color(hex(if i == 2 then "#ffffff" else "#d8d8d8")):box(0, c[2], 0, c[1], c[3] - c[2], c[1], { top = hex("#8f8f8f") })
		K:layer("neon"):color(hex("amb")):box(0, c[3] - 2.6, 0, c[1] + 1.2, 1.3, c[1] + 1.2, { bottom = true })
	end
	for _, a in { 0, 90 } do
		K:at(ANG(0, rad(a), 0), function()
			for i = -2, 2 do
				if i ~= 0 or a == 0 then
					K:layer(K.det):color(hex(PIER)):box(i * 7, 350, 0, 1.6, 38 - math.abs(i) * 9, 1.6, { taper = 0.5 })
				end
			end
		end)
	end
	K:layer(K.det):color(hex("#e8dcbc")):cyl(0, 380, 0, 2.6, 18, 6, { r2 = 0.5 })
	K:layer("neon"):color(hex("amb")):cyl(0, 396, 0, 1, 6, 6, { r2 = 0.2 })
	-- roof gardens in the corners of the podium
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			planter(K, sx * 49, 34, sz * 49, 16, 16, 2, "#3a8f5c", "#b5a685")
			tree(K, sx * 49, 35.6, sz * 49, 1.4, if sx == sz then "#3f9a6a" else "#d98a3a")
		end
	end
	return K
end

-- A sail of curved glass in front of a tall blade wall that carries the name.
function T.Tower_F(MK)
	local K = begin(MK, "Tower_F", 140, 140, 360, { seed = 66, tints = { "#4a5468", "#43464f", "#3a5560", "#54496a" }, glow = "cool", shop = 7 })
	slab(K, 140, 140)
	local function curve(rx, rz, zb, zc, n)
		local t = { { -rx, zb } }
		for i = 0, n do
			local a = pi - pi * i / n
			table.insert(t, { cos(a) * rx, zc - sin(a) * rz })
		end
		table.insert(t, { rx, zb })
		return t
	end
	local P = curve(65, 60, 56, -4, 8)
	body(K, P, 0, 26, { col = "#a4a9b6", roof = "#7d828e", g = 1.2, lh = 3 })
	ring(K, P, 20.5, 1.5, 1.2, "cyan")
	local n = #P
	edges(K, P, function(w, i)
		if i >= 2 and i <= 9 and (i == 5 or i == 6) then
			K:layer("lit")
			pane(K, 0, 0.5, w - 2, 18.5, 0.5, "#58a6c2")
			K:layer(K.det)
			for q = -1, 1 do
				bar(K, q * w / 3.2, 0.4, 1, 19, 1.2, "#1b202c", "tb")
			end
			bar(K, 0, 9.6, w + 1, 1.6, 5, "#d5dbe6", "")
			neon(K, 0, 9.8, w + 1.4, 1.1, 5.5, "cyan", "", 5)
		elseif i == n then
			shops(K, w - 4, { n = 5, text = 2 })
		elseif w > 16 then
			shops(K, w - 1, { n = max(1, floor(w / 24)) })
		end
	end)
	K:at(CF(0, 0, -64), function()
		K:layer(K.det)
		bar(K, 0, 12, textWidth("VANTELLE", 4.4) + 5, 7, 1.4, "#151823", "")
		letters(K, "VANTELLE", 0, 13.3, 4.4, 1.8, "cyan")
	end)
	-- glass sail
	local S = curve(56, 48, 34, -4, 10)
	local fh, y0, fl = 13.6, 30, 20
	local y1 = y0 + fl * fh
	body(K, S, 26, y1 + 3, { col = "#8f95a4", roof = "#7d828e", g = 1, lh = 2, ph = 3 })
	edges(K, S, function(w, i)
		if i == #S then
			return
		end
		local cells = if i == 1 or i == #S - 1 then 4 else 2
		facade(K, w, y0, fl, fh, { m = 0.2, n = cells, wh = fh - 1.9, g1 = "#17324a", g2 = "#3f7f9c", slab = { 1.5, 1.7, "#a9b8c6", 3 }, run = 2 })
		K:layer(K.det)
		bar(K, -w / 2, y0, 0.9, y1 - y0, 1.1, "#8fa3b3", "tb")
	end)
	for f = 1, 3 do
		ring(K, S, y0 + f * 6 * fh - 0.8, 1.6, 1.9, if f % 2 == 1 then "cyan" else "vio")
	end
	ring(K, S, y1 - 1, 2, 1.6, "cyan")
	-- blade wall behind the sail
	local bw, bz, top = 126, 42, 352
	K:layer("paint"):color(hex("#ffffff")):box(0, 26, bz, bw, top - 26, 16, { top = hex("#8b8f9a") })
	sides(K, 0, bz, bw, 16, "fkrl", function(w, s)
		if s == "k" then
			facade(K, w, 32, 22, 13.6, { m = 8, n = 9, wh = 8.4, punch = 8.4, g1 = "#1b2a3e", g2 = "#35607a" })
			neon(K, -40, 30, 2, 316, 1, "vio", "")
			neon(K, 40, 30, 2, 316, 1, "vio", "")
			letters(K, "VANTELLE", 0, 335, 12, 0.8, "cyan")
		elseif s == "f" then
			letters(K, "VANTELLE", 0, 322, 20, 0.8, "cyan")
			for _, q in { -1, 1 } do
				K:layer(K.det)
				bar(K, q * 60, 30, 2.4, 290, 1, "#a9b8c6", "")
			end
		else
			neon(K, 0, 28, 3, top - 32, 1.2, "cyan", "")
			K:layer(K.det)
			for q = 0, 10 do
				bar(K, 0, 44 + q * 27, 12, 1.2, 0.8, "#5d6678", "")
			end
		end
		neon(K, 0, top - 4, w + 1.6, 2, 0.8, "vio", "")
	end)
	for i = 0, 4 do
		ac(K, -34 + i * 17, y1 + 3, 18 - (i % 2) * 8, 10, 6, 10, 1)
	end
	mast(K, 50, top, bz, 8, "red", 1.6)
	mast(K, -50, top, bz, 8, "red", 1.6)
	return K
end

-- Glass box hung inside a diagonal steel frame that comes down to the pavement as legs.
function T.Tower_G(MK)
	local K = begin(MK, "Tower_G", 140, 140, 330, { seed = 77, tints = { "#3f4757", "#4b4350", "#35505a", "#474d5e" }, glow = "warm", shop = 4 })
	slab(K, 140, 140)
	local STEEL = "#c8d0de"
	body(K, rect(88, 88), 0, 34, { col = "#8e93a1", g = 0.5, ph = 0.4 })
	sides(K, 0, 0, 88, 88, "fkrl", function(w, s)
		if s == "f" then
			entrance(K, 0, 32, { h = 24, col = "lime", text = "KINETIK", th = 4.6 })
			for _, q in { -1, 1 } do
				K:at(CF(q * 32, 0, 0), function()
					shops(K, 22, { n = 1 })
					facade(K, 22, 15, 1, 14, { n = 2, wh = 9 })
				end)
			end
		else
			shops(K, w - 2, { n = 4 })
			facade(K, w - 2, 15, 1, 14, { n = 8, wh = 9 })
		end
	end)
	body(K, rect(106, 106), 40, 306, { col = "#8e93a1", bottom = true, g = 1, roof = "#7d828e" })
	K:layer("paint"):color(hex("#5d6270")):box(0, 34, 0, 80, 6, 80, { skip = "t" })
	K:layer("neon"):color(hex("lime"))
	for _, q in { -1, 1 } do
		K:box(0, 39.4, q * 48, 98, 0.6, 2, { bottom = true, skip = "t" })
		K:box(q * 48, 39.4, 0, 2, 0.6, 94, { bottom = true, skip = "t" })
	end
	local R, H, base = 60, 66, 40
	sides(K, 0, 0, 106, 106, "fkrl", function(w)
		facade(K, w, 43, 19, 13.7, { m = 2, n = 10, wh = 10.6, g1 = "#1a2a3a", g2 = "#3a6a80", slab = { 0.9, 1.4, "#4b5468", 1 } })
	end)
	sides(K, 0, 0, R * 2, R * 2, "fkrl", function(w)
		local t, e = 4.4, w / 2 - 2
		for m = 0, 3 do
			local ya, yb = base + m * H, base + (m + 1) * H
			K:layer(K.det)
			beam(K, -e, ya, e, yb, t, 1.2, STEEL, -1.6)
			beam(K, -e, yb, e, ya, t, 1.2, STEEL, -1.6)
			-- inside faces stay unseen; a glowing core runs along each diagonal
			K:layer("neon")
			beam(K, -e, ya, e, yb, 1.1, 1.6, N.lime, 1.2)
			beam(K, -e, yb, e, ya, 1.1, 1.6, N.lime, 1.2)
			K:layer(K.det)
			bar(K, 0, (ya + yb) / 2 - 4.5, 9, 9, 2.4, "#eef1f6", "", -1.8)
			bar(K, 0, yb - 2.2, w, 4.4, 1.6, STEEL, "lr", -2.4)
		end
		K:layer(K.det)
		bar(K, 0, base - 2.2, w, 4.4, 1.6, STEEL, "lr", -2.4)
		-- legs: a V on every side
		K:layer("paint")
		beam(K, -e, base, -e * 0.62, 0, 4.4, 1.2, "#ffffff", -2.4)
		beam(K, e, base, e * 0.62, 0, 4.4, 1.2, "#ffffff", -2.4)
	end)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			K:layer("paint"):color(hex("#ffffff")):box(sx * (R - 1.6), 0, sz * (R - 1.6), 7, 318, 7, { top = hex("#ffffff") })
			K:layer("neon"):color(hex("cyan")):box(sx * (R - 1.6), 318, sz * (R - 1.6), 5, 5, 5, { taper = 0.5 })
		end
	end
	-- roof: helipad on a drum, machines
	K:layer("paint"):color(hex("#b4b9c6")):cyl(-16, 306, 10, 22, 10, 12, { top = hex("#8b8f9a") })
	heli(K, -16, 316, 10, 25, "cyan")
	ac(K, 34, 306, -26, 16, 7, 24, 2)
	ac(K, 34, 306, 12, 14, 6, 14, 1)
	tank(K, 34, 306, 36, 6, 9, "#6c7486")
	mast(K, 44, 306, 44, 20, "red", 1.6)
	return K
end

-- L-shaped apartments: balconies on every floor, a garden in the corner and another on the lower wing.
function T.Tower_H(MK)
	local K = begin(MK, "Tower_H", 140, 140, 300, { seed = 88, tints = { "#d9d4cc", "#8fb3b5", "#c7a08e", "#9aa0b8", "#b9b3a0", "#7f97a8" }, glow = "warm", shop = 13 })
	slab(K, 140, 140, "#5f636d")
	local WALL = "#ffffff"
	local L1, L2 = { 118, 44, 0, -40 }, { 44, 76, -37, 20 } -- w, d, x, z: front wing (tall) and side wing (lower)
	local h1, h2 = 286, 188
	-- shared base
	body(K, rect(126, 52, 0, -40), 0, 28, { col = "#9a9a9a", roof = "#8a8a8a", g = 1 })
	body(K, rect(52, 80, -37, 26), 0, 28, { col = "#9a9a9a", roof = "#8a8a8a", g = 1 })
	sides(K, 0, -40, 126, 52, "fkrl", function(w, s)
		if s == "f" then
			entrance(K, 0, 22, { h = 22, col = "cyan", text = "PALMERA", th = 4, out = 6 })
			for _, q in { -1, 1 } do
				K:at(CF(q * 39, 0, 0), function()
					shops(K, 46, { n = 2 })
					facade(K, 46, 15, 1, 9, { n = 4, wh = 5.6 })
				end)
			end
		elseif s == "k" then
			K:at(CF(-26, 0, 0), function()
				shops(K, 70, { n = 3 })
			end)
		else
			shops(K, w - 2, { n = 2 })
			facade(K, w - 2, 15, 1, 9, { n = 5, wh = 5.6 })
		end
		neon(K, 0, 24.6, w + 2, 1.2, 1.4, "cyan", "")
	end)
	sides(K, -37, 26, 52, 80, "krl", function(w, s)
		if s == "l" then
			shops(K, w - 2, { n = 3 })
		elseif s == "k" then
			service(K, -12, 14)
			service(K, 10, 14)
		else
			K:layer("lit")
			pane(K, 0, 0.6, w - 14, 9, 0.4, "#c98a3c")
			pane(K, 0, 15, w - 14, 8, 0.4, "#d6a256")
		end
		neon(K, 0, 24.6, w + 2, 1.2, 1.4, "cyan", "")
	end)
	body(K, rect(L1[1], L1[2], L1[3], L1[4]), 28, h1, { col = WALL, roof = "#8a8a8a", g = 0.8, lip = "#d8d8d8" })
	body(K, rect(L2[1], L2[2], L2[3], L2[4]), 28, h2, { col = "#e2e2e2", roof = "#8a8a8a", g = 0.8, lip = "#d8d8d8" })
	local fh = 14
	-- balconies: slab, glass front, on alternating bays
	local function flats(w, y0, floors, n, seedOff, skipLo)
		local cw = (w - 6) / n
		for f = 0, floors - 1 do
			local y = y0 + f * fh
			for i = 1, n do
				local x = -w / 2 + 3 + (i - 0.5) * cw
				if not (skipLo and x * skipLo > 0 and y < h2 + 4) then
					local on = K.rng:NextNumber() < 0.45
					K:layer(if on then "lit" else K.det)
					pane(K, x, y + 1, cw - 4, 9, 0.4, if on then glowColor(K) else "#24364a")
					if (i + floor(f / 3) + seedOff) % 3 ~= 0 then
						K:layer(K.det)
						bar(K, x, y - 0.4, cw - 1.2, 1.3, 5, "#f0f1f4", "")
						bar(K, x, y + 0.9, cw - 1.6, 3, 4.8, if (f + i) % 4 == 0 then "#3aa7a0" else "#4a7f95", "tb", 0)
					end
				end
			end
		end
	end
	local f1, f2 = floor((h1 - 34) / fh), floor((h2 - 34) / fh)
	sides(K, L1[3], L1[4], L1[1], L1[2], "fkrl", function(w, s)
		if s == "f" then
			flats(w, 33, f1, 7, 0)
		elseif s == "k" then
			flats(w, 33, f1, 7, 1, 1)
		else
			facade(K, w, 33, f1, fh, { m = 5, n = 3, wh = 8, punch = 7 })
			neon(K, if s == "r" then -w / 2 + 1.6 else w / 2 - 1.6, 30, 1.6, h1 - 34, 0.9, "cyan", "")
		end
	end)
	sides(K, L2[3], L2[4], L2[1], L2[2], "krl", function(w, s)
		if s == "k" then
			facade(K, w, 33, f2, fh, { m = 5, n = 3, wh = 8, punch = 7 })
		else
			flats(w, 33, f2, 4, if s == "l" then 2 else 0)
		end
	end)
	-- lower wing roof garden
	K:layer(K.det):color(hex("#5c9a40")):box(-37, h2, 26, 38, 0.8, 60)
	K:color(hex("#d9c7a4")):box(-37, h2, 26, 6, 1, 60)
	K:color(hex("#2fb6cf")):box(-26, h2, 40, 10, 1.4, 22)
	for i, p in { { -50, 6 }, { -50, 22 }, { -49, 38 }, { -50, 52 }, { -26, 6 }, { -25, 18 } } do
		tree(K, p[1], h2, p[2], 0.9 + (i % 3) * 0.15, if i % 3 == 0 then "#e07ab4" else "#519a3e", i)
	end
	K:layer("neon"):color(hex("amb")):box(-37, h2 + 3.2, 57, 40, 0.7, 0.7, { bottom = true })
	-- courtyard
	K:layer(K.det):color(hex("#5c9a40")):box(28, 0.4, 28, 62, 0.8, 62)
	K:color(hex("#cfc6b4")):box(28, 0.4, 28, 8, 1, 62):box(28, 0.4, 28, 62, 0.98, 8)
	K:color(hex("#dfe3ea")):cyl(28, 0.4, 28, 9, 1.8, 10, { top = hex("#35b3cc") })
	K:layer("neon"):color(hex("cyan")):cyl(28, 2, 28, 1.6, 4, 6, { r2 = 0.4 })
	for i, p in { { 8, 10 }, { 8, 46 }, { 48, 8 }, { 50, 46 }, { 28, 52 }, { 52, 28 } } do
		tree(K, p[1], 0.4, p[2], 1.2 + (i % 2) * 0.25, if i % 3 == 0 then "#e07ab4" else "#519a3e", i + 9)
	end
	-- penthouse and roof
	body(K, rect(70, 28, 10, -40), h1, h1 + 13, { col = "#d0d0d0", ph = 1.2, lh = 1.6, g = 2.4 })
	sides(K, 10, -40, 70, 28, "fkrl", function(w)
		strip(K, -w / 2 + 2, w / 2 - 2, h1 + 2, 8.6, 6, 0.4, "#2c4a63", { lit = 0.8 })
		neon(K, 0, h1 + 12.4, w + 5, 1.1, 2.8, "cyan", "")
	end)
	tank(K, -44, h1, -40, 6, 9)
	ac(K, -30, h1, -40, 10, 5, 12, 1)
	tree(K, 52, h1, -30, 0.9, "#519a3e")
	tree(K, 52, h1, -48, 0.8, "#e07ab4")
	return K
end

-- Hotel: a broad room slab, and a sign pylon in front of it with the name running down its full height.
function T.Tower_I(MK)
	local K = begin(MK, "Tower_I", 140, 140, 280, { seed = 99, tints = { "#5a4560", "#3f5562", "#5e4a4e", "#4a4f6a" }, glow = "pink", shop = 6 })
	slab(K, 140, 140)
	body(K, rect(126, 116, 0, 5), 0, 26, { col = "#a4a9b6", roof = "#7d828e", g = 1.4 })
	sides(K, 0, 5, 126, 116, "fkrl", function(w, s)
		if s == "f" then
			K:layer("lit")
			pane(K, 12, 0.6, 48, 9, 0.5, "#bf6a9c")
			pane(K, 12, 13, 48, 8.6, 0.5, "#c97fae")
			K:layer(K.det)
			for i = 0, 6 do
				bar(K, -12 + i * 8, 0.4, 1, 21, 1.2, "#1b202c", "tb")
			end
			K:at(CF(49, 0, 0), function()
				shops(K, 24, { n = 1 })
			end)
		else
			shops(K, w - 4, { n = 4, text = if s == "k" then 2 else nil })
			facade(K, w - 4, 14.5, 1, 9, { n = 10, wh = 6 })
		end
		neon(K, 0, 22, w + 2.6, 1.3, 1.8, "mag", "")
	end)
	-- porte-cochere
	K:layer("paint"):color(hex("#ffffff")):box(12, 11, -62, 54, 3, 18, { bottom = true })
	for _, x in { -12, 36 } do
		K:box(x, 0.4, -68, 3, 11, 3, { skip = "t" })
	end
	K:layer("neon"):color(hex("mag")):box(12, 11.8, -62.4, 55.6, 1.4, 18.4, { skip = "kt", bottom = true })
	K:color(hex("#d99a4a"))
	for i = 0, 5 do
		for j = 0, 1 do
			K:box(-8 + i * 8, 10.6, -66 + j * 7, 2, 0.5, 2, { bottom = true, skip = "t" })
		end
	end
	-- room slab
	local o = cham(108, 56, 8, 0, 24)
	local y0, fl, fh = 32, 16, 13
	local y1 = y0 + fl * fh + 4
	body(K, o, 26, y1, { col = "#c6cad4", roof = "#7d828e", g = 1.8, lh = 4 })
	edges(K, o, function(w)
		if w > 30 then
			local n = floor(w / 11.4)
			facade(K, w, y0, fl, fh, { m = 3, n = n, wh = 8, punch = 7.4, g1 = "#27233f", g2 = "#4b4a78" })
			K:layer(K.det)
			for f = 0, fl - 1 do
				bar(K, 0, y0 + f * fh + 0.6, w - 4, 1.7, 1.8, "#d8c7d6", "lr")
			end
		else
			neon(K, 0, y0, 2, y1 - y0 - 5, 1, "amb", "tb")
		end
	end)
	ring(K, o, y1 - 5.6, 1.5, 1.6, "mag")
	-- sign pylon
	local px, pz, pw, pd, ph = -40, -28, 24, 48, 266
	K:layer("paint"):color(hex("#7c8090")):box(px, 0, pz, pw, ph, pd, { top = hex("#8b8f9a") })
	sides(K, px, pz, pw, pd, "frl", function(_, s)
		local x = if s == "f" then 0 elseif s == "l" then 10 else -10 -- towards the street
		K:layer(K.det)
		bar(K, x, 26, 21, ph - 30, 0.8, "#171226", "")
		lettersDown(K, "HOTEL MIRAJE", x, ph - 10, 16, 20, 1.3, if s == "f" then "#ffffff" else "mag")
		K:layer("neon")
		bar(K, x + 10.4, 26, 1.4, ph - 30, 1.6, N.amb, "tb")
		bar(K, x - 10.4, 26, 1.4, ph - 30, 1.6, N.amb, "tb")
	end)
	for i = 0, 2 do
		K:layer("neon"):color(hex(if i == 1 then "amb" else "mag")):box(px, ph + i * 4.4, pz, pw - 3 - i * 6, 2, pd - 3 - i * 10, { bottom = true })
		K:layer("paint"):color(hex("#a4a9b6")):box(px, ph + 2 + i * 4.4, pz, pw - 5 - i * 6, 2.4, pd - 5 - i * 10)
	end
	-- rooftop bar behind three glowing arches
	body(K, rect(64, 34, 14, 26), y1, y1 + 14, { col = "#aeb3bf", g = 2.4, lh = 1.6, ph = 1 })
	sides(K, 14, 26, 64, 34, "fkrl", function(w)
		strip(K, -w / 2 + 2, w / 2 - 2, y1 + 2, 9.4, 6, 0.4, "#4b4a78", { lit = 0.85 })
	end)
	K:at(CF(14, y1 + 3, 1), function()
		for i, a in { { 0, 15, 27 }, { 20, 10, 18 }, { -20, 10, 18 } } do
			local r, top, last = a[2], a[3], nil
			local pts = { { a[1] - r, 0 } }
			for q = 0, 6 do
				local t = pi - pi * q / 6
				table.insert(pts, { a[1] + cos(t) * r, top - r + sin(t) * r })
			end
			table.insert(pts, { a[1] + r, 0 })
			K:layer("neon")
			for _, p in pts do
				if last then
					beam(K, last[1], last[2], p[1], p[2], 1.8, 1, N[if i == 1 then "mag" else "amb"], -1)
				end
				last = p
			end
		end
	end)
	ac(K, -36, y1, 34, 14, 6, 12, 1)
	ac(K, -36, y1, 16, 10, 5, 10, 1)
	for i = -1, 1 do
		tree(K, 14 + i * 20, 26, -40, 1.1, if i == 0 then "#e07ab4" else "#2f9c86")
	end
	return K
end

-- Dense hive of flats: five towers grown together, bay boxes, cages, coolers, pipes and a jungle of small signs.
function T.Tower_J(MK)
	local K = begin(MK, "Tower_J", 140, 140, 250, { seed = 101, tints = { "#7d9094", "#94806f", "#7f8c78", "#8c7c90", "#a08c6c", "#6f8698" }, glow = "warm", lit = 0.5, shop = 9 })
	local rng = K.rng
	slab(K, 140, 140, "#5a5e6a")
	body(K, rect(126, 126), 0, 26, { col = "#8f8f8f", roof = "#7a7a7a", g = 0.8, ph = 1.6 })
	sides(K, 0, 0, 126, 126, "fkrl", function(w, s)
		shops(K, w - 2, { n = 5, text = if s == "f" then nil elseif s == "k" then 3 else 2 })
		facade(K, w - 2, 15, 1, 9.6, { n = 10, wh = 5.6, punch = 8 })
	end)
	local BAY = { "#c65f4a", "#3f8f8c", "#d9a441", "#e6e1d6", "#5f7fae", "#b86a94" }
	local blocks = { -- w, d, x, z, top, shade, faces { side, from y }
		{ 54, 58, 31, -31, 218, "#ffffff", { f = 26, r = 26, k = 170, l = 150 } },
		{ 56, 54, -31, -33, 176, "#cfcfcf", { f = 26, l = 26 } },
		{ 52, 58, 33, 31, 160, "#dadada", { k = 26, r = 26 } },
		{ 58, 60, -29, 30, 240, "#e8e8e8", { k = 26, l = 26, f = 180, r = 164 } },
		{ 26, 122, 0, 0, 150, "#a8a8a8", { f = 26, k = 26 } },
	}
	local fh = 13.6
	for bi, b in blocks do
		local w, d, x, z, top = b[1], b[2], b[3], b[4], b[5]
		body(K, rect(w, d, x, z), 26, top, { col = b[6], lip = "#e0e0e0", roof = "#8a8a8a", g = 0.6, lh = 1.6, ph = 2 })
		for s, from in b[7] do
			sides(K, x, z, w, d, s, function(l)
				local n = floor((l - 3) / 12.6)
				local cw = (l - 3) / n
				for f = 0, floor((top - from - 5) / fh) - 1 do
					for i = 1, n do
						local cx, y = -l / 2 + 1.5 + (i - 0.5) * cw, from + 3 + f * fh
						local on, kind = rng:NextNumber() < K.amt, rng:NextNumber()
						local out = 0.4
						if kind < 0.1 then -- bay box
							K:layer(K.det)
							bar(K, cx, y - 1, cw - 1.4, 10, 3.2, BAY[rng:NextInteger(1, #BAY)], "")
							out = 3.5
						elseif kind < 0.31 then -- cooler under the window
							K:layer(K.det)
							bar(K, cx + (if kind < 0.21 then 2 else -2), y - 1.9, 4.2, 2.8, 2.6, "#c4c9d0", if y > 60 then "b" else "t")
						elseif kind < 0.42 then -- balcony cage
							K:layer(K.det)
							bar(K, cx, y - 1, cw - 2, 3.8, 3.4, BAY[rng:NextInteger(1, #BAY)], "")
						end
						K:layer(if on then "lit" else K.det)
						pane(K, cx, y + 1, cw - 4.6, 6.4, out, if on then glowColor(K) else "#26303e")
					end
				end
				K:layer(K.det) -- pipes
				bar(K, -l / 2 + 1, from, 1.2, top - from - 2, 1.6, "#59606c", "tb")
				bar(K, l / 2 - 1.6, from, 1.6, top - from - 6, 2, "#b0744c", "tb")
			end)
		end
		-- roof clutter
		if bi < 5 then
			tank(K, x + w / 4, top, z + d / 4, 5, 8, if bi % 2 == 0 then "#8a5b43" else "#5f7f8c")
			K:layer(K.det):color(hex(BAY[bi])):box(x - w / 5, top, z - d / 6, 16, 9, 14, { top = hex("#6d7280") })
			K:layer("lit"):panel("f", x - w / 5, top + 2, 6, 5, -(z - d / 6 - 7), 0.3, hex("#c98a3c"))
			if bi ~= 2 then
				ac(K, x + w / 5, top, z - d / 4, 7, 4, 7, 1)
			end
			mast(K, x - w / 3, top, z + d / 3, 14 + bi * 3, if bi % 2 == 0 then "red" else "cyan", 1)
		end
	end
	dish(K, -44, 240, 8, 6, 30)
	-- signs: blades and boards climbing the street corners
	local signs = {
		f = { { 43.8, 30, 34, "KAPSUL", "cyan" }, { 31, 34, 26, "NOODLE", "mag" }, { 18.3, 30, 40, "SAUNA", "amb" }, { -17.7, 32, 24, "BAR", "lime" }, { -44.2, 30, 44, "ORBITEL", "mag" } },
		l = { { -44.2, 32, 30, "KLINIK", "lime" } },
		r = { { 44.7, 32, 30, "ROOMS", "cyan" } },
		k = { { 42.7, 32, 28, "TEXTIL", "cyan" }, { -24.8, 30, 30, "REPAIR", "amb" } },
	}
	for s, list in signs do
		sides(K, 0, 0, 120, 120, s, function()
			for _, g in list do
				blade(K, g[1], g[2], 6.4, g[3], 1, g[4], g[5], "#1a1626", 4.4)
			end
		end)
	end
	sides(K, 0, 0, 119, 121, "f", function()
		screen(K, 33, 78, 30, 18, 4.6, "noodle", N.amb, 0.9)
		screen(K, -32, 96, 34, 14, 4.6, "cat", N.cyan, 0.9)
		K:layer(K.det)
		bar(K, 0, 128, 22, 14, 2.4, "#1a1626", "")
		K:layer("neon")
		frame(K, 0, 129, 20, 12, 0.8, 3, N.mag, 2.4)
		letters(K, "24H", 0, 131, 8, 3, "lime")
	end)
	sides(K, 0, 0, 122, 122, "r", function()
		screen(K, 31, 110, 24, 32, 4.6, "fish", N.cyan, 0.9)
	end)
	sides(K, 0, 0, 122, 122, "l", function()
		screen(K, -31, 118, 26, 32, 4.6, "robot", N.amb, 0.9)
	end)
	return K
end

-- Media tower: two sides are giant advert screens, a news ribbon runs round the waist, the name stands on the roof.
function T.Tower_K(MK)
	local K = begin(MK, "Tower_K", 140, 140, 230, { seed = 111, tints = { "#3a3f52", "#43464f", "#483a55", "#33505a" }, glow = "cool", shop = 3 })
	slab(K, 140, 140)
	body(K, cham(124, 120, 12, 0, 3), 0, 28, { col = "#a4a9b6", roof = "#7d828e", g = 1.2 })
	edges(K, cham(124, 120, 12, 0, 3), function(w, i)
		if i == 1 then
			entrance(K, 0, 40, { h = 22, col = "cyan", text = "VERAVISION", th = 4.4, glow = "#4c9fbe" })
			for _, q in { -1, 1 } do
				K:at(CF(q * 37, 0, 0), function()
					shops(K, 25, { n = 1 })
				end)
			end
		elseif w > 40 then
			shops(K, w - 4, { n = 4, text = if i == 5 then 2 else nil })
			facade(K, w - 4, 15, 1, 9.6, { n = 9, wh = 6 })
		else
			neon(K, 0, 0.4, 4, 24, 1, "mag", "b")
		end
	end)
	ring(K, cham(124, 120, 12, 0, 3), 24.4, 1.4, 1, "mag")
	local B, y1 = cham(106, 98, 10, 0, 5), 198
	body(K, B, 28, y1, { col = "#b4b9c6", roof = "#7d828e", g = 1.6, lh = 4 })
	-- waist ribbon
	ring(K, B, 34, 9, 2.4, "#0c2340")
	ring(K, B, 33, 0.9, 2.9, "cyan")
	ring(K, B, 43.2, 0.9, 2.9, "cyan")
	edges(K, B, function(w, i)
		if i == 1 then
			letters(K, "VERANO LIVE", 0, 35.6, 5.6, 3, "cyan")
			screen(K, 0, 54, 78, 126, 3, "cola", N.mag, 2.2)
		elseif i == 3 then
			letters(K, "TRAFFIC OK", 0, 35.6, 5.6, 3, "amb")
			screen(K, 0, 54, 70, 126, 3, "cat", N.cyan, 2.2)
		elseif i == 7 then
			letters(K, "ON AIR", 0, 35.6, 5.6, 3, "mag")
			screen(K, 14, 104, 44, 66, 2.6, "sunset", N.mag, 1.6)
			facade(K, w, 50, 4, 12.6, { m = 3, n = 7, wh = 8, slab = { 1.6, 1.4, "#6c7488" } })
			K:at(CF(-27, 0, 0), function()
				facade(K, 22, 100.4, 7, 12.6, { m = 1, n = 2, wh = 8, slab = { 1.6, 1.4, "#6c7488" } })
			end)
		elseif i == 5 then
			letters(K, "VERANO LIVE", 0, 35.6, 5.6, 3, "cyan")
			facade(K, w, 50, 11, 12.9, { m = 3, n = 9, wh = 8, slab = { 1.6, 1.4, "#6c7488" }, fins = { 3, 2.2, 1.6, "#8f98ab" } })
		else
			K:layer(K.det)
			pane(K, 0, 46, w - 3, y1 - 52, 0.4, "#20304a")
			neon(K, 0, 46, 2.4, y1 - 51, 1.6, if i == 2 or i == 6 then "cyan" else "mag", "")
		end
	end)
	-- name on the roof, on a scaffold
	local rw = textWidth("VERAVISION", 14)
	for _, s in { "f", "k" } do
		sides(K, 0, 5, 80, 62, s, function()
			K:layer(K.det)
			for i = -3, 3 do
				bar(K, i * rw / 6.4, y1, 1.4, 21, 0.6, "#8d95a5", "b", -0.8)
			end
			bar(K, 0, y1 + 3.6, rw + 5, 1.2, 0.8, "#8d95a5", "", -1)
			bar(K, 0, y1 + 20.4, rw + 5, 1.2, 0.8, "#8d95a5", "", -1)
			letters(K, "VERAVISION", 0, y1 + 5.4, 14, 1.4, if s == "f" then "mag" else "cyan")
		end)
	end
	K:layer("paint"):color(hex("#a4a9b6")):box(0, y1, 5, 40, 14, 34, { top = hex("#8b8f9a") })
	dish(K, -12, y1 + 14, 10, 8, 200)
	dish(K, 14, y1 + 14, 0, 6, 40)
	K:layer(K.det):color(hex("#d5dbe6")):box(2, y1 + 14, 10, 3, 16, 3, { taper = 0.4 })
	for i = 0, 2 do
		K:layer("neon"):color(hex("red")):cyl(2, y1 + 17 + i * 5, 10, 3.4 - i * 0.8, 0.9, 8, { bottom = true })
	end
	ac(K, 32, y1, 34, 12, 6, 12, 1)
	ac(K, -34, y1, 34, 12, 6, 12, 1)
	return K
end

-- Round tower: a neon ribbon winds up the drum to a saucer restaurant.
function T.Tower_L(MK)
	local K = begin(MK, "Tower_L", 140, 140, 200, { seed = 121, tints = { "#4a5468", "#5c4a66", "#365660", "#5f5048", "#b9bdc8" }, glow = "warm", shop = 11 })
	slab(K, 140, 140)
	local n, turn = 16, 0
	local P = ngon(66, 8, 0, 0, 0)
	body(K, P, 0, 24, { col = "#a4a9b6", roof = "#7d828e", g = 1.2 })
	ring(K, P, 18.6, 1.4, 1.2, "vio")
	edges(K, P, function(w, i)
		if i == 6 then
			entrance(K, 0, 28, { h = 17, col = "vio", text = "THE COIL", th = 4, ink = "white" })
		else
			shops(K, w - 3, { n = 2, text = if i % 2 == 1 then 2 else nil })
		end
	end)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			planter(K, sx * 61, 0.4, sz * 61, 11, 11, 2, "#2f9c86")
			tree(K, sx * 61, 2, sz * 61, 1.2, if sx * sz > 0 then "#e07ab4" else "#3fae8c")
		end
	end
	local R, y0, fl, fh = 49, 27, 10, 12.8
	local y1 = y0 + fl * fh
	local O = ngon(R, n, 0, 0, turn)
	K:layer("paint"):color(hex("#c6cad4")):prism(O, 24, y1 + 3, { top = hex("#7d828e") })
	edges(K, O, function(w, i, dir)
		facade(K, w, y0, fl, fh, { m = 0.6, n = 2, wh = 8.6, g1 = "#1e2a44", g2 = "#3a5f80", run = 2 })
		local rise = 104 / 20
		for turnNo = 0, 1 do
			local k = i - 1 + turnNo * n
			if k < 24 then
				local ya = y0 + 6 + k * rise
				if dir > 0 then
					K:layer("neon")
					beam(K, -w / 2 - 0.4, ya, w / 2 + 0.4, ya + rise, 3, 3, N.vio, 1)
				else
					K:layer("neon")
					beam(K, -w / 2 - 0.4, ya + rise, w / 2 + 0.4, ya, 3, 3, N.vio, 1)
				end
			end
		end
	end)
	for f = 0, fl do
		K:layer(K.det):color(hex("#b9c0cf")):prism(ngon(R + 2, n, 0, 0, turn), y0 + f * fh - 0.8, y0 + f * fh + 0.7, { noTop = false, bottom = true })
	end
	-- saucer
	K:layer("paint"):color(hex("#8f94a2")):cyl(0, y1 + 3, 0, 32, 8, n, { noTop = true })
	K:layer("neon"):color(hex("cyan")):cyl(0, y1 + 5, 0, 34, 2, n, { bottom = true })
	K:layer("paint"):color(hex("#e4e7ee")):cyl(0, y1 + 11, 0, 34, 7, n, { r2 = 64, noTop = true, bottom = true })
	K:color(hex("#ffffff")):cyl(0, y1 + 28, 0, 62, 5, n, { r2 = 40, top = hex("#8b8f9a") })
	K:layer("paint"):color(hex("#8f94a2")):cyl(0, y1 + 18, 0, 59, 10, n, { noTop = true })
	K:layer("neon"):color(hex("cyan")):cyl(0, y1 + 18, 0, 65, 1.6, n, { bottom = true })
	K:layer("neon"):color(hex("vio")):cyl(0, y1 + 27, 0, 63.4, 1.4, n, { bottom = true })
	edges(K, ngon(59, n, 0, 0, turn), function(w)
		strip(K, -w / 2 + 0.6, w / 2 - 0.6, y1 + 20, 6.6, 2, 0.5, "#3a5f80", { lit = 0.7 })
	end)
	K:layer("paint"):color(hex("#c6cad4")):cyl(0, y1 + 33, 0, 20, 5, 10, { r2 = 16, top = hex("#8b8f9a") })
	ac(K, 28, y1 + 33, 8, 7, 4, 7, 1)
	ac(K, -27, y1 + 33, -10, 7, 4, 7, 1)
	mast(K, 0, y1 + 38, 0, 10, "cyan", 2)
	return K
end

-- A box-shaped rod between two 3D points.
local function rod(K, a, b, t)
	K:at(CFrame.lookAt((a + b) / 2, b) * ANG(-pi / 2, 0, 0), function()
		local l = (b - a).Magnitude
		K:box(0, -l / 2, 0, t, l, t, { skip = "t" })
	end)
end

-- Mall with a round screen corner and a great portal; a twisting tower and a lens-shaped tower on its garden roof.
function T.Mega_A(MK)
	local K = begin(MK, "Mega_A", 290, 290, 500, { seed = 131, tints = { "#3c4560", "#43464f", "#4d3c59", "#2d4e56" }, glow = "cool", shop = 1 })
	slab(K, 290, 290)
	local P = { { -137, -95 }, { -97, -135 }, { 121, -135 }, { 137, -119 }, { 137, 135 }, { -137, 135 } }
	body(K, P, 0, 62, { col = "#a4a9b6", roof = "#787d89", g = 1.6, lh = 5 })
	ring(K, P, 55, 1.8, 1.6, "mag")
	edges(K, P, function(w, i)
		if i == 2 then
			-- portal: lit glass wall in three nested neon frames
			K:at(CF(-6, 0, 0), function()
				K:layer("paint")
				bar(K, 0, 0, 92, 72, 3, "#ffffff", "")
				K:layer("lit")
				pane(K, 0, 0.6, 60, 10, 3.5, "#bd9c72")
				pane(K, 0, 14, 60, 34, 3.5, "#6f9db0")
				K:layer(K.det)
				for q = -4, 4 do
					bar(K, q * 7.5, 0.4, 1, 48, 4.2, "#1b202c", "tb", 3)
				end
				for q = 0, 2 do
					bar(K, 0, 24 + q * 12, 60, 1, 4.2, "#1b202c", "lr", 3)
				end
				bar(K, 0, 11, 72, 2.4, 9, "#2a3040", "", 3)
				neon(K, 0, 11.4, 72.6, 1.6, 9.6, "mag", "", 9)
				K:layer("neon")
				for q, c in { "cyan", "vio", "mag" } do
					local hw, top = 31 + q * 4, 50 + q * 4
					bar(K, hw, 0.4, 1.7, top, 5.4 - q * 0.7, N[c], "b", 3)
					bar(K, -hw, 0.4, 1.7, top, 5.4 - q * 0.7, N[c], "b", 3)
					bar(K, 0, top, hw * 2 + 1.7, 1.7, 5.4 - q * 0.7, N[c], "", 3)
				end
				K:layer(K.det)
				bar(K, 0, 15, textWidth("PRISMA MALL", 7) + 6, 10, 8.4, "#151823", "", 6.6)
				letters(K, "PRISMA MALL", 0, 16.5, 7, 8.9, "white")
			end)
			K:at(CF(75, 0, 0), function()
				shops(K, 58, { n = 2 })
				screen(K, 0, 19, 50, 30, 2.4, "planet", N.cyan, 1.4)
			end)
			K:at(CF(-79, 0, 0), function()
				shops(K, 52, { n = 2 })
				screen(K, 0, 19, 44, 30, 2.4, "noodle", N.mag, 1.4)
			end)
		elseif i == 1 then
			return
		elseif w > 40 then
			shops(K, w - 8, { n = 7, text = 2 })
			if i == 5 then
				facade(K, w - 10, 16, 3, 13, { n = 16, wh = 7.6, slab = { 1.4, 1.4, "#6c7488" } })
			else
				for q = -1, 1, 2 do
					K:at(CF(q * w * 0.29, 0, 0), function()
						facade(K, w * 0.36, 16, 3, 13, { n = 8, wh = 7.6, slab = { 1.4, 1.4, "#6c7488" } })
					end)
				end
				screen(K, 0, 19, 44, 30, 2.4, if i == 4 then "fish" else "robot", if i == 4 then N.cyan else N.amb, 1.4)
			end
		else
			neon(K, 0, 0.4, 5, 54, 1.4, "cyan", "b")
		end
	end)
	-- round corner with a wrap-around screen
	local cx, cz, cr = -99, -97, 38
	K:layer("paint"):color(hex("#c6cad4")):cyl(cx, 0, cz, cr, 80, 16, { top = hex("#7d828e") })
	edges(K, ngon(cr, 16, cx, cz), function(w, i)
		if i >= 8 and i <= 14 then
			K:layer("lit")
			pane(K, 0, 2, w - 1, 9, 0.5, if i % 2 == 0 then "#bd9c72" else "#b487a2")
			K:layer(K.det)
			bar(K, 0, 11.6, w + 1.6, 1.6, 4, "#2a3040", "lr")
			neon(K, 0, 11.8, w + 1.7, 1.2, 4.4, "amb", "lr", 4)
		end
		K:layer("neon")
		local c = { "#8c1256", "#a81a50", "#c02a40", "#c4501c", "#c4501c", "#c02a40", "#a81a50", "#8c1256" }
		pane(K, 0, 20, w + 0.3, 44, 1, c[(i - 1) % 8 + 1])
	end)
	ring(K, ngon(cr, 16, cx, cz), 18, 2, 2.2, "cyan")
	ring(K, ngon(cr, 16, cx, cz), 64, 2, 2.2, "cyan")
	K:layer(K.det):color(hex("#1a1f2c")):cyl(cx, 66, cz, cr + 1.6, 12, 16, { noTop = true })
	ring(K, ngon(cr, 16, cx, cz), 78, 1.6, 2, "mag")
	K:at(CF(cx, 0, cz) * ANG(0, rad(45), 0) * CF(0, 0, -cr), function()
		pen(K, 0, 22, 30, 40, 1.6, 0.35).arc(0, 0.12, 0.4, 0.4, 12, "#ffc53a")
		local p = pen(K, 0, 22, 30, 40, 2.2, 0.35)
		p.poly({ { 0, 0.42 }, { -0.28, -0.12 }, { 0.28, -0.12 } }, "#ffffff")
		p.poly({ { 0, 0.28 }, { -0.17, -0.05 }, { 0.17, -0.05 } }, "#c02a40")
		letters(K, "PRISMA", 0, 24, 8, 2.8, "white")
	end)

	-- twisting tower
	local tx, tz, S = 66, 52, 84
	K:layer("paint"):color(hex("#8f94a2")):box(tx, 62, tz, 74, 10, 74, { skip = "t" })
	local segs, sh, yy = 13, 30, 70
	for s = 0, segs - 1 do
		local size = S - s * 1.4
		K:at(CF(tx, 0, tz) * ANG(0, rad(s * 5.2), 0), function()
			local y = yy + s * sh
			K:layer("paint"):color(hex(if s % 2 == 0 then "#c6cad4" else "#b2b7c3")):box(0, y, 0, size, sh, size, { bottom = true, top = hex("#8b8f9a") })
			sides(K, 0, 0, size, size, "fkrl", function(w)
				facade(K, w, y + 1.6, 2, 13.8, { m = 3, n = 6, wh = 10, run = 4, g1 = mix("#1a2a46", "#3f6f98", s / segs), g2 = mix("#1a2a46", "#3f6f98", (s + 1) / segs) })
				K:layer(K.det)
				bar(K, 0, y - 0.9, w + 1.4, 1.8, 0.9, "#8f9bb4", "lr")
				neon(K, w / 2 - 0.8, y + 0.9, 2, sh - 1.8, 0.8, if s % 2 == 0 then "cyan" else "vio", "tb")
			end)
		end)
	end
	local ty = yy + segs * sh
	K:at(CF(tx, 0, tz) * ANG(0, rad((segs - 1) * 5.2), 0), function()
		local w = S - segs * 1.4
		for _, q in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			K:layer("paint"):color(hex("#ffffff")):box(q[1] * (w / 2 - 4), ty, q[2] * (w / 2 - 4), 5, 24, 5, { taper = 0.6 })
		end
		sides(K, 0, 0, w - 4, w - 4, "fkrl", function(l)
			neon(K, 0, ty + 18, l, 2.4, 0.8, "cyan", "", -1.6)
			neon(K, 0, ty + 10, l, 1.2, 0.8, "vio", "", -0.8)
		end)
		K:layer("paint"):color(hex("#c6cad4")):box(0, ty, 0, 34, 14, 34, { top = hex("#8b8f9a") })
		mast(K, 0, ty + 14, 0, 22, "red", 2.4)
		ac(K, -8, ty + 14, 10, 10, 4, 6, 1)
	end)

	-- lens tower
	local lx, lz, lh = -70, 52, 360
	local L = {}
	for i = 0, 5 do
		local a = -1 + 2 * i / 6
		table.insert(L, { lx + a * 56, lz - 34 * (1 - a * a) })
	end
	for i = 0, 5 do
		local a = 1 - 2 * i / 6
		table.insert(L, { lx + a * 56, lz + 34 * (1 - a * a) })
	end
	body(K, L, 62, lh - 14, { col = "#8f94a2", roof = "#7d828e", g = 1, lh = 3, ph = 14, t = 1.4 })
	edges(K, L, function(w)
		facade(K, w, 66, 20, 13.8, { m = 0.4, n = 2, wh = 11.4, g1 = "#1c3440", g2 = "#3a7a80", run = 2, slab = { 1.3, 1.4, "#a3b6bd", 4 } })
	end)
	for q = 0, 3 do
		ring(K, L, 66 + (q * 6 + 2) * 13.8 - 1, 1.8, 1.8, "mag")
	end
	for _, q in { -1, 1 } do
		K:layer("neon"):color(hex("mag")):box(lx + q * 57, 62, lz, 2, lh - 58, 2)
	end
	ac(K, lx, lh - 14, lz, 20, 6, 12, 2)
	ac(K, lx - 26, lh - 14, lz, 8, 5, 8, 1)
	-- bridge between them
	K:layer("paint"):color(hex("#ffffff")):box(-1, 196, 52, 40, 3, 16, { bottom = true, skip = "lr" }):box(-1, 208, 52, 40, 2, 16, { bottom = true, skip = "lr" })
	sides(K, -1, 52, 40, 14, "fk", function(w)
		strip(K, -w / 2, w / 2, 199, 9, 5, 0, "#3f6f98", { lit = 0.8 })
		neon(K, 0, 197, w, 1.2, 1.6, "cyan", "lr")
	end)

	-- roof garden
	local gy = 62
	K:layer(K.det):color(hex("#5c9a40")):box(20, gy, -54, 170, 0.9, 84)
	K:color(hex("#d8cdb6")):box(20, gy, -54, 170, 1.2, 9):box(-10, gy, -54, 9, 1.21, 84):box(66, gy, -54, 9, 1.21, 84)
	K:color(hex("#e6e9ef")):box(28, gy, -76, 46, 1.6, 22, { top = hex("#2fb6cf") })
	K:color(hex("#e6e9ef")):cyl(28, gy, -32, 12, 1.8, 10, { top = hex("#c9b58f") })
	ring(K, ngon(12, 10, 28, -32), gy + 9, 1, 0.4, "mag")
	K:layer(K.det):color(hex("#e6e9ef"))
	for _, p in ngon(11, 5, 28, -32) do
		K:box(p[1], gy, p[2], 1, 9, 1, { skip = "t" })
	end
	local seeds = { { -52, -30 }, { -30, -84 }, { -28, -36 }, { -4, -82 }, { -2, -26 }, { 56, -40 }, { 78, -84 }, { 80, -30 }, { 98, -74 }, { 100, -34 }, { -48, -66 } }
	for i, p in seeds do
		tree(K, p[1], gy, p[2], 1.35 + (i % 3) * 0.3, if i % 4 == 0 then "#e07ab4" elseif i % 4 == 2 then "#2f9c86" else "#519a3e", i)
	end
	ac(K, 116, gy, 116, 18, 8, 26, 2)
	ac(K, 116, gy, 78, 18, 8, 18, 1)
	ac(K, -118, gy, 110, 16, 8, 26, 1)
	return K
end

-- Stepped podium with a glass dome; a slab with an open sky lobby and a roof cut at a slant.
function T.Mega_B(MK)
	local K = begin(MK, "Mega_B", 290, 290, 420, { seed = 141, tints = { "#4d3c59", "#39425c", "#43464f", "#335058" }, glow = "pink", shop = 8 })
	slab(K, 290, 290)
	local P = cham(276, 272, 18)
	body(K, P, 0, 26, { col = "#a4a9b6", roof = "#787d89", g = 1.6 })
	ring(K, P, 20.6, 1.5, 1.6, "cyan")
	edges(K, P, function(w, i)
		if i == 1 then
			entrance(K, 0, 56, { h = 30, col = "cyan", text = "NIMBUS COURT", th = 5, glow = "#6f9db0" })
			for _, q in { -1, 1 } do
				K:at(CF(q * 76, 0, 0), function()
					shops(K, 78, { n = 3, text = 2 })
				end)
			end
		elseif w > 40 then
			shops(K, w - 6, { n = 7, text = 2 })
		else
			neon(K, 0, 0.4, 5, 20, 1.2, "mag", "b")
		end
	end)
	local Q = cham(236, 224, 14, 6, 14)
	body(K, Q, 26, 58, { col = "#8f94a2", roof = "#787d89", g = 1.4 })
	edges(K, Q, function(w, i)
		if i == 1 then
			for q, ad in { "eye", "sunset", "volt" } do
				screen(K, (2 - q) * 66, 31, 50, 21, 2.4, ad, if q == 2 then N.cyan else N.mag, 1.2)
			end
		elseif w > 40 then
			facade(K, w, 29, 2, 13, { m = 4, n = 14, wh = 8.4, slab = { 1.4, 1.4, "#6c7488" }, fins = { 2, 2, 1.4, "#8f98ab" } })
		end
	end)
	ring(K, Q, 53, 1.4, 1.5, "mag")
	for i = 0, 5 do
		local x = -110 + i * 44
		planter(K, x, 26, -117, 22, 7, 2.4, "#519a3e", "#c9cdd8")
		tree(K, x - 5, 28, -117, 1.1, if i % 2 == 0 then "#e07ab4" else "#519a3e", i + 40)
	end
	-- main slab: lower block, sky lobby, upper block with a slanted roof
	local sx, sz, sw, sd = 34, 36, 152, 78
	local function skin(y0, fl, fh, side, w, g1, g2)
		local long = side == "f" or side == "k"
		facade(K, w, y0, fl, fh, { m = 3, n = if long then 10 else 5, wh = fh - 3, g1 = g1, g2 = g2, run = 2, slab = { 1.8, 1.8, "#aeb6c8", 2 }, fins = { if long then 2 else 5, 1.8, 1.8, "#aeb6c8" } })
	end
	body(K, rect(sw, sd, sx, sz), 58, 196, { col = "#8f94a2", roof = "#7d828e", g = 1.2, ph = 2 })
	sides(K, sx, sz, sw, sd, "fkrl", function(w, s)
		skin(62, 9, 14.2, s, w, "#2a2444", "#464a7c")
	end)
	ring(K, rect(sw, sd, sx, sz), 190, 2, 2.2, "mag")
	-- sky lobby
	for i = -2, 2 do
		for _, q in { -1, 1 } do
			K:layer("paint"):color(hex("#ffffff")):cyl(sx + i * 34, 196, sz + q * 32, 3, 42, 6, { noTop = true })
		end
	end
	K:layer("lit"):color(hex("#bd9c72")):cyl(sx + 34, 196, sz, 12, 42, 10, { noTop = true })
	K:color(hex("#6f9db0")):cyl(sx - 34, 196, sz, 12, 42, 10, { noTop = true })
	for _, q in { -34, 34 } do
		for j = 0, 2 do
			K:layer("neon"):color(hex(if q < 0 then "cyan" else "mag")):cyl(sx + q, 204 + j * 12, sz, 12.6, 1.4, 10, { bottom = true })
		end
	end
	K:layer(K.det):color(hex("#5c9a40")):box(sx, 196, sz, sw - 8, 0.8, sd - 8)
	for i = 0, 4 do
		tree(K, sx - 60 + i * 30, 196, sz + (if i % 2 == 0 then -22 else 22), 1.3, if i % 2 == 0 then "#e07ab4" else "#519a3e", i + 60)
	end
	-- upper block: high on the +X side
	local u0, hi, lo = 238, 170, 92
	K:layer("paint"):color(hex("#5d6270"))
	K:quad(V(sx - sw / 2, u0, sz - sd / 2), V(sx + sw / 2, u0, sz - sd / 2), V(sx + sw / 2, u0, sz + sd / 2), V(sx - sw / 2, u0, sz + sd / 2))
	K:at(CF(sx, 0, sz) * ANG(0, rad(-90), 0), function() -- local front faces +X
		wedge(K, 0, 0, sd, sw, u0, hi, lo, "#c6cad4", "#6b7080")
		-- glowing strips and glass on the slanted roof
		local ang = math.atan2(hi - lo, sw)
		K:at(CF(0, u0 + (hi + lo) / 2, 0) * ANG(ang, 0, 0), function()
			local len = sqrt(sw * sw + (hi - lo) ^ 2)
			K:layer(K.det):color(hex("#2f4a74"))
			for q = -1, 1 do
				K:box(q * 22, 0, 0, 18, 0.7, len - 16)
			end
			K:layer("neon"):color(hex("mag"))
			for _, q in { -1, 1 } do
				K:box(q * (sd / 2 - 1), -1, 0, 2.6, 2.6, len + 1)
				K:box(q * 11, 0, 0, 1.4, 1, len - 16)
			end
		end)
	end)
	sides(K, sx, sz, sw - 6, sd - 6, "fkrl", function(w)
		neon(K, 0, u0 - 1.2, w, 1.4, 0, "cyan", "t", -2)
	end)
	local fh = 14.2
	sides(K, sx, sz, sw, sd, "fkrl", function(w, s)
		if s == "r" then
			skin(u0 + 3, 11, fh, s, w, "#464a7c", "#5a7cae")
			letters(K, "NIMBUS", 0, u0 + hi - 11.5, 9, 0.8, "cyan")
		elseif s == "l" then
			skin(u0 + 3, 5, fh, s, w, "#464a7c", "#5a7cae")
		else
			local full = floor((lo - 8) / fh)
			skin(u0 + 3, full, fh, s, w, "#464a7c", "#52609a")
			local dir = if s == "f" then 1 else -1 -- the high end is at local +x on the front
			for f = full, floor((hi - 8) / fh) - 1 do
				local y = u0 + 3 + f * fh
				local k = (y + fh + 3 - u0 - lo) / (hi - lo)
				local long = (1 - k) * w - 6
				if long > 10 then
					local e1 = dir * (w / 2 - 3)
					local e2 = e1 - dir * long
					strip(K, min(e1, e2), max(e1, e2), y + 1.5, fh - 3, max(1, floor(long / 12)), 0.5, "#5a7cae", { run = 2 })
				end
			end
		end
	end)
	mast(K, sx + 66, u0 + hi - 6, sz, 14, "red", 2)
	-- dome garden on the podium
	local dx, dz, r = -84, -58, 34
	K:layer("paint"):color(hex("#ffffff")):cyl(dx, 58, dz, r + 3, 4, 16, { top = hex("#7d828e") })
	local prev, py = r, 62
	for j = 1, 4 do
		local a = j / 4 * pi / 2
		local rr, yy = max(0.02, cos(a) * r), 62 + sin(a) * r
		local pts, up = ngon(prev, 12, dx, dz), ngon(rr, 12, dx, dz)
		for i = 1, 12 do
			local q = i % 12 + 1
			K:layer(if (i + j) % 3 == 0 then "lit" else K.det)
			local c = if (i + j) % 3 == 0 then hex("#8fae7a") else mix("#2f7a86", "#4aa6a8", j / 4)
			local A, B, C, D = V(pts[i][1], py, pts[i][2]), V(pts[q][1], py, pts[q][2]), V(up[q][1], yy, up[q][2]), V(up[i][1], yy, up[i][2])
			if j < 4 then
				K:quad(B, A, D, C, c)
			else
				K:tri(B, A, D, c)
			end
			if i % 2 == 0 then
				K:layer("neon"):color(hex("cyan"))
				rod(K, A, D, 1.1)
			end
		end
		prev, py = rr, yy
	end
	ring(K, ngon(r + 3, 16, dx, dz), 60, 1.2, 0.5, "mag")
	-- stepped terrace block behind the dome
	for i, b in { { 62, 92, 58, 88 }, { 50, 74, 88, 116 }, { 38, 56, 116, 142 } } do
		local o = rect(b[1], b[2], -80, 62)
		body(K, o, b[3], b[4], { col = if i == 2 then "#8f94a2" else "#c6cad4", roof = "#7d828e", g = 1, lh = 2, ph = 2 })
		sides(K, -80, 62, b[1], b[2], "fkrl", function(w)
			facade(K, w, b[3] + 1.5, 2, (b[4] - b[3] - 4) / 2, { m = 3, n = floor(w / 9), wh = 8, g1 = "#2a2444", g2 = "#464a7c", fins = { 1, 1.4, 1.2, "#aeb6c8" } })
		end)
		ring(K, o, b[4] - 1.8, 1.2, 1.4, "cyan")
	end
	ac(K, -80, 142, 62, 16, 6, 14, 2)
	tank(K, -72, 142, 80, 5, 7, "#6c7486")
	for _, p in { { -60, 58, 6 }, { 116, 58, -20 }, { 96, 58, -56 }, { 60, 58, -62 }, { 20, 58, -60 }, { 40, 58, -76 } } do
		tree(K, p[1], p[2], p[3], 1.4, if p[1] % 40 == 20 then "#e07ab4" else "#2f9c86", p[1] + 300)
	end
	K:layer(K.det):color(hex("#e6e9ef")):box(76, 58, -66, 34, 1.6, 18, { top = hex("#2fb6cf") })
	return K
end

-- Flatirons ---------------------------------------------------------------------------------------------------------

-- The lot: right angle at (-130, -130), the two sharp tips cut flat. Edges: 1 front leg, 2 +X tip, 3 avenue, 4 +Z tip, 5 left leg.
local LOT = { { -130, -130 }, { 106, -130 }, { 106, -106 }, { -106, 106 }, { -130, 106 } }
-- The same shape set back by t, its tips always cut flat (cut = how much of the tip goes).
local function flatOut(t, cut)
	cut = cut or 18
	local a, h = -130 + t, -t * sqrt(2)
	local e = h - a - cut
	return { { a, a }, { e, a }, { e, h - e }, { h - e, e }, { a, e } }
end
local function flatLot(K, col)
	K:layer("paint"):color(hex("#808080")):prism(inset(LOT, 0.2), -4, 0.4, { bottom = true })
	K:layer(K.det):color(hex(col or "#3a3f4b")):prism(LOT, -4, 0.6)
end
-- Sloping sides between two outlines with the same number of corners.
local function mansard(K, lo, hi, y0, y1, col, top)
	K:color(hex(col))
	local n, up = #lo, area(lo) > 0
	for i = 1, n do
		local j = i % n + 1
		local a, b = i, j
		if up then
			a, b = j, i
		end
		K:quad(V(lo[a][1], y0, lo[a][2]), V(lo[b][1], y0, lo[b][2]), V(hi[b][1], y1, hi[b][2]), V(hi[a][1], y1, hi[a][2]))
	end
	if top then
		K:prism(hi, y1 - 0.05, y1, { top = hex(top) })
	end
end

-- Classic flatiron in stone: arcade, piers, deep cornice, copper roof, a round turret on the square corner.
function T.Flat_A(MK)
	local K = begin(MK, "Flat_A", 260, 260, 170, { seed = 151, det = "trim", tints = { "#d8c3a0", "#b56c50", "#e4ddd0", "#6f9896", "#a65c6c", "#8f96a8" }, glow = "warm", shop = 0 })
	local STONE, IRON = "#efe7d6", "#2c3340"
	flatLot(K, "#8d8f96")
	local B0, B1, B2 = flatOut(7), flatOut(9), flatOut(19)
	body(K, B0, 0, 30, { col = "#a2a2a2", lip = "#dcdcdc", g = 1.6, lh = 2.4, ph = 0.6, roof = "#8a8a8a" })
	edges(K, B0, function(w, i)
		if i == 3 then
			entrance(K, 0, 40, { h = 26, col = "amb", text = "GRAND CORNER", th = 4, post = STONE })
			for _, q in { -1, 1 } do
				local l = w / 2 - 28
				K:at(CF(q * (24.5 + l / 2), 0, 0), function()
					shops(K, l, { n = 4, text = 2, pillar = "#cfc3a8" })
					facade(K, l, 15, 1, 12, { n = 9, wh = 7.6, punch = 7, g1 = "#22304a" })
				end)
			end
		elseif w > 40 then
			shops(K, w - 6, { n = 7, text = 2, pillar = "#cfc3a8" })
			facade(K, w - 6, 15, 1, 12, { n = 15, wh = 7.6, punch = 7, g1 = "#22304a" })
		else
			K:layer("lit")
			pane(K, 0, 0.6, w - 6, 10, 0.5, "#bd9c72")
			awning(K, 0, 14, w - 3, 4.4, 2, "#a83232", "#f2e8d4")
			K:layer(K.det)
			bar(K, 0, 0.5, 1, 10, 1, IRON, "tb")
		end
	end)
	-- main floors
	local y0, fl, fh = 32, 7, 13.4
	local y1 = y0 + fl * fh + 3
	body(K, B1, 30, y1, { col = "#ffffff", lip = "#e2e2e2", g = 3.4, lh = 3, ph = 1.6, roof = "#8a8a8a" })
	edges(K, B1, function(w, i)
		local n = max(2, floor(w / 12.5))
		if n % 2 == 1 and w > 40 then
			n += 1
		end
		facade(K, w, y0, fl, fh, { m = 3, n = n, wh = 8.8, punch = 6.6, g1 = "#22304a", g2 = "#31506e", fins = { if w > 40 then 2 else n, 1.7, 2.6, STONE, 2 } })
		K:layer(K.det)
		bar(K, 0, y0 + fh - 1.2, w + 2, 1.6, 2.3, STONE, "lr")
		bar(K, 0, y1 - 6.4, w + 3, 2, 2.8, STONE, "lr")
		if i == 3 then -- the avenue: a tall name sign in the middle
			K:layer(K.det)
			bar(K, 0, 44, 46, 74, 3.4, "#1c2030", "")
			K:layer("neon")
			frame(K, 0, 45.4, 43, 71, 1.4, 4.2, N.amb, 3.4)
			ADS.sunset(pen(K, 0, 45.4, 43, 71, 3.7, 0.3))
		elseif i == 2 or i == 4 then
			blade(K, 0, 40, 7, 62, 1.4, "CORNER", "mag", "#1c2030", 5)
		end
	end)
	ring(K, B1, y1 - 3.9, 0.9, 3, "amb")
	-- attic and copper roof
	K:layer("paint"):color(hex("#e6e6e6")):prism(B2, y1, y1 + 13, { noTop = true })
	edges(K, B2, function(w)
		local n = max(1, floor(w / 13))
		punch(K, -w / 2 + 2, w / 2 - 2, y1 + 3, 7, n, 8, 0.4, hex("#31506e"), { lit = 0.6 })
	end)
	K:layer(K.det)
	local E, R = flatOut(17), flatOut(29)
	mansard(K, B2, E, y1 + 12.4, y1 + 12.5, "#2f6d66")
	mansard(K, E, E, y1 + 12.5, y1 + 14, "#3f8a80")
	K:layer("paint"):color(hex("#e6e6e6")):prism(R, y1 + 13, y1 + 23.9, { top = hex("#7a7a7a") })
	K:layer(K.det)
	mansard(K, E, R, y1 + 14, y1 + 24, "#4a9c90")
	band(K, R, y1 + 22.8, 1.6, 0.9, "amb")
	-- turret on the square corner
	local tx, tz = -112, -112
	K:layer("paint"):color(hex("#f2f2f2")):cyl(tx, 0, tz, 15, y1 + 20, 10, { top = hex("#8a8a8a") })
	edges(K, ngon(15, 10, tx, tz), function(w, i)
		if i >= 4 and i <= 9 then
			facade(K, w, y0, fl + 1, fh, { m = 0, n = 1, wh = 9, punch = 5.4, g1 = "#22304a", g2 = "#31506e" })
			K:layer("lit")
			pane(K, 0, 1, w - 2, 12, 0.5, "#bd9c72")
		end
	end)
	for _, y in { 27, 45, y1 - 4, y1 + 17 } do
		K:layer(K.det):color(hex(STONE)):cyl(tx, y, tz, 16.6, 2.6, 10, { bottom = true })
	end
	K:layer(K.det):color(hex("#4a9c90")):cyl(tx, y1 + 19.6, tz, 16, 8, 10, { r2 = 11 })
	K:color(hex("#4a9c90")):cyl(tx, y1 + 27.6, tz, 11, 9, 10, { r2 = 1.2 })
	ring(K, ngon(16.4, 10, tx, tz), y1 + 14.6, 1.4, 0, "amb")
	K:layer("neon"):color(hex("amb")):box(tx, y1 + 36, tz, 1.4, 7, 1.4, { taper = 0.3 })
	-- roof
	local ry = y1 + 24
	ac(K, -60, ry, -40, 18, 6, 10, 2)
	ac(K, -30, ry, -70, 12, 6, 12, 1)
	tank(K, -72, ry, -76, 7, 10)
	tank(K, -84, ry, 18, 6, 9)
	K:layer(K.det):color(hex("#b5a98e")):box(20, ry, -84, 16, 9, 14, { top = hex("#6d7280") })
	mast(K, 20, ry + 9, -84, 10, "red", 1.2)
	return K
end

-- Modern flatiron: a glass wedge drawn with speed lines, screens along the avenue, a second wedge on top.
function T.Flat_B(MK)
	local K = begin(MK, "Flat_B", 260, 260, 250, { seed = 161, tints = DARK, glow = "cool", shop = 7 })
	flatLot(K)
	local B0, B1, B2 = flatOut(6), flatOut(10), flatOut(36)
	body(K, B0, 0, 28, { col = "#a4a9b6", g = 1.6, roof = "#787d89", ph = 2 })
	ring(K, B0, 22, 1.5, 1.6, "cyan")
	edges(K, B0, function(w, i)
		if i == 3 then
			entrance(K, 0, 44, { h = 26, col = "cyan", text = "WEDGE ONE", th = 5, glow = "#6f9db0" })
			for _, q in { -1, 1 } do
				local l = w / 2 - 30
				K:at(CF(q * (26.5 + l / 2), 0, 0), function()
					shops(K, l, { n = 4, text = 2 })
				end)
			end
		elseif w > 40 then
			shops(K, w - 6, { n = 7, text = 2 })
		else
			K:layer("lit")
			pane(K, 0, 0.6, w - 5, 17, 0.5, "#6f9db0")
			K:layer(K.det)
			bar(K, 0, 0.5, 1, 17, 1, "#1b202c", "tb")
			bar(K, 0, 9.6, w, 1.6, 4, "#2a3040", "")
			neon(K, 0, 9.8, w + 0.6, 1.1, 4.5, "mag", "", 4)
		end
	end)
	local y0, fl, fh = 31, 10, 13.6
	local y1 = y0 + fl * fh + 2
	body(K, B1, 28, y1, { col = "#8f94a2", g = 1.8, lh = 4, ph = 3, roof = "#787d89" })
	edges(K, B1, function(w, i)
		local n = max(2, floor(w / 12))
		if i == 3 then
			facade(K, w, y0, 2, fh, { m = 1.5, n = n, wh = 9.6, run = 4, g1 = "#1b2538" })
			for q = -1, 1 do
				K:at(CF(q * (w / 2 - 14.5 + 2) * 1, 0, 0), function()
					if q ~= 0 then
						facade(K, 24, y0 + 2 * fh, fl - 2, fh, { m = 0, n = 2, wh = 9.6, g1 = "#1f2d44", g2 = "#2f5c78" })
					end
				end)
				screen(K, q * 74, 65, 64, 88, 3, ({ "fish", "planet", "cola" })[q + 2], if q == 0 then N.cyan else N.mag, 1.8)
			end
		else
			facade(K, w, y0, fl, fh, { m = 1.5, n = n, wh = 9.6, run = 4, g1 = "#1b2538", g2 = "#2f5c78", slab = { 1.6, 1.5, "#8f9bb4", 1 } })
			if w < 40 then
				K:layer(K.det)
				bar(K, 0, 52, 15, 96, 2.6, "#151823", "")
				lettersDown(K, "VERANO", 0, 145, 11.5, 15.4, 3, "mag")
				neon(K, 8, 52, 1.2, 96, 3.2, "cyan", "")
				neon(K, -8, 52, 1.2, 96, 3.2, "cyan", "")
			end
		end
	end)
	ring(K, B1, y0 + 2 * fh - 0.8, 1.7, 2, "mag")
	ring(K, B1, y1 - 7, 1.7, 2, "mag")
	-- upper wedge
	K:layer("paint"):color(hex("#5d6270")):prism(flatOut(44), y1, y1 + 8, { noTop = true })
	local u0 = y1 + 8
	local u1 = 238
	body(K, B2, u0, u1, { col = "#c6cad4", g = 1.4, lh = 3, ph = 6, roof = "#787d89", bottom = true })
	ring(K, inset(B2, 3), u0 - 1.2, 1.4, 0, "cyan")
	local ufl = floor((u1 - u0 - 6) / 13)
	local ufh = (u1 - u0 - 6) / ufl
	edges(K, B2, function(w)
		facade(K, w, u0 + 2, ufl, ufh, { m = 2, n = max(1, floor(w / 11)), wh = ufh - 2, g1 = "#1f3550", g2 = "#3a7296", fins = { 1, 2.2, 1.2, "#9fb0c4", 0 } })
	end)
	band(K, B2, u1 + 2.4, 2, 1.9, "cyan")
	heli(K, -62, u1, -62, 22, "mag")
	ac(K, -92, u1, -6, 12, 6, 16, 1)
	ac(K, -6, u1, -92, 16, 6, 12, 1)
	mast(K, 24, u1, -88, 12, "red", 1.8)
	-- terrace trees
	for i = 0, 5 do
		tree(K, -104 + i * 34, y1, -110, 1.2, if i % 2 == 0 then "#519a3e" else "#e07ab4", i + 80)
		tree(K, -110, y1, -76 + i * 30, 1.2, if i % 2 == 1 then "#519a3e" else "#2f9c86", i + 90)
	end
	return K
end

-- Mid-rises (140 x 100) ---------------------------------------------------------------------------------------------

-- Offices: white bands with rounded-off corners, a glass stair tower, a set-back top with a terrace.
function T.Mid_A(MK)
	local K = begin(MK, "Mid_A", 140, 100, 130, { seed = 201, det = "trim", tints = { "#e9e6df", "#dccba8", "#b9c6cc", "#8fb8b4", "#c98f74", "#a7abbd" }, glow = "cool", shop = 2 })
	slab(K, 140, 100, "#b0b0b0")
	local B = cham(122, 82, 9, 5, 0)
	K:layer("paint"):color(hex("#8f8f8f")):prism(inset(B, 3), 0, 20, { noTop = true })
	edges(K, inset(B, 3), function(w, i)
		if i == 1 then
			entrance(K, 14, 26, { h = 16, col = "cyan", th = 3.4, text = "LYRA", post = "#e8ebf0", out = 6 })
			K:at(CF(-28, 0, 0), function()
				shops(K, 40, { n = 2 })
			end)
			K:at(CF(42, 0, 0), function()
				shops(K, 18, { n = 1 })
			end)
		elseif w > 20 then
			if i == 5 then
				service(K, 30, 16)
				service(K, 10, 16)
				K:at(CF(-26, 0, 0), function()
					shops(K, 44, { n = 2 })
				end)
			else
				shops(K, w - 2, { n = 2 })
			end
		end
	end)
	local fl, fh, y0 = 6, 12.6, 18
	local y1 = y0 + fl * fh
	body(K, B, y0, y1 + 3, { col = "#9b9b9b", lip = "#ffffff", g = 1.8, lh = 4, ph = 3, bottom = true, roof = "#8e8e8e" })
	for f = 0, fl - 1 do
		K:layer("paint"):color(hex("#ffffff")):prism(inset(B, -1.8), y0 + f * fh, y0 + f * fh + 4.6, { bottom = f == 0 })
	end
	edges(K, B, function(w)
		facade(K, w, y0, fl, fh, { m = 0, n = max(1, floor(w / 10)), wh = 7.4, sill = 0.92, out = 0.4, g1 = "#1f2c40", g2 = "#335a74" })
	end)
	K:layer("neon"):color(hex("cyan")):prism(inset(B, -2.2), y0 + 0.6, y0 + 1.8, { bottom = true })
	-- glass stair tower on the corner towards the street
	local sx, sz = -56, -30
	K:layer("paint"):color(hex("#d2d2d2")):box(sx, 0, sz, 20, 118, 24, { top = hex("#8e8e8e") })
	sides(K, sx, sz, 20, 24, "fl", function(w)
		facade(K, w, 3, 8, 13.6, { m = 2.6, n = 1, wh = 11.8, lit = 0.7, g1 = "#2b4c68", g2 = "#3f7f9c" })
		neon(K, w / 2 - 1, 2, 1.3, 114, 0.7, "cyan", "")
		neon(K, -w / 2 + 1, 2, 1.3, 114, 0.7, "cyan", "")
	end)
	sides(K, sx, sz, 20, 24, "f", function()
		blade(K, 0, 74, 5, 34, 1, "LYRA", "cyan", "#16202e", 4.4)
	end)
	-- top block and terrace
	local O = rect(74, 48, 14, 10)
	body(K, O, y1 + 3, 124, { col = "#c8c8c8", lip = "#ffffff", g = 3, lh = 1.6, ph = 1.6, roof = "#8e8e8e" })
	sides(K, 14, 10, 74, 48, "fkrl", function(w)
		facade(K, w, y1 + 4, 2, 12.6, { m = 2, n = floor(w / 9), wh = 9, g1 = "#335a74", g2 = "#3f7090", fins = { 1, 1.4, 1.2, "#eef0f4" } })
	end)
	for i, x in { -34, -22, 58 } do
		tree(K, x, y1 + 3, if i == 2 then 28 else 10, 1, if i == 2 then "#e07ab4" else "#519a3e", i)
	end
	planter(K, 12, y1 + 3, -32, 60, 5, 2.4, "#519a3e")
	ac(K, 0, 124, 12, 16, 5, 12, 2)
	ac(K, 32, 124, 10, 10, 5, 10, 1)
	dish(K, 40, 124, 24, 4, 30)
	return K
end

-- Brick loft block: big factory windows between piers, fire escape, water tank and a sign on stilts.
function T.Mid_B(MK)
	local K = begin(MK, "Mid_B", 140, 100, 84, { seed = 202, det = "trim", tints = { "#b0593f", "#9c4a3c", "#c4875a", "#7f6a5e", "#d6c2a0", "#8a5060" }, glow = "warm", lit = 0.5, shop = 8 })
	slab(K, 140, 100, "#7f828b")
	local STONE, IRON = "#e6d8bd", "#2b2f38"
	local w0, d0, y1 = 126, 86, 62
	body(K, rect(w0, d0), 0, y1, { col = "#ffffff", lip = "#d0d0d0", g = 1.8, lh = 2.4, ph = 2.6, roof = "#7c7c7c" })
	sides(K, 0, 0, w0, d0, "fkrl", function(w, s)
		local n = if w > 100 then 6 else 4
		local cw = (w - 4) / n
		if s == "k" then
			service(K, 36, 15)
			service(K, 16, 15)
			K:at(CF(-31, 0, 0), function()
				shops(K, 60, { n = 3, pillar = "#8a7d68" })
			end)
		else
			shops(K, w - 4, { n = n, pillar = "#8a7d68" })
		end
		K:layer(K.det)
		bar(K, 0, 15.2, w + 1.4, 2, 1.6, STONE, "")
		for f = 0, 2 do
			local y = 19.4 + f * 13.6
			for i = 1, n do
				local x = -w / 2 + 2 + (i - 0.5) * cw
				local ww = cw - 6.4
				local on = K.rng:NextNumber() < K.amt
				local gc = if on then glowColor(K) else hex("#2a3a4c")
				K:layer(if on then "lit" else K.det)
				if f == 2 then -- arched heads on the top floor
					K:poly({ V(x + ww / 2, y, -0.5), V(x - ww / 2, y, -0.5), V(x - ww / 2, y + 7, -0.5), V(x - ww * 0.28, y + 9.8, -0.5), V(x + ww * 0.28, y + 9.8, -0.5), V(x + ww / 2, y + 7, -0.5) }, gc)
				else
					pane(K, x, y, ww, 9, 0.5, gc)
				end
				K:layer(K.det)
				bar(K, x, y, 0.8, 9, 1, IRON, "tb")
				bar(K, x, y + 4.4, ww, 0.8, 1, IRON, "lr")
				bar(K, x, y - 1.3, ww + 1.6, 1.3, 1.5, STONE, "")
			end
		end
		K:layer("paint")
		for i = 0, n do
			bar(K, -w / 2 + 2 + i * cw, 17, 3.4, y1 - 17, 1.7, "#e2e2e2", "tb")
		end
	end)
	-- fire escape on the right side
	sides(K, 0, 0, w0, d0, "l", function()
		K:layer(K.det)
		for f = 0, 2 do
			local y = 18 + f * 13.6
			bar(K, 0, y, 22, 0.8, 5.4, IRON, "", 1.7)
			bar(K, 0, y + 3, 22, 0.6, 5.4, IRON, "", 5)
			bar(K, 10.8, y, 0.5, 3.4, 5.4, IRON, "tb", 5)
			bar(K, -10.8, y, 0.5, 3.4, 5.4, IRON, "tb", 5)
			if f < 2 then
				beam(K, -8, y + 0.8, 8, y + 13.6, 1.2, 4.6, IRON, 3)
			end
		end
	end)
	-- roof: set-back studio, tank, sign
	body(K, rect(58, 40, -22, 14), y1, y1 + 14, { col = "#d0d0d0", roof = "#7c7c7c", g = 1.2, lh = 1.4, ph = 1 })
	sides(K, -22, 14, 58, 40, "fkrl", function(w)
		strip(K, -w / 2 + 3, w / 2 - 3, y1 + 3, 7.6, floor(w / 9), 0.4, "#2a3a4c", { lit = 0.7 })
		K:layer(K.det)
		for i = -1, 1 do
			bar(K, i * w / 5, y1 + 3, 0.9, 7.6, 1, IRON, "tb")
		end
	end)
	tank(K, 42, y1, 20, 7.5, 10, "#8a5b43")
	sides(K, 0, 0, 100, 76, "f", function()
		K:layer(K.det)
		for i = -3, 3 do
			bar(K, 14 + i * 9.6, y1, 1, 18, 0.6, IRON, "b", -0.6)
		end
		bar(K, 14, y1 + 4.6, 66, 1, 0.8, IRON, "", -0.8)
		bar(K, 14, y1 + 17, 66, 1, 0.8, IRON, "", -0.8)
		letters(K, "KILN LOFTS", 14, y1 + 6.4, 9.4, 1.4, "amb")
	end)
	ac(K, 44, y1, -8, 12, 5, 8, 1)
	tree(K, -40, y1, -28, 1.1, "#519a3e", 5)
	return K
end

-- Boutique hotel: two wings around a glowing recess, balconies, pool deck with parasols on the roof.
function T.Mid_C(MK)
	local K = begin(MK, "Mid_C", 140, 100, 110, { seed = 203, det = "trim", tints = { "#58a39f", "#ece6da", "#e0a08a", "#8e9fc4", "#d9bd86", "#b47a9c" }, glow = "pink", shop = 4 })
	slab(K, 140, 100, "#7f828b")
	body(K, rect(128, 88), 0, 18, { col = "#a0a0a0", lip = "#ffffff", roof = "#8c8c8c", g = 1.4, lh = 2, ph = 1.4 })
	sides(K, 0, 0, 128, 88, "fkrl", function(w, s)
		if s == "f" then
			entrance(K, 0, 26, { h = 15.4, col = "mag", th = 3, text = "CORALIA", post = "#f2eee6", out = 7 })
			for _, q in { -1, 1 } do
				K:at(CF(q * 39.5, 0, 0), function()
					shops(K, 45, { n = 2, pillar = "#e6e1d6" })
				end)
			end
		else
			shops(K, w - 4, { n = if s == "k" then 4 else 3, text = 2, pillar = "#e6e1d6" })
		end
	end)
	local y0, fl, fh = 20, 6, 12.4
	local y1 = y0 + fl * fh + 1.6
	local wing = { { -42, 0, 40, 80 }, { 42, 0, 40, 80 } }
	for _, b in wing do
		body(K, rect(b[3], b[4], b[1], b[2]), 18, y1, { col = "#ffffff", lip = "#ffffff", g = 1, lh = 2, ph = 2.4, roof = "#8c8c8c" })
		sides(K, b[1], b[2], b[3], b[4], "fkrl", function(w, s)
			if s == "f" or s == "k" then
				for f = 0, fl - 1 do
					local y = y0 + f * fh
					for q = -1, 1, 2 do
						local on = K.rng:NextNumber() < 0.5
						K:layer(if on then "lit" else K.det)
						pane(K, q * 9, y + 0.8, 11, 8.8, 0.4, if on then glowColor(K) else "#26364c")
						K:layer(K.det)
						bar(K, q * 9, y - 0.6, 15, 1.3, 5, "#f4f1ea", "")
						bar(K, q * 9, y + 0.7, 14.6, 3, 4.8, if (f + q) % 2 == 0 then "#3f8f9c" else "#357a8a", "tb")
					end
				end
				neon(K, 0, y0, 1.6, y1 - y0 - 3, 0.8, "mag", "")
			else
				facade(K, w, y0, fl, fh, { m = 5, n = 6, wh = 7.4, punch = 6.6, g1 = "#26364c", g2 = "#31506e" })
			end
		end)
	end
	-- recessed middle
	body(K, rect(46, 52, 0, 4), 18, y1 + 8, { col = "#bdbdbd", lip = "#ffffff", g = 1, lh = 2, ph = 2, roof = "#8c8c8c" })
	sides(K, 0, 4, 46, 52, "fk", function(w, s)
		facade(K, w, y0, fl, fh, { m = 3, n = 4, wh = 10, lit = 0.7, g1 = "#2c4660", g2 = "#3f7090", slab = { 1.2, 1.4, "#f4f1ea" } })
		if s == "f" then
			K:layer(K.det)
			bar(K, 0, 30, 13, 66, 3.6, "#2a1d3c", "")
			K:layer("neon")
			frame(K, 0, 31, 11.4, 64, 0.8, 4.2, N.mag, 3.6)
			lettersDown(K, "HOTEL", 0, 93, 9.6, 12.6, 4, "white")
		end
	end)
	-- roof decks
	for q, b in wing do
		K:layer(K.det):color(hex("#c79a68")):box(b[1], y1, 0, 34, 0.8, 72)
		if q == 1 then
			K:color(hex("#f2f4f7")):box(b[1], y1, -14, 18, 1.8, 34, { top = hex("#2fb6cf") })
		end
		for i = 0, 2 do
			local px, pz = b[1] + (if q == 1 then -13 else -8 + (i % 2) * 14), -24 + i * 18
			K:layer(K.det):color(hex("#e8e8ea")):box(px, y1, pz, 0.7, 7, 0.7, { skip = "t" })
			K:color(hex(if i % 2 == 0 then "#e8556d" else "#f2c14a")):cyl(px, y1 + 6.4, pz, 5, 2.2, 8, { r2 = 0.3, bottom = true })
		end
		tree(K, b[1] + 11, y1, 30, 0.9, "#519a3e", q)
	end
	ac(K, 0, y1 + 8, 12, 18, 5, 12, 2)
	K:layer("lit"):color(hex("#bd9c72"))
	for i = 0, 5 do -- string lights between the wings
		K:box(-42 + 2, y1 + 9 - math.abs(i - 2.5) * 0.4, -34 + i * 12, 30, 0.5, 0.5, { bottom = true })
	end
	return K
end

-- Data centre: ribbed blind boxes with cyan light slits, a wall of coolers and pipes on the roof.
function T.Mid_D(MK)
	local K = begin(MK, "Mid_D", 140, 100, 90, { seed = 204, det = "trim", tints = { "#5a6478", "#c9ced8", "#4b5a5e", "#6b5f78", "#8b8478" }, glow = "cool", shop = 14 })
	slab(K, 140, 100, "#b0b0b0")
	local A, C = rect(80, 86, -26, 0), rect(46, 72, 38, 5)
	body(K, A, 0, 70, { col = "#c8c8c8", lip = "#ffffff", g = 1.4, lh = 4, ph = 5, roof = "#8c8c8c" })
	body(K, C, 0, 48, { col = "#ffffff", lip = "#c0c0c0", g = 1, lh = 3, ph = 3, roof = "#8c8c8c" })
	sides(K, -26, 0, 80, 86, "fkrl", function(w, s)
		K:layer("paint")
		local n = 8
		for i = 0, n do -- ribs
			if not (s == "f" and (i == 3 or i == 4 or i == 5)) then
				bar(K, -w / 2 + 2 + i * (w - 4) / n, if s == "r" then 52 else 14, 2.6, if s == "r" then 14 else 52, 1.8, "#ffffff", "tb")
			end
		end
		K:layer(K.det)
		bar(K, 0, 12, w + 2, 2, 2.2, "#2b3140", "")
		if s ~= "r" then
			for i = 0, n - 1 do
				if not (s == "f" and (i >= 2 and i <= 5)) then
					local x = -w / 2 + 2 + (i + 0.5) * (w - 4) / n
					local hi = 20 + (i * 7 + #s * 5) % 26
					neon(K, x, 16, 1.2, hi, 0.7, if i % 3 == 1 then "vio" else "cyan", "")
					K:layer(K.det)
					pane(K, x, 18 + hi, 5, 62 - 18 - hi, 0.5, "#1d2433")
				end
			end
		end
		if s == "f" then
			entrance(K, 0, 22, { h = 22, col = "cyan", th = 3.4, text = "NODEWERK", post = "#dfe4ee", glow = "#6f9db0" })
			screen(K, 0, 32, 32, 28, 2.6, "robot", N.cyan, 1.2)
		elseif s == "k" then
			service(K, 20, 16)
			service(K, 0, 16)
			service(K, -20, 16)
		elseif s == "l" then
			for i = -1, 1 do
				K:layer(K.det)
				bar(K, i * 24, 0.4, 16, 9, 2, "#8d95a5", "b")
				bar(K, i * 24, 3, 13, 4.6, 2.4, "#2b3140", "")
			end
		end
	end)
	sides(K, 38, 5, 46, 72, "fkr", function(w, s)
		K:layer(K.det)
		for j = 0, 4 do -- big louvres
			bar(K, 0, 15 + j * 5.6, w - 6, 3.2, 1.8, "#3a4254", "")
		end
		if s == "f" then
			shops(K, w - 2, { n = 2 })
		else
			facade(K, w, 0.6, 1, 12, { m = 4, n = floor(w / 11), wh = 7, g1 = "#26364c" })
		end
		neon(K, 0, 13, w - 6, 1, 1.2, "cyan", "")
	end)
	band(K, A, 66.6, 1.4, 1.8, "cyan")
	-- roof plant
	for i = 0, 2 do
		for j = 0, 2 do
			K:layer(K.det):color(hex("#aeb6c4")):cyl(-48 + i * 22, 70, -24 + j * 24, 8, 9, 10, { r2 = 6.4, noTop = true })
			K:color(hex("#2b303c")):cyl(-48 + i * 22, 77, -24 + j * 24, 6.7, 0.4, 10)
		end
	end
	K:layer(K.det)
	for j = 0, 2 do
		K:color(hex("#3f8fb0")):box(-22, 72, -12 + j * 12, 70, 2, 2, { bottom = true })
	end
	ac(K, 36, 48, -10, 24, 8, 16, 2)
	ac(K, 36, 48, 14, 24, 8, 16, 2)
	ac(K, 36, 48, 32, 24, 5, 8, 2)
	K:layer(K.det):color(hex("#d5dbe6")):box(8, 70, 34, 5, 22, 5, { skip = "t", taper = 0.4 })
	for i = 0, 2 do
		K:layer("neon"):color(hex(if i == 1 then "vio" else "cyan")):cyl(8, 74 + i * 6, 34, 4.4 - i * 0.8, 1, 8, { bottom = true })
	end
	return K
end

-- Department store: round corner drum, tall white fins over show windows, a running canopy.
function T.Mid_E(MK)
	local K = begin(MK, "Mid_E", 140, 100, 76, { seed = 205, det = "trim", tints = { "#efeae0", "#d9b48c", "#7fa8a6", "#c77f73", "#6d6488", "#b8bcc8" }, glow = "warm", lit = 0.6, shop = 1 })
	slab(K, 140, 100, "#b0b0b0")
	local P = { { -34, -44 }, { 64, -44 }, { 64, 44 }, { -64, 44 }, { -64, -14 } }
	local y1 = 58
	body(K, P, 0, y1, { col = "#b8b8b8", lip = "#ffffff", g = 1.8, lh = 4, ph = 3, roof = "#8c8c8c" })
	edges(K, P, function(w, i)
		if i == 5 then
			return
		end
		local street = i ~= 3
		-- show windows with mannequin-coloured backdrops
		local n = floor(w / 19)
		local cw = (w - 4) / n
		for q = 1, n do
			local x = -w / 2 + 2 + (q - 0.5) * cw
			if street or q > 3 then
				K:layer("lit")
				pane(K, x, 1.6, cw - 3, 9.6, 0.5, if q % 2 == 0 then "#bd9c72" else "#b487a2")
				K:layer(K.det)
				bar(K, x, 0.4, cw - 2.4, 1.3, 1.2, "#2b3140", "b")
				for k = -1, 1, 2 do
					bar(K, x + k * 3.2, 1.7, 1.8, 5.4, 0.9, ({ "#e8556d", "#3f9c98", "#f2c14a", "#5b6fb8" })[(q * 2 + (k + 1) / 2 + floor(q / 2)) % 4 + 1], "b")
					bar(K, x + k * 3.2, 7.3, 1.2, 1.4, 0.9, "#f0d9c0", "")
				end
			else
				service(K, x, 14)
			end
			K:layer(K.det)
			bar(K, x - cw / 2, 0.4, 2.4, 12.6, 1.6, "#f0ece2", "tb")
		end
		K:layer(K.det)
		bar(K, 0, 13, w, 1.8, 5.4, "#2b3140", "")
		neon(K, 0, 13.3, w + 0.4, 1.1, 5.9, "mag", "", 5.4)
		-- fins over dark glass
		strip(K, -w / 2 + 2, w / 2 - 2, 18, 15, floor(w / 14), 0.4, "#26364c", { run = 2 })
		strip(K, -w / 2 + 2, w / 2 - 2, 36, 15, floor(w / 14), 0.4, "#31506e", { run = 2 })
		K:layer("paint")
		local m = floor(w / 6)
		for q = 0, m do
			bar(K, -w / 2 + 1 + q * (w - 2) / m, 16, 1.4, 39, 2.4, "#ffffff", "tb")
		end
	end)
	-- drum on the street corner (viewer's right)
	local cx, cz, r = -46, -26, 21
	K:layer("paint"):color(hex("#ffffff")):cyl(cx, 0, cz, r, 72, 14, { top = hex("#8c8c8c") })
	edges(K, ngon(r, 14, cx, cz), function(w, i)
		if i >= 6 and i <= 13 then
			K:layer("lit")
			pane(K, 0, 0.8, w - 1, 11, 0.5, "#bd9c72")
			K:layer(K.det)
			bar(K, 0, 13, w + 2.6, 1.8, 5, "#2b3140", "lr")
			neon(K, 0, 13.3, w + 2.8, 1.1, 5.4, "mag", "lr", 5)
		end
		for f = 0, 2 do
			local on = K.rng:NextNumber() < 0.6
			K:layer(if on then "lit" else K.det)
			pane(K, 0, 18 + f * 13, w - 1.6, 9.6, 0.5, if on then glowColor(K) else "#31506e")
		end
	end)
	ring(K, ngon(r, 14, cx, cz), 60, 1.4, 1, "mag")
	ring(K, ngon(r, 14, cx, cz), 69, 1.4, 1, "mag")
	K:layer(K.det):color(hex("#e8eaf0")):cyl(cx, 72, cz, 17, 2.4, 14, { top = hex("#8c93a2") })
	K:at(CF(cx, 0, cz) * ANG(0, rad(42), 0) * CF(0, 0, -r), function()
		blade(K, 0, 22, 6, 46, 0.6, "VELLORA", "mag", "#2a1d3c", 4.6)
	end)
	sides(K, 0, 0, 128, 88, "f", function()
		K:layer(K.det)
		bar(K, 22, 27, textWidth("VELLORA", 12) + 8, 18, 3.4, "#2a1d3c", "", 2)
		K:layer("neon")
		frame(K, 22, 28, textWidth("VELLORA", 12) + 5, 16, 0.8, 4, N.mag, 3.4)
		letters(K, "VELLORA", 22, 30, 12, 3.9, "white")
	end)
	sides(K, 0, 0, 128, 88, "r", function()
		screen(K, 6, 22, 34, 28, 3.4, "eye", N.mag, 1.2)
	end)
	-- roof: glass skylight, plant
	K:layer("paint"):color(hex("#e0e0e0")):box(16, y1, 0, 56, 4, 34, { top = hex("#8c8c8c") })
	K:layer(K.det)
	K:gable(16, y1 + 4, 0, 52, 11, 30, { soffit = hex("#dfe4ee"), gable = hex("#31506e"), inset = 0.6, thick = 0.6 })
	for i = 0, 4 do
		K:layer("lit")
		local x = -5 + i * 10.4
		for _, q in { -1, 1 } do
			local a, b, c, d = V(x + 4.2, y1 + 5.8, q * 13.6), V(x - 4.2, y1 + 5.8, q * 13.6), V(x - 4.2, y1 + 14.9, q * 1.2), V(x + 4.2, y1 + 14.9, q * 1.2)
			if q < 0 then
				K:quad(a, b, c, d, hex(if i % 2 == 0 then "#bd9c72" else "#6f9db0"))
			else
				K:quad(b, a, d, c, hex(if i % 2 == 0 then "#6f9db0" else "#bd9c72"))
			end
		end
	end
	ac(K, 52, y1, 30, 14, 6, 16, 1)
	ac(K, 52, y1, -26, 14, 6, 16, 1)
	ac(K, -40, y1, 26, 18, 6, 14, 2)
	return K
end

-- Medical lab: two white blocks joined by glass bridges, a big cross and a helipad.
function T.Mid_F(MK)
	local K = begin(MK, "Mid_F", 140, 100, 150, { seed = 206, det = "trim", tints = { "#f0f2f4", "#cfe3e2", "#dfd8ea", "#e6d9c4", "#b7c9d6" }, glow = "cool", lit = 0.5, shop = 14 })
	slab(K, 140, 100, "#b0b0b0")
	local TEAL = "#2b9c98"
	body(K, rect(128, 88), 0, 20, { col = "#a8a8a8", lip = "#ffffff", g = 1.2, lh = 2.4, ph = 1.4, roof = "#8c8c8c" })
	sides(K, 0, 0, 128, 88, "fkrl", function(w, s)
		if s == "f" then
			entrance(K, 0, 34, { h = 17, col = "cyan", th = 3.2, text = "HELIA LAB", post = "#f4f6f8", out = 8, glow = "#6f9db0" })
			for _, q in { -1, 1 } do
				K:at(CF(q * 42, 0, 0), function()
					strip(K, -19, 19, 3, 11, 5, 0.5, "#26425a")
					K:layer(K.det)
					for i = 0, 5 do
						bar(K, -19 + i * 7.6, 0.4, 1.4, 15, 1.4, "#eef1f5", "tb")
					end
				end)
			end
		elseif s == "k" then
			service(K, 30, 18)
			service(K, 6, 18)
			strip(K, -56, -8, 3, 11, 6, 0.5, "#26425a")
		else
			shops(K, w - 4, { n = 3, text = 2, pillar = "#eef1f5" })
		end
		neon(K, 0, 16, w + 2, 1, 1.4, "cyan", "")
	end)
	local fh = 13
	local hA, hB = 126, 92
	body(K, rect(56, 74, 32, 0), 20, hA, { col = "#ffffff", lip = "#ffffff", g = 1, lh = 2, ph = 3, roof = "#8c8c8c" })
	body(K, rect(48, 74, -36, 0), 20, hB, { col = "#ffffff", lip = "#ffffff", g = 1, lh = 2, ph = 3, roof = "#8c8c8c" })
	sides(K, 32, 0, 56, 74, "fkrl", function(w, s)
		local wide = s == "l" or s == "r"
		facade(K, w, 22, 8, 12.8, { m = if wide then 4 else 8, n = if wide then 6 else 4, wh = 7, g1 = "#26425a", g2 = "#3a7088" })
		K:layer(K.det)
		for f = 0, 7 do
			bar(K, 0, 22 + f * 12.8 - 0.6, w - 6, 1.6, 1.6, if f % 2 == 0 then TEAL else "#dfe6ea", "")
		end
		if not wide then
			bar(K, w / 2 - 3.6, 20, 7.2, hA - 23, 2.2, TEAL, "tb")
		end
	end)
	sides(K, -36, 0, 48, 74, "fkrl", function(w, s)
		if s == "f" then -- blind panel with the cross
			K:layer("paint")
			bar(K, 0, 26, w - 8, 60, 1.6, "#e4e4e4", "")
			K:layer(K.det)
			bar(K, 0, 34, 14, 42, 3, TEAL, "", 1.6)
			bar(K, 0, 48, 34, 14, 3, TEAL, "", 1.6)
			K:layer("neon")
			pane(K, 0, 36, 9, 38, 3.4, "#1fae9c")
			pane(K, 0, 50.6, 30, 9, 3.6, "#1fae9c")
		else
			facade(K, w, 22, 5, 13, { m = 4, n = if s == "k" then 4 else 7, wh = 7.6, punch = 7.4, g1 = "#26425a", g2 = "#3a7088" })
		end
	end)
	-- glass bridges in the gap
	for i = 0, 2 do
		local y = 34 + i * 20
		K:layer("paint"):color(hex("#ffffff")):box(-4, y, -8 + i * 8, 16, 2, 14, { bottom = true, skip = "lr" }):box(-4, y + 11, -8 + i * 8, 16, 1.6, 14, { bottom = true, skip = "lr" })
		sides(K, -4, -8 + i * 8, 16, 12, "fk", function(w)
			strip(K, -w / 2, w / 2, y + 2, 9, 2, 0, "#3a7088", { lit = 0.8 })
			neon(K, 0, y + 0.4, w, 1, 1.4, "cyan", "lr")
		end)
	end
	-- roofs
	K:layer("paint"):color(hex("#d8d8d8")):cyl(34, hA, 2, 20, 12, 12, { top = hex("#8c8c8c") })
	heli(K, 34, hA + 12, 2, 24, "cyan")
	K:layer(K.det):color(hex("#d8dce4")):box(12, hA, -26, 10, 20, 10, { top = hex("#8c93a2") })
	mast(K, 12, hA + 20, -26, 5, "red", 1)
	ac(K, -44, hB, 18, 18, 7, 22, 2)
	ac(K, -26, hB, -20, 12, 6, 12, 1)
	K:layer(K.det):color(hex("#dfe6ea"))
	for i = 0, 2 do
		K:cyl(-52 + i * 7, hB, -22, 2, 14, 8, { top = hex("#2b303c") })
	end
	K:layer("lit")
	K:color(hex("#8fae7a")):gable(-24, hB, 14, 12, 7, 34, { yaw = 0, soffit = hex("#8fae7a"), gable = hex("#8fae7a") })
	return K
end

-- Street pieces -----------------------------------------------------------------------------------------------------

-- Open car park: four decks with a real ramp stacked on the left side, a stair pylon with a big neon P.
function T.ParkingDeck(MK)
	local K = begin(MK, "ParkingDeck", 140, 140, 56, { seed = 301, det = "trim", tints = { "#c3c7d0", "#a9a294", "#8f9fae", "#b3a3b0" }, glow = "warm" })
	slab(K, 140, 140, "#5a5e6a")
	local function floorPart(x0, x1, z0, z1, y)
		K:layer("paint"):color(hex("#c9c9c9")):box((x0 + x1) / 2, y - 1.8, (z0 + z1) / 2, x1 - x0, 1.8, z1 - z0, { bottom = true, top = hex("#8c8c8c") })
	end
	for l = 1, 3 do
		local y = l * 14
		floorPart(-38, 66, -66, 66, y)
		floorPart(-66, -38, -66, -44, y)
		floorPart(-66, -38, 44, 66, y)
		floorPart(-66, -63, -44, 44, y)
		local rise, run = if l == 1 then 13.6 else 14, 88
		K:at(CF(-50.5, y - rise / 2, 0) * ANG(math.atan2(rise, run), 0, 0), function()
			K:layer("paint"):color(hex("#b5b5b5")):box(0, -1.6, 0, 25, 1.6, sqrt(rise * rise + run * run) + 1, { bottom = true, top = hex("#7f7f7f") })
			K:layer(K.det)
			for i = -2, 2 do -- arrows on the ramp
				K:quad(V(-1, 0.3, i * 16 + 4), V(1, 0.3, i * 16 + 4), V(1, 0.3, i * 16 - 1), V(-1, 0.3, i * 16 - 1), hex("#f0b53a"))
				K:tri(V(-3, 0.3, i * 16 - 1), V(3, 0.3, i * 16 - 1), V(0, 0.3, i * 16 - 5), hex("#f0b53a"))
			end
		end)
		-- guard walls
		sides(K, 0, 0, 132, 132, "fkrl", function(w)
			K:layer("paint")
			bar(K, 0, y - 3, w + 2, 7, 1, "#ffffff", "K", -1)
			K:layer(K.det)
			pane(K, 0, y - 3, w, 7, -1.4, "#ffffff")
			neon(K, 0, y - 2.2, w + 2.8, 1.1, 1.5, ({ "cyan", "vio", "mag" })[l], "")
		end)
		K:layer("paint") -- wall between ramp and deck
		K:color(hex("#e6e6e6")):box(-37.4, y, 0, 1.2, 3.6, 87)
		-- light tubes under the deck
		K:layer("lit"):color(hex("#bd9c72"))
		for i = 0, 2 do
			K:box(-16 + i * 33, y - 2.5, 0, 1.6, 0.6, 108, { bottom = true, skip = "tfk" })
		end
	end
	-- parking bays
	K:layer(K.det)
	for l = 0, 3 do
		local y = if l == 0 then 0.85 else l * 14 + 0.25
		if l == 0 or l == 3 then
			for _, z in { -55, -8, 8, 55 } do
				for i = 0, 9 do
					local x = -28 + i * 9.6
					if not (l == 0 and math.abs(z) > 50 and i < 5) then
						K:quad(V(x - 0.35, y, z + 8), V(x + 0.35, y, z + 8), V(x + 0.35, y, z - 8), V(x - 0.35, y, z - 8), hex("#f2f4f7"))
					end
				end
			end
		end
	end
	-- columns
	for _, x in { -36, -3, 31, 64 } do
		for _, z in { -64, -22, 22, 64 } do
			K:layer("paint"):color(hex("#d9d9d9")):box(x, 0, z, 3, 41, 3, { skip = "t" })
			K:layer(K.det):color(hex("#f0b53a")):box(x, 0.4, z, 3.5, 3.4, 3.5)
		end
	end
	for _, z in { -64, 64 } do
		K:layer("paint"):color(hex("#d9d9d9")):box(-64, 0, z, 3, 41, 3, { skip = "t" })
	end
	-- ground floor edges: low walls, open lanes in the middle of front and back
	sides(K, 0, 0, 132, 132, "fkrl", function(w, s)
		local open = s == "f" or s == "k"
		for _, q in { -1, 1 } do
			local l = if open then w / 2 - 22 else w / 2
			local x = if open then q * (22 + l / 2) else q * w / 4
			if not (s == "f" and q == 1) then
				K:layer("paint")
				bar(K, x, 0, l, 4.4, 0.6, "#ffffff", "K", -1)
				K:layer(K.det)
				bar(K, x, 4.4, l, 1.2, 1, "#5c9a40", "", -1.4)
			end
		end
		-- coloured fins in front of the open decks
		local cols = { "#2f8f9c", "#7a4fb0", "#d0508c", "#e8973a" }
		K:layer(K.det)
		local n = 26
		for i = 0, n do
			local x = -w / 2 + 3 + i * (w - 6) / n
			if s ~= "f" or (x < 34 and (i % 9 < 5)) then
				if i % 3 ~= 2 then
					bar(K, x, 12, 1.6, 33 - (i * 5) % 9, 3, cols[floor(i / 7) % 4 + 1], "b", 1)
				end
			end
		end
		if open then
			K:layer(K.det)
			bar(K, 0, 9.2, 46, 4.4, 2.6, "#171b28", "")
			letters(K, if s == "f" then "PARK 24H" else "EXIT", 0, 10, 2.8, 3, "lime")
			neon(K, 0, 8.7, 47, 0.7, 3.1, "lime", "")
			bar(K:layer("paint"), 0, 0, 4, 1, 0, "#ffffff", "K", -14)
			K:layer(K.det)
			bar(K, 0, 1, 3, 6, -3, "#e8973a", "K", -8)
			for _, q in { -1, 1 } do
				bar(K, q * 11.5, 3.4, 18, 0.7, -4.6, if q < 0 then "#e6455a" else "#f2f4f7", "K", -5.2)
			end
		end
	end)
	-- stair pylon with the P
	local px, pz = 55, -57
	K:layer("paint"):color(hex("#ffffff")):box(px, 0, pz, 22, 53, 20, { top = hex("#8c8c8c") })
	K:layer("neon"):color(hex("cyan")):box(px, 53, pz, 22.8, 1.4, 20.8, { bottom = true })
	K:layer("paint"):color(hex("#c9c9c9")):box(px, 54.4, pz, 20, 1.6, 18, { top = hex("#8c8c8c") })
	sides(K, px, pz, 22, 20, "frkl", function(w, s)
		if s == "f" or s == "r" then
			K:layer(K.det)
			bar(K, 0, 26, 18, 24, 1.4, "#123a8c", "")
			K:layer("neon")
			frame(K, 0, 27, 16, 22, 1, 2, N.cyan, 1.4)
			letters(K, "P", 0, 29, 18, 2, "white")
			K:layer("lit")
			pane(K, 0, 0.8, 7, 8.4, 0.4, "#bd9c72")
			K:layer(K.det)
			bar(K, 0, 9.4, 10, 1, 3, "#2b3140", "")
		else
			facade(K, w, 15, 3, 12, { m = 5, n = 1, wh = 8, lit = 0.8, g1 = "#26425a" })
		end
	end)
	return K
end

-- Advert totems and signs ------------------------------------------------------------------------------------------

-- Standing screen in a chevron frame, pictures on both faces.
function T.Holo_A(MK)
	local K = begin(MK, "Holo_A", 30, 10, 40, { det = "trim", collide = { trim = "box" } })
	K.collide = { trim = "none", paint = "hull" }
	K:layer("paint"):color(hex("#2b3040")):box(0, 0, 0, 18, 3, 8, { taper = { 0.92, 0.8 } })
	K:box(0, 3, 0, 6, 5, 4)
	K:layer("trim"):color(hex("#1a1e2a")):box(0, 7, 0, 25, 29, 2.6, { bottom = true })
	K:layer("neon"):color(hex("mag")):box(0, 3, 0, 18.4, 0.7, 7.4, { bottom = true })
	sides(K, 0, 0, 25, 2.6, "fk", function(_, s)
		K:layer("neon")
		frame(K, 0, 8.4, 22, 26.2, 0.9, 0.7, if s == "f" then N.mag else N.cyan)
		ADS[if s == "f" then "cat" else "volt"](pen(K, 0, 8.4, 22, 26.2, 0.3, 0.12))
	end)
	for _, q in { -1, 1 } do
		K:layer("neon"):color(hex("cyan"))
		K:box(q * 13.6, 9, 0, 0.9, 25, 0.9, { bottom = true })
		K:layer("trim"):color(hex("#c9cfdc")):box(q * 13, 5, 0, 1.8, 3, 3.4, { bottom = true }):box(q * 13, 34.6, 0, 1.8, 3, 3.4, { bottom = true })
	end
	K:layer("trim"):color(hex("#c9cfdc")):box(0, 36, 0, 14, 1.6, 3.4)
	K:layer("neon"):color(hex("mag")):box(0, 37.6, 0, 9, 0.8, 1.4):box(0, 38.4, 0, 1, 1.8, 1, { taper = 0.4 })
	return K
end

-- Stacked plates on a mast: three pictures of different sizes and a glowing ring.
function T.Holo_B(MK)
	local K = begin(MK, "Holo_B", 30, 10, 40, { det = "trim" })
	K.collide = { trim = "none", paint = "hull" }
	K:layer("paint"):color(hex("#2b3040")):cyl(0, 0, 0, 5, 2.4, 8, { r2 = 4 })
	K:cyl(0, 2.4, 0, 1.3, 35, 6)
	K:layer("neon"):color(hex("amb")):cyl(0, 2.4, 0, 4.4, 0.6, 8, { bottom = true })
	local plates = { { 1, 26, 24, 12, "fish", "sunset", "cyan" }, { -2.4, 16.4, 18, 8.4, "noodle", "robot", "amb" }, { 3, 9, 14, 6.4, "planet", "eye", "mag" } }
	for _, p in plates do
		K:layer("trim"):color(hex("#1a1e2a")):box(p[1], p[2], 0, p[3], p[4], 3.4, { bottom = true })
		sides(K, p[1], 0, p[3], 3.4, "fk", function(_, s)
			K:layer("neon")
			frame(K, 0, p[2] + 0.9, p[3] - 1.8, p[4] - 1.8, 0.6, 0.5, N[p[7]])
			ADS[if s == "f" then p[5] else p[6]](pen(K, 0, p[2] + 0.9, p[3] - 1.8, p[4] - 1.8, 0.2, 0.08))
		end)
	end
	K:layer("neon"):color(hex("cyan")):cyl(0, 38.6, 0, 1.6, 1.4, 6, { r2 = 0.4 })
	return K
end

-- Billboard on two legs with a catwalk and lamps.
function T.Holo_C(MK)
	local K = begin(MK, "Holo_C", 60, 8, 34, { det = "trim" })
	K.collide = { trim = "none", paint = "precise" }
	for _, q in { -1, 1 } do
		K:layer("paint"):color(hex("#3a4152")):box(q * 19, 0, 0, 3, 13, 3, { skip = "t" })
		K:color(hex("#c9a13a")):box(q * 19, 0, 0, 5, 2, 5)
	end
	K:layer("paint"):color(hex("#1a1e2a")):box(0, 12.4, 0, 59, 21, 3, { bottom = true })
	sides(K, 0, 0, 59, 3, "fk", function(_, s)
		K:layer("neon")
		frame(K, 0, 13.6, 56, 18.4, 1, 0.8, if s == "f" then N.cyan else N.mag)
		ADS[if s == "f" then "sunset" else "cola"](pen(K, 0, 13.6, 56, 18.4, 0.3, 0.12))
		K:layer("trim")
		bar(K, 0, 10.8, 56, 0.6, 3.4, "#59627a", "")
		for i = -2, 2 do
			bar(K, i * 12, 11.4, 2.4, 0.9, 3.2, "#c9cfdc", "", 1.8)
		end
	end)
	return K
end

-- Street gate over a 48-wide road; clear opening 54 x 20.6.
function T.NeonArch(MK)
	local K = begin(MK, "NeonArch", 76, 6, 30, { det = "trim" })
	K.collide = { trim = "none", paint = "precise" }
	for _, q in { -1, 1 } do
		K:layer("paint"):color(hex("#2b3040")):box(q * 32, 0, 0, 9, 24, 5, { top = hex("#1a1e2a") })
		K:color(hex("#59627a")):box(q * 32, 0, 0, 9.8, 3, 5.8)
		K:layer("neon"):color(hex("mag")):box(q * 32, 24, 0, 9.6, 0.9, 5.6, { bottom = true })
		K:layer("trim"):color(hex("#3a4152")):box(q * 32, 24.9, 0, 6, 1.8, 3.6)
		K:layer("neon"):color(hex("cyan")):box(q * 32, 26.7, 0, 3, 2.6, 2, { taper = 0.3 })
		sides(K, q * 32, 0, 9, 5, "fk", function()
			K:layer("neon")
			for i = 0, 4 do -- chevrons climbing the posts
				local y, c = 4.4 + i * 3.8, N[if i % 2 == 0 then "cyan" else "mag"]
				beam(K, -3.4, y, 0.2, y + 2.2, 0.8, 0.5, c)
				beam(K, -0.2, y + 2.2, 3.4, y, 0.8, 0.5, c)
			end
		end)
	end
	K:layer("paint"):color(hex("#1a1e2a")):box(0, 21, 0, 55, 7, 2.6, { bottom = true })
	sides(K, 0, 0, 55, 2.6, "fk", function()
		letters(K, "NEON MILE", 0, 22, 5, 0.5, "white")
		neon(K, 0, 20.6, 55, 0.7, 0.8, "cyan", "lr")
		K:layer("neon")
		local last
		for i = 0, 8 do -- the arch line above the board
			local a = -1 + i / 4
			local p = { a * 27.5, 27.6 + 2 * (1 - a * a) }
			if last then
				beam(K, last[1], last[2], p[1], p[2], 0.8, 0.8, N.mag, -1.3)
			end
			last = p
		end
	end)
	return K
end

-- Noodle cart: striped roof on posts, counter with pots, lantern row, two stools.
function T.FoodCart(MK)
	local K = begin(MK, "FoodCart", 10, 7, 9, { det = "trim", tints = { "#d8453a", "#2f9c98", "#e8a53a", "#7a4fb0", "#e8e4da" } })
	K.collide = { trim = "none", paint = "box" }
	K:layer("paint"):color(hex("#ffffff")):box(0, 1.2, 0.4, 8, 2.7, 3.6, { bottom = true })
	K:layer("trim"):color(hex("#e9d9b8")):box(0, 3.9, 0.1, 8.8, 0.4, 4.8, { bottom = true })
	for _, x in { -2.7, 2.7 } do
		for _, z in { -1.5, 2.3 } do
			K:color(hex("#20242e")):wheel(x, 1, z, 1, 0.5, 8)
		end
	end
	K:color(hex("#f2efe6")):box(0, 1.8, -1.42, 7, 1.5, 0.2)
	for i, c in { "#d8453a", "#e8a53a", "#519a3e" } do
		K:color(hex(c)):box(-2.2 + (i - 1) * 2.2, 2.1, -1.55, 1.3, 0.9, 0.2)
	end
	K:color(hex("#8d95a5")):cyl(-2.2, 4.3, 0.8, 1, 1, 8, { top = hex("#e8c06a") }):cyl(0.2, 4.3, 0.8, 0.8, 0.8, 8, { top = hex("#c8553a") })
	K:color(hex("#f2efe6")):cyl(2.4, 4.3, -0.6, 0.5, 0.5, 6, { r2 = 0.8 }):cyl(3.5, 4.3, 0.4, 0.5, 0.5, 6, { r2 = 0.8 })
	K:color(hex("#5a4638"))
	for _, x in { -3.9, 3.9 } do
		for _, z in { -1.7, 1.9 } do
			K:box(x, 4.3, z, 0.35, 3.2, 0.35, { skip = "t" })
		end
	end
	-- striped pitched roof
	local n = 7
	for i = 0, n - 1 do
		local a, b = -5 + i * 10 / n, -5 + (i + 1) * 10 / n
		local c = if i % 2 == 0 then "#d8453a" else "#f6ecd8"
		K:quad(V(b, 7.3, -3.4), V(a, 7.3, -3.4), V(a, 8.5, 0), V(b, 8.5, 0), hex(c))
		K:quad(V(a, 7.3, 3.4), V(b, 7.3, 3.4), V(b, 8.5, 0), V(a, 8.5, 0), hex(c))
		K:quad(V(b, 6.7, -3.4), V(a, 6.7, -3.4), V(a, 7.3, -3.4), V(b, 7.3, -3.4), hex(c))
		K:quad(V(a, 6.7, 3.4), V(b, 6.7, 3.4), V(b, 7.3, 3.4), V(a, 7.3, 3.4), hex(c))
	end
	K:color(hex("#a8352c"))
	K:quad(V(-5, 7.3, -3.4), V(5, 7.3, -3.4), V(5, 7.3, 3.4), V(-5, 7.3, 3.4))
	K:tri(V(-5, 7.3, -3.4), V(-5, 7.3, 3.4), V(-5, 8.5, 0)):tri(V(5, 7.3, 3.4), V(5, 7.3, -3.4), V(5, 8.5, 0))
	K:layer("neon"):color(hex("amb"))
	for i = -1, 1 do
		K:cyl(i * 2.6, 5.6, -2.9, 0.55, 1, 6, { bottom = true })
	end
	K:color(hex("mag")):box(0, 6.5, -3.5, 10, 0.25, 0.25, { bottom = true }):box(0, 6.5, 3.5, 10, 0.25, 0.25, { bottom = true })
	K:layer("trim"):color(hex("#1a1e2a")):box(0, 8.1, -1.2, 6.4, 1.5, 0.4, { bottom = true })
	K:sign("WOK ORBIT", 0, 8.86, -1.6, 6, 1.2, "f", { ink = "#ffe08a", glow = true })
	for _, x in { -2.6, 1.4 } do
		K:color(hex("#8d95a5")):box(x, 0, -2.8, 0.3, 2, 0.3, { skip = "t" })
		K:color(hex("#d8453a")):cyl(x, 2, -2.8, 0.7, 0.35, 8, { bottom = true })
	end
	return K
end

-- Three vending machines under a small neon roof, a bin at the end.
function T.VendingRow(MK)
	local K = begin(MK, "VendingRow", 12, 4, 9, { det = "trim" })
	K.collide = { paint = "box", trim = "none" }
	K:layer("paint"):color(hex("#2b3040")):box(0, 0, 0.3, 11.6, 0.5, 3.4)
	K:box(0, 0.5, 1.2, 11.2, 7.6, 1.2)
	local set = { { "#d8344e", "mag", "SOLARA", "#ffffff" }, { "#1f8fae", "cyan", "KRUNCHI", "#ffe08a" }, { "#4b9a2e", "lime", "DR. BOBA", "#ffffff" } }
	local drink = { "#e8a53a", "#e8e4da", "#d8453a", "#3f8fd0", "#7a4fb0", "#4fb06a" }
	for i, m in set do
		local x = 3.7 - (i - 1) * 3.7
		K:layer("trim"):color(hex(m[1])):box(x, 0.5, 0, 3.4, 7.2, 2.8)
		K:at(CF(x, 0, -1.4), function()
			K:layer("lit")
			pane(K, 0.4, 2.8, 2.2, 3.4, 0.08, "#86aab8")
			K:layer("trim")
			for r = 0, 2 do
				bar(K, 0.4, 2.8 + r * 1.15, 2.2, 0.14, 0.2, "#dfe4ee", "lr")
				for c = 0, 3 do
					pane(K, 1.25 - c * 0.56, 2.94 + r * 1.15, 0.36, 0.76, 0.16, drink[(r * 4 + c * 5 + i) % 6 + 1])
				end
			end
			bar(K, 0.2, 1, 2.4, 0.9, 0.12, "#1a1e2a", "")
			bar(K, -1.2, 3.4, 0.5, 1.4, 0.15, "#1a1e2a", "")
			neon(K, -1.2, 5.2, 0.4, 0.4, 0.15, m[2], "")
			neon(K, 0, 7.6, 3.4, 0.25, 0.2, m[2], "")
			K:sign(m[3], 0, 6.95, -0.24, 3, 0.9, "f", { ink = m[4], glow = true })
		end)
	end
	K:layer("trim"):color(hex("#3a4152")):box(0, 8.1, -0.2, 11.8, 0.6, 4, { bottom = true })
	neon(K, 0, 8.2, 11.9, 0.35, 2.35, "cyan", "", 2.2)
	K:layer("neon"):color(hex("#cfd6e6")):box(0, 7.95, -1.4, 10, 0.15, 0.5, { bottom = true, skip = "t" })
	return K
end

-- Metro kiosk: three steps up, a stairwell that drops to a dark portal under a sloping glass roof, a sign mast.
function T.SubwayEntrance(MK)
	local K = begin(MK, "SubwayEntrance", 16, 26, 12, { det = "trim", tints = { "#c9ced8", "#5a6478", "#8fa8a6", "#a89c88" } })
	K.collide = { paint = "precise", trim = "none" }
	K:layer("paint"):color(hex("#b8b8b8")):box(0, -4, 0, 16, 4.4, 26, { top = hex("#a0a0a0") })
	K:color(hex("#ffffff"))
	for _, q in { -1, 1 } do
		K:box(q * 6.6, 0.4, 2, 1.4, 4, 20)
	end
	K:box(0, 0.4, 11.4, 14.6, 5.6, 1.4)
	for i = 1, 3 do -- up
		K:color(hex(if i % 2 == 0 then "#d0d0d0" else "#e6e6e6")):box(0, 0.4, -8.6 + i * 1.2, 11.8, 0.7 * i, 1.2)
	end
	K:color(hex("#d0d0d0")):box(0, 0.4, -2.8, 11.8, 2.1, 2)
	for i = 1, 4 do -- and down again
		K:color(hex(if i % 2 == 0 then "#8a8a8a" else "#6c6c6c")):box(0, 0.4, -2.4 + i * 1.6, 11.8, 2.1 - i * 0.48, 1.6)
	end
	K:layer("trim"):color(hex("#12151e")):box(0, 0.4, 10, 11.8, 8.6, 1.4)
	K:color(hex("#f0b53a")):box(0, 2.52, -3.6, 11.8, 0.1, 0.5)
	-- frame and sloping glass roof
	for _, q in { -1, 1 } do
		for i, z in { -7, 0, 7 } do
			K:layer("trim"):color(hex("#2b3140")):box(q * 6.6, if i == 1 then 0.4 else 4.4, z, 0.8, if i == 1 then 10 else 6 - (i - 1) * 1, 0.8, { skip = "t" })
		end
		local x = q * 6.6
		local a, b, c, d = V(x, 4.4, -6.6), V(x, 4.4, 11.6), V(x, 8, 11.6), V(x, 10.2, -6.6)
		K:quad(a, b, c, d, hex("#3f7f9c")):quad(b, a, d, c, hex("#3f7f9c"))
	end
	local function roof(y, t, w, col, layer, z0, z1)
		K:layer(layer):color(hex(col))
		local function p(x, z, u)
			return V(x, y + u - (z + 9.6) * 0.12, z)
		end
		local h = w / 2
		K:quad(p(-h, z1, t), p(h, z1, t), p(h, z0, t), p(-h, z0, t)):quad(p(-h, z0, 0), p(h, z0, 0), p(h, z1, 0), p(-h, z1, 0))
		K:quad(p(h, z0, 0), p(-h, z0, 0), p(-h, z0, t), p(h, z0, t)):quad(p(-h, z1, 0), p(h, z1, 0), p(h, z1, t), p(-h, z1, t))
		K:quad(p(-h, z0, 0), p(-h, z1, 0), p(-h, z1, t), p(-h, z0, t)):quad(p(h, z1, 0), p(h, z0, 0), p(h, z0, t), p(h, z1, t))
	end
	roof(10.2, 1, 15.4, "#2b3140", "trim", -9.6, 12.6)
	roof(10.45, 0.4, 15.9, "cyan", "neon", -9.9, 12.9)
	K:layer("lit"):color(hex("#bd9c72"))
	for i = 0, 2 do
		K:box(0, 9.4 - i * 0.62, -5 + i * 5.2, 9, 0.3, 0.8, { bottom = true, skip = "t" })
	end
	-- name board and mast sign
	K:layer("trim"):color(hex("#123a8c")):box(0, 7.6, -8.6, 12.4, 2.4, 0.8, { bottom = true })
	K:at(CF(0, 0, -9), function()
		letters(K, "METRO", 0, 8.05, 1.5, 0.15, "white")
	end)
	K:layer("trim"):color(hex("#2b3140")):box(-6.6, 0.4, -11, 0.7, 8.4, 0.7):box(-6.6, 8.6, -11, 0.8, 3.2, 3.4, { bottom = true })
	for _, s in { 1, -1 } do
		K:at(CF(-6.6 - s * 0.4, 0, -11) * ANG(0, rad(90 * s), 0), function()
			K:layer("neon")
			frame(K, 0, 8.9, 2.8, 2.6, 0.25, 0.2, N.mag)
			local p = pen(K, 0, 8.9, 2.8, 2.6, 0.1, 0.05)
			p.poly({ { -0.35, 0.05 }, { 0.35, 0.05 }, { 0, -0.36 } }, "#ffffff", true) -- arrow down
			p.rect(-0.13, 0.05, 0.26, 0.3, "#ffffff")
		end)
	end
	return K
end

-- Pocket park on a paved deck: a neon ring sculpture in a pool, four lawns, benches, pergolas, light strips.
function T.SkyDeck(MK)
	local K = begin(MK, "SkyDeck", 140, 140, 14, { det = "trim", seed = 401 })
	K.collide = { paint = "precise", trim = "none" }
	K:layer("paint"):color(hex("#a7abb6")):box(0, -4, 0, 140, 4.4, 140, { top = hex("#a7abb6") })
	-- paving: border, cross and a chequered centre
	K:layer("trim")
	local function tile(x, z, w, d, col, y)
		local yy = y or 0.6
		K:quad(V(x - w / 2, yy, z + d / 2), V(x + w / 2, yy, z + d / 2), V(x + w / 2, yy, z - d / 2), V(x - w / 2, yy, z - d / 2), hex(col))
	end
	for _, q in { -1, 1 } do
		tile(0, q * 66, 140, 8, "#5d6475")
		tile(q * 66, 0, 8, 124, "#5d6475")
		for i = 0, 3 do
			tile(0, q * (30 + i * 9), 16, 4.4, if i % 2 == 0 then "#7e8596" else "#c9a47e")
			tile(q * (30 + i * 9), 0, 4.4, 16, if i % 2 == 0 then "#7e8596" else "#c9a47e")
		end
	end
	K:color(hex("#c9a47e")):cyl(0, 0.4, 0, 27, 0.25, 16)
	K:color(hex("#5d6475")):cyl(0, 0.4, 0, 21, 0.45, 16)
	-- pool and rings
	K:layer("paint"):color(hex("#e2e5ec")):cyl(0, 0.4, 0, 14, 2, 12, { top = hex("#e2e5ec") })
	K:layer("trim"):color(hex("#2aa7c4")):cyl(0, 2.4, 0, 12.4, 0.25, 12)
	K:color(hex("#59627a")):cyl(0, 2.4, 0, 4, 1, 8)
	for _, r in { { 5.4, 0, "mag" }, { 4.2, 60, "cyan" }, { 3, 120, "vio" } } do
		K:layer("neon"):at(CF(0, 8.6, 0) * ANG(0, rad(r[2]), 0), function()
			for q = 0, 9 do
				local a, b = q / 10 * pi * 2, (q + 1) / 10 * pi * 2
				beam(K, cos(a) * r[1], sin(a) * r[1], cos(b) * r[1], sin(b) * r[1], 0.8, 0.4, N[r[3]], -0.4)
				K:at(ANG(0, pi, 0), function()
					local m = (a + b) / 2
					K:at(CF(cos(m) * r[1] * 0.951, sin(m) * r[1] * 0.951, 0) * ANG(0, 0, m + pi / 2), function()
						pane(K, 0, -0.4, r[1] * 0.63, 0.8, 0.4, N[r[3]])
					end)
				end)
			end
		end)
	end
	-- lawns in raised beds, one in each quarter
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			K:at(ANG(0, if sx > 0 and sz > 0 then 0 elseif sx > 0 then pi / 2 elseif sz < 0 then pi else -pi / 2, 0), function()
				local P = { { 14, 30 }, { 30, 14 }, { 58, 14 }, { 58, 58 }, { 14, 58 } }
				K:layer("paint"):color(hex("#e2e5ec")):prism(P, 0.4, 2.2)
				K:layer("trim"):color(hex("#5c9a40")):prism(inset(P, 1.4), 2.2, 2.6)
				K:layer("neon"):color(hex(if sx == sz then "cyan" else "mag")):prism(inset(P, -0.4), 0.4, 0.85)
				K:layer("trim"):color(hex("#467f34")):box(36, 2.4, 55, 38, 2.2, 3.4):box(55, 2.4, 35, 3.4, 2.2, 36)
				local k = (sx + 1) * 2 + sz + 5
				tree(K, 46, 2.4, 46, 1.15, "#519a3e", k)
				tree(K, 26, 2.4, 48, 0.95, "#e07ab4", k + 7)
				tree(K, 48, 2.4, 25, 1.05, if sx == sz then "#2f9c86" else "#68a83c", k + 13)
				K:color(hex("#9aa3b2")):blob(33, 2.8, 33, 3, 1.8, 2.4, k, 0.2)
				K:color(hex("#d9a441")):blob(37, 2.8, 24, 2, 1.2, 2, k + 1, 0.15):color(hex("#c0508c")):blob(24, 2.8, 37, 2, 1.2, 2, k + 2, 0.15)
				-- bench along the slanted side
				K:at(CF(20.4, 0, 20.4) * ANG(0, rad(45), 0), function()
					K:layer("paint"):color(hex("#8a5f3f")):box(0, 2, 0, 11, 0.6, 2.6, { bottom = true })
					K:layer("trim"):color(hex("#2b3140")):box(-4, 0.4, 0, 0.8, 1.6, 2.2, { skip = "t" }):box(4, 0.4, 0, 0.8, 1.6, 2.2, { skip = "t" })
					K:color(hex("#8a5f3f")):box(0, 3.4, 1.4, 11, 1.4, 0.4, { bottom = true })
				end)
				-- lamp
				K:layer("trim"):color(hex("#2b3140")):box(11.4, 0.4, 31, 0.7, 10, 0.7, { skip = "t" }):box(9.6, 10.4, 31, 4.4, 0.6, 1.2, { bottom = true })
				K:layer("night"):color(hex("#ffd9a0")):box(8.8, 10.1, 31, 2.4, 0.3, 0.9, { bottom = true, skip = "t" })
			end)
		end
	end
	-- light strips in the four walks
	K:layer("neon")
	for _, q in { -1, 1 } do
		for _, e in { -10.4, 10.4 } do
			K:color(hex("cyan")):box(e, 0.4, q * 45, 0.6, 0.3, 32):box(q * 45, 0.4, e, 32, 0.3, 0.6)
		end
	end
	-- pergolas over two walks
	for _, q in { -1, 1 } do
		K:layer("trim"):color(hex("#e2e5ec"))
		for _, x in { -8.6, 8.6 } do
			for _, z in { 46, 58 } do
				K:box(x, 0.4, q * z, 1, 10, 1, { skip = "t" })
			end
			K:box(x, 10.4, q * 52, 1.2, 1, 17, { bottom = true })
		end
		for i = 0, 4 do
			K:color(hex(if i % 2 == 0 then "#8a5f3f" else "#c9a47e")):box(0, 11.4, q * (45 + i * 3.5), 20, 0.8, 1, { bottom = true })
		end
		K:layer("neon"):color(hex("mag")):box(0, 10.6, q * 43.2, 18, 0.6, 0.5, { bottom = true }):box(0, 10.6, q * 60.8, 18, 0.6, 0.5, { bottom = true })
	end
	return K
end
--@@NEXT

local Kit = {}
Kit.List = {
	"Tower_A", "Tower_B", "Tower_C", "Tower_D", "Tower_E", "Tower_F", "Tower_G", "Tower_H", "Tower_I", "Tower_J", "Tower_K", "Tower_L",
	"Mega_A", "Mega_B", "Mid_A", "Mid_B", "Mid_C", "Mid_D", "Mid_E", "Mid_F", "Flat_A", "Flat_B", "ParkingDeck",
	"Holo_A", "Holo_B", "Holo_C", "NeonArch", "FoodCart", "VendingRow", "SubwayEntrance", "SkyDeck",
}
-- The drawing helpers, for Kit_Skyline.
Kit.tools = {
	N = N, GLOW = GLOW, hex = hex, mix = mix, rect = rect, cham = cham, ngon = ngon, area = area, inset = inset, sides = sides, edges = edges,
	pane = pane, bar = bar, frame = frame, neon = neon, beam = beam, glowColor = glowColor, facade = facade, slab = slab, body = body, ring = ring,
	band = band, ac = ac, tank = tank, mast = mast, dish = dish, heli = heli, tree = tree, planter = planter, letters = letters,
	lettersDown = lettersDown, textWidth = textWidth, screen = screen, shops = shops, entrance = entrance, blade = blade, service = service,
}
function Kit.build(name, MK)
	return assert(T[name], `Kit_Towers has no {name}`)(MK)
end
-- Throwaway preview copies in workspace.__Preview_Kit_Towers; places = { [name] = {x, z, yaw, tint index} }. Returns a report.
function Kit.show(MK, places, night)
	local folder = workspace:FindFirstChild("__Preview_Kit_Towers") or Instance.new("Folder")
	folder.Name = "__Preview_Kit_Towers"
	folder.Parent = workspace
	local report = {}
	for name, p in places do
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		local K = Kit.build(name, MK)
		local m = K:preview(CF(p[1], 3000, p[2]) * ANG(0, rad(p[3] or 0), 0))
		m.Parent = folder
		local line = { `{name}: {m:GetAttribute("Tris")} tris, {#K.signs} signs` }
		for l, d in K.layers do
			local part = m:FindFirstChild(l)
			if part then
				table.insert(line, `{l} {#d.faces} [{floor(part.Size.X)}x{floor(part.Size.Y)}x{floor(part.Size.Z)} @{floor(part.Position.X - p[1])},{floor(part.Position.Z - p[2])}]`)
			end
		end
		if K.tints and m:FindFirstChild("paint") then
			m.paint.Color = Color3.fromHex(K.tints[p[4] or 1])
		end
		if night then
			Kit.night(m, true)
		end
		table.insert(report, table.concat(line, "  "))
		task.wait()
	end
	return table.concat(report, "\n")
end
function Kit.night(m, on)
	for _, l in { "lit", "night" } do
		local p = m:FindFirstChild(l)
		if p then
			p.Material = if on then Enum.Material.Neon else Enum.Material.Glass
			p.Color = if on then Color3.new(1, 1, 1) else Color3.fromRGB(30, 40, 64)
		end
	end
end
return Kit
