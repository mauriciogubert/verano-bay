-- Second half of Kit_Works: small leisure sites, landmarks and beach models. Called by the parent with its helpers.
return function(H)
local def, V, CF, C, WARM, sh, beam, pipe, exX, exZ = H.def, H.V, H.CF, H.C, H.WARM, H.sh, H.beam, H.pipe, H.exX, H.exZ
local pan, wbox, win, roller, door, boxq, inq, slab, flat, disc = H.pan, H.wbox, H.win, H.roller, H.door, H.boxq, H.inq, H.slab, H.flat, H.disc
local rim, tube, parasol, tree, pine, palm, fence, yardFence, rail = H.rim, H.tube, H.parasol, H.tree, H.pine, H.palm, H.fence, H.yardFence, H.rail
local ac, tyre, chair, sq, wing, football, plankDeck = H.ac, H.tyre, H.chair, H.sq, H.wing, H.football, H.plankDeck
local rad, sin, cos, pi, abs = math.rad, math.sin, math.cos, math.pi, math.abs

-- Outline of a rectangle on the ground, line width t.
local function frame(K, x, y, z, w, d, t, col)
	flat(K, x, y, z - d / 2, w + t, t, col)
	flat(K, x, y, z + d / 2, w + t, t, col)
	flat(K, x - w / 2, y, z, t, d, col)
	flat(K, x + w / 2, y, z, t, d, col)
end
-- Arc line on the ground from angle a0 to a1 (degrees).
local function arc(K, x, y, z, r, t, a0, a1, n, col)
	for i = 0, n - 1 do
		local a, b = rad(a0 + (a1 - a0) * i / n), rad(a0 + (a1 - a0) * (i + 1) / n)
		K:quad(V(x + cos(b) * r, y, z + sin(b) * r), V(x + cos(a) * r, y, z + sin(a) * r), V(x + cos(a) * (r - t), y, z + sin(a) * (r - t)), V(x + cos(b) * (r - t), y, z + sin(b) * (r - t)), col)
	end
end
-- Tall ball-stop fence run: posts, rails and thin vertical bars.
local function cage(K, a, b, h, col, step)
	fence(K, a, b, h, step or 12, col, 3, 0.6)
end
-- Steel light mast with a lamp head facing yaw; lamps in the night layer.
local function mast(K, x, z, h, yaw, n)
	K:layer("trim"):color(C.concM):cyl(x, -1, z, 1.3, 2.4, 6)
	K:color(C.metal):cyl(x, 1.4, z, 0.6, h - 1.4, 6, { r2 = 0.4, noTop = true })
	K:at(CF(x, h, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(-20), 0, 0), function()
		K:color(C.dark):box(0, -0.9, 0, n * 2.6 + 0.6, 2.4, 0.9, { bottom = true })
		K:layer("night")
		for i = 1, n do
			pan(K, "f", (i - (n + 1) / 2) * 2.6, -0.5, 2, 1.6, -0.45, 0.2, "#fff8e6")
		end
		K:layer("trim")
	end)
end
-- Open bleachers: rows rising towards +Z, centred, len along X.
local function bleacher(K, x, z, yaw, len, rows, col)
	K:at(CF(x, 0.4, z) * CFrame.Angles(0, rad(yaw), 0), function()
		for i = 0, rows - 1 do
			K:color(C.concM):box(0, 0, i * 2.8, len, 1.4 + i * 1.5, 2.8)
			K:color(if i % 2 == 0 then col else sh(col, 0.12)):box(0, 1.4 + i * 1.5, i * 2.8 + 0.3, len - 1, 0.5, 1.7)
		end
	end)
end
local function bench(K, x, y, z, yaw, col)
	K:at(CF(x, y, z) * CFrame.Angles(0, rad(yaw), 0), function()
		K:color(C.dark):box(-2.4, 0, 0, 0.5, 1.6, 1.5)
		K:box(2.4, 0, 0, 0.5, 1.6, 1.5)
		K:color(col or C.wood):box(0, 1.6, 0, 6.6, 0.35, 1.8, { bottom = true })
		K:box(0, 2.4, 0.9, 6.6, 1.2, 0.3, { bottom = true })
	end)
end
local function hoop(K, x, z, s) -- s = direction the board faces along Z
	K:color(C.dark):box(x, -1, z - s * 4, 1, 12, 1)
	beam(K, V(x, 10.6, z - s * 4), V(x, 12.6, z), 0.8, 0.8)
	K:color(C.white):box(x, 10.4, z, 7, 4.6, 0.5, { bottom = true })
	local side, wall = if s < 0 then "f" else "k", z + s * 0.25
	pan(K, side, x, 11, 2.6, 2, wall, 0.12, C.red)
	pan(K, side, x, 11.35, 1.9, 1.3, wall, 0.24, C.white)
	for i = 1, 6 do
		local a, b = i / 6 * 2 * pi, (i + 1) / 6 * 2 * pi
		local cz = z + s * 1.7
		K:color(C.orange)
		beam(K, V(x + cos(a) * 1.1, 10.8, cz + sin(a) * 1.1), V(x + cos(b) * 1.1, 10.8, cz + sin(b) * 1.1), 0.25, 0.25, "fk")
		K:color(C.white)
		beam(K, V(x + cos(a) * 1.05, 10.7, cz + sin(a) * 1.05), V(x + cos(b) * 0.6, 9.2, cz + sin(b) * 0.6), 0.14, 0.14, "fk")
	end
end

def("LS_Court", 60, 100, 20, function(K)
	slab(K, 60, 100, C.concM)
	local bl, og = "#2f7fa8", "#d9743c"
	flat(K, 0, 0.6, 0, 56, 96, og)
	flat(K, 0, 0.75, 0, 42, 82, bl)
	frame(K, 0, 0.9, 0, 42, 82, 0.7, C.white)
	flat(K, 0, 0.9, 0, 42, 0.7, C.white)
	arc(K, 0, 0.92, 0, 6, 0.7, 0, 360, 12, C.white)
	for _, s in { -1, 1 } do
		flat(K, 0, 0.85, s * 33, 13, 16, og)
		frame(K, 0, 0.95, s * 33, 13, 16, 0.6, C.white)
		arc(K, 0, 0.92, s * 37, 18.5, 0.7, if s > 0 then 190 else 10, if s > 0 then 350 else 170, 10, C.white)
		hoop(K, 0, s * 37, -s)
	end
	cage(K, V(-29, 0.4, 49), V(29, 0.4, 49), 13, C.metal, 10)
	cage(K, V(-29, 0.4, -49), V(-7, 0.4, -49), 13, C.metal, 11)
	cage(K, V(7, 0.4, -49), V(29, 0.4, -49), 13, C.metal, 11)
	cage(K, V(-29, 0.4, -49), V(-29, 0.4, 49), 13, C.metal, 14)
	cage(K, V(29, 0.4, -49), V(29, 0.4, 49), 13, C.metal, 14)
	for _, s in { -1, 1 } do
		bench(K, s * 25.6, 0.6, -12, -s * 90, C.teal)
		bench(K, s * 25.6, 0.6, 12, -s * 90, C.teal)
		mast(K, s * 27.4, 0, 20, s * 90, 3)
	end
	K:color(C.orange):blob(4, 1.6, -20, 0.75, 0.75, 0.75, 2, 0.02)
end)

def("LS_Pitch", 160, 240, 40, function(K)
	slab(K, 160, 240, "#6aa049")
	K:at(CFrame.Angles(0, pi / 2, 0), function()
		football(K, 190, 116, 0.6, 10)
	end)
	for _, s in { -1, 1 } do
		flat(K, s * 69, 0.6, 0, 18, 236, "#c9b48e")
		bleacher(K, s * 66.5, 0, s * 90, 90, 4, if s < 0 then C.red else C.blue)
		-- dugouts
		K:color(C.white):box(s * 63.4, 0.4, -66, 4, 5.4, 16, { taper = { 0.7, 1 }, shift = { s * 0.6, 0 } })
		pan(K, if s < 0 then "r" else "l", -66, 1, 14, 3.4, s * 61.4, 0.1, C.dark)
		for _, z in { -84, 84 } do
			mast(K, s * 72, z, 40, if s > 0 then (if z < 0 then 135 else 45) else (if z < 0 then -135 else -45), 5)
		end
		fence(K, V(s * 60, 0.4, -100), V(s * 60, 0.4, 100), 3.4, 20, C.white, 1, 0.6)
		cage(K, V(s * 79, 0.4, -119), V(s * 79, 0.4, 119), 9, C.metal, 24)
		cage(K, V(-26, 0.4, s * 112), V(26, 0.4, s * 112), 14, C.metal, 13)
	end
	cage(K, V(-79, 0.4, 119), V(79, 0.4, 119), 9, C.metal, 20)
	cage(K, V(-79, 0.4, -119), V(-60, 0.4, -119), 9, C.metal, 19)
	cage(K, V(-40, 0.4, -119), V(79, 0.4, -119), 9, C.metal, 20)
	-- clubhouse in the front left corner
	K:color(C.cream):box(58, 0.4, -106, 32, 11, 16, { top = C.concM })
	K:color(C.red):gable(58, 11, -106, 36, 6, 21, { thick = 1, soffit = "#a5372e", gable = C.cream, inset = 2 })
	door(K, "k", 50, 0.5, -98, C.red, C.white)
	win(K, "k", 63, 4.4, 10, 4.4, -98, { layer = "trim", col = C.glass, cols = 3 })
	win(K, "f", 58, 4.4, 14, 4.4, -114, { layer = "trim", col = C.glass, cols = 3 })
	K:color(C.dark):box(0, 0.4, 116, 1, 13, 1)
	K:box(0, 13, 115.6, 26, 9, 1.4, { bottom = true })
	K:sign("HOME 0\nAWAY 0", 0, 17.5, 114.6, 24, 7, "f", { ink = "#ffd34d", glow = true })
	tree(K, -70, 0.4, -108, 18, 6, 4)
	tree(K, -71, 0.4, 108, 20, 6.5, 8)
	tree(K, 70, 0.4, 108, 17, 6, 3)
end)

def("LS_Tennis", 70, 130, 14, function(K)
	slab(K, 70, 130, "#4f8f5a")
	for i, z in { -16, 34 } do
		local col = if i == 1 then "#c8674a" else "#2f7fa8"
		flat(K, 0, 0.6, z, 64, 40, if i == 1 then "#a9553c" else "#27688a")
		flat(K, 0, 0.75, z, 50, 26, col)
		frame(K, 0, 0.9, z, 50, 26, 0.6, C.white)
		frame(K, 0, 0.92, z, 50, 19, 0.5, C.white)
		flat(K, 0, 0.94, z, 27, 0.5, C.white)
		flat(K, -13.5, 0.94, z, 0.5, 19, C.white)
		flat(K, 13.5, 0.94, z, 0.5, 19, C.white)
		-- net
		K:color(C.dark):box(0, 0.6, z - 14.6, 0.6, 3.4, 0.6)
		K:box(0, 0.6, z + 14.6, 0.6, 3.4, 0.6)
		K:color("#4b5257"):box(0, 0.8, z, 0.2, 2.4, 28.8)
		K:color(C.white):box(0, 3.1, z, 0.4, 0.5, 28.8, { bottom = true })
		-- umpire chair
		local uz = z + 17.4
		K:color(C.white)
		for _, s in { -1, 1 } do
			beam(K, V(s * 1.4, 0.4, uz - 1), V(s * 0.9, 5.6, uz), 0.35, 0.35, "fk")
			beam(K, V(s * 1.4, 0.4, uz + 1.6), V(s * 0.9, 5.6, uz + 0.6), 0.35, 0.35, "fk")
		end
		K:color(C.teal):box(0, 5.4, uz, 2.4, 0.4, 2, { bottom = true })
		K:box(0, 5.8, uz + 0.9, 2.4, 2, 0.3)
		for _, s in { -1, 1 } do
			bench(K, s * 9, 0.6, z + 17.6, 0, C.white)
		end
	end
	local g = "#2f6b4f"
	cage(K, V(-34, 0.4, 58), V(34, 0.4, 58), 11, g, 11.4)
	cage(K, V(-34, 0.4, -40), V(-34, 0.4, 58), 11, g, 14)
	cage(K, V(34, 0.4, -40), V(34, 0.4, 58), 11, g, 14)
	cage(K, V(-34, 0.4, -40), V(-8, 0.4, -40), 11, g, 13)
	cage(K, V(8, 0.4, -40), V(34, 0.4, -40), 11, g, 13)
	for _, s in { -1, 1 } do
		mast(K, s * 33, 9, 22, s * 90, 3)
	end
	-- pavilion at the street
	flat(K, 0, 0.6, -53, 66, 22, "#d8c8a6")
	K:color(C.white):box(-14, 0.4, -54, 30, 9.6, 13, { top = C.concM })
	K:color(g):hip(-14, 10, -54, 36, 5.4, 19, { thick = 0.9 })
	door(K, "f", -20, 0.5, -60.5, g, C.cream)
	win(K, "f", -9, 4, 11, 4, -60.5, { layer = "trim", col = C.glass, cols = 3, frame = C.cream })
	win(K, "k", -14, 4, 16, 4, -47.5, { layer = "trim", col = C.glass, cols = 4, frame = C.cream })
	win(K, "r", -54, 4, 6, 4, 1, { layer = "trim", col = C.glass, cols = 2, frame = C.cream })
	K:sign("PALM COURT TENNIS", -14, 9.4, -61, 24, 1.7, "f", { ink = "#2f6b4f" })
	for i, x in { 12, 24 } do
		K:color(C.white):cyl(x, 0.4, -54, 1.6, 2.6, 7)
		K:cyl(x, 3, -54, 0.15, 5, 4, { noTop = true })
		parasol(K, x, 7, -54, 4, 1.6, if i == 1 then C.teal else C.orange, C.white)
		chair(K, x - 3, -54, -90, C.white)
		chair(K, x + 3, -54, 90, C.white)
	end
end)

def("LS_Playground", 60, 60, 18, function(K)
	slab(K, 60, 60, "#74b04e")
	disc(K, -9, 0.6, 6, 20, 14, "#e08a4a")
	disc(K, 14, 0.75, -10, 14, 12, "#3f9fb0")
	disc(K, -9, 0.75, 6, 14, 14, "#eba35f")
	disc(K, 16, 0.75, 17, 9, 10, C.sand)
	tube(K, 16, 0.4, 17, 10, 9, 0.9, 10, C.woodL)
	-- climbing tower: two decks, roofs, bridge, slide
	local cols = { C.red, C.blue }
	for i, x in { -18, -2 } do
		local top = if i == 1 then 13 else 10.6
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				K:color(C.yellow):box(x + sx * 3, 0.4, 8 + sz * 3, 0.7, top, 0.7)
			end
		end
		K:color(C.woodL):box(x, if i == 1 then 6 else 4.6, 8, 6.4, 0.6, 6.4, { bottom = true })
		K:color(cols[i]):hip(x, 0.4 + top, 8, 8.6, 3.6, 8.6, { ridge = 0, thick = 0.5 })
		local y = if i == 1 then 6.6 else 5.2
		K:color(cols[3 - i]):box(x, y, 11, 5.4, 2.4, 0.4)
	end
	K:color(C.woodL)
	beam(K, V(-15, 6.2, 8), V(-5, 4.9, 8), 3.4, 0.4)
	for _, s in { -1, 1 } do
		K:color(C.yellow)
		beam(K, V(-15, 9, 8 + s * 1.8), V(-5, 7.8, 8 + s * 1.8), 0.4, 0.4, "fk")
		K:color(C.orange)
		beam(K, V(-18 + s * 1.7, 7.2, 4.6), V(-18 + s * 1.7, 1.5, -6), 0.4, 1.4)
	end
	K:color("#f7b548")
	beam(K, V(-18, 6.6, 4.8), V(-18, 1.2, -5), 3, 0.4)
	beam(K, V(-18, 1.3, -4.9), V(-18, 1.1, -8), 3, 0.4)
	for i = 0, 3 do
		K:color(C.red):box(1.6 + i * 1.1, 0.4, 8, 1.1, 4 - i * 1.05, 4)
	end
	-- swings
	K:color(C.blue)
	for _, x in { 6, 24 } do
		beam(K, V(x, 0, -14.6), V(x, 10.6, -11), 0.7, 0.7, "fk")
		beam(K, V(x, 0, -7.4), V(x, 10.6, -11), 0.7, 0.7, "fk")
	end
	K:box(15, 10.4, -11, 20, 0.8, 0.8, { bottom = true })
	for i, x in { 10, 15, 20 } do
		local dz = (i - 2) * 1.6
		K:color(C.dark)
		beam(K, V(x - 1, 10.4, -11), V(x - 1, 2.8, -11 + dz), 0.16, 0.16, "fk")
		beam(K, V(x + 1, 10.4, -11), V(x + 1, 2.8, -11 + dz), 0.16, 0.16, "fk")
		K:color(({ C.red, C.yellow, C.green })[i]):box(x, 2.5, -11 + dz, 2.4, 0.35, 1.2, { bottom = true })
	end
	-- seesaw, spring riders, roundabout
	K:color(C.metal):box(-14, 0.4, -18, 1, 1.8, 1.4)
	K:color(C.green)
	beam(K, V(-20, 1.4, -18), V(-8, 3.2, -18), 1.2, 0.4)
	for i, p in { { 13, 15 }, { 19, 20 } } do
		K:color(C.metal):cyl(p[1], 0.5, p[2], 0.45, 1.4, 6)
		K:color(if i == 1 then C.pink else C.teal):box(p[1], 1.9, p[2], 3, 1.4, 1.2, { taper = { 0.7, 0.9 }, bottom = true })
		K:box(p[1] - 1.2, 3, p[2], 1, 1.4, 0.8, { bottom = true })
	end
	K:color(C.metal):cyl(-22, 0.4, 22, 0.4, 3.4, 6)
	K:color(C.red):cyl(-22, 0.9, 22, 3.6, 0.4, 8, { bottom = true, top = C.yellow })
	for i = 1, 4 do
		local a = i / 4 * 2 * pi
		K:color(C.blue)
		beam(K, V(-22, 3.6, 22), V(-22 + cos(a) * 3.2, 1.2, 22 + sin(a) * 3.2), 0.3, 0.3, "fk")
	end
	local function f(a, b)
		fence(K, a, b, 3.2, 10, C.woodL, 2, 0.7)
	end
	f(V(-29, 0.4, 29), V(29, 0.4, 29))
	f(V(-29, 0.4, -29), V(-29, 0.4, 29))
	f(V(29, 0.4, -29), V(29, 0.4, 29))
	f(V(-29, 0.4, -29), V(-5, 0.4, -29))
	f(V(5, 0.4, -29), V(29, 0.4, -29))
	flat(K, 0, 0.6, -24, 8, 11, C.sand)
	bench(K, 20, 0.4, -25, 180)
	bench(K, -25.6, 0.4, -6, 90)
	tree(K, 25, 0.4, 3, 17, 5, 5)
	tree(K, -24, 0.4, -24, 15, 4.6, 9)
end)

def("LS_Ferris", 110, 40, 130, function(K)
	slab(K, 110, 40, C.conc)
	K:color("#24395e"):box(0, 0.4, 0, 78, 2, 30, { top = C.woodL })
	local cy, R, n = 71, 52, 20
	local function p(i, r, z)
		local a = i / n * 2 * pi
		return V(cos(a) * r, cy + sin(a) * r, z)
	end
	-- A-frame legs, hub
	for _, s in { -1, 1 } do
		for _, x in { -30, 30 } do
			K:layer("trim"):color(C.white)
			beam(K, V(x, 0, s * 13), V(0, cy, s * 8.4), 3, 3)
			K:color(C.concM):box(x, 0.4, s * 13, 8, 3.4, 6)
		end
		K:color(C.white)
		beam(K, V(-15, 36, s * 10.8), V(15, 36, s * 10.8), 1.8, 1.8)
		K:at(CF(0, cy, s * 9.6) * CFrame.Angles(s * pi / 2, 0, 0), function()
			K:color(C.orange):cyl(0, 0, 0, 4.2, 1.2, 10, { top = C.yellow })
		end)
	end
	K:color(C.metal)
	pipe(K, V(0, cy, -10), V(0, cy, 10), 2.4, 8, true)
	-- twin rims, spokes, cross ties
	for _, s in { -1, 1 } do
		for i = 1, n do
			K:layer("trim"):color(C.white)
			beam(K, p(i, R, s * 5), p(i + 1, R, s * 5), 1.4, 1.8, "fk")
			beam(K, p(i, R - 9, s * 5), p(i + 1, R - 9, s * 5), 0.8, 0.8, "fk")
			if i % 2 == 0 then
				K:color("#e6e0d2")
				beam(K, p(i, 3, s * 5), p(i, R, s * 5), 0.9, 0.9, "fk")
			else
				beam(K, p(i, R - 9, s * 5), p(i, R, s * 5), 0.7, 0.7, "fk")
			end
			K:layer("neon"):color(if i % 4 < 2 then "#ff4fae" else "#35d8ff")
			beam(K, p(i, R + 0.4, s * 6.3), p(i + 1, R + 0.4, s * 6.3), 0.5, 0.9, "fk")
			if i % 2 == 0 then
				K:color("#ffe08a")
				beam(K, p(i, 8, s * 5.7), p(i, R - 10, s * 5.7), 0.35, 0.35, "fk")
			end
		end
	end
	-- cabins
	local cols = { C.red, C.yellow, C.teal, C.orange, C.blue }
	for i = 1, n / 2 do
		local q = p(i * 2, R, 0)
		K:layer("trim"):color(C.metal)
		beam(K, V(q.X, q.Y, -5), V(q.X, q.Y, 5), 0.9, 0.9)
		local c = cols[i % 5 + 1]
		K:color(c):box(q.X, q.Y - 7.6, 0, 6.4, 3, 6.4, { bottom = true })
		K:box(q.X, q.Y - 2.4, 0, 6.8, 1.6, 6.8, { bottom = true, taper = 0.7 })
		K:color(C.glass):box(q.X, q.Y - 4.6, 0, 5.4, 2.2, 5.4, { skip = "t" })
		for _, a in { -1, 1 } do
			K:color(c):box(q.X + a * 2.9, q.Y - 4.6, -2.9, 0.6, 2.2, 0.6, { skip = "t" })
			K:box(q.X + a * 2.9, q.Y - 4.6, 2.9, 0.6, 2.2, 0.6, { skip = "t" })
		end
	end
	-- platform, steps, booth, sign
	K:color(C.woodL):box(0, 2.4, 0, 22, 1, 16)
	rail(K, { V(-38, 2.4, -14.4), V(-8, 2.4, -14.4) }, 3.4, C.yellow, 10)
	rail(K, { V(8, 2.4, -14.4), V(38, 2.4, -14.4) }, 3.4, C.yellow, 10)
	rail(K, { V(-38, 2.4, 14.4), V(38, 2.4, 14.4) }, 3.4, C.yellow, 15)
	K:color(C.concM):box(0, 0.4, -16, 14, 1.2, 3)
	K:color(C.red):box(46, 0.4, -8, 10, 9, 8)
	K:color(C.white):box(46, 9.4, -8, 12.4, 1.4, 10.4, { bottom = true })
	K:color(C.red):hip(46, 10.8, -8, 11, 4, 9, { thick = 0.3 })
	pan(K, "f", 46, 4, 6, 3.6, -12, 0.3, C.glass)
	K:sign("TICKETS", 46, 10.1, -13.4, 9, 1.3, "f", { ink = "#d5453a" })
	K:color("#24395e"):box(0, 13, -16.4, 44, 7, 1.4, { bottom = true })
	for _, x in { -20, 20 } do
		K:box(x, 0.4, -16.4, 1.6, 13, 1.6)
	end
	K:sign("SKYLINE WHEEL", 0, 16.5, -17.4, 42, 6, "f", { ink = "#ffe08a", glow = true })
end)

def("LS_Carousel", 50, 50, 26, function(K)
	K:layer("trim"):color("#d8c8a6"):cyl(0, -4, 0, 25, 4.4, 12)
	K:color(C.red):cyl(0, 0.4, 0, 19.6, 1.6, 12, { top = C.woodL })
	K:color(C.gold):cyl(0, 1.2, 0, 19.9, 0.4, 12, { bottom = true })
	K:color(C.cream):cyl(0, 2, 0, 4.4, 13.6, 8, { noTop = true })
	for i = 1, 8, 2 do
		local a = i / 8 * 2 * pi
		K:color(C.teal):box(cos(a) * 4.1, 4, sin(a) * 4.1, 0.5, 8, 2.4, { yaw = -math.deg(a) })
	end
	parasol(K, 0, 17, 0, 20.4, 6.4, C.red, C.white, 12)
	tube(K, 0, 14.4, 0, 20.6, 19.4, 2.6, 12, C.cream)
	for i = 1, 12 do
		local a, b = (i - 0.5) / 12 * 2 * pi, i / 12 * 2 * pi
		K:color(C.gold):cyl(cos(a) * 18.6, 2, sin(a) * 18.6, 0.4, 12.6, 6, { noTop = true })
		K:color(if i % 2 == 0 then C.teal else C.gold)
		K:box(cos(b) * 20.1, 14.8, sin(b) * 20.1, 0.5, 1.8, 6, { yaw = -math.deg(b) })
	end
	K:color(C.gold):cyl(0, 23.2, 0, 1, 1.2, 6, { r2 = 0.5 })
	K:blob(0, 25, 0, 0.9, 0.9, 0.9, 3, 0)
	-- horses
	local cols = { "#f7f3ea", "#b98250", "#4a4540", "#f7f3ea", "#d2a06c" }
	local sad = { C.red, C.blue, C.yellow, C.teal, C.pink }
	for i = 1, 10 do
		local a = i / 10 * 2 * pi
		local r = if i % 2 == 0 then 14.6 else 9.4
		local y = 4.4 + (i % 3) * 0.8
		K:at(CF(cos(a) * r, y, sin(a) * r) * CFrame.Angles(0, -a, 0), function()
			local c = cols[i % 5 + 1]
			K:color(C.gold):cyl(0, -y + 2, 0, 0.18, 12.8, 4, { noTop = true })
			K:color(c):box(0, 0.4, 0, 1.4, 1.7, 3.8, { bottom = true })
			beam(K, V(0, 1.6, -1.5), V(0, 3.7, -2.8), 1, 1.1)
			beam(K, V(0, 3.7, -2.4), V(0, 3, -4.1), 0.9, 0.9)
			for _, s in { -1, 1 } do
				beam(K, V(s * 0.4, 0.7, -1.4), V(s * 0.4, -1.2, -2.5), 0.45, 0.45)
				beam(K, V(s * 0.4, 0.7, 1.5), V(s * 0.4, -1.3, 2.5), 0.45, 0.45)
			end
			K:color(sh(c, -0.35))
			beam(K, V(0, 1.7, 1.8), V(0, 0.2, 3), 0.5, 0.5)
			K:color(sad[i % 5 + 1]):box(0, 1.9, 0.1, 1.6, 0.5, 1.7)
		end)
	end
	K:layer("night")
	for i = 1, 24 do
		local a = (i - 0.5) / 24 * 2 * pi
		local rr = if i % 2 == 0 then 20.4 else 20.4
		K:color("#ffe08a"):box(cos(a) * rr, 13.8, sin(a) * rr, 0.8, 0.8, 0.8, { bottom = true })
	end
	K:color("#fff0c4"):cyl(0, 13, 0, 5, 0.8, 8, { bottom = true })
end)

def("LS_Pool", 120, 90, 20, function(K)
	-- deck built round the basins
	local dk = "#dccba8"
	K:layer("trim"):color(dk)
	local px, pz, pw, pd = -16, 10, 74, 34
	K:box(px, -4, -26, pw, 4.4, 38)
	K:box(px, -4, 36, pw, 4.4, 18)
	K:box(-56.5, -4, 0, 7, 4.4, 90)
	K:box(40.5, -4, 0, 39, 4.4, 90)
	local wx0, wx1, wz0, wz1 = px - pw / 2, px + pw / 2, pz - pd / 2, pz + pd / 2
	local wt = "#7cc3dc"
	K:quad(V(wx0, -2, wz0), V(wx1, -2, wz0), V(wx1, 0.4, wz0), V(wx0, 0.4, wz0), wt)
	K:quad(V(wx1, -2, wz1), V(wx0, -2, wz1), V(wx0, 0.4, wz1), V(wx1, 0.4, wz1), wt)
	K:quad(V(wx0, -2, wz1), V(wx0, -2, wz0), V(wx0, 0.4, wz0), V(wx0, 0.4, wz1), wt)
	K:quad(V(wx1, -2, wz0), V(wx1, -2, wz1), V(wx1, 0.4, wz1), V(wx1, 0.4, wz0), wt)
	flat(K, px, -0.5, pz, pw, pd, C.water)
	flat(K, px, -0.35, pz, pw - 4, pd - 4, "#46a3cf")
	frame(K, px, 0.6, pz, pw + 2.4, pd + 2.4, 2.4, C.white)
	for i = 1, 4 do
		local z = wz0 + pd * i / 5
		for k = 0, 8 do
			K:color(if k % 2 == 0 then C.red else C.white):box(px - 32 + k * 8, -0.5, z, 7.4, 0.5, 0.6)
		end
	end
	for i = 0, 4 do
		K:color(C.blue):box(wx0 - 1.8, 0.4, wz0 + pd * (i + 0.5) / 5, 2.4, 1.8, 3, { top = C.white })
	end
	for _, x in { -40, 8 } do
		for _, s in { -0.9, 0.9 } do
			K:color(C.steel)
			beam(K, V(x + s, 0.4, wz0 - 1.6), V(x + s, 3, wz0 - 0.6), 0.3, 0.3)
			beam(K, V(x + s, 3, wz0 - 0.6), V(x + s, -0.6, wz0 + 0.6), 0.3, 0.3)
		end
	end
	-- round paddling pool with a mushroom shower
	tube(K, 40, 0.4, -12, 13, 11.6, 0.7, 12, C.white)
	disc(K, 40, 0.75, -12, 11.8, 12, C.waterL)
	K:color(C.yellow):cyl(40, 0.4, -12, 0.7, 6, 6, { noTop = true })
	K:color(C.red):cyl(40, 6, -12, 4, 0.6, 8, { bottom = true })
	K:cyl(40, 6.6, -12, 4, 1.8, 8, { r2 = 1.2 })
	-- slide tower and curved chute into the main pool
	K:color(C.white)
	for _, x in { 38, 46 } do
		for _, z in { 20, 28 } do
			K:box(x, 0.4, z, 1, 17.6, 1, { skip = "t" })
		end
	end
	K:color(C.blue):box(42, 13, 24, 9.4, 0.8, 9.4, { bottom = true })
	K:color(C.orange):hip(42, 18, 24, 12, 3.6, 12, { ridge = 0, thick = 0.6 })
	for i = 0, 9 do
		K:color(if i % 2 == 0 then C.white else "#dcd6c8"):box(48.4 + 0 * i, 1.2 + i * 1.28, 38 - i * 1.3, 4, 0.5, 1.5, { bottom = true })
	end
	K:color(C.blue)
	for _, x in { 46.4, 50.4 } do
		beam(K, V(x, 0.4, 39.4), V(x, 13.2, 26.4), 0.4, 1.2)
	end
	local chute = { V(37, 13.6, 24), V(29, 11.6, 25), V(24, 9.2, 21), V(26, 6.8, 15), V(31, 5, 12), V(30, 3.2, 7), V(24, 1.6, 5), V(17, 0.6, 6) }
	for i = 1, #chute - 1 do
		local a, b = chute[i], chute[i + 1]
		local side = (b - a):Cross(V(0, 1, 0)).Unit * 1.8
		K:color(C.yellow)
		beam(K, a, b, 3.6, 0.5)
		K:color(sh(C.yellow, -0.08))
		beam(K, a + side + V(0, 0.8, 0), b + side + V(0, 0.8, 0), 0.5, 1.6)
		beam(K, a - side + V(0, 0.8, 0), b - side + V(0, 0.8, 0), 0.5, 1.6)
		if i % 2 == 0 and i < 7 then
			K:color(C.white):cyl(a.X, 0.4, a.Z, 0.5, a.Y - 0.8, 6, { noTop = true })
		end
	end
	-- changing rooms and entrance
	K:color(C.white):box(-22, 0.4, -36, 48, 11, 12, { top = C.concM })
	rim(K, -22, -36, 51, 15, 11, 1.8, 1.6, C.teal, true)
	for i = 0, 5 do
		door(K, "k", -42 + i * 8, 0.5, -30, if i % 2 == 0 then C.teal else C.orange, C.white, 4)
	end
	door(K, "f", -22, 0.5, -42, C.glass, C.teal, 8, 8)
	for _, x in { -38, -6 } do
		win(K, "f", x, 5.6, 12, 3.4, -42, { layer = "trim", col = C.glass, cols = 3, frame = C.teal })
	end
	K:sign("CITY LIDO", -22, 15, -43.4, 26, 4, "f", { ink = "#ffffff", board = "#2e9f98" })
	-- loungers and parasols
	for i = 0, 6 do
		local x = -46 + i * 10.4
		K:color(C.white):box(x, 0.4, 36, 2.8, 1.2, 6.4)
		K:at(CF(x, 1.6, 38.2) * CFrame.Angles(rad(-35), 0, 0), function()
			K:color(if i % 2 == 0 then C.orange else C.teal):box(0, 0, 0.8, 2.8, 0.4, 3)
		end)
		if i % 2 == 0 then
			K:color(C.white):cyl(x + 5, 0.4, 37, 0.2, 7.6, 5, { noTop = true })
			parasol(K, x + 5, 7, 37, 4, 1.6, if i % 4 == 0 then C.red else C.yellow, C.white)
		end
	end
	K:color(C.white):box(-52, 0.4, 8, 2.4, 7, 2.4, { taper = 0.7 })
	K:color(C.red):box(-52, 7.4, 8, 2.8, 0.5, 2.8, { bottom = true })
	K:box(-53, 7.9, 8, 0.4, 2.4, 2.6)
	for _, s in { -1, 1 } do
		fence(K, V(s * 59, 0.4, -44), V(s * 59, 0.4, 44), 6, 14.6, C.white, 2, 0.6)
	end
	fence(K, V(-59, 0.4, 44), V(59, 0.4, 44), 6, 14.7, C.white, 2, 0.6)
	fence(K, V(4, 0.4, -44), V(59, 0.4, -44), 6, 14, C.white, 2, 0.6)
	fence(K, V(-59, 0.4, -44), V(-48, 0.4, -44), 6, 11, C.white, 2, 0.6)
	palm(K, 54, 0.4, -38, 17, 8, 1)
	palm(K, 20, 0.4, -36, 15, 7, 2)
	palm(K, -53, 0.4, 38, 16, 7.5, 3)
end)

def("LS_Coaster", 240, 140, 80, function(K)
	slab(K, 240, 140, "#74b04e")
	flat(K, 0, 0.6, -56, 236, 22, "#d8c8a6")
	-- closed track as a smooth loop through these points
	local ctl = {
		V(-20, 8, -34), V(-64, 8, -34), V(-98, 14, -26), V(-106, 30, 4), V(-92, 50, 34), V(-56, 70, 48), V(-22, 74, 48), V(8, 52, 46), V(30, 16, 42), V(54, 12, 38),
		V(80, 36, 32), V(102, 46, 10), V(98, 34, -16), V(72, 14, -22), V(44, 10, -4), V(20, 26, 14), V(-8, 34, 18), V(-40, 18, 14), V(-62, 10, 2), V(-50, 14, -12), V(-20, 24, -14), V(16, 22, -14),
		V(48, 12, -30), V(28, 8, -34),
	}
	local function cat(t)
		local n = #ctl
		local i = math.floor(t)
		local f = t - i
		local a, b, c, d = ctl[(i - 1) % n + 1], ctl[i % n + 1], ctl[(i + 1) % n + 1], ctl[(i + 2) % n + 1]
		return 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ^ 3)
	end
	local N = 80
	local pts, sides = {}, {}
	for i = 0, N - 1 do
		local t = i / N * #ctl
		pts[i] = cat(t)
	end
	local function p(i)
		return pts[i % N]
	end
	for i = 0, N - 1 do
		local d = p(i + 1) - p(i - 1)
		local f = V(d.X, 0, d.Z).Unit
		local d0, d1 = p(i) - p(i - 1), p(i + 1) - p(i)
		local turn = V(d0.X, 0, d0.Z).Unit:Cross(V(d1.X, 0, d1.Z).Unit).Y -- bank into the curve
		local s = V(-f.Z, 0, f.X)
		local bank = math.clamp(-turn * 1.7, -0.6, 0.6)
		sides[i] = (s + V(0, bank, 0)).Unit
	end
	for i = 0, N - 1 do
		local a, b, sa, sb = p(i), p(i + 1), sides[i], sides[(i + 1) % N]
		K:layer("paint"):color("#ffffff")
		beam(K, a - V(0, 1.6, 0), b - V(0, 1.6, 0), 1.6, 1.6, "fk")
		K:layer("trim"):color(C.white)
		beam(K, a + sa * 2.2, b + sb * 2.2, 0.7, 0.7, "fk")
		beam(K, a - sa * 2.2, b - sb * 2.2, 0.7, 0.7, "fk")
		K:color(C.metal)
		local m, sm = (a + b) / 2, (sa + sb).Unit
		beam(K, m - sm * 2.3 - V(0, 0.4, 0), m + sm * 2.3 - V(0, 0.4, 0), 0.8, 0.6, "fk")
	end
	-- supports: single posts low down, A-frames under the high parts
	local function clear(x, z, y, self) -- does another piece of track cross this post?
		for j = 0, N - 1 do
			local q = pts[j]
			if math.min((j - self) % N, (self - j) % N) > 4 and q.Y < y - 4 and V(q.X - x, 0, q.Z - z).Magnitude < 7 then
				return false
			end
		end
		return true
	end
	for i = 1, N - 1, 2 do
		local q = p(i)
		local station = q.Z < -28 and q.Y < 10 and q.X > -58 and q.X < 40
		if not station and clear(q.X, q.Z, q.Y, i) then
			local f = V(-sides[i].Z, 0, sides[i].X).Unit
			local s = V(-f.Z, 0, f.X)
			K:layer("trim"):color("#e9e2d3")
			if q.Y > 30 and i % 4 == 1 then
				local w = q.Y * 0.16
				local u, v = q + s * w, q - s * w
				beam(K, V(u.X, 0, u.Z), q - V(0, 2, 0) + s * 0.6, 1.3, 1.3, "fk")
				beam(K, V(v.X, 0, v.Z), q - V(0, 2, 0) - s * 0.6, 1.3, 1.3, "fk")
				local h = q.Y * 0.5
				beam(K, V(q.X, h, q.Z) + s * w * 0.52, V(q.X, h, q.Z) - s * w * 0.52, 0.8, 0.8, "fk")
			else
				K:cyl(q.X, 0, q.Z, 0.9, q.Y - 2, 6, { noTop = true })
			end
		end
	end
	-- train on the drop side of the first hill: three open cars
	local cols = { C.red, C.orange, C.yellow }
	for k = 0, 2 do
		local idx = 23 - k * 1
		local a, b = p(idx), p(idx + 1)
		K:at(CFrame.lookAt((a + b) / 2, b), function()
			K:color(cols[k + 1]):box(0, 0.5, 0, 4.6, 2.2, 7.4, { bottom = true, taper = { 0.94, 0.9 } })
			if k == 0 then
				K:box(0, 0.7, -4.4, 3.8, 1.6, 2.4, { bottom = true, taper = { 0.7, 0.4 }, shift = { 0, 0.5 } })
			end
			K:color(C.dark)
			for _, z in { -1.4, 2 } do
				K:box(0, 2.7, z + 0.9, 3.8, 1.9, 0.5)
			end
		end)
	end
	-- station: deck, roof, sign, steps, queue rails
	K:layer("trim"):color(C.woodL):box(-10, 0.4, -45, 76, 7.4, 13, { top = C.wood })
	K:color("#24395e")
	for i = 0, 4 do
		K:box(-44 + i * 17, 7.8, -40.4, 1.2, 13, 1.2, { skip = "t" })
		K:box(-44 + i * 17, 0.4, -27, 1.2, 20.4, 1.2, { skip = "t" })
	end
	K:color(C.red):gable(-10, 20.6, -35, 80, 8, 25, { thick = 1.2, soffit = "#a5372e", gable = C.cream, inset = 2 })
	K:color("#24395e"):box(-10, 24, -48.4, 58, 9, 1.4, { bottom = true })
	K:box(-34, 20.4, -47.8, 1, 5, 1)
	K:box(14, 20.4, -47.8, 1, 5, 1)
	K:sign("SOLAR FLARE", -10, 28.5, -49.3, 54, 8, "f", { ink = "#ffd34d", glow = true })
	for i = 0, 5 do
		K:color(C.concM):box(16, 0.4, -53.6 - (5 - i) * 1.4 + 1.4, 10, 1.23 * (i + 1), 1.4)
	end
	rail(K, { V(-47, 7.8, -51), V(9, 7.8, -51) }, 3.4, C.yellow, 14)
	for i = 0, 2 do
		fence(K, V(-44, 0.4, -54.4 - i * 4), V(4, 0.4, -54.4 - i * 4), 3, 12, C.blue, 1, 0.5)
	end
	K:color(C.teal):box(60, 0.4, -56, 14, 10, 10)
	K:color(C.white):hip(60, 10.4, -56, 18, 4.6, 14, { thick = 0.8 })
	pan(K, "f", 60, 4.4, 9, 4, -61, 0.3, C.glass)
	K:sign("TICKETS", 60, 9.3, -61.3, 10, 1.4, "f", { ink = "#ffffff" })
	-- yellow safety fence and trees
	fence(K, V(-119, 0.4, 69), V(119, 0.4, 69), 5, 17, C.white, 2, 0.7)
	for _, s in { -1, 1 } do
		fence(K, V(s * 119, 0.4, -44), V(s * 119, 0.4, 69), 5, 16.2, C.white, 2, 0.7)
	end
	fence(K, V(-119, 0.4, -44), V(-50, 0.4, -44), 5, 17, C.white, 2, 0.7)
	fence(K, V(30, 0.4, -44), V(119, 0.4, -44), 5, 17.8, C.white, 2, 0.7)
	tree(K, 110, 0.4, 52, 24, 8, 2)
	tree(K, 66, 0.4, 8, 18, 6, 5)
	tree(K, -84, 0.4, 14, 20, 7, 7)
	tree(K, -26, 0.4, 32, 18, 6, 11)
	palm(K, 92, 0.4, -58, 22, 9, 1)
	palm(K, -72, 0.4, -58, 20, 8.5, 2)
	palm(K, -106, 0.4, -58, 23, 9, 3)
end, { "#2f73bd", "#d5453a", "#ee8833", "#2e9f98", "#8a4fb0" })

def("LS_Amphi", 160, 120, 24, function(K)
	slab(K, 160, 120, "#74b04e")
	-- stage at the back (+Z), stepped half-ring seating opening towards it
	local cz = 26
	local n = 14
	local function at(i, r, y)
		local a = pi + i / n * pi
		return V(cos(a) * r, y, cz + sin(a) * r)
	end
	local rows = 8
	for r = 0, rows - 1 do
		local r0, r1 = 26 + r * 6, 26 + (r + 1) * 6
		local y0, y = 0.4 + r * 2.1, 0.4 + (r + 1) * 2.1
		for i = 0, n - 1 do
			local aisle = i == 3 or i == 10
			local c = if aisle then "#c9bda5" elseif r % 2 == 0 then "#ddd0b6" else "#d2c4a8"
			K:quad(at(i, r1, y), at(i, r0, y), at(i + 1, r0, y), at(i + 1, r1, y), c)
			K:quad(at(i, r0, y0), at(i + 1, r0, y0), at(i + 1, r0, y), at(i, r0, y), "#a89a80")
			if aisle then
				local a, b, dn = at(i, r0 - 2.6, y - 1.05), at(i + 1, r0 - 2.6, y - 1.05), V(0, 1.05, 0)
				if r > 0 then
					K:quad(at(i, r0, y - 1.05), a, b, at(i + 1, r0, y - 1.05), "#d8ccb4")
					K:quad(a - dn, b - dn, b, a, "#97896f")
				end
			else
				local u, v, k = 0.06, 0.94, 0.7
				local function m(q, w)
					return at(i, q, y + k):Lerp(at(i + 1, q, y + k), w)
				end
				local s0, s1 = r0 + 0.6, r0 + 2.8
				K:quad(m(s1, u), m(s0, u), m(s0, v), m(s1, v), C.wood)
				local dn = V(0, k, 0)
				K:quad(m(s0, u) - dn, m(s0, v) - dn, m(s0, v), m(s0, u), C.woodD)
				K:quad(m(s1, v) - dn, m(s1, u) - dn, m(s1, u), m(s1, v), C.woodD)
			end
		end
	end
	local top, rO = 0.4 + rows * 2.1, 26 + rows * 6
	for i = 0, n - 1 do
		K:quad(at(i + 1, rO, -2), at(i, rO, -2), at(i, rO, top - 3), at(i + 1, rO, top - 3), if i % 2 == 0 then "#c9a77c" else "#bd9a6f")
		K:quad(at(i + 1, rO + 0.5, top - 3), at(i, rO + 0.5, top - 3), at(i, rO + 0.5, top), at(i + 1, rO + 0.5, top), C.white)
		K:quad(at(i, rO + 0.5, top), at(i, rO, top), at(i + 1, rO, top), at(i + 1, rO + 0.5, top), C.white)
		K:quad(at(i, rO, top - 3), at(i, rO + 0.5, top - 3), at(i + 1, rO + 0.5, top - 3), at(i + 1, rO, top - 3), C.white)
		local a, b = at(i, rO - 0.6, top), at(i + 1, rO - 0.6, top)
		K:color("#24395e")
		beam(K, a + V(0, 3, 0), b + V(0, 3, 0), 0.5, 0.5, "fk")
		K:box(a.X, top, a.Z, 0.6, 3.2, 0.6)
	end
	for _, s in { -1, 1 } do -- end walls of the seating
		for r = 0, rows - 1 do
			local x0, x1, y = s * (26 + r * 6), s * (26 + (r + 1) * 6), 0.4 + (r + 1) * 2.1
			if s < 0 then
				K:quad(V(x1, -1, cz), V(x0, -1, cz), V(x0, y, cz), V(x1, y, cz), "#b9ac92")
			else
				K:quad(V(x0, -1, cz), V(x1, -1, cz), V(x1, y, cz), V(x0, y, cz), "#b9ac92")
			end
		end
	end
	disc(K, 0, 0.62, cz, 25.6, 16, "#d8c8a6")
	-- stage with shell roof
	K:color(C.woodL):box(0, 0.4, 42, 60, 4, 26, { top = C.wood })
	K:color("#24395e"):box(0, 0.4, 28.6, 60.6, 3.2, 1)
	K:color(C.concM):box(-22, 0.4, 26.6, 8, 2.6, 3)
	K:box(22, 0.4, 26.6, 8, 2.6, 3)
	local prev
	for k = 0, 4 do
		local t = k / 4
		local z, w, h = 56 - k * 6.4, 25 + k * 2.4, 14 + k * 1.7
		local ring = {}
		for j = 0, 8 do
			local a = j / 8 * pi
			ring[j] = V(cos(a) * w, 4.4 + sin(a) * h, z)
		end
		if prev then
			for j = 0, 7 do
				local c = if (j + k) % 2 == 0 then "#ffffff" else "#e9e5dc"
				K:layer("paint"):quad(ring[j + 1], prev[j + 1], prev[j], ring[j], c)
				K:layer("trim"):quad(ring[j], prev[j], prev[j + 1], ring[j + 1], if j % 2 == 0 then "#f3c98a" else "#eebd76")
			end
		else
			local o1, o2 = {}, {}
			for j = 0, 8 do
				table.insert(o1, ring[j])
				table.insert(o2, 1, ring[j])
			end
			K:layer("trim")
			for j = 0, 7 do
				K:tri(V(0, 4.4, z), ring[j + 1], ring[j], if j % 2 == 0 then "#e7ae62" else "#dfa254")
				K:tri(V(0, 4.4, z), ring[j], ring[j + 1], "#cfc6b5")
			end
		end
		prev = ring
	end
	K:layer("trim"):color(C.white)
	for j = 0, 7 do
		beam(K, prev[j], prev[j + 1], 1.4, 1.6)
	end
	-- show gear: speakers, lights, screen
	for _, s in { -1, 1 } do
		K:color(C.dark):box(s * 33.6, 0.4, 30, 5, 14, 5)
		for i = 0, 2 do
			K:color("#5a6066"):box(s * 33.6, 1.8 + i * 4.2, 27.3, 3.6, 3.2, 0.6)
		end
		tree(K, s * 70, 0.4, 44, 22, 8, 5 + s)
		tree(K, s * 72, 0.4, -48, 20, 7, 9 + s)
		tree(K, s * 58, 0.4, -50, 17, 6, 14 + s)
		K:color(C.dark)
		beam(K, V(s * 14, 4.4, 34), V(s * 14, 8.6, 34), 0.3, 0.3)
		K:box(s * 12.6, 0.4, -57.6, 1.6, 17, 1.6)
		for i = 0, 2 do
			K:color(if i == 1 then C.leafL else C.leaf):blob(s * (19 + i * 5), 1.6, -52 + i * 1.4, 3, 2, 2.4, 3 + i, 0.12)
		end
	end
	K:layer("night")
	for i = -3, 3 do
		K:color(({ "#ff9ad5", "#ffe08a", "#8adfff" })[i % 3 + 1]):box(i * 6.4, 18.4 - abs(i) * 1.3, 32.6, 2, 1.4, 2, { bottom = true })
	end
	K:layer("trim")
	-- entrance path under the seating rim
	flat(K, 0, 0.6, -54, 30, 12, "#d8c8a6")
	for i = 0, 8 do
		K:color(if i % 2 == 0 then "#ddd0b6" else "#cdbfa4"):box(0, 0.4, -57.4 + i * 1.3, 16, 1.86 * (i + 1), 1.3)
	end
	K:sign("SUNSET BOWL", 0, 14.6, -58.6, 30, 5, "f", { ink = "#ffe08a", board = "#24395e", glow = true })
	K:color("#24395e"):box(0, 12.1, -57.9, 30, 5, 0.8, { bottom = true })
end, { "#f3f1ea", "#2e9f98", "#ee8833", "#2f73bd" })

def("LS_Skate", 90, 70, 12, function(K)
	slab(K, 90, 70, C.concM)
	flat(K, 0, 0.6, 0, 86, 66, "#c9c0ae")
	local cop = C.steel
	-- quarter pipe profile: { z offset, y }
	local function quarter(x0, x1, z, dir, h, col)
		local pr = {}
		local r = h
		for i = 0, 5 do
			local a = i / 5 * pi / 2 * 0.92
			pr[i] = { sin(a) * r, 0.4 + (1 - cos(a)) * r }
		end
		local ht, d = pr[5][2], pr[5][1]
		for i = 0, 4 do
			local a, b = pr[i], pr[i + 1]
			local za, zb = z + dir * a[1], z + dir * b[1]
			if dir > 0 then
				K:quad(V(x1, a[2], za), V(x0, a[2], za), V(x0, b[2], zb), V(x1, b[2], zb), sh(col, i * 0.03))
			else
				K:quad(V(x0, a[2], za), V(x1, a[2], za), V(x1, b[2], zb), V(x0, b[2], zb), sh(col, i * 0.03))
			end
			for _, x in { x0, x1 } do
				local s = if x == x1 then 1 else -1
				local ga, gb = V(x, 0, za), V(x, 0, zb)
				local ua, ub = V(x, a[2], za), V(x, b[2], zb)
				if s * dir > 0 then
					K:quad(gb, ga, ua, ub, sh(col, -0.2))
				else
					K:quad(ga, gb, ub, ua, sh(col, -0.2))
				end
			end
		end
		local zt = z + dir * d
		K:color(sh(col, -0.2)):box((x0 + x1) / 2, 0, zt + dir * 2.5, x1 - x0, ht, 5, { top = C.woodL })
		K:color(cop)
		beam(K, V(x0, ht, zt), V(x1, ht, zt), 0.6, 0.6)
		rail(K, { V(x0, ht, zt + dir * 4.6), V(x1, ht, zt + dir * 4.6) }, 3.2, C.dark, 10)
	end
	quarter(-40, 8, 21, 1, 8, C.orange)
	quarter(-40, -6, -21, -1, 7, C.teal)
	-- bowl raised out of the ground on the right
	local function ring(r, y)
		local t = {}
		for i = 0, 13 do
			local a = i / 14 * 2 * pi
			t[i] = V(27 + cos(a) * r, y, 17 + sin(a) * r)
		end
		return t
	end
	local rs = { ring(15.6, 0), ring(15.6, 6), ring(12.4, 6), ring(11.4, 3.2), ring(9.4, 1.4), ring(6.6, 0.8) }
	local cs = { C.blue, C.woodL, "#9fd0e6", "#8cc3dc", "#79b6d2" }
	for k = 1, 5 do
		for i = 0, 13 do
			local j = (i + 1) % 14
			K:quad(rs[k][j], rs[k][i], rs[k + 1][i], rs[k + 1][j], if k == 1 and i % 2 == 0 then sh(C.blue, -0.1) else cs[k])
		end
	end
	disc(K, 27, 0.8, 17, 6.6, 14, "#6aa9c7")
	for i = 0, 13 do
		K:color(cop)
		beam(K, rs[3][i], rs[3][(i + 1) % 14], 0.5, 0.5, "fk")
	end
	for i = 0, 4 do
		K:color(C.concD):box(27, 0.4, -2.4 + i * 0.95 - 0.4, 6, 1.12 * (i + 1), 0.95)
	end
	-- street area: fun box with ledge, stairs with rail, kicker, grind rail
	K:color("#d8743e")
	exX(K, { { -7, 0.4 }, { 9, 0.4 }, { 4, 3 }, { -2, 3 } }, -30, -16)
	K:color(C.yellow):box(-14, 0.4, 1, 3, 4, 8, { top = C.woodL })
	K:color("#a89f8f")
	for i = 0, 3 do
		K:box(24, 0.4, -29 + i * 1.6, 18, 1.1 * (i + 1), 1.6)
	end
	K:box(24, 0.4, -19.4, 18, 4.4, 8)
	K:color(C.orange)
	exX(K, { { -15.4, 0.4 }, { -8, 0.4 }, { -15.4, 4.8 } }, 15, 33)
	K:color(C.red)
	beam(K, V(24, 7.4, -23), V(24, 3, -30.6), 0.5, 0.5)
	K:box(24, 4.8, -23, 0.5, 2.6, 0.5)
	K:box(24, 0.4, -30.4, 0.5, 2.6, 0.5)
	K:color(C.yellow)
	beam(K, V(-1, 2, -14), V(-1, 2, 6), 0.5, 0.5)
	K:box(-1, 0.4, -12, 0.5, 1.6, 0.5)
	K:box(-1, 0.4, 4, 0.5, 1.6, 0.5)
	-- painted floor shapes, benches, lamps, sign
	for i, c in { C.pink, C.yellow, C.teal } do
		flat(K, -26 + i * 9, 0.75, 13, 5, 2.4, c, 25)
	end
	bench(K, 40.6, 0.4, -6, -90, C.woodL)
	bench(K, -41, 0.4, -4, 90, C.woodL)
	mast(K, -43, 14, 22, 90, 3)
	mast(K, 43, -30, 22, -110, 3)
	for _, s in { -1, 1 } do
		fence(K, V(s * 44.4, 0.4, -34), V(s * 44.4, 0.4, 34), 5, 11.3, C.dark, 2, 0.6)
	end
	fence(K, V(-44.4, 0.4, 34), V(44.4, 0.4, 34), 5, 11.1, C.dark, 2, 0.6)
	fence(K, V(10, 0.4, -34), V(44.4, 0.4, -34), 5, 11.4, C.dark, 2, 0.6)
	fence(K, V(-44.4, 0.4, -34), V(-4, 0.4, -34), 5, 13.4, C.dark, 2, 0.6)
	K:color(C.dark):box(-3.6, 0.4, -34, 1, 13, 1)
	K:box(9.6, 0.4, -34, 1, 13, 1)
	K:sign("CONCRETE WAVE", 3, 11.4, -34.6, 15, 2.6, "f", { ink = "#ffffff", board = "#d5453a" })
end)

-- Flat star-shaped patch from an outline of { x, z } listed clockwise seen from above (x right, z towards the viewer), fanned from its centre.
local function patch(K, cx, cz, y, pts, col)
	local area = 0
	for i, p in pts do
		local q = pts[i % #pts + 1]
		area += p[1] * q[2] - q[1] * p[2]
	end
	for i, p in pts do
		local q = pts[i % #pts + 1]
		if area > 0 then
			p, q = q, p
		end
		K:tri(V(cx, y, cz), V(cx + p[1], y, cz + p[2]), V(cx + q[1], y, cz + q[2]), col)
	end
end
-- Organic outline: radius wobble so patches do not look like circles.
local function blobline(rx, rz, n, seed, wob, grow)
	local r = Random.new(seed)
	local t = {}
	for i = 1, n do
		local a = i / n * 2 * pi
		local k = 1 + r:NextNumber(-wob, wob)
		t[i] = { cos(a) * (rx * k + (grow or 0)), sin(a) * (rz * k + (grow or 0)) }
	end
	return t
end

def("LS_Golf", 240, 240, 26, function(K)
	slab(K, 240, 240, "#5f9c40")
	-- fairway bends from the tee (front) to the green (back right as seen from the front)
	local path = { V(66, 0, -84), V(62, 0, -48), V(44, 0, -12), V(14, 0, 18), V(-20, 0, 44), V(-48, 0, 62) }
	local wid = { 15, 23, 27, 27, 25, 20 }
	for pass = 1, 2 do
		local ext, y, c1, c2 = if pass == 1 then 6 else 0, if pass == 1 then 0.6 else 0.78, "#6cab48", "#6cab48"
		if pass == 2 then
			c1, c2 = "#84c25a", "#7ab951"
		end
		local L, R = {}, {}
		for i, p in path do
			local a, b = path[math.max(1, i - 1)], path[math.min(#path, i + 1)]
			local f = (b - a).Unit
			local s = V(-f.Z, 0, f.X)
			L[i] = p - s * (wid[i] + ext) + V(0, y, 0)
			R[i] = p + s * (wid[i] + ext) + V(0, y, 0)
		end
		for i = 1, #path - 1 do
			for k = 0, 3 do -- mowing stripes along the length
				local t0, t1 = k / 4, (k + 1) / 4
				local l0, l1, r0, r1 = L[i]:Lerp(L[i + 1], t0), L[i]:Lerp(L[i + 1], t1), R[i]:Lerp(R[i + 1], t0), R[i]:Lerp(R[i + 1], t1)
				if pass == 1 then
					if k == 0 then
						K:quad(L[i], R[i], R[i + 1], L[i + 1], c1)
					end
				else
					K:quad(l0, r0, r1, l1, if (i * 4 + k) % 2 == 0 then c1 else c2)
				end
			end
		end
	end
	-- green with collar, hole and flag
	patch(K, -62, 74, 0.95, blobline(33, 29, 14, 4, 0.06, 4), "#6cab48")
	patch(K, -62, 74, 1.12, blobline(33, 29, 14, 4, 0.06), "#9bd76d")
	disc(K, -68, 1.25, 80, 1, 8, C.dark)
	K:color(C.white):cyl(-68, 1.1, 80, 0.25, 15, 5)
	K:color(C.red)
	K:poly({ V(-68.3, 16, 80), V(-68.3, 11.6, 80), V(-76, 13.8, 80) }, C.red)
	K:poly({ V(-76, 13.8, 80.05), V(-68.3, 11.6, 80.05), V(-68.3, 16, 80.05) }, C.red)
	-- bunkers: grass lip, sand
	for i, b in { { -96, 50, 13, 9 }, { -34, 98, 14, 9 }, { -22, 72, 8, 12 }, { 84, -14, 12, 18 }, { 4, -22, 12, 9 } } do
		patch(K, b[1], b[2], 0.98, blobline(b[3], b[4], 10, 20 + i, 0.14, 2.4), "#4f8a36")
		patch(K, b[1], b[2], 1.14, blobline(b[3], b[4], 10, 20 + i, 0.14), "#ecd9a4")
		patch(K, b[1] + 1, b[2] + 1, 1.28, blobline(b[3] * 0.6, b[4] * 0.55, 8, 40 + i, 0.14), "#dfc78a")
	end
	-- pond with reeds, stones and a footbridge
	patch(K, -54, -26, 0.62, blobline(40, 28, 16, 8, 0.1, 4.5), "#d9c690")
	patch(K, -54, -26, 0.8, blobline(40, 28, 16, 8, 0.1), C.water)
	patch(K, -56, -28, 0.95, blobline(28, 18, 12, 9, 0.1), "#5fb6dc")
	local rnd = Random.new(6)
	for i = 1, 9 do
		local a = i / 9 * 2 * pi + 0.3
		local x, z = -54 + cos(a) * 42, -26 + sin(a) * 30
		if i % 3 == 0 then
			for k = -1, 1 do
				K:color(C.leafD):prism({ { x + k * 1.6 - 0.3, z }, { x + k * 1.6 + 0.3, z - 0.3 }, { x + k * 1.6, z + 0.4 } }, 0.4, 5 + rnd:NextNumber(0, 2))
				K:color(C.woodD):box(x + k * 1.6, 5.4, z, 0.7, 1.8, 0.7, { bottom = true })
			end
		else
			K:color(if i % 2 == 0 then "#a59c8c" else "#8f8879"):blob(x, 1, z, rnd:NextNumber(1.8, 3.2), 1.6, rnd:NextNumber(1.8, 2.8), i, 0.16)
		end
	end
	local arc_ = { V(-20, 0.6, -58), V(-27, 3, -48), V(-35, 4.4, -36), V(-43, 4.4, -24), V(-51, 3, -12), V(-58, 0.6, -2) }
	for i = 1, #arc_ - 1 do
		K:color(if i % 2 == 0 then C.wood else C.woodL)
		beam(K, arc_[i], arc_[i + 1], 7, 0.6)
		local f = (arc_[i + 1] - arc_[i])
		local s = V(-f.Z, 0, f.X).Unit * 3.3
		K:color(C.white)
		for _, k in { -1, 1 } do
			beam(K, arc_[i] + s * k + V(0, 3.2, 0), arc_[i + 1] + s * k + V(0, 3.2, 0), 0.5, 0.5, "fk")
			local q = arc_[i] + s * k
			K:box(q.X, q.Y - 0.6, q.Z, 0.6, 4, 0.6)
		end
	end
	-- tee box with markers, sign, bench, buggy and path
	K:color("#5f9c40"):box(66, 0.4, -98, 26, 1.4, 22, { taper = 0.88, top = "#9bd76d" })
	for _, s in { -1, 1 } do
		K:color(C.red):blob(66 + s * 6, 2.3, -92, 0.7, 0.7, 0.7, 2, 0)
	end
	local pw = { V(98, 0.62, -118), V(96, 0.62, -80), V(100, 0.62, -40), V(98, 0.62, 0), V(76, 0.62, 34), V(40, 0.62, 64), V(4, 0.62, 98), V(-20, 0.62, 118) }
	for i = 1, #pw - 1 do
		local function side(j)
			local a, b = pw[math.max(1, j - 1)], pw[math.min(#pw, j + 1)]
			local f = (b - a).Unit
			return V(-f.Z, 0, f.X) * 4
		end
		local s0, s1 = side(i), side(i + 1)
		K:quad(pw[i] - s0, pw[i] + s0, pw[i + 1] + s1, pw[i + 1] - s1, "#d8c8a6")
	end
	K:color(C.woodD):box(84, 0.4, -108, 0.8, 7, 0.8)
	K:color(C.woodL):box(84, 4.6, -108.6, 9, 5, 0.8, { bottom = true })
	K:sign("HOLE 7\nPAR 4", 84, 7.1, -109.2, 8.4, 4.4, "f", { ink = "#24395e" })
	bench(K, 86, 0.4, -88, 90)
	K:at(CF(98, 0.6, -58) * CFrame.Angles(0, rad(4), 0), function()
		K:color(C.white):box(0, 1, 0, 4.4, 1.6, 8, { bottom = true })
		K:box(0, 2.6, -3, 4.2, 1.4, 2, { taper = { 0.9, 0.5 } })
		K:color(C.teal):box(0, 2.6, 1, 4, 1.2, 2)
		K:box(0, 3.8, 2, 4, 2, 0.5)
		for _, s in { -1, 1 } do
			K:color(C.dark):box(s * 1.9, 2.6, -2.2, 0.3, 4.6, 0.3)
			K:box(s * 1.9, 2.6, 2.6, 0.3, 4.6, 0.3)
			for _, z in { -2.6, 2.6 } do
				K:color(C.tyre):wheel(s * 2, 0.9, z, 0.95, 0.8, 8)
			end
		end
		K:color(C.white):box(0, 7.2, 0.2, 5, 0.5, 7, { bottom = true })
	end)
	-- trees
	for i, t in { { 22, -98, 26, 9 }, { -8, -104, 22, 8 }, { -36, -98, 28, 9.5 }, { -100, -96, 25, 9 }, { -108, -64, 22, 8 }, { -108, 4, 26, 9 }, { 24, -62, 22, 8 }, { 110, 40, 25, 9 }, { 92, 66, 24, 9 }, { 108, 96, 27, 9.5 }, { 62, 100, 23, 8.5 }, { -106, 104, 25, 9 }, { 28, -30 + 0, 0, 0 } } do
		if t[3] > 0 then
			if i % 4 == 0 then
				pine(K, t[1], 0.4, t[2], t[3] + 2, t[4] * 0.8)
			else
				tree(K, t[1], 0.4, t[2], t[3], t[4], i + 30, if i % 3 == 0 then C.leafL else nil)
			end
		end
	end
end)

-- Slim cypress.
local function cypress(K, x, z, h, r)
	K:color(C.trunk):cyl(x, -0.4, z, 0.6, 3.4, 5, { noTop = true })
	K:color(C.leafD):cyl(x, 2.4, z, r * 0.7, h * 0.28, 6, { r2 = r, bottom = true, noTop = true })
	K:color(C.leaf):cyl(x, 2.4 + h * 0.28, z, r, h * 0.62, 6, { r2 = 0.12 })
end

def("LS_Cemetery", 160, 120, 34, function(K)
	slab(K, 160, 120, "#6aa049")
	local gravel, stone, st2 = "#d3c4a5", "#b9b2a3", "#9d9688"
	flat(K, 0, 0.6, -14, 14, 90, gravel)
	flat(K, 0, 0.6, -8, 146, 10, gravel)
	disc(K, 0, 0.64, -8, 15, 12, gravel)
	flat(K, 0, 0.62, 31, 44, 14, gravel)
	-- wall with piers and an iron gate
	local function wall(x0, z0, x1, z1)
		local a, b = V(x0, 0, z0), V(x1, 0, z1)
		local n = math.floor((b - a).Magnitude / 17 + 0.5)
		local along = abs(x1 - x0) > abs(z1 - z0)
		local m = (a + b) / 2
		K:color(stone):box(m.X, -1, m.Z, if along then abs(x1 - x0) else 1.6, 5, if along then 1.6 else abs(z1 - z0))
		K:color("#d8d1c1"):box(m.X, 4, m.Z, if along then abs(x1 - x0) else 2.4, 0.7, if along then 2.4 else abs(z1 - z0), { bottom = true })
		for i = 0, n do
			local p = a:Lerp(b, i / n)
			K:color(st2):box(p.X, -1, p.Z, 2.8, 6.4, 2.8)
			K:color("#d8d1c1"):box(p.X, 5.4, p.Z, 3.4, 1.4, 3.4, { bottom = true, taper = 0.3 })
		end
	end
	wall(-78, 58, 78, 58)
	wall(-78, -58, -78, 58)
	wall(78, -58, 78, 58)
	wall(-78, -58, -11, -58)
	wall(11, -58, 78, -58)
	for _, s in { -1, 1 } do
		K:color(stone):box(s * 9.6, -1, -58, 4, 13, 4)
		K:color("#d8d1c1"):box(s * 9.6, 12, -58, 5, 1, 5, { bottom = true })
		K:box(s * 9.6, 13, -58, 4, 2, 4, { taper = 0.1 })
		K:at(CF(s * 7.6, 0.4, -57.4) * CFrame.Angles(0, rad(s * 62), 0), function() -- leaf swung inwards
			K:color(C.dark)
			for i = 0, 5 do
				K:box(-s * (0.5 + i * 1.3), 0.4, 0, 0.35, 7.6 + i * 0.3, 0.35)
			end
			K:box(-s * 3.7, 1.2, 0, 7.4, 0.4, 0.4, { bottom = true })
			K:box(-s * 3.7, 6.8, 0, 7.4, 0.4, 0.4, { bottom = true })
		end)
	end
	K:color(C.dark)
	beam(K, V(-7.6, 11, -58), V(0, 13.6, -58), 0.5, 0.6)
	beam(K, V(7.6, 11, -58), V(0, 13.6, -58), 0.5, 0.6)
	K:sign("QUIET HILL", 0, 10.4, -58.4, 14, 2, "f", { ink = "#f5f0e4", board = "#33383d" })
	-- chapel
	local w = "#d9cfba"
	K:layer("paint"):color("#ffffff"):box(0, 0.4, 44, 22, 12, 24)
	K:layer("trim"):color(st2):box(0, 0, 44, 23.4, 2.4, 25.4)
	K:color("#7d4a3c"):gable(0, 12, 44, 28, 10.4, 26, { yaw = 90, thick = 0.9, soffit = "#5e372c", gable = w, inset = 1.6 })
	K:color(w):box(0, 0.4, 31, 9, 20, 7, { top = st2 })
	K:color("#c3b89f"):box(0, 12.6, 31, 9.8, 0.9, 7.8, { bottom = true })
	K:color("#7d4a3c"):hip(0, 20.4, 31, 11, 11, 9, { ridge = 0, thick = 0.7 })
	for _, side in { "f", "k" } do
		pan(K, side, 0, 14.4, 3.6, 4.6, if side == "f" then 27.5 else 34.5, 0.2, C.dark)
	end
	for _, side in { "l", "r" } do
		pan(K, side, 31, 14.4, 3, 4.6, if side == "l" then -4.5 else 4.5, 0.2, C.dark)
	end
	door(K, "f", 0, 0.5, 27.5, C.woodD, "#c3b89f", 5, 8)
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			win(K, if s < 0 then "l" else "r", 37 + i * 7, 4.6, 2.8, 5.6, s * 11, { frame = "#c3b89f", col = ({ "#ffd98a", "#8fd3e8", "#f3a6b8" })[i + 1] })
			K:layer("trim")
		end
	end
	disc(K, 0, 0.7, -8, 7, 10, st2)
	-- obelisk with flower ring in the crossing
	K:color(C.leaf):cyl(0, 0.4, -8, 6, 1.2, 10, { r2 = 5.4 })
	K:color(stone):box(0, 0.4, -8, 6, 2.6, 6)
	K:box(0, 3, -8, 4.4, 1.4, 4.4)
	K:color("#cfc8b8"):box(0, 4.4, -8, 2.8, 13, 2.8, { taper = 0.62 })
	K:box(0, 17.4, -8, 1.74, 1.6, 1.74, { taper = 0.05 })
	-- graves: three shapes of stone, some with flowers
	local rnd = Random.new(11)
	local greys = { "#c3bcae", "#aaa395", "#8d887d", "#d6d0c2" }
	local fl = { C.red, C.yellow, C.pink, C.white }
	local n = 0
	for _, z in { -46, -34, -22, 8, 20 } do
		for _, s in { -1, 1 } do
			for i = 0, 5 do
				local x = s * (17 + i * 10)
				if rnd:NextNumber() > 0.1 then
					n += 1
					local g = greys[rnd:NextInteger(1, 4)]
					local kind = rnd:NextInteger(1, 3)
					K:color(sh(g, -0.1)):box(x, 0.3, z, 3.8, 0.7, 1.8)
					K:color(g)
					if kind == 1 then
						K:box(x, 1, z, 3, 3.4, 0.9)
					elseif kind == 2 then
						exZ(K, { { x - 1.5, 1 }, { x + 1.5, 1 }, { x + 1.5, 3.4 }, { x + 0.8, 4.4 }, { x - 0.8, 4.4 }, { x - 1.5, 3.4 } }, z - 0.45, z + 0.45, { bottom = false })
					else
						K:box(x, 1, z, 1.5, 4.8, 1.5, { taper = 0.7 })
					end
					if rnd:NextNumber() < 0.5 then
						flat(K, x, 0.7, z - 3.6, 3.4, 5, "#8cbf60")
						K:color(fl[rnd:NextInteger(1, 4)]):box(x, 0.9, z - 2, 1.4, 0.8, 1, { taper = 0.6 })
					end
				end
			end
		end
	end
	-- two family tombs beside the chapel
	for _, s in { -1, 1 } do
		K:color("#cfc8b8"):box(s * 38, 0.4, 45, 14, 9, 12, { top = st2 })
		K:color(st2):gable(s * 38, 9.4, 45, 14.6, 3.6, 16, { yaw = 90, thick = 0.8, soffit = "#7b766b", gable = "#cfc8b8", inset = 1 })
		for _, k in { -1, 1 } do
			K:color("#ddd6c6"):box(s * 38 + k * 5, 0.4, 38.2, 1.6, 9, 1.6)
		end
		door(K, "f", s * 38, 0.5, 39, C.dark, "#9d9688", 4, 6.6)
		bench(K, s * 11.4, 0.4, -22, -s * 90)
		cypress(K, s * 16, 50, 24, 3)
		cypress(K, s * 54, 51, 22, 3)
		cypress(K, s * 13, -51, 20, 2.7)
		cypress(K, s * 73, 1, 22, 3)
		tree(K, s * 68, 0.4, 42, 24, 8.5, 6 + s)
	end
end, { "#ddd0b6", "#e8e2d4", "#c9b79a", "#d3b8a0" })

def("LS_Solar", 200, 200, 14, function(K)
	slab(K, 200, 200, "#8fae5c")
	flat(K, 74, 0.6, -4, 14, 186, "#cbb98f")
	flat(K, -14, 0.62, -83, 176, 12, "#cbb98f")
	-- panel rows facing the front, tilted
	local pc = { "#24518f", "#1f4780" }
	for r = 0, 7 do
		local z = -64 + r * 20.4
		for c = 0, 5 do
			local x = -82 + c * 27
			if c == 5 and r > 5 then
				continue
			end
			K:color(C.metal)
			for _, s in { -1, 1 } do
				K:box(x + s * 8.6, 0, z - 3, 0.7, 3.6, 0.7, { skip = "tk" })
				K:box(x + s * 8.6, 0, z + 3.6, 0.7, 6.6, 0.7, { skip = "t" })
			end
			K:at(CF(x, 5.4, z) * CFrame.Angles(rad(-27), 0, 0), function()
				K:color("#dfe3e4"):box(0, -0.4, 0, 25.4, 0.7, 12.6, { bottom = true })
				for i = 0, 3 do
					for k = 0, 1 do
						flat(K, -9.4 + i * 6.27, 0.5, -3.05 + k * 6.1, 5.85, 5.7, pc[(i + k) % 2 + 1])
					end
				end
			end)
		end
	end
	-- inverter station and transformer
	K:layer("paint"):color("#ffffff"):box(52, 0.4, 72, 26, 11, 16)
	K:layer("trim"):color(C.concM):box(52, 11.4, 72, 28.4, 1.2, 18.4, { bottom = true })
	door(K, "r", 72, 0.5, 65, C.metal, C.dark, 6)
	K:color("#5a6066")
	for i = 0, 2 do
		pan(K, "f", 44 + i * 8, 3.4, 5.6, 5, 64, 0.3, "#5a6066")
	end
	K:sign("VERANO SOLAR", 52, 9.8, 63.6, 20, 2, "f", { ink = "#24395e" })
	K:color(C.concM):box(52, 0.4, 88, 24, 1, 10)
	for i = 0, 1 do
		K:color("#7d9a86"):box(46 + i * 12, 1.4, 88, 7, 6, 6)
		for k = -1, 1 do
			K:color(C.woodD):cyl(46 + i * 12 + k * 2, 7.4, 88, 0.5, 2, 6)
		end
	end
	yardFence(K, 196, 196, 7, C.metal, { 74, 16 }, 24.5)
	K:color(C.yellow):box(56, 0.4, -98.6, 5, 3.4, 0.6)
	for _, x in { 65.6, 82.4 } do
		K:color(C.dark):box(x, 0, -98, 1, 9, 1)
	end
	K:color(C.white):box(48, 4, -98.6, 24, 6, 0.8, { bottom = true })
	K:box(39, 0, -98.4, 0.8, 5, 0.8)
	K:box(57, 0, -98.4, 0.8, 5, 0.8)
	K:sign("VERANO SOLAR\nCLEAN POWER", 48, 7, -99.1, 22, 5, "f", { ink = "#24395e" })
end, { "#f3f1ea", "#2e9f98", "#ee8833", "#2f73bd" })

def("LS_Observatory", 90, 90, 60, function(K)
	slab(K, 90, 90, "#74b04e")
	disc(K, 0, 0.6, 4, 42, 16, "#d8c8a6")
	flat(K, 0, 0.62, -38, 16, 14, "#d8c8a6")
	local w, cz = "#ece4d3", 6
	-- round base with terrace, drum above
	K:color("#9d9688"):cyl(0, -1, cz, 34.6, 3.4, 16)
	K:color(w):cyl(0, 2, cz, 33.4, 13, 16, { top = "#c9bda5" })
	K:color(C.white):cyl(0, 14, cz, 34.8, 1.6, 16, { bottom = true, top = "#c9bda5" })
	for i = 1, 16 do
		local a, b = i / 16 * 2 * pi + pi / 16, (i + 1) / 16 * 2 * pi + pi / 16
		local p, q = V(cos(a) * 34, 15.6, cz + sin(a) * 34), V(cos(b) * 34, 15.6, cz + sin(b) * 34)
		K:color(C.navy):box(p.X, 15.6, p.Z, 0.7, 3.6, 0.7)
		beam(K, p + V(0, 3.4, 0), q + V(0, 3.4, 0), 0.5, 0.5, "fk")
		beam(K, p + V(0, 1.8, 0), q + V(0, 1.8, 0), 0.35, 0.35, "fk")
	end
	K:color(w):cyl(0, 15.6, cz, 25.4, 14, 16, { noTop = true })
	K:color(C.white):cyl(0, 28.4, cz, 27.4, 2.6, 16, { bottom = true, top = C.dark })
	K:color(C.navy):cyl(0, 27, cz, 26, 1.4, 16, { bottom = true })
	for i = 0, 15 do
		local front = i == 0
		K:at(CF(0, 0, cz) * CFrame.Angles(0, i / 16 * 2 * pi, 0), function()
			local ap = 33.4 * cos(pi / 16)
			if not front then
				win(K, "f", 0, 5, 7.4, 6, -ap, { frame = C.white, cols = 2 })
			end
			local ad = 25.4 * cos(pi / 16)
			if i % 2 == 0 then
				win(K, "f", 0, 18.4, 4.4, 6.4, -ad, { frame = C.white })
			else
				K:layer("trim")
				pan(K, "f", 0, 15.6, 2.4, 11.4, -ad, 0.8, "#d8cfbe")
			end
			K:layer("trim")
		end)
	end
	-- dome made of slices along X, so the slit has parallel sides
	local R, y0, hs = 25.6, 31, 4.6
	local function p(x, v, r)
		local rr = math.sqrt(math.max(0, r * r - x * x))
		return V(x, y0 + sin(v) * rr, cz - cos(v) * rr)
	end
	local us = { hs }
	for _, d in { 32, 52, 72, 90 } do
		table.insert(us, sin(rad(d)) * R)
	end
	local open = rad(96)
	for k = 0, 7 do
		local v0, v1 = k / 8 * pi, (k + 1) / 8 * pi
		for _, s in { -1, 1 } do
			for i = 1, 4 do
				local x0, x1 = us[i], us[i + 1]
				K:layer("paint")
				sq(K, s, p(s * x0, v0, R), p(s * x1, v0, R), p(s * x1, v1, R), p(s * x0, v1, R), if (k + i) % 2 == 0 then "#ffffff" else "#eeeae2")
				if i < 4 then
					K:layer("trim")
					sq(K, -s, p(s * x0, v0, R - 0.8), p(s * x1, v0, R - 0.8), p(s * x1, v1, R - 0.8), p(s * x0, v1, R - 0.8), "#3b4148")
				end
			end
		end
	end
	for k = 0, 3 do -- closed strip at the back
		local v0, v1 = open + (pi - open) * k / 4, open + (pi - open) * (k + 1) / 4
		K:layer("paint"):quad(p(hs, v0, R + 0.3), p(-hs, v0, R + 0.3), p(-hs, v1, R + 0.3), p(hs, v1, R + 0.3), "#e4dfd5")
		K:layer("trim"):quad(p(-hs, v0, R - 0.8), p(hs, v0, R - 0.8), p(hs, v1, R - 0.8), p(-hs, v1, R - 0.8), "#33383d")
	end
	K:layer("trim")
	for _, s in { -1, 1 } do
		for k = 0, 7 do
			K:color(C.navy)
			beam(K, p(s * hs, k / 8 * pi, R + 0.2), p(s * hs, (k + 1) / 8 * pi, R + 0.2), 1.2, 1.8, "fk")
		end
	end
	K:color(C.navy)
	beam(K, p(-hs, open, R + 0.2), p(hs, open, R + 0.2), 1.6, 1.8)
	-- telescope
	local dir = V(0, sin(rad(42)), -cos(rad(42)))
	local base = V(0, 34, cz + 4)
	K:color(C.metal):cyl(0, 30, cz + 4, 3.4, 5, 8, { r2 = 2.4 })
	K:color(C.white)
	pipe(K, base - dir * 6, base + dir * 17, 2.8, 10, true)
	pipe(K, base + dir * 17, base + dir * 28, 3.4, 10, true)
	K:color(C.orange)
	pipe(K, base + dir * 16, base + dir * 17.6, 3.7, 10, true)
	pipe(K, base + dir * 27, base + dir * 28.4, 3.7, 10, true)
	K:at(CFrame.lookAt(base + dir * 28.6, base + dir * 30) * CFrame.Angles(-pi / 2, 0, 0), function()
		disc(K, 0, 0, 0, 3, 10, "#2b4a66")
	end)
	-- entrance: steps, porch, sign
	K:color("#c9bda5"):box(0, 0.4, -29.6, 20, 1.8, 8)
	K:box(0, 0.4, -34.4, 22, 0.9, 2.4)
	K:color(w):box(0, 2, -27.6, 17, 11, 4, { top = "#c9bda5" })
	K:color(C.navy):box(0, 11.6, -29.4, 20, 2.4, 8, { bottom = true })
	for _, s in { -1, 1 } do
		K:color(C.white):cyl(s * 8.4, 2.2, -32, 0.9, 9.4, 8, { noTop = true })
	end
	door(K, "f", 0, 2.2, -29.6, C.glass, C.white, 8, 8)
	K:sign("STARLIGHT OBSERVATORY", 0, 12.8, -33.6, 19, 1.9, "f", { ink = "#ffe08a", glow = true })
	-- grounds
	for i, t in { { 37, -34, 18, 6 }, { -37, -34, 20, 6.5 }, { 38, 38, 21, 7 }, { -38, 38, 19, 6.5 } } do
		tree(K, t[1], 0.4, t[2], t[3], t[4], i + 50)
	end
	for _, s in { -1, 1 } do
		bench(K, s * 14, 0.4, -40, 0)
		K:color(C.leaf):blob(s * 25, 1.8, -31, 4, 2.4, 2.6, 5 + s, 0.12)
	end
end, { "#f3f1ea", "#9fd0c8", "#e0a24d", "#8fb0cf" })

def("LS_Mast", 30, 30, 170, function(K)
	slab(K, 30, 30, C.concM)
	local function half(y)
		return 9 - (9 - 1.9) * math.min(1, y / 138)
	end
	local ys = { 1.6, 20, 37, 53, 68, 82, 95, 107, 118, 128, 138 }
	local function leg(i, sx, sz)
		local y = ys[i]
		return V(sx * half(y), y, sz * half(y))
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			K:layer("trim"):color(C.concD):box(sx * 9, 0.4, sz * 9, 4, 1.8, 4, { taper = 0.7 })
		end
	end
	local ring = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
	for i = 1, #ys - 1 do
		local c = if i % 2 == 1 then C.red else C.white
		local t = 1.3 - i * 0.05
		for k, q in ring do
			local r = ring[k % 4 + 1]
			K:color(c)
			beam(K, leg(i, q[1], q[2]), leg(i + 1, q[1], q[2]), t, t, "fk")
			beam(K, leg(i + 1, q[1], q[2]), leg(i + 1, r[1], r[2]), t * 0.6, t * 0.6, "fk")
			if i % 2 == k % 2 or i < 5 then
				beam(K, leg(i, q[1], q[2]), leg(i + 1, r[1], r[2]), t * 0.5, t * 0.5, "fk")
			end
			if i % 2 ~= k % 2 or i < 5 then
				beam(K, leg(i, r[1], r[2]), leg(i + 1, q[1], q[2]), t * 0.5, t * 0.5, "fk")
			end
		end
	end
	-- cable run up the middle, two platforms, top antenna
	K:color(C.dark):cyl(0, 0.4, 0, 0.7, 138, 5, { noTop = true })
	for _, y in { 82, 118 } do
		local s = half(y) + 2.6
		K:color(C.metal):box(0, y, 0, s * 2, 0.7, s * 2, { bottom = true })
		for _, k in { -1, 1 } do
			K:color(C.yellow):box(k * s, y + 3, 0, 0.35, 0.4, s * 2, { bottom = true })
			K:box(0, y + 3, k * s, s * 2, 0.4, 0.35, { bottom = true })
			K:box(k * s, y + 0.7, s, 0.4, 2.6, 0.4)
			K:box(k * s, y + 0.7, -s, 0.4, 2.6, 0.4)
		end
	end
	K:color(C.metal):box(0, 137.6, 0, 6, 1, 6, { bottom = true })
	K:color(C.white):cyl(0, 138.6, 0, 1, 14, 6, { r2 = 0.8, noTop = true })
	K:color(C.red):cyl(0, 152, 0, 0.8, 14, 6, { r2 = 0.35 })
	for i = 0, 3 do
		K:color(C.steel)
		K:box(0, 141 + i * 3, 0, if i % 2 == 0 then 5 else 0.5, 0.5, if i % 2 == 0 then 0.5 else 5, { bottom = true })
	end
	-- dishes and sector panels
	local function dish(y, yaw, r)
		K:at(CF(0, y, 0) * CFrame.Angles(0, rad(yaw), 0), function()
			local z = -half(y) - 0.4
			K:color(C.metal)
			beam(K, V(0, 0, z + 1), V(0, 0, z - 1.6), 0.8, 0.8)
			K:color(C.white)
			pipe(K, V(0, 0, z - 1), V(0, 0, z - 3), r * 0.5, 10, true, r)
			K:at(CF(0, 0, z - 3.1) * CFrame.Angles(-pi / 2, 0, 0), function()
				disc(K, 0, 0, 0, r * 0.86, 10, "#cfd6d8")
			end)
			K:color(C.dark)
			pipe(K, V(0, 0, z - 3), V(0, 0, z - 4.6), 0.4, 5, true)
		end)
	end
	dish(74, 20, 4)
	dish(88, -110, 3.4)
	dish(60, 160, 3.6)
	dish(100, 65, 2.8)
	for i = 0, 2 do
		K:at(CF(0, 0, 0) * CFrame.Angles(0, i / 3 * 2 * pi, 0), function()
			for _, x in { -1.6, 1.6 } do
				K:color(C.white):box(x, 124, -5.4, 1.5, 9, 0.9, { bottom = true })
			end
			K:color(C.metal):box(0, 127, -4.6, 6, 0.6, 0.6, { bottom = true })
			K:box(0, 127, -3.4, 0.6, 0.6, 2.6, { bottom = true })
		end)
	end
	-- warning lights
	K:layer("neon"):color("#ff3b30")
	K:cyl(0, 166, 0, 1, 2, 6, { bottom = true, r2 = 0.6 })
	for _, y in { 82, 118 } do
		local s = half(y) + 2.6
		K:box(s, y + 3.4, s, 1.2, 1.6, 1.2, { bottom = true })
		K:box(-s, y + 3.4, -s, 1.2, 1.6, 1.2, { bottom = true })
	end
	-- equipment hut and fence
	K:layer("trim"):color("#c9bfae"):box(0, 0.4, 5.4, 10, 7.6, 7)
	K:color(C.metal):box(0, 8, 5.4, 11.4, 0.9, 8.4, { bottom = true })
	door(K, "f", -2, 0.5, 1.9, C.dark, C.metal, 3.4, 6)
	K:color(C.metal):box(2.8, 3, 1.7, 2.6, 2.4, 0.6, { bottom = true })
	yardFence(K, 28, 28, 7, C.metal, { 0, 7 }, 7)
	K:color(C.yellow):box(-8, 3.4, -14.5, 4.4, 3, 0.4, { bottom = true })
	K:sign("DANGER\nHIGH MAST", -8, 4.9, -14.9, 4, 2.6, "f", { ink = "#22262b" })
end)

def("LS_Turbine", 24, 24, 190, function(K)
	K:layer("trim"):color(C.concM):cyl(0, -4, 0, 12, 4.4, 14)
	K:color(C.conc):cyl(0, 0.4, 0, 7, 1.4, 14, { r2 = 6.4 })
	local w = "#f7f3ea"
	local hub = 122
	local y, r = { 1.8, 14, 60, hub - 3 }, { 4.9, 4.6, 3.7, 2.7 }
	K:color("#dfe3e0"):cyl(0, y[1], 0, r[1], y[2] - y[1], 12, { r2 = r[2], noTop = true })
	K:color(w):cyl(0, y[2], 0, r[2], y[3] - y[2], 12, { r2 = r[3], noTop = true })
	K:cyl(0, y[3], 0, r[3], y[4] - y[3], 12, { r2 = r[4] })
	K:color("#c9cdce"):cyl(0, 59.6, 0, 3.85, 0.8, 12, { bottom = true })
	door(K, "f", 0, 2.4, -4.4, C.metal, C.dark, 3.4, 6.6)
	K:color(C.metal):box(0, 0.4, -7, 5, 1.8, 4)
	-- nacelle, tapered to the back
	local function box8(z, hw, hh, cy)
		local t = {}
		for j = 1, 8 do
			local a = (j - 1.5) / 8 * 2 * pi
			t[j] = V(-math.clamp(cos(a) * 1.25, -1, 1) * hw, cy + math.clamp(sin(a) * 1.25, -1, 1) * hh, z)
		end
		return t
	end
	K:color(w)
	K:loft({ box8(-6.4, 2.9, 2.9, hub), box8(-4, 3.6, 3.7, hub), box8(8, 3.6, 3.9, hub + 0.2), box8(14, 2.4, 2.6, hub + 1) }, nil, { caps = true })
	K:color(C.metal):box(0, hub + 3.6, 8.6, 3, 1.4, 3.6)
	K:color(C.dark):cyl(0, hub + 5, 9.6, 0.25, 4, 5)
	K:color(C.dark)
	for _, s in { -1, 1 } do
		pan(K, if s < 0 then "l" else "r", 9, hub - 1, 4, 2, s * 3.6, 0.2, C.dark)
	end
	-- spinner
	K:color("#e6e8e6")
	pipe(K, V(0, hub, -6.4), V(0, hub, -9.6), 3.1, 10, true, 2.9)
	pipe(K, V(0, hub, -9.6), V(0, hub, -12), 2.9, 10, false, 0.8)
	K:at(CF(0, hub, -12) * CFrame.Angles(-pi / 2, 0, 0), function()
		disc(K, 0, 0, 0, 0.8, 10, w)
	end)
	-- blades: lofted sections, twisted from root to tip
	for b = 0, 2 do
		K:at(CF(0, hub, -8) * CFrame.Angles(0, 0, b / 3 * 2 * pi), function()
			local secs = { { 2, 1.1, 1.1, 0, 0 }, { 7, 1.1, 1, 0, 0 }, { 15, 3.2, 0.62, -1.3, 24 }, { 40, 2.2, 0.42, -0.8, 12 }, { 54, 1.6, 0.32, -0.55, 7 }, { 60, 1.35, 0.28, -0.4, 5 }, { 68, 0.5, 0.14, 0, 2 } }
			local rings = {}
			for i, s in secs do
				local ring = {}
				for j = 1, 6 do
					local a = (j - 1) / 6 * 2 * pi
					local px, pz = -cos(a) * s[2] + s[4], -sin(a) * s[3]
					local t = rad(s[5])
					ring[j] = V(px * cos(t) - pz * sin(t), s[1], px * sin(t) + pz * cos(t))
				end
				rings[i] = ring
			end
			for i = 1, #rings - 1 do
				K:color(if i == 5 then C.red else w)
				K:loft({ rings[i], rings[i + 1] }, nil, {})
			end
			local tip = {}
			for j = 6, 1, -1 do
				table.insert(tip, rings[#rings][j])
			end
			K:poly(tip, w)
		end)
	end
	K:layer("neon"):color("#ff3b30"):cyl(0, hub + 5, 7.4, 0.7, 1.4, 6)
end)

def("LS_WaterTower", 40, 40, 90, function(K)
	slab(K, 40, 40, C.concM)
	local n = 6
	local function leg(i, y)
		local a = (i + 0.5) / n * 2 * pi
		local r = 17 - 4.4 * y / 54
		return V(cos(a) * r, y, sin(a) * r)
	end
	local lv = { 1.4, 19, 37, 54 }
	for i = 0, n - 1 do
		local f = leg(i, 0)
		K:layer("trim"):color(C.concD):box(f.X, 0.4, f.Z, 4.4, 1.6, 4.4, { taper = 0.75 })
		K:color(C.white)
		pipe(K, leg(i, 1.4), leg(i, 54), 0.95, 6, false)
		for k = 2, 3 do
			beam(K, leg(i, lv[k]), leg(i + 1, lv[k]), 0.9, 0.9, "fk")
		end
		K:color(C.steel)
		for k = 1, 3 do
			beam(K, leg(i, lv[k]), leg(i + 1, lv[k + 1]), 0.4, 0.4, "fk")
			beam(K, leg(i + 1, lv[k]), leg(i, lv[k + 1]), 0.4, 0.4, "fk")
		end
	end
	K:color(C.white):cyl(0, 0.4, 0, 2.6, 48, 10, { noTop = true })
	K:color(C.concD):cyl(0, 0.4, 0, 4, 2, 10)
	-- tank: bowl, drum, cone roof
	K:layer("paint"):color("#d9d6cf"):cyl(0, 47, 0, 3, 8, 16, { r2 = 16, bottom = true, noTop = true })
	K:color("#ffffff"):cyl(0, 55, 0, 16, 22, 16, { noTop = true })
	K:color("#ece9e2"):cyl(0, 77, 0, 17.2, 9.4, 16, { r2 = 1.6, bottom = true })
	K:layer("trim"):color(C.white):cyl(0, 76, 0, 16.7, 1.4, 16, { bottom = true })
	K:cyl(0, 60, 0, 16.35, 1, 16, { bottom = true })
	K:color(C.metal):cyl(0, 86, 0, 1.8, 2.4, 8, { r2 = 1.4 })
	K:cyl(0, 88.4, 0, 0.2, 4, 5)
	-- walkway with rail
	K:color(C.metal):cyl(0, 54.2, 0, 19, 0.8, 16, { bottom = true })
	for i = 1, 16 do
		local a, b = (i - 0.5) / 16 * 2 * pi, (i + 0.5) / 16 * 2 * pi
		local p, q = V(cos(a) * 18.6, 55, sin(a) * 18.6), V(cos(b) * 18.6, 55, sin(b) * 18.6)
		K:color(C.white):box(p.X, 55, p.Z, 0.5, 3.4, 0.5)
		beam(K, p + V(0, 3.3, 0), q + V(0, 3.3, 0), 0.4, 0.4, "fk")
		beam(K, p + V(0, 1.7, 0), q + V(0, 1.7, 0), 0.3, 0.3, "fk")
	end
	-- name on both long sides, ladder
	K:color(C.white):box(0, 62, -15.8, 23, 11, 1, { bottom = true })
	K:box(0, 62, 15.8, 23, 11, 1, { bottom = true })
	K:sign("VERANO", 0, 67.5, -16.5, 21, 8, "f", { ink = "#24395e" })
	K:sign("VERANO", 0, 67.5, 16.5, 21, 8, "k", { ink = "#24395e" })
	local b0, b1 = leg(5.5, 1.4) * V(0.95, 1, 0.95), leg(5.5, 54.4) * V(1.16, 1, 1.16)
	K:color(C.yellow)
	for _, s in { -1, 1 } do
		beam(K, b0 + V(0, 0, s), b1 + V(0, 0, s), 0.35, 0.35, "fk")
	end
	for i = 1, 17 do
		local m = b0:Lerp(b1, i / 18)
		K:box(m.X, m.Y, m.Z, 0.3, 0.3, 2, { bottom = true })
	end
	K:layer("neon"):color("#ff3b30"):cyl(0, 92, 0, 0.7, 1.4, 6, { bottom = true })
	K:layer("trim"):color("#c9bfae"):box(-11, 0.4, 0, 6, 7, 9)
	K:color(C.metal):box(-11, 7.4, 0, 7, 0.8, 10, { bottom = true })
	door(K, "f", -11, 0.5, -4.5, C.dark, C.metal, 3, 5.8)
	yardFence(K, 38, 38, 6, C.metal, { 0, 9 }, 9.5)
end, { "#f3f1ea", "#9fd0c8", "#8fb0cf", "#e58d7f", "#f0c768" })

def("LS_Camp", 90, 90, 24, function(K)
	slab(K, 90, 90, "#69a04a")
	local dirt = "#c9b285"
	flat(K, 0, 0.6, -30, 12, 28, dirt)
	disc(K, 0, 0.64, 2, 17, 12, dirt)
	flat(K, 26, 0.62, -20, 40, 10, dirt, -14)
	-- camp fire with log seats
	for i = 1, 8 do
		local a = i / 8 * 2 * pi
		K:color(if i % 2 == 0 then "#a59c8c" else "#8f8879"):blob(cos(a) * 3.2, 1, 2 + sin(a) * 3.2, 1.1, 0.9, 1, i, 0.12)
	end
	K:color(C.woodD)
	for i = 0, 3 do
		local a = i / 4 * 2 * pi + 0.4
		pipe(K, V(cos(a) * 2, 0.8, 2 + sin(a) * 2), V(-cos(a) * 0.3, 3.4, 2 - sin(a) * 0.3), 0.35, 5, true)
	end
	K:layer("neon"):color("#ff8a2a"):cyl(0, 0.9, 2, 1.3, 3.2, 5, { r2 = 0.1 })
	K:color("#ffd34d"):cyl(0.5, 0.9, 1.5, 0.8, 2.2, 5, { r2 = 0.1 })
	K:layer("trim")
	for i, a in { 20, 140, 260 } do
		local t = rad(a)
		local c, s = V(cos(t) * 9.6, 1.5, 2 + sin(t) * 9.6), V(-sin(t), 0, cos(t)) * 4
		K:color(C.trunk)
		pipe(K, c - s, c + s, 1.1, 7, true)
	end
	-- ridge tents: canvas body, open flap, poles
	local function tent(x, z, yaw, c)
		K:at(CF(x, 0.4, z) * CFrame.Angles(0, rad(yaw), 0), function()
			local l, h, d = 6, 8.4, 7
			local a, b, t = V(l, 0, -d), V(-l, 0, -d), V(0, h, -d)
			local a2, b2, t2 = V(l, 0, d), V(-l, 0, d), V(0, h, d)
			K:quad(a2, a, t, t2, c)
			K:quad(b, b2, t2, t, sh(c, -0.08))
			K:tri(b2, a2, t2, sh(c, -0.2))
			local m = d - 1.4
			K:tri(V(l * 0.92, 0, -m), V(-l * 0.92, 0, -m), V(0, h * 0.92, -m), "#4a3b2f")
			local e, f = V(3.6, 0, -d), V(-3.6, 0, -d)
			K:tri(a, e, t, sh(c, 0.18))
			K:tri(f, b, t, sh(c, 0.18))
			K:tri(e, a, t, sh(c, -0.25))
			K:tri(b, f, t, sh(c, -0.25))
			K:quad(a, a2, t2, t, sh(c, -0.3))
			K:quad(b2, b, t, t2, sh(c, -0.3))
			K:color(C.woodL)
			beam(K, V(0, h + 0.3, -d - 1), V(0, h + 0.3, d + 1), 0.4, 0.4)
			for _, s in { -1, 1 } do
				K:color(C.white)
				beam(K, V(0, h, s * d), V(0, 0, s * (d + 4)), 0.15, 0.15, "fk")
				K:color(c)
			end
			K:color(C.navy):box(0, 0, -m + 5, 6, 0.8, 7)
		end)
	end
	tent(-25, 6, -78, C.orange)
	tent(-15, 29, -38, C.teal)
	tent(13, 31, 28, C.red)
	-- camper van with awning
	K:at(CF(31, 0.4, 12) * CFrame.Angles(0, rad(-90), 0), function()
		K:layer("paint"):color("#ffffff"):box(0, 1, 0, 7.4, 4.2, 17, { bottom = true })
		K:layer("trim"):color("#f5f0e4"):box(0, 5.2, 0.3, 7.4, 3.8, 16.4, { taper = { 0.86, 0.92 }, shift = { 0, 0.3 } })
		local q = boxq(0, 5.2, 0.3, 7.4, 3.8, 16.4, 0.86, 0.92, 0, 0.3)
		K:layer("glass")
		inq(K, q.f, 0.07, 0.93, 0.12, 0.9, 0.12, C.glass)
		inq(K, q.k, 0.12, 0.88, 0.2, 0.85, 0.12, C.glass)
		for i = 0, 2 do
			inq(K, q.l, 0.05 + i * 0.32, 0.31 + i * 0.32, 0.15, 0.86, 0.12, C.glass)
			inq(K, q.r, 0.05 + i * 0.32, 0.31 + i * 0.32, 0.15, 0.86, 0.12, C.glass)
		end
		K:layer("trim"):color(C.white):box(0, 1.2, -8.8, 7.8, 1, 0.9, { bottom = true })
		K:box(0, 1.2, 8.8, 7.8, 1, 0.9, { bottom = true })
		for _, s in { -1, 1 } do
			for _, z in { -5, 5 } do
				K:color(C.tyre):wheel(s * 3.4, 1.3, z, 1.35, 1, 10)
				K:color(C.steel):wheel(s * 3.5, 1.3, z, 0.6, 1, 6)
			end
			pan(K, "f", s * 2.6, 3, 1.3, 1.2, -8.5, 0.15, "#fff3cf")
		end
		-- awning on the fire side
		for i = 0, 4 do
			local x0, x1, z = -3.6, -11, -5.6 + i * 2.4
			local c = if i % 2 == 0 then C.orange else C.white
			K:quad(V(x0, 8.4, z), V(x0, 8.4, z + 2.4), V(x1, 7.2, z + 2.4), V(x1, 7.2, z), c)
			K:quad(V(x1, 7.1, z), V(x1, 7.1, z + 2.4), V(x0, 8.3, z + 2.4), V(x0, 8.3, z), sh(c, -0.25))
		end
		K:color(C.white):box(-10.8, 0, -5.2, 0.3, 7.2, 0.3)
		K:box(-10.8, 0, 6, 0.3, 7.2, 0.3)
	end)
	for _, p in { { 28.4, 4.4, 14 }, { 33.4, 4.6, -12 } } do
		K:at(CF(0, 0.6, 0), function()
			chair(K, p[1], p[2], p[3], C.teal)
		end)
	end
	-- picnic table, wood pile, washing line, lantern post, sign
	K:at(CF(-22, 0.4, -17) * CFrame.Angles(0, rad(20), 0), function()
		K:color(C.wood):box(0, 3, 0, 9, 0.5, 4, { bottom = true })
		for _, s in { -1, 1 } do
			K:color(C.woodL):box(0, 1.6, s * 3.4, 9, 0.4, 1.5, { bottom = true })
			K:color(C.woodD)
			beam(K, V(s * 3, 0, -3.8), V(s * 3, 3, -0.8), 0.6, 0.6)
			beam(K, V(s * 3, 0, 3.8), V(s * 3, 3, 0.8), 0.6, 0.6)
			K:box(s * 3, 1.2, 0, 0.5, 0.5, 7, { bottom = true })
		end
		K:color(C.red):box(1.6, 3.5, 0.4, 2, 1.4, 1.4)
	end)
	for r = 0, 2 do
		for i = 0, 3 - r do
			K:color(if (r + i) % 2 == 0 then C.wood else C.trunk)
			pipe(K, V(-38 + i * 1.7 + r * 0.85, 1.2 + r * 1.45, 24), V(-38 + i * 1.7 + r * 0.85, 1.2 + r * 1.45, 29), 0.85, 6, true)
		end
	end
	for _, s in { -1, 1 } do
		K:color(C.trunk):box(s * 8.4, 0, -41, 1.4, 14, 1.4)
	end
	K:color(C.trunk):box(0, 13.6, -41, 21, 1.4, 1.6, { bottom = true })
	K:color(C.woodL):box(0, 9.2, -41.2, 15.4, 3.8, 0.8, { bottom = true })
	K:sign("PINE HOLLOW CAMP", 0, 11.1, -41.8, 14.6, 3, "f", { ink = "#4a2f1c" })
	fence(K, V(-43, 0.4, -41), V(-9.4, 0.4, -41), 3.4, 11, C.trunk, 2, 0.8)
	fence(K, V(9.4, 0.4, -41), V(43, 0.4, -41), 3.4, 11, C.trunk, 2, 0.8)
	K:color(C.woodD):box(9, 0.4, -14, 0.8, 9, 0.8)
	K:box(7.6, 8.6, -14, 3.4, 0.6, 0.6, { bottom = true })
	K:layer("night"):color("#ffe08a"):box(6.2, 6.8, -14, 1.2, 1.7, 1.2, { bottom = true })
	K:layer("trim")
	for i, t in { { -38, 38, 24, 6.4 }, { -28, 41, 19, 5.4 }, { -40, -6, 22, 6 }, { -38, -30, 20, 5.6 }, { 38, 38, 23, 6.2 }, { 29, 40, 18, 5.2 }, { 40, -30, 21, 5.8 }, { 0, 42, 20, 5.4 }, { 41, 24, 17, 4.8 } } do
		pine(K, t[1], 0.4, t[2], t[3], t[4])
	end
end, { "#2e9f98", "#d5453a", "#f0c768", "#2f73bd" })

-- BEACH ------------------------------------------------------------------------------------------------------------

-- Beach umbrella: pole, canopy with alternating tinted and white panels, valance, knob.
local function brolly(K, x, z, h, r, lean, yaw)
	K:at(CF(x, 0, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(lean), 0, 0), function()
		K:layer("trim"):color(C.woodL):cyl(0, -1.4, 0, 0.22, h + 1.4, 6, { noTop = true })
		local top = V(0, h, 0)
		for i = 1, 8 do
			local a, b = (i - 1) / 8 * 2 * pi, i / 8 * 2 * pi
			local y = h - r * 0.42
			local p, q = V(cos(a) * r, y, sin(a) * r), V(cos(b) * r, y, sin(b) * r)
			local c = "#ffffff"
			if i % 2 == 0 then
				K:layer("trim")
				c = "#f5f0e4"
			else
				K:layer("paint")
			end
			local dn = V(0, 0.7, 0)
			K:tri(q, p, top, c)
			K:quad(q - dn, p - dn, p, q, sh(c, -0.08))
			K:tri(p, q, top - V(0, 0.3, 0), sh(c, -0.3))
			K:quad(p - dn, q - dn, q, p, sh(c, -0.3))
		end
		K:layer("trim"):color(C.woodL):cyl(0, h - 0.1, 0, 0.35, 0.8, 6, { r2 = 0.15 })
	end)
end
local function lounger(K, x, z, yaw, col)
	K:at(CF(x, 0, z) * CFrame.Angles(0, rad(yaw), 0), function()
		K:color(C.woodL)
		for _, s in { -1, 1 } do
			K:box(s * 1.1, 0.9, -0.3, 0.3, 0.35, 6.4, { bottom = true })
			K:box(s * 1.1, -0.6, -3, 0.3, 1.6, 0.3)
			K:box(s * 1.1, -0.6, 1.6, 0.3, 1.6, 0.3)
		end
		K:color(col):box(0, 1.15, -1, 2.1, 0.4, 4.6, { bottom = true })
		K:at(CF(0, 1.3, 1.2) * CFrame.Angles(rad(-48), 0, 0), function()
			K:color(col):box(0, -0.2, 1.4, 2.1, 0.4, 3, { bottom = true })
			K:color(C.white):box(0, 0.2, 2.2, 1.7, 0.4, 1)
		end)
	end)
end
local function towel(K, x, z, yaw, c1, c2)
	K:at(CF(x, 0, z) * CFrame.Angles(0, rad(yaw), 0), function()
		K:color(c1):box(0, -0.4, 0, 3, 0.6, 6.4)
		for i = -1, 1 do
			flat(K, 0, 0.35, i * 2, 3, 0.7, c2)
		end
	end)
end
local function surfboard(K, x, y, z, yaw, lean, col, stripe, len)
	len = len or 9
	K:at(CF(x, y, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(lean), 0, 0), function()
		local prof = { { 0, 0 }, { 0.8, 0.4 }, { 1.15, len * 0.35 }, { 1, len * 0.7 }, { 0.5, len * 0.92 }, { 0, len }, { -0.5, len * 0.92 }, { -1, len * 0.7 }, { -1.15, len * 0.35 }, { -0.8, 0.4 } }
		K:color(col)
		exZ(K, prof, -0.17, 0.17)
		pan(K, "f", 0, len * 0.12, 0.36, len * 0.74, -0.17, 0.1, stripe)
		pan(K, "k", 0, len * 0.12, 0.36, len * 0.74, 0.17, 0.1, stripe)
	end)
end

def("BE_Umbrellas", 40, 30, 10, function(K)
	K:layer("trim")
	lounger(K, -15.6, -8, 6, C.teal)
	lounger(K, -10, -8.4, -4, C.teal)
	brolly(K, -12.8, -6.6, 9, 4.8, 4, 20)
	towel(K, 1.6, -8.6, -8, C.orange, C.white)
	towel(K, 6, -8, 6, C.blue, C.yellow)
	brolly(K, 3.9, -5, 8.6, 4.6, -8, 0)
	lounger(K, 14, 5.4, -6, C.orange)
	lounger(K, 8.6, 5, 8, C.orange)
	brolly(K, 11.4, 7.2, 9.2, 4.9, 5, 60)
	towel(K, -9.6, 7, 14, C.pink, C.white)
	towel(K, -5, 7.6, -4, C.green, C.white)
	brolly(K, -7.6, 10, 8.4, 4.4, -7, -20)
	K:layer("trim")
	-- cool boxes, bag, ball, sandcastle, boards
	K:color(C.blue):box(-12.8, -0.3, -10.6, 2.2, 1.7, 1.5)
	K:color(C.white):box(-12.8, 1.4, -10.6, 2.4, 0.4, 1.7, { bottom = true })
	K:color(C.red):box(11.3, -0.3, 3.4, 2, 1.6, 1.5)
	K:color(C.white):box(11.3, 1.3, 3.4, 2.2, 0.4, 1.7, { bottom = true })
	K:color(C.yellow):box(9.2, -0.3, -9.6, 1.8, 1.7, 1, { taper = { 0.8, 0.6 } })
	K:color(C.red):blob(-1.4, 0.95, 1.4, 1, 1, 1, 3, 0)
	local s = "#d9bd83"
	K:color(s):box(17, -0.4, -9, 4, 1.4, 4, { taper = 0.86 })
	K:box(17, 1, -9, 1.6, 1.4, 1.6, { taper = 0.85 })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			K:color(s):cyl(17 + a * 1.4, 0.8, -9 + b * 1.4, 0.6, 1.3, 6)
			K:color(sh(s, 0.12)):cyl(17 + a * 1.4, 2.1, -9 + b * 1.4, 0.75, 1, 6, { r2 = 0.05 })
		end
	end
	K:color(C.woodL):cyl(17, 2.4, -9, 0.1, 1.6, 4)
	K:tri(V(17, 4, -9), V(17, 3.2, -9), V(15.8, 3.6, -9), C.red)
	K:tri(V(15.8, 3.6, -8.98), V(17, 3.2, -8.98), V(17, 4, -8.98), C.red)
	surfboard(K, 1.6, -1, 11.6, 12, 7, C.white, C.red)
	surfboard(K, 4.6, -1, 11.9, -10, 6, C.yellow, C.teal, 8.4)
end, { "#d5453a", "#2f73bd", "#2e9f98", "#f0b429", "#e58bb0", "#ee8833" })

def("BE_Lifeguard", 14, 14, 18, function(K)
	K:layer("trim")
	local y = 5.6
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			K:color(C.woodL)
			beam(K, V(sx * 5.4, -3, sz * 4.6), V(sx * 4.6, y, sz * 3.8), 0.8, 0.8)
		end
		K:color(C.wood)
		beam(K, V(sx * 5.1, 0.6, -4.2), V(sx * 4.7, y - 0.6, 3.6), 0.4, 0.5, "fk")
		beam(K, V(sx * 5.1, 0.6, 4.2), V(sx * 4.7, y - 0.6, -3.6), 0.4, 0.5, "fk")
	end
	K:color(C.woodL):box(0, y - 0.5, -0.6, 12, 1.2, 11.6, { bottom = true, top = C.wood })
	-- hut: tinted boards, white corners, big front opening, flap propped open
	local fy, h = y + 0.7, 6.4
	K:layer("paint"):color("#ffffff"):box(0, fy, 1.4, 8, h, 6.4)
	K:layer("trim")
	for _, sx in { -1, 1 } do
		for _, z in { -1.8, 4.6 } do
			K:color(C.white):box(sx * 4, fy, z, 0.8, h, 0.8, { skip = "t" })
		end
	end
	pan(K, "f", 0, fy + 2, 6, 3.4, -1.8, 0.2, C.dark)
	K:color(C.white):box(0, fy + 1.6, -2.1, 6.8, 0.5, 1, { bottom = true })
	K:at(CF(0, fy + 5.6, -1.9) * CFrame.Angles(rad(12), 0, 0), function()
		K:color(C.white):box(0, 0, -1.4, 6.6, 0.3, 2.8, { bottom = true })
	end)
	for _, side in { "l", "r" } do
		pan(K, side, 1, fy + 2.4, 2.8, 2.6, if side == "l" then -4 else 4, 0.2, C.glass)
	end
	door(K, "k", 0, fy, 4.6, C.white, C.woodL, 3, 5.4)
	K:color(C.white):hip(0, fy + h, 1.2, 11, 3, 9.6, { ridge = 3, thick = 0.6 })
	K:layer("paint"):color("#ffffff"):hip(0, fy + h + 0.75, 1.2, 9, 2.6, 7.8, { ridge = 3, thick = 0.2 })
	K:layer("trim")
	rail(K, { V(-5.7, fy, 4.6), V(-5.7, fy, -6.1), V(5.7, fy, -6.1), V(5.7, fy, 4.6) }, 2.8, C.white, 5.6)
	K:color(C.white):box(0, fy + 0.5, -6.45, 9, 2, 0.3, { bottom = true })
	K:sign("LIFEGUARD", 0, fy + 1.5, -6.7, 8.6, 1.6, "f", { ink = "#d5453a" })
	-- ladder steps at the back
	for i = 0, 4 do
		K:color(C.woodL):box(0, 0.6 + i * 1.15, 6.7 - i * 0.32, 3.2, 0.35, 1, { bottom = true })
	end
	for _, s in { -1, 1 } do
		K:color(C.wood)
		beam(K, V(s * 1.8, -1, 7.1), V(s * 1.8, fy, 5.1), 0.4, 0.7)
	end
	-- life ring, flag, rescue board
	for i = 0, 7 do
		local a, b = i / 8 * 2 * pi, (i + 1) / 8 * 2 * pi
		K:color(if i % 2 == 0 then C.red else C.white)
		beam(K, V(4.5, fy + 3.4 + sin(a) * 1.1, 3.6 + cos(a) * 1.1), V(4.5, fy + 3.4 + sin(b) * 1.1, 3.6 + cos(b) * 1.1), 0.5, 0.5, "fk")
	end
	K:color(C.white):cyl(5, fy, -5.4, 0.15, 10.4, 5)
	local ft, fb = fy + 10, fy + 7.4
	for _, k in { 0, 1 } do
		local c = if k == 0 then C.red else C.yellow
		local y1, y0 = ft - k * 1.3, ft - (k + 1) * 1.3
		K:quad(V(4.8, y0, -5.4), V(1.2, y0, -5.4), V(1.2, y1, -5.4), V(4.8, y1, -5.4), c)
		K:quad(V(1.2, y0, -5.38), V(4.8, y0, -5.38), V(4.8, y1, -5.38), V(1.2, y1, -5.38), c)
	end
	surfboard(K, -7.2, -1, 1.5, 90, 7, C.red, C.white, 8)
end, { "#f0b429", "#2e9f98", "#2f73bd", "#ee8833", "#e58bb0" })

def("BE_Bar", 50, 36, 18, function(K)
	K:layer("trim"):color(C.wood):box(0, -4, 0, 50, 5, 36, { top = C.woodL })
	plankDeck(K, 0, 0, 49, 35, 1.15, 2.5, C.woodL, "#dcb888", true)
	K:color(C.woodL):box(0, -0.6, -19, 12, 1.1, 2.6)
	-- counter: bamboo front, thick top, on four sides with an opening at the back
	local function counter(x, z, w, d)
		K:color("#b98a4c"):box(x, 1, z, w, 3.6, d)
		K:color(C.woodL):box(x, 4.6, z, w + 1.2, 0.5, d + 1.2, { bottom = true })
	end
	counter(0, -4, 22, 2)
	counter(-10, 2, 2, 10)
	counter(10, 2, 2, 10)
	for i = 0, 10 do
		pan(K, "f", -10 + i * 2, 1.2, 1, 3.2, -5, 0.2, if i % 2 == 0 then C.teal else C.yellow)
	end
	for _, s in { -1, 1 } do
		for i = 0, 4 do
			pan(K, if s < 0 then "l" else "r", -1.8 + i * 2, 1.2, 1, 3.2, s * 11, 0.2, if i % 2 == 0 then C.yellow else C.teal)
		end
	end
	-- back bar with bottles
	K:color(C.wood):box(0, 1, 8, 16, 9, 2)
	for r = 0, 1 do
		K:color(C.woodD):box(0, 5 + r * 2.4, 6.6, 15, 0.3, 1.2, { bottom = true })
		for i = 0, 8 do
			K:color(({ C.red, C.green, C.yellow, C.blue, C.orange })[(i + r * 2) % 5 + 1]):box(-6.4 + i * 1.6, 5.3 + r * 2.4, 6.5, 0.6, 1.3 + (i % 3) * 0.2, 0.6, { taper = 0.6 })
		end
	end
	K:color(C.steel):box(-5, 5.1, -4, 1.6, 1.6, 1.2)
	K:color(C.orange):box(4, 5.1, -4, 1.4, 0.9, 1.4, { taper = 0.8 })
	-- posts and two-tier thatched roof
	for _, x in { -12.6, 12.6 } do
		for _, z in { -7.4, 9.4 } do
			K:color("#a57c50"):cyl(x, 0.6, z, 0.6, 10.4, 7, { noTop = true })
		end
	end
	local th, tl = "#c99c4f", "#dab265"
	K:color(th):hip(0, 10.4, 1, 33, 5.4, 25, { ridge = 13, thick = 1.4 })
	K:color(tl):hip(0, 14.4, 1, 20, 4, 14, { ridge = 7, thick = 1.2 })
	K:color("#a87d3a"):box(0, 19.1, 1, 8.6, 1.1, 1.8, { bottom = true })
	local function fringe(w, d, y)
		local n = math.floor(w / 3)
		for i = 0, n - 1 do
			local x = -w / 2 + w * (i + 0.5) / n
			local l = 1 + (i % 3) * 0.35
			K:tri(V(x - 1.4, y, 1 - d / 2), V(x + 1.4, y, 1 - d / 2), V(x, y - l, 1 - d / 2), sh(th, -0.12))
			K:tri(V(x + 1.4, y, 1 + d / 2), V(x - 1.4, y, 1 + d / 2), V(x, y - l, 1 + d / 2), sh(th, -0.12))
		end
	end
	fringe(32.6, 24.8, 10.6)
	-- sign on the front of the roof
	K:color(C.teal):box(0, 11, -12.4, 24, 4, 0.8, { bottom = true })
	for _, s in { -1, 1 } do
		K:color(C.woodD):box(s * 9, 10, -11.8, 0.6, 5, 0.6, { bottom = true })
	end
	K:sign("SALTY PALM BAR", 0, 13, -13, 23, 3.2, "f", { ink = "#fff3cf", glow = true })
	-- stools
	local function stool(x, z)
		K:color(C.woodD):cyl(x, 1, z, 0.7, 2.3, 6, { r2 = 0.35, noTop = true })
		K:color(C.orange):cyl(x, 3.3, z, 1, 0.5, 8, { bottom = true })
	end
	for i = 0, 5 do
		stool(-8.5 + i * 3.4, -7.4)
	end
	for i = 0, 2 do
		stool(-13.2, -1 + i * 3.2)
		stool(13.2, -1 + i * 3.2)
	end
	-- tables under umbrellas, string lights, boards, palms
	for _, s in { -1, 1 } do
		local x = s * 20
		for i, z in { -9, 7 } do
			K:color(C.white):cyl(x, 1, z, 0.3, 2.6, 6, { noTop = true })
			K:color(C.woodL):cyl(x, 3.6, z, 1.9, 0.4, 8, { bottom = true })
			K:at(CF(0, 1.1, 0), function()
				chair(K, x, z - 3.2, 180, C.teal)
				chair(K, x, z + 3.2, 0, C.teal)
			end)
			K:color(C.woodL):cyl(x, 4, z, 0.2, 5.4, 5, { noTop = true })
			parasol(K, x, 8.2, z, 4, 1.7, if i == 1 then C.orange else C.yellow, C.white)
		end
		K:color("#a57c50"):cyl(s * 23.6, 1, -16.6, 0.35, 10, 5)
		K:color(C.dark)
		local a, b = V(s * 23.6, 10.8, -16.6), V(s * 16, 10.8, -11)
		local m = (a + b) / 2 - V(0, 1.6, 0)
		beam(K, a, m, 0.14, 0.14, "fk")
		beam(K, m, b, 0.14, 0.14, "fk")
		K:layer("night"):color("#ffe08a")
		for i = 0, 4 do
			local t = i / 4
			local p = if t < 0.5 then a:Lerp(m, t * 2) else m:Lerp(b, t * 2 - 1)
			K:box(p.X, p.Y - 0.8, p.Z, 0.5, 0.7, 0.5, { bottom = true })
		end
		for i = 0, 2 do
			K:box(s * (4 + i * 4), 8.8, -10.6, 0.7, 0.9, 0.7, { bottom = true })
			K:layer("trim"):color(C.dark):box(s * (4 + i * 4), 9.7, -10.6, 0.12, 1, 0.12)
			K:layer("night"):color("#ffe08a")
		end
		K:layer("trim")
	end
	surfboard(K, -14.6, 1, 14.4, 4, 5, C.red, C.white, 9)
	surfboard(K, -11.6, 1, 14.4, -5, 5, C.blue, C.yellow, 8.4)
	K:color(C.woodL):box(-13, 1, 15.8, 8, 5, 0.6)
	palm(K, 18.4, 1, 13.4, 17, 7.5, 1)
	palm(K, -20.6, 1, 13.4, 15, 7, 2)
	for _, p in { { 18.4, 13.4 }, { -20.6, 13.4 } } do
		K:color(C.teal):cyl(p[1], 1, p[2], 1.8, 1.8, 8, { r2 = 2.1, top = C.soil })
	end
	K:color("#a57c50"):cyl(11, 1, 14, 1.7, 3.2, 9)
	K:color(C.dark):cyl(11, 2.2, 14, 1.8, 0.4, 9, { bottom = true })
end)

def("BE_Cabins", 60, 16, 12, function(K)
	K:layer("trim"):color(C.wood):box(0, -4, 0, 60, 4.8, 16, { top = C.woodL })
	plankDeck(K, 0, -5.4, 59, 4.6, 0.95, 2, C.woodL, "#dcb888", true)
	local cols = { C.red, C.blue, C.yellow, C.teal, C.orange, C.navy, C.pink }
	for i = 1, 7 do
		local x = -25.2 + (i - 1) * 8.4
		local c, w = cols[i], "#f5f0e4"
		K:color(w):box(x, 0.8, 1.6, 6.8, 7, 9)
		-- stripes on every wall
		for k = 0, 3 do
			local u = -2.55 + k * 1.7
			if k == 0 or k == 3 then
				pan(K, "f", x + u, 0.8, 0.85, 7, -2.9, 0.2, c)
			end
			pan(K, "k", x + u, 0.8, 0.85, 7, 6.1, 0.2, c)
		end
		for k = 0, 4 do
			pan(K, "l", -2 + k * 1.8, 0.8, 0.9, 7, x - 3.4, 0.2, c)
			pan(K, "r", -2 + k * 1.8, 0.8, 0.9, 7, x + 3.4, 0.2, c)
		end
		K:color(sh(c, -0.06)):gable(x, 7.8, 1.4, 11.4, 3.2, 8, { yaw = 90, thick = 0.6, soffit = sh(c, -0.3), gable = w, inset = 1 })
		-- door with vent slats, knob, step, number disc
		door(K, "f", x, 0.9, -2.9, c, C.white, 3.2, 5.8)
		K:at(CF(x, 8.9, -3.5) * CFrame.Angles(-pi / 2, 0, 0), function()
			disc(K, 0, 0, 0, 0.8, 8, C.white)
		end)
		K:sign(tostring(i), x, 8.9, -3.7, 1.2, 1.2, "f", { ink = "#24395e" })
		if i < 7 then
			if i % 2 == 0 then
				surfboard(K, x + 4.2, 0.8, -1.6, 0, 6, C.white, cols[i + 1], 7)
			else
				K:color(C.concM):cyl(x + 4.2, 0.8, -2.6, 0.75, 1.4, 7, { r2 = 0.95, top = C.soil })
				K:color(C.leaf):blob(x + 4.2, 3, -2.6, 1, 1.2, 1, i, 0.14)
			end
		end
	end
	for i = 0, 2 do
		K:color(C.woodL):box(-20 + i * 20, -0.6, -8.7, 7, 0.9, 1.6)
	end
end)

--@@END
end
