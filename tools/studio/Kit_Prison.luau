-- Kit_Prison: Verano Bay Prison, all of it in the yard's own space (origin = middle of the yard, ground y = 0, main gate
-- at z = -130). BuildPrison places the models on top of each other and adds everything that moves or glows.
--   local P = require(...Kit_Prison:Clone())   P.build(name, MK) -> K   (then K:finish())
-- Layer "clear" is see-through glass, "wire" is razor wire (no collision).
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local P = {}
P.F = 0.3 -- floors inside
P.UP = 13.4 -- the upper tier
P.CELLS = {} -- { x, y } of all sixteen, ground floor first
for tier = 0, 1 do
	for k = 1, 8 do
		table.insert(P.CELLS, { x = -49 + (k - 1) * 14, y = if tier == 0 then P.F else P.UP })
	end
end

local WALL, BASE, STRIPE, CAP = "#d8d2c2", "#2c3a54", "#e6782a", "#46505f"
local INSIDE, STEEL, DARK, TEAL = "#c9cdc6", "#8f98a4", "#262b33", "#4f7f7c"

local function box(K, layer, col, x, y, z, w, h, d, o)
	K:layer(layer):color(col):box(x, y, z, w, h, d, o)
end
local function hang(K, layer, col, x, y, z, w, h, d)
	K:layer(layer):color(col):box(x, y, z, w, h, d, { bottom = true })
end

-- A wall along X at z with openings { x0, x1, y0, y1 }, sorted.
local function wall(K, layer, col, x0, x1, z, thick, y0, y1, holes)
	local at = x0
	for _, h in holes or {} do
		if h[1] > at then
			box(K, layer, col, (at + h[1]) / 2, y0, z, h[1] - at, y1 - y0, thick)
		end
		if h[3] > y0 then
			box(K, layer, col, (h[1] + h[2]) / 2, y0, z, h[2] - h[1], math.min(h[3], y1) - y0, thick)
		end
		if h[4] < y1 then
			hang(K, layer, col, (h[1] + h[2]) / 2, math.max(h[4], y0), z, h[2] - h[1], y1 - math.max(h[4], y0), thick)
		end
		at = h[2]
	end
	if at < x1 then
		box(K, layer, col, (at + x1) / 2, y0, z, x1 - at, y1 - y0, thick)
	end
end

-- The holes of a course between y0 and y1: only those that cross it.
local function crossing(holes, y0, y1)
	local out = {}
	for _, h in holes do
		if h[3] < y1 and h[4] > y0 then
			table.insert(out, h)
		end
	end
	return out
end

-- One outer wall of a building. In its own frame x runs along the wall and +Z points indoors.
local function side(K, frame, a0, a1, o, holes)
	table.sort(holes, function(a, b)
		return a[1] < b[1]
	end)
	K:at(frame, function()
		wall(K, "wall", WALL, a0, a1, 0.45, 0.9, 0, o.h, holes)
		wall(K, "inside", o.inside or INSIDE, a0 + 0.9, a1 - 0.9, 1.05, 0.3, P.F, o.h, holes)
		wall(K, "inside", o.dado or TEAL, a0 + 0.9, a1 - 0.9, 1.24, 0.1, P.F, P.F + 4, crossing(holes, P.F, P.F + 4))
		wall(K, "trim", BASE, a0 - 0.2, a1 + 0.2, -0.12, 0.3, 0, 2.4, crossing(holes, 0, 2.4))
		wall(K, "trim", STRIPE, a0 - 0.1, a1 + 0.1, -0.08, 0.2, o.stripe, o.stripe + 0.9, crossing(holes, o.stripe, o.stripe + 0.9))
		box(K, "trim", CAP, (a0 + a1) / 2, o.h, 0.45, a1 - a0 + 0.8, 1.6, 1.5)
		local n = math.max(1, math.floor((a1 - a0) / 14 + 0.5))
		for i = 0, n do
			local x = a0 + 0.6 + (a1 - a0 - 1.2) * i / n
			local free = true
			for _, h in holes do
				if x > h[1] - 1.2 and x < h[2] + 1.2 then
					free = false
				end
			end
			if free then
				box(K, "wall", "#c6bfad", x, 0, -0.3, 1.7, o.h, 0.7)
			end
		end
		for _, h in holes do
			local cx, w, y0 = (h[1] + h[2]) / 2, h[2] - h[1], math.max(h[3], P.F)
			local top = h[4]
			for _, x in { h[1] + 0.2, h[2] - 0.2 } do
				box(K, "trim", CAP, x, y0, 0.5, 0.4, top - y0, 1.7)
			end
			hang(K, "trim", CAP, cx, top - 0.4, 0.5, w, 0.4, 1.7)
			if h[3] > 0 then
				hang(K, "trim", CAP, cx, h[3], 0.45, w + 0.6, 0.4, 2)
				hang(K, "clear", "#bfe2f2", cx, h[3] + 0.4, 0.6, w - 0.8, top - h[3] - 0.8, 0.12)
				local bars = math.floor(w / 1.1)
				for i = 1, bars - 1 do
					box(K, "trim", DARK, h[1] + w * i / bars, h[3] + 0.4, 0.15, 0.2, top - h[3] - 0.8, 0.2)
				end
				hang(K, "trim", DARK, cx, (h[3] + top) / 2, 0.15, w - 0.6, 0.2, 0.24)
			end
		end
	end)
end

-- A building between x0..x1, z0..z1. o: h, stripe, floor, inside, front / back / left / right = openings in world x or z.
local function shell(K, x0, x1, z0, z1, o)
	local cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
	side(K, CF(0, 0, z0), x0, x1, o, o.front or {})
	local function flip(list)
		local out = {}
		for _, h in list or {} do
			table.insert(out, { -h[2], -h[1], h[3], h[4] })
		end
		return out
	end
	side(K, CF(0, 0, z1) * ANG(0, rad(180), 0), -x1, -x0, o, flip(o.back))
	side(K, CF(x0, 0, 0) * ANG(0, rad(90), 0), -z1, -z0, o, flip(o.left))
	side(K, CF(x1, 0, 0) * ANG(0, rad(-90), 0), z0, z1, o, o.right or {})
	hang(K, "inside", o.ceiling or "#a9b0ae", cx, o.h - 0.6, cz, w - 1.8, 0.6, d - 1.8)
	box(K, "wall", "#8d949c", cx, o.h, cz, w - 0.6, 0.5, d - 0.6)
	-- things on the roof
	local rng = Random.new(o.seed or 1)
	for i = 1, math.max(2, math.floor(w / 26)) do
		local x, z = rng:NextNumber(x0 + 8, x1 - 8), rng:NextNumber(z0 + 8, z1 - 8)
		box(K, "trim", "#b9c0c8", x, o.h + 0.5, z, 7, 3.4, 5.4, { top = "#98a1ab" })
		K:layer("trim"):color("#474e59"):cyl(x, o.h + 3.9, z, 2, 0.4, 14)
		for s = -2, 2 do
			box(K, "trim", "#5d6571", x + s * 1.2, o.h + 0.9, z - 2.75, 0.5, 2.4, 0.2)
		end
	end
	if o.hole then
		local h = o.hole
		box(K, "floor", o.floor, (x0 + h[1]) / 2, 0, cz, h[1] - x0 - 0.9, P.F, d - 1.8)
		box(K, "floor", o.floor, (x1 + h[2]) / 2, 0, cz, x1 - h[2] - 0.9, P.F, d - 1.8)
		box(K, "floor", o.floor, (h[1] + h[2]) / 2, 0, (z0 + 0.9 + h[3]) / 2, h[2] - h[1], P.F, h[3] - z0 - 0.9)
		box(K, "floor", o.floor, (h[1] + h[2]) / 2, 0, (z1 - 0.9 + h[4]) / 2, h[2] - h[1], P.F, z1 - 0.9 - h[4])
	else
		box(K, "floor", o.floor, cx, 0, cz, w - 1.8, P.F, d - 1.8)
	end
end

local function strip(K, x, y, z, l, alongZ)
	hang(K, "trim", "#59616c", x, y, z, if alongZ then 1.3 else l, 0.4, if alongZ then l else 1.3)
	hang(K, "neon", "#fff3d6", x, y - 0.16, z, if alongZ then 0.8 else l - 0.6, 0.16, if alongZ then l - 0.6 else 0.8)
end

-- A steel table with its round stools welded on.
local function table4(K, x, z, l, y)
	y = y or P.F
	box(K, "trim", STEEL, x, y + 2.7, z, l, 0.35, 3.4, { bottom = true })
	hang(K, "trim", "#aab3bd", x, y + 3.05, z, l - 0.5, 0.06, 2.9)
	for _, s in { -1, 1 } do
		box(K, "trim", DARK, x + s * l * 0.3, y, z, 0.7, 2.7, 0.7)
		box(K, "trim", DARK, x + s * l * 0.3, y, z, 2, 0.2, 2)
	end
	for i = 0, math.floor(l / 3) - 1 do
		for _, s in { -1, 1 } do
			local sx, sz = x - l / 2 + 1.5 + i * 3, z + s * 3.1
			hang(K, "trim", DARK, sx, y + 0.9, z + s * 1.7, 0.3, 0.3, 2.8)
			K:layer("trim"):color(DARK):cyl(sx, y + 0.9, sz, 0.25, 0.8, 8)
			K:color(TEAL):cyl(sx, y + 1.7, sz, 0.95, 0.3, 12, { bottom = true })
		end
	end
end

-- PERIMETER ----------------------------------------------------------------------------------------------------------
P.WALL_H = 22
P.SERVICE = { -58, -48, 11 } -- opening in the west wall: z0, z1, height
P.CRACK = { -6, 6, 11 } -- in the east wall
function P.PR_Wall(MK)
	local K = MK.new("PR_Wall")
	K:size(270, 270, 34)
	K.collide = { wire = "none" }
	local H = P.WALL_H
	-- frames: +Z of each points into the yard
	local sides = {
		{ CF(0, 0, -130), { { -124, -24 }, { 24, 61 } }, {} }, -- front; the administration building is the rest
		{ CF(0, 0, 130) * ANG(0, rad(180), 0), { { -124, 124 } }, {} },
		{ CF(-130, 0, 0) * ANG(0, rad(90), 0), { { -124, 124 } }, { { -P.SERVICE[2], -P.SERVICE[1], 0, P.SERVICE[3] } } },
		{ CF(130, 0, 0) * ANG(0, rad(-90), 0), { { -124, 124 } }, { { P.CRACK[1], P.CRACK[2], 0, P.CRACK[3] } } },
	}
	for _, s in sides do
		K:at(s[1], function()
			for _, run in s[2] do
				local a, b = run[1], run[2]
				local holes = {}
				for _, h in s[3] do
					table.insert(holes, h)
				end
				wall(K, "wall", "#cbc5b6", a, b, 0, 2.2, 0, H, holes)
				for _, f in { -1, 1 } do
					wall(K, "wall2", BASE, a, b, f * 1.2, 0.35, 0, 2.6, crossing(holes, 0, 2.6))
					wall(K, "wall2", STRIPE, a, b, f * 1.14, 0.16, 16, 17.1)
					local n = math.floor((b - a) / 12.4 + 0.5)
					for i = 0, n do
						local x = a + (b - a) * i / n
						local free = true
						for _, h in holes do
							if x > h[1] - 1 and x < h[2] + 1 then
								free = false
							end
						end
						if free then
							box(K, "wall2", "#b8b1a1", x, 0, f * 1.45, 2, H, 0.9, { taper = { 1, 0.55 } })
						end
					end
				end
				box(K, "wall2", CAP, (a + b) / 2, H, 0, b - a, 0.9, 3.4, { bottom = true })
				-- razor wire: posts leaning in, three strands and the coil between them
				local n = math.floor((b - a) / 8)
				for i = 0, n do
					local x = a + (b - a) * i / n
					K:at(CF(x, H + 0.8, 0) * ANG(rad(20), 0, 0), function()
						box(K, "wire", "#5c6470", 0, 0, 0, 0.25, 3.6, 0.25)
					end)
				end
				for k = 1, 3 do
					box(K, "wire", "#9aa3ae", (a + b) / 2, H + 0.8 + k * 1.05, math.sin(rad(20)) * k * 1.1, b - a, 0.09, 0.09)
				end
				local m = math.floor((b - a) / 2.6)
				for i = 0, m - 1 do
					local x = a + (b - a) * (i + 0.5) / m
					for _, lean in { 38, -38 } do
						K:at(CF(x, H + 2.6, 0.7) * ANG(rad(20), 0, 0) * ANG(0, 0, rad(lean)), function()
							box(K, "wire", "#aab2bc", 0, -1.6, 0, 0.09, 3.2, 0.09)
						end)
					end
				end
			end
		end)
	end
	-- frames of the two openings and the staff side of the gatehouse
	for _, o in { { -130, P.SERVICE }, { 130, P.CRACK } } do
		local z0, z1, h = o[2][1], o[2][2], o[2][3]
		if o[1] < 0 then
			for _, z in { z0 + 0.3, z1 - 0.3 } do
				box(K, "wall2", "#d9a32b", o[1], 0, z, 3, h, 0.6)
			end
			hang(K, "wall2", "#d9a32b", o[1], h - 0.6, (z0 + z1) / 2, 3, 0.6, z1 - z0)
		end
	end
	return K
end

-- A corner tower, origin at the wall's corner, looking into the yard along its own +Z (turn 45 degrees).
function P.PR_Tower(MK)
	local K = MK.new("PR_Tower")
	K:size(22, 22, 52)
	box(K, "wall", "#cbc5b6", 0, 0, 0, 11, 27, 11, { taper = 0.86 })
	box(K, "trim", BASE, 0, 0, 0, 11.8, 3, 11.8)
	box(K, "trim", STRIPE, 0, 16, 0, 10.4, 1.1, 10.4)
	for _, s in { -1, 1 } do
		box(K, "trim", DARK, s * 1.8, 8, 4.9, 1.2, 5, 1.4)
		box(K, "trim", DARK, s * 1.8, 20, 4.5, 1.2, 4, 1.2)
	end
	hang(K, "trim", CAP, 0, 27, 0, 18, 0.9, 18)
	for i = 0, 3 do
		K:at(ANG(0, rad(90 * i), 0), function()
			for x = -8, 8, 4 do
				box(K, "trim", "#d9a32b", x, 27.9, 8.6, 0.3, 3.2, 0.3)
			end
			for _, y in { 29.4, 31 } do
				hang(K, "trim", "#d9a32b", 0, y, 8.6, 17.5, 0.25, 0.25)
			end
			box(K, "wall", WALL, 0, 27.9, 5.8, 12, 3, 0.7)
			hang(K, "clear", "#bfe2f2", 0, 30.9, 5.8, 11.4, 4.6, 0.12)
			box(K, "trim", CAP, 0, 30.8, 5.8, 12, 0.3, 1)
			for _, x in { -5.8, -2, 2, 5.8 } do
				box(K, "trim", CAP, x, 30.9, 5.8, 0.45, 4.8, 0.7)
			end
			-- bracket under the balcony
			for _, x in { -4, 4 } do
				K:layer("trim"):color(CAP):prism({ { 0, 0 }, { 0.01, 0 }, { 0.01, 0.01 } }, 0, 0.01)
				box(K, "trim", CAP, x, 23.4, 6, 0.8, 3.6, 2.6, { taper = { 1, 2 } })
			end
		end)
	end
	K:layer("trim"):color("#2f6f78"):hip(0, 35.6, 0, 18, 5.4, 18, { ridge = 0, thick = 0.8, soffit = "#9aa3ad" })
	K:color(DARK):cyl(0, 41, 0, 0.18, 6, 6)
	K:layer("neon"):color("#ff4a3a"):cyl(0, 46.8, 0, 0.45, 0.8, 8)
	-- the stand of the searchlight
	box(K, "trim", DARK, 0, 27.9, 7.3, 1.2, 2.6, 1.2)
	-- ladder up the back
	for _, s in { -1, 1 } do
		box(K, "trim", STEEL, s * 0.9, 0, -5.9, 0.25, 30, 0.25)
	end
	for y = 1, 28 do
		hang(K, "trim", STEEL, 0, y, -5.9, 1.8, 0.2, 0.2)
	end
	return K
end

-- MAIN GATE ----------------------------------------------------------------------------------------------------------
function P.PR_Gate(MK)
	local K = MK.new("PR_Gate")
	K:size(60, 30, 44)
	for _, s in { -1, 1 } do
		box(K, "wall", WALL, s * 18.5, 0, -130, 13, 30, 13)
		box(K, "trim", BASE, s * 18.5, 0, -130, 13.8, 3, 13.8)
		box(K, "trim", STRIPE, s * 18.5, 16, -130, 13.4, 1.1, 13.4)
		hang(K, "trim", CAP, s * 18.5, 30, -130, 15.4, 1.2, 15.4)
		for i = -2, 2 do
			box(K, "wall", WALL, s * 18.5 + i * 3.1, 31.2, -136.8, 1.8, 2, 1)
			box(K, "wall", WALL, s * 18.5 + i * 3.1, 31.2, -123.2, 1.8, 2, 1)
		end
		for _, f in { -1, 1 } do
			for _, y in { 6.5, 20.5 } do
				box(K, "trim", CAP, s * 18.5, y - 0.4, -130 + f * 6.4, 5, 6, 0.6)
				box(K, "clear2", "#1d2a44", s * 18.5, y, -130 + f * 6.6, 4, 5.2, 0.4)
				for i = -1, 1 do
					box(K, "trim", DARK, s * 18.5 + i * 1.1, y, -130 + f * 6.9, 0.22, 5.2, 0.22)
				end
			end
			-- lantern each side of the gate
			box(K, "trim", DARK, s * 13, 13, -130 + f * 6.9, 1.4, 2.8, 0.8)
			box(K, "neon", "#ffdf9e", s * 13, 13.4, -130 + f * 7.2, 0.9, 2, 0.5)
		end
		-- yellow and black buffer at the foot
		for i = 0, 5 do
			box(K, "trim", if i % 2 == 0 then "#e9b52c" else "#20242b", s * 12, i * 0.7, -130, 0.5, 0.7, 13.6)
		end
	end
	hang(K, "wall", WALL, 0, 20, -130, 24, 8, 5)
	hang(K, "trim", CAP, 0, 28, -130, 24, 1, 6.4)
	hang(K, "trim", STRIPE, 0, 19.6, -130, 24, 0.7, 5.6)
	-- the name over the gate, to the street and into the yard
	for _, x in { -22, -12, 12, 22 } do
		box(K, "trim", CAP, x, 30, -131, 1.2, 9, 1.2)
	end
	hang(K, "trim", BASE, 0, 33.6, -132.4, 58, 7.6, 1.2)
	for _, y in { 33.4, 41 } do
		hang(K, "neon", "#ff8b34", 0, y, -133, 58.4, 0.3, 0.3)
	end
	K:sign("VERANO BAY PRISON", 0, 37.4, -133.2, 55, 6, "f", { ink = "#fff4dd", glow = true, font = "Oswald" })
	-- gatehouse booth and barrier outside
	box(K, "wall", TEAL, 30, 0, -144, 9, 3.6, 9)
	hang(K, "clear", "#bfe2f2", 30, 3.6, -144, 8.6, 4.4, 8.6)
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(K, "trim", CAP, 30 + a * 4.3, 3.6, -144 + b * 4.3, 0.5, 4.4, 0.5)
		end
	end
	hang(K, "trim", CAP, 30, 8, -144, 12, 0.8, 12)
	box(K, "trim", STRIPE, 30, 8.8, -144, 11, 0.4, 11)
	box(K, "trim", "#e9b52c", 23.4, 0, -147, 1.2, 3.4, 1.2)
	K:at(CF(23.4, 3, -147) * ANG(0, 0, rad(-62)), function()
		for i = 0, 6 do
			box(K, "trim", if i % 2 == 0 then "#d8372c" else "#f2efe6", -1.5 - i * 3, -0.25, 0, 3, 0.5, 0.4, { bottom = true })
		end
	end)
	return K
end
-- One leaf of the main gate, 11.8 wide, 19.4 high, origin at its bottom middle.
function P.PR_Leaf(MK)
	local K = MK.new("PR_Leaf")
	K:size(12, 2, 20)
	K.collide = { trim = "box" }
	for _, y in { 0.2, 6.4, 12.8, 18.8 } do
		hang(K, "trim", "#3a4350", 0, y, 0, 11.8, 0.8, 0.9)
	end
	for i = 0, 9 do
		box(K, "trim", "#4a5563", -5.5 + i * 11 / 9, 0.2, 0, 0.45, 19.2, 0.45)
	end
	box(K, "trim", "#3a4350", 0, 7, 0, 11, 2.2, 0.35)
	for i = 0, 8 do
		box(K, "trim", if i % 2 == 0 then "#e9b52c" else "#20242b", -4.9 + i * 1.22, 7.3, 0, 1.2, 1.6, 0.6)
	end
	return K
end

-- CELL BLOCK ---------------------------------------------------------------------------------------------------------
local function bunk(K, x, y, z, seed)
	local BLANKET = { "#c96a2b", "#5d6f86", "#7b7f5a", "#8c4a3c" }
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(K, "cells", "#56606d", x + a * 1.7, y, z + b * 3.4, 0.3, 7.6, 0.3)
		end
	end
	for i, h in { 1.4, 5.4 } do
		hang(K, "cells", "#56606d", x, y + h, z, 3.6, 0.35, 7)
		box(K, "cells", "#ded9cc", x, y + h + 0.35, z, 3.3, 0.6, 6.7)
		box(K, "cells", BLANKET[(seed + i) % 4 + 1], x, y + h + 0.5, z - 0.9, 3.5, 0.55, 4.6)
		box(K, "cells", "#f1eee6", x, y + h + 0.95, z + 2.5, 2.6, 0.4, 1.3)
	end
	for r = 1, 5 do
		hang(K, "cells", "#56606d", x + 1.7, y + r * 1.1, z - 2.4, 0.2, 0.2, 1.8)
	end
end
function P.PR_Block(MK)
	local K = MK.new("PR_Block")
	K:size(142, 60, 32)
	local F, UP, H = P.F, P.UP, 27
	local front = { { -6, 6, 0, 11 } }
	for _, x in { -58, -44, -30, -16, 16, 30, 44, 58 } do
		table.insert(front, { x - 3.6, x + 3.6, 16.5, 24 })
	end
	for _, x in { -51, -37, -23, 23, 37, 51 } do
		table.insert(front, { x - 3, x + 3, 4.5, 11 })
	end
	table.sort(front, function(a, b)
		return a[1] < b[1]
	end)
	-- two rows of windows overlap along x, so the wall is drawn in two courses
	local low, high = {}, {}
	for _, h in front do
		table.insert(if h[3] >= 14 then high else low, h)
	end
	local o = { h = H, stripe = 13, floor = "#9ea6a6", seed = 4, ceiling = "#59616a" }
	local doors = { { 72.5, 79.5, 0, 9.6 } }
	shell(K, -70, 70, 70, 128, { h = H, stripe = 13, floor = o.floor, seed = 4, ceiling = o.ceiling, front = low, left = doors, right = doors })
	for _, h in high do -- the upper windows are surface pieces: lit glass behind bars
		local cx, w = (h[1] + h[2]) / 2, h[2] - h[1]
		box(K, "trim", CAP, cx, h[3] - 0.4, 69.8, w + 0.8, h[4] - h[3] + 0.8, 0.5)
		box(K, "neon", "#8fc3dc", cx, h[3], 69.6, w, h[4] - h[3], 0.4)
		box(K, "neon", "#b9deee", cx, h[3], 71.4, w, h[4] - h[3], 0.3)
		for i = 1, 5 do
			box(K, "trim", DARK, h[1] + w * i / 6, h[3], 69.3, 0.22, h[4] - h[3], 0.22)
			box(K, "trim", DARK, h[1] + w * i / 6, h[3], 71.7, 0.22, h[4] - h[3], 0.22)
		end
	end
	-- porch
	hang(K, "trim", CAP, 0, 11.4, 66.6, 18, 0.9, 7)
	hang(K, "trim", STRIPE, 0, 12.3, 63.3, 18, 0.3, 0.4)
	for _, s in { -1, 1 } do
		box(K, "wall", "#c6bfad", s * 8, 0, 64.2, 1.6, 11.4, 1.6)
		box(K, "trim", BASE, s * 8, 0, 64.2, 2.2, 2.4, 2.2)
	end
	K:sign("CELL BLOCK A", 0, 14.6, 69.2, 26, 3, "f", { ink = "#fff4dd", board = BASE, font = "Oswald" })
	-- floor markings
	box(K, "inside", "#e2b63a", 0, F, 103.5, 120, 0.05, 0.6)
	box(K, "inside", "#b9bfbc", 0, F, 88, 112, 0.03, 26)

	-- the two tiers of cells
	hang(K, "tier", "#8b949c", 0, UP - 0.7, 109.2, 138, 0.7, 10.4)
	hang(K, "tier", "#9ea6a6", 0, UP - 0.7, 120.7, 138, 0.7, 12.8)
	hang(K, "tier", STRIPE, 0, UP - 0.75, 103.9, 138, 0.8, 0.25)
	for x = -56, 56, 14 do
		box(K, "tier", "#6f7985", x, F, 104.8, 0.9, UP - 1, 0.9)
	end
	for x = -69, 69, 4.6 do
		if math.abs(x) < 59 or math.abs(x) > 67 then
			box(K, "tier", "#e2b63a", x, UP, 104.3, 0.22, 3.4, 0.22)
		end
	end
	for _, y in { 1.7, 3.3 } do
		hang(K, "tier", "#e2b63a", 0, UP + y, 104.3, 118, 0.22, 0.22)
	end
	for n, c in P.CELLS do
		local x, y = c.x, c.y
		local top = if y < 5 then UP - 0.7 else H - 0.6
		box(K, "tier", "#b9beb8", x - 7, y, 120.8, 0.7, top - y, 12.6)
		if n % 8 == 0 then
			box(K, "tier", "#b9beb8", x + 7, y, 120.8, 0.7, top - y, 12.6)
		end
		-- header with the number, bars left, the door slid open behind them
		hang(K, "tier", TEAL, x, y + 9.6, 114.4, 13.4, top - y - 9.6, 0.8)
		for i = 0, 7 do
			box(K, "bars", DARK, x - 6.3 + i * 1.02, y, 114.4, 0.32, 9.6, 0.32)
		end
		for i = 0, 5 do
			box(K, "bars", "#3a4350", x - 5.4 + i * 1.02, y + 0.3, 115, 0.3, 9, 0.3)
		end
		for _, h in { 0.3, 4.6, 9 } do
			hang(K, "bars", "#3a4350", x - 2.8, y + h, 115, 5.8, 0.4, 0.34)
			hang(K, "bars", DARK, x - 2.8, y + h, 114.4, 7.4, 0.3, 0.4)
		end
		box(K, "bars", DARK, x + 6.4, y, 114.4, 0.4, 9.6, 0.5)
		box(K, "bars", "#d9a32b", x + 0.4, y + 4, 114.9, 0.9, 1.4, 0.6)
		K:sign(`A{n}`, x + 3.6, y + 10.6, 113.95, 3, 1.4, "f", { ink = "#fff4dd", font = "Oswald" })
		-- inside
		bunk(K, x - 4.5, y, 122.6, n)
		box(K, "cells", "#aeb7c0", x + 5.2, y, 125.4, 2, 2, 2.6, { taper = 0.9 })
		K:layer("cells"):color("#c7ced5"):cyl(x + 5, y + 1.4, 123.6, 0.95, 0.6, 12)
		box(K, "cells", "#aeb7c0", x + 5.4, y + 2, 126, 2.2, 2.4, 1.2)
		box(K, "cells", "#dfe9ee", x + 5.4, y + 5.6, 126.5, 1.8, 2.2, 0.12)
		hang(K, "cells", "#8a6b48", x + 1, y + 5.4, 126.2, 3.4, 0.25, 1)
		for i = 0, 3 do
			box(K, "cells", ({ "#b3452f", "#2f6f8c", "#d9a83c", "#5a7d4a" })[i + 1], x - 0.2 + i * 0.5, y + 5.65, 126.2, 0.4, 1.1 + (i % 2) * 0.3, 0.7)
		end
		box(K, "cells", ({ "#d06a4a", "#4a8fa8", "#d9b14a", "#8b6aa8" })[n % 4 + 1], x + 0.8, y + 7.2, 126.62, 1.8, 2, 0.06)
		if y < 5 then
			box(K, "cells", CAP, x - 1.6, y + 8.3, 126.6, 2.6, 1.8, 0.2)
			box(K, "neon", "#a9d6ea", x - 1.6, y + 8.5, 126.5, 2.2, 1.4, 0.12)
		end
		hang(K, "cells", "#59616c", x + 1.5, top - 0.3, 119, 2.6, 0.3, 1.2)
		hang(K, "neon", "#ffe9bd", x + 1.5, top - 0.42, 119, 2.2, 0.12, 0.8)
	end
	-- stairs at both ends
	for _, s in { -1, 1 } do
		local x = s * 63
		for i = 1, 13 do
			hang(K, "tier", "#7a848f", x, F + (i - 1) * (UP - F) / 13, 79.5 + i * 1.9, 7, (UP - F) / 13, 2)
			hang(K, "tier", "#e2b63a", x, F + i * (UP - F) / 13 - 0.05, 78.6 + i * 1.9, 7, 0.08, 0.2)
		end
		for _, e in { -3.6, 3.6 } do
			K:at(CF(x + e, F, 80.4), function()
				local l, h = 24.7, UP - F
				local len = math.sqrt(l * l + h * h)
				K:at(CF(0, h / 2 + 3, l / 2) * ANG(-math.atan2(h, l), 0, 0), function()
					hang(K, "tier", "#e2b63a", 0, 0, 0, 0.22, 0.22, len)
					hang(K, "tier", "#6f7985", 0, -3.2, 0, 0.4, 1, len)
				end)
				for i = 0, 6 do
					box(K, "tier", "#e2b63a", 0, h * i / 6, l * i / 6, 0.2, 3.1, 0.2)
				end
			end)
		end
	end
	-- control desk in the middle, tables around it
	K:at(CF(0, F, 90), function()
		K:layer("trim"):color(BASE):cyl(0, 0, 0, 7, 3.4, 8, { top = "#a9b2bb" })
		K:color(STRIPE):cyl(0, 2.6, 0, 7.12, 0.4, 8)
		K:color("#39424f"):cyl(0, 3.4, 0, 5.4, 0.5, 8)
		for i = 0, 3 do
			K:at(ANG(0, rad(i * 90 + 45), 0), function()
				box(K, "trim", DARK, 0, 3.9, -4, 3.6, 2.4, 0.4)
				box(K, "neon", "#3fb6d8", 0, 4.1, -4.24, 3.2, 2, 0.1)
			end)
		end
		K:layer("trim"):color("#6f7985"):cyl(0, 3.9, 0, 0.8, 9, 10)
		K:color(CAP):cyl(0, 12.6, 0, 3.4, 1, 8, { bottom = true })
		for i = 0, 3 do
			K:at(ANG(0, rad(i * 90), 0), function()
				box(K, "trim", DARK, 0, 11.6, -3.4, 1, 0.9, 1.8, { bottom = true })
				box(K, "neon", "#ff4a3a", 0.3, 11.9, -4.35, 0.25, 0.25, 0.1)
			end)
		end
	end)
	for _, t in { { -42, 84 }, { -22, 95 }, { 22, 95 }, { 42, 84 } } do
		table4(K, t[1], t[2], 9)
	end
	-- wall telephones and a notice board by the door
	for i = 0, 3 do
		local x = 13 + i * 3.4
		box(K, "trim", STEEL, x, 3.6, 71.7, 2.2, 3.4, 0.5)
		box(K, "trim", DARK, x - 0.4, 4.2, 72.1, 0.6, 2, 0.5)
		for k = 0, 2 do
			box(K, "trim", "#e8e4da", x + 0.5, 4.3 + k * 0.5, 72, 0.7, 0.3, 0.1)
		end
	end
	box(K, "trim", "#8a6b48", -18, 4.4, 71.6, 9, 5, 0.3)
	for i = 0, 6 do
		box(K, "trim", ({ "#f2efe6", "#f0d98a", "#bfe0ea" })[i % 3 + 1], -21.4 + (i % 4) * 2.2, 4.9 + math.floor(i / 4) * 2.2, 71.8, 1.6, 1.7, 0.06)
	end
	-- trusses and lamps
	for x = -56, 56, 14 do
		hang(K, "trim", "#6b7480", x, 24.6, 87, 0.7, 0.7, 33)
		for z = 73, 101, 4 do
			hang(K, "trim", "#6b7480", x, 25.2, z, 0.35, 1.4, 0.35)
		end
	end
	for x = -49, 49, 14 do
		strip(K, x, 24, 86, 9, true)
		strip(K, x, UP - 1.1, 109, 8)
	end
	return K
end

-- CAFETERIA ----------------------------------------------------------------------------------------------------------
function P.PR_Mess(MK)
	local K = MK.new("PR_Mess")
	K:size(58, 66, 20)
	local F, H = P.F, 16
	shell(K, -126, -70, 62, 128, { h = H, stripe = 12.6, floor = "#b9ae98", dado = "#c4713a", inside = "#ddd8c9", seed = 9,
		front = { { -122, -112, 4, 11 }, { -103, -93, 0, 10 }, { -85, -75, 4, 11 } }, right = { { 72.5, 79.5, 0, 9.6 } } })
	K:sign("CAFETERIA", -98, 11.4, 61.4, 16, 2, "f", { ink = "#fff4dd", board = BASE, font = "Oswald" })
	for ix = 0, 6 do -- checker
		for iz = 0, 5 do
			if (ix + iz) % 2 == 0 then
				box(K, "floor", "#a59a83", -121 + ix * 7.4, F, 66 + iz * 7, 7.4, 0.03, 7)
			end
		end
	end
	for _, t in { { -113, 74 }, { -113, 86 }, { -113, 98 }, { -96, 86 }, { -96, 98 }, { -81, 88 }, { -81, 100 } } do
		table4(K, t[1], t[2], if t[1] == -81 then 9 else 12)
		for i = -1, 1, 2 do
			box(K, "trim", "#c4713a", t[1] + i * 2.8, F + 3.1, t[2] + 0.7 * i, 2, 0.15, 1.4)
			box(K, "trim", "#7d8f4a", t[1] + i * 2.8 - 0.4, F + 3.25, t[2] + 0.7 * i, 0.7, 0.25, 0.7)
			box(K, "trim", "#e8e4da", t[1] + i * 2.8 + 0.5, F + 3.25, t[2] + 0.7 * i, 0.6, 0.6, 0.6)
		end
	end
	-- serving line
	box(K, "trim", STEEL, -99, F, 108, 34, 3.2, 3)
	box(K, "trim", "#aab3bd", -99, F + 3.2, 107.6, 34.4, 0.25, 4)
	for i = 0, 6 do
		local x = -113 + i * 4.6
		box(K, "trim", DARK, x, F + 3.46, 108.2, 3.6, 0.06, 2)
		box(K, "trim", ({ "#8d5a34", "#d8a83c", "#6f8a46", "#e4d9b8", "#b3452f", "#c98a54", "#7a4a2c" })[i + 1], x, F + 3.5, 108.2, 3.2, 0.3, 1.6)
	end
	hang(K, "clear", "#bfe2f2", -99, F + 4.4, 106.4, 33, 1.8, 0.1)
	hang(K, "trim", STEEL, -99, F + 6.2, 107.4, 34, 0.25, 2.4)
	hang(K, "neon", "#ffcf86", -99, F + 6.05, 107.6, 32, 0.15, 0.6)
	for _, x in { -115.6, -99, -82.4 } do
		box(K, "trim", STEEL, x, F + 3.4, 107.4, 0.3, 2.9, 0.3)
	end
	-- kitchen
	wall(K, "inside", "#ddd8c9", -125, -71, 113, 0.6, F + 9, H - 0.6)
	K:sign("TODAY: MYSTERY STEW", -99, 12, 112.6, 24, 2.4, "f", { ink = "#ffcf6a", board = "#2b2f2c", font = "PermanentMarker" })
	for i = 0, 2 do
		local x = -118 + i * 8
		box(K, "trim", "#c3cad1", x, F, 124, 7, 3.6, 4.4)
		for a = -1, 1, 2 do
			K:layer("trim"):color(DARK):cyl(x + a * 1.7, F + 3.6, 124, 1.2, 0.12, 12)
			K:color("#a7b0b9"):cyl(x + a * 1.7, F + 3.7, 124, 1.35, if (i + a) % 2 == 0 then 2.4 else 1.2, 14)
		end
		for k = 0, 3 do
			box(K, "trim", DARK, x - 2.4 + k * 1.6, F + 3, 121.7, 0.4, 0.4, 0.2)
		end
	end
	hang(K, "trim", "#aab3bd", -110, F + 9.5, 124, 25, 3.4, 5)
	for i = 0, 1 do
		box(K, "trim", "#dfe4e8", -92 + i * 6, F, 124.4, 5.4, 8.6, 4)
		box(K, "trim", STEEL, -90 + i * 6, F + 3, 122.2, 0.3, 3, 0.4)
	end
	box(K, "trim", "#8a6b48", -76, F, 121, 5, 4, 5)
	box(K, "trim", "#a2794c", -76, F + 4, 121, 4, 3, 4, { yaw = 14 })
	-- bins and a drinks machine
	for i = 0, 1 do
		K:layer("trim"):color("#3d6b4c"):cyl(-73.5, F, 104 + i * 3, 1.2, 3.4, 12)
		K:color(DARK):cyl(-73.5, F + 3.4, 104 + i * 3, 1.3, 0.3, 12)
	end
	box(K, "trim", "#b8322a", -123.6, F, 104, 3, 8, 4.6)
	box(K, "neon", "#ffe2b0", -122, F + 2.4, 104, 0.12, 4.8, 3.8)
	for _, z in { 74, 86, 98 } do
		for _, x in { -113, -96, -81 } do
			strip(K, x, H - 1.4, z, 8)
		end
	end
	strip(K, -110, H - 1.4, 118, 8)
	strip(K, -86, H - 1.4, 118, 8)
	return K
end

-- LAUNDRY AND PLATE SHOP ---------------------------------------------------------------------------------------------
P.DRAIN = { 111, 119, 108, 116 } -- the hole in the laundry floor: x0, x1, z0, z1
function P.PR_Works(MK)
	local K = MK.new("PR_Works")
	K:size(58, 66, 20)
	local F, H = P.F, 16
	shell(K, 70, 126, 62, 128, { h = H, stripe = 12.6, floor = "#8f959b", dado = "#3f6f8c", inside = "#cfd4d2", seed = 14, hole = P.DRAIN,
		front = { { 75, 85, 4, 11 }, { 92, 104, 0, 11 }, { 112, 122, 4, 11 } }, left = { { 72.5, 79.5, 0, 9.6 } } })
	K:sign("LAUNDRY AND WORKSHOP", 98, 12, 61.4, 26, 2, "f", { ink = "#fff4dd", board = BASE, font = "Oswald" })
	wall(K, "inside", "#cfd4d2", 71, 125, 95, 0.7, F, H - 0.6, { { 92, 104, 0, 10 } })
	-- laundry: washers with round doors, dryers over them
	for i = 0, 4 do
		local x = 75 + i * 5.6
		for t = 0, 1 do
			local y = F + t * 5.4
			box(K, "trim", if t == 0 then "#e6eaed" else "#cdd4da", x, y, 124.4, 5.2, 5.2, 4.6)
			box(K, "trim", "#3f6f8c", x, y + 4.2, 122, 4.8, 0.7, 0.2)
			K:at(CF(x, y + 2.2, 122) * ANG(0, rad(90), 0), function()
				K:layer("trim"):color("#8f98a4"):wheel(0, 0, 0, 1.6, 0.4, 18)
				K:color("#2c4a63"):wheel(0.12, 0, 0, 1.25, 0.4, 18)
			end)
			box(K, "neon", if (i + t) % 2 == 0 then "#6be28a" else "#ffb347", x + 1.8, y + 4.4, 121.85, 0.3, 0.3, 0.1)
		end
	end
	box(K, "trim", "#a2794c", 82, F, 110, 14, 3, 5)
	box(K, "trim", "#c39a63", 82, F + 3, 110, 14.6, 0.35, 5.6)
	for i = 0, 4 do
		for k = 0, 1 + i % 3 do
			box(K, "trim", if (i + k) % 2 == 0 then "#f1eee6" else "#e07a34", 77 + i * 2.5, F + 3.35 + k * 0.45, 110, 2, 0.42, 3)
		end
	end
	-- sheets on a line
	for _, x in { 90, 106 } do
		box(K, "trim", DARK, x, F, 104, 0.4, 10, 0.4)
	end
	hang(K, "trim", DARK, 98, F + 9.6, 104, 16, 0.12, 0.12)
	for i = 0, 3 do
		hang(K, "cloth", if i % 2 == 0 then "#f1eee6" else "#dfe5e6", 92 + i * 4, F + 3.4 + (i % 2) * 0.6, 104 + (i % 2) * 0.08, 3.5, 6.2 - (i % 2) * 0.6, 0.12)
	end
	-- round the drain
	for _, s in { -1, 1 } do
		box(K, "trim", "#e2b63a", 115 + s * 4.5, F, 112, 1, 0.05, 10)
		box(K, "trim", "#e2b63a", 115, F, 112 + s * 4.5, 8, 0.05, 1)
	end
	for i = 0, 2 do
		K:layer("trim"):color("#4f7f9c"):cyl(122.4, F, 100 + i * 3, 1.2, 3.6, 12)
	end
	-- plate shop: two presses, a belt, stacks of plates
	for i = 0, 1 do
		local x = 80 + i * 14
		box(K, "trim", TEAL, x, F, 88.4, 7, 3.4, 6)
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(K, "trim", STEEL, x + a * 2.8, F + 3.4, 88.4 + b * 2.2, 0.7, 6, 0.7)
			end
		end
		box(K, "trim", "#e2b63a", x, F + 9.4, 88.4, 7, 2, 6, { bottom = true })
		box(K, "trim", STEEL, x, F + 6.4, 88.4, 1.4, 3, 1.4)
		hang(K, "trim", DARK, x, F + 5.4, 88.4, 4.4, 1, 3.4)
		box(K, "trim", "#f1eee6", x, F + 3.4, 88.4, 3, 0.12, 1.6)
		box(K, "neon", "#ff4a3a", x + 3, F + 2.4, 85.35, 0.5, 0.5, 0.1)
		box(K, "neon", "#6be28a", x + 2.2, F + 2.4, 85.35, 0.5, 0.5, 0.1)
	end
	box(K, "trim", DARK, 114, F, 86, 4, 2.8, 14)
	box(K, "trim", "#39424f", 114, F + 2.8, 86, 3.4, 0.2, 14)
	for i = 0, 3 do
		box(K, "trim", ({ "#f1eee6", "#f0d98a", "#bfe0ea", "#f1eee6" })[i + 1], 114, F + 3, 81 + i * 3.2, 2.6, 0.1, 1.4)
		box(K, "trim", "#2f5d86", 114, F + 3.1, 81 + i * 3.2, 1.7, 0.04, 0.5)
	end
	for r = 0, 3 do
		hang(K, "trim", "#59616c", 73.4, F + 1 + r * 2.4, 88, 2.4, 0.25, 10)
		for i = 0, 5 do
			box(K, "trim", ({ "#f1eee6", "#f0d98a", "#bfe0ea" })[(i + r) % 3 + 1], 73.4, F + 1.25 + r * 2.4, 84 + i * 1.6, 1.6, 0.4 + ((i + r) % 3) * 0.4, 1.2)
		end
	end
	for i = 0, 5 do
		box(K, "trim", if i % 2 == 0 then "#4f7f7c" else "#5d8f8b", 107 + i * 2.6, F, 65, 2.5, 7.6, 2.4)
		box(K, "trim", DARK, 107.8 + i * 2.6, F + 3.6, 66.3, 0.25, 0.9, 0.2)
	end
	for _, x in { 82, 98, 114 } do
		strip(K, x, H - 1.4, 78, 8)
		strip(K, x, H - 1.4, 110, 8)
	end
	return K
end

-- ADMINISTRATION -----------------------------------------------------------------------------------------------------
P.STAFF_IN = { 80, 88 } -- keycard door from the yard (z = -88) and to the street (z = -131)
P.STAFF_OUT = { 96, 104 }
function P.PR_Admin(MK)
	local K = MK.new("PR_Admin")
	K:size(66, 46, 30)
	local F, H = P.F, 24
	local yard = { { 66, 74, 4, 10.4 }, { P.STAFF_IN[1], P.STAFF_IN[2], 0, 10 }, { 94, 102, 4, 10.4 }, { 108, 116, 4, 10.4 } }
	local street = { { 66, 74, 4, 10.4 }, { 80, 88, 4, 10.4 }, { P.STAFF_OUT[1], P.STAFF_OUT[2], 0, 10 }, { 110, 118, 4, 10.4 } }
	shell(K, 60, 125, -131.2, -88, { h = H, stripe = 12.8, floor = "#a08a6a", dado = "#6b5a48", inside = "#d9d2c2", seed = 21, front = street, back = yard })
	hang(K, "inside", "#cfc9ba", 92.5, 12, -109.6, 62, 0.6, 41)
	for _, f in { { -131.2, -1 }, { -88, 1 } } do
		for i = 0, 5 do
			local x = 67 + i * 10.2
			box(K, "trim", CAP, x, 15.4, f[1] + f[2] * 0.1, 6.4, 6.2, 0.5)
			box(K, "neon", if i % 3 == 0 then "#ffd9a0" else "#5d7f96", x, 15.8, f[1] + f[2] * 0.3, 5.6, 5.4, 0.3)
			box(K, "trim", CAP, x, 15.8, f[1] + f[2] * 0.4, 0.4, 5.4, 0.4)
		end
	end
	K:sign("STAFF ONLY", 84, 11.2, -87.3, 9, 1.4, "k", { ink = "#ffffff", board = "#b8322a", font = "Oswald" })
	K:sign("OFFICE", 100, 11.4, -131.9, 20, 1.7, "f", { ink = "#fff4dd", board = BASE, font = "Oswald" })
	-- reception counter, visiting booths, lockers, desk
	box(K, "trim", "#6b5a48", 73, F, -108, 1.6, 4, 20)
	box(K, "trim", "#c39a63", 73, F + 4, -108, 2.4, 0.4, 20.6)
	hang(K, "clear", "#bfe2f2", 73, F + 4.4, -108, 0.12, 5, 20)
	for i = 0, 3 do
		local z = -116 + i * 5.2
		box(K, "trim", "#56606d", 70.4, F, z, 1.9, 2, 1.9)
		box(K, "trim", DARK, 73.9, F + 4.4, z, 0.5, 1.6, 0.6)
		box(K, "trim", "#56606d", 76.2, F, z, 1.9, 2, 1.9)
	end
	for i = 0, 7 do
		box(K, "trim", if i % 2 == 0 then BASE else "#39496a", 121.8, F, -124 + i * 3.4, 2.6, 7.8, 3.2)
		box(K, "trim", STEEL, 120.4, F + 3.6, -123.2 + i * 3.4, 0.2, 1, 0.25)
	end
	box(K, "trim", "#8a6b48", 109, F, -106, 10, 3.2, 4.4)
	box(K, "trim", "#a2794c", 109, F + 3.2, -106, 10.6, 0.3, 5)
	for i = 0, 2 do
		box(K, "trim", DARK, 106 + i * 3, F + 3.5, -105.4, 2.6, 1.9, 0.3)
		box(K, "neon", "#3fb6d8", 106 + i * 3, F + 3.7, -105.6, 2.3, 1.5, 0.1)
	end
	box(K, "trim", DARK, 109, F + 1.6, -102.4, 2.2, 0.4, 2.2, { bottom = true })
	box(K, "trim", DARK, 109, F + 2, -101.4, 2.2, 2.6, 0.4)
	K:layer("trim"):color(DARK):cyl(109, F, -102.4, 0.25, 1.6, 8)
	for i, x in { 84, 98, 112 } do
		strip(K, x, 11.4, -116, 8)
		strip(K, x, 11.4, -100, 8)
	end
	-- flag
	K:layer("trim"):color("#c9ced4"):cyl(56, 0, -120, 0.25, 34, 8)
	hang(K, "cloth", "#2f7f86", 51.6, 27.6, -120, 8.4, 5.4, 0.15)
	hang(K, "cloth", "#ffb04a", 51.6, 29.6, -120, 8.5, 1.4, 0.2)
	return K
end

-- THE YARD -----------------------------------------------------------------------------------------------------------
function P.PR_Yard(MK)
	local K = MK.new("PR_Yard")
	K:size(250, 220, 40)
	K.collide = { ground = "none" }
	local function flat(col, x, z, w, d, y)
		box(K, "ground", col, x, 0, z, w, y or 0.06, d)
	end
	-- running track round the middle, grass inside it
	local function ring(r, half, col, y)
		local pts = {}
		for i = 0, 12 do
			local a = rad(-90 + i * 15)
			table.insert(pts, { half + math.cos(a) * r, math.sin(a) * r })
		end
		for i = 0, 12 do
			local a = rad(90 + i * 15)
			table.insert(pts, { -half + math.cos(a) * r, math.sin(a) * r })
		end
		K:layer("ground"):color(col):prism(pts, 0, y)
	end
	K:at(CF(-26, 0, 4), function()
		ring(43, 34, "#b8653a", 0.05)
		for i = 1, 3 do
			ring(43 - i * 3 + 0.12, 34, "#efe6d2", 0.05 + i * 0.012)
			ring(43 - i * 3 - 0.12, 34, "#b8653a", 0.056 + i * 0.012)
		end
		ring(31, 34, "#7fa35a", 0.12)
		-- five-a-side goals and lines on the grass
		for _, l in { { 0, 0, 0.5, 50 }, { -50, 0, 0.5, 20 }, { 50, 0, 0.5, 20 }, { 0, -25, 100, 0.5 }, { 0, 25, 100, 0.5 } } do
			box(K, "ground", "#e9ecdf", l[1], 0, l[2], l[3], 0.15, l[4])
		end
		for _, s in { -1, 1 } do
			for _, z in { -5, 5 } do
				box(K, "trim", "#e8ecef", s * 52, 0, z, 0.4, 6, 0.4)
			end
			hang(K, "trim", "#e8ecef", s * 52, 5.7, 0, 0.4, 0.4, 10)
			for i = 0, 8 do
				box(K, "trim", "#c9d0d6", s * 54, 0, -4.4 + i * 1.1, 0.1, 5.4, 0.1)
			end
			for i = 0, 4 do
				hang(K, "trim", "#c9d0d6", s * 54, 0.6 + i * 1.1, 0, 0.1, 0.1, 9.6)
			end
		end
	end)
	-- basketball court
	K:at(CF(82, 0, -46), function()
		flat("#3f7f8c", 0, 0, 62, 44, 0.08)
		for _, l in { { 0, -20, 56, 0.5 }, { 0, 20, 56, 0.5 }, { -28, 0, 0.5, 40.5 }, { 28, 0, 0.5, 40.5 }, { 0, 0, 0.5, 40 } } do
			box(K, "ground", "#f1eee6", l[1], 0, l[2], l[3], 0.11, l[4])
		end
		for _, s in { -1, 1 } do
			box(K, "ground", "#d9703a", s * 21, 0, 0, 14, 0.1, 13)
			K:layer("trim"):color(DARK):cyl(s * 30.5, 0, 0, 0.45, 11, 10)
			box(K, "trim", BASE, s * 30.5, 0, 0, 2, 3, 2)
			hang(K, "trim", DARK, s * 29.4, 10.4, 0, 2.6, 0.4, 0.4)
			hang(K, "trim", "#f1eee6", s * 28.1, 9, 0, 0.35, 4.4, 6.6)
			hang(K, "trim", "#d8372c", s * 27.9, 9.8, 0, 0.3, 0.25, 2.4)
			hang(K, "trim", "#d8372c", s * 27.9, 11.6, 0, 0.3, 0.25, 2.4)
			for i = 0, 11 do
				local a = rad(i * 30)
				hang(K, "trim", "#e6782a", s * 26.7 + math.cos(a), 9.7, math.sin(a), 0.4, 0.2, 0.4)
			end
		end
	end)
	-- weights under a shade roof
	K:at(CF(82, 0, 14), function()
		flat("#5b6470", 0, 0, 44, 26, 0.1)
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(K, "trim", BASE, a * 21, 0, b * 12, 0.9, 11, 0.9)
			end
		end
		K:layer("trim"):color("#c4713a"):gable(0, 11, 0, 46, 4, 28, { thick = 0.5, soffit = "#d9cfb8" })
		for i = 0, 4 do
			local x = -16 + i * 8
			box(K, "trim", DARK, x, 1.5, 1, 1.7, 0.5, 6, { bottom = true })
			box(K, "trim", "#59616c", x, 0, 3, 0.4, 1.5, 0.4)
			box(K, "trim", "#59616c", x, 0, -1, 0.4, 1.5, 0.4)
			for _, s in { -1, 1 } do
				box(K, "trim", "#d9a32b", x + s * 1.7, 0, 3.6, 0.35, 4.6, 0.35)
			end
			hang(K, "trim", "#c3cad1", x, 4.2, 3.3, 7, 0.2, 0.2)
			for _, s in { -1, 1 } do
				K:layer("trim"):color(DARK):wheel(x + s * 2.8, 4.3, 3.3, 1.3 - (i % 2) * 0.3, 0.7, 16)
				K:color("#b8322a"):wheel(x + s * 3.3, 4.3, 3.3, 0.8, 0.25, 14)
			end
		end
		box(K, "trim", "#59616c", 0, 0, -9.6, 26, 0.6, 1.8)
		box(K, "trim", "#59616c", 0, 2, -9.2, 26, 0.3, 1.6, { bottom = true })
		for i = 0, 9 do
			for _, y in { 0.95, 2.65 } do
				for _, s in { -1, 1 } do
					K:layer("trim"):color(DARK):wheel(-11.7 + i * 2.6 + s * 0.55, y, -9.4, 0.42, 0.5, 8)
				end
				hang(K, "trim", "#c3cad1", -11.7 + i * 2.6, y - 0.1, -9.4, 0.9, 0.2, 0.2)
			end
		end
		-- pull-up frame
		for _, x in { -20, -14, -8 } do
			box(K, "trim", "#d9a32b", x, 0, -4.6, 0.4, 8.4, 0.4)
		end
		hang(K, "trim", "#c3cad1", -14, 8, -4.6, 12, 0.25, 0.25)
	end)
	-- stands looking at the pitch
	for _, b in { { -26, -50, 0 }, { -98, 4, -90 }, { -26, 57, 180 } } do
		K:at(CF(b[1], 0, b[2]) * ANG(0, rad(b[3]), 0), function()
			for r = 0, 3 do
				box(K, "trim", "#7a848f", 0, 0, -r * 2.6 - 1, 34, 1.6 * (r + 1) - 0.4, 0.5)
				hang(K, "trim", if r % 2 == 0 then "#c4713a" else "#a85f30", 0, 1.6 * (r + 1) - 0.4, -r * 2.6 - 1.2, 34, 0.4, 1.8)
				if r > 0 then
					hang(K, "trim", "#8f98a4", 0, 1.6 * r - 0.4, -r * 2.6 + 0.4, 34, 0.3, 1.6)
				end
			end
			for _, s in { -1, 1 } do
				box(K, "trim", "#59616c", s * 17, 0, -8.8, 0.4, 9, 0.4)
				box(K, "trim", "#59616c", s * 17, 0, -4.9, 0.3, 4.4, 8)
			end
			hang(K, "trim", "#d9a32b", 0, 8.8, -9.6, 34.4, 0.3, 0.3)
			hang(K, "trim", "#d9a32b", 0, 7.4, -9.6, 34.4, 0.3, 0.3)
		end)
	end
	-- picnic tables with parasols, by the cell block
	for i, t in { { 44, 48 }, { 60, 52 }, { -104, 48 }, { -86, 50 }, { 30, 42 } } do
		K:at(CF(t[1], 0, t[2]) * ANG(0, rad(i * 27), 0), function()
			hang(K, "trim", "#b48a56", 0, 2.7, 0, 7, 0.35, 3.2)
			for _, s in { -1, 1 } do
				hang(K, "trim", "#a2794c", 0, 1.5, s * 3, 7, 0.3, 1.3)
				box(K, "trim", "#59616c", s * 2.6, 0, 0, 0.4, 2.7, 5.8)
			end
			K:layer("trim"):color("#c3cad1"):cyl(0, 3, 0, 0.16, 7, 8)
			for k = 0, 7 do
				local a, b = rad(k * 45), rad(k * 45 + 45)
				K:color(if k % 2 == 0 then "#e6782a" else "#f1eee6")
				local top, p, q = V(0, 10.4, 0), V(math.cos(a) * 5, 8.6, math.sin(a) * 5), V(math.cos(b) * 5, 8.6, math.sin(b) * 5)
				K:tri(top, q, p)
				K:tri(top, p, q)
			end
		end)
	end
	-- phone kiosks along the block, planters, floodlight masts, keep-back line
	for i = 0, 2 do
		K:at(CF(-36 + i * 6, 0, 66), function()
			box(K, "trim", BASE, 0, 0, 0, 3.6, 8.4, 1.2)
			hang(K, "trim", "#2f7f86", 0, 8.4, -0.8, 4.4, 0.5, 3.4)
			box(K, "trim", STEEL, 0, 3.4, -0.75, 1.8, 2.8, 0.4)
			box(K, "trim", DARK, -0.4, 3.9, -1.05, 0.5, 1.8, 0.4)
			box(K, "neon", "#ffe9bd", 0, 7, -0.65, 2.8, 0.7, 0.1)
		end)
	end
	for _, p in { { -14, 65 }, { 14, 65 }, { 40, 65 }, { -56, 65 }, { 34, -122 }, { -34, -122 } } do
		box(K, "trim", "#a9a392", p[1], 0, p[2], 6, 2, 4, { taper = 1.06 })
		box(K, "trim", "#54412f", p[1], 1.8, p[2], 5.6, 0.25, 3.6)
		for k = -1, 1 do
			K:layer("trim"):color(if k == 0 then "#4f8a45" else "#679f4d"):blob(p[1] + k * 1.7, 2.8, p[2], 1.4, 1.3, 1.3, k + 5, 0.2)
		end
	end
	for _, m in { { -112, -112 }, { 44, -78 }, { 116, 48 }, { -112, 52 } } do
		K:layer("trim"):color("#6f7985"):cyl(m[1], 0, m[2], 0.7, 34, 10, { r2 = 0.45 })
		box(K, "trim", BASE, m[1], 0, m[2], 2.6, 2.4, 2.6)
		hang(K, "trim", DARK, m[1], 33.4, m[2], 8, 0.5, 1)
		for k = -1, 1 do
			local yaw = math.atan2(-m[1], -m[2])
			K:at(CF(m[1] + k * 2.6, 34, m[2]) * ANG(0, yaw, 0) * ANG(rad(28), 0, 0), function()
				box(K, "trim", DARK, 0, 0, 0, 2.2, 1.9, 0.8, { bottom = true })
				box(K, "neon", "#fff3d6", 0, 0.2, 0.44, 1.8, 1.5, 0.1)
			end)
		end
	end
	for _, s in { -1, 1 } do
		flat("#e2b63a", s * 118, -14, 0.7, 208, 0.05)
		flat("#e2b63a", if s < 0 then -71 else 37, -118, if s < 0 then 94 else 36, 0.7, 0.05)
	end
	-- the vegetable patch the inmates keep, behind a low fence
	for r = 0, 2 do
		for c = 0, 3 do
			local x, z = -101 + c * 15, -112 + r * 9
			box(K, "trim", "#8a6b48", x, 0, z, 12.4, 1.3, 5.4)
			box(K, "trim", "#54412f", x, 1.2, z, 11.6, 0.25, 4.6)
			for i = -2, 2 do
				local kind = (r + c) % 4
				if kind == 0 then
					K:layer("trim"):color("#5f9a4a"):blob(x + i * 2.2, 2, z, 0.9, 0.8, 0.9, i + c, 0.2)
				elseif kind == 1 then
					box(K, "trim", "#8a6b48", x + i * 2.2, 1.4, z, 0.15, 3.4, 0.15)
					K:layer("trim"):color("#4f8a45"):blob(x + i * 2.2, 3, z, 0.7, 1.4, 0.7, i + r, 0.2)
					box(K, "trim", "#d8372c", x + i * 2.2 + 0.5, 3, z - 0.5, 0.5, 0.5, 0.5)
				elseif kind == 2 then
					K:layer("trim"):color("#e07a34"):blob(x + i * 2.2, 1.9, z, 0.8, 0.6, 0.8, i + 9, 0.12)
				else
					box(K, "trim", "#8fbf5a", x + i * 2.2, 1.4, z, 0.5, 1.4, 3.4, { taper = 0.4 })
				end
			end
		end
	end
	for x = -110, -46, 8 do
		box(K, "trim", "#a2794c", x, 0, -86, 0.5, 2.6, 0.5)
	end
	hang(K, "trim", "#a2794c", -78, 1.9, -86, 64, 0.35, 0.25)
	box(K, "trim", "#59616c", -44, 0, -104, 7, 6.4, 6, { top = "#7f4a30" })
	box(K, "trim", "#3a4350", -44, 0, -100.9, 2.8, 5, 0.3)
	-- the road in from the gate
	flat("#59616c", 0, -94, 24, 70, 0.07)
	for i = 0, 5 do
		flat("#f1eee6", 0, -124 + i * 11, 0.7, 6, 0.1)
	end
	for i = 0, 7 do
		flat("#f1eee6", -8.8 + i * 2.5, -64, 1.3, 7, 0.1)
	end
	return K
end

-- STORM DRAIN: from the laundry floor, under the east wall, up a flight of steps outside -------------------------------
P.TUNNEL = { x0 = 109, x1 = 148, x2 = 166, z = 112, half = 3.6, floor = -9.4, top = -2.2 }
function P.PR_Drain(MK)
	local K = MK.new("PR_Drain")
	K:size(70, 30, 12)
	local t = P.TUNNEL
	local C1, C2 = "#7d827f", "#8d928e"
	local len, cx = t.x2 - t.x0, (t.x0 + t.x2) / 2
	box(K, "wall", "#5f6562", cx, t.floor - 3, t.z, len + 6, 3, 14)
	for _, s in { -1, 1 } do
		box(K, "wall", C1, cx, t.floor, t.z + s * (t.half + 1.7), len + 6, -0.3 - t.floor, 3.4)
	end
	box(K, "wall", C1, t.x0 - 1.5, t.floor, t.z, 3, -0.3 - t.floor, t.half * 2)
	-- roof, open under the laundry's hole
	local d = P.DRAIN
	box(K, "wall", C2, (t.x0 + d[1]) / 2, t.top, t.z, d[1] - t.x0, 1.9, 14, { bottom = true })
	box(K, "wall", C2, (d[2] + t.x1) / 2, t.top, t.z, t.x1 - d[2], 1.9, 14, { bottom = true })
	for _, s in { -1, 1 } do
		for i = 0, 6 do
			box(K, "trim", "#6b706d", t.x0 + 4 + i * 6, t.floor, t.z + s * (t.half - 0.2), 0.9, t.top - t.floor, 0.5)
		end
		-- pipes along the walls
		K:layer("trim"):color(if s < 0 then "#8a5a3a" else "#55606b"):wheel((d[2] + t.x1) / 2, t.top - 1.1, t.z + s * (t.half - 0.6), 0.45, t.x1 - d[2], 10)
	end
	box(K, "trim", "#4f8f86", (t.x0 + t.x1) / 2, t.floor, t.z, t.x1 - t.x0, 0.12, 2.2)
	-- ladder below the hole
	for _, s in { -1, 1 } do
		box(K, "trim", STEEL, d[1] + 0.7, t.floor, t.z + s * 0.9, 0.25, 9.2, 0.25)
	end
	for y = 1, 8 do
		hang(K, "trim", STEEL, d[1] + 0.7, t.floor + y, t.z, 0.2, 0.2, 1.8)
	end
	-- steps up into the open
	local steps = 10
	for i = 1, steps do
		box(K, "wall", if i % 2 == 0 then C1 else C2, t.x1 + (i - 0.5) * 1.8, t.floor, t.z, 1.82, -t.floor * i / steps, t.half * 2)
	end
	-- parapet, apron and rail outside
	local ox = (t.x1 + t.x2) / 2
	for _, s in { -1, 1 } do
		box(K, "wall", "#a9a392", ox - 0.4, -0.6, t.z + s * (t.half + 0.7), t.x2 - t.x1 + 0.8, 2, 1.4)
		box(K, "wall", "#9aa09c", (131.4 + t.x2 + 6) / 2, -0.6, t.z + s * (t.half + 7), t.x2 + 6 - 131.4, 0.72, 11.4)
		for i = 0, 4 do
			box(K, "trim", "#d9a32b", t.x1 + i * 4.4, 1.4, t.z + s * (t.half + 0.7), 0.25, 2.4, 0.25)
		end
		hang(K, "trim", "#d9a32b", ox, 3.6, t.z + s * (t.half + 0.7), t.x2 - t.x1, 0.25, 0.25)
	end
	box(K, "wall", "#9aa09c", (131.4 + t.x1 - 1.4) / 2, -0.6, t.z, t.x1 - 1.4 - 131.4, 0.72, t.half * 2 + 3)
	box(K, "wall", "#a9a392", t.x1 - 0.7, -0.6, t.z, 1.4, 2, t.half * 2 + 2.8)
	box(K, "wall", "#9aa09c", t.x2 + 3, -0.6, t.z, 6, 0.72, t.half * 2 + 3)
	return K
end

-- LOOSE PIECES (origin on the floor in the middle) -------------------------------------------------------------------
function P.PR_Door(MK) -- a steel service door, 9 wide, 10.4 high
	local K = MK.new("PR_Door")
	K:size(9, 2, 11)
	K.collide = { trim = "box" }
	hang(K, "trim", "#5d6b7c", 0, 0.1, 0, 9, 10.3, 0.7)
	for i = 0, 4 do
		hang(K, "trim", "#4c5868", 0, 0.8 + i * 2, 0, 8, 0.5, 1)
	end
	for i = 0, 6 do
		hang(K, "trim", if i % 2 == 0 then "#e9b52c" else "#20242b", -3.6 + i * 1.2, 4.4, 0, 1.2, 1, 1.1)
	end
	return K
end
function P.PR_KeyDoor(MK) -- 7.2 wide, 9.6 high, with a window
	local K = MK.new("PR_KeyDoor")
	K:size(8, 2, 10)
	K.collide = { trim = "box", clear = "none" }
	for _, s in { -1, 1 } do
		hang(K, "trim", "#39496a", s * 2.9, 0.1, 0, 1.4, 9.4, 0.6)
	end
	hang(K, "trim", "#39496a", 0, 0.1, 0, 4.4, 5, 0.6)
	hang(K, "trim", "#39496a", 0, 8.4, 0, 4.4, 1.1, 0.6)
	hang(K, "clear", "#bfe2f2", 0, 5.1, 0, 4.4, 3.3, 0.15)
	hang(K, "trim", STEEL, 2.8, 3.8, 0, 0.4, 1.6, 1.2)
	hang(K, "trim", "#b8322a", 0, 2.6, 0, 4, 0.6, 0.7)
	return K
end
function P.PR_Crack(MK) -- the weak piece of the east wall: 12 wide, 11 high, 2.2 thick, faces -Z to the yard
	local K = MK.new("PR_Crack")
	K:size(12, 4, 11)
	K.collide = { wall = "box", trim = "none" }
	hang(K, "wall", "#bdb6a5", 0, 0, 0, 12, 11, 2.2)
	for _, f in { -1, 1 } do
		hang(K, "trim", BASE, 0, 0, f * 1.2, 12, 1.9, 0.35)
		-- patches of brick showing, and the crack
		for _, p in { { -2.6, 5.6, 4, 2.4 }, { 1.6, 3.2, 4.6, 2.2 }, { 2.4, 7.4, 3, 1.6 } } do
			hang(K, "trim", "#7c4a36", p[1], p[2], f * 1.05, p[3], p[4], 0.2)
			for r = 0, 3 do
				for c = 0, 3 do
					if p[2] + r * 0.6 + 0.5 <= p[2] + p[4] then
						hang(K, "trim", if (r + c) % 2 == 0 then "#a8644a" else "#965640", p[1] - p[3] / 2 + (c + 0.5) * p[3] / 4, p[2] + 0.08 + r * 0.6, f * 1.1, p[3] / 4 - 0.12, 0.48, 0.2)
					end
				end
			end
		end
		local at = V(-4.4, 1.2, 0)
		for i, s in { { 1.6, 1.8 }, { -0.8, 1.4 }, { 2.2, 1.3 }, { 1.2, 1.9 }, { -0.7, 1.3 }, { 2.1, 1.5 }, { 1.4, 1 } } do
			local to = at + V(s[1], s[2], 0)
			local mid, l = (at + to) / 2, (to - at).Magnitude
			K:at(CF(mid.X, mid.Y, f * 1.24) * ANG(0, 0, math.atan2(s[2], s[1])), function()
				hang(K, "trim", "#26221f", 0, -0.14, 0, l + 0.2, 0.34, 0.12)
				hang(K, "trim", "#26221f", l * 0.2, 0.1, 0, 0.2, 1 + i % 2, 0.12)
			end)
			at = to
		end
	end
	for i, r in { { -3.6, 1.2 }, { -1.4, 0.8 }, { 1.2, 1.3 }, { 3.6, 0.9 } } do
		box(K, "trim", "#a39c8b", r[1], 0, -2.4 - (i % 2) * 0.7, r[2], r[2] * 0.7, r[2], { yaw = i * 31, taper = 0.7 })
	end
	return K
end
function P.PR_Fuse(MK) -- the fuse box on the wall, faces +Z, origin at its foot
	local K = MK.new("PR_Fuse")
	K:size(5, 3, 9)
	box(K, "box", "#d9a32b", 0, 2.4, 0, 3.6, 4.6, 1.3, { bottom = true })
	box(K, "box", "#b98722", 0, 2.7, 0.7, 3.1, 4, 0.15)
	K:layer("box"):color("#20242b"):prism({ { 0, 0 }, { 0.01, 0 }, { 0.01, 0.01 } }, 0, 0.01)
	-- the bolt
	K:poly({ V(0.3, 6.2, 0.82), V(-0.8, 4.5, 0.82), V(0, 4.5, 0.82) })
	K:poly({ V(-0.3, 3, 0.82), V(0.8, 4.8, 0.82), V(-0.1, 4.8, 0.82) })
	for _, x in { -0.9, 0, 0.9 } do
		K:layer("pipe"):color("#6f7985"):cyl(x, 7, 0, 0.25, 13, 8)
		box(K, "pipe", DARK, x, 11, 0, 0.7, 0.3, 0.7)
	end
	K:color("#6f7985"):cyl(0, 0, 0, 0.3, 2.4, 8)
	return K
end
function P.PR_Grate(MK) -- over the storm drain, 8 x 8
	local K = MK.new("PR_Grate")
	K:size(8, 8, 1)
	K.collide = { trim = "box" }
	for _, s in { -1, 1 } do
		hang(K, "trim", "#3a4350", s * 3.75, 0, 0, 0.5, 0.35, 8)
		hang(K, "trim", "#3a4350", 0, 0, s * 3.75, 7, 0.35, 0.5)
	end
	for i = 0, 8 do
		hang(K, "trim", "#56606d", -3.2 + i * 0.8, 0.02, 0, 0.3, 0.3, 7)
	end
	hang(K, "trim", "#d9a32b", 0, 0.3, -3.4, 1.1, 0.7, 0.8)
	return K
end

P.NAMES = { "PR_Wall", "PR_Tower", "PR_Gate", "PR_Leaf", "PR_Block", "PR_Mess", "PR_Works", "PR_Admin", "PR_Yard", "PR_Drain", "PR_Door", "PR_KeyDoor", "PR_Crack", "PR_Fuse", "PR_Grate" }
function P.build(name, MK)
	return P[name](MK)
end
return P
