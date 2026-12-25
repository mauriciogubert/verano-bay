-- Kit_Heroes: exteriors for the landmark and heist buildings of Verano, built with MeshKit.
--   local H = require(...Kit_Heroes:Clone())   H.List = names   H.build(name, MK) -> K   (then K:preview(cf) or K:finish())
--   H.install(MK, only)  puts every published overlay on its building (as a Model named `Art`); safe to run again.
-- HR_* models are overlays: drawn in the building's own space (origin = centre of the shell, y = 0 is the ground, front = -Z),
-- a little outside the shell's walls, without collisions; every door, heist window and hatch of the shell stays clear.
-- `Hospital` is a normal kit building (origin = centre of its footprint).
-- The first part of this file is the wall/window/roof/letter library of Kit_Towers.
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
	local was = K.cur -- what follows goes on in the layer that was in use
	K:layer("neon")
	bar(K, x, y, w, h, out, N[col] or col, omit, from)
	K.cur = was or K.cur
end
-- A straight beam between two points of the wall plane.
local function beam(K, x1, y1, x2, y2, t, out, col, from, omit)
	local dx, dy = x2 - x1, y2 - y1
	K:at(CF((x1 + x2) / 2, (y1 + y2) / 2, 0) * ANG(0, 0, math.atan2(dy, dx)), function()
		bar(K, 0, -t / 2, sqrt(dx * dx + dy * dy), t, out, col, "lr" .. (omit or ""), from)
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
	K:layer(K.mass or "paint"):color(col):prism(pts, y0, y1, { noTop = true, bottom = o.bottom })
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
	["2"] = "111/001/111/100/111", ["4"] = "101/101/111/001/001", ["5"] = "111/100/111/001/111", ["9"] = "111/101/111/001/111", ["+"] = "000/010/111/010/000", ["."] = "0/0/0/0/1",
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
local function letters(K, text, xc, y, h, out, col, deep, layer)
	local p = h / 5
	local x = xc + textWidth(text, h) / 2
	col = hex(col)
	local was = K.cur
	K:layer(layer or "neon")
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
	K.cur = was or K.cur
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



-- Heroes ------------------------------------------------------------------------------------------------------------

-- [helpers]
-- Small shared pieces.
local function slabs(K, list, y0, h) -- ground pieces { x1, z1, x2, z2, colour }
	for _, r in list do
		K:color(hex(r[5])):box((r[1] + r[3]) / 2, y0, (r[2] + r[4]) / 2, r[3] - r[1], h, r[4] - r[2])
	end
end
local function posts(K, y, h, w, col, list)
	K:color(hex(col))
	for _, p in list do
		K:box(p[1], y, p[2], w, h, w, { skip = "t" })
	end
end
-- A heart with a pulse line across it (neon), s = size.
local function heart(K, x, y, s, out, col, line)
	local P = pen(K, x, y, s, s, out, 0.3)
	P.to(0.5, 0.5)
	P.poly({ { 0, -0.44 }, { 0.3, -0.18 }, { 0.46, 0.06 }, { 0.46, 0.24 }, { 0.35, 0.38 }, { 0.2, 0.4 }, { 0.07, 0.33 }, { 0, 0.22 }, { -0.07, 0.33 }, { -0.2, 0.4 }, { -0.35, 0.38 }, { -0.46, 0.24 }, { -0.46, 0.06 }, { -0.3, -0.18 } }, col)
	local pts = { { -0.38, 0.05 }, { -0.16, 0.05 }, { -0.08, 0.2 }, { 0.04, -0.16 }, { 0.13, 0.05 }, { 0.38, 0.05 } }
	for i = 1, #pts - 1 do
		local a, b, t = pts[i], pts[i + 1], 0.032
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local l = sqrt(dx * dx + dy * dy)
		local ux, uy = dx / l * t, dy / l * t
		P.poly({ { a[1] - ux * 0.6 + uy, a[2] - uy * 0.6 - ux }, { b[1] + ux * 0.6 + uy, b[2] + uy * 0.6 - ux }, { b[1] + ux * 0.6 - uy, b[2] + uy * 0.6 + ux }, { a[1] - ux * 0.6 - uy, a[2] - uy * 0.6 + ux } }, line or "#ffffff", true)
	end
end
local function ambulance(K, x, y, z, yaw)
	K:at(CF(x, y, z) * ANG(0, rad(yaw or 0), 0), function()
		K:layer(K.det):color(hex("#f4f7fa")):box(0, 1, 2.4, 7.4, 7.4, 12.6, { bottom = true })
		K:box(0, 1, -6.4, 7.2, 3, 5.4):box(0, 4, -5.6, 7, 2.6, 3.8, { taper = { 0.86, 0.5 }, shift = { 0, 0.9 } })
		K:color(hex("#17a79c")):box(0, 3.6, 2.4, 7.7, 1.3, 12.8, { skip = "tb" })
		K:color(hex("#1c3346")):panel("k", 0, 5.4, 5, 2, 8.7, 0.2):panel("f", 0, 4.3, 5.4, 1.6, 7.35, 0.2)
		K:color(hex("#20242c"))
		for _, s in { -1, 1 } do
			K:wheel(s * 3.3, 1.3, -5.6, 1.4, 1, 8):wheel(s * 3.3, 1.3, 5.4, 1.4, 1, 8)
		end
		K:layer("neon"):color(hex("red")):box(-1.8, 8.4, -2.4, 2.2, 0.9, 1.4):color(hex("cyan")):box(1.8, 8.4, -2.4, 2.2, 0.9, 1.4)
	end)
end

-- [/helpers]

-- [Hospital]
function T.Hospital(MK)
	local K = begin(MK, "Hospital", 290, 230, 126, { seed = 41, det = "trim", glow = "cool", lit = 0.4, tints = { "#ffffff", "#f4f1ea", "#eaf3f6", "#f6efe6" } })
	local W, W2, TL, TD, G1, G2 = "#f3f6f9", "#d5dfe8", "#17a79c", "#0e5f68", "#1b3144", "#2b5169"
	local GRASS, WALK, ROAD, PAINT = "#4f9142", "#c3c9d3", "#4a505d", "#eef1f5"
	-- ground: road at 0.4, walks and lawns one low kerb higher
	K:layer("paint"):color(hex(ROAD)):box(0, -4, 0, 290, 4.4, 230, { bottom = true })
	slabs(K, {
		{ -145, -115, -75, -72, GRASS }, { -145, -72, -75, 115, WALK }, { -49, -115, 35, -86, GRASS }, { -75, -56, 61, 115, WALK },
		{ 61, -50, 145, 115, WALK }, { 61, -115, 67, -50, GRASS }, { 139, -115, 145, -50, GRASS },
	}, 0.4, 0.5)
	K:layer("trim")
	for i = 0, 6 do -- crossing under the canopy
		K:color(hex(PAINT)):box(-22 + i * 5, 0.4, -71, 2.6, 0.2, 28, { skip = "fklr" })
	end
	for _, x in { 83, 103, 123 } do -- ambulance bays
		K:color(hex("#f2c230")):box(x, 0.4, -78, 0.8, 0.2, 50, { skip = "fklr" })
	end
	for i = 0, 2 do
		K:color(hex(PAINT)):box(-62, 0.4, -110 + i * 9, 0.8, 0.2, 5, { skip = "fklr" }):box(48, 0.4, -110 + i * 9, 0.8, 0.2, 5, { skip = "fklr" })
	end

	-- massing: ward wing (left), podium, tower, lift core, emergency block (right)
	body(K, rect(60, 170, -112, 23), 0.9, 64, { col = W, lip = W, roof = "#a9b3bf", lh = 2.4, ph = 3 })
	body(K, rect(146, 134, -9, 33), 0.9, 30, { col = W, lip = TL, roof = "#b9c1cb", lh = 1.4, ph = 2.6 })
	body(K, cham(120, 74, 12, -12, 44), 30, 106, { col = W, lip = TD, roof = "#99a4b1", lh = 15, ph = 2.4, g = 0.8 })
	body(K, rect(76, 158, 103, 29), 0.9, 46, { col = W, lip = W, roof = "#a9b3bf", lh = 2.4, ph = 3 })
	K:color(hex(TL)):box(51, 30, 14, 24, 92, 28)
	K:color(hex(TD)):box(51, 122, 14, 26, 2.4, 30, { bottom = true })
	-- helipad on its drum with a bridge to the lift core
	K:color(hex(W2)):box(-12, 106, 44, 34, 5, 28, { skip = "t" })
	K:color(hex("#3b414d")):cyl(-12, 111, 44, 31, 1.6, 16, { bottom = true })
	K:color(hex(W2)):box(28, 111.2, 20, 26, 1.4, 7, { bottom = true })
	-- bridge from the wing to the tower
	K:color(hex(TL)):box(-77, 40, 44, 12, 1.6, 16, { bottom = true }):box(-77, 53, 44, 12, 1.6, 16, { bottom = true })

	-- ward wing: ribbons with white sun shades, a teal bay with the heart on the front
	local ribbon = { m = 5, n = 16, wh = 6.6, out = 0.4, g1 = G1, g2 = G2, run = 2, slab = { 2, 0.9, W, 1, "trim" } }
	sides(K, -112, 23, 60, 170, "l", function(w)
		facade(K, w, 16, 4, 12, ribbon)
		facade(K, w, 2.6, 1, 11, { m = 5, n = 11, wh = 8, out = 0.4, g1 = G1, g2 = G1, punch = 9 })
	end)
	sides(K, -112, 23, 60, 170, "k", function(w)
		ribbon.n = 5
		facade(K, w, 16, 4, 12, ribbon)
		service(K, -14, 16)
		service(K, 14, 16)
	end)
	K:at(CF(-112, 0, -62), function()
		K:layer("trim")
		bar(K, -17, 0.9, 20, 68.4, 1.6, TL, "b")
		facade(K, 0, 0, 0, 1, {})
		K:at(CF(12, 0, 0), function()
			facade(K, 36, 16, 4, 12, { m = 2, n = 4, wh = 6.6, out = 0.4, g1 = G1, g2 = G2, run = 2, slab = { 2, 0.9, W, 1, "trim" } })
			facade(K, 36, 2.6, 1, 11, { m = 2, n = 3, wh = 8, out = 0.4, g1 = G1, g2 = G1, punch = 9.5 })
		end)
		heart(K, -17, 47, 15, 1.9, "#eef5f7", "#17a79c")
		lettersDown(K, "CARE", -17, 42, 6, 8, 1.9, "#d5e6e8")
	end)
	K:at(CF(-82, 0, 0) * ANG(0, rad(-90), 0), function() -- side to the court, then above the podium roof (x runs with z)
		K:at(CF(-48, 0, 0), function()
			facade(K, 28, 16, 4, 12, { m = 2, n = 3, wh = 6.6, out = 0.4, g1 = G1, g2 = G2, slab = { 2, 0.9, W, 1, "trim" } })
			facade(K, 28, 2.6, 1, 11, { m = 2, n = 2, wh = 8, out = 0.4, g1 = G1, g2 = G1, punch = 9 })
		end)
		K:at(CF(37, 0, 0), function()
			facade(K, 142, 40, 2, 12, { m = 3, n = 13, wh = 6.6, out = 0.4, g1 = G1, g2 = G2, run = 2, slab = { 2, 0.9, W, 1, "trim" } })
		end)
	end)

	-- podium front: two-storey glass hall with a white portal, ribbons beside it
	K:at(CF(-7, 0, -34), function()
		for i = 0, 6 do
			for j = 0, 1 do
				K:layer("lit")
				pane(K, -24 + i * 8, if j == 0 then 1 else 12.4, 8, if j == 0 then 9.6 else 11, 0.5, glowColor(K))
			end
		end
		K:layer("trim")
		for i = 0, 7 do
			bar(K, -28 + i * 8, 0.9, 0.9, 22.5, 1.4, "#dfe6ec", "tb")
		end
		bar(K, 0, 10.6, 56, 1.8, 1.6, TL, "lr")
		for _, s in { -1, 1 } do
			bar(K, s * 30.5, 0.9, 5, 27, 3, W, "b")
		end
		bar(K, 0, 23.4, 56, 4.5, 3, W, "lr")
	end)
	for _, p in { { 46, 34, 3 }, { -60, 42, 4 } } do
		K:at(CF(p[1], 0, -34), function()
			facade(K, p[2], 2.4, 2, 13.4, { m = 1.5, n = p[3], wh = 7.6, out = 0.4, g1 = G1, g2 = G2, slab = { 1.4, 0.9, W2, 2, "trim" } })
		end)
	end
	K:at(CF(-9, 0, 100) * ANG(0, rad(180), 0), function() -- back: loading docks and windows
		facade(K, 146, 16, 1, 12, { m = 5, n = 12, wh = 6.6, out = 0.4, g1 = G1, g2 = G2, run = 2, slab = { 1.4, 0.9, W2, 1, "trim" } })
		for i = -1, 1 do
			service(K, i * 34, 18)
		end
	end)

	-- tower: curtain wall with fins and teal floor bands, the name on the dark crown
	edges(K, cham(120, 74, 12, -12, 44), function(w, i)
		local wide = w > 20
		facade(K, w, 33, 5, 11.4, { m = if wide then 3 else 1, n = max(1, floor(w / 9)), wh = 8, sill = 0.7, out = 0.4, g1 = G1, g2 = G2, run = 3,
			slab = { 1, 1.4, TL, 1, "trim" }, fins = wide and { 2, 1.9, 0.9, W, 0 } or nil })
		if w > 90 then
			letters(K, "HOSPITAL", 0, 93, 11, 1.4, "white", 0.5)
		end
	end)
	-- lift core: glass strip, heart
	K:at(CF(51, 0, 0), function()
		for f = 0, 6 do
			K:layer("lit")
			pane(K, 0, 34 + f * 9.4, 9, 8.2, 0.5, "#86aab8")
		end
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, s * 5.2, 32, 1.4, 68, 1.4, W, "b")
		end
		heart(K, 0, 101, 19, 0.6, "#eef5f7", "#17a79c")
	end)
	K:at(CF(63, 0, 14) * ANG(0, rad(-90), 0), function()
		heart(K, 0, 99, 21, 0.6, "#eef5f7", "#17a79c")
	end)

	-- emergency block
	sides(K, 103, 29, 76, 158, "rk", function(w, s)
		facade(K, w, 17, 2, 13.4, { m = 4, n = floor(w / 10), wh = 7.4, out = 0.4, g1 = G1, g2 = G2, run = 2, slab = { 1.4, 0.9, TL, 1, "trim" } })
		facade(K, w, 2.6, 1, 11, { m = 5, n = floor(w / 15), wh = 8, out = 0.4, g1 = G1, g2 = G1, punch = 10 })
	end)
	sides(K, 103, 29, 76, 158, "f", function(w)
		facade(K, w, 21, 2, 12, { m = 4, n = 7, wh = 7, out = 0.4, g1 = G1, g2 = G2, run = 2, slab = { 1.4, 0.9, TL, 1, "trim" } })
		for i = -1, 1 do
			K:layer("lit")
			pane(K, i * 22, 0.9, 15, 12, 0.5, "#bd9c72")
			K:layer("trim")
			frame(K, i * 22, 0.9, 15, 12, 1, 1.2, "#d8323f")
			bar(K, i * 22, 0.9, 0.7, 12, 0.9, "#f4f7fa", "tb")
		end
	end)
	K:at(CF(65, 0, 29) * ANG(0, rad(90), 0), function()
		facade(K, 158, 33, 1, 12, { m = 40, n = 7, wh = 7.4, out = 0.4, g1 = G1, g2 = G2, run = 2 })
	end)
	-- ambulance canopy with red letters
	K:layer("paint"):color(hex(W)):box(103, 16, -72, 78, 4, 44, { bottom = true })
	posts(K, 0.4, 15.7, 2.4, W2, { { 67.5, -90 }, { 138.5, -90 } })
	K:at(CF(103, 0, -94), function()
		K:layer("trim")
		bar(K, 0, 15, 80, 7.6, 1, "#d8323f", "")
		letters(K, "EMERGENCY", 0, 16.2, 5.2, 1.4, "white")
	end)
	K:layer("neon"):color(hex("#ffe9c4"))
	for i = -1, 1 do
		K:box(103 + i * 22, 15.7, -72, 1.2, 0.3, 36, { bottom = true, skip = "tfklr" })
	end
	ambulance(K, 93, 0.4, -66, 180)
	ambulance(K, 113, 0.4, -72, 180)

	-- drop-off canopy: a white wing on slanted columns
	K:layer("paint"):color(hex(W)):box(-7, 18, -62, 84, 2.6, 56, { bottom = true, taper = { 0.96, 0.96 } })
	for _, x in { -38, 24 } do
		K:color(hex(TL)):box(x, 0.4, -89, 3.4, 17.8, 3.4, { skip = "t", taper = 0.7, shift = { 0, 2 } })
	end
	K:layer("neon"):color(hex("#19d3c2"))
	K:at(CF(-7, 0, -90), function()
		neon(K, 0, 17.2, 85, 0.9, 0.4, "#12a99c", "", -0.6)
	end)
	for _, s in { -1, 1 } do
		K:color(hex("#12a99c")):box(-7 + s * 42, 17.2, -62, 0.9, 0.9, 56, { bottom = true })
		K:color(hex("#ffe9c4")):box(-7 + s * 16, 17.7, -64, 2, 0.3, 40, { bottom = true, skip = "tfklr" })
	end
	K:sign("MAIN ENTRANCE", -7, 22.6, -88.5, 44, 4.4, "f", { ink = "#ffffff", board = TL, glow = true })

	-- roofs
	K:layer("neon"):color(hex("#12a99c"))
	for i = 1, 16 do
		local a, b = (i - 0.5) / 16 * pi * 2, (i + 0.5) / 16 * pi * 2
		local r1, r2, y = 28.5, 26, 112.9
		K:quad(V(-12 + cos(a) * r2, y, 44 + sin(a) * r2), V(-12 + cos(b) * r2, y, 44 + sin(b) * r2), V(-12 + cos(b) * r1, y, 44 + sin(b) * r1), V(-12 + cos(a) * r1, y, 44 + sin(a) * r1))
	end
	K:layer("trim"):color(hex("#f4f6fa")):box(-20, 112.6, 44, 4.4, 0.3, 26, { skip = "fklr" }):box(-4, 112.6, 44, 4.4, 0.3, 26, { skip = "fklr" }):box(-12, 112.6, 44, 11.6, 0.3, 4.4, { skip = "fklr" })
	K:color(hex("#aeb7c2")):box(12, 112.6, 66, 0.7, 7, 0.7):color(hex("#ff7a2e")):box(12, 118.2, 67.8, 1.8, 1.8, 4, { bottom = true })
	mast(K, 57, 124.4, 22, 14, "red", 1.4)
	for i = 0, 2 do -- solar panels on the wing
		for j = 0, 3 do
			K:layer("trim"):color(hex("#26406e"))
			K:at(CF(-124 + i * 13, 65.4, -36 + j * 16) * ANG(rad(-18), 0, 0), function()
				K:box(0, 0, 0, 11, 0.8, 9, { bottom = true })
			end)
		end
	end
	ac(K, -120, 64, 52, 16, 6, 10, 2)
	ac(K, -120, 64, 72, 16, 6, 10, 2)
	K:layer("trim"):color(hex(W2)):box(-98, 64, 80, 16, 10, 20)
	ac(K, 88, 46, 60, 20, 6, 12, 2)
	ac(K, 116, 46, 60, 20, 6, 12, 2)
	ac(K, 116, 46, 82, 20, 6, 12, 2)
	K:layer("trim"):color(hex(W2)):box(86, 46, 88, 18, 11, 22):color(hex("#8791a0")):cyl(118, 46, 6, 7, 9, 8, { r2 = 5.4, top = hex("#2b303c") }):cyl(94, 46, 6, 7, 9, 8, { r2 = 5.4, top = hex("#2b303c") })
	ac(K, 34, 106, 60, 12, 5, 16, 1)
	-- bridge glass
	for _, s in { 0, 180 } do
		K:at(CF(-77, 0, 44) * ANG(0, rad(s), 0) * CF(0, 0, -8), function()
			K:layer("lit")
			pane(K, 0, 41.6, 12, 11.4, -0.6, "#86aab8")
		end)
	end
	-- roof garden in front of the tower
	K:layer("trim"):color(hex(GRASS)):box(-46, 30, -14, 50, 1, 26, { skip = "" }):box(16, 30, -14, 44, 1, 26)
	for i, p in { { -62, 31, -16, 0.9 }, { -44, 31, -10, 1.1 }, { -28, 31, -18, 0.8 }, { 6, 31, -14, 1 }, { 26, 31, -18, 0.85 } } do
		tree(K, p[1], p[2], p[3], p[4], if i % 2 == 0 then "#4f9f46" else "#69b34c", i)
	end
	-- front garden and sign
	for i, p in { { -132, -100, 1.6 }, { -112, -86, 1.35 }, { -92, -102, 1.5 }, { -40, -106, 1.3 }, { 26, -106, 1.35 } } do
		tree(K, p[1], 0.9, p[2], p[3], if i % 2 == 0 then "#4f9f46" else "#69b34c", i + 9)
	end
	K:layer("trim"):color(hex(TD)):box(-7, 0.9, -108, 38, 7, 2.4):color(hex(W)):box(-7, 0.9, -108, 41, 1.3, 4.4)
	K:sign("HOSPITAL", -7, 5.1, -109.5, 35, 4.2, "f", { ink = "#ffffff", glow = true })
	K:sign("HOSPITAL", -7, 5.1, -106.5, 35, 4.2, "k", { ink = "#ffffff", glow = true })
	return K
end

-- [/Hospital]

-- [overlay]
-- Starts an overlay: everything ghostly, massing baked into the trim layer unless it has tints.
local function overlay(MK, name, w, d, h, o)
	o.det, o.collide = "trim", { paint = "none", trim = "none" }
	local K = begin(MK, name, w, d, h, o)
	K.mass = if o.tints then "paint" else "trim"
	return K
end
-- A vertical window with a frame, sill and muntins on a wall frame. o { t frame, col, sill, nx, ny, out, lit = chance }
local function window(K, x, y, w, h, o)
	local out = o.out or 0.3
	local on = K.rng:NextNumber() < (o.lit or 0.6)
	K:layer(if on then "lit" else "trim")
	pane(K, x, y, w, h, out, if on then glowColor(K) else o.g or "#24364c")
	K:layer("trim")
	local t, c = o.t or 0.8, o.col or "#ffffff"
	frame(K, x, y, w, h, t, out + 0.7, c)
	if o.sill then
		bar(K, x, y - t - 0.7, w + 2 * t + 1.4, 1, out + 1.3, o.sill, "")
	end
	for i = 1, (o.nx or 1) - 1 do
		bar(K, x - w / 2 + w * i / o.nx, y, 0.45, h, out + 0.4, o.mun or c, "tb", out)
	end
	for i = 1, (o.ny or 1) - 1 do
		bar(K, x, y + h * i / o.ny, w, 0.45, out + 0.4, o.mun or c, "lr", out)
	end
end

-- [/overlay]

-- [HR_Bank]
function T.HR_Bank(MK) -- shell: x -60..60, z -44.8..45.2, roof top 31.05; door x -8..8 up to 10.55
	local K = overlay(MK, "HR_Bank", 120, 90, 108, { seed = 5, glow = "warm" })
	local ST, SH, BS, GOLD, GD, BR, GR = "#f4e3bf", "#dec89c", "#a98f66", "#e3ae3e", "#c98f27", "#6b4526", "#123f3a"
	local GLOWGOLD = "#c07a12"
	-- columns around the old ones, entablature, frieze
	K:layer("trim")
	for i = -4, 4 do
		if i ~= 0 then
			local x = (math.abs(i) * 14 - 2) * math.sign(i)
			K:color(hex(SH)):box(x, 0.6, -50, 5.4, 1.7, 5.4)
			K:color(hex(ST)):cyl(x, 2.3, -50, 2.45, 21.7, 10, { r2 = 2.1, noTop = true })
			K:color(hex(GOLD)):cyl(x, 23, -50, 2.5, 0.8, 10, { bottom = true })
			K:color(hex(SH)):box(x, 23.8, -50, 5.6, 1.8, 5.6, { bottom = true, skip = "t" })
		end
	end
	K:color(hex(ST)):box(0, 25.55, -50.4, 123, 6.6, 11.4, { bottom = true })
	K:color(hex(SH)):box(0, 32.15, -50.6, 126, 1.6, 13.6, { bottom = true })
	K:at(CF(0, 0, -56.1), function()
		bar(K, 0, 25.55, 123.6, 1, 0.5, GOLD, "")
		K:layer("trim")
		bar(K, 0, 26.9, 100, 4.6, 0.3, GR, "")
		letters(K, "FIRST VERANO BANK", 0, 27.1, 4.2, 0.6, "#d98a14")
		K:layer("trim")
		for _, sx in { -1, 1 } do
			bar(K, sx * 55.6, 26.9, 8, 4.6, 0.7, SH, "b")
			bar(K, sx * 55.6, 28, 2.4, 2.4, 1.2, GOLD, "")
		end
	end)
	-- pediment with the bank's coin
	local PY, PH, PZ, HW = 33.75, 14, -55.6, 62.2
	K:layer("trim"):color(hex(SH)):tri(V(HW - 1, PY, PZ + 1.4), V(1 - HW, PY, PZ + 1.4), V(0, PY + PH - 0.3, PZ + 1.4))
	K:at(CF(0, 0, PZ + 1.4), function()
		beam(K, -HW, PY + 0.4, 0, PY + PH + 0.4, 1.8, 2.6, ST)
		beam(K, 0, PY + PH + 0.4, HW, PY + 0.4, 1.8, 2.6, ST)
		local P = pen(K, 0, PY + 0.8, 11, 11, 0.4, 0.4, "trim")
		P.to(0.5, 0.5)
		P.arc(0, 0, 0.5, 0.5, 14, GD)
		P.arc(0, 0, 0.42, 0.42, 14, GOLD)
		P.poly({ { -0.24, 0.24 }, { -0.1, 0.24 }, { 0.03, -0.26 }, { -0.05, -0.26 } }, "#fff3d0", true)
		P.poly({ { 0.1, 0.24 }, { 0.24, 0.24 }, { 0.05, -0.26 }, { -0.03, -0.26 } }, "#fff3d0", true)
		for _, sx in { -1, 1 } do -- laurel wedges beside the coin
			local a, b, c = V(sx * 9, PY + 1.9, -0.5), V(sx * 50, PY + 1.9, -0.5), V(sx * 9, PY + 9.6, -0.5)
			if sx < 0 then
				K:tri(a, b, c, hex(GR))
			else
				K:tri(b, a, c, hex(GR))
			end
		end
	end)
	K:layer("trim"):color(hex("#a89c86"))
	K:quad(V(-HW - 0.6, PY + 1, PZ - 1.4), V(-HW - 0.6, PY + 1, -27), V(0, PY + PH + 1.6, -27), V(0, PY + PH + 1.6, PZ - 1.4))
	K:quad(V(HW + 0.6, PY + 1, -27), V(HW + 0.6, PY + 1, PZ - 1.4), V(0, PY + PH + 1.6, PZ - 1.4), V(0, PY + PH + 1.6, -27))
	K:color(hex(ST)):tri(V(1 - HW, PY - 3, -27.2), V(HW - 1, PY - 3, -27.2), V(0, PY + PH + 1, -27.2))
	K:color(hex(GOLD)):box(0, PY + PH + 1, PZ - 0.2, 3, 2, 2.4):blob(0, PY + PH + 4.6, PZ - 0.2, 1.9, 1.9, 1.9, 2, 0)

	-- front wall: tall windows, bronze portal (door opening stays free)
	K:at(CF(0, 0, -45.3), function()
		for _, sx in { -1, 1 } do
			for _, x in { 19, 33, 47 } do
				window(K, sx * x, 5.4, 8.4, 14.6, { out = 0.6, t = 0.9, col = ST, sill = SH, nx = 2, ny = 4, mun = GD, lit = 1 })
				K:layer("trim")
				bar(K, sx * x, 21, 11, 1.2, 1.9, SH, "")
			end
			bar(K, sx * 10.1, 0.95, 2, 21.2, 1.7, BR, "b")
			bar(K, sx * 10.1, 9.6, 2.6, 1, 2.1, GOLD, "")
			K:layer("neon")
			bar(K, sx * 10.1, 3, 0.8, 5.6, 2, "#ffcf7a", "", 1.6)
		end
		K:layer("trim")
		bar(K, 0, 10.9, 18.2, 1.8, 1.8, BR, "lr")
		bar(K, 0, 21.4, 23.4, 1.6, 2.2, BR, "")
		K:layer("lit")
		pane(K, 0, 12.7, 18.2, 8.7, 0.6, "#bd9c72")
		K:layer("trim")
		for i = -2, 2 do
			bar(K, i * 3.6, 12.7, 0.5, 8.7, 1.1, GD, "tb", 0.6)
		end
		bar(K, 0, 16.8, 18.2, 0.5, 1.1, GD, "lr", 0.6)
	end)

	-- sides and back: plinth, pilasters around the old ones, windows, cornice
	sides(K, 0, 0.2, 120, 90, "lrk", function(w, s)
		K:layer("trim")
		local half = if s == "k" then 62 else 45
		bar(K, 0, 0.6, w + (if s == "k" then 0.6 else 0), 4.6, 0.3, BS, "")
		bar(K, 0, 5.2, w + 1, 0.8, 0.9, SH, "")
		local n, step = if s == "k" then 4 else 3, if s == "k" then 13.4 else 12
		local shift = if s == "k" then 0 elseif s == "l" then 0.2 else -0.2
		for i = -n, n do
			bar(K, i * step + shift, 0.6, 3.6, 28.4, 1.9, ST, "b")
			bar(K, i * step + shift, 26.2, 4.6, 1.4, 2.3, GOLD, "")
		end
		for i = -n, n - 1 do
			window(K, (i + 0.5) * step + shift, 8, 5.4, 14, { out = 0.3, t = 0.55, col = SH, sill = SH, nx = 2, ny = 2, mun = GD, lit = 0.5 })
		end
		bar(K, 0, 28.6, half * 2 + (if s == "k" then 1.6 else 0.8), 3.6, 2.8, ST, "")
	end)
	-- roof skin and parapet
	K:layer("trim"):color(hex("#b7ad9a")):box(0, 31, 9, 118, 0.4, 71, { skip = "fklr" })
	for _, e in { { -60.2, 8, 2, 76 }, { 60.2, 8, 2, 76 } } do
		K:color(hex(SH)):box(e[1], 32.2, e[2], e[3], 2.6, e[4])
	end
	K:color(hex(SH)):box(0, 32.2, 45.2, 122.4, 2.6, 2)
	-- attic storey
	local at = rect(88, 60, 0, 6)
	body(K, at, 31, 48, { col = ST, lip = SH, roof = "#b7ad9a", lh = 1.6, ph = 2, g = 1.2 })
	sides(K, 0, 6, 88, 60, "lrk", function(w)
		local n = floor(w / 11)
		for i = 1, n do
			window(K, -w / 2 + (i - 0.5) * w / n, 35.4, 5, 8.6, { out = 0.3, t = 0.55, col = SH, nx = 2, mun = GD, lit = 0.5 })
		end
	end)
	for _, c in { { -40, -20 }, { 40, -20 }, { -40, 32 }, { 40, 32 } } do -- corner urns
		K:layer("trim"):color(hex(SH)):box(c[1], 50, c[2], 4, 2.4, 4):color(hex(GOLD)):cyl(c[1], 52.4, c[2], 1, 3, 8, { r2 = 2.2, noTop = true }):cyl(c[1], 55.4, c[2], 2.2, 2.6, 8, { r2 = 0.1, noTop = true })
	end
	-- drum with columns and lit windows, gold dome, lantern
	local cx, cz = 0, 6
	K:layer("trim"):color(hex(SH)):cyl(cx, 48, cz, 28.6, 3, 16, { turn = 11.25 })
	K:color(hex(ST)):cyl(cx, 51, cz, 23.4, 14, 16, { noTop = true, turn = 11.25 })
	K:color(hex(SH)):cyl(cx, 64.4, cz, 27.8, 2, 16, { bottom = true, turn = 11.25 })
	K:layer("neon"):color(hex(GLOWGOLD)):cyl(cx, 66.4, cz, 27.2, 0.8, 16, { noTop = true, turn = 11.25 })
	K:layer("trim"):color(hex(SH)):cyl(cx, 67.2, cz, 27.6, 1, 16, { turn = 11.25 })
	for i = 1, 16 do
		local a = i / 16 * pi * 2
		K:layer("trim"):color(hex(ST)):box(cx + cos(a + pi / 16) * 26.2, 51, cz + sin(a + pi / 16) * 26.2, 2.2, 13.4, 2.2, { yaw = -math.deg(a + pi / 16), skip = "t" })
		K:at(CF(cx, 0, cz) * ANG(0, a, 0) * CF(0, 0, -23.4 * cos(pi / 16)), function()
			K:layer("lit")
			pane(K, 0, 53, 5.4, 9.6, 0.3, "#bd9c72")
		end)
	end
	local prof = { { 26, 68.2 }, { 25.2, 74 }, { 22, 80.4 }, { 16.4, 86 }, { 9.4, 90 }, { 4.8, 91.6 } }
	K:layer("trim")
	for j = 1, #prof - 1 do
		local p, q = prof[j], prof[j + 1]
		for i = 1, 16 do
			local a, b = (i - 0.5) / 16 * pi * 2, (i + 0.5) / 16 * pi * 2
			local function at2(r, y, t)
				return V(cx + cos(t) * r, y, cz + sin(t) * r)
			end
			K:quad(at2(p[1], p[2], b), at2(p[1], p[2], a), at2(q[1], q[2], a), at2(q[1], q[2], b), hex(if i % 2 == 0 then GOLD else GD))
		end
	end
	K:color(hex(ST)):cyl(cx, 91, cz, 5.4, 1.2, 8):cyl(cx, 92.2, cz, 3.2, 6, 8, { noTop = true })
	K:color(hex(GOLD)):cyl(cx, 98.2, cz, 4.6, 4.6, 8, { r2 = 0.4, bottom = true }):box(cx, 102.4, cz, 0.8, 6, 0.8)
	-- flags on the front corners
	for _, sx in { -1, 1 } do
		K:layer("trim"):color(hex("#e8e2d2")):box(sx * 56, 33.7, -36, 0.7, 24, 0.7):color(hex(GOLD)):box(sx * 56, 57.7, -36, 1.4, 1.4, 1.4)
		K:color(hex(GR)):box(sx * 56 + 4.6, 49.4, -36, 8.4, 7, 0.3, { bottom = true }):color(hex(GOLD)):box(sx * 56 + 4.6, 52, -36, 8.5, 1.6, 0.5, { bottom = true })
	end
	return K
end

-- [/HR_Bank]

-- [HR_Dealer]
function T.HR_Dealer(MK) -- shell: x -70..70, z -40..40, roof top 25.05; door x -20..20 up to 10.55; front walls are glass
	local K = overlay(MK, "HR_Dealer", 140, 80, 62, { seed = 12, glow = "cool" })
	local W, SH, NV, BL, STEEL = "#f4f7fa", "#d3dbe5", "#17335f", "#1f6fd6", "#39435a"
	-- the roof: front edge { y, z } sweeps up towards -x
	local function edge(x)
		local t = (76 - x) / 152
		local u = t * t * (3 - 2 * t) * 0.5 + t ^ 3 * 0.5
		return 26.6 + 17 * u, -45 - 6 * u, 26 + 5 * t -- front top y, front z, back top y
	end
	local TH, BZ, N = 2.8, 43, 14
	local function under(x, z) -- underside height at a point
		local yf, zf, yb = edge(x)
		return yf + (yb - yf) * (z - zf) / (BZ - zf) - TH
	end
	for i = 1, N do
		local a, b = 76 - 152 * (i - 1) / N, 76 - 152 * i / N
		local ya, za, ka = edge(a)
		local yb, zb, kb = edge(b)
		K:layer("trim")
		K:quad(V(b, yb, zb), V(b, kb, BZ), V(a, ka, BZ), V(a, ya, za), hex("#e6ebf1")) -- top
		K:quad(V(a, ya - TH, za), V(b, yb - TH, zb), V(b, yb, zb), V(a, ya, za), hex(W)) -- front edge (seen from -z)
		K:quad(V(a, ya - TH, za), V(a, ka - TH, BZ), V(b, kb - TH, BZ), V(b, yb - TH, zb), hex(SH)) -- underside
		K:quad(V(b, kb - TH, BZ), V(a, ka - TH, BZ), V(a, ka, BZ), V(b, kb, BZ), hex(W)) -- back edge
		K:layer("neon")
		K:quad(V(a, ya - TH - 0.8, za - 0.2), V(b, yb - TH - 0.8, zb - 0.2), V(b, yb - TH, zb - 0.2), V(a, ya - TH, za - 0.2), hex("cyan"))
		K:quad(V(a, ya - TH - 0.8, za - 0.2), V(a, ya - TH - 0.8, za + 0.7), V(b, yb - TH - 0.8, zb + 0.7), V(b, yb - TH - 0.8, zb - 0.2), hex("cyan"))
		-- clerestory between the wall and the roof
		local ua, ub = under(a, -40.4), under(b, -40.4)
		if b > -71 and a < 71 and max(ua, ub) > 25.4 then
			K:layer("lit")
			K:quad(V(a, 24.6, -40.5), V(b, 24.6, -40.5), V(b, ub, -40.5), V(a, ua, -40.5), hex(if i % 3 == 0 then "#bd9c72" else "#86aab8"))
			K:layer("trim"):color(hex(W)):box(b, 24.6, -40.9, 0.9, ub - 24.6, 1, { skip = "t" })
		end
	end
	for _, x in { 76, -76 } do -- roof ends
		local y, z, k = edge(x)
		local q = { V(x, y - TH, z), V(x, k - TH, BZ), V(x, k, BZ), V(x, y, z) }
		K:layer("trim")
		if x < 0 then
			K:quad(q[1], q[2], q[3], q[4], hex(W))
		else
			K:quad(q[2], q[1], q[4], q[3], hex(W))
		end
	end
	K:layer("trim") -- gable walls under the roof on both sides and at the back
	for _, x in { 70.2, -70.2 } do
		local q = { V(x, 24, -40.4), V(x, 24, 40.2), V(x, under(x, 40), 40.2), V(x, max(24, under(x, -40.4)), -40.4) }
		if x < 0 then
			K:quad(q[1], q[2], q[3], q[4], hex(SH))
		else
			K:quad(q[2], q[1], q[4], q[3], hex(SH))
		end
	end
	K:quad(V(-70.2, 24, 40.2), V(70.2, 24, 40.2), V(70.2, under(70.2, 40.2), 40.2), V(-70.2, under(-70.2, 40.2), 40.2), hex(SH))

	-- glass front: plinth, mullions, name band
	K:color(hex(STEEL))
	for _, sx in { -1, 1 } do
		K:box(sx * 47.6, 0.4, -40.8, 45, 1.6, 1.2)
		K:box(sx * 47.6, 9.2, -40.7, 45, 0.6, 0.8, { bottom = true, skip = "lr" })
		for i = 0, 5 do
			K:color(hex(W)):box(sx * (25.6 + i * 8.9), 2, -40.8, 1, 15.6, 1.4, { skip = "tb" })
		end
		K:color(hex(STEEL))
	end
	K:color(hex(NV)):box(0, 17.4, -41.4, 141, 7.4, 2.6, { bottom = true })
	K:at(CF(0, 0, -42.7), function()
		letters(K, "BAYVIEW MOTORS", 0, 18.5, 5.2, 0.4, "#e6edf6")
		neon(K, 0, 17, 141.4, 0.7, 0.5, "#1c5fe0", "", -0.4)
	end)
	-- entrance portal
	K:layer("trim")
	for _, sx in { -1, 1 } do
		K:color(hex(BL)):box(sx * 23.6, 0.4, -43, 3.8, 15.2, 6, { skip = "t" })
	end
	K:color(hex(BL)):box(0, 11.8, -43, 51, 4.6, 6.4, { bottom = true })
	K:at(CF(0, 0, -46.2), function()
		K:sign("NEW CARS  -  TRADE INS  -  TEST DRIVES", 0, 14.1, -0.4, 42, 2.8, "f", { ink = "#ffffff", glow = true })
		neon(K, 0, 11.4, 51.4, 0.6, 0.3, "cyan", "", -0.4)
	end)
	-- pylon with a road badge
	K:layer("trim"):color(hex(NV)):box(62, 0.4, -45, 12, 58, 4.4)
	K:color(hex(W)):box(55.4, 0.4, -45, 1.4, 60, 5.2):box(68.6, 0.4, -45, 1.4, 60, 5.2)
	K:color(hex(BL)):box(62, 58.4, -45, 14.6, 2.4, 5.6, { bottom = true })
	for _, k in { 0, 180 } do
		K:at(CF(62, 0, -45) * ANG(0, rad(k), 0) * CF(0, 0, -2.2), function()
			local P = pen(K, 0, 45, 11, 11, 0.4, 0.3, "trim")
			P.to(0.5, 0.5)
			P.arc(0, 0, 0.47, 0.47, 14, W)
			P.arc(0, 0, 0.4, 0.4, 14, BL)
			P.poly({ { -0.24, -0.32 }, { 0.24, -0.32 }, { 0.07, 0.12 }, { -0.07, 0.12 } }, W) -- a road to the horizon
			P.poly({ { -0.03, -0.32 }, { 0.03, -0.32 }, { 0.012, 0.04 }, { -0.012, 0.04 } }, BL)
			P.arc(0, 0.16, 0.13, 0.13, 8, "#ffc53a", 0, 180)
			lettersDown(K, "BAYVIEW", 0, 43, 3.6, 5.4, 0.5, "#e6edf6")
			neon(K, 0, 3.4, 9, 1, 0.4, "cyan", "lr")
		end)
	end

	-- left end: workshop doors; right end and back: windows
	K:at(CF(-70, 0, 0) * ANG(0, rad(90), 0), function()
		K:layer("trim")
		bar(K, 0, 0.4, 80.4, 1.6, 0.6, STEEL, "")
		for i = -1, 1 do
			service(K, i * 24, 16)
		end
		bar(K, 0, 13.6, 70, 3.8, 0.7, BL, "")
		K:sign("SERVICE CENTER", 0, 15.5, -1, 32, 3, "f", { ink = "#ffffff", glow = true })
		strip(K, -36, 36, 18.6, 4, 9, 0.4, hex("#22405c"), { run = 2 })
		K:layer("trim")
		for i = -4, 5 do
			bar(K, i * 8 - 4, 18.6, 0.7, 4, 0.8, W, "tb")
		end
	end)
	K:at(CF(70, 0, 0) * ANG(0, rad(-90), 0), function()
		K:layer("trim")
		bar(K, 0, 0.4, 80.4, 1.6, 0.6, STEEL, "")
		for i = -3, 3 do
			window(K, i * 11, 4, 8, 11, { out = 0.3, t = 0.55, col = W, ny = 2, lit = 0.6 })
		end
		K:layer("trim")
		bar(K, 0, 18, 80.4, 1.2, 0.6, BL, "lr")
	end)
	K:at(CF(0, 0, 40) * ANG(0, rad(180), 0), function()
		K:layer("trim")
		bar(K, 0, 0.4, 140.4, 1.6, 0.6, STEEL, "")
		for _, x in { -56, -44, -32, 32, 44, 56 } do
			window(K, x, 12, 9, 6, { out = 0.3, t = 0.55, col = W, lit = 0.5 })
		end
		service(K, -8, 18)
		K:layer("trim")
		bar(K, 12, 0.4, 5.4, 8.6, 0.7, STEEL, "b")
		bar(K, 0, 20, 140.4, 1.2, 0.6, BL, "lr")
	end)
	-- roof units (the roof slopes: they sit a little sunk)
	for _, p in { { 40, 14, 14 }, { 12, 16, 14 }, { -22, 18, 16 } } do
		local yf, zf, yb = edge(p[1])
		local y = yf + (yb - yf) * (p[2] - zf) / (BZ - zf)
		ac(K, p[1], y - 1, p[2], p[3], 5, 9, 2)
	end
	return K
end

-- [/HR_Dealer]

-- [HR_Police]
function T.HR_Police(MK) -- shell: x -50..50, z -35..35, roof top 25.05; door x -8..8 up to 10.55
	local K = overlay(MK, "HR_Police", 100, 70, 118, { seed = 23, glow = "cool", lit = 0.5 })
	local C1, C2, C3, NV, BL, GOLD = "#d6dbe3", "#b4bcc8", "#8f98a8", "#1a2f63", "#2c66d8", "#e8b63c"
	local NB = "#1450f0"
	-- upper storeys: concrete block, a little wider than the ground floor
	local up = rect(105, 74, 0, -0.6)
	body(K, up, 25.4, 74, { col = C1, lip = C2, roof = "#8f98a6", lh = 2.6, ph = 3, g = 1, bottom = true })
	ring(K, rect(101.4, 71.4, 0, 0), 23.6, 1.2, 0.4, NB)
	band(K, up, 72.6, 0.9, 1.2, NB)
	sides(K, 0, -0.6, 105, 74, "lrk", function(w)
		facade(K, w, 26, 4, 11.4, { m = 4, n = floor(w / 9), wh = 6.4, sill = 0.55, out = 0.4, g1 = "#1b2c48", g2 = "#2c4f7c", run = 2, slab = { 1.4, 1, C2, 1, "trim" } })
		K:layer("trim")
		for i = -1, 1 do
			bar(K, i * w / 3.2, 25.4, 3.4, 46, 2, C2, "")
		end
	end)
	K:at(CF(0, 0, -37.6), function() -- front: deep fins, navy centre with the badge
		for _, sx in { -1, 1 } do
			K:at(CF(sx * 32, 0, 0), function()
				facade(K, 36, 26, 4, 11.4, { m = 0.5, n = 5, wh = 8, out = 0.4, g1 = "#1b2c48", g2 = "#2c4f7c", run = 2, slab = { 1, 1, C3, 1, "trim" }, fins = { 1, 2.8, 1.3, C1, 0 } })
			end)
		end
		K:layer("trim")
		bar(K, 0, 25.4, 26, 52.6, 3.4, NV, "")
		for _, sx in { -1, 1 } do
			neon(K, sx * 11.4, 27, 0.8, 49, 3.8, NB, "", 3.4)
		end
		local P = pen(K, 0, 45, 20, 20, 3.8, 0.4, "trim")
		P.to(0.5, 0.52)
		local star = {}
		for i = 0, 13 do
			local a, r = rad(90 + i * 180 / 7), if i % 2 == 0 then 0.5 else 0.33
			star[i + 1] = { cos(a) * r, sin(a) * r }
		end
		P.fan({ 0, 0 }, star, GOLD)
		P.arc(0, 0, 0.27, 0.27, 12, "#c98f27")
		P.arc(0, 0, 0.23, 0.23, 12, NV)
		P.poly({ { -0.13, 0.12 }, { -0.06, 0.12 }, { 0.025, -0.14 }, { -0.025, -0.14 } }, "#ffffff", true)
		P.poly({ { 0.06, 0.12 }, { 0.13, 0.12 }, { 0.025, -0.14 }, { -0.025, -0.14 } }, "#ffffff")
		K:sign("PROTECTING VERANO", 0, 40.5, -3.9, 20, 3.4, "f", { ink = "#ffffff", glow = true })
	end)
	-- ground floor front
	K:at(CF(0, 0, -35), function()
		K:layer("trim")
		for _, sx in { -1, 1 } do
			bar(K, sx * 29.7, 0.4, 41, 2.6, 0.9, C3, "")
			for _, x in { 11, 23, 35, 48.6 } do
				if sx > 0 or x < 34 then
					K:layer("trim")
					bar(K, sx * x, 0.4, 2.8, 23, 2, C2, "b")
				end
			end
			for _, x in { 17, 29, 41.6 } do
				if sx > 0 or x < 34 then
					window(K, sx * x, 4, 7.6, 10, { out = 0.3, t = 0.55, col = NV, ny = 2, lit = 1 })
				end
			end
			-- blue lanterns beside the door
			K:layer("trim"):color(hex(NV)):box(sx * 11, 7.2, -2.8, 0.8, 0.8, 1.8, { bottom = true }):box(sx * 11, 11.4, -3.8, 2.6, 0.6, 2.6, { bottom = true })
			K:layer("neon"):color(hex(NB)):box(sx * 11, 8, -3.8, 2, 3.4, 2, { bottom = true })
		end
		K:layer("trim")
		bar(K, 0, 11.2, 19.4, 1.6, 7.4, NV, "")
		neon(K, 0, 11, 20, 0.6, 7.7, NB, "", 7.2)
		bar(K, 0, 12.8, 19.2, 2.6, 0.8, C2, "")
		K:layer("trim")
		bar(K, 4, 15.4, 62, 7.6, 3, NV, "")
		letters(K, "VERANO POLICE", 4, 16.6, 5.2, 3.3, "#dfe9ff")
	end)
	-- glass stair tower with the word in lights
	K:layer("trim"):color(hex(C2)):box(-46, 0.4, -30, 23, 26, 27, { skip = "t" })
	K:color(hex(BL)):box(-46, 26, -30, 22, 68, 26, { bottom = true })
	K:color(hex(NV)):box(-46, 94, -30, 24, 3, 28, { bottom = true })
	band(K, rect(22, 26, -46, -30), 92.4, 1, 0.5, NB)
	K:at(CF(-46, 0, -43), function()
		K:layer("trim")
		bar(K, 0, 26, 13, 66, 0.8, NV, "b")
		lettersDown(K, "POLICE", 0, 90, 7.6, 10.4, 1.2, "#dfe9ff")
		for _, sx in { -1, 1 } do
			neon(K, sx * 7.4, 27, 0.8, 64, 1.1, NB, "")
		end
		window(K, 0, 5, 12, 14, { out = 0.7, t = 0.55, col = NV, nx = 2, ny = 2, lit = 1 })
	end)
	for _, q in { { -57, -30, 90, 27 }, { -35, -36, -90, 14 } } do
		K:at(CF(q[1], 0, q[2]) * ANG(0, rad(q[3]), 0), function()
			facade(K, q[4], 28, 5, 12.6, { m = 2, n = floor(q[4] / 6), wh = 10.4, out = 0.4, g1 = "#1e3f78", g2 = "#2f66b0", lit = 0.6, run = 2 })
		end)
	end
	K:at(CF(-46, 0, -17) * ANG(0, rad(180), 0), function()
		facade(K, 22, 78, 1, 13, { m = 2, n = 3, wh = 10, out = 0.4, g1 = "#1e3f78", g2 = "#2f66b0" })
	end)
	-- side yard: garage doors with blue chevrons; right side and back windows
	K:at(CF(50, 0, 0) * ANG(0, rad(-90), 0), function()
		K:layer("trim")
		bar(K, 0, 0.4, 70.6, 2.4, 0.4, C3, "")
		for i = -1, 1 do
			local x = i * 21
			bar(K, x, 0.4, 17, 13.6, 0.9, NV, "b")
			bar(K, x, 0.4, 14.6, 12, 1.2, "#e3e7ee", "b")
			for j = 0, 3 do
				bar(K, x, 1.6 + j * 2.8, 14.6, 0.5, 1.5, C3, "lr")
			end
			bar(K, x, 6.2, 14.6, 1.6, 1.7, BL, "lr")
		end
		bar(K, 0, 16, 70.6, 3.4, 0.7, NV, "")
		K:sign("PATROL GARAGE", 0, 17.7, -1, 30, 2.7, "f", { ink = "#ffffff", glow = true })
	end)
	K:at(CF(-50, 0, 8) * ANG(0, rad(90), 0), function()
		K:layer("trim")
		bar(K, 0, 0.4, 54, 2.4, 0.4, C3, "")
		for i = -2, 2 do
			window(K, i * 10.4, 6, 6.4, 9, { out = 0.3, t = 0.55, col = NV, ny = 2, lit = 0.6 })
		end
	end)
	K:at(CF(0, 0, 35) * ANG(0, rad(180), 0), function()
		K:layer("trim")
		bar(K, 0, 0.4, 100.6, 2.4, 0.4, C3, "")
		for i = -3, 3 do
			if i ~= 0 then
				window(K, i * 13, 12, 8, 6, { out = 0.3, t = 0.55, col = NV, lit = 0.4 })
				K:layer("trim")
				for j = -1, 1 do -- bars on the cell windows
					bar(K, i * 13 + j * 2, 12, 0.5, 6, 1, C3, "tb", 0.5)
				end
			end
		end
		service(K, 0, 14)
	end)
	-- roof: plant room, radio mast with cross arms, dishes
	K:layer("trim"):color(hex(C2)):box(16, 74, 8, 40, 10, 30, { top = hex("#8f98a6") })
	K:color(hex(NV)):box(16, 81.4, 8, 41, 1.4, 31, { skip = "tb" })
	ac(K, 6, 84, 8, 13, 4, 12, 1)
	ac(K, 24, 84, 8, 13, 4, 12, 1)
	mast(K, 40, 74, -20, 40, "red", 2)
	for i, y in { 92, 100, 107 } do
		K:layer("trim"):color(hex("#c3cad8")):box(40, y, -20, 13 - i * 2.6, 0.7, 0.7, { bottom = true }):box(40, y, -20, 0.7, 0.7, 13 - i * 2.6, { bottom = true })
	end
	dish(K, -18, 74, 18, 6, 30)
	dish(K, -30, 74, 4, 4.6, -40)
	-- flag in front of the door
	K:layer("trim"):color(hex("#e9edf3")):box(34, 0.4, -47, 0.9, 40, 0.9):color(hex(GOLD)):box(34, 40.4, -47, 1.8, 1.8, 1.8, { bottom = true })
	K:color(hex(C2)):box(34, 0.4, -47, 5, 1.4, 5)
	K:color(hex(BL)):box(40, 30.6, -47, 11, 8.4, 0.3, { bottom = true }):color(hex("#f4f7fa")):box(40, 34, -47, 11.1, 1.8, 0.5, { bottom = true }):color(hex(GOLD)):box(37, 33.4, -47, 3, 3, 0.7, { bottom = true })
	return K
end

-- [/HR_Police]

-- [HR_Corso]
-- A low sports car seen from the side, on a pen: u = length of the car.
local function carArt(P, u, body, glass, dark)
	local function sc(pts)
		for _, p in pts do
			p[1] *= u
			p[2] *= u
		end
		return pts
	end
	P.poly(sc({ { -0.5, 0.04 }, { 0.5, 0.04 }, { 0.5, 0.15 }, { 0.44, 0.19 }, { 0.2, 0.2 }, { -0.2, 0.18 }, { -0.47, 0.1 } }), body)
	P.poly(sc({ { -0.24, 0.165 }, { 0.38, 0.185 }, { 0.14, 0.255 }, { -0.01, 0.255 } }), body)
	P.poly(sc({ { -0.16, 0.178 }, { 0.02, 0.182 }, { 0.02, 0.24 }, { -0.01, 0.24 } }), glass, true)
	P.poly(sc({ { 0.05, 0.182 }, { 0.22, 0.19 }, { 0.13, 0.24 }, { 0.05, 0.24 } }), glass, true)
	P.poly(sc({ { 0.4, 0.19 }, { 0.5, 0.25 }, { 0.5, 0.27 }, { 0.38, 0.27 }, { 0.38, 0.25 }, { 0.44, 0.25 } }), dark, true)
	for _, x in { -0.3, 0.3 } do
		P.arc(x * u, 0.06 * u, 0.085 * u, 0.085 * u, 10, dark, nil, nil, true)
	end
	P.o += 0.3
	for _, x in { -0.3, 0.3 } do
		P.arc(x * u, 0.06 * u, 0.05 * u, 0.05 * u, 8, "#dfe6f2", nil, nil, true)
	end
	P.o += 0.3
end
function T.HR_Corso(MK) -- shell: x -64.8..64.8, z -41..40.8, old roof slab x +-70, z -52..44, y 22.6..24; back door x 45..51
	local K = overlay(MK, "HR_Corso", 143, 112, 52, { seed = 31, glow = "pink" })
	local W, W2, GR, OR = "#f3f5f9", "#dbe1ea", "#232735", "#ff6326"
	local HX = 71.5
	-- the roof is shaped like the car: nose, windscreen, long tail. Every profile point is linear in s = |x| / HX.
	local function prof(x)
		local u = math.abs(x) / HX
		local zf = -66 + 12 * u
		return {
			V(x, 22.4, zf + 5 - 4.2 * u), V(x, 27 - 1.4 * u, zf), V(x, 30.7 - 1.5 * u, zf + 3.5), V(x, 43 - 12 * u, -22 + 2 * u), V(x, 40 - 10 * u, 16), V(x, 29.5, 43), V(x, 23.4, 45),
		}
	end
	local cols = { GR, W, W, W, W2, GR }
	for _, e in { { HX, 0 }, { 0, -HX } } do
		local a, b = prof(e[1]), prof(e[2])
		K:layer("trim")
		for j = 1, 6 do
			K:quad(a[j], b[j], b[j + 1], a[j + 1], hex(cols[j]))
		end
		K:quad(V(e[1], 22.4, -41.1), V(e[2], 22.4, -41.1), b[1], a[1], hex(W2)) -- soffit
		K:layer("neon")
		local o = V(0, -0.5, -0.35)
		K:quad(a[2] + o, b[2] + o, b[2] + o + V(0, 1, 0), a[2] + o + V(0, 1, 0), hex("mag"))
		K:quad(a[2] + o, a[2] + o + V(0, 0, 1), b[2] + o + V(0, 0, 1), b[2] + o, hex("mag"))
		K:quad(a[2] + o + V(0, 1, 0), b[2] + o + V(0, 1, 0), b[2] + o + V(0, 1, 1), a[2] + o + V(0, 1, 1), hex("mag"))
	end
	for i = -3, 3 do -- downlights under the nose
		K:layer("neon"):color(hex("#ffe2b0")):box(i * 19, 22.1, -47, 7, 0.3, 1.4, { bottom = true, skip = "t" })
	end
	for _, x in { -HX, HX } do
		local p = prof(x)
		K:layer("trim")
		K:poly(if x < 0 then { p[1], p[7], p[6], p[5], p[4], p[3], p[2] } else p, hex(W2))
		K:at(CF(x, 0, 0) * ANG(0, rad(if x < 0 then 90 else -90), 0), function() -- side glass line and tail lamp
			local f = if x < 0 then -1 else 1 -- local x runs with -z on the left side, with +z on the right
			K:layer("trim")
			bar(K, f * -4, 25.4, 84, 0.9, 0.3, OR, "")
		end)
	end
	-- windscreen panes
	local xs = { -66, -52, -38, -24, -10, 10, 24, 38, 52, 66 }
	for i = 1, #xs - 1 do
		local a, b = prof(xs[i + 1] - 0.9), prof(xs[i] + 0.9)
		for r = 0, 1 do
			local t0, t1 = 0.06 + r * 0.46, 0.06 + r * 0.46 + 0.42
			local up = V(0, 0.35, -0.12)
			K:layer("lit")
			K:quad(a[3]:Lerp(a[4], t0) + up, b[3]:Lerp(b[4], t0) + up, b[3]:Lerp(b[4], t1) + up, a[3]:Lerp(a[4], t1) + up, glowColor(K))
		end
	end
	-- racing stripes over nose and roof
	for _, sx in { { 7.4, 3 }, { -3, -7.4 } } do
		local a, b = prof(sx[1]), prof(sx[2])
		K:layer("trim")
		for _, j in { 2, 4, 5, 6 } do
			local up = if j == 2 then V(0, 0.1, -0.3) elseif j == 6 then V(0, 0.1, 0.3) else V(0, 0.3, 0)
			K:quad(a[j] + up, b[j] + up, b[j + 1] + up, a[j + 1] + up, hex(OR))
		end
	end
	-- the name on a rail above the nose
	K:layer("trim"):color(hex(GR)):box(0, 31.8, -57, 80, 1, 1.4, { bottom = true })
	for i = -2, 2 do
		K:box(i * 18, 28.8, -57, 1, 3.2, 1, { skip = "t" })
		K:box(i * 18 + 4, 32.8, -56, 0.5, 8, 0.5, { skip = "t" })
	end
	K:box(0, 40.2, -56, 74, 0.5, 0.5, { bottom = true })
	K:at(CF(0, 0, -57), function()
		letters(K, "CORSO MARINA", 0, 33.2, 8, 0.6, "#ff3f9c", 0.9)
	end)
	-- rear wing with a red light bar
	K:layer("trim"):color(hex(GR)):box(-34, 29.5, 34, 1.6, 7.4, 6, { skip = "t", shift = { 0, 3 } }):box(34, 29.5, 34, 1.6, 7.4, 6, { skip = "t", shift = { 0, 3 } })
	K:color(hex(OR)):box(0, 36.6, 38, 98, 1.6, 9, { bottom = true, taper = { 1, 0.8 } })
	K:color(hex(GR)):box(-49.6, 34.8, 38, 1.4, 5.4, 10, { bottom = true }):box(49.6, 34.8, 38, 1.4, 5.4, 10, { bottom = true })
	K:at(CF(0, 0, 45) * ANG(0, pi, 0), function()
		neon(K, 0, 26, 130, 1.3, 0.3, "red", "", -1.2)
	end)

	-- side walls: dark gallery panels with a car in lights
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 64.8, 0, 0) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			bar(K, 0, 0.6, 82, 1.8, 0.5, GR, "")
			bar(K, 0, 4, 58, 15, 0.7, "#171a2c", "")
			K:layer("neon")
			frame(K, 0, 4.6, 56.4, 13.8, 0.6, 1.1, "mag", 0.5)
			local P = pen(K, 0, 4.6, 20, 13.8, 0.9, 0.25, "trim")
			P.to(0.5, 0.08)
			for i = 0, 2 do
				P.rect(-1.9 + i * 0.1, 0.1 + i * 0.22, 3.8 - i * 0.2, 0.05, "#5b2bd6", true)
			end
			P.o += 0.25
			P.to(0.5, 0.12)
			carArt(P, 2.7, if sx < 0 then "#ff6326" else "#19c6de", "#0f1424", "#0b0d18")
			K:layer("trim")
			for _, x in { -36, 36 } do
				bar(K, x, 0.6, 3, 21.8, 1.4, W2, "b")
				bar(K, x, 4, 1, 15, 1.8, OR, "")
			end
		end)
	end
	-- back: roller doors, vents, a lamp over the free service door (x 45..51 here)
	K:at(CF(0, 0, 40.8) * ANG(0, pi, 0), function() -- local x = -x
		K:layer("trim")
		bar(K, 10.8, 0.6, 108, 1.8, 0.5, GR, "")
		bar(K, -59, 0.6, 11.4, 1.8, 0.5, GR, "")
		for _, x in { -20, 4, 28 } do
			K:layer("trim")
			bar(K, x, 0.6, 18.4, 13.4, 0.7, GR, "b")
			bar(K, x, 0.6, 16, 12, 1, W2, "b")
			for i = 1, 4 do
				bar(K, x, 0.4 + i * 2.3, 16, 0.6, 1.4, "#aeb8c6", "lr")
			end
		end
		K:layer("trim")
		bar(K, 4, 15.4, 70, 4.6, 0.8, "#171a2c", "")
		K:sign("CORSO MARINA SERVICE", 4, 17.7, -1.1, 52, 3.6, "f", { ink = "#ffffff", glow = true })
		bar(K, 52, 3, 12, 14, 0.8, W2, "")
		bar(K, 52, 4, 10, 12, 1.1, "#171a2c", "")
		bar(K, -48, 11.2, 8, 0.8, 3, GR, "")
		neon(K, -48, 10.8, 6, 0.4, 2.6, "#ffdca0", "", 0.6)
	end)
	return K
end

-- [/HR_Corso]

-- [HR_Heron]
-- A heron at the water's edge, on a pen: u = its height, facing the viewer's left.
local function heronArt(P, u, col, beak)
	local function sc(...)
		local t = {}
		for i, p in { ... } do
			t[i] = { p[1] * u, p[2] * u }
		end
		return t
	end
	P.poly(sc({ 0.07, 0.36 }, { 0.09, 0.0 }, { 0.115, 0.0 }, { 0.1, 0.36 }), col, true)
	P.poly(sc({ 0.13, 0.38 }, { 0.17, 0.18 }, { 0.12, 0.0 }, { 0.145, 0.0 }, { 0.2, 0.18 }, { 0.165, 0.38 }), col, true)
	P.poly(sc({ -0.13, 0.48 }, { -0.04, 0.36 }, { 0.12, 0.32 }, { 0.46, 0.27 }, { 0.3, 0.42 }, { 0.12, 0.54 }, { -0.04, 0.57 }), col, true)
	P.poly(sc({ -0.13, 0.48 }, { -0.05, 0.56 }, { -0.12, 0.68 }, { -0.19, 0.65 }), col, true)
	P.poly(sc({ -0.19, 0.65 }, { -0.12, 0.66 }, { -0.05, 0.82 }, { -0.1, 0.85 }), col, true)
	P.poly(sc({ -0.1, 0.82 }, { -0.05, 0.82 }, { -0.09, 0.95 }, { -0.15, 0.93 }), col, true)
	P.arc(-0.13 * u, 0.94 * u, 0.06 * u, 0.045 * u, 8, col, nil, nil, true)
	P.poly(sc({ -0.09, 0.93 }, { 0.13, 0.86 }, { -0.09, 0.98 }), col, true)
	P.poly(sc({ -0.18, 0.96 }, { -0.4, 0.89 }, { -0.18, 0.915 }), beak, true)
	P.o += 0.3
end
function T.HR_Heron(MK) -- shell: x -40.8..40.8, z -27.8..27.8, roof top 21.8; gate x -15..15 up to 14.6; side door on -x, z .5..5.5
	local K = overlay(MK, "HR_Heron", 84, 58, 48, { seed = 9, glow = "warm" })
	local BR, BD, ST, GR, VI = "#a34a35", "#7b3527", "#e2d3b6", "#2a2e3d", "#8a5cf0"
	-- stepped front parapet with a stone edge
	K:layer("trim")
	for _, p in { { 0, 82.6, 21.8, 26 }, { 0, 56, 26, 31 }, { 0, 32, 31, 38 } } do
		K:color(hex(BR)):box(p[1], p[3], -27, p[2], p[4] - p[3], 2.4, { skip = "t" })
		K:color(hex(ST)):box(p[1], p[4], -27, p[2] + 1.4, 1.2, 3.6, { bottom = true })
	end
	K:color(hex(BR)):box(0, 20.9, -28.4, 82.6, 0.9, 0.8, { bottom = true })
	for _, e in { { -40.4, 1.2, 2.4, 54 }, { 40.4, 1.2, 2.4, 54 }, { 0, 27.4, 82.6, 2.4 } } do -- low parapet round the other sides
		K:color(hex(BR)):box(e[1], 20.6, e[2], e[3] + 0.6, 4, e[4], { bottom = true })
		K:color(hex(ST)):box(e[1], 24.6, e[2], e[3] + 1.6, 0.9, e[4] + 0.6, { bottom = true })
	end

	K:at(CF(0, 0, -27.8), function() -- front
		K:layer("trim")
		for _, sx in { -1, 1 } do
			bar(K, sx * 28.6, 0.6, 24.4, 3, 0.7, BD, "")
			for _, x in { 28.4, 39.3 } do
				bar(K, sx * x, 0.6, 3.2, 20.4, 1.4, BD, "b")
				bar(K, sx * x, 19.4, 4, 1.6, 1.9, ST, "")
			end
			window(K, sx * 33.9, 6, 6, 8.6, { out = 0.3, t = 0.6, col = GR, sill = ST, nx = 2, ny = 3, lit = 1 })
			window(K, sx * 22.2, 6, 6, 8.6, { out = 0.3, t = 0.6, col = GR, sill = ST, nx = 2, ny = 3, lit = 1 })
			-- hazard jambs beside the gate
			K:layer("trim")
			bar(K, sx * 17.2, 0.6, 2.2, 14.6, 1.9, "#f0b429", "b")
			for i = 0, 3 do
				local y = 1.6 + i * 3.7
				K:poly({ V(sx * 17.2 + 1.1, y, -2.15), V(sx * 17.2 - 1.1, y + 1.4, -2.15), V(sx * 17.2 - 1.1, y + 3.1, -2.15), V(sx * 17.2 + 1.1, y + 1.7, -2.15) }, hex("#20222c"))
			end
		end
		bar(K, 0, 15.2, 50, 6, 1.6, GR, "")
		K:layer("neon")
		frame(K, 0, 15.6, 48.6, 5.2, 0.45, 2, VI, 1.4)
		letters(K, "NIGHT HERON", 0, 16.1, 4.2, 2, "#d9d2ff")
	end)
	K:at(CF(0, 0, -28.2), function() -- moon and heron on the parapet
		local P = pen(K, 0, 21.9, 15.6, 15.6, 0.3, 0.3)
		P.to(0.5, 0.5)
		P.arc(0, 0, 0.5, 0.5, 18, VI)
		P.arc(0, 0, 0.45, 0.45, 18, "#ffe9b0")
		P.poly({ { -0.42, -0.16 }, { -0.28, -0.35 }, { 0, -0.45 }, { 0.28, -0.35 }, { 0.42, -0.16 } }, "#1c8fb8")
		P.to(0.52, 0.17)
		heronArt(P, 0.68, "#160f38", "#ff7a2e")
		K:sign("GARAGE", 21.4, 28.5, -0.4, 9.5, 3, "f", { ink = "#ffe9b0", glow = true })
		K:sign("24 H", -21.4, 28.5, -0.4, 9.5, 3, "f", { ink = "#ffe9b0", glow = true })
	end)

	-- the painted wall (+x): night river with a heron
	K:at(CF(40.8, 0, 0) * ANG(0, rad(-90), 0), function()
		K:layer("trim")
		for _, x in { -26.2, 26.2 } do
			bar(K, x, 0.6, 3.2, 20, 1.2, BD, "b")
		end
		local P, w = pen(K, 0, 1.6, 18.6, 18.6, 0.25, 0.2, "trim"), 49 / 18.6 / 2 -- u = the wall's height, w = half its width
		P.to(0.5, 0)
		for i, c in { "#0f6d8c", "#12557f", "#2a2f7a", "#43298a", "#6a2f98" } do
			P.rect(-w, (i - 1) * 0.2, w * 2, 0.2, c, i < 5)
		end
		P.arc(0.62, 0.63, 0.27, 0.27, 14, "#ffe3a3")
		for i, r in { { -1.15, 0.12, 0.5 }, { -0.25, 0.05, 0.7 }, { 0.55, 0.15, 0.45 } } do -- ripples
			P.rect(r[1], r[2], r[3], 0.022, "#5fd0dc", i < 3)
		end
		for i, r in { { -1.24, 0.5 }, { -1.15, 0.66 }, { -1.05, 0.42 }, { 1.03, 0.6 }, { 1.13, 0.74 }, { 1.22, 0.48 } } do -- reeds
			local x = r[1]
			P.poly({ { x - 0.018, 0 }, { x + 0.018, 0 }, { x + 0.045, r[2] }, { x + 0.02, r[2] } }, "#0d2a33", true)
			P.poly({ { x + 0.012, r[2] - 0.12 }, { x + 0.055, r[2] - 0.12 }, { x + 0.065, r[2] + 0.06 }, { x + 0.022, r[2] + 0.06 } }, "#8a4b2c", i < 6)
		end
		for i, q in { { -0.75, 0.86 }, { -0.4, 0.74 }, { -0.95, 0.6 }, { 0.15, 0.88 }, { 1.0, 0.86 }, { -0.1, 0.9 } } do
			P.rect(q[1], q[2], 0.025, 0.025, "#ffffff", i < 6)
		end
		local S = pen(K, 4, 1.6, 18.6, 18.6, P.o, 0.3, "trim")
		S.to(0.5, 0.06)
		heronArt(S, 0.82, "#f2f0ff", "#ff9a3d")
	end)
	-- side with the free door (-x)
	K:at(CF(-40.8, 0, 0) * ANG(0, rad(90), 0), function() -- local x = -z: the door is at -5.5..-0.5
		K:layer("trim")
		bar(K, 13.4, 0.6, 27, 3, 0.7, BD, "")
		bar(K, -17.2, 0.6, 20.4, 3, 0.7, BD, "")
		for _, x in { -26.2, -12, 6, 26.2 } do
			bar(K, x, 0.6, 3, 20, 1.2, BD, "b")
		end
		for _, x in { -19, 11.5, 20 } do
			window(K, x, 8, 6, 8, { out = 0.3, t = 0.6, col = GR, sill = ST, nx = 2, ny = 2, lit = 0.6 })
		end
		K:layer("trim")
		bar(K, -3, 11.2, 9, 0.8, 3.4, GR, "")
		neon(K, -3, 10.8, 6, 0.4, 3, VI, "", 0.6)
	end)
	-- back: two roller doors and high windows
	K:at(CF(0, 0, 27.8) * ANG(0, pi, 0), function()
		K:layer("trim")
		bar(K, 0, 0.6, 82, 3, 0.6, BD, "")
		for i = -2, 2 do
			bar(K, i * 19.6, 0.6, 3.2, 20, 1.3, BD, "b")
		end
		for _, x in { -9.8, 9.8 } do
			K:layer("trim")
			bar(K, x, 0.6, 14, 12.6, 0.8, "#8d95a5", "b")
			for i = 1, 4 do
				bar(K, x, 0.8 + i * 2.4, 13, 0.6, 1.2, "#6d7585", "lr")
			end
			bar(K, x, 13.2, 16, 1.1, 1.6, "#f0b429", "")
		end
		for _, x in { -29.4, 29.4 } do
			window(K, x, 7, 11, 8, { out = 0.3, t = 0.6, col = GR, sill = ST, nx = 3, ny = 2, lit = 0.7 })
		end
	end)
	-- roof: water tank, chimney, vents (the skylights stay free)
	tank(K, 28, 21.8, 21.5, 5.4, 9.5, "#a0673f")
	K:layer("trim"):color(hex(BD)):box(-31, 21.8, 21, 4.4, 17, 4.4):color(hex(ST)):box(-31, 38.8, 21, 5.6, 1.2, 5.6, { bottom = true }):color(hex(GR)):cyl(-31, 40, 21, 1.4, 2.4, 8)
	ac(K, 0, 21.8, 21, 11, 4.6, 7, 1)
	for _, x in { -12, 12 } do
		K:layer("trim"):color(hex("#aab2c0")):cyl(x, 21.8, 0, 1.3, 3.4, 8, { noTop = true }):color(hex(GR)):cyl(x, 25.2, 0, 2, 1.2, 8, { r2 = 0.4, bottom = true })
	end
	-- new skins for the stacked containers beside the garage
	local skins = { { -62, 0.6, 31, "#e0722e" }, { -62, 0.6, 4, "#2a7fb8" }, { -62, 0.6, -23, "#7b45c8" }, { -61.7, 9.6, 31, "#1f9e8c" }, { -61.7, 9.6, 4, "#e8b832" }, { -61.7, 9.6, -23, "#d8433a" } }
	for i, c in skins do
		local x, y, z = c[1], c[2], -c[3]
		K:layer("trim"):color(hex(c[4])):box(x, y, z, 9.9, if y > 5 then 9.2 else 9, 24.3)
		local d = mix(c[4], "#000000", 0.28)
		for _, sx in { -1, 1 } do
			for j = -3, 3 do
				K:color(d):box(x + sx * 5.05, y + 0.9, z + j * 3.3, 0.5, 7.2, 1.3, { skip = if sx > 0 then "ltb" else "rtb" })
			end
			K:color(d):box(x + sx * 5, y, z, 0.7, 0.8, 24.6):box(x + sx * 5, y + 8.2, z, 0.7, 0.8, 24.6, { bottom = true })
		end
		for _, sz in { -1, 1 } do
			K:color(mix(c[4], "#ffffff", 0.12)):box(x - 2.3, y + 0.9, z + sz * 12.3, 4, 7.2, 0.5):box(x + 2.3, y + 0.9, z + sz * 12.3, 4, 7.2, 0.5)
		end
	end
	-- pole sign: a tyre with a neon rim
	K:layer("trim"):color(hex(GR)):box(62, 0.6, -46, 1.6, 21, 1.6, { skip = "t" }):box(62, 0.6, -46, 4, 1.2, 4)
	K:at(CF(62, 26, -46), function()
		K:at(ANG(0, rad(90), 0), function()
			K:color(hex("#20222c")):wheel(0, 0, 0, 7, 3, 16)
		end)
		for _, k in { 0, 180 } do
			K:at(ANG(0, rad(k), 0) * CF(0, 0, -1.5), function()
				local P = pen(K, 0, -5, 10, 10, 0.2, 0.25)
				P.to(0.5, 0.5)
				P.arc(0, 0, 0.5, 0.5, 14, VI)
				P.arc(0, 0, 0.43, 0.43, 14, "#1b1440")
				K:sign("TIRES\nREPAIR\n24 H", 0, 0, -0.9, 6.6, 6.6, "f", { ink = "#ffe9b0", glow = true })
			end)
		end
	end)
	return K
end

-- [/HR_Heron]

-- [HR_Casino]
-- A tern in flight, on a pen: u = wing span, flying to the viewer's left.
local function ternArt(P, u, c1, c2, cap, beak)
	local function sc(...)
		local t = {}
		for i, p in { ... } do
			t[i] = { p[1] * u, p[2] * u }
		end
		return t
	end
	P.poly(sc({ 0.12, -0.02 }, { 0.2, -0.05 }, { 0.44, -0.06 }, { 0.27, 0.0 }), c2, true) -- forked tail
	P.poly(sc({ 0.1, -0.05 }, { 0.36, -0.2 }, { 0.2, -0.04 }, { 0.12, -0.01 }), c2, true)
	P.poly(sc({ -0.1, 0.02 }, { 0.08, -0.03 }, { 0.3, 0.13 }, { 0.5, 0.44 }, { 0.2, 0.24 }), c1, true) -- far wing
	P.poly(sc({ -0.16, 0.0 }, { 0.02, 0.02 }, { -0.12, 0.26 }, { -0.44, 0.48 }, { -0.28, 0.16 }), c1, true) -- near wing
	P.o += 0.35
	P.poly(sc({ -0.1, 0.03 }, { 0.04, 0.0 }, { 0.24, 0.12 }, { 0.4, 0.31 }, { 0.16, 0.16 }), c2, true)
	P.poly(sc({ -0.12, 0.02 }, { 0.0, 0.03 }, { -0.14, 0.2 }, { -0.36, 0.39 }, { -0.22, 0.14 }), c2, true)
	P.o += 0.35
	P.poly(sc({ -0.25, -0.02 }, { -0.12, -0.08 }, { 0.06, -0.075 }, { 0.2, -0.03 }, { 0.06, 0.035 }, { -0.12, 0.05 }, { -0.23, 0.045 }), "#fff3d8")
	P.arc(-0.255 * u, 0.018 * u, 0.055 * u, 0.047 * u, 10, "#fff3d8")
	P.poly(sc({ -0.312, 0.02 }, { -0.19, 0.035 }, { -0.205, 0.062 }, { -0.25, 0.07 }, { -0.295, 0.055 }), cap)
	P.poly(sc({ -0.303, 0.022 }, { -0.42, -0.012 }, { -0.3, -0.006 }), beak)
end
function T.HR_Casino(MK) -- shell: podium x -91..91, z 52..175, roof top 30.6, entrance x -17..17 up to 16.6; back exit x 16..24; tower x -76.5..76.5, z 186.5..237.5, top 260.6
	local K = overlay(MK, "HR_Casino", 200, 240, 345, { seed = 77, glow = "warm", lit = 0.45 })
	local GOLD, GD, CR, NV, AMB, WINE = "#e6b144", "#b97f22", "#f3e6cc", "#1d1836", "#e07c08", "#7a1f3a"

	-- hotel tower ----------------------------------------------------------------------------------------------------
	for _, f in { { 188.8, 0, 30 }, { 235.2, 180, 14 } } do -- front and back
		K:at(CF(0, 0, f[1]) * ANG(0, rad(f[2]), 0), function()
			for k = 2, 18 do
				for b = -5, 4 do
					if K.rng:NextNumber() < 0.42 then
						K:layer("lit")
						pane(K, b * 15 + 7.5, 12 * k + 3.8, 12.4, 8.8, 0.1, glowColor(K))
					end
				end
			end
			for i = -5, 5 do -- gold fins with a light in front, the tops make a crest
				local x = i * 15
				local tip = 262 + (if i % 2 == 0 then 0 else 4)
				K:layer("trim")
				bar(K, x, f[3], if i % 2 == 0 then 1.8 else 3, 231.5 - f[3], 4.6, if i % 2 == 0 then CR else GOLD, "b")
				bar(K, x, 252, 3, tip - 252, 5, GOLD, "b", -1)
				K:layer("neon")
				bar(K, x, f[3], if i % 2 == 0 then 0.6 else 1.2, 231 - f[3], 5, if i % 2 == 0 then "mag" else AMB, "tb", 4.4)
				bar(K, x, 254, 1.2, tip - 255, 5.4, AMB, "b", 4.8)
			end
			K:layer("trim") -- the name across the top floors
			bar(K, 0, 231.4, 156, 20.6, 6.4, NV, "")
			bar(K, 0, 230, 158, 1.8, 7.2, GOLD, "")
			bar(K, 0, 251.6, 158, 1.8, 7.2, GOLD, "")
			letters(K, "GOLDEN TERN", 0, 235, 13.4, 6.9, "#f0950c")
		end)
	end
	band(K, rect(153, 51, 0, 212), 258.6, 1.2, 1.6, AMB)
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 76.6, 0, 212) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			bar(K, 0, 20, 24, 231, 1, NV, "b")
			for _, x in { -12.6, 12.6 } do
				bar(K, x, 20, 2.4, 233, 2.2, GOLD, "b")
			end
			bar(K, 0, 230, 52, 1.8, 1.6, GOLD, "")
			bar(K, 0, 251.6, 58, 1.8, 2.4, GOLD, "")
			lettersDown(K, "CASINO", 0, 222, 15, 24, 1.4, "#f0950c")
			neon(K, 0, 74, 15, 1.2, 1.5, "mag", "lr")
			neon(K, 0, 70, 15, 1.2, 1.5, AMB, "lr")
			neon(K, 0, 66, 15, 1.2, 1.5, "mag", "lr")
			for _, x in { -25.2, 25.2 } do
				neon(K, x, 14, 1.4, 238, 0.7, AMB, "tb")
			end
		end)
	end
	-- penthouse skin and the bird above the city
	K:layer("trim"):color(hex(NV)):box(0, 255.5, 212, 112, 17.6, 36):color(hex(GOLD)):box(0, 273.1, 212, 115, 1.8, 39, { bottom = true })
	for _, x in { -24, 0, 24 } do
		K:color(hex("#3b3560")):box(x, 274.9, 212, 2, 26, 2, { skip = "t" })
	end
	K:box(0, 284, 212, 54, 1.4, 1.4, { bottom = true })
	for _, k in { 0, 180 } do
		K:at(CF(0, 299, 212) * ANG(0, rad(k), 0) * CF(0, 0, -1.4), function()
			K:layer("trim")
			local P = pen(K, 0, -34, 68, 68, 0, 0.35)
			P.to(0.5, 0.42)
			ternArt(P, 1.52, "#ffb52e", "#e2761a", "#1a1430", "#ff4a2a")
		end)
	end

	-- podium ---------------------------------------------------------------------------------------------------------
	K:at(CF(0, 0, 50.5), function() -- front: light tubes on the old fins
		for i = 2, 7 do
			for _, sx in { -1, 1 } do
				K:layer("trim")
				bar(K, sx * i * 12, 0.6, 2.4, 28.8, 0.5, GOLD, "b", -2.8)
				neon(K, sx * i * 12, 2.6, 0.8, 24.6, 0.9, if i % 2 == 0 then AMB else "mag", "", 0.4)
			end
		end
		K:layer("trim")
		for _, sx in { -1, 1 } do
			bar(K, sx * 90.5, 0.6, 5, 38, 2.4, GOLD, "b", -4)
			neon(K, sx * 90.5, 3, 1.2, 33, 2.9, AMB, "", 2.3)
		end
		K:layer("trim")
		bar(K, 0, 29.4, 186, 5.6, 1.6, GOLD, "")
		neon(K, 0, 31.4, 184, 1.4, 2.1, AMB, "", 1.5)
	end)
	-- art-deco fan over the entrance
	K:at(CF(0, 0, 49.4), function()
		K:layer("trim")
		for i = 1, 5 do
			for _, sx in { -1, 1 } do
				local x, top = sx * (25 + i * 7), 65 - i * 5.2
				bar(K, x, 34, 6, top - 34, 3 - i * 0.4, if i % 2 == 1 then WINE else NV, "b", -3)
				bar(K, x, top, 7, 1.4, 3.6 - i * 0.4, GOLD, "", -3)
				neon(K, x, 35, 0.9, top - 36, 3.4 - i * 0.4, if i % 2 == 1 then AMB else "mag", "", 2.8 - i * 0.4)
			end
		end
		K:layer("trim")
		bar(K, 0, 30, 57, 42, 4, NV, "b", -3)
		bar(K, 0, 72, 60, 2, 5, GOLD, "", -3.4)
		bar(K, 0, 74, 40, 3, 4, NV, "", -3)
		bar(K, 0, 77, 43, 1.8, 5, GOLD, "", -3.4)
		K:layer("neon")
		frame(K, 0, 35.4, 53.4, 35, 1, 4.6, AMB, 4)
		letters(K, "CASINO", 0, 38.4, 9.4, 4.6, "#f0950c")
		local P = pen(K, 0, 49, 22, 22, 4.4, 0.3)
		P.to(0.5, 0.4)
		ternArt(P, 1.55, "#ffb52e", "#e2761a", "#1a1430", "#ff4a2a")
	end)
	-- marquee round the canopy: gold rim, bulbs, light line
	local mq = { { 0, 10.6, 80, 0 }, { -38.6, 31.4, 40, 90 }, { 38.6, 31.4, 40, -90 } }
	for i, q in mq do
		K:at(CF(q[1], 0, q[2]) * ANG(0, rad(q[4]), 0), function()
			K:layer("trim")
			bar(K, 0, 17.2, q[3], 6, 1.4, WINE, "", -0.4)
			bar(K, 0, 23.2, q[3] + 1.4, 1.2, 2, GOLD, "", -1)
			bar(K, 0, 16.2, q[3] + 1.4, 1.2, 2, GOLD, "", -1)
			local n = floor(q[3] / 4)
			K:layer("neon"):color(hex("#ffd27a"))
			for j = 1, n do
				local x = -q[3] / 2 + (j - 0.5) * q[3] / n
				if i > 1 or math.abs(x) > 23 then
					K:panel("f", x, 19.3, 1.5, 1.5, 0, 1.7)
				end
				K:panel("f", x, 16.4, 0.8, 0.8, 0, 2.3)
				K:panel("f", x, 23.4, 0.8, 0.8, 0, 2.3)
			end
		end)
	end
	K:sign("CASINO  -  HOTEL  -  SHOWS", 0, 20.2, 8.9, 43, 4.6, "f", { ink = "#ffe2a0", glow = true })

	-- podium sides: gold pilasters, arched panels, show posters
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 91, 0, 114) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			bar(K, 0, 0.6, 121, 2.6, 0.8, WINE, "")
			bar(K, 0, 28, 121.6, 4.6, 1.6, GOLD, "")
			neon(K, 0, 29.6, 120, 1.2, 2.1, AMB, "", 1.5)
			for i = -4, 4 do
				K:layer("trim")
				bar(K, i * 14.6, 3.2, 2.6, 24.8, 1.3, GOLD, "b")
			end
			for i = 0, 7 do
				local x = (i - 3.5) * 14.6
				if i == 1 or i == 4 or i == 6 then
					screen(K, x, 6, 9.4, 17, 0.7, ({ [1] = "sunset", [4] = "planet", [6] = "cat" })[i], AMB, 0.7)
				else
					K:layer("lit")
					pane(K, x, 5, 8.4, 15, 0.4, "#b38a58")
					K:poly({ V(x + 4.2, 20, -0.4), V(x - 4.2, 20, -0.4), V(x - 2.6, 23, -0.4), V(x, 24.2, -0.4), V(x + 2.6, 23, -0.4) }, hex("#b38a58"))
					K:layer("trim")
					bar(K, x, 5, 0.7, 19, 0.9, GOLD, "tb")
					bar(K, x, 12, 8.4, 0.7, 0.9, GOLD, "lr")
					bar(K, x, 3.8, 10.4, 1.2, 1.5, CR, "")
				end
			end
		end)
	end
	-- podium back beside the free exit (x 16..24), service yard
	K:at(CF(0, 0, 175) * ANG(0, pi, 0), function() -- local x = -x: the exit is at -24..-16
		K:layer("trim")
		bar(K, 0, 26, 183, 4.6, 1.2, GOLD, "")
		for _, q in { { 38.6, 105 }, { -58.6, 65 } } do
			bar(K, q[1], 0.6, q[2], 2.6, 0.8, WINE, "")
		end
		service(K, 10, 14)
		service(K, 34, 14)
		service(K, 58, 14)
		K:layer("trim")
		bar(K, -20, 11.8, 11, 1, 3.6, GOLD, "")
		neon(K, -20, 11.2, 8, 0.5, 3, "#ffe2b0", "", 0.6)
	end)
	-- tower lobby at the back
	K:at(CF(0, 0, 237.6) * ANG(0, pi, 0), function()
		for i = -2, 2 do
			K:layer("lit")
			pane(K, i * 11, 1, 10, 11, 0.4, "#bd9c72")
			K:layer("trim")
			bar(K, i * 11 + 5.5, 0.6, 1.2, 12, 1.2, GOLD, "tb")
		end
		K:layer("trim")
		bar(K, -27.5, 0.6, 1.2, 12, 1.2, GOLD, "tb")
		bar(K, 0, 12.4, 62, 3.4, 12, WINE, "", 0)
		neon(K, 0, 13.2, 62.6, 1.4, 12.5, AMB, "", 11.8)
		K:sign("HOTEL LOBBY", 0, 18.6, -11.6, 34, 5, "f", { ink = "#ffe2a0", glow = true })
	end)
	-- roof of the podium: glass pyramid, machines
	K:layer("trim"):color(hex(GOLD)):box(0, 30.6, 112, 50, 1.6, 50)
	K:layer("lit")
	for q = 0, 3 do
		K:at(CF(0, 32.2, 112) * ANG(0, rad(q * 90), 0), function()
			K:tri(V(23.6, 0, -23.6), V(-23.6, 0, -23.6), V(0, 20, 0), hex("#b38a58"))
		end)
	end
	for q = 0, 3 do
		local a = rad(45 + q * 90)
		local p, tip = V(cos(a) * 33.4, 32.2, 112 + sin(a) * 33.4), V(0, 52.4, 112)
		local d = V(-sin(a), 0, cos(a)) * 0.7
		K:layer("trim"):color(hex(GOLD))
		K:quad(p - d + V(0, 0.5, 0), tip + V(0, 0.5, 0), tip + V(0, 0.5, 0), p + d + V(0, 0.5, 0))
	end
	K:color(hex(GOLD)):box(0, 51.6, 112, 2, 2.4, 2)
	for _, sx in { -1, 1 } do
		ac(K, sx * 62, 30.6, 96, 22, 7, 12, 2)
		ac(K, sx * 62, 30.6, 130, 22, 7, 12, 2)
	end
	return K
end

-- [/HR_Casino]

-- [HR_Hangar]
-- A pelican in profile, looking to the viewer's left.
local function pelicanArt(P, u, wing, beak)
	local function sc(...)
		local t = {}
		for i, p in { ... } do
			t[i] = { p[1] * u, p[2] * u }
		end
		return t
	end
	P.poly(sc({ 0.3, -0.1 }, { 0.5, -0.02 }, { 0.36, -0.2 }, { 0.2, -0.24 }), "#ffffff", true)
	P.arc(0.1 * u, -0.13 * u, 0.3 * u, 0.19 * u, 12, "#ffffff", nil, nil, true)
	P.poly(sc({ -0.2, -0.14 }, { 0.06, -0.02 }, { -0.06, 0.12 }, { -0.1, 0.34 }, { -0.21, 0.34 }, { -0.2, 0.12 }), "#ffffff", true)
	P.arc(-0.17 * u, 0.33 * u, 0.09 * u, 0.09 * u, 10, "#ffffff")
	P.poly(sc({ -0.2, 0.3 }, { -0.5, 0.12 }, { -0.44, 0.02 }, { -0.34, 0.0 }, { -0.2, 0.14 }), "#f5a623", true)
	P.o += 0.3
	P.poly(sc({ -0.19, 0.38 }, { -0.54, 0.13 }, { -0.5, 0.11 }, { -0.19, 0.28 }), beak)
	P.arc(-0.17 * u, 0.36 * u, 0.022 * u, 0.022 * u, 6, "#0d2a33", nil, nil, true)
	P.poly(sc({ -0.02, -0.04 }, { 0.12, -0.2 }, { 0.44, -0.16 }, { 0.3, 0.0 }, { 0.12, 0.05 }), wing)
end
function T.HR_Hangar(MK) -- shell: x -79..79, z 39..147, walls 42.6 high, ridge 52; door opening x -51..51 up to 34.6; the plane's tail stands at z < 24
	local K = overlay(MK, "HR_Hangar", 184, 320, 72, { seed = 31, glow = "cool", lit = 0.55 })
	local TL, TD, W, ST, GR, OR = "#1c8b92", "#0f5560", "#eef2f4", "#7d8998", "#c5ced8", "#ff8a1f"
	local AQ = "#12a99c"
	local HW, Y0, RISE, ZF, ZB, NS = 86, 40, 27, 30, 152, 14
	local function at(i, r) -- point i of the arch, r = how far inside the skin
		local a = pi - pi * i / NS
		return cos(a) * (HW - r), Y0 + sin(a) * (RISE - r)
	end
	-- roof skin: white panels, a teal field, two rows of skylights; ribs
	for i = 0, NS - 1 do
		local x1, y1 = at(i, 0)
		local x2, y2 = at(i + 1, 0)
		local sky = i == 4 or i == 9
		local function piece(z1, z2, c, layer, up)
			K:layer(layer or "trim")
			local u = up or 0
			K:quad(V(x1, y1 + u, z1), V(x1, y1 + u, z2), V(x2, y2 + u, z2), V(x2, y2 + u, z1), hex(c))
		end
		piece(ZF, ZB, if i % 2 == 0 then W else GR)
		if sky then
			for k = 0, 3 do
				piece(46 + k * 25, 64 + k * 25, "#7fb0c0", "lit", 0.35)
			end
		end
		local u1, v1 = at(i, 1.6)
		local u2, v2 = at(i + 1, 1.6)
		K:layer("trim") -- rim and soffit, front and back
		K:quad(V(x2, y2, ZF), V(x1, y1, ZF), V(u1, v1, ZF), V(u2, v2, ZF), hex(TL))
		K:quad(V(x1, y1, ZB), V(x2, y2, ZB), V(u2, v2, ZB), V(u1, v1, ZB), hex(TL))
		K:quad(V(u1, v1, ZF), V(u2, v2, ZF), V(u2, v2, 39), V(u1, v1, 39), hex(TD))
		K:quad(V(u1, v1, 147), V(u2, v2, 147), V(u2, v2, ZB), V(u1, v1, ZB), hex(TD))
		for _, z in { 38, 70, 112, 145 } do -- standing ribs
			local o1, p1 = at(i, -1)
			local o2, p2 = at(i + 1, -1)
			K:quad(V(o1, p1, z - 1), V(o1, p1, z + 1), V(o2, p2, z + 1), V(o2, p2, z - 1), hex(TL))
			K:quad(V(o2, p2, z - 1), V(o1, p1, z - 1), V(x1, y1, z - 1), V(x2, y2, z - 1), hex(TD))
			K:quad(V(o1, p1, z + 1), V(o2, p2, z + 1), V(x2, y2, z + 1), V(x1, y1, z + 1), hex(TD))
		end
	end
	-- ridge monitor with lights, vents
	K:layer("trim"):color(hex(TL)):box(0, 64, 91, 16, 5.6, 44):color(hex(W)):box(0, 69.6, 91, 19, 1, 47, { bottom = true })
	for _, s in { -1, 1 } do
		K:at(CF(s * 8, 0, 91) * ANG(0, rad(-90 * s), 0), function()
			K:layer("lit")
			for k = -2, 2 do
				pane(K, k * 8.4, 66, 7.2, 3, 0.2, glowColor(K))
			end
		end)
	end
	for _, z in { 52, 128 } do
		K:layer("trim"):color(hex(ST)):cyl(0, 66, z, 3, 3.4, 8):color(hex(W)):cyl(0, 69.4, z, 4.2, 1.2, 8, { r2 = 2, bottom = true })
	end
	mast(K, 0, 70.6, 72, 7, "red", 1)

	-- gables: glass behind a white bowstring truss in front, sheet metal with the pelican at the back
	local function gable(z, back, col)
		K:at(CF(0, 0, z) * ANG(0, if back then pi else 0, 0), function()
			local P = pen(K, 0, 0, 10, 10, 0, 0.2, "trim")
			P.to(0.5, 0)
			local pts = {}
			for i = 0, NS do
				local x, y = at(i, 1.2)
				pts[i + 1] = { x / 10, y / 10 }
			end
			P.poly(pts, col)
		end)
	end
	gable(36.6, false, "#22475c")
	gable(149.4, true, W)
	gable(36.7, true, "#33485c") -- the same, seen from inside
	gable(149.3, false, "#aeb9c6")
	K:at(CF(0, 0, 36.6), function()
		for i = 0, 9 do -- lit panes in the glass
			local x = -49.5 + i * 11
			local top = Y0 + (RISE - 1.2) * sqrt(1 - ((math.abs(x) + 5.5) / (HW - 1.2)) ^ 2)
			if K.rng:NextNumber() < 0.6 and math.abs(x) > 12 then
				K:layer("lit")
				pane(K, x, 44, 9.6, top - 46.4, 0.35, glowColor(K))
			end
		end
		K:layer("trim")
		local inner = {}
		for i = 0, NS do
			local a = pi - pi * i / NS
			inner[i] = { cos(a) * (HW - 6), 43.4 + sin(a) * 14.4 }
		end
		for i = 1, NS - 1 do
			local x, y = at(i, 1.4)
			local q, r = inner[i], inner[i + 1]
			if i < NS - 1 then
				beam(K, q[1], q[2], r[1], r[2], 1.3, 5.4, W, 3.8)
			end
			beam(K, q[1], q[2], x, y, 0.9, 5.2, W, 4)
			local x2, y2 = at(i + 1, 1.4)
			if i < NS - 1 then
				if i % 2 == 0 then
					beam(K, q[1], q[2], x2, y2, 0.8, 5, W, 4.2)
				else
					beam(K, r[1], r[2], x, y, 0.8, 5, W, 4.2)
				end
			end
		end
		-- badge
		local P = pen(K, 0, 44.6, 21, 21, 5.8, 0.3, "trim")
		P.to(0.5, 0.5)
		P.arc(0, 0, 0.5, 0.5, 18, W)
		P.arc(0, 0, 0.45, 0.45, 18, TL)
		P.arc(0, 0, 0.45, 0.45, 9, TD, 180, 360)
		P.to(0.53, 0.46)
		pelicanArt(P, 0.68, "#0f5560", OR)
		-- gantry beam over the doors with the name
		K:layer("trim")
		bar(K, 0, 34.9, 162, 8.6, 3.4, TD, "")
		bar(K, 0, 34.4, 164, 1.1, 4.2, OR, "")
		letters(K, "PELICAN CARGO", 0, 36.7, 5.6, 3.7, "#dfe8ea")
		neon(K, 0, 43.5, 164, 0.8, 3.9, AQ, "", -1)
		for _, x in { -72, -48, 48, 72 } do -- floodlights
			K:layer("trim")
			bar(K, x, 40.2, 5, 1.6, 6.6, "#2c3440", "", 3.4)
			K:layer("neon"):color(hex("#ffe0b0")):panel("f", x, 38, 5, 2.1, -6.7, 0)
		end
	end)
	-- neon line under the front rim
	for i = 0, NS - 1 do
		local x1, y1 = at(i, 1.6)
		local x2, y2 = at(i + 1, 1.6)
		local u1, v1 = at(i, 2.4)
		local u2, v2 = at(i + 1, 2.4)
		K:layer("neon")
		K:quad(V(x2, y2, ZF + 0.3), V(x1, y1, ZF + 0.3), V(u1, v1, ZF + 0.3), V(u2, v2, ZF + 0.3), hex(AQ))
	end
	-- the two door leaves: ribs, cross bracing, windows, hazard stripes
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 64.4, 0, 37.9), function()
			K:layer("trim")
			bar(K, 0, 33, 25, 1.4, 0.9, W, "")
			bar(K, 0, 3.6, 25, 1.2, 0.9, W, "")
			for i = -2, 2 do
				bar(K, i * 6, 4.8, if math.abs(i) == 2 then 1.4 else 0.8, 28.2, 0.8, W, "tb")
			end
			beam(K, -12, 5, 12, 20, 0.9, 0.6, "#5fb7bb")
			beam(K, 12, 5, -12, 20, 0.9, 0.6, "#5fb7bb")
			for i = -2, 1 do
				K:layer("lit")
				pane(K, i * 6 + 3, 23, 4.4, 6.4, 0.3, glowColor(K))
			end
			K:layer("trim")
			bar(K, 0, 0.7, 25, 2.9, 0.4, "#f2b91f", "lrb")
			for i = -4, 4 do
				local x = i * 2.8
				K:poly({ V(x + 0.7, 0.7, -0.6), V(x - 0.7, 0.7, -0.6), V(x - 2.1, 3.6, -0.6), V(x - 0.7, 3.6, -0.6) }, hex("#262b34"))
			end
		end)
	end
	-- long walls: plinth, sheet metal ribs, ribbon windows, columns under the eaves
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 79, 0, 93) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			bar(K, 0, 0.6, 108.6, 3.8, 0.8, "#98a1ad", "")
			bar(K, 0, 37, 108.6, 5.6, 0.6, TL, "")
			bar(K, 0, 29.4, 108.6, 0.9, 0.9, W, "lr")
			bar(K, 0, 20.4, 108.6, 1.2, 1.1, W, "lr")
			for i = -8, 8 do
				bar(K, i * 6.4, 4.4, 1, 16, 0.5, GR, "tb")
				bar(K, i * 6.4, 30.3, 1, 6.7, 0.5, GR, "tb")
			end
			strip(K, -53.6, 53.6, 21.6, 7.8, 16, 0.35, "#1d3c4e", { run = 2, lit = 0.5 })
			K:layer("trim")
			for i = 0, 16, 2 do
				bar(K, -53.6 + i * 6.7, 21.6, 0.7, 7.8, 0.7, W, "tb")
			end
			K:color(hex(TD)) -- eave gutter
			K:box(0, 38.6, -3.4, 121, 1.8, 6.8, { bottom = true })
			neon(K, 0, 38.9, 121.4, 0.8, 7.2, AQ, "", 6.6)
			K:layer("trim")
			for i = -3, 3 do
				bar(K, i * 17, 0.6, 1.8, 38.2, 6.4, W, "tb", 4.6)
				bar(K, i * 17, 0.6, 3, 1.6, 7, "#98a1ad", "b", 4)
				K:at(CF(i * 17, 0, 0) * ANG(0, rad(90), 0), function() -- brace back to the wall (x runs away from the wall)
					beam(K, 0.2, 29, 5, 37.6, 0.9, 0.4, W, -0.4)
				end)
			end
		end)
	end
	-- a door with a lamp on the taxiway side, containers of light along the city side
	K:at(CF(79, 0, 93) * ANG(0, rad(-90), 0), function()
		K:layer("trim")
		bar(K, -8.5, 6.4, 30, 12, 0.7, TD, "")
		local P = pen(K, 1.5, 6.6, 11.6, 11.6, 0.9, 0.2, "trim")
		P.to(0.5, 0.5)
		pelicanArt(P, 0.85, "#1c8b92", OR)
		K:sign("PELICAN CARGO", -13, 12.4, -1, 17, 5, "f", { ink = "#ffffff", glow = true })
	end)
	-- back wall
	K:at(CF(0, 0, 147) * ANG(0, pi, 0), function()
		K:layer("trim")
		bar(K, 0, 0.6, 158.6, 3.8, 0.8, "#98a1ad", "")
		bar(K, 0, 4.4, 158.6, 36.6, 0.3, W, "b")
		bar(K, 0, 34, 160, 7, 1.4, TL, "")
		neon(K, 0, 33.2, 160, 0.8, 1.6, AQ, "")
		K:layer("trim")
		for i = -12, 12 do
			if math.abs(i) ~= 0 then
				bar(K, i * 6.5, 4.4, 0.9, 29, 0.7, GR, "tb")
			end
		end
		for _, x in { -52, 52 } do
			service(K, x, 18)
			K:layer("lit")
			pane(K, x, 20, 18, 6, 0.9, glowColor(K))
			K:layer("trim")
			frame(K, x, 20, 18, 6, 0.8, 1.4, TD)
			bar(K, x, 20, 0.6, 6, 1.2, TD, "tb")
		end
		bar(K, 0, 6, 66, 22, 1, TD, "")
		local P = pen(K, 21, 7, 20, 20, 1.2, 0.2, "trim")
		P.to(0.5, 0.5)
		pelicanArt(P, 0.95, "#1c8b92", OR)
		letters(K, "PELICAN", -10, 16.4, 7, 1.3, "#dfe8ea")
		letters(K, "AIR CARGO", -10, 9, 4.4, 1.3, OR)
		-- badge in the gable
		local Q = pen(K, 0, 44, 20, 20, 2, 0.3, "trim")
		Q.to(0.5, 0.5)
		Q.arc(0, 0, 0.5, 0.5, 18, TL)
		Q.arc(0, 0, 0.44, 0.44, 18, TD)
		Q.to(0.53, 0.46)
		pelicanArt(Q, 0.68, "#1c8b92", OR)
	end)
	-- gate portal in the fence line (opening x 36..64)
	K:layer("trim"):color(hex(TD))
	for _, x in { 34.6, 65.4 } do
		K:box(x, 0.6, -150, 2.6, 21, 2.6, { skip = "b" })
	end
	K:at(CF(50, 0, -150), function()
		K:layer("trim")
		bar(K, 0, 15.6, 36, 5.6, 1.6, TL, "", -1.6)
		bar(K, 0, 21.2, 38, 0.9, 2.2, W, "", -2.2)
		for i = -5, 5 do
			bar(K, i * 3.3, 14.6, 1.6, 1, 1.4, if i % 2 == 0 then "#f2b91f" else "#262b34", "", -1.4)
		end
		letters(K, "PELICAN CARGO", 0, 17, 2.9, 1.8, "#dfe8ea")
	end)
	K:at(CF(50, 0, -150) * ANG(0, pi, 0), function()
		letters(K, "PELICAN CARGO", 0, 17, 2.9, 1.8, "#dfe8ea")
	end)
	return K
end

-- [/HR_Hangar]

-- [HR_Airfield]
function T.HR_Airfield(MK) -- terminal: base x 35..105, z 345..535, ribs x 33..107, roof edges x 28.4 / 111.6 at y 20; tower shaft 16 x 16 at (80, 300), cab r 14, y 86.6..98.6
	local K = overlay(MK, "HR_Airfield", 240, 1080, 130, { seed = 12, glow = "cool", lit = 0.6 })
	local TL, TD, W, GR, OR, AQ = "#1c8b92", "#0f5560", "#eef2f4", "#c5ced8", "#ff8a1f", "#12a99c"
	-- roof edges, skylights and machines
	for _, sx in { -1, 1 } do
		K:at(CF(70 + sx * 41.9, 0, 440) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			bar(K, 0, 18.4, 202, 2.6, 0.7, TL, "", -0.6)
			neon(K, 0, 17.6, 202.6, 0.8, 1, AQ, "", -0.8)
		end)
		for i = -4, 4 do
			K:at(CF(70 + sx * 27, 24.35, 440 + i * 21) * ANG(0, 0, rad(-13 * sx)), function()
				K:layer("trim"):color(hex(TD)):box(0, 0, 0, 13, 0.5, 9.6)
				K:layer("lit"):color(hex(if i % 3 == 0 then "#86aab8" else "#6f9db0")):box(0, 0.5, 0, 11.6, 0.2, 8.2, { skip = "fklr" })
			end)
		end
	end
	for i = -3, 3 do
		if i % 2 == 0 then
			ac(K, 72, 27.6, 440 + i * 28, 16, 5, 10, 2)
		end
	end
	dish(K, 78, 27.6, 472, 5, 60)
	mast(K, 64, 27.6, 408, 12, "red", 1)
	for _, k in { 0, 180 } do -- gable ends
		K:at(CF(70, 0, 440) * ANG(0, rad(k), 0) * CF(0, 0, -100.2), function()
			K:layer("trim")
			for _, s in { -1, 1 } do
				beam(K, s * 41.4, 19.8, s * 14, 26.2, 2.2, 0.8, TL, -0.6)
			end
			bar(K, 0, 25, 30, 2.8, 0.8, TL, "lr", -0.6)
		end)
		K:at(CF(70, 0, 440) * ANG(0, rad(k), 0) * CF(0, 0, -95), function()
			K:layer("lit")
			for i = -3, 3 do
				if i ~= 0 then
					pane(K, i * 9, 5, 8, 11, 0.4, glowColor(K))
				end
			end
			K:layer("trim")
			for i = -4, 4 do
				bar(K, i * 9 - (if i > 0 then 0 else 0), 0.6, 1, 17, 0.9, W, "tb")
			end
			bar(K, 0, 17, 72, 1.6, 1, TL, "")
			bar(K, 0, 0.6, 71.4, 1.4, 0.9, TD, "")
		end)
	end
	-- glass bays between the ribs: lit panes behind mullions, both long sides (ribs every 15 studs from z 350 to 530)
	for _, sx in { -1, 1 } do
		K:at(CF(70 + sx * 33.2, 0, 440) * ANG(0, rad(-90 * sx), 0), function()
			for i = 0, 11 do
				local z = -82.5 + i * 15
				local x = z * sx
				if K.rng:NextNumber() < 0.55 then
					K:layer("lit")
					pane(K, x, 5, 13.2, 7.6, 0.35, glowColor(K))
				end
				K:layer("trim")
				bar(K, x, 12.8, 13.6, 0.8, 1, W, "lr")
				bar(K, x, 4.6, 0.6, 17, 0.9, W, "tb")
			end
		end)
		K:at(CF(70 + sx * 35, 0, 440) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			for i = 0, 11 do
				bar(K, (-82.5 + i * 15) * sx, 0.6, 13.6, 1.4, 0.5, TD, "lr")
				bar(K, (-82.5 + i * 15) * sx, 3.6, 13.6, 1, 0.5, TL, "lr")
			end
		end)
	end
	-- gates on the apron side
	K:at(CF(33, 0, 440) * ANG(0, rad(90), 0), function() -- local x = -z
		for i, z in { -82.5, -37.5, 22.5, 67.5 } do
			local x = -z
			K:layer("trim")
			bar(K, x, 0.6, 12.4, 13, 3.4, W, "b", -2)
			bar(K, x, 13.6, 14.4, 1.4, 6.4, TL, "", -2)
			K:layer("lit")
			pane(K, x, 1, 8.4, 8.6, 3.6, "#bd9c72")
			K:layer("trim")
			bar(K, x, 1, 0.5, 8.6, 3.9, TD, "tb", 3.4)
			bar(K, x, 9.8, 9.6, 3, 3.8, OR, "", 3.4)
			K:sign(`GATE {i}`, x, 11.3, -4, 9, 2.4, "f", { ink = "#ffffff", glow = true })
			neon(K, x, 13, 13.6, 0.5, 6, AQ, "", 5.4)
		end
	end)
	-- city side: a glass porch under a white wing, the name on the roof
	K:at(CF(107, 0, 440) * ANG(0, rad(-90), 0), function() -- local x = z
		K:layer("trim")
		bar(K, 0, 0.6, 46, 16.4, 4, W, "b", -4)
		for i = -2, 2 do
			K:layer("lit")
			pane(K, i * 8.4, 1, 7.4, 12.6, 4.3, glowColor(K))
			K:layer("trim")
			bar(K, i * 8.4, 1, 0.5, 8.6, 4.6, TD, "tb", 4)
			bar(K, i * 8.4, 9.6, 7.4, 0.7, 4.6, TD, "lr", 4)
		end
		bar(K, 0, 17, 60, 1.6, 15, W, "", -4)
		neon(K, 0, 16.2, 60.6, 0.8, 15.4, AQ, "", -2)
		K:layer("trim")
		for _, x in { -26, 26 } do
			bar(K, x, 0.6, 1.6, 15.8, 13, TL, "tb", 11.4)
		end
		bar(K, 0, 18.6, 52, 5.4, 12, TD, "", 10.6)
		letters(K, "ARRIVALS", 0, 19.6, 3.4, 12.3, "#dfe8ea")
	end)
	K:at(CF(84, 0, 440) * ANG(0, rad(-90), 0), function()
		K:layer("trim")
		bar(K, 0, 27.4, 74, 1, 1.4, TD, "", -1.4)
		for i = -3, 3 do
			bar(K, i * 12, 28.4, 0.7, 11, -0.7, "#8e99a8", "", -1.4)
		end
		bar(K, 0, 33, 74, 0.7, -0.7, "#8e99a8", "", -1.4)
		letters(K, "VERANO AIR", 0, 29.4, 9, 0.6, "#e0700a", 1.2)
		neon(K, 0, 28.4, 74, 0.6, 1.2, AQ, "")
	end)

	-- control tower: lobby at its foot, corner ribs, light strips, a balcony and mullions round the cab
	K:layer("trim"):color(hex(W)):box(80, 0.6, 300, 30, 11, 30, { skip = "b" }):color(hex(TL)):box(80, 11.6, 300, 32, 1.4, 32, { bottom = true })
	sides(K, 80, 300, 30, 30, "fkrl", function(_, s)
		K:layer("lit")
		pane(K, 0, 1, 20, 8.4, 0.3, "#86aab8")
		K:layer("trim")
		for i = -2, 2 do
			bar(K, i * 5, 0.8, 0.6, 8.6, 0.6, TD, "tb")
		end
		bar(K, 0, 9.4, 21, 0.7, 0.7, TD, "")
		if s == "f" then
			bar(K, 0, 13, 28, 4, -0.2, TD, "", -1.4)
			K:sign("CONTROL TOWER", 0, 15, -0.1, 26, 3.2, "f", { ink = "#ffffff", glow = true })
		end
	end)
	sides(K, 80, 300, 16, 16, "fkrl", function()
		K:layer("trim")
		for _, x in { -7.4, 7.4 } do
			bar(K, x, 13, 2.4, 72, 0.9, W, "tb")
		end
		bar(K, 0, 13, 5, 70, 0.35, "#1d4a58", "tb")
		for f = 0, 6 do
			if f % 2 == 0 then
				K:layer("lit")
				pane(K, 0, 16 + f * 9.4, 3.8, 6.4, 0.6, glowColor(K))
			end
			K:layer("trim")
			bar(K, 0, 13.6 + f * 9.4, 5, 1, 0.8, TL, "lr")
		end
		neon(K, -4.2, 15, 0.6, 66, 0.8, AQ, "tb")
		neon(K, 4.2, 15, 0.6, 66, 0.8, AQ, "tb")
	end)
	K:layer("trim"):color(hex(TD)):cyl(80, 78, 300, 11, 6.4, 12, { r2 = 16.4, noTop = true }):color(hex(W)):cyl(80, 84.4, 300, 18, 1, 12, { bottom = true })
	edges(K, ngon(17.4, 12, 80, 300), function(w)
		K:layer("trim")
		bar(K, 0, 88.4, w, 0.4, 0.2, "#8e99a8", "lr", -0.2)
		bar(K, 0, 85.4, 0.4, 3, 0.2, "#8e99a8", "tb", -0.2)
	end)
	edges(K, ngon(14.5, 12, 80, 300), function(w)
		K:layer("trim")
		bar(K, w / 2, 86.6, 0.7, 12, 0.5, W, "tb", -0.4)
		bar(K, 0, 86.6, w, 1.2, 0.4, TL, "lr", -0.2)
		bar(K, 0, 97.4, w, 1.2, 0.4, TL, "lr", -0.2)
	end)
	edges(K, ngon(16.7, 12, 80, 300), function(w)
		neon(K, 0, 99.2, w, 0.9, 0.4, AQ, "lr", -0.6)
	end)
	K:layer("trim"):color(hex(W)):cyl(80, 100.6, 300, 9, 3, 10, { r2 = 6 }):color(hex(TD)):cyl(80, 103.6, 300, 3, 2, 8)
	dish(K, 74, 100.8, 292, 4, 150)
	K:layer("neon"):color(hex("red")):box(80, 122.6, 300, 1.6, 2, 1.6, { bottom = true })
	return K
end

-- [/HR_Airfield]

-- [HR_Freight]
-- An arched window or fanlight on a wall frame: w wide, straight part h, then an arch of the given rise.
local function archWindow(K, x, y, w, h, rise, o)
	local out, col = o.out or 0.35, o.col or "#ecdcbc"
	local on = K.rng:NextNumber() < (o.lit or 0.6)
	local gc = if on then glowColor(K) else hex(o.g or "#24364c")
	K:layer(if on then "lit" else "trim")
	if h > 0 then
		pane(K, x, y, w, h, out, gc)
	end
	local n, pts = o.n or 4, {}
	for i = 0, n do
		local a = pi * i / n
		pts[i + 1] = { x - cos(a) * w / 2, y + h + sin(a) * rise }
	end
	local v = {}
	for i, p in pts do
		v[i] = V(p[1], p[2], -out)
	end
	K:poly(v, gc)
	K:layer("trim")
	local t = o.t or 1
	for i = 1, n do
		beam(K, pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2], t, out + 0.8, col, 0, "b")
	end
	if h > 0 then
		for _, s in { -1, 1 } do
			bar(K, x + s * w / 2, y, t, h, out + 0.8, col, "tb")
		end
		pane(K, x, y + h - 0.25, w, 0.5, out + 0.3, o.mun or col)
		if o.sill ~= false then
			bar(K, x, y - 1.1, w + 2.6, 1.1, out + 1.2, col, "")
		end
	end
	for i = 1, (o.nx or 3) - 1 do
		local px = x - w / 2 + w * i / (o.nx or 3)
		pane(K, px, y, 0.45, h + rise * sqrt(1 - ((px - x) / (w / 2)) ^ 2), out + 0.3, o.mun or col)
	end
end
function T.HR_Freight(MK) -- train shed: walls z -15..15, x -180..180, up to 26.4; roof slab x -183..183, z -17..17, top 27.8; monitor z -6..6 up to 32.4; the ends stay open for the train (z -13..13, up to 26.4)
	local K = overlay(MK, "HR_Freight", 420, 64, 88, { seed = 9, glow = "warm", lit = 0.5 })
	local BR, BD, CR, CS, TL, TD, SL, DK = "#9c4a38", "#7a3527", "#ecdcbc", "#cdbb95", "#2a7d80", "#174b50", "#56606f", "#2c2e34"
	local AMB, YL = "#e07c08", "#e8b22a"
	local function door(x, y, w, h)
		K:layer("trim")
		bar(K, x, y, w, h, 0.5, TD, "b")
		for _, s in { -1, 1 } do
			pane(K, x + s * w / 4, y + 0.6, w / 2 - 1, h - 1.2, 0.7, TL)
			pane(K, x + s * w / 4, y + 1.3, w / 2 - 2.4, h - 2.6, 0.85, TD)
			beam(K, x + s * w / 4 - (w / 4 - 1), y + 1, x + s * w / 4 + (w / 4 - 1), y + h - 1, 0.7, 1, TL)

		end
		bar(K, x, y + h, w + 4, 1, 1.4, DK, "")
	end
	-- long sides: 14 bays of 21 studs between the old pilasters (x = 21 k), the pavilion in the middle
	for _, k in { 0, 180 } do
		local dock = k == 180 -- the +Z side has the loading platform
		K:at(CF(0, 0, 0) * ANG(0, rad(k), 0) * CF(0, 0, -15), function()
			for _, s in { -1, 1 } do
				K:layer("trim")
				bar(K, s * 103, 0, 154, 3.4, 0.5, CS, "b")
				bar(K, s * 103, 21.6, 154, 1.2, 0.7, CR, "")
				bar(K, s * 103, 24.6, 156, 1.8, 1.5, CR, "")
				for i = 0, 6 do
					local x = s * (31.5 + i * 21)
					local isDoor = i % 2 == 1
					if dock then
						if isDoor then
							door(x, 3.4, 13, 11)
						else
							archWindow(K, x, 6.6, 9.6, 5, 3.4, { col = CR, lit = 0.65 })
						end
					elseif isDoor then
						door(x, 0.4, 14, 13)
						K:layer("trim")
						bar(K, x, 15.6, 17, 0.8, 5, TL, "")
						bar(K, x, 14.9, 17.6, 0.7, 5.5, CR, "", 4.8)
						for _, q in { -7, 7 } do
							K:at(CF(x + q, 0, 0) * ANG(0, rad(90), 0), function()
								beam(K, 0.2, 19.6, 4.4, 16.4, 0.5, 0.3, DK, -0.3)
							end)
						end
						neon(K, x, 15.2, 12, 0.5, 2.6, "#ffdca0", "", 1.6)
					else
						archWindow(K, x, 7.4, 10, 8, 4.4, { col = CR, lit = 0.6 })
					end
				end
			end
		end)
		K:at(CF(0, 0, 0) * ANG(0, rad(k), 0) * CF(0, 0, -17), function() -- roof edge
			K:layer("trim")
			for _, s in { -1, 1 } do
				bar(K, s * 104, 25.4, 158, 3, 0.6, TL, "l", -0.3)
				neon(K, s * 104, 24.8, 158, 0.6, 0.9, AMB, "", -0.2)
			end
		end)
		K:at(CF(0, 0, 0) * ANG(0, rad(k), 0) * CF(0, 0, -6), function() -- monitor glazing
			K:layer("trim"):color(hex(TD))
			for i = 0, 11 do
				for _, s in { -1, 1 } do
					K:panel("f", s * (29 + i * 12.6), 28, 0.9, 4.4, 0, 0.25)
				end
			end
			K:layer("lit")
			for i = 0, 10 do
				for _, s in { -1, 1 } do
					if K.rng:NextNumber() < 0.5 then
						pane(K, s * (35.3 + i * 12.6), 28.4, 11, 3.6, 0.18, glowColor(K))
					end
				end
			end
		end)
	end
	for _, s in { -1, 1 } do
		K:layer("trim"):color(hex(SL)):box(s * 98, 32.4, 0, 150, 1.1, 14.6, { bottom = true })
		for i = 0, 2 do
			K:color(hex("#8d97a4")):cyl(s * (56 + i * 46), 33.5, 0, 1.8, 2.6, 6):color(hex(TL)):cyl(s * (56 + i * 46), 36.1, 0, 2.8, 1.4, 6, { r2 = 0.8, bottom = true })
		end
	end

	-- pavilion across the shed: stepped brick gables on both sides, a clock tower
	K:layer("trim"):color(hex(BR)):box(0, 27, 0, 46, 9.4, 33, { skip = "tfk" })
	K:color(hex(SL)):gable(0, 36, 0, 34.6, 9, 48.4, { yaw = 90, thick = 0.8, soffit = hex(CS) })
	for _, k in { 0, 180 } do
		K:at(CF(0, 0, 0) * ANG(0, rad(k), 0) * CF(0, 0, -15), function()
			K:layer("trim"):color(hex(BR))
			K:box(0, 0, -1.4, 50, 39, 2.8):box(0, 39, -1.4, 34, 4, 2.8):box(0, 43, -1.4, 20, 4.4, 2.8)
			K:color(hex(CR))
			for _, s in { -1, 1 } do
				K:box(s * 21, 39, -1.4, 9.4, 1, 4):box(s * 13.5, 43, -1.4, 8, 1, 4)
				bar(K, s * 23.4, 0, 4.4, 37, 3.8, CR, "b")
				bar(K, s * 23.4, 0, 5.6, 3.4, 4.6, CS, "b")
				bar(K, s * 23.4, 36.6, 5.8, 1.8, 4.8, CS, "")
			end
			K:color(hex(CR)):box(0, 47.4, -1.4, 21.4, 1.1, 4)
			bar(K, 0, 20.6, 42.4, 1, 3.6, CR, "")
			bar(K, 0, 36.4, 42.4, 1, 3.6, CR, "")
			K:at(CF(0, 0, -2.8), function()
				-- the name
				K:layer("trim")
				bar(K, 0, 22, 41, 14, 0.5, TD, "")
				neon(K, 0, 28.5, 38, 0.5, 0.8, AMB, "")
				letters(K, "SOUTH SHORE", 0, 30.2, 4.4, 0.8, "#f3e2b8")
				letters(K, "FREIGHT", 0, 23.4, 4.4, 0.8, "#f3e2b8")
				-- gate and windows
				local h0 = if k == 180 then 3.4 else 0.4
				door(0, h0, 15, 12.6 - h0)
				archWindow(K, 0, 13.4, 15, 0, 6, { col = CR, lit = 1, nx = 5, n = 6 })
				for _, s in { -1, 1 } do
					archWindow(K, s * 14.6, 6, 6, 7, 2.8, { col = CR, lit = 0.8, nx = 2 })
					neon(K, s * 9.2, 13, 1.1, 2.2, 1.6, "#ffdca0", "", 0.6)
				end
				-- wheel badge in the top step
				local P = pen(K, 0, 39.4, 6.4, 6.4, 0.3, 0.2, "trim")
				P.to(0.5, 0.5)
				P.arc(0, 0, 0.5, 0.5, 12, CR)
				P.arc(0, 0, 0.38, 0.38, 12, TD)
				P.arc(0, 0, 0.14, 0.14, 8, YL)
			end)
		end)
	end
	K:layer("trim"):color(hex(BR)):box(0, 38, 0, 13, 27, 13, { skip = "tb" })
	K:color(hex(CR)):box(0, 48.4, 0, 14.4, 1.2, 14.4, { bottom = true }):box(0, 64, 0, 15.6, 1.8, 15.6, { bottom = true })
	K:color(hex(TL)):hip(0, 65.8, 0, 17, 13, 17, { ridge = 0 })
	K:color(hex(YL)):box(0, 78, 0, 0.6, 4.6, 0.6):blob(0, 80, 0, 0.9, 0.9, 0.9, 2, 0) -- weather vane: a little locomotive on an arrow
	for _, k in { 0, 180 } do
		K:at(CF(0, 82.6, 0) * ANG(0, rad(30 + k), 0) * CF(0, 0, -0.2), function()
			local f = if k == 0 then 1 else -1
			local function p(...)
				local v = {}
				for i, q in { ... } do
					v[if f > 0 then i else (select("#", ...) + 1 - i)] = V(q[1] * f, q[2], 0)
				end
				K:poly(v, hex(YL))
			end
			p({ 5, 0 }, { -3.6, 0 }, { -3.6, 0.5 }, { 5, 0.5 })
			p({ -3.6, -0.8 }, { -5.2, 0.25 }, { -3.6, 1.3 })
			p({ 5.6, -0.7 }, { 4.2, -0.7 }, { 4.2, 1.2 }, { 5.6, 1.2 })
			p({ 3, 0.5 }, { -2.2, 0.5 }, { -2.2, 1.9 }, { 3, 1.9 })
			p({ 3, 1.9 }, { 1.2, 1.9 }, { 1.2, 3.1 }, { 3, 3.1 })
			p({ -1, 1.9 }, { -1.7, 1.9 }, { -1.9, 3 }, { -0.8, 3 })
		end)
	end
	sides(K, 0, 0, 13, 13, "fkrl", function()
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, s * 5.7, 38, 1.8, 26, 0.5, CR, "tb")
		end
		local P = pen(K, 0, 51, 12, 12, 0.5, 0.25, "trim")
		P.to(0.5, 0.5)
		P.arc(0, 0, 0.5, 0.5, 16, CR)
		P.o += 0.2
		K:layer("neon"):color(hex("#c9b98e"))
		local v = {}
		for i = 1, 16 do
			local a = -i / 16 * pi * 2
			v[i] = V(cos(a) * 5, 57 + sin(a) * 5, -P.o)
		end
		K:poly(v, hex("#b8a478"))
		P.o += 0.2
		for i = 0, 11, 3 do
			local a = rad(i * 30)
			P.arc(cos(a) * 0.35, sin(a) * 0.35, 0.035, 0.035, 4, DK, nil, nil, true)
		end
		P.poly({ { -0.03, -0.04 }, { 0.03, -0.04 }, { 0.02, 0.33 }, { -0.02, 0.33 } }, DK, true)
		P.poly({ { -0.02, 0.05 }, { 0.0, -0.04 }, { 0.24, 0.12 }, { 0.22, 0.17 } }, DK)
	end)

	-- both ends: brick portal around the free opening
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 183, 0, 0) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			for _, s in { -1, 1 } do
				K:color(hex(BR)):box(s * 17, 0, 0.6, 7.2, 31, 5.4)
				K:color(hex(CS)):box(s * 17, 0, 0.6, 8, 3.4, 6.4, { skip = "b" })
				K:color(hex(CR)):box(s * 17, 31, 0.6, 8.6, 1.4, 6.8, { bottom = true })
				for i = 0, 2 do
					bar(K, s * 17, 5 + i * 3, 3, 1.5, 2.5, if i % 2 == 0 then YL else DK, "lr", 2)
				end
				neon(K, s * 17, 20, 1.6, 3, 3.2, "#ffdca0", "", 2)
				K:layer("trim")
				bar(K, s * 17, 23, 2.6, 0.8, 3.8, DK, "", 2)
			end
			K:color(hex(BR)):box(0, 27.9, -1.1, 26.8, 9, 2.2, { bottom = true }):box(0, 36.9, -1.1, 21, 4, 2.2):box(0, 40.9, -1.1, 11, 3.4, 2.2)
			bar(K, 0, 26.5, 26.8, 1.6, 2.8, CR, "lr", -0.1)
			K:color(hex(CR)):box(0, 36.9, -1.1, 28, 1, 3.4, { bottom = true }):box(0, 40.9, -1.1, 22.4, 1, 3.4):box(0, 44.3, -1.1, 12.4, 1, 3.4)
			K:at(CF(0, 0, -2.2), function()
				K:layer("trim")
				bar(K, 0, 28.8, 26, 7, 0.4, TD, "")
				letters(K, "FREIGHT", 0, 30, 4.6, 0.7, "#f3e2b8")
				neon(K, 0, 26, 26.6, 0.5, 1.2, AMB, "lr")
			end)
		end)
	end
	-- signal gantry over the track at the open end
	K:layer("trim"):color(hex(DK))
	for _, z in { -13, 13 } do
		K:box(198, 0, z, 1.6, 27, 1.6):box(198, 0, z, 3.4, 1.4, 3.4)
	end
	K:box(198, 23.4, 0, 1, 0.8, 26, { bottom = true }):box(198, 26.6, 0, 1, 0.8, 28, { bottom = true })
	K:at(CF(198, 0, 0) * ANG(0, rad(-90), 0), function()
		for i = -3, 2 do
			beam(K, i * 4.4, if i % 2 == 0 then 23.8 else 27, (i + 1) * 4.4, if i % 2 == 0 then 27 else 23.8, 0.5, 0.3, DK, -0.3)
		end
	end)
	for _, k in { 90, -90 } do
		K:at(CF(198, 0, 0) * ANG(0, rad(k), 0), function()
			for i, x in { -5, 5 } do
				K:layer("trim")
				bar(K, x, 21.6, 3, 7.4, 1.4, "#1b1f27", "", 0.5)
				K:layer("neon")
				for j, c in { "red", "amb", "lime" } do
					if (j == 3) == (i == 1) and j ~= 2 then
						K:color(hex(N[c])):panel("f", x, 27.2 - j * 2.1 + 0.8, 1.6, 1.6, 0, 1.6)
					else
						K:layer("trim"):color(hex("#3a414d")):panel("f", x, 27.2 - j * 2.1 + 0.8, 1.6, 1.6, 0, 1.6)
						K:layer("neon")
					end
				end
			end
		end)
	end

	-- loading platform on the +Z side with a canopy, crates, barrels; steps at the ends
	for _, s in { -1, 1 } do
		K:layer("trim"):color(hex("#a8a094")):box(s * 100, -0.6, 20, 142, 3.8, 8.6, { skip = "bf" })
		K:color(hex(YL)):box(s * 100, 3.2, 23.9, 142, 0.2, 0.8, { skip = "bf" })
		for q = 0, 1 do
			K:color(hex("#958d81")):box(s * (172 + q * 1.6), -0.6, 20, 1.6 + 0.01, 2.6 - q * 1.2, 6, { skip = "b" })
			K:box(s * (28 - q * 1.6), -0.6, 20, 1.6 + 0.01, 2.6 - q * 1.2, 6, { skip = "b" })
		end
		-- canopy
		local x1, x2 = s * 100 - 72, s * 100 + 72
		K:color(hex(TL)):quad(V(x1, 16.4, 26), V(x2, 16.4, 26), V(x2, 19.6, 15.2), V(x1, 19.6, 15.2))
		K:quad(V(x2, 15.9, 26), V(x1, 15.9, 26), V(x1, 19.1, 15.2), V(x2, 19.1, 15.2), hex(CS))
		for _, x in { x1, x2 } do
			local a, b, c, d = V(x, 15.9, 26), V(x, 16.4, 26), V(x, 19.6, 15.2), V(x, 19.1, 15.2)
			if x == x2 then
				K:quad(a, d, c, b, hex(CR))
			else
				K:quad(d, a, b, c, hex(CR))
			end
		end
		K:at(CF(s * 100, 0, 26) * ANG(0, pi, 0), function()
			K:layer("trim")
			bar(K, 0, 14.6, 144, 1.9, 0.4, CR, "", -0.3)
			for i = -8, 8 do
				K:color(hex(TL)):panel("f", i * 8.4, 14.8, 4.2, 1.5, 0, 0.55)
			end
		end)
		for i = -3, 3 do
			K:layer("trim"):color(hex(TD)):box(s * 100 + i * 21, 3.2, 22.8, 0.9, 13.4, 0.9, { skip = "tb" })
			if i < 3 then
				K:layer("neon"):color(hex("#ffdca0")):box(s * 100 + i * 21 + 10.5, 16.2, 21, 2.4, 0.5, 2.4, { bottom = true, skip = "t" })
			end
		end
	end
	local function crate(x, z, w, c, y)
		K:layer("trim"):color(hex(c)):box(x, y or 3.2, z, w, w * 0.86, w)
		K:color(mix(c, "#000000", 0.3)):panel("k", x, (y or 3.2) + w * 0.34, w, w * 0.18, z + w / 2, 0.12)
	end
	crate(50, 19.4, 4.4, "#b98a52")
	crate(54.8, 19, 3.6, "#a57743")
	crate(51.4, 19.4, 3.2, "#c79a60", 7)
	crate(-76, 19.4, 4.2, "#b98a52")
	crate(-132, 19.2, 4.6, "#a57743")
	crate(-136.6, 19.2, 3.6, "#c79a60")
	crate(120, 19.4, 4.2, "#c79a60")
	for i, p in { { 92, 19 }, { 95.2, 18.6 }, { 93.6, 21.2 }, { -98, 19 }, { -101, 19.6 } } do
		K:layer("trim"):color(hex(if i % 2 == 0 then "#c4452f" else "#2c6fa8")):cyl(p[1], 3.2, p[2], 1.4, 3.8, 7)
	end
	-- jib crane on the road side, with a crate on the hook
	K:layer("trim"):color(hex("#8d97a4")):cyl(66, -0.4, -23, 3, 2, 8)
	K:color(hex(YL)):cyl(66, 1.6, -23, 1.2, 22, 8):box(66, 20.4, -23, 2.8, 1.8, 2.8)
	K:color(hex(YL)):box(76, 21, -23, 24, 1.4, 1.4, { bottom = true })
	K:at(CF(0, 0, -23), function()
		beam(K, 67, 13.6, 79, 21.2, 0.9, 0.45, YL, -0.45)
	end)
	K:color(hex(DK)):box(83, 19.6, -23, 2.6, 1.6, 2.2, { bottom = true }):box(83, 9.6, -23, 0.35, 10, 0.35)
	crate(83, -23, 5, "#b98a52", 5.2)
	K:color(hex(DK)):box(83, 9.4, -23, 5.4, 0.4, 0.8):box(83, 9.4, -23, 0.8, 0.4, 5.4)
	return K
end

-- [/HR_Freight]

-- [HR_Prison]
-- A barred window on a wall frame, made of flat panels.
local function barred(K, x, y, w, h, col, n)
	K:layer("trim")
	bar(K, x, y - 0.8, w + 1.8, h + 1.6, 0.3, col or "#a89c84", "")
	local on = K.rng:NextNumber() < K.amt
	K:layer(if on then "lit" else "trim")
	pane(K, x, y, w, h, 0.45, if on then glowColor(K) else "#243244")
	K:layer("trim")
	n = n or 4
	for i = 1, n do
		pane(K, x - w / 2 + w * i / (n + 1), y - 0.2, 0.4, h + 0.4, 0.75, "#20242c")
	end
	pane(K, x, y + h / 2 - 0.2, w + 0.4, 0.4, 0.8, "#20242c")
end
function T.HR_Prison(MK) -- in the yard's own space: perimeter walls at +-130 (outer face 131, ribs 132.1, top 24.9), gate x -12..12 on -Z
	-- free: gate x -13..13, the service grille (x = 128, z -68..-56), the loose bricks in the corner (-126, -126), laundry duct, all doors
	local K = overlay(MK, "HR_Prison", 292, 292, 60, { seed = 23, glow = "cool", lit = 0.45 })
	local C, CD, SL, OR, TL, W = "#d3c8b0", "#a89c84", "#38424f", "#e0702a", "#3f6a6c", "#eef0f2"
	local AMB = "#ffd9a0"
	-- perimeter: plinth, orange stripe, coping lights; ribbon wire
	local function wall(x1, x2)
		local x, w = (x1 + x2) / 2, x2 - x1
		K:layer("trim")
		bar(K, x, 0, w, 4, 1.5, SL, "")
		bar(K, x, 20.2, w, 1.4, 1.3, OR, "")
	end
	local function wire(n, step)
		K:layer("trim")
		local c = hex("#c3cad4")
		for i = 0, n - 1 do
			local x = -n * step / 2 + i * step
			for q = 0, 1 do
				local a, b = x + q * step / 2, x + (q + 1) * step / 2
				local ya, yb = if q == 0 then 25 else 30, if q == 0 then 30 else 25
				local za, zb = if q == 0 then -0.6 else 2, if q == 0 then 2 else -0.6
				local p1, p2, p3, p4 = V(a - 0.2, ya, za), V(b - 0.2, yb, zb), V(b + 0.2, yb, zb), V(a + 0.2, ya, za)
				K:quad(p1, p2, p3, p4, c)
				K:quad(p4, p3, p2, p1, c)
			end
		end
	end
	K:at(CF(0, 0, -131), function()
		wall(-118, -29)
		wall(29, 131)
		wire(20, 13)
		-- the painted name and two notices
		K:layer("trim")
		bar(K, -73, 6, 86, 12.4, 1.6, "#22344f", "")
		bar(K, -73, 5.2, 87.6, 0.8, 1.9, W, "")
		bar(K, -73, 18.4, 87.6, 0.8, 1.9, W, "")
		letters(K, "VERANO", -73, 12.4, 5, 1.8, W, nil, "trim")
		letters(K, "CORRECTIONS", -73, 7, 4.4, 1.8, "#f0a24a", nil, "trim")
		for _, x in { -104, -83, -63, -42 } do -- lamps over the sign
			bar(K, x, 21.8, 0.6, 0.6, 5, SL, "")
			bar(K, x, 20.8, 4, 1, 5.6, SL, "", 4)
			K:layer("neon"):color(hex(AMB)):box(x, 20.5, -4.8, 3.4, 0.3, 1.2, { bottom = true, skip = "t" })
			K:layer("trim")
		end
		-- star badge
		local P = pen(K, -107, 7, 10.4, 10.4, 1.8, 0.2, "trim")
		P.to(0.5, 0.5)
		local pts = {}
		for i = 0, 13 do
			local a, r = pi / 2 + i * pi / 7, if i % 2 == 0 then 0.5 else 0.36
			pts[i + 1] = { cos(a) * r, sin(a) * r }
		end
		P.fan({ 0, 0 }, pts, "#f0a24a")
		P.arc(0, 0, 0.25, 0.25, 10, "#22344f")
		P.arc(0, 0, 0.1, 0.1, 6, "#f0a24a")
		for _, n in { { 58, "NO STOPPING", "KEEP CLEAR OF THE WALL" }, { 104, "WARNING", "24 HOUR WATCH" } } do
			bar(K, n[1], 8, 26, 8, 1.7, W, "")
			bar(K, n[1], 13.4, 26, 2.6, 1.9, OR, "")
			K:sign(n[2], n[1], 14.7, -2.1, 24, 2.2, "f", { ink = "#ffffff" })
			K:sign(n[3], n[1], 10.6, -2, 24, 3.2, "f", { ink = "#22344f" })
		end
	end)
	K:at(CF(0, 0, 131) * ANG(0, pi, 0), function() -- north: the cells' own windows
		wall(-131, 131)
		wire(20, 13)
		for i = 0, 7 do
			barred(K, -49 + i * 14, 8, 5, 5, CD, 3)
		end
		K:layer("trim")
		bar(K, 0, 15.6, 122, 3, 1.4, TL, "")
		letters(K, "CELL BLOCK A", 0, 15.9, 2.4, 1.6, W, nil, "trim")
	end)
	K:at(CF(131, 0, 0) * ANG(0, rad(-90), 0), function() -- local x = z
		wall(-131, -70)
		wall(-54, 131)
		wire(20, 13)
	end)
	K:at(CF(-131, 0, 0) * ANG(0, rad(90), 0), function() -- local x = -z
		wall(-131, 118)
		wire(20, 13)
	end)

	-- gatehouse
	K:layer("trim")
	for _, s in { -1, 1 } do
		K:color(hex(C)):box(s * 23, 0, -131, 10.4, 35, 9.4)
		K:color(hex(SL)):box(s * 23, 0, -131, 11.4, 4.4, 10.4, { skip = "b" }):box(s * 23, 35, -131, 12, 1.4, 11, { bottom = true })
		K:color(hex(TL)):hip(s * 23, 36.4, -131, 12.6, 5, 11.6, { thick = 0.8 })
		for _, k in { 0, 180 } do
			K:at(CF(s * 23, 0, -131) * ANG(0, rad(k), 0) * CF(0, 0, -4.7), function()
				K:layer("trim")
				bar(K, 0, 20.2, 10.8, 1.4, 0.4, OR, "")
				for _, y in { 8, 25 } do
					barred(K, 0, y, 3.4, 7, CD, 2)
				end
			end)
		end
		mast(K, s * 23, 41, -131, 5, "red", 0.7)
	end
	K:layer("trim"):color(hex(C)):box(0, 25, -131, 35.6, 8.4, 8, { bottom = true }):color(hex(SL)):box(0, 33.4, -131, 36, 1.4, 9, { bottom = true })
	for _, k in { 0, 180 } do
		K:at(CF(0, 0, -131) * ANG(0, rad(k), 0) * CF(0, 0, -4), function()
			K:layer("trim")
			bar(K, 0, 26.2, 35.6, 5.8, 0.5, "#22344f", "")
			bar(K, 0, 25, 35.6, 1.2, 0.9, OR, "")
			letters(K, "MAIN GATE", 0, 27.2, 3.8, 0.7, "#dfe5ea")
			K:layer("neon"):color(hex(AMB))
			for _, x in { -11, 0, 11 } do
				K:box(x, 24.8, 1.6, 5, 0.3, 1.4, { bottom = true, skip = "t" })
			end
		end)
	end

	-- watchtowers: lattice, cabin stripes, a raised roof over the lamp
	local function watch(x, z, y, legs)
		K:layer("trim")
		for _, p in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			K:color(hex(SL)):box(x + p[1] * 7.6, y, z + p[2] * 7.6, 0.8, 4.4, 0.8, { skip = "tb" })
		end
		K:color(hex(TL)):hip(x, y + 4.4, z, 20, 6, 20, { ridge = 0, thick = 0.9 })
		K:layer("neon"):color(hex("red")):box(x, y + 11, z, 1, 1.6, 1)
		sides(K, x, z, 13, 13, "fkrl", function()
			K:layer("trim")
			bar(K, 0, y - 8.2, 13.6, 1.4, 0.3, OR, "")
			bar(K, 0, y - 5, 13.6, 0.6, 0.5, SL, "")
		end)
		sides(K, x, z, 15, 15, "fkrl", function()
			neon(K, 0, y - 9, 15.6, 0.5, 0.3, "#b07a30", "lr")
		end)
		if legs then
			sides(K, x, z, 10.2, 10.2, "fkrl", function()
				K:layer("trim")
				for i = 0, 2 do
					beam(K, -4.2, 7.4 + i * 9 - 9 * (if i == 0 then 0.6 else 0) + (if i == 0 then 5.4 else 0), 4.2, 15.6 + i * 9 - (if i == 2 then 0 else 0), 0.7, 0.2, CD, 0, "tb")
					beam(K, 4.2, 7.4 + i * 9, -4.2, 15.6 + i * 9, 0.7, 0.3, CD, 0, "tb")
				end
			end)
		else
			sides(K, x, z, 8, 8, "fkrl", function()
				K:layer("trim")
				for _, s in { -1, 1 } do
					bar(K, s * 3.7, 0.6, 1.4, 39.6, 0.5, CD, "tb")
				end
				for i = 0, 2 do
					barred(K, 0, 8 + i * 11, 1.6, 5, CD, 1)
				end
			end)
		end
	end
	watch(-137, -137, 41, true)
	watch(-137, 137, 41, true)
	watch(137, 137, 41, true)
	watch(120, -120, 50, false)

	-- cell block A: x -62.7..62.7, z 71.3 (piers 70.4)..129
	K:at(CF(0, 0, 71.3), function()
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, s * 35.4, 0.6, 54.6, 3, 1.3, SL, "")
			bar(K, s * 35.6, 13.2, 54.6, 1, 0.8, OR, "")
			for _, x in { 16, 32, 48 } do
				barred(K, s * x, 5.2, 7, 5.6, CD, 4)
			end
			bar(K, s * 8, 0.6, 3, 19.4, 1.4, CD, "b") -- frame of the entrance bay, below the old sign
		end
		bar(K, 0, 28, 129, 2.6, 1.4, TL, "")
		bar(K, 0, 30.6, 130, 0.9, 2, SL, "")
		neon(K, 0, 27.4, 129, 0.5, 1.2, "#b07a30", "")
	end)
	K:at(CF(62.7, 0, 100) * ANG(0, rad(-90), 0), function()
		K:layer("trim")
		bar(K, 0, 0.6, 56, 3, 0.8, SL, "")
		bar(K, 0, 13.2, 56, 1, 0.6, OR, "")
		for i = 0, 3 do
			barred(K, -21 + i * 14, 5.2, 7, 5.6, CD, 4)
			barred(K, -21 + i * 14, 16.4, 7, 5.6, CD, 4)
		end
	end)
	K:at(CF(-62.7, 0, 100) * ANG(0, rad(90), 0), function() -- local x = 100 - z; the duct crosses at z 116..125
		K:layer("trim")
		bar(K, 7, 0.6, 42, 3, 0.8, SL, "")
		for i = 0, 2 do
			barred(K, -6 + i * 14, 16.4, 7, 5.6, CD, 4)
		end
	end)
	-- roof lantern over the hall, machines
	K:layer("trim"):color(hex(C)):box(0, 27.7, 99, 84, 6, 26)
	K:color(hex(SL)):hip(0, 33.7, 99, 88, 5, 30, { thick = 0.8 })
	sides(K, 0, 99, 84, 26, "fk", function()
		for i = 0, 7 do
			local on = K.rng:NextNumber() < 0.6
			K:layer(if on then "lit" else "trim")
			pane(K, -36.4 + i * 10.4, 29, 8.8, 3.4, 0.3, if on then glowColor(K) else "#243244")
		end
	end)
	ac(K, -53, 27.7, 84, 10, 5, 8, 1)
	ac(K, 53, 27.7, 84, 10, 5, 8, 1)
	tank(K, 54, 27.7, 116, 5, 9, "#8d97a4")

	-- administration: x 46..102, z -123..-89, roof 25.9; a new top floor that looks over the wall
	K:at(CF(74, 0, -89), function() end)
	K:at(CF(74, 0, -89) * ANG(0, pi, 0), function() -- yard side
		K:layer("trim")
		bar(K, 0, 0.6, 56.6, 2.6, 0.7, SL, "")
		bar(K, 0, 13.6, 57.4, 0.8, 1, OR, "")
		for i = -2, 2 do
			bar(K, i * 11 + 5.5, 3.2, 1.4, 21.4, 0.6, CD, "tb")
		end
		bar(K, 0, 0.6, 9, 9.6, 1, TL, "b")
		K:layer("lit")
		pane(K, 0, 0.8, 7, 8.4, 1.15, "#86aab8")
		K:layer("trim")
		pane(K, 0, 0.8, 0.5, 8.4, 1.3, SL)
		bar(K, 0, 10.2, 14, 1, 5, SL, "")
	end)
	for _, q in { { 46, 90 }, { 102, -90 } } do
		K:at(CF(q[1], 0, -106) * ANG(0, rad(q[2]), 0), function()
			K:layer("trim")
			bar(K, 0, 0.6, 34, 2.6, 0.7, SL, "")
			for i = -1, 1 do
				barred(K, i * 10, 4.6, 6, 5, CD, 3)
				barred(K, i * 10, 16, 6, 5, CD, 3)
			end
		end)
	end
	body(K, rect(46, 27, 74, -106), 25.9, 37, { col = C, lip = TL, roof = "#5a6472", lh = 1.6, ph = 1.4 })
	sides(K, 74, -106, 46, 27, "fkrl", function(w)
		strip(K, -w / 2 + 2, w / 2 - 2, 28.6, 5, if w > 40 then 8 else 5, 0.4, "#24364c", { lit = 0.6 })
		K:layer("trim")
		bar(K, 0, 26, w + 1, 1.6, 0.6, OR, "")
	end)
	K:at(CF(74, 0, -119.5), function()
		K:layer("trim")
		for i = -3, 3 do
			bar(K, i * 6.6, 38.4, 0.5, 5, -0.6, SL, "", -1.2)
		end
		letters(K, "CORRECTIONS", 0, 39.4, 4.6, 0, "#dfe5ea", 0.8)
	end)
	dish(K, 90, 37, -100, 4, 30)
	mast(K, 60, 37, -98, 16, "red", 0.9)

	-- plate shop: x 72.4..123.6, z 11.4..60.6, walls 14.6 high, saw-tooth roof
	K:at(CF(72.4, 0, 36) * ANG(0, rad(90), 0), function() -- local x = 36 - z; doorway at -6..6
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, s * 16, 0.6, 17.4, 2.6, 0.6, SL, "")
			barred(K, s * 15.6, 5, 8, 5, CD, 4)
			bar(K, s * 7.4, 0.6, 1.2, 11, 1, OR, "b")
		end
	end)
	for _, q in { { 11.4, 0 }, { 60.6, 180 } } do
		K:at(CF(98, 0, q[1]) * ANG(0, rad(q[2]), 0), function()
			K:layer("trim")
			bar(K, 0, 0.6, 51, 2.6, 0.6, SL, "")
			bar(K, 0, 13, 52, 1.4, 0.8, OR, "")
			for i = -1, 1 do
				barred(K, i * 15, 5, 8, 5, CD, 4)
			end
		end)
	end
	K:layer("trim"):color(hex(CD)):cyl(117, 14, 6.4, 2.6, 20, 8, { r2 = 2 }):color(hex(OR)):cyl(117, 31, 6.4, 2.3, 2, 8, { bottom = true })
	K:color(hex(SL)):box(117, 0, 6.4, 6, 14, 6, { skip = "b" })
	-- laundry: x -129..-83, z 79..129; door x -110..-102
	K:at(CF(-106, 0, 79.4), function()
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, s * 14, 0.6, 17, 2.6, 0.6, SL, "")
			barred(K, s * 13.4, 5, 7, 4.6, CD, 3)
			bar(K, s * 5.4, 0.6, 1, 10.4, 0.8, OR, "b")
		end
	end)
	for i, p in { { -118, 92 }, { -106, 98 }, { -94, 90 } } do
		K:layer("trim"):color(hex("#8d97a4")):cyl(p[1], 15.2, p[2], 1.8, 4 + i, 7):color(hex(SL)):cyl(p[1], 19.2 + i, p[2], 2.6, 1.2, 7, { r2 = 0.6, bottom = true })
	end
	return K
end

-- [/HR_Prison]

-- [HR_Jewelers]
-- A brilliant-cut gem seen from the side, on a pen (units of u).
local function gemArt(P, u, c1, c2, c3, c4, line)
	local function sc(...)
		local t = {}
		for i, p in { ... } do
			t[i] = { p[1] * u, p[2] * u }
		end
		return t
	end
	if line then
		P.poly(sc({ -0.29, 0.36 }, { 0.29, 0.36 }, { 0.56, 0.11 }, { 0, -0.52 }, { -0.56, 0.11 }), line)
	end
	P.poly(sc({ -0.26, 0.31 }, { 0, 0.31 }, { -0.16, 0.1 }), c2, true)
	P.poly(sc({ 0, 0.31 }, { 0.26, 0.31 }, { 0.16, 0.1 }), c3, true)
	P.poly(sc({ 0, 0.31 }, { 0.16, 0.1 }, { -0.16, 0.1 }), c1, true)
	P.poly(sc({ -0.26, 0.31 }, { -0.16, 0.1 }, { -0.49, 0.1 }), c1, true)
	P.poly(sc({ 0.26, 0.31 }, { 0.49, 0.1 }, { 0.16, 0.1 }), c4, true)
	P.poly(sc({ -0.49, 0.08 }, { -0.16, 0.08 }, { 0, -0.45 }), c2, true)
	P.poly(sc({ -0.16, 0.08 }, { 0.16, 0.08 }, { 0, -0.45 }), c3, true)
	P.poly(sc({ 0.16, 0.08 }, { 0.49, 0.08 }, { 0, -0.45 }), c4)
end
local function ringArt(P, u, gold, c1, c2, c3, c4)
	P.arc(0, -0.14 * u, 0.3 * u, 0.3 * u, 16, gold)
	P.arc(0, -0.14 * u, 0.225 * u, 0.225 * u, 16, "#1b1626")
	P.to(0.5, 0.72)
	gemArt(P, u * 0.42, c1, c2, c3, c4)
end
function T.HR_Jewelers(MK) -- shell: x -45..45, z -35..35, roof top 21.05; front door x -7..7, back door x 26..34, both up to 10.55; old shop front stands out to z -36.6, its awnings to -40
	local K = overlay(MK, "HR_Jewelers", 96, 78, 90, { seed = 71, glow = "warm", lit = 0.5 })
	local BK, B2, CR, C2, GOLD, GD = "#17141f", "#2a2536", "#f4ead6", "#dccfb4", "#e6b144", "#b8811f"
	local G = { "#2f6f8f", "#24526f", "#4a8fae", "#1b3d57", "#6fb0c4" }
	local PINK, ICE = "#e01c84", "#22b8d8"
	-- upper floors: a dark block with cut corners
	local Y1, Y2 = 21.05, 52
	body(K, cham(88, 68, 7), Y1, Y2, { col = BK, lip = GOLD, roof = "#3a3648", lh = 1, ph = 1.6, g = 0.9 })
	-- faceted bays: every cell is a flat pyramid of four glass faces in a gold frame
	local function cell(x, y, w, h, out)
		local a, b, c, d = V(x + w / 2, y, -0.3), V(x - w / 2, y, -0.3), V(x - w / 2, y + h, -0.3), V(x + w / 2, y + h, -0.3)
		local r = K.rng
		local m = V(x + (r:NextNumber() - 0.5) * w * 0.3, y + h * (0.42 + r:NextNumber() * 0.16), -out)
		for i, e in { { a, b }, { b, c }, { c, d }, { d, a } } do
			local lit = r:NextNumber() < 0.3
			K:layer(if lit then "lit" else "trim")
			K:tri(e[1], e[2], m, if lit then glowColor(K) else hex(G[(i + floor(x + y)) % #G + 1]))
		end
	end
	edges(K, cham(88, 68, 7), function(w)
		if w < 12 then
			K:layer("trim")
			bar(K, 0, Y1, w - 1, Y2 - Y1 - 1, 0.35, GD, "b")
			neon(K, 0, Y1 + 1, 1.2, Y2 - Y1 - 3, 0.9, PINK, "tb")
			return
		end
		local n = if w > 60 then 4 else 3
		local cw = (w - 3) / n
		for i = 1, n do
			local x = -w / 2 + 1.5 + (i - 0.5) * cw
			for j = 0, 1 do
				cell(x, 24 + j * 13.4, cw - 2.2, 12.2, 3.4)
			end
		end
		K:layer("trim")
		for i = 0, n do
			bar(K, -w / 2 + 1.5 + i * cw, Y1, 1.3, Y2 - Y1 - 1, 2.2, GOLD, "tb")
		end
		bar(K, 0, 36.4, w - 1.4, 0.9, 1.6, GOLD, "")
		bar(K, 0, Y1, w, 2.4, 1.8, CR, "")
		neon(K, 0, 23.4, w - 0.6, 0.6, 2.1, PINK, "")
		neon(K, 0, 50.2, w - 0.6, 0.7, 0.8, ICE, "lr")
	end)
	-- front above the doors: portal board with the name, the gem on the roof
	K:at(CF(0, 0, -35), function()
		K:layer("trim")
		bar(K, 0, 17.05, 91.4, 4, 2.2, CR, "", 0.1)
		bar(K, 0, 20.4, 92.6, 1, 2.9, GOLD, "")
		-- piers between and beside the old windows
		for _, s in { -1, 1 } do
			for _, x in { 25, 43.4 } do
				bar(K, s * x, 0.6, 3, 16.4, 2, BK, "b", 0)
				bar(K, s * x, 0.6, 3.8, 2.2, 2.6, GOLD, "b")
				bar(K, s * x, 15.6, 3.8, 1.4, 2.6, GOLD, "")
				neon(K, s * x, 4, 0.5, 10.6, 2.3, "#ffdca0", "tb", 2)
			end
			K:layer("trim")
			for _, r in { { 34.2, 14.6 }, { 15.9, 13.6 } } do
				bar(K, s * r[1], 0.6, r[2], 2.4, 0.9, BK, "b")
			end
		end
	end)
	local function gemSign(k)
		K:at(CF(0, 0, 0) * ANG(0, rad(k), 0) * CF(0, 0, if k == 0 then -34.6 else -33.6), function()
			K:layer("trim")
			bar(K, 0, 53.6, 64, 13.4, 0.8, BK, "", -1.6)
			frame(K, 0, 54.4, 61, 11.8, 1.2, 1.5, GOLD, 0.8)
			bar(K, 0, 53.6, 62, 13.4, -1.6, B2, "", -2)
			letters(K, "MARISOL", 0, 56, 8.4, 1.1, "#f3c866")
		end)
	end
	gemSign(0)
	K:at(CF(0, 0, -33) * ANG(0, pi, 0), function() -- its back
		K:layer("trim")
		pane(K, 0, 53.6, 64, 13.4, 0.1, B2)
	end)
	K:layer("trim"):color(hex(BK)):box(0, 67, -33.8, 26, 1.6, 3)
	for _, k in { 0, 180 } do
		K:at(CF(0, 0, -33.8) * ANG(0, rad(k), 0) * CF(0, 0, -0.4), function()
			local P = pen(K, 0, 68, 24, 24, 0, 0.35)
			P.to(0.5, 0.52)
			gemArt(P, 0.86, "#bdf3ff", "#5fd0ee", "#2aa5d6", "#1583bb", "#f04a9e")
		end)
	end
	-- long sides: cream stone with black plinth, gold frames, pictures of the goods
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 45, 0, 0) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			bar(K, 0, 0.6, 71, 2.6, 0.7, BK, "")
			bar(K, 0, 3.2, 71, 0.5, 0.9, GOLD, "")
			bar(K, 0, 17.6, 71, 3.5, 1, CR, "")
			bar(K, 0, 20.4, 72, 1, 1.8, GOLD, "")
			for i = -2, 2 do
				bar(K, i * 17, 3.7, 2.4, 13.9, 0.9, BK, "tb")
				neon(K, i * 17, 5, 0.5, 11, 1.2, "#ffdca0", "tb")
			end
			for i = 0, 3 do
				local x = -25.5 + i * 17
				K:layer("trim")
				bar(K, x, 5, 10.4, 10.4, 0.7, BK, "")
				frame(K, x, 5.4, 9.6, 9.6, 0.6, 1.1, GOLD, 0.7)
				local P = pen(K, x, 5.4, 9.6, 9.6, 0.9, 0.12, "trim")
				P.to(0.5, 0.5)
				if (i + (if sx > 0 then 1 else 0)) % 2 == 0 then
					ringArt(P, 1, GOLD, "#c9f4ff", "#7fd6ee", "#4fb6dc", "#2f95c4")
				else
					gemArt(P, 0.8, "#ffd0e6", "#f58ac0", "#e45aa4", "#c23a86")
				end
			end
		end)
	end
	-- back: door x 26..34 stays free
	K:at(CF(0, 0, 35) * ANG(0, pi, 0), function() -- local x = -x: the door is at -34..-26
		K:layer("trim")
		bar(K, 10, 0.6, 69.6, 2.6, 0.6, BK, "")
		bar(K, -40.6, 0.6, 9.4, 2.6, 0.6, BK, "")
		bar(K, 0, 17.6, 91, 3.5, 1, CR, "")
		bar(K, 0, 20.4, 92, 1, 1.8, GOLD, "")
		bar(K, -30, 11.8, 12, 0.9, 3.4, GOLD, "")
		neon(K, -30, 11.3, 8, 0.4, 2.8, "#ffdca0", "", 0.8)
		service(K, 28, 15)
		service(K, 8, 15)
		K:layer("trim")
		for _, x in { -14, -4 } do
			bar(K, x, 6, 4, 9, 0.5, B2, "")
		end
		ac(K, 41, 0.6, -3, 5, 5, 5, 1)
	end)
	-- roof
	ac(K, -24, 52, 8, 18, 6, 11, 2)
	ac(K, 24, 52, 8, 18, 6, 11, 2)
	K:layer("trim"):color(hex(B2)):box(0, 52, 16, 16, 9, 12, { top = hex("#4a4560") })
	return K
end

-- [/HR_Jewelers]

-- The underside of a roof band that hangs over a 70 x 50 shop: only the rim, so the shop below keeps its own ceiling.
local function brim(K, y, w, d)
	for _, q in {
		{ 0, -(d + 49) / 4, w, (d - 49) / 2 },
		{ 0, (d + 49) / 4, w, (d - 49) / 2 },
		{ -(w + 69) / 4, 0, (w - 69) / 2, 49 },
		{ (w + 69) / 4, 0, (w - 69) / 2, 49 },
	} do
		K:box(q[1], y, q[2], q[3], 0.01, q[4], { bottom = true, skip = "lrfkt" })
	end
	return K
end

-- [HR_Mart]
-- A shop window on a solid wall: glass with shelves of goods behind it.
local function goods(K, x, y, w, h, col, seed)
	K:layer("trim")
	bar(K, x, y - 1, w + 1.6, h + 2, 0.5, col, "")
	K:layer("lit")
	pane(K, x, y, w, h, 0.65, "#8fb4bd")
	K:layer("trim")
	local r = Random.new(seed)
	local cols = { "#e8503a", "#f2b233", "#3f9f5a", "#3b7fc4", "#d85a9a", "#f4f1e6", "#7a4fc0" }
	local rows = floor(h / 3)
	for j = 0, rows - 1 do
		local yy = y + 0.3 + j * h / rows
		pane(K, x, yy, w, 0.35, 0.8, "#4d5a66")
		local px = -w / 2 + 0.6
		while px < w / 2 - 1.6 do
			local gw = 1 + r:NextNumber() * 1.6
			pane(K, x + px + gw / 2, yy + 0.35, gw, h / rows * (0.45 + r:NextNumber() * 0.35), 0.8, cols[r:NextInteger(1, #cols)])
			px += gw + 0.35 + (if r:NextNumber() < 0.2 then 1.2 else 0)
		end
	end
	for i = 0, 2 do
		bar(K, x - w / 2 + w * i / 2, y, 0.5, h, 1.1, col, "tb", 0.6)
	end
end
function T.HR_Mart(MK) -- shell: x -35..35, z -25..25, roof top 19.05; door x -6..6 up to 10.55. Tinted parts are white here; the sign text is set when it is installed
	local K = overlay(MK, "HR_Mart", 76, 60, 42, { seed = 15, glow = "cool", lit = 0.7, tints = { "#ff8c26", "#2a8fd0" } })
	local W, D, CR, YL, RED = "#f6f2ea", "#2b323d", "#fbeed2", "#ffc93a", "#d8402c"
	-- fascia: a tinted box with two stripes right round, higher over the door
	K:layer("paint"):color(Color3.new(1, 1, 1))
	brim(K, 14.4, 73.2, 53.2):box(0, 14.4, 0, 73.2, 8, 53.2, { skip = "t" })
	K:box(0, 22.4, -23.4, 40, 8.6, 6.4)
	K:layer("trim"):color(hex(W))
	brim(K, 16, 73.7, 53.7):box(0, 16, 0, 73.7, 1.1, 53.7)
	brim(K, 18, 73.7, 53.7):box(0, 18, 0, 73.7, 0.6, 53.7)
	brim(K, 22.4, 74.4, 54.4):box(0, 22.4, 0, 74.4, 0.9, 54.4, { top = hex("#8a919c") })
	K:color(hex("#767d88")):box(0, 23.2, 1, 71, 0.2, 50, { skip = "fklr" })
	K:color(hex(D)):box(0, 31, -23.4, 41.4, 1, 7.6, { bottom = true })
	for _, k in { 0, 180 } do
		K:at(CF(0, 0, 0) * ANG(0, rad(k), 0) * CF(0, 0, if k == 0 then -26.6 else -26.6), function()
			neon(K, 0, 14, 73.8, 0.7, 0.4, "#ffd9a0", "", -0.4)
		end)
	end
	-- sign board
	K:at(CF(0, 0, -26.6), function()
		K:layer("trim")
		bar(K, 0, 20.4, 37, 9.4, 0.7, "#fff6e4", "")
		K:layer("neon")
		frame(K, 0, 20.9, 36, 8.4, 0.6, 1.2, "#e8720c", 0.7)
		K:sign("SUNNY MART", -4.6, 25.1, -1, 25, 6.6, "f", { ink = "#d8402c", glow = true })
		local P = pen(K, 13, 21.4, 7.6, 7.6, 1, 0.2) -- sun over a wave
		P.to(0.5, 0.5)
		P.arc(0, 0.02, 0.46, 0.46, 12, "#ffb52e")
		P.arc(0, 0.02, 0.33, 0.33, 12, "#ffe08a")
		P.poly({ { -0.5, -0.5 }, { 0.5, -0.5 }, { 0.5, -0.12 }, { 0.25, -0.02 }, { 0, -0.14 }, { -0.25, -0.02 }, { -0.5, -0.12 } }, "#2aa0e0")
	end)
	-- front: goods in the windows, door frame, awning, open sign
	K:at(CF(0, 0, -25), function()
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, s * 21.2, 0.6, 27.8, 2.4, 0.9, RED, "b")
			bar(K, s * 21.2, 3, 27.8, 0.5, 1.1, W, "")
			goods(K, s * 21, 4.6, 24, 6.4, D, 5 + s)
			K:layer("trim")
			bar(K, s * 7.6, 0.6, 1.2, 12.6, 1.6, W, "b")
			bar(K, s * 34.6, 0.6, 1.6, 13.8, 1.4, W, "b")
			awning(K, s * 21, 13.9, 26.6, 3, 1.5, RED, W, 11)
		end
		bar(K, 0, 11.6, 16.4, 1.6, 2, W, "")
		K:sign("OPEN 24 HOURS", 0, 12.4, -2.2, 14, 1.3, "f", { ink = "#d8402c", glow = true })
		neon(K, 0, 11, 14, 0.5, 1.6, "#ffd9a0", "")
	end)
	-- ice box, papers, gas bottles beside the windows (against the wall)
	K:layer("trim"):color(hex("#e9f2f6")):box(-30, 0.6, -27, 6, 5.4, 2.6, { skip = "b" }):color(hex("#3b7fc4")):box(-30, 4.6, -27, 6.2, 1.2, 2.8)
	K:color(hex("#c4452f")):box(30.4, 0.6, -26.8, 2.4, 4.4, 2):color(hex("#3f7fb0")):box(27.4, 0.6, -26.8, 2.4, 4.4, 2)
	-- sides: painted stripes and a big slice of the logo
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 35, 0, 0) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			bar(K, 0, 0.6, 50.6, 2.4, 0.5, RED, "")
			bar(K, 0, 3, 50.6, 0.5, 0.7, W, "")
			local P = pen(K, 0, 3.6, 22, 10.2, 0.3, 0.12, "trim")
			P.to(0.5, 0)
			P.arc(0, 0, 0.95, 0.92, 14, "#ffb52e", 0, 180)
			P.arc(0, 0, 0.7, 0.68, 14, "#ffd566", 0, 180)
			P.arc(0, 0, 0.45, 0.44, 12, "#fff0c0", 0, 180)
			for _, s in { -1, 1 } do
				bar(K, s * 18.6, 7, 7, 4, 0.6, "#24364c", "")
			end
		end)
	end
	-- back
	K:at(CF(0, 0, 25) * ANG(0, pi, 0), function()
		K:layer("trim")
		bar(K, 0, 0.6, 70.6, 2.4, 0.5, D, "")
		service(K, 16, 14)
		K:layer("trim")
		bar(K, -6, 0.6, 5, 9, 0.6, "#8d95a5", "b")
		bar(K, -6, 9.6, 7, 0.8, 2.6, D, "")
		for _, x in { -18, -27 } do
			bar(K, x, 7, 6, 3.4, 0.6, "#24364c", "")
		end
	end)
	-- roof machines
	ac(K, -18, 23.2, 8, 14, 5, 9, 2)
	ac(K, 14, 23.2, 10, 10, 5, 9, 1)
	dish(K, 26, 23.2, -4, 3, 140)
	return K
end

-- [/HR_Mart]

-- [HR_Gas]
function T.HR_Gas(MK) -- shell: x -35..35, z -25..25, roof top 19.05; door x -6..6 up to 10.55. The pump canopy stands on the free ground at x -36..26, z -60..-38 (a yard bench and bushes stand from z -60 on)
	local K = overlay(MK, "HR_Gas", 80, 100, 40, { seed = 27, glow = "cool", lit = 0.7 })
	local W, GR, DG, LM, D, ST = "#f5f7f6", "#14936c", "#0c5a46", "#c8e04a", "#2b323d", "#b9c1ca"
	local NEO = "#16c98a"
	-- shop: a white wave roof line over a green band
	K:layer("trim"):color(hex(GR))
	brim(K, 13.6, 73, 53):box(0, 13.6, 0, 73, 4.6, 53, { skip = "t" })
	K:color(hex(LM))
	brim(K, 18.2, 73.6, 53.6):box(0, 18.2, 0, 73.6, 1, 53.6, { skip = "t" })
	K:color(hex(W))
	brim(K, 19.2, 74.4, 54.4):box(0, 19.2, 0, 74.4, 3.6, 54.4, { top = hex("#98a1ab") })
	for _, k in { 0, 180 } do
		K:at(CF(0, 0, 0) * ANG(0, rad(k), 0) * CF(0, 0, -26.5), function()
			neon(K, 0, 13.1, 73.6, 0.7, 0.4, NEO, "", -0.4)
		end)
	end
	K:at(CF(0, 0, -27.2), function()
		K:layer("trim") -- raised sign panel with a leaning end
		K:poly({ V(24, 14.6, -0.8), V(-24, 14.6, -0.8), V(-20, 27.6, -0.8), V(20, 27.6, -0.8) }, hex(DG))
		K:poly({ V(-24, 14.6, 2.6), V(24, 14.6, 2.6), V(20, 27.6, 2.6), V(-20, 27.6, 2.6) }, hex(DG))
		K:quad(V(20, 27.6, -0.8), V(-20, 27.6, -0.8), V(-20, 27.6, 2.6), V(20, 27.6, 2.6), hex(LM))
		for _, s in { -1, 1 } do
			local a, b, c, d = V(s * 24, 14.6, -0.8), V(s * 20, 27.6, -0.8), V(s * 20, 27.6, 2.6), V(s * 24, 14.6, 2.6)
			if s > 0 then
				K:quad(d, a, b, c, hex(LM))
			else
				K:quad(a, d, c, b, hex(LM))
			end
		end
		letters(K, "BAYLINE", 0, 19.4, 6.4, 1.2, "#dfe9e4")
		K:sign("GAS  -  SNACKS  -  AIR", 0, 16.7, -1.2, 34, 2.4, "f", { ink = "#d9ee7a", glow = true })
	end)
	K:at(CF(0, 0, -25), function()
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, s * 21.2, 0.6, 27.8, 2.4, 0.9, DG, "b")
			goods(K, s * 21, 4.6, 24, 7, D, 11 + s)
			K:layer("trim")
			bar(K, s * 7.6, 0.6, 1.2, 12.6, 1.6, GR, "b")
			bar(K, s * 34.6, 0.6, 1.6, 12.6, 1.4, GR, "b")
		end
		bar(K, 0, 11.6, 16.4, 1.6, 2, GR, "")
		K:sign("OPEN", 0, 12.4, -2.2, 8, 1.3, "f", { ink = "#ffffff", glow = true })
	end)
	K:layer("trim"):color(hex("#e9f2f6")):box(-30, 0.6, -27, 6, 5.4, 2.6, { skip = "b" }):color(hex(GR)):box(-30, 4.6, -27, 6.2, 1.2, 2.8)
	for _, x in { 27, 29.4, 31.8 } do -- gas bottles
		K:color(hex("#e8f0ee")):cyl(x, 0.6, -26.6, 1, 3.4, 7, { r2 = 0.8 })
	end
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 35, 0, 0) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			bar(K, 0, 0.6, 50.6, 2.4, 0.5, DG, "")
			for i = -1, 1 do
				bar(K, i * 15, 6, 9, 5, 0.6, "#24364c", "")
			end
			for i = -2, 1 do
				bar(K, i * 15 + 7.5, 3, 1, 10.6, 0.7, ST, "tb")
			end
		end)
	end
	K:at(CF(0, 0, 25) * ANG(0, pi, 0), function()
		K:layer("trim")
		bar(K, 0, 0.6, 70.6, 2.4, 0.5, DG, "")
		service(K, 17, 14)
		K:layer("trim")
		bar(K, -4, 0.6, 5, 9, 0.6, "#8d95a5", "b")
		bar(K, -22, 7, 12, 3.4, 0.6, "#24364c", "")
	end)
	ac(K, -16, 22.8, 8, 14, 5, 9, 2)
	ac(K, 14, 22.8, 10, 10, 5, 9, 1)

	-- pump canopy
	local CX, CZ = -5, -49
	K:layer("trim"):color(hex(W)):box(CX, 17.4, CZ, 62, 3.6, 21, { bottom = true, top = hex("#98a1ab") })
	K:color(hex(GR)):box(CX, 18, CZ, 62.6, 1.8, 21.6, { bottom = true, skip = "t" })
	K:color(hex(LM)):box(CX, 19.8, CZ, 62.8, 0.5, 21.8, { bottom = true })
	for _, k in { 0, 180, 90, -90 } do
		local wide = k % 180 == 0
		K:at(CF(CX, 0, CZ) * ANG(0, rad(k), 0) * CF(0, 0, if wide then -10.8 else -31.3), function()
			neon(K, 0, 17, if wide then 63 else 22, 0.6, 0.4, NEO, "", -0.4)
			if wide then
				letters(K, "BAYLINE", 0, 17.9, 2, 0.4, "#f2f6f4")
			end
		end)
	end
	for i = -1, 1 do
		for _, z in { CZ - 5.5, CZ + 5.5 } do
			K:layer("neon"):color(hex("#e6e2d2")):box(CX + i * 20, 17.1, z, 7, 0.3, 2.4, { bottom = true, skip = "t" })
		end
	end
	for _, z in { CZ } do -- one island with four pumps
		K:layer("trim"):color(hex("#c9cfd6")):box(CX, 0.2, z, 50, 0.9, 5, { skip = "b" })
		K:color(hex(LM)):box(CX - 25.6, 0.2, z, 1.4, 1, 5.2, { skip = "b" }):box(CX + 25.6, 0.2, z, 1.4, 1, 5.2, { skip = "b" })
		for _, x in { -22, 22 } do -- columns
			K:color(hex(W)):box(CX + x, 1.1, z, 2, 16.4, 2, { skip = "tb" })
			K:color(hex(GR)):box(CX + x, 1.1, z, 2.6, 3.4, 2.6)
		end
		for _, x in { -14.4, -4.8, 4.8, 14.4 } do -- pumps
			K:color(hex(W)):box(CX + x, 1.1, z, 4, 7, 2.6, { top = hex(GR) })
			K:color(hex(GR)):box(CX + x, 8.1, z, 4.6, 1.8, 3)
			for _, k in { 0, 180 } do
				K:at(CF(CX + x, 0, z) * ANG(0, rad(k), 0) * CF(0, 0, -1.3), function()
					K:layer("neon")
					pane(K, 0, 5.4, 2.8, 1.8, 0.15, "#3f9db8")
					K:layer("trim")
					pane(K, 0, 1.6, 3.2, 3.2, 0.15, DG)
					bar(K, -1, 2.4, 0.7, 2, 0.8, D, "", 0.1)
					bar(K, 1, 2.4, 0.7, 2, 0.8, "#d8402c", "", 0.1)
				end)
			end
			K:layer("trim")
		end
	end
	-- price board on a pole at the corner of the canopy
	K:layer("trim"):color(hex(D)):box(32, 0, -52, 1.6, 11, 1.6, { skip = "tb" }):color(hex(DG)):box(32, 10, -52, 8, 13, 2, { bottom = true }):color(hex(LM)):box(32, 23, -52, 8.6, 0.8, 2.6)
	for _, k in { 0, 180 } do
		K:at(CF(32, 0, -52) * ANG(0, rad(k), 0) * CF(0, 0, -1), function()
			letters(K, "GAS", 0, 18.6, 3.2, 0.2, "#dfe9e4")
			letters(K, "2.49", 0.6, 14.6, 2.6, 0.2, "#e8720c")
			letters(K, "1.99", 0.6, 11, 2.6, 0.2, NEO)
		end)
	end
	return K
end

-- [/HR_Gas]

-- [HR_Guns]
function T.HR_Guns(MK) -- shell: x -30..30, z -22..22, roof top 19.05; door x -6..6 up to 10.55
	local K = overlay(MK, "HR_Guns", 66, 52, 44, { seed = 33, glow = "warm", lit = 0.7 })
	local OL, OD, D, ST, OR, SAND = "#5d6a4a", "#414c36", "#262a30", "#7c8590", "#e0601c", "#cbb88c"
	-- dark steel box over the top of the walls, stepped up over the door
	K:layer("trim"):color(hex(OD)):box(0, 13.4, 0, 63, 8.6, 47, { bottom = true, top = hex("#5c626a") })
	K:color(hex(D)):box(0, 22, 0, 64, 1, 48, { top = hex("#5c626a") })
	K:color(hex(OL)):box(0, 23, -20.4, 45, 9.6, 6)
	K:color(hex(D)):box(0, 32.6, -20.4, 46.4, 1, 7.2, { bottom = true })
	for _, k in { 0, 180, 90, -90 } do -- sheet metal ribs
		local wide = k % 180 == 0
		K:at(CF(0, 0, 0) * ANG(0, rad(k), 0) * CF(0, 0, if wide then -23.5 else -31.5), function()
			K:layer("trim")
			local n = if wide then 10 else 8
			for i = -n, n do
				if k ~= 0 or math.abs(i) > 7 then
					pane(K, i * (if wide then 3 else 2.8), 13.6, 1, 8, 0.25, OL)
				end
			end
			neon(K, 0, 12.9, if wide then 63.6 else 47.6, 0.6, 0.4, OR, "", -0.4)
		end)
	end
	-- sign: the name between two cartridges, a target above
	K:at(CF(0, 0, -23.5), function()
		K:layer("trim")
		bar(K, 0, 14.6, 45, 15.8, 0.6, D, "")
		K:layer("neon")
		frame(K, 0, 15.6, 43, 13.8, 0.6, 1.1, OR, 0.6)
		K:sign("AMMO & ARMS", 0, 22.6, -0.9, 32, 8.4, "f", { ink = "#ffe2b0", glow = true })
		K:sign("RANGE  -  REPAIR  -  LICENSED DEALER", 0, 17.3, -0.9, 33, 2, "f", { ink = "#f2a25a", glow = true })
		for _, s in { -1, 1 } do
			local x = s * 18.6
			neon(K, x, 16.8, 2.6, 6.6, 1.4, "#c98a1a", "", 0.6)
			neon(K, x, 16.4, 3.2, 0.7, 1.5, "#c98a1a", "", 0.6)
			K:layer("neon"):color(hex("#b8582a"))
			K:poly({ V(x + 1.1, 23.6, -1.3), V(x - 1.1, 23.6, -1.3), V(x - 0.9, 26, -1.3), V(x, 27.6, -1.3), V(x + 0.9, 26, -1.3) }, hex("#c05a24"))
		end
	end)
	K:layer("trim"):color(hex(D)):box(0, 33.6, -20.4, 1, 3, 1):box(-5, 33.6, -20.4, 0.8, 2, 0.8):box(5, 33.6, -20.4, 0.8, 2, 0.8)
	for _, k in { 0, 180 } do
		K:at(CF(0, 0, -20.4) * ANG(0, rad(k), 0) * CF(0, 0, -0.5), function()
			local P = pen(K, 0, 34.4, 13, 13, 0, 0.25)
			P.to(0.5, 0.5)
			for i, c in { "#ff6a24", "#fff0d0", "#ff6a24", "#fff0d0", "#ff3a1a" } do
				P.arc(0, 0, 0.5 - (i - 1) * 0.1, 0.5 - (i - 1) * 0.1, 16, c)
			end
		end)
	end
	-- front: barred windows, sand bag course, door frame with a red lamp
	K:at(CF(0, 0, -22), function()
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, s * 18.6, 0.6, 23, 2.8, 1, D, "b")
			bar(K, s * 18.6, 4.2, 18.6, 7.4, 0.6, D, "")
			K:layer("lit")
			pane(K, s * 18.6, 5, 17, 5.8, 0.8, glowColor(K))
			K:layer("trim")
			-- goods on a rack: long cases and boxes, no real models
			for i = 0, 3 do
				pane(K, s * 18.6 - 6 + i * 4, 5.4, 2.6, 1.8 + (i % 2) * 1.2, 0.95, if i % 2 == 0 then OD else "#8a6a3c")
			end
			for i = 0, 6 do
				bar(K, s * 18.6 - 8.4 + i * 2.8, 4.4, 0.4, 7, 1.4, ST, "tb", 1)
			end
			bar(K, s * 18.6, 7.8, 18, 0.4, 1.5, ST, "", 1)
			bar(K, s * 7.6, 0.6, 1.2, 12, 1.8, OR, "b")
			bar(K, s * 29.4, 0.6, 1.8, 13, 1.4, OD, "b")
		end
		bar(K, 0, 11.2, 16.4, 1.7, 2.2, OR, "")
		K:sign("OPEN", 0, 12.05, -2.4, 7, 1.4, "f", { ink = "#ffffff", glow = true })
	end)
	-- sides and back: camouflage patches on olive steel
	for _, q in { { 1, 90, 30, 44 }, { -1, -90, 30, 44 }, { 0, 180, 22, 60 } } do
		K:at(CF(0, 0, 0) * ANG(0, rad(if q[1] == 0 then 180 else -90 * q[1]), 0) * CF(0, 0, -q[3]), function()
			K:layer("trim")
			bar(K, 0, 0.6, q[4] + 0.6, 12.8, 0.3, OL, "b")
			bar(K, 0, 0.6, q[4] + 1, 2.8, 0.7, D, "")
			local r = Random.new(7 + q[1])
			for i = 1, floor(q[4] / 8) do
				local cx, cy = -q[4] / 2 + i * 7.6 - 1, 5 + r:NextNumber() * 5
				local pts = {}
				for a = 0, 6 do
					local t = -a / 7 * pi * 2
					local rr = 0.7 + r:NextNumber() * 0.6
					pts[a + 1] = V(cx + cos(t) * 3.6 * rr, min(12.8, max(3.7, cy + sin(t) * 2.4 * rr)), -0.45)
				end
				K:poly(pts, hex(if i % 3 == 0 then SAND elseif i % 3 == 1 then OD else "#7d8a63"))
			end
		end)
	end
	K:at(CF(0, 0, 22) * ANG(0, pi, 0), function()
		service(K, 14, 13)
		K:layer("trim")
		bar(K, -8, 0.6, 5, 9, 0.8, ST, "b")
		bar(K, -8, 9.6, 7, 0.8, 2.6, D, "")
	end)
	ac(K, -14, 23, 6, 13, 5, 9, 2)
	ac(K, 13, 23, 8, 9, 5, 9, 1)
	mast(K, 26, 23, 16, 9, "red", 0.8)
	return K
end

-- [/HR_Guns]

-- [HR_Safehouse]
function T.HR_Safehouse(MK) -- shell: x -30..30, z -25..25, roof top 17.05; door x -7..7 up to 10.55
	local K = overlay(MK, "HR_Safehouse", 66, 58, 44, { seed = 19, glow = "warm", lit = 0.6, tints = { "#eba27c", "#86c2bb" } })
	local W, CR, TILE, TD, WOOD, SH, LEAF = "#fbf6ea", "#e6d8ba", "#c2573a", "#9a4029", "#6b4630", "#2f7d72", "#4f9a44"
	-- belt course over the ground floor
	K:layer("trim"):color(hex(W)):box(0, 15.2, 0, 61.6, 2.4, 51.6, { bottom = true, top = hex("#c9b48f") })
	-- upper floor (tinted) with a tiled hip roof; roof terrace on the right
	K:layer("paint"):color(Color3.new(1, 1, 1)):box(-9, 17.6, 2, 41, 11, 44, { skip = "t" })
	K:layer("trim"):color(hex(W)):box(-9, 27.8, 2, 42.4, 1, 45.4, { bottom = true })
	K:color(hex(TILE)):hip(-9, 28.8, 2, 47, 10, 50, { ridge = 0, thick = 0.9 })
	for _, k in { 0, 90, 180, 270 } do -- tile courses
		K:at(CF(-9, 0, 2) * ANG(0, rad(k), 0), function()
			local hd = if k % 180 == 0 then 25 else 23.5
			local hw = if k % 180 == 0 then 23.5 else 25
			for i = 1, 3 do
				local f, g = i * 0.25, i * 0.25 + 0.035
				local y1, y2 = 29.75 + 10 * f, 29.75 + 10 * g
				K:quad(V(hw * (1 - f), y1, -hd * (1 - f)), V(-hw * (1 - f), y1, -hd * (1 - f)), V(-hw * (1 - g), y2, -hd * (1 - g)), V(hw * (1 - g), y2, -hd * (1 - g)), hex(TD))
			end
		end)
	end
	K:color(hex(CR)):box(-20, 30, 12, 4, 9, 4):color(hex(TD)):box(-20, 39, 12, 5, 1, 5, { bottom = true })
	-- a window with shutters
	local function shutter(x, y, w, h, arch)
		if arch then
			archWindow(K, x, y, w, h, w * 0.45, { col = W, t = 0.7, nx = 2, lit = 0.6 })
		else
			window(K, x, y, w, h, { col = W, t = 0.59, nx = 2, ny = 2, sill = CR, lit = 0.6 })
		end
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, x + s * (w / 2 + 1.7), y, 1.9, h, 0.7, SH, "b")
			for i = 1, 3 do
				pane(K, x + s * (w / 2 + 1.7), y + h * i / 4 - 0.2, 1.4, 0.4, 0.85, "#24645b")
			end
		end
	end
	local function flowers(x, y, w, col)
		K:layer("trim")
		bar(K, x, y, w, 1, 1.8, WOOD, "")
		bar(K, x, y + 1, w - 0.4, 0.7, 1.6, LEAF, "b")
		for i = 0, 3 do
			bar(K, x - w / 2 + (i + 0.6) * w / 4.2, y + 1.6, 0.9, 0.6, 1.5, col, "b", 0.5)
		end
	end
	-- front, ground floor
	K:at(CF(0, 0, -25), function()
		for _, s in { -1, 1 } do
			for i, x in { 14, 23.6 } do
				shutter(s * x, 5, 4.4, 4, true)
				flowers(s * x, 2.9, 6, if i == 1 then "#e0457f" else "#f2b233")
			end
			K:layer("trim")
			bar(K, s * 21.5, 0.6, 17.6, 1.6, 0.6, CR, "")
			bar(K, s * 8.7, 0.6, 1.4, 12.4, 1.4, W, "b")
			neon(K, s * 8.7, 8, 0.9, 1.7, 2.3, "#ffd9a0", "", 1.4)
		end
		-- tiled porch roof on two brackets
		K:layer("trim")
		K:quad(V(10.4, 12.3, -4.6), V(-10.4, 12.3, -4.6), V(-10.4, 15.2, -0.1), V(10.4, 15.2, -0.1), hex(TILE))
		K:quad(V(-10.4, 11.7, -4.6), V(10.4, 11.7, -4.6), V(10.4, 14.6, -0.1), V(-10.4, 14.6, -0.1), hex(WOOD))
		K:quad(V(10.4, 11.7, -4.6), V(-10.4, 11.7, -4.6), V(-10.4, 12.3, -4.6), V(10.4, 12.3, -4.6), hex(TD))
		K:quad(V(10.4, 11.7, -4.6), V(10.4, 12.3, -4.6), V(10.4, 15.2, -0.1), V(10.4, 14.6, -0.1), hex(TD))
		K:quad(V(-10.4, 12.3, -4.6), V(-10.4, 11.7, -4.6), V(-10.4, 14.6, -0.1), V(-10.4, 15.2, -0.1), hex(TD))
		-- balcony with the green name board
		K:layer("trim")
		bar(K, -9, 16.4, 43, 1.2, 1.6, W, "")
		bar(K, 0, 17.6, 26, 4, 1.7, "#1f7a52", "", 1.1)
		neon(K, 0, 17.4, 26.6, 0.4, 2, "#1fc07c", "", 1)
		neon(K, 0, 21.4, 26.6, 0.4, 2, "#1fc07c", "", 1)
		K:sign("SAFEHOUSE", -1.8, 19.6, -1.9, 20, 3.2, "f", { ink = "#eafff4", glow = true })
		K:layer("neon"):color(hex("#dff5ea")) -- little house
		K:poly({ V(12.2, 18.2, -1.95), V(9.4, 18.2, -1.95), V(9.4, 19.8, -1.95), V(10.8, 21, -1.95), V(12.2, 19.8, -1.95) }, hex("#dff5ea"))
	end)
	-- upper front windows, set back behind the balcony
	K:at(CF(-9, 0, -20), function()
		for i = -1, 1 do
			shutter(i * 12.6, 18.6, 5, 7, false)
		end
	end)
	-- terrace: white balustrade, parasol, plants
	local function rail(x1, z1, x2, z2)
		local len = sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2)
		K:at(CF((x1 + x2) / 2, 0, (z1 + z2) / 2) * ANG(0, math.atan2(-(z2 - z1), x2 - x1), 0), function()
			K:layer("trim"):color(hex(W)):box(0, 20.4, 0, len + 0.8, 0.7, 1, { bottom = true })
			local n = floor(len / 3)
			for i = 0, n do
				K:box(-len / 2 + len * i / n, 17.6, 0, 0.7, 2.8, 0.7, { skip = "tb" })
			end
		end)
	end
	rail(14, -24.6, 29.6, -24.6)
	rail(29.6, -24.6, 29.6, 24.6)
	rail(12, 24.6, 29.6, 24.6)
	rail(-29, -24.6, -14, -24.6)
	K:layer("trim"):color(hex(W)):box(21, 17.6, 6, 0.5, 8, 0.5, { skip = "tb" })
	K:color(hex("#f2b233")):cyl(21, 24.6, 6, 6, 2.6, 8, { r2 = 0.3, bottom = true })
	K:color(hex(WOOD)):cyl(21, 19.6, 6, 2.6, 0.5, 8, { bottom = true }):box(17, 17.6, 9, 2.4, 1.6, 2.4):box(25, 17.6, 3, 2.4, 1.6, 2.4)
	for i, p in { { 26.6, -21.4 }, { 15, 21 }, { 26.6, 21 } } do
		K:color(hex(TD)):cyl(p[1], 17.6, p[2], 1.5, 2, 6):color(hex(LEAF)):blob(p[1], 21, p[2], 2.1, 2.2, 2.1, i, 0.15)
	end
	-- sides
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 30, 0, 0) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			bar(K, 0, 0.6, 50.4, 1.6, 0.5, CR, "")
			if sx > 0 then
				bar(K, 9, 0.6, 15, 10.4, 0.5, W, "b")
				bar(K, 9, 0.6, 13, 9.4, 0.8, SH, "b")
				for i = 1, 4 do
					pane(K, 9, 0.8 + i * 1.8, 12.4, 0.35, 0.95, "#24645b")
				end
				shutter(-14, 5, 5, 5, false)
			else
				for i = -1, 1 do
					shutter(i * 15, 5, 5, 5, false)
				end
			end
		end)
	end
	K:at(CF(-29.5, 0, 2) * ANG(0, rad(90), 0), function()
		shutter(-10, 19.4, 4.6, 6, false)
		shutter(10, 19.4, 4.6, 6, false)
	end)
	K:at(CF(11.5, 0, 2) * ANG(0, rad(-90), 0), function()
		shutter(-12, 19.4, 4.6, 6, false)
		K:layer("lit")
		pane(K, 4, 17.8, 9, 8, 0.3, "#bd9c72")
		K:layer("trim")
		frame(K, 4, 17.8, 9, 8, 0.6, 0.8, W)
		bar(K, 4, 17.8, 0.5, 8, 0.7, W, "tb")
	end)
	-- back
	K:at(CF(0, 0, 25) * ANG(0, pi, 0), function()
		K:layer("trim")
		bar(K, 0, 0.6, 60.4, 1.6, 0.5, CR, "")
		for _, x in { -20, 0, 20 } do
			shutter(x, 5, 5, 5, false)
		end
	end)
	K:at(CF(-9, 0, 24) * ANG(0, pi, 0), function()
		shutter(-11, 19.4, 4.6, 6, false)
		shutter(11, 19.4, 4.6, 6, false)
	end)
	-- bougainvillea on the front corner
	K:layer("trim")
	for i, p in { { -29.6, 13.6, -25.2, 2.4 }, { -28, 16.4, -25.6, 2.8 }, { -24.6, 18.2, -25.4, 2.4 }, { -30.2, 9.6, -25, 1.7 }, { -30.4, 16.6, -22, 2.4 } } do
		K:color(hex(if i % 3 == 0 then LEAF else "#d63a86")):blob(p[1], p[2], p[3], p[4], p[4] * 0.8, p[4] * 0.7, i + 3, 0.2)
	end
	dish(K, 6, 30.4, 16, 2.4, 200)
	return K
end

-- [/HR_Safehouse]

-- [HR_Bus]
function T.HR_Bus(MK) -- shelter slab: x -60..60, z -15..15, y 13.55..15.55; posts at x -55, 0, 55 (z -10); benches at the same x (z 8); the road is on -Z
	local K = overlay(MK, "HR_Bus", 150, 46, 40, { seed = 8, glow = "cool", lit = 0.8 })
	local W, TL, TD, D, YL, WD = "#f3f5f7", "#1f86c9", "#154f7d", "#232a34", "#f2b91f", "#b07b4a"
	local BL = "#22a7e6"
	-- a folded white wing over the old slab: low in the middle, high to the road
	local prof = { { -23, 21.4 }, { -12, 17.6 }, { 5, 16.4 }, { 20, 19.4 } } -- z, y of the top
	local X = 67
	for i = 1, 3 do
		local a, b = prof[i], prof[i + 1]
		K:layer("trim")
		K:quad(V(-X, a[2], a[1]), V(-X, b[2], b[1]), V(X, b[2], b[1]), V(X, a[2], a[1]), hex(if i == 2 then "#dfe4ea" else W))
	end
	-- wooden soffit in front of and behind the slab, end caps
	K:quad(V(X, 13.4, -14.6), V(-X, 13.4, -14.6), V(-X, 20.2, -23), V(X, 20.2, -23), hex(WD))
	K:quad(V(-X, 13.4, 14.6), V(X, 13.4, 14.6), V(X, 18.2, 20), V(-X, 18.2, 20), hex(WD))
	for _, s in { -1, 1 } do
		if s > 0 then
			K:quad(V(60, 13.4, 14.6), V(60, 13.4, -14.6), V(X, 13.4, -14.6), V(X, 13.4, 14.6), hex(WD))
		else
			K:quad(V(-X, 13.4, 14.6), V(-X, 13.4, -14.6), V(-60, 13.4, -14.6), V(-60, 13.4, 14.6), hex(WD))
		end
		-- the end in three convex pieces
		local h1 = { V(s * X, 13.4, -14.6), V(s * X, 20.2, -23), V(s * X, 21.4, -23), V(s * X, 17.6, -12), V(s * X, 13.4, -12) }
		local h2 = { V(s * X, 13.4, -12), V(s * X, 17.6, -12), V(s * X, 16.4, 5), V(s * X, 13.4, 5) }
		local h3 = { V(s * X, 13.4, 5), V(s * X, 16.4, 5), V(s * X, 19.4, 20), V(s * X, 18.2, 20), V(s * X, 13.4, 14.6) }
		for _, h in { h1, h2, h3 } do
			if s < 0 then
				local r = {}
				for i = #h, 1, -1 do
					table.insert(r, h[i])
				end
				h = r
			end
			K:poly(h, hex(TL))
		end
	end
	K:at(CF(0, 0, -23), function()
		K:layer("trim")
		K:quad(V(X, 20.2, 0), V(-X, 20.2, 0), V(-X, 21.4, 0), V(X, 21.4, 0), hex(TL))
		neon(K, 0, 19.7, X * 2, 0.7, 0.4, BL, "", -0.5)
	end)
	K:at(CF(0, 0, 20) * ANG(0, pi, 0), function()
		K:layer("trim")
		K:quad(V(X, 18.2, 0), V(-X, 18.2, 0), V(-X, 19.4, 0), V(X, 19.4, 0), hex(TL))
		neon(K, 0, 17.7, X * 2, 0.7, 0.4, BL, "", -0.5)
	end)
	-- skylights in the valley of the roof
	for i = -2, 2 do
		for q, c in { "#154f7d", "#5fa6c4" } do
			local w, z1, z2, up = 9.6 - q * 0.8, -9.4 + q * 0.7, 3 - q * 0.7, q * 0.15
			local function y(z)
				return 17.6 - (z + 12) / 17 * 1.2 + up
			end
			local x = i * 25
			K:layer("trim"):quad(V(x - w, y(z1), z1), V(x - w, y(z2), z2), V(x + w, y(z2), z2), V(x + w, y(z1), z1), hex(c))
		end
	end
	-- light lines in the soffit
	K:layer("neon"):color(hex("#e8e2cc"))
	for _, x in { -44, -22, 0, 22, 44 } do
		K:box(x, 13.2, 0, 12, 0.3, 1.2, { bottom = true, skip = "t" })
	end
	-- tree-shaped columns round the old posts
	for _, x in { -55, 0, 55 } do
		K:layer("trim"):color(hex(TD)):box(x, 0.5, -10, 3.4, 2, 3.4, { skip = "b" }):color(hex(W)):box(x, 2.5, -10, 2.2, 11, 2.2, { skip = "tb" })
		for _, k in { 0, 90 } do
			K:at(CF(x, 0, -10) * ANG(0, rad(k), 0), function()
				for _, s in { -1, 1 } do
					beam(K, s * 0.8, 6.4, s * 5, 13.5, 0.9, 0.45, W, -0.45)
					K:at(ANG(0, pi, 0), function()
						beam(K, s * 0.8, 6.4, s * 5, 13.5, 0.9, 0.45, W, -0.45, "tb")
					end)
				end
			end)
		end
	end
	-- the name on the roof
	K:at(CF(0, 0, -20), function()
		K:layer("trim")
		bar(K, 0, 21.4, 70, 6.8, 0, D, "", -0.8)
		bar(K, 0, 28.2, 70.8, 0.6, 0.3, TL, "", -1.1)
		for i = -4, 4 do
			bar(K, i * 8, 19.6, 0.6, 1.8, -0.1, D, "tb", -0.7)
		end
		letters(K, "VERANO TRANSIT", 0, 22.4, 4.8, 0.4, BL)
	end)
	K:at(CF(0, 0, -19.2) * ANG(0, pi, 0), function()
		K:layer("trim")
		pane(K, 0, 21.4, 70, 6.8, 0.02, D)
		pane(K, 0, 28.2, 70.8, 0.6, 0.32, TL)
		letters(K, "VERANO TRANSIT", 0, 22.4, 4.8, 0.4, BL)
	end)
	-- ticket booths
	for _, x in { -28, 28 } do
		K:layer("trim"):color(hex(TL)):box(x, 0.5, 8, 10, 3.6, 6.4, { skip = "b" }):color(hex(W)):box(x, 4.1, 8, 9.4, 4.4, 5.8):color(hex(TL)):box(x, 8.5, 8, 11, 1.4, 7.4, { bottom = true })
		sides(K, x, 8, 9.4, 5.8, "fkrl", function(w, sd)
			K:layer("lit")
			pane(K, 0, 4.5, w - 1.2, 3.6, 0.2, "#8fb4bd")
			K:layer("trim")
			if w > 6 then
				bar(K, 0, 4.5, 0.4, 3.6, 0.4, W, "tb")
				if sd == "f" then
					bar(K, 0, 3.9, w, 0.5, 1.4, D, "")
				end
			end
		end)
		K:sign("TICKETS", x, 9.2, 4.1, 8, 1.2, "f", { ink = "#ffffff", glow = true })
	end
	-- departures board and route totems
	K:at(CF(0, 0, -16), function()
		K:layer("trim")
		for _, x in { -9, 9 } do
			bar(K, x, 13.4, 0.5, 1.4, 0.2, D, "tb", -0.3)
		end
		bar(K, 0, 9.4, 27, 4, 0.5, D, "", -0.5)
		K:sign("1  HARBORSIDE   3 MIN", 0, 12.3, -0.7, 25, 1.5, "f", { ink = "#ffc24a", glow = true })
		K:sign("2  CHINATOWN   9 MIN", 0, 10.6, -0.7, 25, 1.5, "f", { ink = "#ffc24a", glow = true })
	end)
	K:at(CF(0, 0, -15.5) * ANG(0, pi, 0), function()
		K:layer("trim")
		pane(K, 0, 9.4, 27, 4, 0.15, D)
		K:sign("DEPARTURES", 0, 11.4, -0.4, 20, 2.4, "f", { ink = "#ffc24a", glow = true })
	end)
	for i, x in { -14, 14 } do
		K:layer("trim"):color(hex(D)):box(x, 0.5, -11, 4.4, 8.6, 1, { skip = "b" })
		for _, k in { 0, 180 } do
			K:at(CF(x, 0, -11) * ANG(0, rad(k), 0) * CF(0, 0, -0.5), function()
				K:layer("neon")
				pane(K, 0, 7, 4, 1.6, 0.15, BL)
				K:layer("lit")
				pane(K, 0, 1.8, 3.8, 4.8, 0.15, "#86aab8")
				K:layer("trim") -- a line map
				pane(K, -1, 2.6, 0.35, 3.4, 0.3, "#e0457f")
				pane(K, 0.6, 2.2, 0.35, 3.4, 0.3, YL)
				pane(K, -0.2, 4, 2.6, 0.35, 0.35, "#2f8f5a")
			end)
		end
	end
	-- pylon
	K:layer("trim"):color(hex(TD)):box(-71, 0, -12, 6.6, 27, 3, { skip = "b" }):color(hex(TL)):box(-71, 27, -12, 7.4, 1.2, 3.8, { bottom = true })
	for _, k in { 0, 180 } do
		K:at(CF(-71, 0, -12) * ANG(0, rad(k), 0) * CF(0, 0, -1.5), function()
			lettersDown(K, "BUS", 0, 19.6, 4, 5.4, 0.25, "#e8eef2")
			local P = pen(K, 0, 20.6, 5.6, 5.6, 0.2, 0.15)
			P.to(0.5, 0.5)
			P.arc(0, 0, 0.5, 0.5, 14, BL)
			P.rect(-0.28, -0.2, 0.56, 0.42, "#ffffff")
			P.rect(-0.23, 0, 0.46, 0.15, "#154f7d", true)
			P.arc(-0.15, -0.21, 0.07, 0.07, 6, "#154f7d", nil, nil, true)
			P.arc(0.15, -0.21, 0.07, 0.07, 6, "#154f7d")
			neon(K, 0, 1.6, 5.6, 0.6, 0.3, BL, "lr")
		end)
	end
	-- kerb line and bay numbers
	K:layer("trim"):color(hex(YL)):box(0, 0.5, -14.4, 124, 0.2, 1.2, { skip = "fklrb" })
	for i, x in { -40, 0, 40 } do
		K:color(hex(W)):box(x, 0.5, -17.6, 7, 0.2, 0.7, { skip = "fklrb" }):box(x, 0.5, -20.6, 7, 0.2, 0.7, { skip = "fklrb" })
	end
	return K
end

-- [/HR_Bus]

-- [HR_Halcyon]
-- A kingfisher (the halcyon), looking to the viewer's left.
local function kingfisherArt(P, u)
	local function sc(...)
		local t = {}
		for i, p in { ... } do
			t[i] = { p[1] * u, p[2] * u }
		end
		return t
	end
	P.poly(sc({ 0.2, -0.24 }, { 0.42, -0.4 }, { 0.3, -0.44 }, { 0.12, -0.32 }), "#19b8e0", true) -- tail
	P.poly(sc({ -0.12, 0.08 }, { -0.16, -0.12 }, { -0.04, -0.3 }, { 0.14, -0.34 }, { 0.26, -0.2 }, { 0.2, 0.04 }, { 0.06, 0.18 }), "#ff8a2a") -- body
	P.poly(sc({ 0.0, 0.14 }, { 0.02, -0.1 }, { 0.16, -0.3 }, { 0.36, -0.36 }, { 0.32, -0.1 }, { 0.16, 0.16 }), "#19b8e0", true)
	P.arc(-0.05 * u, 0.2 * u, 0.17 * u, 0.16 * u, 12, "#19b8e0")
	P.poly(sc({ 0.02, 0.02 }, { 0.08, -0.12 }, { 0.26, -0.28 }, { 0.22, -0.06 }), "#8cf0ff", true)
	P.poly(sc({ -0.19, 0.25 }, { -0.58, 0.16 }, { -0.19, 0.14 }), "#f4f8ff", true) -- beak
	P.poly(sc({ -0.2, 0.17 }, { 0.0, 0.05 }, { 0.12, 0.12 }, { -0.02, 0.17 }), "#ffffff", true)
	P.poly(sc({ 0.02, 0.34 }, { 0.2, 0.36 }, { 0.1, 0.24 }), "#19b8e0") -- crest
	P.arc(-0.1 * u, 0.24 * u, 0.03 * u, 0.03 * u, 6, "#0a1230")
end
local function shopsAt(K, x, w, n)
	K:at(CF(x, 0, 0), function()
		shops(K, w, { n = n, pillar = "#3a4a72" })
	end)
end
function T.HR_Halcyon(MK) -- shaft x, z -75..75, y 0.61..298.1; glass level 298..322 stays free; cap 322.1..359.6
	-- free as well: x -12..12 on the front above 298 (rappel), the lift at the back (x -7..7 up to 12), the roof round the hut (52, 50)
	local K = overlay(MK, "HR_Halcyon", 164, 170, 360, { seed = 198, glow = "cool", lit = 0.42, shop = 5 })
	K.nshop = 4
	local SL, S2, LT, GOLD = "#3a4a72", "#2c3a5e", "#9fb0cc", "#d9a441"
	local CY, MG, AM = "cyan", "mag", "#e07c08"
	local H0, H1 = 34, 298
	sides(K, 0, 0, 150, 150, "fkrl", function(w, sd)
		local side = sd == "r" or sd == "l"
		-- corner cladding with a neon edge
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, s * 69, 0.6, 13.4, H1 - 1.4, 1.1, SL, "b")
			bar(K, s * 69, 322.6, 13.4, 36, 1.1, SL, "")
			neon(K, s * 75, 16, 1.4, H1 - 18, 1.5, CY, "tb", -0.2)
			neon(K, s * 75, 323, 1.4, 35.4, 1.5, CY, "tb", -0.2)
			neon(K, s * 62, 34, 0.8, H1 - 38, 1.3, if side then MG else CY, "", 0.2)
		end
		-- floors: only the lit windows and the floor lines (the shaft itself is the dark glass)
		local n, fh = 20, (H1 - H0 - 4) / 20
		local x0, x1 = if side then 17 else 0, 60
		for f = 0, n - 1 do
			local y = H0 + f * fh + 3
			K:layer("trim")
			local gc = mix("#22466b", "#3f86a3", f / (n - 1)) -- glass ribbons, lighter towards the top
			local cut = sd == "f" and y > 204
			for _, s in { -1, 1 } do
				local a = if side then 16.5 elseif cut then 33 else 0
				pane(K, s * (a + 61) / 2, y, 61 - a, fh - 5, 0.25, gc)
				pane(K, s * (a + 61) / 2, y - 2.4, 61 - a, 1.3, 0.5, "#6f83ad")
			end
			for _, s in { -1, 1 } do
				local x = x0 + 1
				while x < x1 - 6 do
					local cells = K.rng:NextInteger(1, 3)
					local ww = min(cells * 7, x1 - x - 1)
					if K.rng:NextNumber() < K.amt then
						local mid = s * (x + ww / 2)
						-- the dial on the front stays dark behind
						if sd ~= "f" or math.abs(mid) > 36 or y < 204 then
							K:layer("lit")
							pane(K, mid, y, ww - 0.8, fh - 5, 0.4, glowColor(K))
						end
					end
					x += ww
				end
			end
		end
		K:layer("trim")
		for i = 1, 3 do
			for _, s in { -1, 1 } do
				local x = if side then 17 + i * 11 else i * 15
				bar(K, s * x, H0, 0.9, (if sd == "f" and x < 34 then 214 else H1 - 4) - H0, 0.9, S2, "tb")
			end
		end
		-- belts: over the street floors, under the glass level, round the cap
		local gap = sd == "f"
		for _, s in if gap then { -1, 1 } else { 0 } do
			local x, ww = s * 44.4, if gap then 63.2 else 152
			K:layer("trim")
			bar(K, x, 28, ww, 5.4, 1.3, SL, "")
			neon(K, x, 33.4, ww + 0.3, 1.2, 1.5, MG, "", -0.2)
			neon(K, x, 27, ww + 0.3, 1, 1.5, CY, "", -0.2)
			K:layer("trim")
			bar(K, x, 294.2, ww, 3, 1.2, SL, "")
			neon(K, x, 293, ww + 0.3, 1.2, 1.5, CY, "", -0.2)
		end
		if gap then -- flat in the middle: the rope runs here
			K:layer("trim")
			pane(K, 0, 28, 25.6, 5.4, 0.3, SL)
			K:layer("neon")
			pane(K, 0, 33.4, 25.6, 1.2, 0.35, hex(N.mag))
			pane(K, 0, 293, 25.6, 1.2, 0.35, hex(N.cyan))
		end
		for _, s in { -1, 1 } do
			local a, b = if gap then 13 else 0, 75.6
			local mid, len = s * (a + b) / 2, b - a
			neon(K, mid, 323, len, 1.2, 1.4, CY, "", -0.2)
			neon(K, mid, 357.4, len, 2.2, 1.5, MG, "", -0.2)
			K:layer("trim")
			for i = 0, 4 do -- fins on the cap
				local x = a + 4 + i * (if gap then 10.6 else 12.4)
				if x < 61 and gap then
					bar(K, s * x, 325, 1.6, 31, 1.2, if i % 2 == 0 then LT else S2, "")
				end
			end
		end
	end)
	-- front: lobby, a giant watch dial under the glass level
	K:at(CF(0, 0, -75), function()
		K:layer("trim") -- the glass front and the lobby behind it: Kit_Halcyon
		pane(K, 0, 20.4, 49, 6.6, 0.4, "#10162b")
		letters(K, "HALCYON", 0, 21.4, 4.6, 0.55, "#28c4f0")
		for _, s in { -1, 1 } do
			K:layer("trim")
			bar(K, s * 26.4, 0.6, 3.8, 26.4, 2.4, LT, "b")
			neon(K, s * 24.2, 0.8, 0.6, 26, 1, CY, "tb")
			K:layer("trim")
			bar(K, s * 21.4, 11.8, 16, 1.3, 7, S2, "")
			neon(K, s * 21.4, 11.9, 16.6, 1, 7.5, CY, "", 7)
			K:layer("neon"):color(hex("#ffe9c4")):box(s * 21.4, 11.6, -4, 11, 0.25, 1.4, { bottom = true, skip = "t" })
		end
		shopsAt(K, -47, 38, 2)
		shopsAt(K, 47, 38, 2)
		pane(K, 0, 204, 66, 89, 0.3, "#1a2440")
		local P = pen(K, 0, 222, 64, 64, 0.5, 0.09)
		P.to(0.5, 0.5)
		P.arc(0, 0, 0.5, 0.5, 24, CY)
		P.arc(0, 0, 0.47, 0.47, 24, "#0f1730")
		P.arc(0, 0, 0.42, 0.42, 24, GOLD)
		P.arc(0, 0, 0.405, 0.405, 24, "#141d3a")
		for i = 0, 11 do
			local a = rad(i * 30)
			local c, d = cos(a), sin(a)
			local r1, t = if i % 3 == 0 then 0.29 else 0.33, if i % 3 == 0 then 0.02 else 0.011
			P.poly({ { c * r1 + d * t, d * r1 - c * t }, { c * 0.385 + d * t, d * 0.385 - c * t }, { c * 0.385 - d * t, d * 0.385 + c * t }, { c * r1 - d * t, d * r1 + c * t } }, "#f4f6ff", true)
		end
		P.o += 0.09
		P.to(0.5, 0.36)
		kingfisherArt(P, 0.24)
		P.to(0.5, 0.5)
		local function hand(deg, len, t, col)
			local a = rad(deg)
			local c, d = cos(a), sin(a)
			P.poly({ { -c * 0.06 + d * t, -d * 0.06 - c * t }, { c * len + d * t * 0.4, d * len - c * t * 0.4 }, { c * len - d * t * 0.4, d * len + c * t * 0.4 }, { -c * 0.06 - d * t, -d * 0.06 + c * t } }, col)
		end
		hand(150, 0.2, 0.02, "#ffffff")
		hand(30, 0.3, 0.015, "#ffffff")
		P.arc(0, 0, 0.026, 0.026, 8, AM)
	end)
	-- sides: the tall sign
	for _, sx in { -1, 1 } do
		K:at(CF(sx * 75, 0, 0) * ANG(0, rad(-90 * sx), 0), function()
			K:layer("trim")
			bar(K, 0, 40, 32, 252, 1, "#10162b", "")
			K:layer("neon")
			for _, s in { -1, 1 } do
				bar(K, s * 15.6, 40, 1, 252, 1.4, N.cyan, "tb", 0.8)
			end
			lettersDown(K, "HALCYON", 0, 257, 24.5, 28.8, 1.25, "#28c4f0")
			letters(K, "HALCYON", 0, 331, 18, 0.8, "#28c4f0")
			local P = pen(K, 0, 259, 30, 30, 1.15, 0.1)
			P.to(0.55, 0.5)
			kingfisherArt(P, 0.9)
			neon(K, 0, 52, 22, 1.6, 1.3, MG, "lr", 1)
			neon(K, 0, 48, 22, 1.6, 1.3, AM, "lr", 1)
			neon(K, 0, 44, 22, 1.6, 1.3, MG, "lr", 1)
			shops(K, 146, { n = 5, text = 2, pillar = SL })
		end)
	end
	-- back: the lift door stays free; two screens
	K:at(CF(0, 0, 75) * ANG(0, pi, 0), function()
		shopsAt(K, -44, 56, 2)
		shopsAt(K, 44, 56, 2)
		K:layer("trim")
		for _, s in { -1, 1 } do
			bar(K, s * 10.4, 0.6, 4, 20, 1.3, LT, "b")
		end
		bar(K, 0, 13.6, 25, 7, 1.3, S2, "")
		K:sign("SERVICE", 0, 17.2, -1.6, 14, 3, "f", { ink = "#dfeaf6", glow = true })
		neon(K, 0, 12.8, 16.6, 0.7, 1.6, AM, "", -0.2)
		letters(K, "HALCYON", 0, 331, 18, 0.8, "#28c4f0")
		screen(K, -31, 60, 38, 52, 0.9, "planet", MG, 1)
		screen(K, 31, 128, 38, 52, 0.9, "eye", CY, 1)
	end)
	-- crown: four light masts on the roof corners
	for _, p in { { -71, -71 }, { 71, -71 }, { 71, 71 }, { -71, 71 } } do
		K:layer("trim"):color(hex(SL)):box(p[1], 359.6, p[2], 5, 12, 5, { taper = 0.6 })
		K:layer("neon"):color(hex(MG)):box(p[1], 371.6, p[2], 1.4, 16, 1.4, { taper = 0.4 })
		K:color(hex(CY)):box(p[1], 365, p[2], 4.8, 1, 4.8, { bottom = true })
	end
	return K
end

-- [/HR_Halcyon]

--@@NEXT

-- Installing ---------------------------------------------------------------------------------------------------------

-- One entry per building: at = model under workspace.Map that gets the `Art`; frame = the part whose centre (at y = 0) is the
-- overlay's origin (or a CFrame); kit = model in ServerStorage.Kit; tint = paint colour; hide = names of old roofs/signs the
-- overlay replaces (they stay, but invisible); look = { [part name] = { colour, transparency } } for plain walls, set to SmoothPlastic.
-- An invisible collision box { x, y bottom, z, w, h, d } in the model's own space: what stands on the ground in front of a shell.
local function block(art, q)
	local b = Instance.new("Part")
	b.Name, b.Anchored, b.CanTouch, b.Transparency, b.CastShadow = "Solid", true, false, 1, false
	b.Size, b.CFrame = V(q[4], q[5], q[6]), art.WorldPivot * CF(q[1], q[2] + q[5] / 2, q[3])
	b.Parent = art
end
local function walls(c, roof) -- a shell whose walls all get one colour
	local t = {}
	for _, n in { "WallFrontL", "WallFrontR", "WallLeft", "WallRight", "WallBack", "WallBackL", "WallBackR", "Lintel", "BackLintel" } do
		t[n] = { c }
	end
	if roof then
		t.Roof = { roof }
	end
	return t
end
local function mirror(list) -- the same solids on the other side of x = 0
	for i = 1, #list do
		local q = table.clone(list[i])
		q[1] = -q[1]
		table.insert(list, q)
	end
	return list
end
local PLACES = {
	{ kit = "HR_Bank", at = "Landmarks.Blocks.FirstVeranoBank", frame = "Floor", hide = { "Sign" },
		look = { WallFrontL = { "#efdcb4" }, WallFrontR = { "#efdcb4" }, WallLeft = { "#efdcb4" }, WallRight = { "#efdcb4" }, WallBack = { "#efdcb4" }, Lintel = { "#efdcb4" }, Roof = { "#dec89c" }, Floor = { "#cfc4ae" } },
		also = { at = "HeistSites.FirstVeranoBankDecor", look = { Portico = { "#d9c8a4" }, PorticoStep = { "#c9b78f" } } } },
	{ kit = "HR_Dealer", at = "Landmarks.Blocks.CarDealership", frame = "Floor", hide = { { "Sign", 50 } },
		look = { WallFrontL = { "#a9d3e6", 0.6 }, WallFrontR = { "#a9d3e6", 0.6 }, WallLeft = { "#eef2f6" }, WallRight = { "#eef2f6" }, WallBack = { "#eef2f6" }, Lintel = { "#17335f" }, Roof = { "#dfe5ec" }, Floor = { "#c4cad4" } },
		solid = { { 62, 0, -45, 12, 24, 5 }, { 23.5, 0, -43, 4, 24, 6 }, { -23.5, 0, -43, 4, 24, 6 } } },
	{ kit = "HR_Police", at = "Landmarks.Blocks.VeranoPD", frame = "Floor", hide = { "Sign" },
		look = { WallFrontL = { "#cdd3dc" }, WallFrontR = { "#cdd3dc" }, WallLeft = { "#cdd3dc" }, WallRight = { "#cdd3dc" }, WallBack = { "#cdd3dc" }, Lintel = { "#cdd3dc" }, Roof = { "#8f98a6" }, Floor = { "#b9c0cb" } },
		solid = { { -46, 0, -30, 23, 30, 27 }, { 34, 0, -47, 1.4, 30, 1.4 } } },
	{ kit = "HR_Corso", at = "HeistSites.CorsoMarinaDecor", frame = CF(1580, 0, -420) * ANG(0, pi, 0), hide = { "Sign", "RoofPlane" } },
	{ kit = "HR_Heron", at = "HeistSites.NightHeronDecor", frame = CF(-1600, 0, -979) * ANG(0, pi, 0), hide = { "Sign" },
		look = { FrontWall = { "#8f4030" }, BackWall = { "#8f4030" }, SideWall = { "#8f4030" }, Roof = { "#7a8190" } }, solid = { { 62, 0, -46, 2.4, 20, 2.4 } } },
	{ kit = "HR_Casino", at = "HeistSites.GoldenTernDecor", frame = CF(1585, 0, 288), hide = { { "Sign", 100 }, { "Sign", 90 }, { "Sign", 40 } } },
	{ kit = "HR_Hangar", at = "HeistSites.PelicanCargoDecor", frame = CF(-1480, 0, 505), hide = { { "Sign", 60 } },
		solid = { { -84.5, 0, 42, 2, 38, 2 }, { -84.5, 0, 59, 2, 38, 2 }, { -84.5, 0, 76, 2, 38, 2 }, { -84.5, 0, 93, 2, 38, 2 }, { -84.5, 0, 110, 2, 38, 2 }, { -84.5, 0, 127, 2, 38, 2 }, { -84.5, 0, 144, 2, 38, 2 }, { 84.5, 0, 42, 2, 38, 2 }, { 84.5, 0, 59, 2, 38, 2 }, { 84.5, 0, 76, 2, 38, 2 }, { 84.5, 0, 93, 2, 38, 2 }, { 84.5, 0, 110, 2, 38, 2 }, { 84.5, 0, 127, 2, 38, 2 }, { 84.5, 0, 144, 2, 38, 2 }, { 34.6, 0, -150, 2.6, 21, 2.6 }, { 65.4, 0, -150, 2.6, 21, 2.6 } } },
	{ kit = "HR_Airfield", at = "HeistSites.PelicanFieldDecor", frame = CF(-1480, 0, 505),
		solid = { { 107.5, 0, 440, 7, 17, 46 }, { 119.2, 0, 414, 1.6, 16, 1.6 }, { 119.2, 0, 466, 1.6, 16, 1.6 }, { 80, 0, 300, 30, 12, 30 },
			{ 32, 0, 357.5, 5, 13, 12.4 }, { 32, 0, 402.5, 5, 13, 12.4 }, { 32, 0, 462.5, 5, 13, 12.4 }, { 32, 0, 507.5, 5, 13, 12.4 } } },
	{ kit = "HR_Freight", at = "HeistSites.RailwayDecor", frame = CF(-1510, 0, -1372), hide = { { "Sign", 120 } },
		look = { ShedWall = { "#9c4a38" }, ShedPilaster = { "#ecdcbc" }, ShedRoof = { "#5d6878" } },
		solid = mirror({ { 100, -0.6, 20, 142, 3.8, 8.6 }, { 172, -0.6, 20, 1.6, 2.6, 6 }, { 173.6, -0.6, 20, 1.6, 1.4, 6 }, { 28, -0.6, 20, 1.6, 2.6, 6 }, { 26.4, -0.6, 20, 1.6, 1.4, 6 },
			{ 182.4, 0, 17, 5.4, 31, 7.2 }, { 182.4, 0, -17, 5.4, 31, 7.2 } }),
		after = function(_, art)
			for _, q in { { 198, 0, 13, 1.6, 27, 1.6 }, { 198, 0, -13, 1.6, 27, 1.6 }, { 66, -0.4, -23, 3.4, 24, 3.4 }, { 51.6, 3.2, 19.4, 9, 6, 4.4 }, { -76, 3.2, 19.4, 4.2, 3.6, 4.2 }, { -134, 3.2, 19.2, 8.6, 4, 4.6 }, { 120, 3.2, 19.4, 4.2, 3.6, 4.2 } } do
				block(art, q)
			end
		end },
	{ kit = "HR_Freight", at = "HeistSites.RailwayDecor", name = "ArtEast", frame = CF(2850, 0, -1372) * ANG(0, pi, 0), -- the shed at the other end of the line, open to -X
		solid = mirror({ { 100, -0.6, 20, 142, 3.8, 8.6 }, { 172, -0.6, 20, 1.6, 2.6, 6 }, { 173.6, -0.6, 20, 1.6, 1.4, 6 }, { 28, -0.6, 20, 1.6, 2.6, 6 }, { 26.4, -0.6, 20, 1.6, 1.4, 6 },
			{ 182.4, 0, 17, 5.4, 31, 7.2 }, { 182.4, 0, -17, 5.4, 31, 7.2 } }),
		after = function(_, art)
			for _, q in { { 198, 0, 13, 1.6, 27, 1.6 }, { 198, 0, -13, 1.6, 27, 1.6 }, { 66, -0.4, -23, 3.4, 24, 3.4 }, { 51.6, 3.2, 19.4, 9, 6, 4.4 }, { -76, 3.2, 19.4, 4.2, 3.6, 4.2 }, { -134, 3.2, 19.2, 8.6, 4, 4.6 }, { 120, 3.2, 19.4, 4.2, 3.6, 4.2 } } do
				block(art, q)
			end
		end },
	-- the prison has its own kit and tool: Kit_Prison, BuildPrison
	{ kit = "HR_Jewelers", at = "Landmarks.Blocks.MarisolJewelers", frame = "Floor", hide = { "Sign" }, look = walls("#f4ead6"), solid = { { -41, 0.6, 38, 5, 5, 5 } } },
	{ kit = "HR_Mart", at = "Landmarks.Blocks.SunnyMart", frame = "Floor", hide = { "Sign" }, look = walls("#f7efe0", "#e6e2da"), tint = "#ff8c26",
		solid = { { -30, 0.6, -27, 6, 6.6, 2.6 }, { 29, 0.6, -26.8, 5, 4.4, 2 } } },
	{ kit = "HR_Mart", at = "Landmarks.Blocks.HarborsideMart", frame = "Floor", hide = { "Sign" }, look = walls("#eaf1f5", "#e6e2da"), tint = "#2a8fd0",
		solid = { { -30, 0.6, -27, 6, 6.6, 2.6 }, { 29, 0.6, -26.8, 5, 4.4, 2 } },
		after = function(_, art)
			for _, d in art:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == "SUNNY MART" then
					d.Text = "PIER STOP"
				end
			end
		end },
	{ kit = "HR_Gas", at = "Landmarks.Blocks.BaylineGas", frame = "Floor", hide = { "Sign" }, look = walls("#f1f6f3", "#e6e2da"),
		solid = { { -5, 0.2, -49, 52.6, 0.9, 5 }, { -27, 1.1, -49, 2.6, 16, 2.6 }, { 17, 1.1, -49, 2.6, 16, 2.6 },
			{ -19.4, 1.1, -49, 4.6, 8.8, 3 }, { -9.8, 1.1, -49, 4.6, 8.8, 3 }, { -0.2, 1.1, -49, 4.6, 8.8, 3 }, { 9.4, 1.1, -49, 4.6, 8.8, 3 }, { 32, 0, -52, 1.6, 11, 1.6 }, { -30, 0.6, -27, 6, 6.6, 2.6 }, { 29.4, 0.6, -26.6, 7, 3.4, 2 } } },
	{ kit = "HR_Guns", at = "Landmarks.Blocks.GunShop", frame = "Floor", hide = { "Sign" }, look = walls("#d8cdb2", "#8c8f86") },
	{ kit = "HR_Safehouse", at = "Landmarks.Blocks.EastsideSafehouse", frame = "Floor", hide = { "Sign" }, look = walls("#f7ecd6", "#d8c6a4"), tint = "#eba27c" },
	{ kit = "HR_Safehouse", at = "Landmarks.Blocks.HarborSafehouse", frame = "Floor", hide = { "Sign" }, look = walls("#fbf2da", "#d8c6a4"), tint = "#86c2bb" },
	{ kit = "HR_Bus", at = "Landmarks.Blocks.BusTerminal", frame = "Shelter", look = { Shelter = { "#b07b4a" }, Post = { "#f3f5f7" }, Bench = { "#1f86c9" } },
		solid = { { 28, 0.5, 8, 10, 9.4, 6.4 }, { -28, 0.5, 8, 10, 9.4, 6.4 }, { 14, 0.5, -11, 4.4, 8.6, 1 }, { -14, 0.5, -11, 4.4, 8.6, 1 }, { -71, 0, -12, 6.6, 27, 3 } } },
	{ kit = "HR_Halcyon", at = "HeistSites.HalcyonDecor", frame = CF(198, 0, 198),
		after = function(_, art)
			art.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end },
--@@PLACE
}
local function find(path)
	local at = workspace.Map
	for name in path:gmatch("[^%.]+") do
		at = assert(at:FindFirstChild(name), `Kit_Heroes: no Map.{path}`)
	end
	return at
end
local function restyle(root, look, hide)
	for _, p in root:GetChildren() do
		if p:IsA("BasePart") then
			local l = look and look[p.Name]
			if l then
				p.Material = Enum.Material.SmoothPlastic
				p.Color = hex(l[1])
				if l[2] then
					p.Transparency = l[2]
				end
			end
			local gone = false
			for _, h in hide or {} do -- "Name" or { "Name", width }
				gone = gone or h == p.Name or (type(h) == "table" and h[1] == p.Name and math.abs(p.Size.X - h[2]) < 0.5)
			end
			if gone then
				p.Transparency = 1
				local gui = p:FindFirstChildOfClass("SurfaceGui")
				if gui then
					gui.Enabled = false
				end
			end
		end
	end
end
-- True if a model is only decoration: nothing in it that a script could look for.
local TAGS = { NightWindow = true, NightNeon = true }
local function decoration(m)
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("ValueBase") then
			return false
		end
		for _, t in game:GetService("CollectionService"):GetTags(d) do
			if not TAGS[t] then
				return false
			end
		end
	end
	return true
end
local function install(only)
	local report = {}
	for _, p in PLACES do
		local kit = game:GetService("ServerStorage").Kit:FindFirstChild(p.kit)
		if (only and not table.find(only, p.kit)) or not kit then
			continue
		end
		local home = find(p.at)
		local label = p.name or "Art" -- a site with two buildings holds a second one under another name
		local old = home:FindFirstChild(label)
		if old and not decoration(old) then
			table.insert(report, `{p.at}: its {label} is not plain decoration, left alone`)
			continue
		end
		if old then
			old:Destroy()
		end
		local base = p.frame
		if type(base) == "string" then
			local f = home:FindFirstChild(base)
			local _, yaw = f.CFrame:ToOrientation()
			base = CF(f.Position.X, 0, f.Position.Z) * ANG(0, yaw, 0)
		end
		local art = kit:Clone()
		art.Name = label
		for _, d in art:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
			end
		end
		if p.tint and art:FindFirstChild("paint") then
			art.paint.Color = hex(p.tint)
		end
		for _, q in p.solid or {} do
			block(art, q)
		end
		art:PivotTo(base * (p.offset or CF()))
		art.Parent = home
		restyle(home, p.look, p.hide)
		if p.also then
			restyle(find(p.also.at), p.also.look, p.also.hide)
		end
		if p.after then
			p.after(home, art, base)
		end
		table.insert(report, `{p.at}: {p.kit}, {kit:GetAttribute("Tris")} tris`)
		task.wait()
	end
	return table.concat(report, "\n")
end

local Kit = {}
Kit.List = {
	"Hospital", "HR_Bank", "HR_Dealer", "HR_Police", "HR_Corso", "HR_Heron", "HR_Casino", "HR_Hangar", "HR_Airfield",
	"HR_Prison", "HR_Freight", "HR_Jewelers", "HR_Halcyon", "HR_Mart", "HR_Gas", "HR_Guns", "HR_Safehouse", "HR_Bus",
}
Kit.Places = PLACES
function Kit.install(_, only)
	return install(only)
end
function Kit.build(name, MK)
	return assert(T[name], `Kit_Heroes has no {name}`)(MK)
end
local HOME, SKY = "__Preview_Kit_Heroes", V(8000, 3000, 1500)
-- Throwaway preview copies; places = { [name] = {x, z, yaw, tint index} } around the preview spot (or a CFrame). Returns a report.
function Kit.show(MK, places, night)
	local folder = workspace:FindFirstChild(HOME) or Instance.new("Folder")
	folder.Name = HOME
	folder.Parent = workspace
	local report = {}
	for name, p in places do
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		local K = Kit.build(name, MK)
		local at = if typeof(p) == "CFrame" then p else CF(SKY + V(p[1], 0, p[2])) * ANG(0, rad(p[3] or 0), 0)
		local m = K:preview(at)
		m.Parent = folder
		local line = { `{name}: {m:GetAttribute("Tris")} tris, {#K.signs} signs` }
		for l, d in K.layers do
			local part = m:FindFirstChild(l)
			if part then
				local c = at:ToObjectSpace(part.CFrame).Position
				table.insert(line, `{l} {#d.faces} [x {floor(c.X - part.Size.X / 2)}..{floor(c.X + part.Size.X / 2)} y {floor(c.Y - part.Size.Y / 2)}..{floor(c.Y + part.Size.Y / 2)} z {floor(c.Z - part.Size.Z / 2)}..{floor(c.Z + part.Size.Z / 2)}]`)
			end
		end
		local tint = if typeof(p) == "CFrame" then 1 else p[4] or 1
		if K.tints and m:FindFirstChild("paint") then
			m.paint.Color = Color3.fromHex(K.tints[tint])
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
