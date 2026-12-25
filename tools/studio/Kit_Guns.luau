-- Studio tool: every gun of Config/Weapons as a mesh, built with MeshKit and kept in ReplicatedStorage.Assets.Weapons.<id>.
-- Handle space, in studs: X right, Y up, Z back. The muzzle is at z = -L/2 and the hand holds the grip at z = 0.2 L,
-- y = -0.3 * (def.size.Y); a stock may reach past L/2.
--   require(clone).preview(id, cf)    a throwaway look
--   require(clone).publish(id)        uploads the meshes and stores the model

local MK = require(script.Parent.MeshKit)
local Guns = {}

local BLK, DARK, STEEL, GREY, LIGHT = "#171718", "#242426", "#3a3a3d", "#5a5a5e", "#909196"
local CHROME, GOLD, BRASS = "#c3c8d0", "#d6a52c", "#b98a3c"
local WOOD, WOOD2, WALNUT = "#5e3319", "#6e3c1c", "#43230f"
local TAN, SAND, OD, NAVY = "#a68d62", "#c0a97e", "#4b5238", "#2c3950"
local RED = "#b32a22"

local K -- the kit being drawn

local function metal() K:layer("metal") end
local function poly() K:layer("trim") end

-- Side profile { {z, y}, ... } (convex) pulled out to width w about x, with bevelled edges b.
local function S(pts, w, col, b, x)
	x, b = x or 0, b or 0.025
	local area, cz, cy = 0, 0, 0
	for i, p in pts do
		local q = pts[i % #pts + 1]
		area += p[1] * q[2] - q[1] * p[2]
		cz, cy = cz + p[1] / #pts, cy + p[2] / #pts
	end
	local list = pts
	if area < 0 then
		list = {}
		for i = #pts, 1, -1 do table.insert(list, pts[i]) end
	end
	b = math.min(b, w * 0.45)
	local function ring(at, inset)
		local r = {}
		for i, p in list do
			local dz, dy = cz - p[1], cy - p[2]
			local far = math.max(math.sqrt(dz * dz + dy * dy), 1e-3)
			local k = math.min(inset * 1.4 / far, 0.4)
			r[i] = Vector3.new(at, p[2] + dy * k, p[1] + dz * k)
		end
		return r
	end
	local h = w / 2
	local rings = if b > 0.002 then { ring(x - h, b), ring(x - h + b, 0), ring(x + h - b, 0), ring(x + h, b) } else { ring(x - h, 0), ring(x + h, 0) }
	K:color(col)
	K:loft(rings, nil, { caps = true })
end

-- A round bar from z0 to z1.
local function R(z0, z1, y, r, col, n, x, r2)
	K:color(col)
	K:at(CFrame.new(x or 0, y, z0) * CFrame.Angles(math.pi / 2, 0, 0), function()
		K:cyl(0, 0, 0, r, z1 - z0, n or 10, { bottom = true, r2 = r2 })
	end)
end

local function B(z0, z1, y0, y1, w, col, x)
	K:color(col)
	K:box(x or 0, y0, (z0 + z1) / 2, w, y1 - y0, z1 - z0, { bottom = true })
end

-- The hole in a muzzle.
local function bore(L, y, r, x)
	R(-L / 2 - 0.004, -L / 2 + 0.01, y, r, "#050507", 8, x)
end

local function rail(z0, z1, y, w, col)
	B(z0, z1, y, y + 0.03, w * 0.8, col)
	local n = math.max(2, math.floor((z1 - z0) / 0.1))
	local step = (z1 - z0) / n
	for i = 0, n - 1 do
		B(z0 + step * (i + 0.2), z0 + step * (i + 0.75), y + 0.03, y + 0.058, w, col)
	end
end

local function guard(z0, z1, y, drop, col, w)
	w = w or 0.07
	S({ { z0, y }, { z0 + 0.04, y }, { z0 + 0.05, y - drop }, { z0 - 0.01, y - drop + 0.03 } }, w, col, 0.01)
	S({ { z0 - 0.01, y - drop + 0.03 }, { z0 + 0.03, y - drop - 0.02 }, { z1, y - drop - 0.02 }, { z1, y - drop + 0.03 } }, w, col, 0.01)
	S({ { z0 + (z1 - z0) * 0.45, y }, { z0 + (z1 - z0) * 0.65, y }, { z0 + (z1 - z0) * 0.5, y - drop * 0.75 }, { z0 + (z1 - z0) * 0.38, y - drop * 0.75 } }, 0.045, BLK, 0.008)
end

-- A magazine: from its top (z0..z1 at y) down by h, leaning back by `lean`, bent forward by `bend` at the end.
local function mag(z0, z1, y, h, w, col, lean, bend, n)
	n = n or (if bend and bend ~= 0 then 5 else 1)
	lean, bend = lean or 0, bend or 0
	local function at(t)
		return lean * t - bend * t * t
	end
	for i = 0, n - 1 do
		local a, b = i / n, (i + 1) / n
		S({ { z0 + at(a), y - h * a }, { z1 + at(a), y - h * a }, { z1 + at(b), y - h * b }, { z0 + at(b), y - h * b } }, w, col, 0.02)
	end
	local e = at(1)
	S({ { z0 + e - 0.02, y - h + 0.01 }, { z1 + e + 0.02, y - h + 0.01 }, { z1 + e + 0.02, y - h - 0.045 }, { z0 + e - 0.02, y - h - 0.045 } }, w + 0.03, DARK, 0.01)
	for i = 1, 3 do -- ribs
		local t = 0.2 + i * 0.18
		local z = (z0 + z1) / 2 + at(t)
		B(z - (z1 - z0) * 0.36, z + (z1 - z0) * 0.36, y - h * t - 0.012, y - h * t + 0.012, w + 0.012, DARK)
	end
end

-- A pistol grip: top edge z0..z1 at y, down by h, leaning back by `lean`.
local function grip(z0, z1, y, h, w, col, lean, plate)
	lean = lean or 0.14
	S({ { z0, y }, { z1, y }, { z1 + lean * 0.35, y - h * 0.35 }, { z1 + lean, y - h }, { z0 + lean, y - h }, { z0 + lean * 0.55, y - h * 0.5 } }, w, col, 0.04)
	if plate then
		for side = -1, 1, 2 do
			S({ { z0 + lean * 0.3 + 0.05, y - h * 0.18 }, { z1 + lean * 0.3 - 0.04, y - h * 0.18 }, { z1 + lean * 0.9 - 0.05, y - h * 0.86 }, { z0 + lean * 0.9 + 0.05, y - h * 0.86 } }, 0.03, plate, 0.01, side * w / 2)
		end
	end
end

local function redDot(z, y)
	S({ { z - 0.14, y }, { z + 0.14, y }, { z + 0.14, y + 0.06 }, { z - 0.14, y + 0.06 } }, 0.14, BLK, 0.01)
	B(z - 0.12, z - 0.07, y + 0.06, y + 0.25, 0.03, BLK, -0.09)
	B(z - 0.12, z - 0.07, y + 0.06, y + 0.25, 0.03, BLK, 0.09)
	B(z - 0.12, z - 0.07, y + 0.23, y + 0.26, 0.21, BLK)
	B(z - 0.1, z - 0.09, y + 0.07, y + 0.23, 0.15, "#7d2d3a")
end

local function scope(z0, z1, y, r, col, fat)
	col = col or BLK
	local len = z1 - z0
	R(z0 + len * 0.24, z1 - len * 0.18, y, r, col, 12)
	R(z0 + len * 0.16, z0 + len * 0.26, y, r * (fat or 1.6), col, 12, 0, r)
	R(z0, z0 + len * 0.16, y, r * (fat or 1.6), col, 12)
	R(z1 - len * 0.2, z1 - len * 0.14, y, r, col, 12, 0, r * 1.4)
	R(z1 - len * 0.14, z1, y, r * 1.4, col, 12)
	R(z0 - 0.004, z0 + 0.01, y, r * (fat or 1.6) * 0.86, "#31538a", 12)
	R(z1 - 0.01, z1 + 0.004, y, r * 1.15, "#1c2f52", 12)
	local mid = z0 + len * 0.52
	K:color(STEEL)
	K:cyl(0, y + r * 0.8, mid, r * 0.55, r * 0.7, 8)
	K:at(CFrame.new(r * 0.8, y, mid) * CFrame.Angles(0, 0, -math.pi / 2), function() K:cyl(0, 0, 0, r * 0.55, r * 0.7, 8) end)
	for _, z in { z0 + len * 0.34, z1 - len * 0.3 } do
		R(z - 0.05, z + 0.05, y, r * 1.18, STEEL, 12)
		B(z - 0.05, z + 0.05, y - r * 1.9, y - r * 0.7, r * 1.3, STEEL)
	end
end

local function bipod(z, y, h, open)
	for side = -1, 1, 2 do
		K:color(DARK)
		K:at(CFrame.new(side * 0.06, y, z) * CFrame.Angles(math.rad(open or 0), 0, math.rad(side * 16)), function()
			K:cyl(0, -h, 0, 0.03, h, 6, { bottom = true })
			K:color(BLK)
			K:box(0, -h - 0.03, 0, 0.08, 0.05, 0.1, { bottom = true })
		end)
	end
end

local function slots(z0, z1, n, y, w, h, col)
	local step = (z1 - z0) / n
	for i = 0, n - 1 do
		B(z0 + step * (i + 0.2), z0 + step * (i + 0.8), y - h / 2, y + h / 2, w, col or "#0c0d10")
	end
end

-- Families ---------------------------------------------------------------------------------------------------------

local function pistol(L, p)
	local f, e = -L / 2, L * 0.36
	local w, h = p.w or 0.25, p.h or 0.25
	metal()
	if p.open then -- open-topped slide with the barrel showing
		S({ { f + 0.1, 0.03 }, { e, 0.03 }, { e, h - 0.02 }, { e - 0.05, h + 0.02 }, { e - 0.42, h + 0.02 }, { e - 0.46, 0.13 }, { f + 0.32, 0.13 }, { f + 0.1, 0.13 } }, w, p.slide, 0.02)
		S({ { e - 0.42, 0.1 }, { e, 0.1 }, { e, h - 0.01 }, { e - 0.05, h + 0.02 }, { e - 0.42, h + 0.02 } }, w, p.slide, 0.02)
		S({ { f + 0.1, 0.1 }, { f + 0.34, 0.1 }, { f + 0.34, h + 0.01 }, { f + 0.13, h + 0.01 } }, w, p.slide, 0.02)
		R(f, e - 0.4, 0.15, 0.06, STEEL, 10)
	else
		S({ { f + 0.03, 0.02 }, { e, 0.02 }, { e, h - 0.02 }, { e - 0.05, h + 0.02 }, { f + 0.1, h + 0.02 }, { f + 0.03, h - 0.03 } }, w, p.slide, p.bevel or 0.03)
		R(f, f + 0.1, 0.14, 0.065, LIGHT, 10)
		B(-0.2, 0.06, h - 0.07, h + 0.024, w * 0.55, p.barrel or LIGHT, w * 0.24)
	end
	bore(L, if p.open then 0.15 else 0.14, 0.045)
	for i = 0, 5 do
		B(e - 0.07 - i * 0.05, e - 0.05 - i * 0.05, 0.05, h - 0.03, w + 0.008, BLK)
	end
	if p.front then
		for i = 0, 3 do B(f + 0.14 + i * 0.05, f + 0.16 + i * 0.05, 0.05, h - 0.03, w + 0.008, BLK) end
	end
	B(f + 0.08, f + 0.13, h + 0.015, h + 0.07, 0.04, BLK)
	B(e - 0.11, e - 0.04, h + 0.015, h + 0.065, 0.05, BLK, -0.055)
	B(e - 0.11, e - 0.04, h + 0.015, h + 0.065, 0.05, BLK, 0.055)
	if p.hammer then
		S({ { e - 0.01, 0.08 }, { e + 0.05, 0.08 }, { e + 0.12, 0.22 }, { e + 0.05, 0.25 } }, 0.07, STEEL, 0.01)
	end
	if p.poly then poly() end
	local g = L * 0.2
	S({ { f + (p.nose or 0.14), 0.03 }, { e + 0.03, 0.03 }, { e + (p.tail or 0.1), -0.02 }, { e - 0.05, -0.12 }, { f + (p.nose or 0.14), -0.08 } }, w * 0.92, p.frame, 0.02)
	if p.railed then rail(f + 0.18, f + 0.45, -0.13, 0.14, p.frame) end
	guard(g - 0.42, g - 0.08, -0.09, 0.2, p.frame)
	poly()
	grip(g - 0.17, g + 0.2, -0.05, p.long or 0.58, w * 0.96, p.grip or p.frame, p.lean or 0.15, p.plate)
	if p.mag then
		mag(g - 0.1, g + 0.12, -0.6, p.mag, w * 0.6, DARK, 0.09)
	else
		local d = (p.lean or 0.15)
		S({ { g - 0.17 + d, -0.05 - (p.long or 0.58) }, { g + 0.21 + d, -0.05 - (p.long or 0.58) }, { g + 0.21 + d, -0.1 - (p.long or 0.58) }, { g - 0.18 + d, -0.1 - (p.long or 0.58) } }, w * 0.98, BLK, 0.012)
	end
end

-- The AR pattern. p: hand (colour), len (hand guard), stock, sight, mag, tint
local function ar(L, p)
	local f, g = -L / 2, L * 0.2
	local c = p.tint or DARK
	local rear = g + 0.12
	local front = g - 0.78 -- front of the receiver
	metal()
	R(f, f + 0.17, 0.1, 0.062, BLK, 8)
	for i = 0, 2 do R(f + 0.03 + i * 0.045, f + 0.05 + i * 0.045, 0.1, 0.066, GREY, 8) end
	R(f + 0.17, front, 0.1, 0.042, STEEL, 8)
	bore(L, 0.1, 0.035)
	S({ { front, 0 }, { rear, 0 }, { rear, 0.2 }, { rear - 0.06, 0.24 }, { front, 0.24 } }, 0.23, c, 0.03)
	S({ { front + 0.03, 0.01 }, { rear, 0.01 }, { rear + 0.05, -0.05 }, { rear - 0.08, -0.16 }, { front + 0.36, -0.14 }, { front + 0.03, -0.1 } }, 0.2, c, 0.02)
	S({ { front + 0.03, -0.02 }, { front + 0.4, -0.02 }, { front + 0.38, -0.27 }, { front + 0.02, -0.25 } }, 0.22, c, 0.02)
	B(front + 0.22, front + 0.5, 0.08, 0.17, 0.03, BLK, 0.105) -- ejection port
	B(front + 0.52, front + 0.6, 0.07, 0.13, 0.05, STEEL, 0.12)
	B(rear - 0.12, rear + 0.05, 0.2, 0.23, 0.16, BLK) -- charging handle
	rail(front, rear - 0.06, 0.235, 0.13, BLK)
	-- hand guard
	local h0 = f + (p.free or 0.42)
	poly()
	S({ { h0, -0.02 }, { front, -0.05 }, { front, 0.21 }, { h0, 0.2 } }, 0.24, p.hand or c, 0.06)
	slots(h0 + 0.06, front - 0.06, p.slots or 4, 0.09, 0.246, 0.07)
	metal()
	rail(h0 + 0.02, front, 0.2, 0.13, BLK)
	if p.post then
		S({ { h0 - 0.16, 0.08 }, { h0 - 0.02, 0.08 }, { h0 - 0.06, 0.38 }, { h0 - 0.12, 0.38 } }, 0.07, BLK, 0.01)
	else
		B(h0 + 0.04, h0 + 0.09, 0.25, 0.36, 0.04, BLK)
	end
	guard(g - 0.4, g - 0.06, -0.14, 0.17, c)
	poly()
	mag(front + 0.08, front + 0.33, -0.24, p.mag or 0.5, 0.15, p.magc or BLK, 0, 0.12)
	grip(g - 0.12, g + 0.14, -0.1, 0.52, 0.19, p.furn or BLK, 0.17)
	-- buffer tube and stock
	metal()
	R(rear, rear + 0.42, 0.09, 0.06, STEEL, 10)
	poly()
	local s0, s1 = rear + 0.22, rear + (p.butt or 0.8)
	S({ { s0, 0.02 }, { s0 + 0.06, 0.19 }, { s1, 0.2 }, { s1, -0.3 }, { s1 - 0.12, -0.3 }, { s0 + 0.12, -0.04 } }, 0.17, p.furn or BLK, 0.03)
	S({ { s1 - 0.02, 0.21 }, { s1 + 0.05, 0.19 }, { s1 + 0.05, -0.29 }, { s1 - 0.02, -0.31 } }, 0.18, "#0e0f12", 0.02)
	if p.dot then redDot(g - 0.32, 0.29) end
	if p.carry then
		metal()
		S({ { g - 0.6, 0.24 }, { g - 0.5, 0.24 }, { g - 0.44, 0.42 }, { g - 0.56, 0.42 } }, 0.08, c, 0.01)
		S({ { g - 0.08, 0.24 }, { g + 0.06, 0.24 }, { g + 0.06, 0.44 }, { g - 0.06, 0.42 } }, 0.1, c, 0.01)
		S({ { g - 0.58, 0.4 }, { g + 0.06, 0.4 }, { g + 0.06, 0.47 }, { g - 0.52, 0.47 } }, 0.1, c, 0.015)
	end
	if p.fore then
		poly()
		grip(h0 + 0.24, h0 + 0.38, -0.03, 0.32, 0.13, BLK, 0.02)
	end
end

local function ak(L, p)
	local f, g = -L / 2, L * 0.2
	local c = p.tint or STEEL
	local front, rear = g - 0.82, g + 0.16
	metal()
	R(f, f + 0.14, 0.08, 0.055, BLK, 8)
	R(f + 0.14, front, 0.08, 0.042, DARK, 8)
	bore(L, 0.08, 0.032)
	R(f + 0.52, front, 0.2, 0.045, DARK, 8) -- gas tube
	S({ { f + 0.42, 0.05 }, { f + 0.56, 0.05 }, { f + 0.56, 0.25 }, { f + 0.46, 0.2 } }, 0.09, DARK, 0.015)
	S({ { f + 0.18, 0.05 }, { f + 0.3, 0.05 }, { f + 0.27, 0.36 }, { f + 0.21, 0.36 } }, 0.07, DARK, 0.012)
	S({ { front, -0.12 }, { rear, -0.12 }, { rear, 0.12 }, { front, 0.12 } }, 0.22, c, 0.015)
	S({ { front + 0.16, 0.11 }, { rear, 0.11 }, { rear - 0.03, 0.2 }, { rear - 0.12, 0.26 }, { front + 0.16, 0.26 } }, 0.2, p.cover or DARK, 0.04)
	for i = 0, 4 do B(front + 0.3 + i * 0.1, front + 0.33 + i * 0.1, 0.12, 0.265, 0.2, BLK) end
	S({ { front - 0.02, 0.12 }, { front + 0.18, 0.12 }, { front + 0.18, 0.32 }, { front + 0.02, 0.27 } }, 0.13, DARK, 0.015)
	B(front + 0.3, front + 0.62, 0.05, 0.1, 0.03, BLK, 0.1)
	S({ { front + 0.5, 0.06 }, { front + 0.62, 0.06 }, { front + 0.62, 0.11 }, { front + 0.5, 0.11 } }, 0.16, LIGHT, 0.01, 0.13) -- bolt handle
	B(front + 0.4, front + 0.85, -0.02, 0.02, 0.02, BLK, 0.115)
	poly()
	local w = p.wood
	S({ { f + 0.6, -0.05 }, { front, -0.08 }, { front, 0.12 }, { f + 0.6, 0.12 } }, 0.24, w, 0.05)
	S({ { f + 0.6, 0.14 }, { front - 0.02, 0.14 }, { front - 0.02, 0.27 }, { f + 0.6, 0.26 } }, 0.19, w, 0.05)
	slots(f + 0.66, front - 0.12, 2, 0.2, 0.196, 0.035)
	mag(front + 0.12, front + 0.4, -0.1, p.mag or 0.66, 0.15, p.magc or "#2d2a29", 0.02, 0.3)
	guard(g - 0.38, g - 0.06, -0.12, 0.17, DARK)
	grip(g - 0.12, g + 0.11, -0.1, 0.5, 0.18, p.pistol or w, 0.17)
	if p.fold then
		metal()
		S({ { rear, 0.02 }, { rear + 0.7, 0 }, { rear + 0.7, 0.07 }, { rear, 0.1 } }, 0.06, DARK, 0.01)
		S({ { rear, -0.1 }, { rear + 0.7, -0.24 }, { rear + 0.7, -0.17 }, { rear, -0.02 } }, 0.06, DARK, 0.01)
		S({ { rear + 0.66, 0.1 }, { rear + 0.74, 0.1 }, { rear + 0.76, -0.3 }, { rear + 0.68, -0.3 } }, 0.16, BLK, 0.02)
	else
		S({ { rear, -0.09 }, { rear, 0.08 }, { rear + 0.8, 0.02 }, { rear + 0.84, -0.32 } }, 0.18, w, 0.04)
		metal()
		S({ { rear + 0.79, 0.03 }, { rear + 0.84, 0.03 }, { rear + 0.88, -0.33 }, { rear + 0.83, -0.33 } }, 0.18, DARK, 0.01)
	end
end

-- Bolt-action and semi-automatic long rifles.
local function sniper(L, p)
	local f, g = -L / 2, L * 0.2
	local front, rear = g - 1.05, g + 0.12
	metal()
	if p.brake then
		S({ { f, 0.0 }, { f + 0.24, 0.02 }, { f + 0.24, 0.18 }, { f, 0.2 } }, p.brake, BLK, 0.03)
		for i = 0, 1 do B(f + 0.05 + i * 0.09, f + 0.09 + i * 0.09, 0.03, 0.17, p.brake + 0.01, "#060608") end
	else
		R(f, f + 0.1, 0.1, 0.06, BLK, 10)
	end
	R(f + 0.08, front, 0.1, p.barrel or 0.045, p.steel or DARK, 10, 0, (p.barrel or 0.045) * 1.35)
	bore(L, 0.1, 0.032)
	R(front, rear - 0.1, 0.1, 0.12, p.steel or DARK, 12)
	B(front + 0.35, front + 0.72, 0.1, 0.18, 0.05, BLK, 0.1)
	if not p.semi then
		R(rear - 0.34, rear + 0.08, 0.1, 0.055, LIGHT, 8)
		K:color(LIGHT)
		K:at(CFrame.new(0.08, 0.1, rear - 0.3) * CFrame.Angles(0, 0, math.rad(-118)), function()
			K:cyl(0, 0, 0, 0.025, 0.26, 6)
			K:blob(0, 0.28, 0, 0.05, 0.05, 0.05, 1, 0)
		end)
	end
	poly()
	local c = p.stock
	S({ { f + (p.free or 1.0), 0.02 }, { front + 0.1, 0.05 }, { front + 0.1, -0.14 }, { f + (p.free or 1.0) + 0.1, -0.1 } }, 0.24, c, 0.05)
	S({ { front + 0.05, 0.05 }, { rear, 0.05 }, { rear, -0.1 }, { g - 0.2, -0.16 }, { front + 0.05, -0.15 } }, 0.25, c, 0.03)
	if p.thumb then -- thumbhole / chassis stock
		grip(g - 0.12, g + 0.14, -0.08, 0.5, 0.2, p.furn or c, 0.13)
		S({ { rear - 0.04, 0.05 }, { rear + 0.95, 0.12 }, { rear + 0.95, -0.02 }, { rear - 0.04, -0.09 } }, 0.2, c, 0.03)
		S({ { rear + 0.45, 0 }, { rear + 0.95, 0 }, { rear + 0.95, -0.42 }, { rear + 0.76, -0.42 } }, 0.2, c, 0.03)
		S({ { g + 0.18, -0.5 }, { g + 0.24, -0.42 }, { rear + 0.8, -0.32 }, { rear + 0.8, -0.4 } }, 0.16, c, 0.02)
	else
		S({ { g - 0.14, 0.02 }, { rear + 0.04, 0.03 }, { rear + 0.34, -0.12 }, { rear + 0.3, -0.36 }, { g + 0.05, -0.34 }, { g - 0.1, -0.14 } }, 0.2, c, 0.05)
		S({ { rear + 0.12, -0.06 }, { rear + 0.98, 0.04 }, { rear + 0.98, -0.42 }, { rear + 0.26, -0.33 } }, 0.21, c, 0.045)
	end
	S({ { rear + 0.4, -0.06 }, { rear + 0.8, -0.02 }, { rear + 0.8, 0.13 }, { rear + 0.42, 0.09 } }, 0.16, p.furn or c, 0.035) -- cheek rest
	S({ { rear + 0.94, 0.1 }, { rear + 1.02, 0.08 }, { rear + 1.02, -0.42 }, { rear + 0.94, -0.44 } }, 0.22, "#0e0f12", 0.02)
	guard(g - 0.42, g - 0.1, -0.14, 0.15, BLK)
	if p.mag then mag(front + 0.34, front + 0.64, -0.14, p.mag, 0.16, BLK, 0) end
	metal()
	if p.railed ~= false then rail(front + 0.05, rear - 0.1, 0.215, 0.12, BLK) end
	if p.scope ~= false then scope(front - 0.05, rear + 0.02, 0.42, 0.07, BLK, p.fat) end
	if p.pod then bipod(f + (p.free or 1.0) + 0.14, -0.06, 0.62, p.podAt or 0) end
end

local function pump(L, p)
	local f, g = -L / 2, L * 0.2
	local front, rear = g - 0.72, g + 0.1
	metal()
	R(f, front, 0.12, p.r or 0.07, p.steel, 12)
	bore(L, 0.12, 0.055)
	R(f + (p.tube or 0.18), front, -0.02, 0.062, p.steel, 12)
	R(f + (p.tube or 0.18) - 0.05, f + (p.tube or 0.18), -0.02, 0.05, STEEL, 10)
	S({ { f + (p.tube or 0.18) + 0.06, -0.06 }, { f + (p.tube or 0.18) + 0.14, -0.06 }, { f + (p.tube or 0.18) + 0.14, 0.18 }, { f + (p.tube or 0.18) + 0.06, 0.18 } }, 0.1, DARK, 0.01)
	S({ { front, -0.13 }, { rear, -0.13 }, { rear + 0.04, 0.02 }, { rear - 0.04, 0.2 }, { front, 0.21 } }, 0.24, p.body or p.steel, 0.03)
	B(front + 0.2, front + 0.52, 0.03, 0.13, 0.03, BLK, 0.11)
	B(front + 0.1, front + 0.42, -0.14, -0.12, 0.12, BLK)
	guard(g - 0.36, g - 0.04, -0.13, 0.16, p.body or p.steel)
	poly()
	if p.fore ~= false then
		local h0 = f + (p.at or 0.75)
		S({ { h0, -0.1 }, { h0 + 0.7, -0.1 }, { h0 + 0.7, 0.05 }, { h0, 0.05 } }, 0.22, p.wood, 0.05)
		for i = 0, 6 do B(h0 + 0.07 + i * 0.09, h0 + 0.1 + i * 0.09, -0.09, 0.03, 0.228, p.groove or BLK) end
	end
	if p.pistol then
		grip(g - 0.1, g + 0.15, -0.09, 0.5, 0.19, p.wood, 0.16)
		S({ { rear - 0.02, 0 }, { rear + 0.86, 0 }, { rear + 0.86, -0.36 }, { rear + 0.7, -0.36 }, { rear, -0.1 } }, 0.18, p.wood, 0.04)
	else
		S({ { g - 0.12, 0.02 }, { rear + 0.02, 0.14 }, { rear + 0.32, -0.02 }, { rear + 0.28, -0.24 }, { g + 0.04, -0.2 } }, 0.2, p.wood, 0.05)
		S({ { rear + 0.14, 0.02 }, { rear + 0.98, -0.06 }, { rear + 1.0, -0.42 }, { rear + 0.22, -0.23 } }, 0.2, p.wood, 0.05)
	end
	local e = if p.pistol then rear + 0.84 else rear + 0.97
	S({ { e, 0.02 - (if p.pistol then 0 else 0.07) }, { e + 0.07, 0.01 - (if p.pistol then 0 else 0.07) }, { e + 0.08, -0.38 }, { e + 0.01, -0.39 } }, 0.2, "#0e0f12", 0.02)
	metal()
	K:color(BRASS)
	K:blob(0, 0.12 + (p.r or 0.07) + 0.02, f + 0.05, 0.025, 0.025, 0.025, 1, 0)
end

-- The guns ---------------------------------------------------------------------------------------------------------

local D = {}

D.P9 = { 1.4, function(L) pistol(L, { slide = STEEL, frame = BLK, poly = true, railed = true, w = 0.24 }) end }
D.M19 = { 1.5, function(L) pistol(L, { slide = LIGHT, frame = LIGHT, grip = GREY, plate = WOOD, hammer = true, tail = 0.17, lean = 0.13, w = 0.22, barrel = CHROME }) end }
D.BR9 = { 1.5, function(L) pistol(L, { slide = DARK, frame = DARK, grip = DARK, plate = BLK, hammer = true, open = true, tail = 0.14, w = 0.23 }) end }
D.G18 = { 1.55, function(L)
	pistol(L, { slide = DARK, frame = OD, poly = true, railed = true, mag = 0.36, front = true, w = 0.24 })
	metal()
	for i = 0, 2 do B(-0.7 + i * 0.07, -0.67 + i * 0.07, 0.2, 0.275, 0.12, "#060608") end
end }
D.FN57 = { 1.55, function(L) pistol(L, { slide = "#2a2d36", frame = TAN, poly = true, railed = true, h = 0.23, long = 0.6, nose = 0.08, front = true, w = 0.23 }) end }
D.DE50 = { 1.85, function(L)
	local f = -L / 2
	pistol(L, { slide = CHROME, frame = LIGHT, grip = BLK, hammer = true, h = 0.33, w = 0.28, long = 0.64, tail = 0.12, bevel = 0.07, barrel = CHROME })
	metal()
	S({ { f, 0.1 }, { f + 0.95, 0.1 }, { f + 0.95, 0.4 }, { f, 0.4 } }, 0.19, CHROME, 0.06)
	rail(f + 0.1, f + 0.9, 0.39, 0.1, LIGHT)
	bore(L, 0.24, 0.06)
end }
local function revolver(L, p)
	local f, g = -L / 2, L * 0.2
	metal()
	local c0, c1 = p.c0, p.c1
	R(f, c0, 0.2, 0.07, p.steel, 10)
	bore(L, 0.2, 0.045)
	S({ { f + 0.03, 0.02 }, { c0, 0 }, { c0, 0.14 }, { f + 0.03, 0.14 } }, 0.1, p.steel, 0.025) -- ejector shroud
	S({ { f + 0.02, 0.24 }, { c0, 0.25 }, { c0, 0.31 }, { f + 0.02, 0.3 } }, 0.07, p.steel, 0.012)
	if p.vents then slots(f + 0.12, c0 - 0.05, p.vents, 0.275, 0.074, 0.02) end
	S({ { f + 0.03, 0.3 }, { f + 0.18, 0.3 }, { f + 0.07, 0.38 }, { f + 0.03, 0.38 } }, 0.035, RED, 0.006)
	R(c0 + 0.02, c1, 0.12, 0.17, p.drum or p.steel, 12)
	for i = 0, 5 do -- flutes
		local a = i / 6 * math.pi * 2 + math.pi / 6
		R(c0 + 0.015, c0 + (c1 - c0) * 0.6, 0.12 + math.sin(a) * 0.165, 0.035, BLK, 6, math.cos(a) * 0.165)
	end
	S({ { c0 - 0.04, -0.09 }, { c1 + 0.04, -0.12 }, { c1 + 0.04, -0.03 }, { c0 - 0.04, -0.03 } }, 0.14, p.steel, 0.02)
	B(c0 - 0.02, c1 + 0.02, 0.285, 0.33, 0.12, p.steel)
	S({ { c1 + 0.01, -0.12 }, { c1 + 0.28, -0.1 }, { c1 + 0.3, 0.08 }, { c1 + 0.16, 0.33 }, { c1 + 0.01, 0.33 } }, 0.17, p.steel, 0.03)
	S({ { c1 + 0.14, 0.2 }, { c1 + 0.24, 0.14 }, { c1 + 0.36, 0.33 }, { c1 + 0.3, 0.38 } }, 0.07, STEEL, 0.012)
	guard(g - 0.36, g - 0.06, -0.1, 0.18, p.steel)
	poly()
	S({ { c1 + 0.04, -0.04 }, { c1 + 0.28, 0.06 }, { g + 0.36, -0.3 }, { g + 0.42, -0.62 }, { g + 0.16, -0.66 }, { g + 0.02, -0.3 } }, 0.2, p.grip, 0.05)
	K:color(BRASS)
	K:wheel(0, -0.26, g + 0.17, 0.035, 0.21, 8)
end
D.RV6 = { 2.3, function(L) revolver(L, { c0 = -0.22, c1 = 0.2, steel = "#a4abbb", drum = "#8e95a6", vents = 4, grip = WALNUT }) end }
D.SNUB = { 1.35, function(L) revolver(L, { c0 = -0.33, c1 = 0.02, steel = "#2e3038", drum = "#3a3d47", grip = BLK }) end }

D.MX = { 2.5, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	R(f, f + 0.45, 0.1, 0.05, DARK, 10)
	bore(L, 0.1, 0.032)
	R(f + 0.12, f + 0.17, 0.1, 0.07, BLK, 10)
	S({ { f + 0.36, 0.06 }, { f + 0.46, 0.06 }, { f + 0.46, 0.36 }, { f + 0.36, 0.36 } }, 0.05, DARK, 0.01)
	R(f + 0.34, f + 0.48, 0.32, 0.09, DARK, 10)
	S({ { f + 0.45, 0.0 }, { g + 0.12, -0.02 }, { g + 0.12, 0.24 }, { f + 0.45, 0.24 } }, 0.22, DARK, 0.05)
	R(f + 0.46, g - 0.1, 0.24, 0.05, DARK, 8)
	B(g - 0.55, g - 0.3, 0.1, 0.18, 0.03, BLK, 0.1)
	K:color(LIGHT) K:wheel(-0.13, 0.24, f + 0.66, 0.03, 0.12, 6)
	K:color(DARK) K:cyl(0, 0.27, g - 0.02, 0.075, 0.09, 8)
	poly()
	S({ { f + 0.47, -0.1 }, { g - 0.68, -0.12 }, { g - 0.68, 0.12 }, { f + 0.47, 0.12 } }, 0.25, BLK, 0.06)
	slots(f + 0.55, g - 0.74, 4, 0.0, 0.256, 0.09)
	S({ { g - 0.42, 0.0 }, { g + 0.16, 0.0 }, { g + 0.14, -0.14 }, { g - 0.42, -0.14 } }, 0.21, BLK, 0.02)
	mag(g - 0.64, g - 0.44, -0.02, 0.62, 0.14, STEEL, -0.02, 0.18)
	guard(g - 0.38, g - 0.08, -0.13, 0.17, BLK)
	grip(g - 0.12, g + 0.13, -0.1, 0.5, 0.19, BLK, 0.13)
	S({ { g + 0.12, 0.2 }, { g + 0.12, 0 }, { g + 0.42, 0.03 }, { g + 0.76, -0.24 }, { g + 0.86, -0.24 }, { g + 0.84, 0.17 } }, 0.17, BLK, 0.04)
end }
D.UZI = { 1.9, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	R(f, f + 0.3, 0.08, 0.05, STEEL, 10)
	R(f + 0.24, f + 0.36, 0.08, 0.08, DARK, 10)
	bore(L, 0.08, 0.032)
	S({ { f + 0.34, -0.08 }, { g + 0.5, -0.08 }, { g + 0.5, 0.2 }, { f + 0.34, 0.2 } }, 0.23, STEEL, 0.02)
	for i = 0, 2 do B(f + 0.5, g + 0.4, -0.02 + i * 0.07, 0.005 + i * 0.07, 0.238, DARK) end
	B(f + 0.7, f + 0.98, 0.06, 0.16, 0.03, BLK, 0.108)
	K:color(LIGHT) K:cyl(0, 0.2, f + 0.62, 0.04, 0.08, 8)
	S({ { f + 0.38, 0.19 }, { f + 0.5, 0.19 }, { f + 0.48, 0.32 }, { f + 0.4, 0.32 } }, 0.12, DARK, 0.012)
	S({ { g + 0.34, 0.19 }, { g + 0.48, 0.19 }, { g + 0.46, 0.32 }, { g + 0.36, 0.32 } }, 0.12, DARK, 0.012)
	poly()
	S({ { f + 0.4, -0.1 }, { g - 0.34, -0.1 }, { g - 0.36, 0.04 }, { f + 0.4, 0.04 } }, 0.25, BLK, 0.05)
	guard(g - 0.38, g - 0.08, -0.08, 0.18, DARK)
	grip(g - 0.13, g + 0.17, -0.06, 0.52, 0.2, BLK, 0.02)
	mag(g - 0.08, g + 0.12, -0.56, 0.42, 0.13, STEEL, 0.01)
	metal()
	S({ { g + 0.5, 0.02 }, { g + 0.95, 0.02 }, { g + 0.95, 0.06 }, { g + 0.5, 0.06 } }, 0.05, DARK, 0.008)
	S({ { g + 0.5, -0.05 }, { g + 0.95, -0.24 }, { g + 0.95, -0.2 }, { g + 0.5, 0 } }, 0.05, DARK, 0.008)
	S({ { g + 0.92, 0.12 }, { g + 0.99, 0.12 }, { g + 0.99, -0.3 }, { g + 0.92, -0.3 } }, 0.15, BLK, 0.015)
end }
D.MP7 = { 1.9, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	R(f, f + 0.32, 0.1, 0.045, STEEL, 8)
	bore(L, 0.1, 0.03)
	poly()
	S({ { f + 0.26, -0.03 }, { g + 0.36, -0.06 }, { g + 0.4, 0.04 }, { g + 0.36, 0.24 }, { f + 0.3, 0.24 } }, 0.23, BLK, 0.05)
	metal() rail(f + 0.32, g + 0.34, 0.235, 0.13, DARK) poly()
	B(g - 0.36, g - 0.14, 0.08, 0.17, 0.03, STEEL, 0.105)
	guard(g - 0.38, g - 0.08, -0.05, 0.19, BLK)
	grip(g - 0.12, g + 0.17, -0.04, 0.52, 0.2, BLK, 0.08)
	mag(g - 0.05, g + 0.14, -0.54, 0.42, 0.13, DARK, 0.06)
	grip(f + 0.42, f + 0.55, -0.03, 0.34, 0.13, DARK, 0.02)
	metal()
	B(g + 0.36, g + 0.85, 0.08, 0.13, 0.05, STEEL, -0.07) B(g + 0.36, g + 0.85, 0.08, 0.13, 0.05, STEEL, 0.07)
	poly()
	S({ { g + 0.82, 0.24 }, { g + 0.92, 0.22 }, { g + 0.94, -0.2 }, { g + 0.84, -0.2 } }, 0.2, BLK, 0.03)
	redDot(g - 0.2, 0.29)
end }
D.P90 = { 1.7, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	R(f, f + 0.3, 0.04, 0.045, STEEL, 8)
	R(f, f + 0.12, 0.04, 0.06, BLK, 8)
	bore(L, 0.04, 0.03)
	poly()
	S({ { f + 0.28, -0.08 }, { g + 0.9, -0.16 }, { g + 1.0, 0.0 }, { g + 0.96, 0.2 }, { f + 0.5, 0.2 }, { f + 0.28, 0.1 } }, 0.26, BLK, 0.06)
	S({ { g + 0.28, -0.05 }, { g + 0.98, -0.05 }, { g + 0.94, -0.36 }, { g + 0.34, -0.38 } }, 0.24, BLK, 0.06)
	S({ { f + 0.3, 0 }, { f + 0.62, 0 }, { f + 0.7, -0.22 }, { f + 0.56, -0.36 }, { f + 0.32, -0.3 } }, 0.2, BLK, 0.05)
	S({ { f + 0.3, -0.28 }, { g + 0.1, -0.34 }, { g + 0.36, -0.36 }, { g + 0.36, -0.29 }, { f + 0.5, -0.24 } }, 0.16, BLK, 0.03)
	S({ { g - 0.13, 0 }, { g + 0.14, 0 }, { g + 0.2, -0.32 }, { g + 0.02, -0.34 } }, 0.19, BLK, 0.05)
	S({ { g - 0.24, -0.02 }, { g - 0.18, -0.02 }, { g - 0.22, -0.16 }, { g - 0.27, -0.15 } }, 0.05, STEEL, 0.01)
	S({ { f + 0.52, 0.2 }, { g + 0.8, 0.2 }, { g + 0.8, 0.31 }, { f + 0.52, 0.31 } }, 0.2, "#4a3b33", 0.03) -- the clear magazine on top
	for i = 0, 8 do B(f + 0.62 + i * 0.12, f + 0.68 + i * 0.12, 0.215, 0.295, 0.21, BRASS) end
	metal()
	S({ { f + 0.62, 0.3 }, { g + 0.04, 0.3 }, { g + 0.0, 0.42 }, { f + 0.7, 0.42 } }, 0.13, DARK, 0.02)
	R(f + 0.76, g - 0.02, 0.48, 0.06, BLK, 10)
end }
D.VEC = { 2.1, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	R(f, f + 0.5, 0.0, 0.05, STEEL, 8)
	R(f, f + 0.16, 0.0, 0.065, BLK, 8)
	bore(L, 0.0, 0.032)
	poly()
	S({ { f + 0.42, -0.08 }, { f + 0.62, -0.16 }, { g + 0.2, -0.1 }, { g + 0.34, 0.06 }, { g + 0.34, 0.26 }, { f + 0.42, 0.26 } }, 0.23, "#3b4048", 0.03)
	S({ { f + 0.6, -0.1 }, { g - 0.32, -0.1 }, { g - 0.4, -0.52 }, { f + 0.72, -0.56 } }, 0.21, "#2c3036", 0.03)
	mag(f + 0.72, f + 0.94, -0.5, 0.46, 0.14, BLK, 0.02)
	metal() rail(f + 0.44, g + 0.32, 0.255, 0.13, BLK) poly()
	B(f + 0.72, f + 1.0, 0.06, 0.16, 0.03, BLK, 0.107)
	S({ { g - 0.34, -0.08 }, { g - 0.08, -0.08 }, { g - 0.1, -0.13 }, { g - 0.34, -0.13 } }, 0.1, BLK, 0.01)
	S({ { g - 0.36, -0.3 }, { g + 0.04, -0.24 }, { g + 0.04, -0.29 }, { g - 0.36, -0.35 } }, 0.08, BLK, 0.01)
	S({ { g - 0.2, -0.1 }, { g - 0.13, -0.1 }, { g - 0.18, -0.24 }, { g - 0.23, -0.23 } }, 0.045, STEEL, 0.008)
	grip(g - 0.1, g + 0.17, -0.06, 0.54, 0.2, BLK, 0.14)
	S({ { g + 0.34, 0.24 }, { g + 0.34, 0.12 }, { g + 0.78, 0.08 }, { g + 0.92, -0.26 }, { g + 1.0, -0.26 }, { g + 0.98, 0.22 } }, 0.14, BLK, 0.03)
	redDot(g - 0.2, 0.31)
end }
D.TOM = { 3.0, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	R(f, f + 0.2, 0.1, 0.08, DARK, 10)
	R(f + 0.18, g - 0.74, 0.1, 0.052, STEEL, 10)
	bore(L, 0.1, 0.04)
	for i = 0, 11 do R(f + 0.42 + i * 0.055, f + 0.45 + i * 0.055, 0.1, 0.075, STEEL, 10) end
	B(f + 0.06, f + 0.12, 0.17, 0.27, 0.035, DARK)
	S({ { g - 0.76, -0.1 }, { g + 0.2, -0.12 }, { g + 0.24, 0.06 }, { g + 0.1, 0.22 }, { g - 0.76, 0.22 } }, 0.23, "#30343d", 0.03)
	K:color(LIGHT) K:cyl(0, 0.22, g - 0.34, 0.045, 0.08, 8)
	S({ { g - 0.02, 0.2 }, { g + 0.1, 0.2 }, { g + 0.08, 0.36 }, { g + 0.02, 0.36 } }, 0.12, DARK, 0.012)
	B(g - 0.5, g - 0.2, 0.08, 0.17, 0.03, BLK, 0.105)
	K:color("#262930") K:at(CFrame.new(0, -0.34, g - 0.56) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.new(0, -0.14, 0), function() K:cyl(0, 0, 0, 0.34, 0.28, 18, { bottom = true }) end)
	K:color(GREY) K:at(CFrame.new(0, -0.34, g - 0.56) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.new(0, -0.16, 0), function() K:cyl(0, 0, 0, 0.1, 0.32, 10, { bottom = true }) end)
	guard(g - 0.38, g - 0.06, -0.1, 0.17, STEEL)
	poly()
	grip(f + 0.86, f + 1.06, 0.03, 0.42, 0.17, WOOD, 0.1)
	S({ { f + 0.8, 0 }, { g - 0.78, 0 }, { g - 0.78, 0.09 }, { f + 0.8, 0.09 } }, 0.16, WOOD, 0.03)
	grip(g - 0.12, g + 0.13, -0.1, 0.5, 0.18, WOOD, 0.16)
	S({ { g + 0.22, 0.04 }, { g + 0.22, -0.12 }, { g + 0.98, -0.42 }, { g + 1.02, -0.06 } }, 0.19, WOOD, 0.045)
	S({ { g + 0.97, -0.05 }, { g + 1.03, -0.05 }, { g + 1.0, -0.43 }, { g + 0.94, -0.43 } }, 0.195, DARK, 0.01)
end }

D.R12 = { 3.4, function(L) pump(L, { steel = STEEL, body = "#40444e", wood = WOOD, groove = WALNUT }) end }
D.SPAS = { 3.2, function(L)
	local f, g = -L / 2, L * 0.2
	pump(L, { steel = BLK, body = DARK, wood = "#1f2126", pistol = true, groove = BLK, tube = 0.12, at = 0.62 })
	metal()
	S({ { f + 0.5, 0.18 }, { g - 0.7, 0.18 }, { g - 0.7, 0.25 }, { f + 0.5, 0.25 } }, 0.18, DARK, 0.03)
	slots(f + 0.56, g - 0.76, 5, 0.215, 0.186, 0.035)
	S({ { g - 0.4, 0.22 }, { g + 0.7, 0.28 }, { g + 0.72, 0.34 }, { g - 0.4, 0.28 } }, 0.1, GREY, 0.012)
end }
D.DB = { 2.2, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	R(f, g - 0.28, 0.12, 0.085, "#4a4f5a", 12, -0.082) R(f, g - 0.28, 0.12, 0.085, "#4a4f5a", 12, 0.082)
	bore(L, 0.12, 0.066, -0.082) bore(L, 0.12, 0.066, 0.082)
	B(f + 0.02, g - 0.3, 0.17, 0.215, 0.05, STEEL)
	S({ { g - 0.32, -0.08 }, { g + 0.1, -0.12 }, { g + 0.18, 0.06 }, { g + 0.06, 0.2 }, { g - 0.32, 0.21 } }, 0.32, LIGHT, 0.04)
	S({ { g + 0.02, 0.2 }, { g + 0.1, 0.16 }, { g + 0.18, 0.28 }, { g + 0.12, 0.32 } }, 0.05, STEEL, 0.01, -0.08)
	S({ { g + 0.02, 0.2 }, { g + 0.1, 0.16 }, { g + 0.18, 0.28 }, { g + 0.12, 0.32 } }, 0.05, STEEL, 0.01, 0.08)
	guard(g - 0.26, g + 0.08, -0.1, 0.16, STEEL)
	poly()
	S({ { f + 0.72, -0.05 }, { g - 0.3, -0.09 }, { g - 0.3, 0.1 }, { f + 0.76, 0.08 } }, 0.3, WOOD2, 0.07)
	S({ { g - 0.04, -0.08 }, { g + 0.16, 0.08 }, { g + 0.46, -0.12 }, { g + 0.6, -0.5 }, { g + 0.36, -0.56 }, { g + 0.16, -0.22 } }, 0.24, WOOD2, 0.07)
end }
D.AA12 = { 3.1, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	R(f, f + 0.5, 0.06, 0.075, DARK, 12)
	bore(L, 0.06, 0.055)
	S({ { f + 0.42, -0.08 }, { g + 0.98, -0.08 }, { g + 1.02, 0.02 }, { g + 0.98, 0.24 }, { f + 0.42, 0.22 } }, 0.24, "#30343b", 0.03)
	slots(f + 0.5, f + 1.0, 4, 0.12, 0.246, 0.05)
	S({ { f + 0.46, 0.21 }, { g + 0.1, 0.22 }, { g + 0.1, 0.4 }, { g, 0.4 }, { g - 0.05, 0.3 }, { f + 0.6, 0.29 } }, 0.09, DARK, 0.012)
	B(f + 0.5, f + 0.56, 0.24, 0.4, 0.05, DARK)
	B(g - 0.6, g - 0.24, 0.02, 0.14, 0.03, BLK, 0.11)
	guard(g - 0.38, g - 0.06, -0.08, 0.18, DARK)
	K:color("#26282e") K:wheel(0, -0.38, g - 0.66, 0.36, 0.2, 16)
	K:color(GREY) K:wheel(0, -0.38, g - 0.66, 0.09, 0.23, 10)
	poly()
	S({ { f + 0.56, -0.18 }, { f + 1.0, -0.18 }, { f + 1.0, 0 }, { f + 0.56, 0 } }, 0.25, BLK, 0.05)
	grip(g - 0.12, g + 0.16, -0.05, 0.56, 0.2, BLK, 0.12)
	S({ { g + 0.5, -0.02 }, { g + 0.98, -0.02 }, { g + 1.0, -0.36 }, { g + 0.8, -0.36 } }, 0.2, BLK, 0.04)
	S({ { g + 0.97, 0.24 }, { g + 1.05, 0.22 }, { g + 1.06, -0.36 }, { g + 0.98, -0.38 } }, 0.24, "#0e0f12", 0.02)
end }
D.BEN = { 3.4, function(L)
	local g = L * 0.2
	pump(L, { steel = DARK, body = "#2b2e36", wood = BLK, fore = true, groove = "#2c2e34", pistol = true, tube = 0.3, at = 0.85 })
	metal() rail(g - 0.66, g - 0.02, 0.205, 0.12, BLK)
	S({ { g - 0.06, 0.24 }, { g + 0.06, 0.24 }, { g + 0.04, 0.36 }, { g - 0.04, 0.36 } }, 0.12, DARK, 0.012)
end }

D.K7 = { 3.2, function(L) ak(L, { wood = WOOD2, tint = "#33363e" }) end }
D.GAL = { 3.2, function(L) ak(L, { wood = "#202227", tint = "#3a4038", cover = "#2f342d", fold = true, magc = "#2b3029" }) metal() bipod(-L / 2 + 0.62, 0, 0.0 + 0.4, 80) end }
D.M4 = { 3.0, function(L) ar(L, { dot = true, post = true, fore = true }) end }
D.M16 = { 3.4, function(L) ar(L, { carry = true, post = true, tint = "#2d3036", free = 0.62, butt = 0.98, slots = 5 }) end }
D.SCAR = { 3.1, function(L)
	ar(L, { tint = TAN, hand = TAN, furn = "#8d774f", magc = "#8d774f", mag = 0.42, dot = true, butt = 0.86, slots = 3 })
	metal() S({ { L * 0.2 - 0.78, 0.18 }, { L * 0.2 + 0.1, 0.18 }, { L * 0.2 + 0.1, 0.25 }, { L * 0.2 - 0.78, 0.25 } }, 0.25, TAN, 0.02)
end }
D.G36 = { 3.2, function(L)
	local f, g = -L / 2, L * 0.2
	metal() R(f, f + 0.16, 0.06, 0.06, BLK, 8) R(f + 0.16, f + 0.6, 0.06, 0.042, STEEL, 8) bore(L, 0.06, 0.034)
	poly()
	S({ { f + 0.5, -0.06 }, { g - 0.72, -0.1 }, { g - 0.72, 0.2 }, { f + 0.5, 0.18 } }, 0.24, BLK, 0.06)
	slots(f + 0.58, g - 0.8, 5, 0.06, 0.246, 0.07)
	S({ { g - 0.74, -0.12 }, { g + 0.16, -0.12 }, { g + 0.2, 0.04 }, { g + 0.12, 0.2 }, { g - 0.74, 0.2 } }, 0.23, "#24272c", 0.04)
	S({ { g - 0.78, 0.18 }, { g - 0.6, 0.18 }, { g - 0.5, 0.42 }, { g - 0.62, 0.42 } }, 0.1, "#24272c", 0.02)
	S({ { g - 0.04, 0.18 }, { g + 0.14, 0.18 }, { g + 0.12, 0.5 }, { g - 0.1, 0.5 } }, 0.13, "#24272c", 0.02)
	S({ { g - 0.64, 0.38 }, { g + 0.1, 0.38 }, { g + 0.12, 0.5 }, { g - 0.6, 0.46 } }, 0.12, "#24272c", 0.02)
	mag(g - 0.62, g - 0.36, -0.1, 0.62, 0.15, "#3a3733", 0.01, 0.22)
	guard(g - 0.34, g - 0.04, -0.12, 0.16, BLK)
	grip(g - 0.11, g + 0.14, -0.1, 0.5, 0.19, BLK, 0.15)
	S({ { g + 0.18, 0.15 }, { g + 0.18, -0.02 }, { g + 0.8, -0.1 }, { g + 0.9, 0.12 } }, 0.14, BLK, 0.03)
	S({ { g + 0.3, -0.02 }, { g + 0.36, -0.1 }, { g + 0.9, -0.36 }, { g + 0.92, -0.26 } }, 0.12, BLK, 0.02)
	S({ { g + 0.84, 0.15 }, { g + 0.96, 0.13 }, { g + 0.98, -0.36 }, { g + 0.86, -0.38 } }, 0.2, BLK, 0.03)
end }
D.AUG = { 2.5, function(L)
	local f, g = -L / 2, L * 0.2
	metal() R(f, f + 0.18, 0.06, 0.055, BLK, 8) R(f + 0.18, g - 0.4, 0.06, 0.045, STEEL, 8) bore(L, 0.06, 0.032)
	R(f + 0.5, g - 0.4, -0.05, 0.035, STEEL, 8)
	S({ { g - 0.86, 0.02 }, { g + 0.2, 0.02 }, { g + 0.2, 0.2 }, { g - 0.86, 0.17 } }, 0.17, "#2b2e33", 0.03)
	S({ { g - 0.5, 0.18 }, { g - 0.36, 0.18 }, { g - 0.3, 0.34 }, { g - 0.42, 0.34 } }, 0.07, "#2b2e33", 0.01)
	S({ { g - 0.02, 0.18 }, { g + 0.12, 0.18 }, { g + 0.08, 0.34 }, { g - 0.02, 0.34 } }, 0.07, "#2b2e33", 0.01)
	R(g - 0.56, g + 0.2, 0.38, 0.065, "#24262a", 10) R(g - 0.62, g - 0.5, 0.38, 0.085, "#24262a", 10) R(g - 0.625, g - 0.61, 0.38, 0.07, "#31538a", 10)
	poly()
	S({ { g - 0.36, 0.08 }, { g + 1.05, 0.14 }, { g + 1.1, 0.0 }, { g + 0.2, -0.12 }, { g - 0.36, -0.08 } }, 0.22, OD, 0.04)
	S({ { g + 0.32, 0.04 }, { g + 1.1, 0.12 }, { g + 1.14, -0.36 }, { g + 0.96, -0.36 }, { g + 0.36, -0.16 } }, 0.22, OD, 0.05)
	S({ { g - 0.14, -0.04 }, { g + 0.14, -0.04 }, { g + 0.24, -0.5 }, { g + 0.02, -0.54 } }, 0.19, OD, 0.05)
	S({ { g - 0.4, -0.04 }, { g - 0.33, -0.04 }, { g - 0.26, -0.44 }, { g - 0.33, -0.46 } }, 0.12, OD, 0.02)
	S({ { g - 0.34, -0.4 }, { g + 0.06, -0.5 }, { g + 0.06, -0.55 }, { g - 0.34, -0.46 } }, 0.12, OD, 0.02)
	S({ { g - 0.18, -0.06 }, { g - 0.12, -0.06 }, { g - 0.18, -0.22 }, { g - 0.23, -0.21 } }, 0.05, BLK, 0.01)
	mag(g + 0.42, g + 0.66, -0.1, 0.5, 0.14, "#3a3d30", 0.02, 0.16)
	grip(g - 0.72, g - 0.58, 0.0, 0.42, 0.14, OD, 0.02)
	S({ { g + 1.08, 0.14 }, { g + 1.16, 0.12 }, { g + 1.2, -0.36 }, { g + 1.12, -0.38 } }, 0.22, "#0e0f12", 0.02)
end }
D.FAM = { 2.4, function(L)
	local f, g = -L / 2, L * 0.2
	metal() R(f, f + 0.18, 0.04, 0.06, BLK, 8) R(f + 0.18, g - 0.5, 0.04, 0.045, STEEL, 8) bore(L, 0.04, 0.032)
	poly()
	S({ { f + 0.55, -0.1 }, { g + 1.0, -0.1 }, { g + 1.08, 0.04 }, { g + 1.0, 0.18 }, { f + 0.55, 0.14 } }, 0.24, "#24272c", 0.05)
	S({ { f + 0.6, 0.12 }, { f + 0.72, 0.12 }, { g - 0.24, 0.4 }, { g - 0.34, 0.42 } }, 0.12, "#24272c", 0.015)
	S({ { g - 0.36, 0.36 }, { g + 0.34, 0.36 }, { g + 0.34, 0.45 }, { g - 0.38, 0.44 } }, 0.13, "#24272c", 0.02)
	S({ { g + 0.22, 0.14 }, { g + 0.42, 0.14 }, { g + 0.36, 0.45 }, { g + 0.26, 0.45 } }, 0.13, "#24272c", 0.02)
	S({ { g - 0.3, 0.12 }, { g - 0.2, 0.12 }, { g - 0.14, 0.4 }, { g - 0.24, 0.4 } }, 0.06, "#1a1c20", 0.01)
	grip(g - 0.12, g + 0.13, -0.08, 0.48, 0.19, BLK, 0.13)
	guard(g - 0.4, g - 0.06, -0.09, 0.2, BLK)
	mag(g + 0.36, g + 0.6, -0.08, 0.5, 0.14, STEEL, 0.02, 0.08)
	S({ { g + 0.72, -0.06 }, { g + 1.04, -0.06 }, { g + 1.08, -0.34 }, { g + 0.94, -0.34 } }, 0.2, "#24272c", 0.04)
	S({ { g + 1.02, 0.16 }, { g + 1.1, 0.14 }, { g + 1.14, -0.34 }, { g + 1.06, -0.36 } }, 0.22, "#0e0f12", 0.02)
	metal() bipod(f + 0.62, -0.02, 0.5, 78)
end }

D.SR1 = { 4.2, function(L) sniper(L, { stock = NAVY, steel = STEEL, furn = "#222d40" }) end }
D.AWP = { 4.3, function(L) sniper(L, { stock = "#55613f", furn = "#3d472d", brake = 0.15, thumb = true, mag = 0.24, pod = true, podAt = 78, barrel = 0.05, fat = 1.8 }) end }
D.BAR50 = { 4.9, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	S({ { f, 0.0 }, { f + 0.3, 0.02 }, { f + 0.3, 0.18 }, { f, 0.2 } }, 0.26, BLK, 0.04)
	for i = 0, 1 do B(f + 0.06 + i * 0.12, f + 0.12 + i * 0.12, 0.03, 0.17, 0.27, "#060608") end
	bore(L, 0.1, 0.05)
	R(f + 0.28, g - 1.5, 0.1, 0.055, STEEL, 12, 0, 0.075)
	for i = 0, 7 do R(f + 0.8 + i * 0.09, f + 0.83 + i * 0.09, 0.1, 0.075, STEEL, 10) end
	S({ { g - 1.6, -0.02 }, { g + 0.16, -0.02 }, { g + 0.16, 0.25 }, { g - 1.6, 0.25 } }, 0.24, SAND, 0.03)
	slots(g - 1.5, g - 0.9, 4, 0.12, 0.246, 0.07)
	S({ { g - 1.0, -0.14 }, { g + 0.2, -0.14 }, { g + 0.2, 0 }, { g - 1.0, 0 } }, 0.22, SAND, 0.02)
	B(g - 0.62, g - 0.24, 0.08, 0.19, 0.03, BLK, 0.11)
	rail(g - 1.55, g + 0.12, 0.25, 0.13, BLK)
	scope(g - 0.95, g + 0.14, 0.47, 0.08, BLK, 1.7)
	bipod(g - 1.5, -0.02, 0.74, 0)
	guard(g - 0.38, g - 0.06, -0.14, 0.16, BLK)
	poly()
	mag(g - 0.86, g - 0.46, -0.12, 0.42, 0.18, BLK, 0)
	grip(g - 0.12, g + 0.15, -0.1, 0.52, 0.2, BLK, 0.15)
	S({ { g + 0.18, 0.14 }, { g + 0.18, -0.1 }, { g + 0.98, -0.1 }, { g + 0.98, 0.14 } }, 0.2, SAND, 0.04)
	grip(g + 0.56, g + 0.72, -0.08, 0.3, 0.14, BLK, 0.02)
	S({ { g + 0.96, 0.2 }, { g + 1.08, 0.18 }, { g + 1.1, -0.32 }, { g + 0.98, -0.34 } }, 0.22, "#0e0f12", 0.03)
end }
D.DMR = { 3.9, function(L)
	sniper(L, { stock = WOOD, steel = DARK, semi = true, mag = 0.36, free = 1.15, barrel = 0.045, furn = WALNUT, fat = 1.5 })
	metal() local f = -L / 2
	S({ { f + 0.28, 0.08 }, { f + 0.38, 0.08 }, { f + 0.36, 0.3 }, { f + 0.31, 0.3 } }, 0.05, BLK, 0.01)
	R(f + 0.7, f + 1.2, 0.0, 0.035, DARK, 8)
end }
D.MOS = { 4.4, function(L)
	local f, g = -L / 2, L * 0.2
	sniper(L, { stock = WOOD2, steel = "#3b3a3c", free = 0.5, scope = false, railed = false, furn = WOOD2, barrel = 0.04 })
	metal()
	for _, z in { f + 0.75, f + 1.35 } do R(z, z + 0.08, 0.0, 0.135, STEEL, 12) end
	scope(g - 0.9, g - 0.02, 0.36, 0.055, BLK, 1.25)
	B(f + 0.08, f + 0.13, 0.13, 0.26, 0.04, BLK)
end }

local function belt(z, y, n, side)
	for i = 0, n - 1 do
		R(z - 0.14, z + 0.1, y - i * 0.075, 0.028, BRASS, 6, side + math.sin(i * 0.5) * 0.02)
		R(z - 0.22, z - 0.14, y - i * 0.075, 0.018, "#8a4b2a", 6, side + math.sin(i * 0.5) * 0.02, 0.006)
	end
end
D.M249 = { 3.7, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	R(f, f + 0.2, 0.08, 0.06, BLK, 8) R(f + 0.2, g - 0.9, 0.08, 0.05, STEEL, 10) bore(L, 0.08, 0.036)
	R(f + 0.7, g - 0.9, -0.04, 0.045, STEEL, 8)
	S({ { f + 0.34, 0.06 }, { f + 0.44, 0.06 }, { f + 0.42, 0.32 }, { f + 0.36, 0.32 } }, 0.06, BLK, 0.01)
	S({ { g - 0.95, -0.12 }, { g + 0.14, -0.12 }, { g + 0.14, 0.14 }, { g - 0.95, 0.14 } }, 0.25, "#343942", 0.02)
	S({ { g - 0.8, 0.13 }, { g + 0.1, 0.13 }, { g + 0.04, 0.27 }, { g - 0.72, 0.29 } }, 0.24, "#2b2f37", 0.04)
	rail(g - 0.66, g + 0.0, 0.28, 0.12, BLK)
	S({ { g - 1.05, 0.12 }, { g - 0.95, 0.12 }, { g - 0.95, 0.42 }, { g - 1.05, 0.42 } }, 0.05, STEEL, 0.01) -- carry handle
	poly() S({ { g - 1.2, 0.4 }, { g - 0.86, 0.4 }, { g - 0.86, 0.47 }, { g - 1.2, 0.47 } }, 0.09, BLK, 0.02)
	S({ { f + 0.95, -0.14 }, { g - 0.94, -0.16 }, { g - 0.94, 0.04 }, { f + 0.95, 0.02 } }, 0.25, BLK, 0.05)
	S({ { g - 0.78, -0.12 }, { g - 0.26, -0.12 }, { g - 0.26, -0.56 }, { g - 0.78, -0.56 } }, 0.32, OD, 0.05, -0.04) -- ammo box
	metal() belt(g - 0.4, 0.16, 4, -0.16)
	bipod(f + 0.85, -0.04, 0.66, 0)
	guard(g - 0.24, g - 0.02, -0.12, 0.16, BLK)
	poly() grip(g - 0.1, g + 0.15, -0.1, 0.5, 0.19, BLK, 0.14)
	S({ { g + 0.12, 0.12 }, { g + 0.12, -0.1 }, { g + 0.94, -0.36 }, { g + 0.98, 0.08 } }, 0.18, BLK, 0.04)
	S({ { g + 0.95, 0.1 }, { g + 1.03, 0.08 }, { g + 1.0, -0.38 }, { g + 0.92, -0.38 } }, 0.2, "#0e0f12", 0.02)
end }
D.M60 = { 4.0, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	R(f, f + 0.22, 0.08, 0.065, BLK, 8) R(f + 0.22, g - 1.0, 0.08, 0.055, STEEL, 10) bore(L, 0.08, 0.038)
	R(f + 0.7, g - 1.0, -0.06, 0.06, DARK, 10)
	S({ { f + 0.3, 0.08 }, { f + 0.42, 0.08 }, { f + 0.38, 0.34 }, { f + 0.33, 0.34 } }, 0.06, BLK, 0.01)
	S({ { g - 1.05, -0.12 }, { g + 0.16, -0.12 }, { g + 0.16, 0.15 }, { g - 1.05, 0.15 } }, 0.26, "#3a3e47", 0.02)
	S({ { g - 0.7, 0.14 }, { g + 0.14, 0.14 }, { g + 0.1, 0.28 }, { g - 0.62, 0.3 } }, 0.27, "#2c3037", 0.05)
	S({ { g - 0.98, 0.14 }, { g - 0.9, 0.14 }, { g - 0.86, 0.4 }, { g - 0.94, 0.4 } }, 0.05, STEEL, 0.01)
	S({ { g - 1.12, 0.38 }, { g - 0.78, 0.38 }, { g - 0.78, 0.44 }, { g - 1.12, 0.44 } }, 0.08, BLK, 0.02)
	belt(g - 0.34, 0.18, 9, -0.17)
	bipod(f + 0.4, 0.0, 0.76, 0)
	poly()
	S({ { f + 1.1, -0.18 }, { g - 1.04, -0.18 }, { g - 1.04, 0.0 }, { f + 1.1, 0.0 } }, 0.27, BLK, 0.06)
	slots(f + 1.18, g - 1.1, 4, -0.08, 0.276, 0.06)
	guard(g - 0.36, g - 0.06, -0.12, 0.17, BLK) grip(g - 0.11, g + 0.14, -0.1, 0.5, 0.19, BLK, 0.13)
	S({ { g + 0.14, 0.16 }, { g + 0.14, -0.1 }, { g + 0.5, -0.12 }, { g + 1.0, -0.32 }, { g + 1.04, 0.14 } }, 0.19, BLK, 0.045)
end }
D.MINI = { 3.8, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		R(f, g - 0.7, math.sin(a) * 0.14, 0.045, STEEL, 8, math.cos(a) * 0.14)
		R(f - 0.004, f + 0.01, math.sin(a) * 0.14, 0.03, "#050507", 6, math.cos(a) * 0.14)
	end
	R(f, g - 0.7, 0, 0.05, DARK, 8)
	for _, z in { f + 0.08, f + 0.75, f + 1.45 } do R(z, z + 0.09, 0, 0.21, DARK, 14) end
	R(g - 0.8, g - 0.62, 0, 0.2, GREY, 14, 0, 0.27)
	R(g - 0.62, g + 0.2, 0, 0.27, "#363b44", 14)
	R(g + 0.2, g + 0.42, 0, 0.27, GREY, 14, 0, 0.17)
	R(g - 0.2, g + 0.5, 0.06, 0.13, DARK, 12, -0.32) -- motor
	S({ { g - 0.46, -0.2 }, { g + 0.12, -0.2 }, { g + 0.12, -0.62 }, { g - 0.46, -0.62 } }, 0.36, OD, 0.04, -0.3)
	belt(g - 0.14, 0.02, 5, -0.3)
	S({ { g - 0.5, 0.22 }, { g - 0.42, 0.22 }, { g - 0.36, 0.5 }, { g - 0.44, 0.5 } }, 0.06, STEEL, 0.01)
	S({ { g + 0.06, 0.22 }, { g + 0.14, 0.22 }, { g + 0.08, 0.5 }, { g + 0.0, 0.5 } }, 0.06, STEEL, 0.01)
	poly() S({ { g - 0.48, 0.48 }, { g + 0.12, 0.48 }, { g + 0.12, 0.56 }, { g - 0.48, 0.56 } }, 0.11, BLK, 0.03)
	grip(g - 0.12, g + 0.14, -0.22, 0.42, 0.18, BLK, 0.1)
end }
D.RPG = { 4.2, function(L)
	local f, g = -L / 2, L * 0.2
	metal()
	-- the warhead
	R(f, f + 0.12, 0.12, 0.03, STEEL, 10, 0, 0.05)
	R(f + 0.12, f + 0.62, 0.12, 0.05, "#5c6642", 14, 0, 0.21)
	R(f + 0.62, f + 0.78, 0.12, 0.21, "#5c6642", 14)
	R(f + 0.78, f + 1.12, 0.12, 0.21, "#4d5637", 14, 0, 0.09)
	R(f + 0.7, f + 0.74, 0.12, 0.215, "#d8b23a", 14)
	R(f + 1.1, f + 1.5, 0.12, 0.09, DARK, 12)
	R(f + 1.4, g + 1.0, 0.12, 0.115, "#3b4030", 14)
	R(g + 1.0, g + 1.3, 0.12, 0.115, "#3b4030", 14, 0, 0.24)
	R(g + 1.28, g + 1.31, 0.12, 0.21, "#08080a", 14)
	S({ { f + 1.5, 0.2 }, { f + 1.6, 0.2 }, { f + 1.58, 0.42 }, { f + 1.52, 0.42 } }, 0.06, BLK, 0.01)
	S({ { g - 0.3, 0.2 }, { g + 0.1, 0.2 }, { g + 0.1, 0.44 }, { g - 0.24, 0.44 } }, 0.1, BLK, 0.02, -0.1)
	R(g - 0.34, g + 0.2, 0.42, 0.06, BLK, 10, -0.1)
	S({ { g - 0.34, 0.04 }, { g + 0.2, 0.04 }, { g + 0.16, -0.1 }, { g - 0.3, -0.1 } }, 0.12, DARK, 0.02)
	guard(g - 0.36, g - 0.08, -0.08, 0.16, DARK)
	poly()
	R(g - 0.75, g - 0.38, 0.12, 0.15, WOOD, 14) R(g + 0.3, g + 0.85, 0.12, 0.16, WOOD, 14)
	grip(g - 0.12, g + 0.12, -0.08, 0.48, 0.18, WOOD, 0.1)
	grip(g + 0.4, g + 0.58, 0.0, 0.42, 0.16, WOOD, 0.04)
end }
D.STUN = { 1.2, function(L)
	local f, g = -L / 2, L * 0.2
	poly()
	S({ { f + 0.1, 0.0 }, { g + 0.24, -0.02 }, { g + 0.24, 0.2 }, { g + 0.12, 0.26 }, { f + 0.1, 0.24 } }, 0.25, "#e2b51f", 0.05)
	S({ { f, 0.0 }, { f + 0.2, 0.0 }, { f + 0.2, 0.25 }, { f, 0.22 } }, 0.27, BLK, 0.03)
	B(f + 0.3, g + 0.1, 0.08, 0.14, 0.258, BLK)
	guard(g - 0.36, g - 0.06, -0.01, 0.2, BLK)
	grip(g - 0.14, g + 0.18, 0, 0.56, 0.22, BLK, 0.13, "#2f3138")
	metal() for side = -1, 1, 2 do B(f - 0.01, f + 0.03, 0.08, 0.15, 0.05, LIGHT, side * 0.07) end
end }
D.FRAG = { 0.6, function()
	poly()
	K:color("#50593a")
	local rings = {}
	for i = 0, 8 do
		local t = i / 8
		local y = -0.3 + t * 0.54
		local r = math.max(0.09, 0.25 * math.sqrt(math.max(0, 1 - (2 * t - 1) ^ 2 * 0.86)))
		local ring = {}
		for j = 1, 12 do local a = j / 12 * math.pi * 2 ring[j] = Vector3.new(math.cos(a) * r, y, math.sin(a) * r) end
		rings[i + 1] = ring
	end
	K:loft(rings, nil, { caps = true })
	for i = 0, 2 do K:color("#3c442b") K:cyl(0, -0.17 + i * 0.12, 0, 0.256 - math.abs(i - 1) * 0.022, 0.02, 12, { bottom = true }) end
	metal()
	K:color(GREY) K:cyl(0, 0.23, 0, 0.09, 0.12, 10)
	S({ { 0.02, 0.36 }, { 0.12, 0.36 }, { 0.3, 0.12 }, { 0.3, -0.14 }, { 0.26, -0.14 }, { 0.24, 0.1 } }, 0.08, LIGHT, 0.01)
	K:color(CHROME)
	for j = 0, 9 do
		local a = j / 10 * math.pi * 2
		K:at(CFrame.new(0, 0.32, -0.2) * CFrame.Angles(0, 0, a) * CFrame.new(0.1, 0, 0), function() K:box(0, -0.035, 0, 0.022, 0.07, 0.022, { bottom = true }) end)
	end
end }
Guns.DRAW = D

local function draw(id)
	K = MK.new("Gun_" .. id)
	K.smooth = 32
	K.collide = { metal = "none", trim = "none" }
	local d = assert(D[id], id)
	d[2](d[1])
	return K, d[1]
end

local function dressUp(model, id, L)
	model.Name = id
	model:SetAttribute("Length", L)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.Material = Enum.Material.SmoothPlastic
			part.Reflectance = if part.Name == "metal" then 0.05 else 0
			part.CastShadow = false
			part.CanQuery, part.CanCollide, part.CanTouch = false, false, false
		end
	end
end

function Guns.preview(id, cf)
	local k, L = draw(id)
	local model = k:preview(cf)
	dressUp(model, id, L)
	return model
end

function Guns.publish(id)
	local k, L = draw(id)
	local model = k:finish()
	dressUp(model, id, L)
	local assets = game.ReplicatedStorage.Assets
	local folder = assets:FindFirstChild("Weapons") or Instance.new("Folder")
	folder.Name = "Weapons"
	folder.Parent = assets
	local old = folder:FindFirstChild(id)
	if old then old:Destroy() end
	model.Parent = folder
	return model
end

-- The drawing helpers, for other kits: they draw into the MeshKit `kit`.
function Guns.helpers(kit)
	K = kit
	return S, R, B
end

return Guns
