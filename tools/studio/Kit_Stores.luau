-- Kit_Stores: buildings you can walk into, furnished inside: gun store, clothing store, barbershop, safehouse.
--   local S = require(...Kit_Stores:Clone())   S.build(name, MK) -> K   (then K:preview(cf) or K:finish())
-- BuildStores places them and hangs real guns, armor, lamps and the parts players use.
-- Layer "clear" is see-through glass. Floors are at y = FLOOR; the door is always in the middle of the front (-Z).
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local T = {}
T.FLOOR = 0.5

-- What fn draws in "trim" becomes a mesh of its own called `name`, so that it can glow when a player walks up to it.
local function own(K, name, fn)
	local layer = K.layer
	K.layer = function(self, n)
		return layer(self, if n == "trim" then name else n)
	end
	fn()
	K.layer = nil
end

local function paint(K, layer, col, x, y, z, w, h, d, o)
	K:layer(layer):color(col):box(x, y, z, w, h, d, o)
end

-- A wall along X at z with openings { x0, x1, y0, y1 } (sorted by x, not overlapping).
local function wall(K, layer, col, x0, x1, z, thick, y0, y1, holes)
	local at = x0
	for _, h in holes or {} do
		if h[1] > at then
			paint(K, layer, col, (at + h[1]) / 2, y0, z, h[1] - at, y1 - y0, thick)
		end
		if h[3] > y0 then
			paint(K, layer, col, (h[1] + h[2]) / 2, y0, z, h[2] - h[1], h[3] - y0, thick)
		end
		if h[4] < y1 then
			paint(K, layer, col, (h[1] + h[2]) / 2, h[4], z, h[2] - h[1], y1 - h[4], thick, { bottom = true })
		end
		at = h[2]
	end
	if at < x1 then
		paint(K, layer, col, (at + x1) / 2, y0, z, x1 - at, y1 - y0, thick)
	end
end

-- The empty shop: slab, four walls, roof, windows and an open double door.
-- o: w, d, h, out = outside colour, inside, floor, frame, base, holes = windows in the front, door = half width,
--    bare = openings with nothing in them (the safehouse: BuildSafeDoors hangs real doors and glass)
local function shell(K, o)
	local w, d, h = o.w, o.d, o.h
	local F = T.FLOOR
	paint(K, "trim", o.base or "#6b6f78", 0, 0, 0, w + 1.6, F - 0.02, d + 1.6)
	paint(K, "floor", o.floor, 0, 0.1, 0, w - 1, F - 0.1, d - 1)
	local holes = { table.unpack(o.holes or {}) }
	table.insert(holes, { -o.door, o.door, 0, 10.6 })
	table.sort(holes, function(a, b)
		return a[1] < b[1]
	end)
	local front, backz = -d / 2 + 0.35, d / 2 - 0.35
	wall(K, "paint", o.out, -w / 2, w / 2, front, 0.7, 0, h, holes)
	wall(K, "inside", o.inside, -w / 2 + 0.7, w / 2 - 0.7, front + 0.6, 0.5, F, h, holes)
	paint(K, "paint", o.out, 0, 0, backz, w, h, 0.7)
	paint(K, "inside", o.inside, 0, F, backz - 0.6, w - 1.4, h - F, 0.5)
	for _, s in { -1, 1 } do
		paint(K, "paint", o.out, s * (w / 2 - 0.35), 0, 0, 0.7, h, d - 1.4)
		paint(K, "inside", o.inside, s * (w / 2 - 0.95), F, 0, 0.5, h - F, d - 1.9)
	end
	-- reveals of the openings, panes and bars
	for _, a in holes do
		local cx, ww, hh = (a[1] + a[2]) / 2, a[2] - a[1], a[4] - a[3]
		local isDoor = a[3] == 0
		paint(K, "trim", o.frame, a[1] + 0.2, math.max(a[3], F), front + 0.2, 0.4, a[4] - math.max(a[3], F), 1.5)
		paint(K, "trim", o.frame, a[2] - 0.2, math.max(a[3], F), front + 0.2, 0.4, a[4] - math.max(a[3], F), 1.5)
		paint(K, "trim", o.frame, cx, a[4] - 0.4, front + 0.2, ww, 0.4, 1.5, { bottom = true })
		if not isDoor then
			paint(K, "trim", o.frame, cx, a[3], front + 0.2, ww, 0.4, 1.7)
			if not o.bare then
				paint(K, "clear", "#bfe2f2", cx, a[3] + 0.4, front, ww - 0.8, hh - 0.8, 0.12)
			end
			local n = math.max(1, math.floor(ww / 7 + 0.5))
			for i = 1, n - 1 do
				paint(K, "trim", o.frame, a[1] + ww * i / n, a[3] + 0.4, front, 0.3, hh - 0.8, 0.3)
			end
		else
			-- leaves standing open against the inside
			for _, s in if o.bare then {} else { -1, 1 } do
				K:at(CF(s * (o.door - 0.4), 0, front + 0.8) * ANG(0, rad(s * -78), 0), function()
					local lw = o.door - 0.6
					paint(K, "trim", o.frame, -s * lw / 2, F + 0.1, 0, lw, 0.9, 0.3)
					paint(K, "trim", o.frame, -s * lw / 2, 9.4, 0, lw, 0.6, 0.3, { bottom = true })
					paint(K, "trim", o.frame, -s * 0.2, F + 0.1, 0, 0.4, 9.4, 0.3)
					paint(K, "trim", o.frame, -s * (lw - 0.2), F + 0.1, 0, 0.4, 9.4, 0.3)
					paint(K, "clear", "#bfe2f2", -s * lw / 2, F + 1, 0, lw - 0.8, 8.2, 0.1)
					paint(K, "trim", "#d8dbe0", -s * (lw - 0.9), 4, -0.3, 0.25, 2.6, 0.25, { bottom = true })
				end)
			end
			paint(K, "trim", "#3c4048", cx, F, front - 2.4, ww - 1, 0.06, 3) -- mat outside
		end
	end
	-- roof: ceiling, slab, parapet, kit on it
	paint(K, "inside", o.ceiling or "#d9dadd", 0, h - 0.5, 0, w - 1.4, 0.5, d - 1.4, { bottom = true })
	paint(K, "paint", o.roof or "#8b8f98", 0, h, 0, w, 0.6, d)
	for _, b in { { 0, front, w, 0.9 }, { 0, backz, w, 0.9 } } do
		paint(K, "trim", o.cap or o.frame, b[1], h + 0.4, b[2], b[3] + 0.6, 1.8, b[4])
	end
	for _, s in { -1, 1 } do
		paint(K, "trim", o.cap or o.frame, s * (w / 2 - 0.35), h + 0.4, 0, 0.9, 1.8, d - 1)
	end
	paint(K, "trim", "#c3c7ce", w * 0.22, h + 0.6, d * 0.18, 8, 4, 6, { top = "#9da3ad" })
	K:color("#4b505a"):cyl(w * 0.22, h + 4.6, d * 0.18, 2.2, 0.4, 14)
	paint(K, "trim", "#b4b9c2", -w * 0.28, h + 0.6, d * 0.2, 4, 3, 4)
	K:color("#9399a4"):cyl(-w * 0.05, h + 0.6, d * 0.3, 0.6, 3.4, 10)
	-- skirting
	for _, s in { -1, 1 } do
		paint(K, "trim", o.skirt or o.frame, s * (w / 2 - 1.3), F, 0, 0.2, 0.8, d - 2.4)
	end
	paint(K, "trim", o.skirt or o.frame, 0, F, backz - 0.95, w - 2.6, 0.8, 0.2)
end

local function lampStrip(K, x, y, z, l, col, alongZ)
	paint(K, "trim", "#5a5e68", x, y, z, if alongZ then 1 else l, 0.35, if alongZ then l else 1, { bottom = true })
	paint(K, "neon", col, x, y - 0.14, z, if alongZ then 0.6 else l - 0.6, 0.14, if alongZ then l - 0.6 else 0.6, { bottom = true })
end

local function till(K, x, y, z)
	paint(K, "trim", "#2d3038", x, y, z, 1.7, 0.5, 1.5)
	K:at(CF(x, y + 0.5, z) * ANG(rad(-18), 0, 0), function()
		paint(K, "trim", "#23262d", 0, 0, 0.2, 1.6, 1.2, 0.25)
		paint(K, "neon", "#1c5f86", 0, 0.15, 0.36, 1.35, 0.9, 0.06)
	end)
	paint(K, "trim", "#e9e9ec", x + 1.3, y, z + 0.2, 0.6, 0.35, 0.8)
end

local function plant(K, x, z, s)
	local F = T.FLOOR
	K:layer("trim"):color("#d8d2c4"):cyl(x, F, z, 0.9 * s, 1.5 * s, 10, { r2 = 1.1 * s })
	K:color("#4a3627"):cyl(x, F + 1.4 * s, z, 0.95 * s, 0.12, 10)
	for i = 0, 8 do
		local a = i * 2.4
		local lean = 0.35 + (i % 3) * 0.22
		K:color(if i % 2 == 0 then "#3f8a42" else "#58a552")
		K:at(CF(x, F + 1.4 * s, z) * ANG(0, a, 0) * ANG(rad(lean * 60), 0, 0), function()
			local l = (2.6 + (i % 4) * 0.5) * s
			K:quad(V(-0.32 * s, l * 0.45, 0), V(0, 0, 0), V(0.32 * s, l * 0.45, 0), V(0, l, 0.35 * s))
			K:quad(V(0, l, 0.35 * s), V(0.32 * s, l * 0.45, 0), V(0, 0, 0), V(-0.32 * s, l * 0.45, 0))
		end)
	end
end

local function curtainBooth(K, x, z, yaw, col, col2)
	-- a booth 6 wide, 5 deep, open to local -Z with the curtain drawn aside, mirror on its back
	local F = T.FLOOR
	own(K, "closet", function() K:at(CF(x, 0, z) * ANG(0, rad(yaw), 0), function()
		for _, s in { -1, 1 } do
			paint(K, "trim", "#e6e2da", s * 3, F, 0, 0.35, 9.4, 5)
		end
		paint(K, "trim", "#d8d3c8", 0, F, 2.35, 5.7, 9.4, 0.3)
		paint(K, "trim", "#b8894e", 0, F + 9.4, 0, 6.6, 0.5, 5.4, { bottom = true })
		paint(K, "trim", "#b8894e", 0, F + 1.2, 2.1, 3.6, 7.2, 0.15)
		paint(K, "mirror", "#dfeaf2", 0, F + 1.5, 2, 3.1, 6.6, 0.08)
		K:layer("trim"):color("#c9ccd2"):wheel(0, F + 9, -2.2, 0.12, 5.8, 8)
		for i = 0, 7 do
			paint(K, "trim", if i % 2 == 0 then col else col2, -2.75 + i * 0.32, F + 0.3, -2.2 + (i % 2) * 0.16, 0.34, 8.6, 0.3)
		end
		paint(K, "trim", "#8c6239", 1.7, F, 1.3, 1.8, 1.5, 1.4)
		paint(K, "neon", "#ffe9c4", 0, F + 9.2, 0.6, 3, 0.15, 0.5, { bottom = true })
	end) end)
end

-- GUN STORE ----------------------------------------------------------------------------------------------------------
local function bullet(K, x, y, z, r, h)
	K:layer("trim"):color("#c9962e"):cyl(x, y, z, r, h * 0.62, 14)
	K:color("#9d7420"):cyl(x, y, z, r * 1.14, h * 0.05, 14)
	K:color("#e3b552"):cyl(x, y + h * 0.62, z, r, h * 0.04, 14, { r2 = r * 0.88 })
	K:color("#b06a3a"):cyl(x, y + h * 0.66, z, r * 0.86, h * 0.16, 14, { r2 = r * 0.72 })
	K:color("#b9733f"):cyl(x, y + h * 0.82, z, r * 0.72, h * 0.18, 14, { r2 = 0.12 })
end
local function ammoShelf(K, x, z, l, yaw, seed)
	local rng = Random.new(seed)
	local F = T.FLOOR
	local COL = { "#b8432f", "#d08a2c", "#3f6b45", "#2f5d86", "#d9c27a", "#6b2f3a", "#4d5736" }
	K:at(CF(x, 0, z) * ANG(0, rad(yaw), 0), function()
		paint(K, "trim", "#3b3e46", 0, F, 0.95, l, 7.4, 0.2)
		for _, s in { -1, 1 } do
			paint(K, "trim", "#3b3e46", s * (l / 2 - 0.1), F, 0, 0.2, 7.4, 2)
		end
		for r = 0, 3 do
			local y = F + 0.3 + r * 1.8
			paint(K, "trim", "#565b66", 0, y, 0, l - 0.3, 0.16, 1.9, { bottom = true })
			local at = -l / 2 + 0.3
			while at < l / 2 - 1 do
				local w = rng:NextNumber(0.7, 1.3)
				local n = rng:NextInteger(1, 3)
				if at + w > l / 2 - 0.2 then
					break
				end
				for k = 0, n - 1 do
					local c = COL[rng:NextInteger(1, #COL)]
					paint(K, "trim", c, at + w / 2, y + 0.16 + k * 0.45, -0.1, w - 0.08, 0.43, 1.2)
					paint(K, "trim", "#efe9d8", at + w / 2, y + 0.24 + k * 0.45, -0.72, w - 0.4, 0.2, 0.04)
				end
				at += w + 0.06
			end
		end
	end)
end

function T.SV_GunStore(MK)
	local K = MK.new("SV_GunStore")
	local W, D, H, F = 62, 44, 16, T.FLOOR
	K:size(70, 50, 34)
	shell(K, { w = W, d = D, h = H, out = "#3f5540", inside = "#8a7d68", floor = "#6b5236", frame = "#23262b", base = "#5f636c", cap = "#23262b", ceiling = "#4a4640", door = 4.6, holes = { { -26, -9, 3, 11 }, { 9, 26, 3, 11 } } })
	-- corrugated front and corners
	for i = 0, 40 do
		local x = -W / 2 + 0.8 + i * 1.5
		paint(K, "paint", if i % 2 == 0 then "#4d674e" else "#354936", x, 11.8, -D / 2 - 0.1, 0.8, H - 11.9, 0.25)
	end
	for _, s in { -1, 1 } do
		for i = 0, 28 do
			paint(K, "paint", if i % 2 == 0 then "#4d674e" else "#354936", s * (W / 2 + 0.1), 3, -D / 2 + 1 + i * 1.5, 0.25, H - 3.1, 0.8)
		end
		paint(K, "trim", "#5f636c", s * (W / 2 + 0.15), 0, 0, 0.5, 3, D + 0.6)
		paint(K, "trim", "#5f636c", s * (W / 2 - 1.5), 0, -D / 2 - 0.15, 3.6, 11, 0.6)
	end
	-- security bars on the windows
	for _, s in { -1, 1 } do
		for i = 0, 9 do
			paint(K, "trim", "#15171a", s * (9.8 + i * 1.71), 3.4, -D / 2 - 0.25, 0.16, 7.2, 0.16)
		end
		for _, y in { 5.4, 8.6 } do
			paint(K, "trim", "#15171a", s * 17.5, y, -D / 2 - 0.25, 16.4, 0.16, 0.16, { bottom = true })
		end
	end
	-- sign: board, target, giant bullets on the roof
	paint(K, "trim", "#1d1f24", 0, 11.6, -D / 2 - 0.7, 40, 5.6, 1, { bottom = true })
	for _, y in { 11.45, 17.1 } do
		paint(K, "neon", "#f0680f", 0, y, -D / 2 - 1.1, 40.6, 0.25, 0.3, { bottom = true })
	end
	K:sign("BULLET BARN", 3.4, 14.4, -D / 2 - 1.25, 30, 4.4, "f", { ink = "#ffb04a", glow = true, font = "Bangers" })
	K:at(CF(-16.6, 14.4, -D / 2 - 1.3) * ANG(0, rad(90), 0), function()
		for i, c in { "#d8372c", "#f2efe6", "#d8372c", "#f2efe6", "#d8372c" } do
			K:layer("trim"):color(c):wheel(0.0 + i * 0.08, 0, 0, 2.5 - i * 0.44, 0.3, 20)
		end
	end)
	for i, x in { -23, -18.6, -14.2 } do
		bullet(K, x, H + 0.6, -D / 2 + 6, 1.9, 12.5 + (i % 2) * 1.5)
	end
	-- lamps over the front, crates and barrels outside
	for _, x in { -22, -11, 11, 22 } do
		paint(K, "trim", "#23262b", x, 12.4, -D / 2 - 1.6, 0.25, 0.25, 2.6, { bottom = true })
		K:layer("trim"):color("#23262b"):cyl(x, 11.4, -D / 2 - 2.8, 0.9, 0.9, 10, { r2 = 0.3, bottom = true })
		K:layer("neon"):color("#ffd9a0"):cyl(x, 11.3, -D / 2 - 2.8, 0.55, 0.12, 10, { bottom = true })
	end
	for _, b in { { 28.4, -24.6, 3, 0 }, { 25, -24.4, 2.4, 14 }, { 28, -24.6, 2.2, 8, 3 } } do
		local y = b[5] or 0
		K:at(CF(b[1], y, b[2]) * ANG(0, rad(b[4]), 0), function()
			paint(K, "trim", "#6d7348", 0, 0, 0, b[3], b[3], b[3] * 0.8)
			paint(K, "trim", "#4f5434", 0, b[3] * 0.44, 0, b[3] + 0.1, 0.25, b[3] * 0.8 + 0.1)
		end)
	end
	K:layer("trim"):color("#8d3a2c"):cyl(-28, 0, -24.5, 1.4, 3.8, 14)
	K:color("#6f2c21"):cyl(-28, 1.2, -24.5, 1.48, 0.2, 14)
	K:cyl(-28, 2.6, -24.5, 1.48, 0.2, 14)

	-- INSIDE. planks
	for i = 0, 19 do
		paint(K, "trim", if i % 2 == 0 then "#765a3b" else "#5f482f", 0, F, -D / 2 + 2 + i * 2.1, W - 2.4, 0.03, 2.02)
	end
	-- back wall: pegboard in a frame, guns are hung by BuildStores
	local back = D / 2 - 1.25
	paint(K, "trim", "#2b2622", -1, 3.6, back, 42, 10.6, 0.3)
	paint(K, "trim", "#b8a37e", -1, 4, back - 0.18, 41, 9.8, 0.2)
	for r = 0, 9 do
		for i = 0, 26 do
			paint(K, "trim", "#8f7c5b", -20.5 + i * 1.5, 4.5 + r, back - 0.3, 0.14, 0.14, 0.06)
		end
	end
	paint(K, "neon", "#ff8a2a", -1, 14.4, back - 0.3, 42, 0.18, 0.2)
	-- cabinet under it
	paint(K, "trim", "#3a2c20", -1, F, back - 1.2, 42, 2.7, 2.2)
	for i = 0, 6 do
		paint(K, "trim", "#4d3a29", -19 + i * 6, F + 0.3, back - 2.36, 5.4, 2.1, 0.12)
		paint(K, "trim", "#c9a24a", -19 + i * 6, F + 1.4, back - 2.45, 1, 0.16, 0.1)
	end
	-- the long counter: wood ends, glass display
	local cz = 11.4
	own(K, "counter", function()
	paint(K, "trim", "#3a2c20", -1, F, cz + 0.4, 36, 1.4, 2.6)
	paint(K, "trim", "#c8a24a", -1, F + 1.4, cz, 36.2, 0.12, 3.4)
	paint(K, "trim", "#e8e2d4", -1, F + 1.52, cz, 35.4, 0.06, 3)
	paint(K, "clear", "#cfe8f2", -1, F + 1.58, cz - 1.6, 35.8, 1.7, 0.1)
	paint(K, "clear", "#cfe8f2", -1, F + 3.2, cz, 35.8, 0.12, 3.3, { bottom = true })
	paint(K, "trim", "#3a2c20", -1, F + 1.5, cz + 1.6, 36, 1.8, 0.2)
	for i = 0, 4 do
		paint(K, "trim", "#3a2c20", -19 + i * 9, F + 1.4, cz, 0.35, 1.9, 3.4)
	end
	paint(K, "neon", "#ffe2b0", -1, F + 3.02, cz + 1.3, 35, 0.12, 0.15, { bottom = true })
	end)
	till(K, 12, F + 3.32, cz + 0.3)
	-- cleaning mat and a stripped slide on the counter
	paint(K, "trim", "#2f5d46", -10, F + 3.32, cz, 4.6, 0.06, 2.2)
	-- left wall: ammo shelves and a rifle rack
	ammoShelf(K, -W / 2 + 2.4, -9, 13, -90, 4)
	paint(K, "trim", "#3a2c20", -W / 2 + 1.7, F, 5.6, 0.8, 1.2, 14)
	paint(K, "trim", "#3a2c20", -W / 2 + 1.6, F + 5.4, 5.6, 0.6, 0.6, 14)
	for i = 0, 6 do
		paint(K, "trim", "#5a4431", -W / 2 + 2, F + 5.4, -0.8 + i * 2.1, 0.8, 0.6, 0.3)
	end
	-- armory: steel lockers in the left back corner behind a mesh door standing open
	own(K, "armory", function() for i = 0, 2 do
		local x = -W / 2 + 3.2 + i * 2.9
		paint(K, "trim", "#56667a", x, F, back - 1.4, 2.8, 9.2, 2.6)
		paint(K, "trim", "#6b7d93", x, F + 0.3, back - 2.76, 2.5, 8.6, 0.12)
		for k = 0, 3 do
			paint(K, "trim", "#3f4c5c", x, F + 7.2 + k * 0.35, back - 2.86, 1.6, 0.14, 0.05)
		end
		paint(K, "trim", "#d9dde3", x + 0.9, F + 4.4, back - 2.92, 0.2, 0.9, 0.14)
		paint(K, "neon", "#5ec8ff", x - 0.8, F + 8.4, back - 2.86, 0.3, 0.3, 0.08)
	end end)
	paint(K, "trim", "#1d2630", -W / 2 + 6.1, F + 9.4, back - 1.6, 9, 1.8, 0.4)
	K:sign("ARMORY", -W / 2 + 6.1, F + 10.3, back - 1.85, 8, 1.5, "f", { ink = "#7cd4ff", glow = true, font = "Michroma" })
	-- changing booth, right back corner
	curtainBooth(K, W / 2 - 4.6, back - 2.7, 0, "#8c3a2c", "#74301f")
	paint(K, "trim", "#2a1d15", W / 2 - 4.6, F + 10.2, back - 2.4, 6.4, 1.7, 0.4)
	K:sign("CLOSET", W / 2 - 4.6, F + 11, back - 2.65, 5.8, 1.4, "f", { ink = "#ffcf86", glow = true, font = "Michroma" })
	-- right wall: a stage for the armor dummies
	paint(K, "trim", "#2b2e35", W / 2 - 4, F, -4.6, 5, 0.9, 18)
	paint(K, "neon", "#ff8a2a", W / 2 - 6.55, F + 0.6, -4.6, 0.12, 0.2, 18)
	paint(K, "trim", "#4a4f5a", W / 2 - 1.5, F + 1, -4.6, 0.3, 11, 17.4)
	-- middle: two low islands of crates and boxes
	for _, s in { -1, 1 } do
		paint(K, "trim", "#5a4431", s * 11.5, F, -5.6, 9, 2.6, 4.4)
		paint(K, "trim", "#7b5f45", s * 11.5, F + 2.6, -5.6, 9.4, 0.25, 4.8)
		for i = 0, 5 do
			local c = ({ "#6d7348", "#b8432f", "#2f5d86", "#d08a2c", "#4d5736", "#8a8f99" })[i + 1]
			paint(K, "trim", c, s * 11.5 - 3.4 + (i % 3) * 3.2, F + 2.85, -6.9 + math.floor(i / 3) * 2.4, 2.4, 1 + (i % 2) * 0.5, 1.6)
			paint(K, "trim", "#efe9d8", s * 11.5 - 3.4 + (i % 3) * 3.2, F + 3.1, -7.72 + math.floor(i / 3) * 2.4, 1.6, 0.4, 0.04)
		end
	end
	-- paper targets on the front wall, a rug, ceiling beams and lamps
	for _, x in { -28.6, 28.6 } do
		paint(K, "trim", "#efe9d8", x, 4, -D / 2 + 1.36, 2.6, 4, 0.06)
		K:layer("trim"):color("#23262b"):cyl(x, 7, -D / 2 + 1.4, 0.45, 0.02, 10)
		paint(K, "trim", "#23262b", x, 5, -D / 2 + 1.42, 1.3, 1.9, 0.05)
		paint(K, "trim", "#23262b", x, 6.9, -D / 2 + 1.42, 0.6, 0.6, 0.05)
	end
	paint(K, "trim", "#7a2f25", 0, F + 0.03, -11, 10, 0.05, 14)
	paint(K, "trim", "#c9a24a", 0, F + 0.05, -11, 9, 0.05, 13)
	paint(K, "trim", "#7a2f25", 0, F + 0.07, -11, 8.6, 0.05, 12.6)
	for i = -2, 2 do
		paint(K, "trim", "#33291f", 0, H - 1.5, i * 8.4, W - 2.4, 1, 0.9, { bottom = true })
	end
	for _, z in { -10, 3 } do
		for _, x in { -18, 0, 18 } do
			lampStrip(K, x, H - 2.6, z, 9, "#ffdca8")
			paint(K, "trim", "#33291f", x - 3, H - 2.3, z, 0.1, 1.2, 0.1)
			paint(K, "trim", "#33291f", x + 3, H - 2.3, z, 0.1, 1.2, 0.1)
		end
	end
	return K
end

-- CLOTHING STORE -----------------------------------------------------------------------------------------------------
local CLOTH = { "#e0533f", "#f2b33d", "#3f8fd2", "#2f3540", "#f3efe6", "#6bbf8a", "#b06bd0", "#e88fb4", "#41506e", "#c9a27a" }
local function rail(K, x, z, yaw, l, seed)
	local rng = Random.new(seed)
	local F = T.FLOOR
	K:at(CF(x, 0, z) * ANG(0, rad(yaw), 0), function()
		for _, s in { -1, 1 } do
			paint(K, "trim", "#c9ccd2", s * l / 2, F, 0, 0.16, 5.4, 0.16)
			paint(K, "trim", "#c9ccd2", s * l / 2, F, 0, 0.2, 0.16, 2.6)
		end
		K:layer("trim"):color("#c9ccd2"):wheel(0, F + 5.4, 0, 0.09, l, 8)
		local at, col = -l / 2 + 0.5, CLOTH[rng:NextInteger(1, #CLOTH)]
		while at < l / 2 - 0.4 do
			if rng:NextNumber() < 0.35 then
				col = CLOTH[rng:NextInteger(1, #CLOTH)]
			end
			local h = rng:NextNumber(2.6, 3.3)
			paint(K, "trim", col, at, F + 5.1 - h, 0, 0.24, h, 1.7, { taper = { 1, 0.8 }, bottom = true })
			paint(K, "trim", col, at, F + 4.1, 0, 0.24, 0.9, 2.5, { taper = { 1, 0.6 }, bottom = true })
			at += 0.36
		end
	end)
end
local function mannequin(K, x, y, z, yaw, top, bottom, hat)
	K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
		local S = "#ece7dd"
		K:layer("trim"):color("#3b3e46"):cyl(0, 0, 0, 1.3, 0.2, 16)
		for _, s in { -1, 1 } do
			paint(K, "trim", bottom, s * 0.5, 0.2, 0, 0.94, 2, 0.95)
			paint(K, "trim", "#f3efe6", s * 0.5, 0.2, -0.1, 0.98, 0.4, 1.15)
			K:at(CF(s * 1.46, 4.1, 0) * ANG(0, 0, rad(s * 7)), function()
				paint(K, "trim", top, 0, -0.95, 0, 0.9, 0.95, 0.95)
				paint(K, "trim", S, 0, -1.9, 0, 0.86, 0.95, 0.9, { bottom = true })
			end)
		end
		paint(K, "trim", top, 0, 2.2, 0, 2, 2, 1)
		K:color(S):cyl(0, 4.2, 0, 0.3, 0.2, 10)
		K:color(S):cyl(0, 4.35, 0, 0.58, 1.1, 16)
		if hat then
			K:color(hat):cyl(0, 5.2, 0, 0.66, 0.5, 16, { r2 = 0.5 })
			paint(K, "trim", hat, 0, 5.2, -0.75, 1, 0.12, 0.8)
		end
	end)
end
function T.SV_Clothes(MK)
	local K = MK.new("SV_Clothes")
	local W, D, H, F = 60, 44, 16, T.FLOOR
	K:size(66, 52, 24)
	shell(K, { w = W, d = D, h = H, out = "#f1ede4", inside = "#f0ebe1", floor = "#c9a777", frame = "#1f2228", base = "#a9adb5", cap = "#1f2228", ceiling = "#efece6", door = 4.6, holes = { { -27, -7.5, 1.4, 11.4 }, { 7.5, 27, 1.4, 11.4 } } })
	-- front: black band with a pink line, striped awning
	paint(K, "trim", "#1f2228", 0, 12, -D / 2 - 0.4, W + 0.6, 4.6, 0.9, { bottom = true })
	paint(K, "neon", "#ff5fc0", 0, 12, -D / 2 - 0.95, W + 0.6, 0.22, 0.2, { bottom = true })
	K:sign("THREADLINE", 0, 14.4, -D / 2 - 1, 32, 3.6, "f", { ink = "#ffffff", glow = true, font = "Michroma" })
	for i = 0, 18 do
		for _, s in { -1, 1 } do
			local x = s * (17.25) - 9.5 + i * 1.02
			K:layer("trim"):color(if i % 2 == 0 then "#e26aa8" else "#fbf3f5")
			K:quad(V(x + 1.02, 9.9, -D / 2 - 3.8), V(x, 9.9, -D / 2 - 3.8), V(x, 11.7, -D / 2 - 0.5), V(x + 1.02, 11.7, -D / 2 - 0.5))
			K:quad(V(x + 1.02, 11.6, -D / 2 - 0.5), V(x, 11.6, -D / 2 - 0.5), V(x, 9.8, -D / 2 - 3.8), V(x + 1.02, 9.8, -D / 2 - 3.8))
			K:quad(V(x + 1.02, 9.2, -D / 2 - 3.82), V(x, 9.2, -D / 2 - 3.82), V(x, 9.9, -D / 2 - 3.82), V(x + 1.02, 9.9, -D / 2 - 3.82))
		end
	end
	for _, x in { -5.6, 5.6 } do
		paint(K, "trim", "#2f3540", x, 0, -D / 2 - 2.2, 2, 2.2, 2)
		K:layer("trim"):color("#4d9a4a"):blob(x, 3.4, -D / 2 - 2.2, 1.3, 1.5, 1.3, x + 20)
	end
	-- floor boards
	for i = 0, 27 do
		paint(K, "trim", if i % 3 == 0 then "#c49f6d" elseif i % 3 == 1 then "#d1b083" else "#cba876", 0, F, -D / 2 + 1.8 + i * 1.5, W - 2.4, 0.03, 1.46)
	end
	-- window stages with mannequins
	for _, s in { -1, 1 } do
		paint(K, "trim", "#ffffff", s * 17.2, F, -D / 2 + 3.4, 19, 0.7, 4)
		mannequin(K, s * 12, F + 0.7, -D / 2 + 3.4, s * 8, "#e0533f", "#2f3540", if s < 0 then "#1f2228" else nil)
		mannequin(K, s * 17.4, F + 0.7, -D / 2 + 3.6, s * -6, if s < 0 then "#3f8fd2" else "#f2b33d", "#41506e", if s < 0 then nil else "#f3efe6")
		mannequin(K, s * 22.8, F + 0.7, -D / 2 + 3.4, s * 14, "#6bbf8a", "#c9a27a", nil)
	end
	-- rails and folded tables
	rail(K, -19, -7.5, 0, 12, 3)
	rail(K, -19, -1.5, 0, 12, 5)
	rail(K, 19, -7.5, 0, 12, 7)
	rail(K, 19, -1.5, 0, 12, 9)
	for _, s in { -1, 1 } do
		paint(K, "trim", "#e9e2d3", s * 5, F + 2.3, -4.6, 6, 0.3, 4.4)
		for _, a in { { -2.6, -1.8 }, { 2.6, -1.8 }, { -2.6, 1.8 }, { 2.6, 1.8 } } do
			paint(K, "trim", "#b8894e", s * 5 + a[1], F, -4.6 + a[2], 0.3, 2.3, 0.3)
		end
		for i = 0, 5 do
			for k = 0, 2 + (i % 2) do
				paint(K, "trim", CLOTH[(i * 3 + k + (if s > 0 then 4 else 0)) % #CLOTH + 1], s * 5 - 1.9 + (i % 3) * 1.9, F + 2.6 + k * 0.26, -5.6 + math.floor(i / 3) * 2, 1.5, 0.24, 1.5)
			end
		end
	end
	-- shoe wall, left
	for r = 0, 4 do
		paint(K, "trim", "#b8894e", -W / 2 + 2.1, F + 1.4 + r * 1.9, 5.2, 1.6, 0.16, 15, { bottom = true })
		for i = 0, 6 do
			local z = -1.4 + i * 2.15
			local c = CLOTH[(r * 7 + i * 3) % #CLOTH + 1]
			for _, o in { -0.36, 0.36 } do
				paint(K, "trim", "#fbfbfb", -W / 2 + 2.2, F + 1.56 + r * 1.9, z + o, 1.3, 0.16, 0.5)
				paint(K, "trim", c, -W / 2 + 2, F + 1.72 + r * 1.9, z + o, 0.9, 0.42, 0.46, { taper = { 0.7, 0.9 }, shift = { -0.14, 0 } })
			end
		end
	end
	-- hat and bag wall, right
	for r = 0, 3 do
		paint(K, "trim", "#b8894e", W / 2 - 2.1, F + 2.4 + r * 2.3, 3.4, 1.6, 0.16, 11, { bottom = true })
		for i = 0, 4 do
			local z = -1 + i * 2.2
			local c = CLOTH[(r * 5 + i * 2 + 3) % #CLOTH + 1]
			if r % 2 == 0 then
				K:layer("trim"):color(c):cyl(W / 2 - 2.1, F + 2.56 + r * 2.3, z, 0.7, 0.6, 14, { r2 = 0.5 })
				paint(K, "trim", c, W / 2 - 2.9, F + 2.56 + r * 2.3, z, 0.8, 0.1, 0.9)
			else
				paint(K, "trim", c, W / 2 - 2.1, F + 2.56 + r * 2.3, z, 0.7, 1, 1.4, { taper = 0.8 })
				paint(K, "trim", "#c9a24a", W / 2 - 2.5, F + 3.1 + r * 2.3, z, 0.06, 0.16, 0.3)
			end
		end
	end
	-- counter at the back with a neon coat hanger over it, booths beside it
	local back = D / 2 - 1.25
	own(K, "counter", function()
	paint(K, "trim", "#1f2228", 0, F, 12.6, 14, 3.4, 2.8)
	paint(K, "trim", "#f3efe6", 0, F + 3.4, 12.6, 14.6, 0.3, 3.3)
	for i = 0, 9 do
		paint(K, "trim", "#b8894e", -6.3 + i * 1.4, F + 0.3, 11.14, 1, 2.9, 0.1)
	end
	end)
	till(K, 3.6, F + 3.7, 12.8)
	paint(K, "trim", "#e26aa8", -4, F + 3.7, 12.4, 1.2, 1.5, 0.6)
	paint(K, "trim", "#ffffff", -5.6, F + 3.7, 12.6, 1.2, 1.2, 0.6)
	paint(K, "trim", "#2a2d34", 0, 5.2, back, 18, 7.6, 0.25)
	K:layer("neon"):color("#ff5fc0")
	local function bar(x0, y0, x1, y1)
		local l = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
		K:at(CF((x0 + x1) / 2, (y0 + y1) / 2, back - 0.3) * ANG(0, 0, math.atan2(y1 - y0, x1 - x0)), function()
			K:box(0, -0.12, 0, l, 0.24, 0.2, { bottom = true })
		end)
	end
	bar(-5, 7, 0, 9.6)
	bar(0, 9.6, 5, 7)
	bar(-5, 7, 5, 7)
	bar(0, 9.6, 0, 10.5)
	bar(0, 10.5, 0.9, 11)
	bar(0.9, 11, 0.5, 11.7)
	curtainBooth(K, -15.5, back - 2.7, 0, "#e26aa8", "#cf5594")
	curtainBooth(K, -22.4, back - 2.7, 0, "#e26aa8", "#cf5594")
	curtainBooth(K, 15.5, back - 2.7, 0, "#e26aa8", "#cf5594")
	curtainBooth(K, 22.4, back - 2.7, 0, "#e26aa8", "#cf5594")
	paint(K, "trim", "#1f2228", -19, F + 10.2, back - 2.4, 9, 1.7, 0.4)
	K:sign("CLOSET", -19, F + 11, back - 2.65, 8, 1.4, "f", { ink = "#ffffff", glow = true, font = "Michroma" })
	paint(K, "trim", "#1f2228", 19, F + 10.2, back - 2.4, 9, 1.7, 0.4)
	K:sign("CLOSET", 19, F + 11, back - 2.65, 8, 1.4, "f", { ink = "#ffffff", glow = true, font = "Michroma" })
	-- bench, plants, rug
	paint(K, "trim", "#d9a5b9", 0, F + 1, 3.4, 8, 0.8, 3)
	paint(K, "trim", "#b8894e", 0, F, 3.4, 7.4, 1, 2.4)
	paint(K, "trim", "#e9dfe4", 0, F + 0.03, 3.4, 16, 0.05, 8)
	plant(K, -9.6, 12.4, 1.2)
	plant(K, 9.6, 12.4, 1.2)
	for _, x in { -20, -7, 7, 20 } do
		lampStrip(K, x, H - 0.9, 0, 30, "#fff3dc", true)
	end
	return K
end

-- BARBERSHOP ---------------------------------------------------------------------------------------------------------
local function barberChair(K, x, z, yaw)
	local F = T.FLOOR
	K:at(CF(x, F, z) * ANG(0, rad(yaw), 0), function()
		K:layer("trim"):color("#c9ccd2"):cyl(0, 0, 0, 1.4, 0.3, 18)
		K:color("#aeb3bb"):cyl(0, 0.3, 0, 0.45, 1.4, 12)
		paint(K, "trim", "#8e2430", 0, 1.7, 0, 2.7, 0.7, 2.7)
		K:at(CF(0, 2.3, 1.2) * ANG(rad(10), 0, 0), function()
			paint(K, "trim", "#8e2430", 0, 0, 0, 2.6, 3.4, 0.6)
			paint(K, "trim", "#a83340", 0, 3.5, 0, 1.6, 0.9, 0.6)
			paint(K, "trim", "#c9ccd2", 0, 3.3, 0.1, 0.4, 0.4, 0.3)
		end)
		for _, s in { -1, 1 } do
			paint(K, "trim", "#c9ccd2", s * 1.5, 2.1, 0.9, 0.2, 1.1, 0.2)
			paint(K, "trim", "#2b2e35", s * 1.5, 3.2, 0, 0.5, 0.3, 2.4)
		end
		K:at(CF(0, 0.9, -1.9) * ANG(rad(-30), 0, 0), function()
			paint(K, "trim", "#c9ccd2", 0, 0, 0, 1.8, 0.2, 1.2)
		end)
	end)
end
local function pole(K, x, y, z, h, r)
	K:layer("trim"):color("#d8dbe0"):cyl(x, y, z, r * 1.25, 0.5, 14)
	K:cyl(x, y + h, z, r * 1.25, 0.5, 14)
	K:color("#d8dbe0"):blob(x, y + h + 0.9, z, r, r, r, 3, 0)
	-- the stripes climb round the glass
	local n, rows = 12, math.floor(h / 0.5)
	local COL = { "#f4f4f2", "#f4f4f2", "#d63a34", "#d63a34", "#f4f4f2", "#f4f4f2", "#2f5fb4", "#2f5fb4", "#f4f4f2", "#f4f4f2", "#d63a34", "#2f5fb4" }
	K:layer("stripe")
	for j = 0, rows - 1 do
		local y0, y1 = y + 0.5 + (h - 0.5) * j / rows, y + 0.5 + (h - 0.5) * (j + 1) / rows
		for i = 0, n - 1 do
			local a, b = i / n * 2 * math.pi + j * 0.26, (i + 1) / n * 2 * math.pi + j * 0.26
			local c = a + 0.26
			local d = b + 0.26
			K:color(COL[i + 1])
			K:quad(V(x + math.cos(b) * r, y0, z + math.sin(b) * r), V(x + math.cos(a) * r, y0, z + math.sin(a) * r), V(x + math.cos(c) * r, y1, z + math.sin(c) * r), V(x + math.cos(d) * r, y1, z + math.sin(d) * r))
		end
	end
end
function T.SV_Barber(MK)
	local K = MK.new("SV_Barber")
	local W, D, H, F = 48, 40, 15, T.FLOOR
	K:size(56, 50, 23)
	shell(K, { w = W, d = D, h = H, out = "#9c4a3a", inside = "#dfe8e6", floor = "#e8e8e6", frame = "#f1efe8", base = "#8f939b", cap = "#f1efe8", ceiling = "#f1f1ee", door = 4.4, holes = { { -21.5, -7, 3, 11 }, { 7, 21.5, 3, 11 } }, skirt = "#7e2a24" })
	-- brick courses outside
	for r = 0, 9 do
		if r * 1.4 > 10.6 or r * 1.4 < 2.6 then
			for _, s in { -1, 1 } do
				paint(K, "paint", "#8a3f31", s * 14.2, 0.5 + r * 1.4, -D / 2 - 0.05, 19, 0.16, 0.12)
			end
		end
		for _, s in { -1, 1 } do
			paint(K, "paint", "#8a3f31", s * (W / 2 + 0.04), 0.5 + r * 1.4, 0, 0.12, 0.16, D)
		end
	end
	paint(K, "trim", "#1f3a63", 0, 11.4, -D / 2 - 0.5, W + 0.4, 4, 1, { bottom = true })
	for _, y in { 11.3, 15.4 } do
		paint(K, "trim", "#e9c46a", 0, y, -D / 2 - 0.7, W + 0.8, 0.25, 1.2, { bottom = true })
	end
	K:sign("CUT ABOVE BARBERS", 0, 13.4, -D / 2 - 1.05, 38, 3, "f", { ink = "#fff1c9", glow = true, font = "Bodoni" })
	pole(K, -5.7, 2.6, -D / 2 - 1.2, 5.6, 0.62)
	pole(K, 5.7, 2.6, -D / 2 - 1.2, 5.6, 0.62)
	for _, x in { -5.7, 5.7 } do
		paint(K, "trim", "#d8dbe0", x, 5, -D / 2 - 0.6, 0.3, 0.3, 1, { bottom = true })
		paint(K, "trim", "#d8dbe0", x, 2.9, -D / 2 - 0.6, 0.3, 0.3, 1, { bottom = true })
	end
	-- giant pole on the roof
	pole(K, -15, H + 0.6, -D / 2 + 5, 9.5, 1.7)
	-- chequered floor
	for i = 0, 14 do
		for j = 0, 12 do
			if (i + j) % 2 == 0 then
				paint(K, "trim", "#2b2e35", -21 + i * 3, F, -17.6 + j * 3, 3, 0.03, 3)
			end
		end
	end
	-- wainscot
	for _, s in { -1, 1 } do
		paint(K, "trim", "#7e2a24", s * (W / 2 - 1.3), F, 0, 0.24, 3.4, D - 2.6)
		paint(K, "trim", "#e9c46a", s * (W / 2 - 1.36), F + 3.4, 0, 0.3, 0.2, D - 2.6)
	end
	-- three stations on the right wall
	for i = 0, 2 do
		local z = -10 + i * 9
		own(K, `chair{i + 1}`, function()
			barberChair(K, W / 2 - 8.6, z, -90)
		end)
		paint(K, "trim", "#f4f2ec", W / 2 - 2.6, F + 2.7, z, 2.6, 0.3, 7)
		paint(K, "trim", "#7e2a24", W / 2 - 2.3, F, z, 1.8, 2.7, 6)
		for k = -1, 1 do
			paint(K, "trim", "#963830", W / 2 - 3.24, F + 0.4, z + k * 1.95, 0.1, 2, 1.7)
			paint(K, "trim", "#e9c46a", W / 2 - 3.32, F + 1.3, z + k * 1.95, 0.08, 0.16, 0.6)
		end
		paint(K, "trim", "#e9c46a", W / 2 - 1.42, F + 3.7, z, 0.2, 6.8, 5.8)
		paint(K, "mirror", "#dfeaf2", W / 2 - 1.56, F + 4, z, 0.1, 6.2, 5.2)
		for k = 0, 4 do
			for _, s in { -1, 1 } do
				K:layer("neon"):color("#ffe9b8"):blob(W / 2 - 1.7, F + 4.4 + k * 1.35, z + s * 2.75, 0.24, 0.24, 0.24, k, 0)
			end
		end
		local C = { "#3f8fd2", "#6bbf8a", "#e0533f", "#f2b33d" }
		for k = 0, 3 do
			K:layer("trim"):color(C[k + 1]):cyl(W / 2 - 2.2, F + 3, z - 2.6 + k * 0.7, 0.24, 0.8 + (k % 2) * 0.3, 10)
			K:color("#23262b"):cyl(W / 2 - 2.2, F + 3.8 + (k % 2) * 0.3, z - 2.6 + k * 0.7, 0.12, 0.25, 8)
		end
		paint(K, "trim", "#2b2e35", W / 2 - 2.9, F + 3, z + 1.6, 0.4, 0.3, 1.4)
		paint(K, "trim", "#c9ccd2", W / 2 - 2.9, F + 3, z + 2.6, 0.2, 0.12, 1)
	end
	-- waiting bench on the left with magazines, gumball machine
	for i = 0, 3 do
		local z = -9 + i * 3
		paint(K, "trim", "#1f3a63", -W / 2 + 3, F + 1.3, z, 2.6, 0.7, 2.7)
		paint(K, "trim", "#27497c", -W / 2 + 1.9, F + 2, z, 0.6, 2.4, 2.7)
		paint(K, "trim", "#c9ccd2", -W / 2 + 3, F, z - 1.2, 2.2, 1.3, 0.2)
		paint(K, "trim", "#c9ccd2", -W / 2 + 3, F, z + 1.2, 2.2, 1.3, 0.2)
	end
	paint(K, "trim", "#8c6239", -W / 2 + 8, F + 1.2, -4.5, 2.6, 0.25, 5)
	for _, z in { -6.6, -2.4 } do
		paint(K, "trim", "#8c6239", -W / 2 + 8, F, z, 2.2, 1.2, 0.3)
	end
	for i, c in { "#e0533f", "#3f8fd2", "#f2b33d" } do
		K:at(CF(-W / 2 + 7.7 + (i % 2) * 0.5, F + 1.45 + i * 0.05, -6.4 + i * 1.3) * ANG(0, i * 0.5, 0), function()
			paint(K, "trim", c, 0, 0, 0, 1, 0.05, 1.3)
		end)
	end
	K:layer("trim"):color("#d63a34"):cyl(-W / 2 + 3, F, 2.4, 0.8, 2.6, 12, { r2 = 0.6 })
	K:color("#f2b33d"):blob(-W / 2 + 3, F + 3.4, 2.4, 0.9, 0.9, 0.9, 4, 0)
	-- counter with till, product shelf behind it
	paint(K, "trim", "#7e2a24", -12, F, 10.4, 11, 3.3, 2.6)
	paint(K, "trim", "#f4f2ec", -12, F + 3.3, 10.4, 11.6, 0.3, 3.1)
	paint(K, "trim", "#e9c46a", -12, F + 2.8, 9.04, 11, 0.16, 0.12)
	till(K, -9.6, F + 3.6, 10.6)
	local back = D / 2 - 1.25
	for r = 0, 3 do
		paint(K, "trim", "#8c6239", -12, F + 3.4 + r * 1.9, back - 0.5, 14, 0.2, 1.2, { bottom = true })
		for i = 0, 12 do
			K:layer("trim"):color(CLOTH[(i * 2 + r) % #CLOTH + 1]):cyl(-18.2 + i * 1.03, F + 3.6 + r * 1.9, back - 0.5, 0.3, 0.9 + ((i + r) % 3) * 0.2, 8)
		end
	end
	-- closet booth
	curtainBooth(K, 15.6, back - 2.7, 0, "#1f3a63", "#27497c")
	paint(K, "trim", "#1f3a63", 15.6, F + 10, back - 2.4, 6.6, 1.6, 0.4)
	K:sign("CLOSET", 15.6, F + 10.8, back - 2.65, 6, 1.3, "f", { ink = "#fff1c9", glow = true, font = "Bodoni" })
	plant(K, 1.6, back - 1.6, 1.3)
	plant(K, -W / 2 + 3.2, 6, 1.1)
	-- framed haircuts on the left wall
	for i = 0, 3 do
		paint(K, "trim", "#2b2e35", -W / 2 + 1.34, F + 5.6, -9 + i * 4, 0.12, 3.4, 2.7)
		paint(K, "trim", CLOTH[i * 2 + 1], -W / 2 + 1.44, F + 5.8, -9 + i * 4, 0.06, 3, 2.3)
		paint(K, "trim", "#d9a782", -W / 2 + 1.5, F + 6.2, -9 + i * 4, 0.05, 1.5, 1.2)
		paint(K, "trim", ({ "#2b2420", "#6b3f22", "#d1a04a", "#7a7f88" })[i + 1], -W / 2 + 1.54, F + 7.4, -9 + i * 4, 0.05, 0.8, 1.4)
	end
	for _, x in { -12, 2, 14 } do
		lampStrip(K, x, H - 0.9, -1, 26, "#fff6e4", true)
	end
	return K
end

-- SAFEHOUSE ----------------------------------------------------------------------------------------------------------
function T.SV_Safehouse(MK)
	local K = MK.new("SV_Safehouse")
	local W, D, H, F = 50, 42, 15, T.FLOOR
	K:size(56, 50, 26)
	shell(K, { w = W, d = D, h = H, out = "#6c5a52", inside = "#b9b2a6", floor = "#7a5a3c", frame = "#2b2e35", base = "#7d818a", cap = "#3c3f47", ceiling = "#8f8a82", door = 4.2, bare = true, holes = { { -21, -9, 3.8, 11 }, { 9, 21, 3.8, 11 } } })
	-- brick courses, a steel canopy, vents; it does not want to be noticed
	for r = 0, 10 do
		for _, s in { -1, 1 } do
			if r * 1.4 < 4 or r * 1.4 > 10.4 then
				paint(K, "paint", "#5c4b44", s * 15, 0.4 + r * 1.4, -D / 2 - 0.05, 20, 0.14, 0.12)
			end
			paint(K, "paint", "#5c4b44", s * (W / 2 + 0.04), 0.4 + r * 1.4, 0, 0.12, 0.14, D)
		end
	end
	paint(K, "trim", "#2b2e35", 0, 11, -D / 2 - 2.2, 12, 0.5, 4.4, { bottom = true })
	for _, x in { -5.6, 5.6 } do
		K:at(CF(x, 11.4, -D / 2 - 0.2) * ANG(rad(-42), 0, 0), function()
			paint(K, "trim", "#2b2e35", 0, 0, -2.4, 0.2, 0.2, 5, { bottom = true })
		end)
	end
	paint(K, "neon", "#46e08a", 0, 10.86, -D / 2 - 3.4, 9, 0.14, 0.3, { bottom = true })
	-- a small green house sign by the door
	paint(K, "trim", "#1f2a24", 6.4, 6, -D / 2 - 0.2, 2.6, 2.6, 0.4, { bottom = true })
	K:layer("neon"):color("#46e08a")
	K:box(6.4, 6.5, -D / 2 - 0.46, 1.3, 0.9, 0.12, { bottom = true })
	K:tri(V(7.4, 7.4, -D / 2 - 0.52), V(5.4, 7.4, -D / 2 - 0.52), V(6.4, 8.3, -D / 2 - 0.52))
	-- bins, meters (no bars on the windows: a broken one is a way in)
	paint(K, "trim", "#3f6b45", -21, 0, -D / 2 - 2.4, 5, 3.8, 3, { taper = { 1, 0.9 } })
	paint(K, "trim", "#2f5236", -21, 3.8, -D / 2 - 2.4, 5.2, 0.4, 3)
	paint(K, "trim", "#8b8f98", 23, 3, -D / 2 - 0.5, 1.4, 2.2, 0.8)
	K:color("#6f747e"):cyl(23, 5.2, -D / 2 - 0.4, 0.14, 9, 8)
	-- floor boards and rugs
	for i = 0, 26 do
		paint(K, "trim", if i % 3 == 0 then "#805f40" elseif i % 3 == 1 then "#73553a" else "#8a6846", 0, F, -D / 2 + 1.9 + i * 1.5, W - 2.4, 0.03, 1.46)
	end
	paint(K, "trim", "#3e4f73", -13.5, F + 0.03, -7.5, 15, 0.06, 13)
	paint(K, "trim", "#c9a24a", -13.5, F + 0.05, -7.5, 14, 0.06, 12)
	paint(K, "trim", "#33425f", -13.5, F + 0.07, -7.5, 13.4, 0.06, 11.4)
	-- living corner, left front: sofa, table, television
	local function sofa(x, z, yaw, l)
		K:at(CF(x, F, z) * ANG(0, rad(yaw), 0), function()
			paint(K, "trim", "#6e3a2c", 0, 0.3, 0, l, 1.2, 3)
			paint(K, "trim", "#7d4433", 0, 1.5, 1.2, l, 2, 0.8)
			for _, s in { -1, 1 } do
				paint(K, "trim", "#6e3a2c", s * (l / 2), 0.3, 0, 0.9, 2.2, 3.2)
			end
			local n = math.floor(l / 2.6)
			for i = 1, n do
				paint(K, "trim", "#8a4d3a", -l / 2 + 0.4 + (i - 0.5) * (l - 0.8) / n, 1.5, -0.25, (l - 0.8) / n - 0.1, 0.5, 2.3)
			end
			paint(K, "trim", "#d9b45a", l / 2 - 1.3, 2, 0.5, 1.5, 1.3, 0.5)
		end)
	end
	sofa(-13.5, -2.6, 0, 9)
	sofa(-21.4, -8.4, 90, 6)
	paint(K, "trim", "#5a4431", -13.5, F + 1.1, -8, 5, 0.25, 2.8)
	for _, s in { -1, 1 } do
		paint(K, "trim", "#3a2c20", -13.5 + s * 2, F, -8, 0.3, 1.1, 2.4)
	end
	paint(K, "trim", "#c9463a", -14.6, F + 1.35, -8.2, 1.4, 0.2, 1.4)
	K:color("#e8b04a"):cyl(-14.6, F + 1.55, -8.2, 0.55, 0.06, 12)
	for i = 0, 2 do
		K:layer("trim"):color(if i == 1 then "#d63a34" else "#3f8fd2"):cyl(-12.4 + i * 0.5, F + 1.35, -7.6 + (i % 2) * 0.5, 0.16, 0.6, 8)
	end
	-- low enough to climb over from the window behind it
	paint(K, "trim", "#33291f", -13.5, F, -D / 2 + 2.6, 9, 0.9, 1.8)
	paint(K, "trim", "#15171a", -13.5, F + 0.9, -D / 2 + 2.6, 6, 2.9, 0.3)
	paint(K, "neon", "#1f6f92", -13.5, F + 1.1, -D / 2 + 2.78, 5.6, 2.5, 0.05)
	-- kitchen along the left wall, back
	for i = 0, 3 do
		local z = 4.4 + i * 3.4
		paint(K, "trim", "#d8d3c8", -W / 2 + 2.8, F, z, 3, 3.1, 3.3)
		paint(K, "trim", "#eae6dc", -W / 2 + 4.34, F + 0.3, z, 0.1, 2.6, 2.9)
		paint(K, "trim", "#8b8f98", -W / 2 + 4.44, F + 2.3, z, 0.08, 0.14, 1.2)
		paint(K, "trim", "#d8d3c8", -W / 2 + 2, F + 6.2, z, 1.6, 3, 3.3, { bottom = true })
		paint(K, "trim", "#eae6dc", -W / 2 + 2.84, F + 6.4, z, 0.08, 2.6, 2.9)
	end
	paint(K, "trim", "#3b3e46", -W / 2 + 2.9, F + 3.1, 9.5, 3.3, 0.25, 13.8)
	paint(K, "trim", "#23262b", -W / 2 + 2.8, F + 3.35, 7.8, 2.2, 0.08, 2.6)
	paint(K, "trim", "#c9ccd2", -W / 2 + 2.9, F + 3.3, 11.4, 2, 0.1, 2.4)
	K:color("#c9ccd2"):cyl(-W / 2 + 1.9, F + 3.35, 11.4, 0.1, 1.3, 8)
	paint(K, "trim", "#c9ccd2", -W / 2 + 2.8, F, 17.6, 3, 7.4, 2.8)
	paint(K, "trim", "#8b8f98", -W / 2 + 4.36, F + 4.6, 16.6, 0.12, 2, 0.16)
	-- planning table in the middle with a map, money and a lamp
	paint(K, "trim", "#5a4431", -2, F + 2.7, 4.6, 8, 0.3, 4.6)
	for _, a in { { -3.6, -1.9 }, { 3.6, -1.9 }, { -3.6, 1.9 }, { 3.6, 1.9 } } do
		paint(K, "trim", "#3a2c20", -2 + a[1], F, 4.6 + a[2], 0.35, 2.7, 0.35)
	end
	paint(K, "trim", "#e9e2cf", -2.6, F + 3, 4.6, 4.6, 0.05, 3)
	paint(K, "trim", "#9cc4d6", -3.4, F + 3.04, 4.4, 2, 0.04, 1.6)
	paint(K, "trim", "#d63a34", -1.6, F + 3.05, 5, 1.8, 0.04, 0.14)
	paint(K, "trim", "#d63a34", -0.8, F + 3.05, 4.4, 0.14, 0.04, 1.4)
	for i = 0, 5 do
		paint(K, "trim", if i % 2 == 0 then "#5da05f" else "#4d8c50", 0.6 + (i % 3) * 0.6, F + 3 + math.floor(i / 3) * 0.24, 3.4, 0.5, 0.22, 1)
		paint(K, "trim", "#efe9d8", 0.6 + (i % 3) * 0.6, F + 3.01 + math.floor(i / 3) * 0.24, 3.4, 0.52, 0.22, 0.24)
	end
	paint(K, "trim", "#23262b", -2, H - 4, 4.6, 0.08, 3.6, 0.08)
	K:layer("trim"):color("#2f5236"):cyl(-2, H - 5, 4.6, 1.5, 1.1, 14, { r2 = 0.3, bottom = true })
	K:layer("neon"):color("#ffe2b0"):cyl(-2, H - 5.05, 4.6, 0.8, 0.1, 12, { bottom = true })
	-- corkboard with photos and string on the back wall
	local back = D / 2 - 1.25
	own(K, "board", function()
	paint(K, "trim", "#5a4431", -4, F + 4.4, back, 11, 6.4, 0.25)
	paint(K, "trim", "#c49a62", -4, F + 4.7, back - 0.12, 10.4, 5.8, 0.14)
	for i, p in { { -8, 8.6 }, { -5.6, 9.2 }, { -2.8, 8.4 }, { -0.4, 9 }, { -7.4, 6 }, { -4.4, 5.8 }, { -1.4, 6.2 } } do
		paint(K, "trim", "#f3efe6", p[1], F + p[2] - 0.5, back - 0.26, 1.5, 1.5, 0.05)
		paint(K, "trim", ({ "#4a5f78", "#8a6a4a", "#5c7a55", "#7a4a5a" })[i % 4 + 1], p[1], F + p[2] - 0.2, back - 0.3, 1.2, 1, 0.05)
		paint(K, "trim", "#d63a34", p[1], F + p[2] + 0.85, back - 0.34, 0.2, 0.2, 0.1)
	end
	for _, l in { { -8, 8.6, -5.6, 9.2 }, { -5.6, 9.2, -4.4, 5.8 }, { -4.4, 5.8, -0.4, 9 }, { -2.8, 8.4, -7.4, 6 } } do
		local len = math.sqrt((l[3] - l[1]) ^ 2 + (l[4] - l[2]) ^ 2)
		K:at(CF((l[1] + l[3]) / 2, F + 0.9 + (l[2] + l[4]) / 2, back - 0.42) * ANG(0, 0, math.atan2(l[4] - l[2], l[3] - l[1])), function()
			paint(K, "trim", "#d63a34", 0, 0, 0, len, 0.06, 0.04)
		end)
	end
	end)
	-- bedroom corner, right front: bed, night stand
	own(K, "bed", function()
	paint(K, "trim", "#5a4431", 18.4, F, -10.4, 10, 1.2, 7)
	paint(K, "trim", "#5a4431", 23, F, -10.4, 0.6, 4.4, 7)
	paint(K, "trim", "#f3efe6", 18.2, F + 1.2, -10.4, 9.4, 1, 6.5)
	paint(K, "trim", "#3e6a8a", 16.4, F + 1.3, -10.4, 6.2, 1.05, 6.8)
	paint(K, "trim", "#568aac", 19.2, F + 1.4, -10.4, 1, 1.05, 6.8)
	for _, z in { -12, -8.8 } do
		paint(K, "trim", "#ffffff", 21.4, F + 2.2, z, 1.7, 0.5, 2.4)
	end
	end)
	paint(K, "trim", "#5a4431", 22, F, -5, 2.4, 2.2, 2.4)
	K:layer("trim"):color("#c9a24a"):cyl(22, F + 2.2, -5, 0.2, 1.2, 8)
	K:layer("neon"):color("#ffd9a0"):cyl(22, F + 3.2, -5, 0.8, 1, 12, { r2 = 0.5, bottom = true })
	-- wardrobe (closet), right wall: open doors, clothes on a rail
	own(K, "closet", function()
	paint(K, "trim", "#5a4431", W / 2 - 1.6, F, 3.6, 0.3, 9, 8)
	for _, z in { -0.4, 7.6 } do
		paint(K, "trim", "#5a4431", W / 2 - 3, F, z, 3, 9, 0.3)
	end
	paint(K, "trim", "#6b5240", W / 2 - 3, F + 9, 3.6, 3.2, 0.4, 8.4, { bottom = true })
	paint(K, "trim", "#6b5240", W / 2 - 3, F, 3.6, 3, 0.4, 7.8)
	for i = 0, 16 do
		local c = CLOTH[(i * 3) % #CLOTH + 1]
		paint(K, "trim", c, W / 2 - 3, F + 3.6 + (i % 3) * 0.2, 0.2 + i * 0.42, 2, 4 - (i % 3) * 0.2, 0.26, { taper = { 0.7, 1 }, bottom = true })
	end
	K:layer("trim"):color("#c9ccd2")
	paint(K, "trim", "#c9ccd2", W / 2 - 3, F + 7.8, 3.6, 0.14, 0.14, 7.8, { bottom = true })
	for i = 0, 3 do
		paint(K, "trim", CLOTH[i * 2 + 2], W / 2 - 3.2, F + 0.4, 0.8 + i * 1.9, 1.6, 0.6, 1.1)
	end
	end)
	-- gun locker (armory) in the right back corner, crates beside it
	own(K, "armory", function() for i = 0, 2 do
		local x = 11 + i * 3
		paint(K, "trim", "#4d5a4a", x, F, back - 1.3, 2.9, 9, 2.4)
		paint(K, "trim", "#5f6f5b", x, F + 0.3, back - 2.56, 2.6, 8.4, 0.12)
		paint(K, "trim", "#d9dde3", x + 0.9, F + 4.2, back - 2.72, 0.2, 0.9, 0.14)
		paint(K, "neon", "#46e08a", x - 0.9, F + 8.1, back - 2.66, 0.3, 0.3, 0.08)
	end end)
	paint(K, "trim", "#6d7348", 21, F, back - 1.8, 4, 2.2, 2.8)
	paint(K, "trim", "#4f5434", 21, F + 1, back - 1.8, 4.1, 0.25, 2.9)
	paint(K, "trim", "#6d7348", 21.4, F + 2.2, back - 1.7, 3, 1.6, 2.2)
	-- workbench light, shelves of loot, plant
	paint(K, "trim", "#6b5240", 5.4, F + 5, back - 0.6, 6, 0.2, 1.4, { bottom = true })
	for i = 0, 4 do
		paint(K, "trim", ({ "#c9a24a", "#e0533f", "#3f8fd2", "#c9ccd2", "#7a4a5a" })[i + 1], 3 + i * 1.2, F + 5.2, back - 0.6, 0.9, 0.7 + (i % 3) * 0.4, 0.9)
	end
	plant(K, 5, -D / 2 + 3.2, 1.2)
	plant(K, -5.6, back - 1.7, 1.2)
	for _, z in { -9, 3, 13 } do
		paint(K, "trim", "#4a3a2c", 0, H - 1.4, z, W - 2.4, 0.9, 0.8, { bottom = true })
	end
	for _, x in { -13.5, 15 } do
		lampStrip(K, x, H - 1.7, -4, 9, "#ffdca8")
		lampStrip(K, x, H - 1.7, 9, 9, "#ffdca8")
	end
	return K
end

T.List = { "SV_GunStore", "SV_Clothes", "SV_Barber", "SV_Safehouse" }
function T.build(name, MK)
	local K = T[name](MK)
	K.collide = { floor = "none", neon = "none", mirror = "none", stripe = "none", glass = "none" }
	return K
end
return T
