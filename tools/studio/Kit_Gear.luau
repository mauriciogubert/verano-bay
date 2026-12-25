-- Studio tool: worn armour and masks as meshes, built with MeshKit and kept in ReplicatedStorage.Assets.Gear.<id>: a Model
-- with one child Model per body part ("head", "torso", "arms", "legs"), each about that limb's centre (front faces -Z).
-- Drawn for R6: the head is 1.2 across, the torso 2 x 2 x 1, an arm or a leg 1 x 2 x 1.

local MK = require(script.Parent.MeshKit)
local Guns = require(script.Parent.Kit_Guns)
local Gear = {}

local BLK, DARK, GREY, MID, LIGHT = "#19191b", "#2a2b2e", "#4a4c51", "#6c6f75", "#a2a6ac"
local TAN, SAND, OD, OD2, NAVY, NAVY2 = "#9c8358", "#b89f72", "#4b5236", "#5d6646", "#1f2b47", "#2e3f66"
local GOLD, GOLD2, RED, WHITE = "#cf9d2a", "#e6c052", "#a3241f", "#e8e6df"

local K, S, R, B

-- A slab facing the front: profile { {x, y}, ... }, middle at z, thickness d.
local function F(pts, z, d, col, b)
	K:at(CFrame.new(0, 0, z) * CFrame.Angles(0, math.pi / 2, 0), function()
		S(pts, d, col, b)
	end)
end

-- A box with cut corners and soft edges; x, y, z = its middle.
local function RB(x, y, z, w, h, d, col, c, b)
	c = math.min(c or 0.06, w * 0.4, h * 0.4)
	local hw, hh = w / 2, h / 2
	F({
		{ x - hw + c, y - hh }, { x + hw - c, y - hh }, { x + hw, y - hh + c }, { x + hw, y + hh - c },
		{ x + hw - c, y + hh }, { x - hw + c, y + hh }, { x - hw, y + hh - c }, { x - hw, y - hh + c },
	}, z, d, col, b or 0.03)
end

-- The same slab on a side of the body: s = -1 left, 1 right; z along, thickness outward.
local function side(s, z, y, w, h, x, d, col, c, b)
	K:at(CFrame.new(0, 0, 0) * CFrame.Angles(0, -s * math.pi / 2, 0), function()
		RB(s * z, y, -x, w, h, d, col, c, b)
	end)
end

-- A shell round the vertical axis: rings { {y, rx, rz, dz?}, ... } from the bottom up, over the angles a0..a1 (degrees from
-- the front, to the right). A whole turn closes.
local function shell(rings, col, a0, a1, n, square)
	a0, a1, n = a0 or 0, a1 or 360, n or 20
	local whole = a1 - a0 >= 359.9
	local count = if whole then n else math.max(3, math.ceil(n * (a1 - a0) / 360)) + 1
	local out = {}
	for i, r in rings do
		local ring = {}
		for j = 1, count do
			local a = math.rad(a0 + (a1 - a0) * (j - 1) / (if whole then count else count - 1))
			local sx, cz = math.sin(a), math.cos(a)
			local p = square or 2.6 -- a rounded square, like the head
			local k = 1 / (math.abs(sx) ^ p + math.abs(cz) ^ p) ^ (1 / p)
			ring[j] = Vector3.new(sx * k * r[2], r[1], -cz * k * r[3] + (r[4] or 0))
		end
		out[i] = ring
	end
	K:color(col)
	K:loft(out, nil, { open = not whole })
	if whole and rings[#rings][2] > 0.02 then
		local top = {}
		for i = #out[#out], 1, -1 do table.insert(top, out[#out][i]) end
		K:poly(top)
	end
end

-- The same shell seen from inside as well (visors, brims).
local function both(rings, col, a0, a1, n, square)
	shell(rings, col, a0, a1, n, square)
	local back = {}
	for i = #rings, 1, -1 do
		local r = rings[i]
		table.insert(back, { r[1], r[2] - 0.02, r[3] - 0.02, r[4] })
	end
	shell(back, col, a0, a1, n, square)
end

local function dome(y, w, h, d, col, dz, n)
	local rings = {}
	for i = 0, 7 do
		local a = i / 7 * math.pi / 2
		rings[i + 1] = { y + math.sin(a) * h, math.max(0.001, math.cos(a) ^ 0.72 * w), math.max(0.001, math.cos(a) ^ 0.72 * d), dz }
	end
	shell(rings, col, 0, 360, n or 20)
end

local function paint() K:layer("trim") end
local function hard() K:layer("metal") end
local function glass() K:layer("visor") end

local function strap(x, y0, y1, z0, z1, w, col) -- a band down the cheek
	for s = -1, 1, 2 do
		K:color(col)
		K:box(s * x, y0, (z0 + z1) / 2, w, y1 - y0, z1 - z0, { bottom = true })
	end
end

local D = {} -- id -> { part = function }

-- Helmets ----------------------------------------------------------------------------------------------------------

D.helmet1 = { head = function()
	hard()
	dome(0.2, 0.76, 0.62, 0.8, "#2a68bd")
	shell({ { 0.14, 0.75, 0.79 }, { 0.2, 0.78, 0.82 }, { 0.26, 0.76, 0.8 } }, BLK)
	paint()
	for i = -2, 2 do RB(i * 0.21, 0.62 - math.abs(i) * 0.05, -0.62 + math.abs(i) * 0.035, 0.09, 0.2, 0.16, "#122848", 0.04, 0.02) end
	RB(0, 0.36, -0.79, 0.5, 0.12, 0.05, WHITE, 0.04)
	strap(0.64, -0.55, 0.2, -0.22, -0.12, 0.05, BLK) strap(0.64, -0.2, 0.2, 0.16, 0.26, 0.05, BLK)
	RB(0, -0.62, -0.2, 1.2, 0.07, 0.12, BLK, 0.02)
end }
D.helmet4 = { head = function()
	hard()
	dome(0.24, 0.74, 0.58, 0.8, "#d9a614")
	shell({ { 0.2, 0.92, 0.96, -0.02 }, { 0.25, 0.9, 0.94, -0.02 }, { 0.3, 0.72, 0.78 } }, "#d9a614")
	RB(0, 0.26, -0.98, 1.1, 0.05, 0.3, "#c79610", 0.02)
	for i = -1, 1 do
		K:color("#b98a0d") K:box(i * 0.22, 0.42, 0, 0.09, 0.42 - math.abs(i) * 0.05, 0.98, { taper = { 0.7, 0.4 }, bottom = true })
	end
	paint() RB(0, 0.45, -0.78, 0.34, 0.2, 0.05, WHITE, 0.04)
	strap(0.62, -0.1, 0.24, -0.1, 0, 0.05, BLK)
end }
local function riding(body, accent, visor)
	return { head = function()
		hard()
		dome(0.28, 0.8, 0.56, 0.84, body)
		shell({ { -0.12, 0.8, 0.84 }, { 0.28, 0.8, 0.84 } }, body, 58, 302)
		shell({ { -0.62, 0.62, 0.72, -0.02 }, { -0.5, 0.74, 0.86, -0.03 }, { -0.3, 0.79, 0.9, -0.03 }, { -0.12, 0.8, 0.86, 0 } }, body)
		shell({ { 0.26, 0.82, 0.86 }, { 0.34, 0.81, 0.85 } }, BLK, -62, 62)
		shell({ { -0.16, 0.81, 0.88, -0.01 }, { -0.1, 0.82, 0.88, -0.01 } }, BLK, -62, 62)
		paint()
		RB(0, -0.4, -0.93, 0.44, 0.14, 0.06, BLK, 0.05) -- chin vent
		RB(-0.3, 0.62, -0.62, 0.18, 0.1, 0.2, BLK, 0.04) RB(0.3, 0.62, -0.62, 0.18, 0.1, 0.2, BLK, 0.04)
		if accent then
			shell({ { 0.36, 0.8, 0.84 }, { 0.42, 0.79, 0.83 } }, accent)
			RB(0, 0.84, 0, 0.26, 0.05, 1.0, accent, 0.02)
			shell({ { -0.3, 0.8, 0.905, -0.03 }, { -0.22, 0.81, 0.9, -0.02 } }, accent, 62, 298)
		end
		hard()
		side(-1, -0.1, 0.12, 0.2, 0.2, 0.83, 0.05, DARK, 0.08) side(1, -0.1, 0.12, 0.2, 0.2, 0.83, 0.05, DARK, 0.08)
		glass()
		shell({ { -0.14, 0.785, 0.83 }, { 0.08, 0.81, 0.87, -0.02 }, { 0.3, 0.79, 0.83 } }, visor or "#141a26", -64, 64)
	end }
end
D.helmet3 = riding("#1f2023", nil, "#1b2436")
D.helmet8 = riding("#a81f1c", WHITE, "#20242c")
D.helmet5 = { head = function()
	hard()
	dome(0.2, 0.78, 0.6, 0.84, "#1f2a40")
	shell({ { -0.28, 0.76, 0.8 }, { 0.2, 0.78, 0.84 } }, "#1f2a40", 78, 282)
	shell({ { 0.16, 0.8, 0.86 }, { 0.26, 0.8, 0.86 } }, BLK)
	shell({ { -0.36, 0.7, 0.78, 0.04 }, { -0.26, 0.77, 0.82 } }, BLK, 90, 270)
	side(-1, -0.12, 0.2, 0.24, 0.24, 0.84, 0.06, DARK, 0.1) side(1, -0.12, 0.2, 0.24, 0.24, 0.84, 0.06, DARK, 0.1)
	paint() RB(0, 0.44, -0.82, 0.5, 0.14, 0.06, WHITE, 0.03)
	glass()
	both({ { -0.72, 0.8, 0.98, -0.02 }, { -0.4, 0.84, 1.03, -0.02 }, { 0, 0.85, 1.02, -0.02 }, { 0.3, 0.83, 0.94 } }, "#b9cfe0", -76, 76)
	hard() shell({ { 0.28, 0.85, 0.96 }, { 0.36, 0.83, 0.93 } }, BLK, -76, 76)
end }
local function combat(col, col2, night)
	return { head = function()
		hard()
		dome(0.22, 0.77, 0.6, 0.84, col)
		shell({ { -0.16, 0.78, 0.8, 0.02 }, { 0.0, 0.8, 0.84, 0.01 }, { 0.22, 0.77, 0.84 } }, col, 74, 286)
		shell({ { 0.17, 0.79, 0.88 }, { 0.25, 0.78, 0.86 } }, col2)
		paint()
		for s = -1, 1, 2 do -- headset
			side(s, 0.02, -0.1, 0.42, 0.5, 0.78, 0.18, BLK, 0.12, 0.05)
			side(s, 0.02, -0.1, 0.24, 0.3, 0.88, 0.05, DARK, 0.08)
			side(s, -0.1, 0.34, 0.6, 0.08, 0.79, 0.07, BLK, 0.02)
		end
		K:color(BLK) K:box(-0.62, -0.42, -0.6, 0.05, 0.05, 0.5, { yaw = 28, bottom = true }) -- microphone
		RB(-0.34, -0.4, -0.8, 0.14, 0.1, 0.1, BLK, 0.03)
		strap(0.64, -0.6, 0.05, -0.3, -0.2, 0.045, DARK)
		RB(0, -0.62, -0.42, 0.5, 0.09, 0.3, DARK, 0.03)
		RB(0, 0.66, 0, 0.5, 0.36, 0.0 + 1.36, col2, 0.05) -- patches
		hard()
		RB(0, 0.5, -0.86, 0.26, 0.24, 0.1, BLK, 0.03)
		if night then
			for _, x in { -0.33, -0.12, 0.12, 0.33 } do
				local z = -1.0 + math.abs(x) * 0.25
				R(z - 0.26, z + 0.1, 0.78, 0.095, "#26282a", 12, x)
				R(z - 0.31, z - 0.26, 0.78, 0.11, BLK, 12, x)
				R(z - 0.316, z - 0.3, 0.78, 0.085, "#3f8f5a", 12, x)
			end
			RB(0, 0.68, -0.92, 0.7, 0.12, 0.2, BLK, 0.04)
			paint() RB(0, 0.5, 0.86, 0.4, 0.3, 0.16, BLK, 0.05) -- battery
		else -- goggles pushed up
			paint()
			shell({ { 0.34, 0.8, 0.88 }, { 0.46, 0.76, 0.85 } }, BLK)
			RB(0, 0.44, -0.88, 0.92, 0.32, 0.16, BLK, 0.1)
			glass() RB(0, 0.44, -0.965, 0.8, 0.22, 0.04, "#6b4a20", 0.08)
		end
	end }
end
D.helmet2 = combat(OD, OD2, false)
D.helmet6 = combat("#26282a", "#333538", true)
D.helmet7 = { head = function()
	hard()
	dome(0.3, 0.86, 0.6, 0.9, "#4b4e4a")
	shell({ { -0.74, 0.74, 0.8 }, { -0.62, 0.86, 0.94, -0.02 }, { 0.3, 0.87, 0.92 } }, "#4b4e4a", 34, 326)
	shell({ { -0.74, 0.76, 0.86, -0.02 }, { -0.6, 0.88, 1.0, -0.03 }, { 0.0, 0.9, 1.02, -0.03 } }, "#3a3d3a", -90, 90)
	shell({ { 0.26, 0.9, 0.98, -0.01 }, { 0.42, 0.88, 0.95 }, { 0.5, 0.82, 0.88 } }, "#3a3d3a", -90, 90)
	for s = -1, 1, 2 do
		side(s, -0.05, 0.05, 0.4, 0.46, 0.92, 0.1, "#2f312f", 0.1)
		for i = 0, 3 do RB(s * (0.16 + i * 0.13), -0.3, -1.05 + i * 0.03, 0.06, 0.2, 0.05, "#101110", 0.02) end
		K:color(MID) for _, y in { -0.5, 0.36 } do R(-1.04, -0.9, y, 0.045, MID, 8, s * 0.55) end
	end
	RB(0, 0.88, 0.05, 0.18, 0.1, 1.2, "#3a3d3a", 0.03)
	glass() shell({ { -0.02, 0.86, 0.95, -0.02 }, { 0.28, 0.86, 0.94, -0.01 } }, "#3a1512", -70, 70)
end }

-- Vests ------------------------------------------------------------------------------------------------------------

local function panels(col, d, w, y0, y1, neck)
	local h = w / 2
	for s = -1, 1, 2 do
		local z = s * (0.5 + d / 2)
		F({ { -h, y0 }, { h, y0 }, { h, y1 - 0.34 }, { h - 0.16, y1 - 0.12 }, { neck, y1 - 0.12 }, { -neck, y1 - 0.12 }, { -h + 0.16, y1 - 0.12 }, { -h, y1 - 0.34 } }, z, d, col, 0.05)
	end
end
local function shoulders(col, w, y, d)
	for s = -1, 1, 2 do
		S({ { -0.5 - d, y - 0.24 }, { -0.5 - d + 0.02, y }, { -0.3, y + 0.12 }, { 0.3, y + 0.12 }, { 0.5 + d - 0.02, y }, { 0.5 + d, y - 0.24 }, { 0.5 + d - 0.05, y - 0.02 - 0.22 }, { -0.5 - d + 0.05, y - 0.24 } }, w, col, 0.03, s * 0.62)
	end
end
local function belt(col, y, h, d)
	RB(0, y, 0, 2.05, h, 1.0 + d * 2, col, 0.03, 0.03)
end
local function webbing(col, z, y0, y1, w)
	local n = math.floor((y1 - y0) / 0.14)
	for i = 0, n do
		local y = y0 + i * 0.14
		RB(0, y, z, w, 0.05, 0.03, col, 0.01, 0.008)
	end
end
local function pouch(x, y, z, w, h, d, col, flap)
	RB(x, y, z - d / 2, w, h, d, col, 0.05, 0.04)
	RB(x, y + h * 0.32, z - d / 2 - 0.02, w + 0.02, h * 0.4, d + 0.01, flap or col, 0.04, 0.03)
	RB(x, y + h * 0.1, z - d - 0.025, 0.07, 0.07, 0.03, BLK, 0.015, 0.01)
end
local function mags(x, y, z, col, magc)
	RB(x, y, z - 0.09, 0.34, 0.5, 0.18, col, 0.04, 0.03)
	RB(x, y + 0.28, z - 0.09, 0.26, 0.16, 0.11, magc or BLK, 0.03, 0.02)
	RB(x, y + 0.06, z - 0.19, 0.36, 0.05, 0.03, BLK, 0.01, 0.01)
end

local function carrier(p)
	return { torso = function()
		paint()
		panels(p.col, 0.16, 1.66, -0.72, 1.06, 0.36)
		RB(0, 0.02, -0.7, 1.4, 1.36, 0.1, p.plate, 0.16, 0.05)
		RB(0, 0.02, 0.7, 1.4, 1.36, 0.1, p.plate, 0.16, 0.05)
		shoulders(p.col, 0.34, 1.02, 0.16)
		for s = -1, 1, 2 do RB(s * 0.62, 0.8, -0.72, 0.26, 0.16, 0.08, BLK, 0.03) end
		belt(p.col, -0.38, 0.46, 0.09)
		webbing(p.web, -0.765, -0.42, 0.5, 1.3) webbing(p.web, 0.765, -0.42, 0.5, 1.3)
		for i = -1, 1 do mags(i * 0.4, -0.36, -0.77, p.pouch, p.magc) end
		RB(0, 0.44, -0.78, 0.62, 0.17, 0.03, p.patch or p.web, 0.03, 0.01)
		pouch(0.02, -0.1, 0.0 + 0.0, 0.01, 0.01, 0.01, p.pouch)
		for s = -1, 1, 2 do side(s, 0, -0.38, 0.5, 0.4, 1.06, 0.08, p.pouch, 0.05) end
		K:at(CFrame.Angles(0, math.pi, 0), function() pouch(0, -0.2, -0.76, 0.9, 0.62, 0.2, p.pouch, p.col) end)
	end }
end
D.vest1 = { torso = function()
	paint()
	panels(NAVY, 0.09, 1.72, -0.72, 1.06, 0.4)
	shoulders(NAVY, 0.32, 1.02, 0.09)
	belt(NAVY2, -0.42, 0.2, 0.1)
	RB(0, 0.18, -0.605, 1.2, 0.05, 0.03, NAVY2, 0.01) RB(0, 0.62, -0.605, 1.0, 0.05, 0.03, NAVY2, 0.01)
	for s = -1, 1, 2 do RB(s * 0.62, 0.78, -0.61, 0.3, 0.2, 0.06, NAVY2, 0.03) side(s, 0, -0.42, 0.34, 0.26, 1.03, 0.05, NAVY2, 0.03) end
end }
D.vest3 = { torso = function()
	paint()
	local c = "#26282c"
	panels(c, 0.1, 1.86, -0.9, 1.08, 0.34)
	shoulders(c, 0.4, 1.03, 0.1)
	RB(0, 0, -0.62, 0.06, 1.7, 0.03, LIGHT, 0.01, 0.01)
	RB(0.48, 0.42, -0.62, 0.5, 0.2, 0.04, "#c9cdd2", 0.03) RB(-0.48, 0.42, -0.63, 0.44, 0.42, 0.05, DARK, 0.04)
	pouch(-0.52, -0.42, -0.6, 0.5, 0.5, 0.14, DARK, GREY) pouch(0.52, -0.42, -0.6, 0.5, 0.5, 0.14, DARK, GREY)
	RB(0, 0.44, 0.62, 1.2, 0.3, 0.04, "#c9cdd2", 0.03)
	belt(DARK, -0.8, 0.2, 0.12)
end }
D.vest4 = carrier({ col = TAN, plate = "#a88f63", web = "#85704a", pouch = "#8f794f", patch = OD })
D.vest9 = carrier({ col = OD, plate = OD2, web = "#383e28", pouch = "#424930", patch = SAND, magc = "#2c3022" })
D.vest8 = carrier({ col = "#1c1b1a", plate = GOLD, web = GOLD2, pouch = GOLD, patch = BLK, magc = GOLD2 })
D.vest5 = { torso = function()
	paint()
	local c = "#1d1e20"
	panels(c, 0.14, 1.78, -0.8, 1.06, 0.36)
	RB(0, 0.05, 0.68, 1.4, 1.3, 0.1, DARK, 0.14, 0.05)
	shoulders(c, 0.36, 1.02, 0.14)
	belt("#121314", -0.72, 0.26, 0.14)
	webbing("#303236", -0.655, -0.3, 0.7, 1.4)
	mags(-0.56, -0.2, -0.65, DARK) mags(-0.18, -0.2, -0.65, DARK)
	pouch(0.42, -0.26, -0.65, 0.56, 0.46, 0.2, DARK, GREY)
	RB(0.56, 0.5, -0.74, 0.22, 0.42, 0.14, BLK, 0.04) K:color(BLK) K:cyl(0.62, 0.7, -0.74, 0.025, 0.5, 6) -- radio
	K:color(GREY) K:cyl(0.5, 0.7, -0.74, 0.04, 0.05, 8)
	RB(-0.36, 0.52, -0.67, 0.6, 0.2, 0.04, "#8b8f95", 0.03)
	R(-0.86, -0.62, 0.8, 0.06, BLK, 10, -0.66) R(-0.865, -0.85, 0.8, 0.05, "#dfe8ef", 10, -0.66) -- lamp
	for s = -1, 1, 2 do side(s, 0, -0.72, 0.36, 0.34, 1.08, 0.1, DARK, 0.05) end
end }
D.vest2 = { torso = function()
	paint()
	local c, d = "#3b3e44", "#54585f"
	panels(c, 0.22, 1.9, -0.86, 1.08, 0.34)
	RB(0, 0.1, -0.78, 1.56, 1.3, 0.14, d, 0.16, 0.06) RB(0, 0.05, 0.78, 1.56, 1.4, 0.14, d, 0.16, 0.06)
	shoulders(c, 0.46, 1.04, 0.22)
	shell({ { 0.92, 0.6, 0.6 }, { 1.2, 0.68, 0.7 } }, c, 60, 300) shell({ { 1.2, 0.68, 0.7 }, { 0.92, 0.56, 0.56 } }, DARK, 60, 300)
	belt(DARK, -0.5, 0.4, 0.18)
	for i = -1, 1 do pouch(i * 0.54, -0.42, -0.84, 0.46, 0.5, 0.16, c, DARK) end
	F({ { -0.42, -0.86 }, { 0.42, -0.86 }, { 0.3, -1.34 }, { -0.3, -1.34 } }, -0.66, 0.16, c, 0.05)
	RB(0, 0.46, -0.86, 0.9, 0.22, 0.03, "#d8b23a", 0.03, 0.01) RB(0, 0.46, 0.86, 1.1, 0.26, 0.03, "#d8b23a", 0.03, 0.01)
end }
D.vest6 = { torso = function()
	local c, d = "#232a37", "#161a22"
	paint() panels(d, 0.12, 1.86, -0.86, 1.08, 0.34) shoulders(d, 0.44, 1.03, 0.12) belt(d, -0.7, 0.3, 0.12)
	hard()
	for s = -1, 1, 2 do
		F({ { s * 0.03, 0.18 }, { s * 0.88, 0.24 }, { s * 0.84, 0.78 }, { s * 0.4, 0.9 }, { s * 0.03, 0.84 } }, -0.7, 0.2, c, 0.07)
		RB(s * 0.5, 0.36, 0.7, 0.86, 0.94, 0.18, c, 0.14, 0.06)
	end
	for i = 0, 2 do
		for s = -1, 1, 2 do RB(s * 0.4, 0.02 - i * 0.29, -0.7, 0.72 - i * 0.05, 0.26, 0.16, c, 0.07, 0.05) end
		RB(0, -0.26 - i * 0.24, 0.7, 1.5 - i * 0.12, 0.22, 0.14, c, 0.07, 0.05)
	end
	paint() RB(0, 0.5, 0.8, 1.0, 0.22, 0.03, WHITE, 0.03, 0.01)
end, arms = function()
	hard() local c = "#232a37"
	for s = -1, 1, 2 do side(s, 0, 0.62, 0.9, 0.62, 0.55, 0.14, c, 0.18, 0.06) end
	RB(0, 0.98, 0, 1.12, 0.14, 0.96, c, 0.05, 0.05)
	RB(0, 0.62, -0.55, 0.8, 0.56, 0.1, c, 0.14, 0.05) RB(0, 0.62, 0.55, 0.8, 0.56, 0.1, c, 0.14, 0.05)
end }
D.vest7 = { torso = function()
	paint()
	local c, d = "#4e5438", "#3c4129"
	panels(c, 0.3, 1.98, -1.0, 1.1, 0.34)
	RB(0, 0.08, -0.92, 1.5, 1.5, 0.22, d, 0.2, 0.09) RB(0, 0.08, 0.9, 1.6, 1.6, 0.2, d, 0.2, 0.09)
	shoulders(c, 0.6, 1.06, 0.3)
	shell({ { 0.9, 0.74, 0.74 }, { 1.2, 0.94, 0.98 }, { 1.62, 0.98, 1.02 } }, c, 48, 312)
	shell({ { 1.62, 0.98, 1.02 }, { 1.62, 0.84, 0.88 }, { 0.98, 0.7, 0.7 } }, d, 48, 312)
	belt(d, -0.74, 0.3, 0.32)
	for i = -1, 1, 2 do RB(i * 0.5, 0.86, -0.86, 0.2, 0.4, 0.1, BLK, 0.04) end
	F({ { -0.6, -0.92 }, { 0.6, -0.92 }, { 0.44, -1.56 }, { -0.44, -1.56 } }, -0.74, 0.2, c, 0.07)
	RB(0, 0.4, 1.02, 1.0, 0.24, 0.03, "#d8c26a", 0.03, 0.01)
end, arms = function()
	paint() local c, d = "#4e5438", "#3c4129"
	RB(0, 0.52, 0, 1.3, 1.0, 1.3, c, 0.24, 0.12) RB(0, 0.98, 0, 1.1, 0.24, 1.1, c, 0.1, 0.08)
	RB(0, -0.26, 0, 1.2, 0.56, 1.2, c, 0.2, 0.1) RB(0, 0.04, 0, 1.24, 0.08, 1.24, d, 0.03)
end }

-- Arms and legs ----------------------------------------------------------------------------------------------------

local function cuff(y, h, col, d)
	RB(0, y, 0, 1 + d * 2, h, 1 + d * 2, col, 0.03, 0.03)
end
local function cap(y, w, h, d, col, inner) -- a knee or elbow cup on the front
	RB(0, y, -0.5 - d / 2, w, h, d, col, 0.18, 0.08)
	RB(0, y, -0.5 - d, w * 0.6, h * 0.5, 0.06, inner, 0.1, 0.03)
end
D.arms1 = { arms = function()
	paint() cuff(-0.05, 0.34, BLK, 0.03)
	hard() K:at(CFrame.Angles(0, math.pi, 0), function() cap(-0.05, 0.72, 0.6, 0.16, DARK, GREY) end)
end }
D.arms2 = { arms = function()
	paint() cuff(-0.62, 0.12, BLK, 0.035) cuff(-0.12, 0.12, BLK, 0.035)
	hard()
	for s = -1, 1, 2 do side(s, 0, -0.37, 0.74, 0.62, 0.54, 0.1, OD, 0.12, 0.05) end
	RB(0, -0.37, 0.55, 0.7, 0.64, 0.1, OD, 0.12, 0.05) RB(0, -0.37, 0.61, 0.3, 0.44, 0.04, OD2, 0.06)
	RB(0, 0.18, 0.54, 0.66, 0.34, 0.12, DARK, 0.12, 0.05)
end }
D.arms3 = { arms = function()
	paint() cuff(-0.66, 0.12, BLK, 0.04) cuff(0.12, 0.14, BLK, 0.04)
	hard() local c, d = "#5b5f66", "#43464c"
	for s = -1, 1, 2 do
		side(s, 0, -0.32, 0.84, 0.74, 0.55, 0.12, c, 0.12, 0.05) side(s, 0, 0.62, 0.92, 0.66, 0.56, 0.14, c, 0.2, 0.06)
		side(s, 0, 0.36, 0.8, 0.3, 0.62, 0.08, d, 0.1, 0.04)
	end
	RB(0, 0.98, 0, 1.12, 0.14, 1.0, c, 0.05, 0.05)
	RB(0, -0.32, 0.56, 0.8, 0.76, 0.12, c, 0.12, 0.05) RB(0, -0.32, -0.55, 0.7, 0.66, 0.08, d, 0.12, 0.04)
	RB(0, 0.16, 0.58, 0.7, 0.4, 0.16, d, 0.14, 0.06)
end }
D.legs1 = { legs = function()
	paint() cuff(0.2, 0.08, BLK, 0.03) cuff(-0.12, 0.08, BLK, 0.03)
	hard() cap(0.04, 0.8, 0.62, 0.16, DARK, GREY)
end }
D.legs2 = { legs = function()
	paint() cuff(0.16, 0.08, BLK, 0.03) cuff(-0.44, 0.1, BLK, 0.03)
	hard() cap(0.14, 0.82, 0.56, 0.18, OD, OD2)
	RB(0, -0.4, -0.55, 0.78, 0.6, 0.12, OD, 0.12, 0.05) RB(0, -0.4, -0.62, 0.28, 0.42, 0.04, OD2, 0.06)
	for s = -1, 1, 2 do side(s, -0.12, -0.4, 0.5, 0.5, 0.53, 0.07, OD, 0.1, 0.04) end
end }
D.legs3 = { legs = function()
	paint() cuff(0.5, 0.1, BLK, 0.035) cuff(-0.5, 0.1, BLK, 0.035)
	hard() local c, d = "#5b5f66", "#43464c"
	RB(0, 0.62, -0.56, 0.86, 0.62, 0.14, c, 0.14, 0.06) cap(0.12, 0.84, 0.5, 0.22, d, c)
	RB(0, -0.38, -0.57, 0.84, 0.62, 0.15, c, 0.12, 0.06)
	for s = -1, 1, 2 do side(s, 0, 0.6, 0.8, 0.6, 0.55, 0.1, c, 0.14, 0.05) side(s, 0, -0.38, 0.8, 0.6, 0.55, 0.1, c, 0.14, 0.05) end
	RB(0, -0.38, 0.55, 0.7, 0.6, 0.1, d, 0.12, 0.05)
end }

local function glove(col, col2, plate)
	return { arms = function()
		paint() RB(0, -0.79, 0, 1.08, 0.5, 1.08, col, 0.08, 0.05) RB(0, -0.5, 0, 1.13, 0.14, 1.13, col2, 0.03, 0.03)
		for s = -1, 1, 2 do side(s, 0, -0.76, 0.7, 0.22, 0.56, 0.06, col2, 0.06) end
		if plate then hard() for i = -1.5, 1.5 do RB(i * 0.23, -0.72, -0.56, 0.19, 0.2, 0.1, plate, 0.05, 0.03) end end
	end }
end
D.gloves1 = glove("#6b4426", "#47290f")
D.gloves2 = glove(BLK, "#1d6f6a", "#2b8f88")
D.gloves3 = glove("#2b2c2f", BLK, "#7d8188")

D.shoes1 = { legs = function()
	paint() RB(0, -0.72, -0.08, 1.06, 0.4, 1.24, "#c23b34", 0.08, 0.08) RB(0, -0.93, -0.08, 1.12, 0.14, 1.34, WHITE, 0.04, 0.04)
	RB(0, -0.52, 0.2, 1.08, 0.14, 0.8, "#8f2620", 0.03)
	for i = 0, 2 do RB(0, -0.56 - i * 0.05, -0.4 - i * 0.1, 0.46, 0.035, 0.14, WHITE, 0.01, 0.01) end
	for s = -1, 1, 2 do side(s, -0.1, -0.74, 0.5, 0.1, 0.545, 0.03, WHITE, 0.03) end
end }
local function boot(col, col2, sole)
	return { legs = function()
		paint() RB(0, -0.4, 0.02, 1.08, 0.9, 1.08, col, 0.06, 0.06) RB(0, -0.76, -0.1, 1.1, 0.32, 1.3, col, 0.08, 0.1)
		RB(0, -0.94, -0.1, 1.16, 0.14, 1.42, sole, 0.03, 0.03) RB(0, 0.04, 0.02, 1.13, 0.12, 1.13, col2, 0.03)
		for i = 0, 4 do RB(0, -0.06 - i * 0.12, -0.555 - i * 0.004, 0.42, 0.035, 0.04, col2, 0.01, 0.01) end
		RB(0, -0.72, -0.72, 0.8, 0.2, 0.08, col2, 0.06)
	end }
end
D.shoes2 = boot("#4f3520", "#2f1e10", "#191512")
D.shoes3 = boot("#1c1c1e", "#38393c", "#0f0f10")

-- Masks ------------------------------------------------------------------------------------------------------------

local function sock(col, a) -- a knitted hood; a = half the width of the eye slot, degrees
	shell({ { -0.62, 0.52, 0.52 }, { -0.5, 0.62, 0.64 }, { 0.02, 0.645, 0.655 } }, col)
	shell({ { 0.02, 0.645, 0.655 }, { 0.3, 0.645, 0.655 } }, col, a, 360 - a)
	shell({ { 0.3, 0.645, 0.655 }, { 0.48, 0.63, 0.64 }, { 0.6, 0.54, 0.55 }, { 0.66, 0.3, 0.3 }, { 0.67, 0.001, 0.001 } }, col)
end
D.mask1 = { head = function()
	paint() sock("#1d1d20", 44)
	shell({ { -0.0, 0.655, 0.67 }, { 0.05, 0.655, 0.67 } }, DARK, -48, 48) shell({ { 0.27, 0.655, 0.67 }, { 0.32, 0.655, 0.67 } }, DARK, -48, 48)
end }
local function plateMask(col, rx) -- a hard mask over the face
	shell({ { -0.66, 0.3, 0.6, -0.06 }, { -0.5, 0.5, 0.7, -0.03 }, { -0.1, 0.66, 0.74, -0.02 }, { 0.3, 0.67, 0.74, -0.02 }, { 0.55, 0.6, 0.66, 0 }, { 0.66, 0.4, 0.46, 0 } }, col, -80, 80, rx or 24)
end
local function holes(z, y, w, h, x)
	for s = -1, 1, 2 do RB(s * (x or 0.27), y or 0.14, z or -0.77, w or 0.26, h or 0.18, 0.05, "#070708", 0.07, 0.015) end
end
D.mask2 = { head = function()
	hard() plateMask("#c8641b")
	for s = -1, 1, 2 do
		F({ { s * 0.1, -0.02 }, { s * 0.6, 0.06 }, { s * 0.56, -0.3 }, { s * 0.24, -0.56 }, { s * 0.08, -0.4 } }, -0.76, 0.08, WHITE, 0.03)
		F({ { s * 0.18, 0.55 }, { s * 0.66, 0.5 }, { s * 0.56, 1.16 } }, -0.5, 0.14, "#c8641b", 0.03) F({ { s * 0.32, 0.6 }, { s * 0.56, 0.57 }, { s * 0.52, 0.94 } }, -0.585, 0.03, "#2b1a10", 0.01)
	end
	F({ { -0.17, -0.06 }, { 0.17, -0.06 }, { 0.12, -0.4 }, { -0.12, -0.4 } }, -0.86, 0.22, "#c8641b", 0.06) RB(0, -0.16, -1.0, 0.18, 0.12, 0.1, BLK, 0.05)
	paint() holes(-0.765, 0.17, 0.27, 0.13)
end }
D.mask3 = { head = function()
	hard() plateMask("#d9d3c0")
	paint() holes(-0.765, 0.12, 0.32, 0.3, 0.25)
	F({ { 0, 0.02 }, { 0.09, -0.16 }, { -0.09, -0.16 } }, -0.775, 0.04, "#070708", 0.01)
	RB(0, -0.38, -0.72, 0.62, 0.2, 0.05, "#070708", 0.04)
	hard() for i = -3, 3 do RB(i * 0.088, -0.33, -0.745, 0.07, 0.1, 0.05, "#efe9d8", 0.02, 0.01) RB(i * 0.084, -0.44, -0.74, 0.066, 0.09, 0.05, "#efe9d8", 0.02, 0.01) end
	for s = -1, 1, 2 do RB(s * 0.44, -0.12, -0.72, 0.26, 0.12, 0.06, "#c3bca6", 0.05) end
end }
D.mask4 = { head = function()
	hard() plateMask("#e4e1d6")
	paint() holes(-0.765, 0.14, 0.26, 0.17)
	for r = 0, 2 do for i = -2, 2 do if (r + i) % 2 == 0 then RB(i * 0.14, -0.14 - r * 0.13, -0.745 + r * 0.02, 0.055, 0.055, 0.05, "#15130f", 0.02, 0.01) end end end
	for i = -1, 1 do RB(i * 0.2, 0.42 - math.abs(i) * 0.03, -0.735, 0.055, 0.055, 0.05, "#15130f", 0.02, 0.01) end
	F({ { -0.07, 0.62 }, { 0.07, 0.62 }, { 0, 0.3 } }, -0.74, 0.03, RED, 0.008)
	for s = -1, 1, 2 do F({ { s * 0.36, -0.14 }, { s * 0.6, -0.08 }, { s * 0.56, -0.2 } }, -0.745, 0.05, RED, 0.008) end
	shell({ { 0.02, 0.66, 0.67 }, { 0.12, 0.66, 0.67 } }, BLK, 78, 282)
end }
D.mask5 = { head = function()
	paint()
	shell({ { -0.64, 0.4, 0.62 }, { -0.5, 0.58, 0.72, -0.02 }, { 0.3, 0.67, 0.72, -0.02 }, { 0.52, 0.6, 0.64 } }, "#2c302a", -86, 86, 24)
	shell({ { 0.1, 0.665, 0.67 }, { 0.2, 0.665, 0.67 } }, BLK, 84, 276) shell({ { -0.34, 0.65, 0.66 }, { -0.25, 0.65, 0.66 } }, BLK, 84, 276)
	hard()
	for s = -1, 1, 2 do
		R(-0.86, -0.68, 0.14, 0.2, "#17181a", 16, s * 0.27, 0.22)
		K:at(CFrame.new(s * 0.34, -0.42, -0.74) * CFrame.Angles(0, -s * 0.7, 0), function() R(-0.24, 0.05, 0, 0.17, "#4a4f42", 14) R(-0.27, -0.24, 0, 0.13, "#17181a", 14) end)
	end
	R(-0.94, -0.68, -0.32, 0.12, "#17181a", 12)
	glass() for s = -1, 1, 2 do R(-0.875, -0.85, 0.14, 0.165, "#8a6a2c", 16, s * 0.27) end
end }
local function bandana(col, dot)
	return { head = function()
		paint()
		shell({ { -0.74, 0.34, 0.6, -0.02 }, { -0.5, 0.64, 0.74, -0.01 }, { -0.06, 0.655, 0.72, -0.01 }, { 0.0, 0.64, 0.68 } }, col, -100, 100, 26)
		shell({ { -0.2, 0.64, 0.65 }, { 0.0, 0.64, 0.65 } }, col, 98, 262)
		RB(0, -0.14, 0.7, 0.24, 0.2, 0.12, col, 0.06) F({ { -0.05, -0.2 }, { -0.3, -0.6 }, { -0.1, -0.62 } }, 0.7, 0.05, col, 0.01) F({ { 0.05, -0.2 }, { 0.28, -0.56 }, { 0.1, -0.62 } }, 0.7, 0.05, col, 0.01)
		for r = 0, 2 do for i = -3, 3 do if (r + i) % 2 == 0 then RB(i * 0.15, -0.14 - r * 0.15, -0.74 + math.abs(i) * 0.012, 0.05, 0.05, 0.03, dot, 0.02, 0.008) end end end
	end }
end
D.mask6 = bandana("#8c1f1c", WHITE)
D.mask7 = bandana("#1d1d20", "#8d9096")
D.mask8 = { head = function() -- pig
	hard() plateMask("#d58a8c")
	R(-1.0, -0.7, -0.12, 0.2, "#c27577", 16, 0, 0.23) for s = -1, 1, 2 do R(-1.01, -0.98, -0.12, 0.05, "#4a2022", 8, s * 0.08) F({ { s * 0.2, 0.56 }, { s * 0.66, 0.5 }, { s * 0.68, 0.92 }, { s * 0.44, 0.86 } }, -0.56, 0.1, "#c27577", 0.03) end
	paint() holes(-0.765, 0.2, 0.2, 0.15, 0.29) RB(0, -0.46, -0.72, 0.4, 0.06, 0.04, "#4a2022", 0.02)
end }
D.mask9 = { head = function() -- robot
	hard()
	shell({ { -0.7, 0.62, 0.72, -0.02 }, { -0.4, 0.68, 0.78, -0.02 }, { 0.56, 0.7, 0.78, -0.02 }, { 0.7, 0.6, 0.66 } }, "#8f949b", 0, 360, 20, 5)
	RB(0, -0.4, -0.81, 0.7, 0.26, 0.05, "#2a2c30", 0.03) for i = -2, 2 do RB(i * 0.13, -0.4, -0.84, 0.06, 0.2, 0.03, "#a9afb7", 0.01) end
	for s = -1, 1, 2 do side(s, 0, 0.06, 0.34, 0.34, 0.74, 0.12, "#5c6067", 0.1) end
	K:color("#5c6067") K:cyl(0.4, 0.68, 0.1, 0.03, 0.4, 6)
	K:layer("neon") RB(0, 0.14, -0.81, 0.9, 0.16, 0.05, "#ff5a3c", 0.05)
end }
D.mask10 = { head = function() -- ski goggles and a neck warmer
	paint() shell({ { -0.68, 0.5, 0.52 }, { -0.5, 0.66, 0.7, -0.01 }, { -0.08, 0.665, 0.7, -0.01 } }, "#30343c") shell({ { 0.12, 0.665, 0.67 }, { 0.3, 0.665, 0.67 } }, BLK)
	RB(0, 0.18, -0.72, 1.12, 0.46, 0.16, WHITE, 0.16, 0.06)
	glass() RB(0, 0.18, -0.81, 0.98, 0.33, 0.05, "#d2622a", 0.13)
end }
Gear.DRAW = D

local LOOKS = {
	trim = { Enum.Material.SmoothPlastic, 0, 0 },
	metal = { Enum.Material.SmoothPlastic, 0.05, 0 },
	visor = { Enum.Material.SmoothPlastic, 0.18, 0.12 },
	neon = { Enum.Material.Neon, 0, 0 },
}

local function build(id, how, cf)
	local model = Instance.new("Model")
	model.Name = id
	model.WorldPivot = CFrame.new()
	local tris = 0
	for part, fn in D[id] do
		K = MK.new(`Gear_{id}_{part}`)
		K.smooth = 38
		S, R, B = Guns.helpers(K)
		K.collide = { trim = "none", metal = "none", visor = "none", neon = "none" }
		fn()
		local made = if how == "publish" then K:finish() else K:preview(CFrame.new())
		tris += made:GetAttribute("Tris") or 0
		made.Name = part
		for _, p in made:GetChildren() do
			if p:IsA("BasePart") then
				local look = LOOKS[p.Name]
				p.Material, p.Reflectance = look[1], look[2]
				p.Transparency = if id == "helmet5" and p.Name == "visor" then 0.62 else look[3]
				p.CastShadow, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
			end
		end
		made.Parent = model
	end
	model:SetAttribute("Tris", tris)
	return model
end

function Gear.preview(id, cf)
	local model = build(id, "preview")
	model.Parent = workspace:FindFirstChild("__Preview")
	return model
end

function Gear.publish(id)
	local model = build(id, "publish")
	local assets = game.ReplicatedStorage.Assets
	local folder = assets:FindFirstChild("Gear") or Instance.new("Folder")
	folder.Name = "Gear"
	folder.Parent = assets
	local old = folder:FindFirstChild(id)
	if old then old:Destroy() end
	model.Parent = folder
	return model
end

-- A stand-in body at cf wearing `ids`, to look at.
function Gear.dummy(cf, ids, preview)
	local body = Instance.new("Model")
	local at = { head = CFrame.new(0, 1.5, 0), torso = CFrame.new(), arms = CFrame.new(1.5, 0, 0), legs = CFrame.new(0.5, -2, 0) }
	local function p(size, c, col)
		local b = Instance.new("Part") b.Size = size b.Anchored = true b.CFrame = cf * c b.Color = col b.Material = Enum.Material.SmoothPlastic b.TopSurface = 0 b.BottomSurface = 0 b.Parent = body
		return b
	end
	local head = p(Vector3.new(2, 1, 1), at.head, Color3.fromRGB(214, 170, 130))
	local mesh = Instance.new("SpecialMesh") mesh.MeshType = Enum.MeshType.Head mesh.Scale = Vector3.one * 1.25 mesh.Parent = head
	p(Vector3.new(2, 2, 1), at.torso, Color3.fromRGB(120, 130, 150))
	for _, x in { -1.5, 1.5 } do p(Vector3.new(1, 2, 1), CFrame.new(x, 0, 0), Color3.fromRGB(214, 170, 130)) end
	for _, x in { -0.5, 0.5 } do p(Vector3.new(1, 2, 1), CFrame.new(x, -2, 0), Color3.fromRGB(60, 66, 84)) end
	for _, id in ids do
		local g = if preview then Gear.preview(id) else game.ReplicatedStorage.Assets.Gear[id]:Clone()
		for _, part in g:GetChildren() do
			for _, s in if part.Name == "arms" or part.Name == "legs" then { -1, 1 } else { 1 } do
				local c = part:Clone()
				local o = at[part.Name]
				c:PivotTo(cf * CFrame.new(o.X * s, o.Y, o.Z))
				c.Parent = body
			end
		end
		g:Destroy()
	end
	body.Parent = workspace:FindFirstChild("__Preview")
	return body
end

return Gear
