-- Studio tool: shop decorations for the city kit, built with Tools.MeshKit.
--   MS_* mascots: a sculpture over a shop's sign, about 5 studs tall, back at z = 0, reaching towards -Z.
--   PR_* props: a cluster that stands against the wall beside the door, about 5 wide and 4 deep, same space.
--   AW_* awnings: 12 wide (stretched to the shop), top at y = 0 on the wall z = 0.
-- Tools.DressShops puts them on the buildings. Shops.build(name, MK):preview(cf) or :finish()

local V = Vector3.new
local pi, sin, cos, rad = math.pi, math.sin, math.cos, math.rad
local M = {}

local function at(K, x, y, z, rx, ry, rz, fn)
	K:at(CFrame.new(x, y, z) * CFrame.fromEulerAnglesYXZ(rad(rx), rad(ry), rad(rz)), fn)
end
local function bx(K, c, x, y, z, w, h, d, o)
	K:color(c)
	o = o or {}
	if o.bottom == nil then
		o.bottom = true
	end
	K:box(x, y, z, w, h, d, o)
end
local function cyl(K, c, x, y, z, r, h, n, o)
	K:color(c)
	o = o or {}
	if o.bottom == nil then
		o.bottom = true
	end
	K:cyl(x, y, z, r, h, n or 8, o)
end
-- a round plate facing -Z, centred
local function disc(K, c, x, y, z, r, t, n, o)
	at(K, x, y, z, -90, 0, 0, function()
		cyl(K, c, 0, 0, 0, r, t, n or 12, o)
	end)
end
local function ball(K, c, x, y, z, r, ry, rz, n)
	n = n or 8
	ry, rz = ry or r, rz or r
	K:color(c)
	local rings = {}
	-- Small balls are two cones on a five-sided waist.
	local steps = if math.max(r, ry, rz) < 0.62 then 2 else 4
	if steps == 2 then
		n = math.min(n, 6)
	end
	for i = 0, steps do
		local a = -pi / 2 + pi * i / steps
		local k, h = if i == 0 or i == steps then (if steps == 2 then 0.45 else 0.04) else cos(a), sin(a)
		local ring = {}
		for j = 1, n do
			local b = -(j - 0.5) / n * pi * 2
			ring[j] = V(x + cos(b) * r * k, y + h * ry, z + sin(b) * rz * k)
		end
		rings[i + 1] = ring
	end
	K:loft(rings, { c }, { caps = true })
end
-- a ring facing -Z
local function torus(K, c, x, y, z, R, r, n, front)
	n = n or 12
	local sect = 6
	for i = 1, n do
		local a, b = (i - 1) / n * pi * 2, i / n * pi * 2
		for j = 1, sect do
			local p, q = (j - 1) / sect * pi * 2, j / sect * pi * 2
			local function pt(u, v)
				local k = R + r * cos(v)
				return V(x + cos(u) * k, y + sin(u) * k, z - r * sin(v))
			end
			local col = if front and sin((p + q) / 2) > 0.3 then front else c
			K:quad(pt(a, p), pt(a, q), pt(b, q), pt(b, p), col)
		end
	end
end
-- a flat outline (counter-clockwise seen from -Z, i.e. x runs right to left) pushed back by t
local function plate(K, c, pts, z, t, edge)
	local front, back = {}, {}
	for i, p in pts do
		front[i] = V(p[1], p[2], z - t)
		back[#pts + 1 - i] = V(p[1], p[2], z)
	end
	K:poly(front, c)
	K:poly(back, c)
	for i, p in pts do
		local q = pts[i % #pts + 1]
		K:quad(V(q[1], q[2], z - t), V(p[1], p[2], z - t), V(p[1], p[2], z), V(q[1], q[2], z), edge or c)
	end
end

local WHITE, CREAM, DARK, WOOD, STEEL, RED, GOLD = "#f6f3ea", "#f3e3bd", "#23262e", "#9a6338", "#a9b2bd", "#d8392f", "#f2b632"
local GREEN, LEAF, PINK, BLUE, TEAL, PURPLE, ORANGE, BROWN = "#3f9b4f", "#5cb85a", "#f0709c", "#3d7fe0", "#23b3a3", "#8a55d8", "#f28a2e", "#6b4226"
local FRUIT = { "#e2453a", "#f59a2e", "#ffd23e", "#7cc04b", "#8a4fbf", "#f0709c" }

-- Mascots ------------------------------------------------------------------------------------------------------------

function M.MS_coffee(K)
	cyl(K, WHITE, 0, 0, -2, 2.5, 0.35, 12)
	cyl(K, "#e9574a", 0, 0.35, -2, 1.35, 3, 12, { r2 = 1.95, top = "#5a3420" })
	cyl(K, WHITE, 0, 1.4, -2, 1.62, 0.9, 12, { r2 = 1.8 })
	at(K, 2, 1.95, -2, 0, 0, 0, function()
		torus(K, "#e9574a", 0, 0, 0, 0.8, 0.26, 10)
	end)
	for i, x in { -0.8, 0, 0.8 } do
		for k = 0, 2 do
			at(K, x + (if k % 2 == 0 then 0.18 else -0.18), 3.7 + k * 0.55 + i % 2 * 0.3, -2, 0, 0, if k % 2 == 0 then 24 else -24, function()
				bx(K, "#ffffff", 0, 0, 0, 0.28, 0.75, 0.28)
			end)
		end
	end
end
function M.MS_burger(K)
	cyl(K, "#d98f3e", 0, 0, -2.4, 2.1, 0.8, 12, { r2 = 2.35 })
	cyl(K, "#5a3420", 0, 0.8, -2.4, 2.4, 0.7, 12)
	at(K, 0, 1.5, -2.4, 0, 45, 0, function()
		bx(K, "#ffcf3f", 0, 0, 0, 3.6, 0.22, 3.6)
	end)
	cyl(K, RED, 0, 1.72, -2.4, 2.25, 0.35, 12)
	cyl(K, "#7cc04b", 0, 2.07, -2.4, 2.65, 0.3, 9)
	cyl(K, "#e8a04c", 0, 2.37, -2.4, 2.4, 0.9, 12, { r2 = 2.1 })
	cyl(K, "#e8a04c", 0, 3.27, -2.4, 2.1, 0.8, 12, { r2 = 1 })
	for i = 1, 9 do
		local a = i * 2.4
		bx(K, WHITE, cos(a) * 1.5, 3.55, -2.4 + sin(a) * 1.5, 0.3, 0.22, 0.2)
	end
	cyl(K, STEEL, 0, 4, -2.4, 0.08, 1.4, 5)
	plate(K, RED, { { 0, 5.4 }, { -1.3, 5 }, { 0, 4.6 } }, -2.35, 0.1)
end
function M.MS_donut(K)
	torus(K, "#d99a55", 0, 2.6, -1.3, 1.6, 0.95, 14, "#ff7fb0")
	for i = 1, 16 do
		local a, k = i * 2.4, 1.3 + i % 3 * 0.35
		at(K, cos(a) * k, 2.6 + sin(a) * k, -2.2, 0, 0, i * 50, function()
			bx(K, FRUIT[i % 6 + 1], 0, 0, 0, 0.5, 0.16, 0.16)
		end)
	end
end
function M.MS_pizza(K)
	plate(K, "#ffc83d", { { 2.4, 4.2 }, { -2.4, 4.2 }, { 0, -0.2 } }, -0.7, 0.8, "#e3a53a")
	at(K, 0, 4.3, -1.1, 0, 0, 0, function()
		K:color("#c97f35")
		K:wheel(0, 0, 0, 0.75, 5.4, 8)
	end)
	for _, p in { { -1, 3.1, 0.62 }, { 0.9, 3.3, 0.55 }, { 0.1, 1.9, 0.6 }, { 0.05, 0.9, 0.32 } } do
		disc(K, "#c8382c", p[1], p[2], -1.5, p[3], 0.18, 8)
	end
	for i, p in { { -0.3, 2.7 }, { 0.6, 2.4 }, { -1.5, 3.6 }, { 0.2, 3.6 } } do
		bx(K, if i % 2 == 0 then GREEN else DARK, p[1], p[2], -1.6, 0.4, 0.2, 0.15)
	end
	for _, p in { { -1.2, 1.6, 1.2 }, { 1, 0.9, 1.4 } } do
		bx(K, "#ffc83d", p[1], p[2] - 0.3, -1.1, 0.3, p[3], 0.3, { taper = 1 })
	end
end
function M.MS_noodles(K)
	cyl(K, "#c8372b", 0, 0, -2.6, 1.2, 0.5, 12)
	cyl(K, "#e24a3a", 0, 0.5, -2.6, 1.3, 2, 12, { r2 = 2.6, top = "#f2c25a" })
	cyl(K, WHITE, 0, 1.7, -2.6, 2.12, 0.35, 12, { r2 = 2.3 })
	for i = 0, 6 do
		at(K, -1.5 + i * 0.5, 2.5, -2.9 + i % 2 * 0.6, 0, 0, 0, function()
			torus(K, "#ffd873", 0, 0, 0, 0.55, 0.16, 8)
		end)
	end
	ball(K, WHITE, 1.1, 2.7, -3.5, 0.6, 0.35, 0.6)
	ball(K, ORANGE, 1.1, 2.95, -3.5, 0.3, 0.2, 0.3)
	bx(K, GREEN, -1, 2.6, -3.6, 0.9, 0.2, 0.3, { yaw = 30 })
	for _, x in { 0.2, 0.75 } do
		at(K, x, 2.4, -2.3, 0, 0, -28, function()
			bx(K, "#7a2f1c", 0, 0, 0, 0.2, 4.2, 0.2)
		end)
	end
end
function M.MS_sushi(K)
	bx(K, "#7a4a2a", 0, 0, -2, 5.6, 0.3, 3.6)
	for _, x in { -1.9, 1.9 } do
		bx(K, "#5f381f", x, -0.4, -2, 0.4, 0.4, 3.2)
	end
	bx(K, WHITE, -1.1, 0.3, -2, 2.8, 1.1, 1.9, { taper = 0.88 })
	bx(K, "#ff8748", -1.1, 1.4, -2, 3.1, 0.6, 2, { taper = 0.86 })
	for i = -1, 1 do
		bx(K, "#ffc2a0", -1.1 + i * 0.8, 1.62, -2, 0.18, 0.42, 1.9, { taper = 0.95 })
	end
	bx(K, "#1f3a2c", -1.1, 0.28, -2, 0.7, 1.78, 2.1)
	disc(K, "#1f3a2c", 1.6, 1.65, -1.3, 1.3, 1.4, 12)
	disc(K, WHITE, 1.6, 1.65, -2.62, 1.12, 0.14, 12)
	disc(K, "#ff8748", 1.4, 1.75, -2.7, 0.5, 0.14, 8)
	disc(K, "#7cc04b", 1.95, 1.4, -2.7, 0.32, 0.14, 8)
end
function M.MS_boba(K)
	cyl(K, "#d9a06b", 0, 0, -2, 1.25, 3.8, 12, { r2 = 1.75 })
	cyl(K, "#f6d9b8", 0, 2.6, -2, 1.62, 1.25, 12, { r2 = 1.79 })
	cyl(K, "#ff8fb8", 0, 3.85, -2, 1.95, 0.35, 12)
	cyl(K, "#ffd0e0", 0, 4.2, -2, 1.7, 0.6, 12, { r2 = 0.9 })
	for i = 0, 10 do
		local a = i / 11 * pi * 2
		ball(K, "#2a1712", cos(a) * 1.22, 0.45 + i % 3 * 0.55, -2 + sin(a) * 1.22, 0.33, nil, nil, 6)
	end
	at(K, 0.3, 3.2, -2, 0, 0, -12, function()
		cyl(K, "#7b52e0", 0, 0, 0, 0.26, 3.4, 8)
	end)
	for _, x in { -0.55, 0.55 } do
		bx(K, DARK, x, 2.95, -3.72, 0.24, 0.42, 0.14)
	end
	bx(K, "#c8382c", 0, 2.65, -3.72, 0.5, 0.16, 0.14)
end
function M.MS_icecream(K)
	cyl(K, "#d99a55", 0, 0, -1.8, 0.2, 2.7, 9, { r2 = 1.25 })
	for i = 0, 2 do
		cyl(K, "#b97a3a", 0, 0.7 + i * 0.7, -1.8, 0.48 + i * 0.27, 0.12, 9)
	end
	ball(K, "#ff9ec2", 0, 3.1, -1.8, 1.45, 1.2, 1.45, 10)
	ball(K, "#8fe0c4", 0, 4.5, -1.8, 1.15, 1.05, 1.15, 10)
	ball(K, RED, 0.1, 5.6, -1.8, 0.35, nil, nil, 6)
	for i = 1, 8 do
		local a = i * 0.8
		at(K, cos(a) * 1.15, 3.5 + i % 2 * 0.3, -1.8 + sin(a) * 1.15, 0, 0, i * 40, function()
			bx(K, FRUIT[i % 6 + 1], 0, 0, 0, 0.34, 0.14, 0.14)
		end)
	end
end
function M.MS_bread(K)
	for i = -3, 3 do
		local a = i / 3 * 1.15
		local r = 1.05 - math.abs(i) * 0.2
		at(K, sin(a) * 2.2, 0.9 + (1 - cos(a)) * -1.6 + 1.6, -1.7, 0, 0, -math.deg(a), function()
			K:color(if i % 2 == 0 then "#d98f3e" else "#e8a850")
			K:wheel(0, 0, 0, r, 0.95, 9)
		end)
	end
	bx(K, "#b8783a", 0, 0, -1.7, 5.6, 0.3, 2.6)
end
function M.MS_fish(K)
	local rings = {}
	for i, s in { { -2.4, 0.15, 0.1 }, { -1.6, 0.95, 0.5 }, { -0.3, 1.35, 0.75 }, { 1.2, 0.85, 0.5 }, { 2, 0.25, 0.15 } } do
		local ring = {}
		for j = 1, 8 do
			local a = (j - 0.5) / 8 * pi * 2
			ring[j] = V(s[1], 2 + sin(a) * s[2], -1.4 + cos(a) * s[3])
		end
		rings[i] = ring
	end
	K:loft(rings, { "#f4632f", "#f4632f", "#f4632f", "#f4632f", "#ffd9a8", "#ffd9a8", "#ffd9a8", "#ffd9a8" }, { caps = true })
	plate(K, "#ffb03b", { { 3.4, 3.4 }, { 1.8, 2 }, { 3.4, 0.6 }, { 2.9, 2 } }, -1.25, 0.3)
	plate(K, "#ffb03b", { { 0.9, 3 }, { 0.3, 4 }, { -1.2, 3.1 } }, -1.25, 0.3)
	disc(K, WHITE, -1.6, 2.3, -1.85, 0.34, 0.2, 8)
	disc(K, DARK, -1.6, 2.3, -2, 0.17, 0.12, 6)
	for i = 0, 2 do
		torus(K, "#ffb03b", 0.2 + i * 0.6, 2, -2.05 + i * 0.12, 0.4, 0.07, 8)
	end
end
function M.MS_cocktail(K)
	cyl(K, STEEL, 0, 0, -1.9, 1.3, 0.25, 12)
	cyl(K, WHITE, 0, 0.25, -1.9, 0.16, 1.8, 6)
	cyl(K, "#ff4f9d", 0, 2.05, -1.9, 0.2, 1.7, 12, { r2 = 1.75, top = "#ff8fc4" })
	cyl(K, WHITE, 0, 3.75, -1.9, 1.78, 0.35, 12, { r2 = 2.1, noTop = true })
	at(K, 0.7, 3.2, -1.9, 0, 0, -30, function()
		bx(K, GOLD, 0, 0, 0, 0.13, 2.9, 0.13)
		ball(K, "#7cc04b", 0, 1, 0, 0.4, nil, nil, 7)
	end)
	at(K, -1.7, 4, -1.9, 0, 0, 18, function()
		disc(K, "#ffd23e", 0, 0, 0.1, 0.85, 0.22, 10)
		disc(K, "#fff0a0", 0, 0, -0.15, 0.65, 0.08, 10)
	end)
end
function M.MS_apple(K)
	ball(K, RED, -0.8, 1.8, -1.9, 1.75, 1.65, 1.5, 10)
	bx(K, BROWN, -0.8, 3.2, -1.9, 0.22, 0.9, 0.22)
	at(K, -0.4, 3.7, -1.9, 0, 0, -30, function()
		ball(K, LEAF, 0.6, 0, 0, 0.75, 0.25, 0.4, 6)
	end)
	at(K, 1.9, 0.2, -1.8, 0, 0, -10, function()
		cyl(K, ORANGE, 0, 0, 0, 0.12, 3, 8, { r2 = 0.8 })
		for i = -1, 1 do
			at(K, i * 0.25, 3, 0, 0, 0, -i * 22, function()
				bx(K, LEAF, 0, 0, 0, 0.3, 1.5, 0.3, { taper = 0.3 })
			end)
		end
	end)
	ball(K, "#7cc04b", -2.2, 0.8, -2.6, 0.85, 0.8, 0.8, 8)
end
function M.MS_flower(K, a, b)
	bx(K, GREEN, 0, 0, -1.2, 0.4, 2.6, 0.4)
	for _, s in { -1, 1 } do
		at(K, 0, 1, -1.2, 0, 0, s * -55, function()
			ball(K, LEAF, 0, 1.1, 0, 0.42, 1.1, 0.2, 6)
		end)
	end
	for i = 0, 6 do
		local t = i / 7 * pi * 2
		at(K, cos(t) * 1.35, 3.6 + sin(t) * 1.35, -1.3, 0, 0, math.deg(t) - 90, function()
			ball(K, if i % 2 == 0 then (a or "#ff7fb0") else (b or "#ff9ec2"), 0, 0, 0, 0.68, 0.95, 0.3, 7)
		end)
	end
	disc(K, "#ffd23e", 0, 3.6, -1.3, 0.85, 0.5, 10)
end
function M.MS_lotus(K)
	for layer, d in { { 7, 1.9, 0.5, "#f58fb8", 52 }, { 6, 1.2, 0.8, "#ffb3cf", 30 }, { 4, 0.5, 1, "#ffd9e8", 10 } } do
		for i = 1, d[1] do
			local t = (i + layer * 0.5) / d[1] * pi * 2
			at(K, 0, d[3], -2.1, 0, -math.deg(t), 0, function()
				at(K, 0.5, 0, 0, 0, 0, -d[5], function()
					ball(K, d[4], 0, 1.3, 0, 0.32, 1.5, 0.62, 6)
				end)
			end)
		end
	end
	cyl(K, LEAF, 0, 0, -2.1, 2.5, 0.25, 9)
	ball(K, GOLD, 0, 1.7, -2.1, 0.45, nil, nil, 7)
end
function M.MS_book(K)
	for i, c in { "#3d7fe0", "#d8392f", "#2f9e6a" } do
		at(K, 0, (i - 1) * 0.8, -1.8, 0, (i - 2) * 9, 0, function()
			bx(K, c, 0, 0, 0, 4, 0.14, 2.8)
			bx(K, WHITE, 0.1, 0.14, 0, 3.7, 0.5, 2.55)
			bx(K, c, 0, 0.64, 0, 4, 0.14, 2.8)
			bx(K, c, -1.95, 0, 0, 0.16, 0.78, 2.8)
		end)
	end
	for _, s in { -1, 1 } do
		at(K, 0, 2.5, -1.8, 0, 0, s * 20, function()
			bx(K, "#7a2f1c", s * 1.25, 0, 0, 2.5, 0.16, 2.6)
			bx(K, "#fbf4df", s * 1.2, 0.16, 0, 2.3, 0.34, 2.3)
			for k = 0, 3 do
				bx(K, "#b6ab92", s * 1.2, 0.5, -0.8 + k * 0.5, 1.7, 0.05, 0.14)
			end
		end)
	end
end
function M.MS_record(K)
	disc(K, "#1b1c22", 0, 2.6, -0.8, 2.5, 0.3, 18)
	for _, r in { 2.1, 1.7, 1.3 } do
		torus(K, "#3a3c47", 0, 2.6, -1.08, r, 0.05, 18)
	end
	disc(K, "#ff5b45", 0, 2.6, -1.1, 0.95, 0.12, 12)
	disc(K, WHITE, 0, 2.6, -1.2, 0.2, 0.1, 6)
	at(K, 2.3, 4.6, -1.3, 0, 0, 30, function()
		bx(K, STEEL, 0, -2.4, 0, 0.18, 2.6, 0.18)
		bx(K, DARK, 0, -2.7, 0, 0.45, 0.6, 0.35)
		disc(K, STEEL, 0, 0.2, 0.2, 0.5, 0.4, 8)
	end)
end
function M.MS_note(K)
	for _, x in { -1.6, 1.2 } do
		at(K, x, 0.8, -1.3, 0, 0, 20, function()
			ball(K, "#9a5cff", 0, 0, 0, 0.95, 0.65, 0.5, 9)
		end)
		bx(K, "#9a5cff", x + 0.75, 0.9, -1.3, 0.32, 3.6, 0.4)
	end
	at(K, 0.55, 4.3, -1.3, 0, 0, 0, function()
		bx(K, "#c49bff", 0, 0, 0, 3.1, 0.75, 0.45)
		bx(K, "#c49bff", 0, -1, 0, 3.1, 0.4, 0.45)
	end)
end
function M.MS_shirt(K)
	plate(K, "#3d9be0", { { 1.3, 0 }, { 1.3, 3 }, { 2.4, 2.4 }, { 3, 3.4 }, { 1.4, 4.7 }, { 0.7, 4.7 }, { 0, 4.2 }, { -0.7, 4.7 }, { -1.4, 4.7 }, { -3, 3.4 }, { -2.4, 2.4 }, { -1.3, 3 }, { -1.3, 0 } }, -0.6, 0.6, "#2f7fbd")
	bx(K, WHITE, 0, 1.4, -1.25, 2.6, 0.5, 0.1)
	bx(K, GOLD, 0, 2, -1.25, 2.6, 0.3, 0.1)
	at(K, 0, 4.6, -0.9, 0, 0, 0, function()
		torus(K, STEEL, 0, 0.7, 0, 0.35, 0.09, 8)
		for _, s in { -1, 1 } do
			at(K, 0, 0.4, 0, 0, 0, s * 66, function()
				bx(K, WOOD, 0, 0, 0, 0.2, 1.6, 0.25)
			end)
		end
	end)
end
function M.MS_dress(K)
	cyl(K, DARK, 0, 0, -1.7, 1, 0.2, 10)
	cyl(K, STEEL, 0, 0.2, -1.7, 0.12, 1, 6)
	cyl(K, "#e5479a", 0, 0.8, -1.7, 1.9, 2.3, 10, { r2 = 0.62 })
	cyl(K, GOLD, 0, 3.05, -1.7, 0.68, 0.22, 10)
	cyl(K, "#e5479a", 0, 3.25, -1.7, 0.62, 1.2, 10, { r2 = 0.95 })
	cyl(K, "#e8c8a0", 0, 4.45, -1.7, 0.55, 0.25, 8, { r2 = 0.25 })
	cyl(K, "#e8c8a0", 0, 4.7, -1.7, 0.25, 0.5, 8)
	ball(K, "#b9824d", 0, 5.35, -1.7, 0.3, 0.2, 0.3, 6)
	for i = 1, 10 do
		local a = i / 10 * pi * 2
		bx(K, "#ff9ed0", cos(a) * 1.5, 1.2 + i % 2 * 0.5, -1.7 + sin(a) * (1.5 - i % 2 * 0.2), 0.3, 0.3, 0.3)
	end
end
function M.MS_scissors(K)
	for _, s in { -1, 1 } do
		at(K, 0, 2.4, -1.1 - (s + 1) * 0.12, 0, 0, s * 20, function()
			plate(K, "#d5dbe3", { { 0.3, -0.3 }, { 0.3, 1.8 }, { 0, 3 }, { -0.3, 1.8 }, { -0.3, -0.3 } }, 0, 0.2)
			torus(K, if s == 1 then "#ff5470" else "#e33c58", 0, -1.3, -0.1, 0.72, 0.22, 10)
			bx(K, "#ff5470", 0, -0.7, -0.1, 0.34, 0.5, 0.3)
		end)
	end
	disc(K, GOLD, 0, 2.4, -1.35, 0.24, 0.2, 8)
end
function M.MS_gem(K)
	cyl(K, "#38cfe8", 0, 0.2, -2.1, 0.1, 2.5, 8, { r2 = 2.3 })
	cyl(K, "#8cecf7", 0, 2.7, -2.1, 2.3, 1.1, 8, { r2 = 1.3, top = "#d9fbff" })
	for i = 1, 4 do
		local a = i / 4 * pi * 2 + 0.4
		at(K, cos(a) * 2.7, 3.7, -2.1 + sin(a) * 1.2, 0, 0, 45, function()
			bx(K, "#ffffff", 0, -0.2, 0, 0.4, 0.4, 0.12)
		end)
	end
end
function M.MS_hammer(K)
	for _, s in { -1, 1 } do
		at(K, s * -1.5, 0, -1.2 - (s + 1) * 0.25, 0, 0, s * -32, function()
			if s == 1 then
				bx(K, WOOD, 0, 0, 0, 0.5, 3.8, 0.45)
				bx(K, "#5b6470", 0.2, 3.6, 0, 2.3, 0.95, 0.9)
				bx(K, "#8d98a5", 1.45, 3.5, 0, 0.35, 1.15, 1.1)
				bx(K, RED, 0, 0, 0, 0.6, 1.4, 0.55)
			else
				bx(K, "#c3ccd6", 0, 0.8, 0, 0.6, 3, 0.35)
				torus(K, "#c3ccd6", 0, 0.5, -0.17, 0.55, 0.2, 8)
				plate(K, "#c3ccd6", { { 0.4, 3.6 }, { 0.95, 4.2 }, { 0.8, 5 }, { 0.35, 5 }, { 0.4, 4.4 }, { -0.4, 4.4 }, { -0.35, 5 }, { -0.8, 5 }, { -0.95, 4.2 }, { -0.4, 3.6 } }, 0.17, 0.35)
			end
		end)
	end
end
function M.MS_tire(K)
	torus(K, "#26272c", 0, 2.4, -1.1, 1.75, 0.65, 16)
	disc(K, "#b9c2cc", 0, 2.4, -0.7, 1.2, 0.6, 12)
	for i = 0, 4 do
		at(K, 0, 2.4, -1.35, 0, 0, i * 72, function()
			bx(K, "#e6ebf0", 0, 0, 0, 0.36, 1.2, 0.2)
		end)
	end
	disc(K, RED, 0, 2.4, -1.4, 0.35, 0.2, 8)
	for i = 0, 15 do
		at(K, 0, 2.4, -1.1, 0, 0, i * 22.5, function()
			bx(K, "#1a1b1f", 0, 2.3, 0, 0.35, 0.25, 1.1)
		end)
	end
end
function M.MS_game(K)
	bx(K, "#5b2fd0", 0, 0, -1.9, 5, 1.5, 3.2, { taper = { 0.94, 0.8 } })
	cyl(K, "#c7ccd6", -1.1, 1.5, -1.9, 0.2, 1.8, 6)
	ball(K, RED, -1.1, 3.7, -1.9, 0.85, nil, nil, 9)
	cyl(K, DARK, -1.1, 1.5, -1.9, 0.75, 0.2, 9)
	for i, p in { { 0.6, -2.4 }, { 1.5, -2.2 }, { 0.8, -1.5 }, { 1.7, -1.3 } } do
		cyl(K, FRUIT[i], p[1], 1.5, p[2], 0.36, 0.3, 8)
	end
	bx(K, "#ff4fd8", 0, 0.5, -3.45, 4.4, 0.24, 0.12)
	bx(K, "#3ce0ff", 0, 0.9, -3.4, 4.2, 0.16, 0.12)
end
function M.MS_dumbbell(K)
	at(K, 0, 2.3, -1.8, 0, 0, 18, function()
		K:color("#c3ccd6")
		K:wheel(0, 0, 0, 0.28, 4, 8)
		for _, s in { -1, 1 } do
			for i, d in { { 1.35, 1.75, "#e8362c" }, { 1.95, 1.4, DARK }, { 2.45, 1, "#ffc83d" } } do
				K:color(d[3])
				K:wheel(s * d[1], 0, 0, d[2], if i == 1 then 0.6 else 0.5, 12)
			end
		end
	end)
end
function M.MS_nails(K)
	cyl(K, "#ff5fa2", 0, 0, -1.7, 1.35, 2.3, 10, { r2 = 1.2 })
	cyl(K, "#ff5fa2", 0, 2.3, -1.7, 1.2, 0.4, 10, { r2 = 0.6 })
	cyl(K, DARK, 0, 2.7, -1.7, 0.6, 2.4, 10, { r2 = 0.42 })
	bx(K, WHITE, -0.4, 0.5, -2.98, 0.35, 1.3, 0.12)
	for i, x in { -2.2, 2.2 } do
		at(K, x, 0.4, -1.7, 0, 0, x * -6, function()
			bx(K, "#f0c39a", 0, 0, 0, 0.8, 1.8, 0.7, { taper = 0.85 })
			bx(K, if i == 1 then "#8a55d8" else "#23b3a3", 0, 1.3, -0.35, 0.6, 1, 0.2, { taper = 0.6 })
		end)
	end
end
function M.MS_paw(K)
	ball(K, "#ff9b45", 0, 1.4, -0.9, 1.55, 1.25, 0.6, 10)
	for _, p in { { -1.9, 2.5, 0.62 }, { -0.75, 3.6, 0.7 }, { 0.75, 3.6, 0.7 }, { 1.9, 2.5, 0.62 } } do
		ball(K, "#ff9b45", p[1], p[2], -0.9, p[3], p[3] * 1.25, 0.5, 8)
	end
end
function M.MS_washer(K)
	bx(K, WHITE, 0, 0, -1.6, 3.8, 4.2, 3)
	bx(K, "#cfd8e2", 0, 3.4, -3.15, 3.8, 0.8, 0.12)
	torus(K, "#8fa3b8", 0, 1.8, -3.15, 1.15, 0.2, 14)
	disc(K, "#5cc4f0", 0, 1.8, -3.05, 1.05, 0.12, 12)
	for i = 1, 3 do
		disc(K, FRUIT[i], -1.3 + i * 0.5, 3.8, -3.2, 0.16, 0.14, 6)
	end
	for _, p in { { -1.5, 4.7, 0.5 }, { 0.2, 5, 0.75 }, { 1.4, 4.6, 0.42 }, { 2.3, 5.4, 0.35 } } do
		ball(K, "#bfeaff", p[1], p[2], -1.8, p[3], nil, nil, 7)
	end
end
function M.MS_robot(K)
	bx(K, "#c3ccd6", 0, 0.7, -1.8, 3.8, 3, 2.8, { taper = 0.94 })
	bx(K, DARK, 0, 1.4, -3.2, 3, 1.6, 0.16)
	for _, x in { -0.75, 0.75 } do
		disc(K, "#3ce0ff", x, 2.35, -3.25, 0.4, 0.14, 8)
	end
	bx(K, "#3ce0ff", 0, 1.6, -3.32, 1.2, 0.16, 0.1)
	for _, s in { -1, 1 } do
		K:color(ORANGE)
		K:wheel(s * 2.1, 2.2, -1.8, 0.65, 0.5, 8)
	end
	cyl(K, STEEL, 0, 3.7, -1.8, 0.12, 0.9, 6)
	ball(K, RED, 0, 4.9, -1.8, 0.38, nil, nil, 7)
	cyl(K, "#8d98a5", 0, 0, -1.8, 0.9, 0.7, 8)
end
function M.MS_eye(K)
	for _, x in { -1.45, 1.45 } do
		torus(K, "#1d2233", x, 2, -1.2, 1.15, 0.24, 14)
		disc(K, "#3ce0ff", x, 2, -1, 1.05, 0.12, 12)
		at(K, x - 0.35, 2.4, -1.2, 0, 0, -40, function()
			bx(K, WHITE, 0, -0.5, 0, 0.24, 1, 0.08)
		end)
	end
	bx(K, "#1d2233", 0, 2.3, -1.2, 0.8, 0.3, 0.36)
	for _, s in { -1, 1 } do
		bx(K, "#1d2233", s * 2.65, 2.3, -0.6, 0.24, 0.3, 1.2)
	end
end
function M.MS_plane(K)
	at(K, 0, 2.6, -1.9, 0, 0, 18, function()
		local rings = {}
		for i, s in { { -3.2, 0.12 }, { -2.5, 0.55 }, { -1.2, 0.72 }, { 1.4, 0.68 }, { 3.2, 0.2 } } do
			local ring = {}
			for j = 1, 8 do
				local a = (j - 0.5) / 8 * pi * 2
				ring[j] = V(s[1], sin(a) * s[2], cos(a) * s[2])
			end
			rings[i] = ring
		end
		K:loft(rings, { WHITE }, { caps = true })
		for _, s in { -1, 1 } do
			at(K, 0, -0.1, s * 0.5, 0, 0, 0, function()
				K:color("#3d7fe0")
				K:box(0.5, 0, s * 0.9, 1.5, 0.2, 1.7, { taper = { 0.7, 1 }, bottom = true })
			end)
		end
		plate(K, "#ff5b45", { { 3.4, 1.9 }, { 2.7, 1.9 }, { 1.9, 0.4 }, { 3.2, 0.2 } }, 0.12, 0.24)
		for i = 0, 5 do
			bx(K, "#2b4a78", -1.6 + i * 0.55, 0.12, -0.7, 0.28, 0.28, 0.1)
		end
	end)
	for _, p in { { -1.8, 0.6, 0.8 }, { -0.7, 0.4, 0.6 }, { 1.6, 0.7, 0.7 } } do
		ball(K, WHITE, p[1], p[2], -1.4, p[3], p[3] * 0.6, p[3] * 0.7, 7)
	end
end
function M.MS_cross(K)
	bx(K, "#26b36b", 0, 0.3, -0.8, 1.6, 4.6, 1)
	bx(K, "#26b36b", 0, 1.8, -0.8, 4.6, 1.6, 1)
	bx(K, "#c9ffe2", 0, 0.8, -1.34, 0.7, 3.6, 0.1)
	bx(K, "#c9ffe2", 0, 2.25, -1.34, 3.6, 0.7, 0.1)
	at(K, 2.1, 0.8, -1.5, 0, 0, 35, function()
		K:color(RED)
		K:wheel(-0.5, 0, 0, 0.45, 1, 8)
		K:color(WHITE)
		K:wheel(0.5, 0, 0, 0.45, 1, 8)
	end)
end
function M.MS_mic(K)
	at(K, -0.9, 0, -1.6, 0, 0, -28, function()
		cyl(K, DARK, 0, 0, 0, 0.42, 3, 8, { r2 = 0.7 })
		cyl(K, GOLD, 0, 3, 0, 0.8, 0.3, 10)
		ball(K, "#c3ccd6", 0, 4.1, 0, 1.15, nil, nil, 10)
		cyl(K, "#8d98a5", 0, 4, 0, 1.2, 0.2, 10)
		bx(K, "#ff4fd8", 0, 1.8, -0.62, 0.3, 0.6, 0.15)
	end)
	for i = 0, 1 do
		at(K, -1.9 - i * 0.2, 3.2 + i, -1.4, 0, 0, 30, function()
			bx(K, "#ff4fd8", 0, 0, 0, 0.18, 1, 0.18)
		end)
	end
end
function M.MS_lantern(K)
	cyl(K, GOLD, 0, 0.9, -1.9, 0.9, 0.35, 10)
	cyl(K, "#e0352b", 0, 1.25, -1.9, 1, 1, 10, { r2 = 1.85 })
	cyl(K, "#e0352b", 0, 2.25, -1.9, 1.85, 0.8, 10)
	cyl(K, "#e0352b", 0, 3.05, -1.9, 1.85, 1, 10, { r2 = 1 })
	cyl(K, GOLD, 0, 4.05, -1.9, 0.9, 0.35, 10)
	cyl(K, GOLD, 0, 4.4, -1.9, 0.1, 0.8, 6)
	for i = -1, 1 do
		bx(K, GOLD, i * 0.35, 0, -1.9, 0.14, 0.9, 0.14)
	end
	bx(K, "#ffd76a", 0, 2.1, -3.72, 0.9, 1.1, 0.1)
end
function M.MS_kite(K)
	at(K, 0, 1.2, -1, 0, 0, -12, function()
		local top, left, right, low, mid = V(0, 4.2, -0.5), V(1.6, 2.4, -0.2), V(-1.6, 2.4, -0.2), V(0, 0, -0.2), V(0, 2.4, -0.7)
		K:tri(mid, top, left, "#ff5b45")
		K:tri(top, mid, right, "#ffd23e")
		K:tri(low, mid, left, "#3d7fe0")
		K:tri(mid, low, right, "#5cb85a")
		K:tri(right, left, top, WHITE)
		K:tri(left, right, low, WHITE)
		for i = 1, 4 do
			at(K, 0.4 * (i % 2 * 2 - 1), -i * 0.5, -0.3, 0, 0, i * 40, function()
				bx(K, FRUIT[i + 1], 0, 0, 0, 0.65, 0.25, 0.1)
			end)
		end
	end)
end
function M.MS_herb(K)
	cyl(K, "#8d6a45", 0, 0, -2, 1.1, 0.5, 10)
	cyl(K, "#a98055", 0, 0.5, -2, 1, 1.9, 10, { r2 = 1.9, top = "#4f8f4a" })
	cyl(K, "#c79a68", 0, 2.4, -2, 2.05, 0.35, 10, { top = "#4f8f4a" })
	at(K, 0.5, 1.9, -2, 0, 0, -32, function()
		cyl(K, "#d9b283", 0, 0, 0, 0.5, 3.1, 8, { r2 = 0.32 })
		ball(K, "#d9b283", 0, 3.2, 0, 0.45, nil, nil, 7)
	end)
	for i, p in { { -1.3, 25 }, { -0.7, 6 } } do
		at(K, p[1], 2.5, -2, 0, 0, p[2], function()
			bx(K, GREEN, 0, 0, 0, 0.16, 1.8, 0.16)
			for k = 0, 2 do
				ball(K, if i == 1 then LEAF else "#8fd06a", (k % 2 * 2 - 1) * 0.35, 0.6 + k * 0.5, 0, 0.42, 0.22, 0.24, 6)
			end
		end)
	end
end
function M.MS_print(K)
	at(K, 0.2, 0.1, -1.4, 0, 0, -35, function()
		cyl(K, "#f0c39a", 0, 0, 0, 0.05, 1, 6, { r2 = 0.62 })
		cyl(K, "#ffc83d", 0, 1, 0, 0.62, 3.2, 6)
		cyl(K, "#c3ccd6", 0, 4.2, 0, 0.66, 0.4, 6)
		cyl(K, "#ff7fa0", 0, 4.6, 0, 0.62, 0.6, 6)
	end)
	for i, c in { "#28b8e8", "#e83f8f", "#ffd23e" } do
		ball(K, c, -2.3 + i * 0.75, 0.6 + i % 2 * 0.5, -2, 0.5, 0.55, 0.5, 7)
	end
end
function M.MS_bed(K)
	plate(K, "#ffd23e", { { -1.2, 1.3 }, { -0.1, 1.5 }, { 0.9, 2.3 }, { 1.2, 3.5 }, { 0.8, 4.8 }, { -0.4, 5.6 }, { 0.1, 4.4 }, { 0, 3.2 }, { -0.5, 2.1 } }, -0.6, 0.6)
	bx(K, WOOD, 0, 0.4, -2, 5.2, 0.6, 2.6)
	bx(K, WHITE, 0, 1, -2, 4.9, 0.5, 2.4)
	bx(K, "#4f86e8", 0.7, 1.15, -2, 3.6, 0.55, 2.6)
	bx(K, WHITE, -1.8, 1.5, -2, 1, 0.4, 1.8)
	bx(K, WOOD, -2.6, 0, -2, 0.3, 2.4, 2.6)
end
function M.MS_film(K)
	bx(K, DARK, 0, 0, -1, 4.6, 2.9, 0.5)
	at(K, -2.2, 3.05, -1, 0, 0, 14, function()
		for i = 0, 5 do
			bx(K, if i % 2 == 0 then WHITE else DARK, 0.4 + i * 0.76, 0, 0, 0.77, 0.75, 0.5)
		end
	end)
	for i = 0, 5 do
		bx(K, if i % 2 == 0 then DARK else WHITE, -1.9 + i * 0.76, 2.35, -1.28, 0.77, 0.55, 0.1)
	end
	for i = 0, 1 do
		bx(K, WHITE, 0, 0.6 + i * 0.8, -1.28, 3.6, 0.12, 0.08)
	end
end

-- Props --------------------------------------------------------------------------------------------------------------

local function chair(K, x, z, yaw, c)
	at(K, x, 0, z, 0, yaw, 0, function()
		bx(K, c, 0, 1.4, 0, 1.3, 0.18, 1.3)
		bx(K, c, 0, 1.6, 0.6, 1.3, 1.4, 0.16)
		for _, s in { -1, 1 } do
			bx(K, DARK, s * 0.52, 0, -0.5, 0.14, 1.4, 0.14)
			bx(K, DARK, s * 0.52, 0, 0.5, 0.14, 1.4, 0.14)
		end
	end)
end
local function board(K, x, z, yaw, c, lines)
	at(K, x, 0, z, 0, yaw, 0, function()
		for _, s in { -1, 1 } do
			at(K, 0, 0, s * 0.55, s * -12, 0, 0, function()
				bx(K, WOOD, 0, 0, 0, 1.8, 3, 0.16)
				bx(K, c or "#24352c", 0, 0.4, s * 0.09, 1.5, 2.3, 0.06)
				for i = 1, 4 do
					bx(K, (lines or { WHITE, "#ffd23e", WHITE, "#ff9ec2" })[i], 0, 0.6 + i * 0.4, s * 0.13, 0.5 + i % 3 * 0.3, 0.14, 0.04)
				end
			end)
		end
	end)
end
local function pot(K, x, z, s, c, kind)
	cyl(K, c or "#c96f45", x, 0, z, 0.55 * s, 1.1 * s, 8, { r2 = 0.75 * s, top = "#4b3323" })
	if kind == "cone" then
		cyl(K, "#3b8a48", x, 1.1 * s, z, 0.8 * s, 2.8 * s, 7, { r2 = 0.05 })
	elseif kind == "ball" then
		ball(K, "#4fa355", x, 2 * s, z, 1 * s, nil, nil, 7)
	elseif kind == "bamboo" then
		for i = 0, 4 do
			bx(K, "#7fb24a", x - 0.35 + i * 0.18, 1 * s, z + (i % 2 - 0.5) * 0.5, 0.14, 4.2 + i % 3 * 0.6, 0.14)
			ball(K, "#5cb85a", x - 0.5 + i * 0.25, 4 + i % 3 * 0.8, z, 0.6, 0.28, 0.4, 6)
		end
	else
		for i = 0, 5 do
			local a = i * 1.05
			at(K, x, 1 * s, z, 0, math.deg(a), 28, function()
				bx(K, if i % 2 == 0 then LEAF else GREEN, 0, 0, 0, 0.5 * s, 2 * s, 0.12, { taper = { 0.3, 1 } })
			end)
		end
	end
end
local function pile(K, cols, x, y, z, w, d, r)
	local i = 0
	for u = -w / 2 + r, w / 2 - r + 0.01, r * 2 do
		for v = -d / 2 + r, d / 2 - r + 0.01, r * 2 do
			i += 1
			ball(K, cols[i % #cols + 1], x + u, y + r * 0.6 + i % 2 * 0.1, z + v, r * 1.02, nil, nil, 5)
		end
	end
end

function M.PR_cafe(K)
	cyl(K, "#e8e2d4", 0, 2.1, -2.2, 1.3, 0.16, 10)
	cyl(K, DARK, 0, 0, -2.2, 0.12, 6.4, 6)
	cyl(K, DARK, 0, 0, -2.2, 0.7, 0.16, 8)
	for i = 1, 8 do
		local a, b = (i - 1) / 8 * pi * 2, i / 8 * pi * 2
		local top, p, q = V(0, 7.6, -2.2), V(cos(a) * 2.7, 6.3, -2.2 + sin(a) * 2.7), V(cos(b) * 2.7, 6.3, -2.2 + sin(b) * 2.7)
		K:tri(q, p, top, if i % 2 == 0 then WHITE else "#d8392f")
		K:tri(p, q, top, "#a92a22")
	end
	chair(K, -1.9, -2.2, -90, "#3aa58f")
	chair(K, 1.9, -2.2, 90, "#3aa58f")
	cyl(K, WHITE, -0.4, 2.26, -2.4, 0.24, 0.35, 7)
	cyl(K, WHITE, 0.5, 2.26, -1.9, 0.24, 0.35, 7)
end
function M.PR_board(K)
	board(K, -1.4, -2.2, 14)
	pot(K, 1.4, -1.4, 1.25, "#3a4250", "ball")
end
function M.PR_planters(K)
	pot(K, -1.8, -1.3, 1.3, "#e8e2d4", "cone")
	pot(K, 1.8, -1.3, 1.3, "#e8e2d4", "cone")
	bx(K, WOOD, 0, 1.3, -1.4, 2.2, 0.2, 1.3)
	bx(K, DARK, -0.8, 0, -1.4, 0.2, 1.3, 1.2)
	bx(K, DARK, 0.8, 0, -1.4, 0.2, 1.3, 1.2)
end
function M.PR_fruit(K)
	for row = 0, 1 do
		for i = -1, 1 do
			at(K, i * 1.75, 1.7 - row * 1.1, -1.1 - row * 1.3, 0, 0, 0, function()
				bx(K, WOOD, 0, 0, 0, 1.65, 0.6, 1.25, { skip = "t" })
				bx(K, "#7a4a2a", 0, 0.1, 0, 1.5, 0.3, 1.1)
				local c = FRUIT[(i + 2 + row * 3) % 6 + 1]
				pile(K, { c, c }, 0, 0.5, 0, 1.5, 1.1, 0.26)
			end)
		end
	end
	bx(K, "#5f381f", 0, 0, -1.1, 5, 1.7, 1)
	bx(K, "#5f381f", 0, 0, -2.4, 5, 0.6, 1)
end
function M.PR_flowers(K)
	bx(K, WOOD, 0, 0, -1, 5, 1.3, 1.2)
	for i = 0, 7 do
		local back = i < 4
		local x, y, z = -1.9 + i % 4 * 1.27, if back then 1.3 else 0, if back then -1 else -2.5
		cyl(K, if i % 2 == 0 then "#8fa3b8" else "#5b8fa8", x, y, z, 0.38, 1, 7, { r2 = 0.5, top = GREEN })
		for k = 0, 4 do
			local a = k * 1.25
			ball(K, FRUIT[(i + (if k == 0 then 1 else 0)) % 6 + 1], x + cos(a) * 0.36, y + 1.55 + k % 2 * 0.28, z + sin(a) * 0.36, 0.3, 0.26, 0.3, 5)
		end
	end
end
function M.PR_books(K)
	bx(K, WOOD, 0, 0.7, -1.4, 4.6, 0.2, 2)
	bx(K, WOOD, 0, 2, -1.1, 4.6, 0.2, 1.3)
	for _, s in { -1, 1 } do
		bx(K, "#7a4a2a", s * 2.3, 0.4, -1.4, 0.2, 2.6, 2)
		K:color(DARK)
		K:wheel(s * 1.8, 0.36, -2.1, 0.36, 0.25, 8)
		K:wheel(s * 1.8, 0.36, -0.8, 0.36, 0.25, 8)
	end
	for r = 0, 1 do
		local x = -2.05
		local i = r * 3
		while x < 2 do
			i += 1
			local w, h = 0.24 + i % 3 * 0.08, 0.85 + i % 4 * 0.1
			bx(K, FRUIT[i % 6 + 1], x + w / 2, 0.9 + r * 1.3, -1.5 + r * 0.3, w, h, 0.95)
			x += w + 0.04
		end
	end
end
function M.PR_records(K)
	bx(K, WOOD, 0, 0, -1.6, 4.8, 1.9, 2.2)
	for i = -1, 1 do
		bx(K, "#2a2320", i * 1.55, 1.9, -1.6, 1.35, 0.1, 1.9)
		for k = 0, 5 do
			at(K, i * 1.55, 1.5, -2.35 + k * 0.28, 14, 0, 0, function()
				bx(K, FRUIT[(k + i + 7) % 6 + 1], 0, 0, 0, 1.25, 1.25, 0.1)
			end)
		end
	end
	disc(K, "#1b1c22", -0.8, 0.95, -2.7, 0.7, 0.1, 12)
	disc(K, RED, -0.8, 0.95, -2.8, 0.25, 0.06, 8)
	disc(K, "#1b1c22", 0.9, 0.95, -2.7, 0.7, 0.1, 12)
	disc(K, "#ffd23e", 0.9, 0.95, -2.8, 0.25, 0.06, 8)
end
local function mannequin(K, x, z, top, bottom, skirt)
	local skin = "#e8ddcf"
	cyl(K, DARK, x, 0.5, z, 0.6, 0.1, 8)
	if skirt then
		cyl(K, bottom, x, 1.9, z, 0.95, 1.5, 8, { r2 = 0.5 })
		for _, s in { -1, 1 } do
			bx(K, skin, x + s * 0.25, 0.6, z, 0.3, 1.4, 0.3)
		end
	else
		for _, s in { -1, 1 } do
			bx(K, bottom, x + s * 0.3, 0.6, z, 0.5, 2.6, 0.55)
		end
	end
	bx(K, top, x, 3.2, z, 1.2, 1.8, 0.75, { taper = { 1.12, 1 } })
	for _, s in { -1, 1 } do
		at(K, x + s * 0.8, 5, z, 0, 0, s * 8, function()
			bx(K, top, 0, -0.9, 0, 0.36, 0.9, 0.45)
			bx(K, skin, 0, -2, 0, 0.3, 1.1, 0.35)
		end)
	end
	bx(K, skin, x, 5, z, 0.32, 0.3, 0.32)
	ball(K, skin, x, 5.7, z, 0.45, 0.55, 0.48, 8)
end
function M.PR_mannequins(K)
	bx(K, WHITE, 0, 0, -1.7, 4.8, 0.5, 2.2)
	mannequin(K, -1.3, -1.7, "#e5479a", "#7b52e0", true)
	mannequin(K, 1.3, -1.7, "#2fb5a5", "#23262e", false)
end
function M.PR_barber(K)
	bx(K, DARK, -1.7, 0, -1.4, 0.9, 0.5, 0.9)
	for i = 0, 5 do
		cyl(K, ({ RED, WHITE, "#3d7fe0" })[i % 3 + 1], -1.7, 0.5 + i * 0.7, -1.4, 0.42, 0.7, 8)
	end
	ball(K, WHITE, -1.7, 5.2, -1.4, 0.6, nil, nil, 8)
	bx(K, "#a83232", 1.2, 1.2, -1.8, 1.7, 0.45, 1.6)
	bx(K, "#a83232", 1.2, 1.7, -1.1, 1.7, 1.9, 0.4)
	bx(K, "#a83232", 1.2, 3.6, -1.1, 0.9, 0.7, 0.35)
	cyl(K, STEEL, 1.2, 0, -1.8, 0.7, 0.2, 8)
	cyl(K, STEEL, 1.2, 0.2, -1.8, 0.22, 1, 6)
	for _, s in { -1, 1 } do
		bx(K, STEEL, 1.2 + s * 0.95, 1.9, -1.8, 0.24, 0.2, 1.5)
	end
end
function M.PR_tires(K)
	for i = 0, 3 do
		at(K, -1.4 + i % 2 * 0.15, i * 0.75, -1.7, 90, 0, 0, function()
			torus(K, "#26272c", 0, 0, -0.38, 0.95, 0.37, 10)
		end)
	end
	cyl(K, "#2f6fd6", 1.2, 0, -1.4, 0.8, 2.6, 10)
	for _, y in { 0.8, 1.7 } do
		cyl(K, "#24539f", 1.2, y, -1.4, 0.86, 0.12, 10)
	end
	bx(K, RED, 0.6, 0, -3, 1.7, 0.5, 0.8)
	bx(K, STEEL, 0.6, 0.5, -3, 0.5, 0.3, 0.5)
end
function M.PR_arcade(K)
	for i, x in { -1.35, 1.35 } do
		local c = if i == 1 then "#5b2fd0" else "#d02f7a"
		bx(K, c, x, 0, -1.3, 2.1, 2.6, 2.2)
		bx(K, c, x, 2.6, -0.9, 2.1, 3.4, 1.4)
		bx(K, DARK, x, 2.9, -1.63, 1.8, 1.7, 0.08)
		bx(K, if i == 1 then "#3ce0ff" else "#ffe14d", x, 3.2, -1.7, 1.4, 1.1, 0.06)
		bx(K, if i == 1 then "#ff4fd8" else "#3ce0ff", x, 5, -1.66, 1.9, 0.8, 0.12)
		bx(K, DARK, x, 2.6, -1.9, 1.9, 0.14, 1)
		cyl(K, STEEL, x - 0.5, 2.7, -2, 0.07, 0.4, 5)
		ball(K, RED, x - 0.5, 3.2, -2, 0.18, nil, nil, 6)
		for k = 0, 2 do
			cyl(K, FRUIT[k + 2], x + 0.1 + k * 0.32, 2.72, -2, 0.12, 0.12, 6)
		end
	end
end
function M.PR_weights(K)
	for _, x in { -2.2, 2.2 } do
		bx(K, DARK, x, 0, -1.4, 0.25, 3.2, 1.8)
	end
	for r = 0, 1 do
		bx(K, STEEL, 0, 1.1 + r * 1.4, -1.4, 4.4, 0.16, 1.3)
		for i = 0, 3 do
			at(K, -1.6 + i * 1.05, 1.65 + r * 1.4, -1.4, 0, 90, 0, function()
				K:color(STEEL)
				K:wheel(0, 0, 0, 0.1, 1.2, 6)
				K:color(({ "#e8362c", "#ffc83d", "#3d7fe0", DARK })[(i + r) % 4 + 1])
				K:wheel(-0.5, 0, 0, 0.38, 0.35, 8)
				K:wheel(0.5, 0, 0, 0.38, 0.35, 8)
			end)
		end
	end
	for i = 0, 1 do
		ball(K, if i == 0 then ORANGE else TEAL, -0.8 + i * 1.7, 0.45, -2.9, 0.48, nil, nil, 8)
		at(K, -0.8 + i * 1.7, 0.9, -2.9, 0, 0, 0, function()
			torus(K, DARK, 0, 0.1, 0, 0.28, 0.09, 8)
		end)
	end
end
function M.PR_ropes(K)
	bx(K, "#a81f38", 0, 0.02, -2.2, 3, 0.08, 4)
	for _, s in { -1, 1 } do
		for _, z in { -0.9, -3.7 } do
			cyl(K, GOLD, s * 1.9, 0, z, 0.45, 0.16, 8)
			cyl(K, GOLD, s * 1.9, 0.16, z, 0.12, 2.5, 6)
			ball(K, GOLD, s * 1.9, 2.8, z, 0.22, nil, nil, 6)
		end
		for i = 0, 3 do
			local u, v = i / 4, (i + 1) / 4
			local y0, y1 = 2.4 - sin(u * pi) * 0.7, 2.4 - sin(v * pi) * 0.7
			at(K, s * 1.9, (y0 + y1) / 2, -0.9 - 2.8 * (u + v) / 2, math.deg(math.atan2(y1 - y0, 0.7)), 0, 0, function()
				bx(K, "#a81f38", 0, -0.1, 0, 0.24, 0.24, 0.85)
			end)
		end
	end
end
function M.PR_speakers(K)
	for i, x in { -1.6, 1.6 } do
		bx(K, "#1f2129", x, 0, -1.2, 1.9, 4.4, 1.7)
		disc(K, "#3a3d49", x, 1.3, -2, 0.72, 0.12, 12)
		disc(K, "#ff4fd8", x, 1.3, -2.1, 0.3, 0.1, 8)
		disc(K, "#3a3d49", x, 3, -2, 0.5, 0.12, 10)
		disc(K, "#3ce0ff", x, 3, -2.1, 0.2, 0.1, 8)
		bx(K, if i == 1 then "#ff4fd8" else "#3ce0ff", x, 4, -2.08, 1.5, 0.14, 0.06)
	end
	cyl(K, DARK, 0, 0, -2.4, 0.55, 0.14, 8)
	cyl(K, STEEL, 0, 0.14, -2.4, 0.08, 3.4, 6)
	ball(K, "#8d98a5", 0, 3.8, -2.4, 0.3, 0.4, 0.3, 7)
end
function M.PR_noodlebar(K)
	bx(K, "#8a2f22", 0, 0, -1.5, 5, 2.4, 1.2)
	bx(K, WOOD, 0, 2.4, -1.7, 5.3, 0.22, 1.9)
	for i = -1, 1 do
		cyl(K, RED, i * 1.7, 1.5, -3.4, 0.5, 0.22, 8)
		cyl(K, DARK, i * 1.7, 0, -3.4, 0.12, 1.5, 6)
		cyl(K, "#e24a3a", i * 1.7, 2.62, -1.9, 0.26, 0.35, 8, { r2 = 0.46, top = "#f2c25a" })
	end
	for i = 0, 1 do
		cyl(K, "#d9b283", 1.6, 2.62 + i * 0.5, -1.2, 0.55, 0.42, 9)
	end
	for i = 0, 4 do
		bx(K, if i % 2 == 0 then "#c8372b" else "#f3e3bd", -2 + i, 5, -1.2, 0.92, 1.3, 0.08)
	end
	bx(K, WOOD, 0, 6.3, -1.2, 5.2, 0.18, 0.18)
	for _, s in { -1, 1 } do
		bx(K, WOOD, s * 2.5, 2.6, -1.2, 0.18, 3.8, 0.18)
	end
end
function M.PR_sushi(K)
	bx(K, "#2f4a63", 0, 0, -1.5, 3.4, 1.9, 1.9)
	bx(K, "#dff4ff", 0, 1.9, -1.5, 3.2, 0.3, 1.7)
	for i = 0, 3 do
		at(K, -1.15 + i * 0.77, 2.35, -1.6, 0, 20, 0, function()
			ball(K, ({ "#ff8748", "#a9b9c9", "#f06a6a", "#7f9bb5" })[i + 1], 0, 0, 0, 0.26, 0.2, 0.7, 6)
		end)
	end
	-- a welcoming cat
	at(K, 2.4, 0, -1.6, 0, 0, 0, function()
		cyl(K, RED, 0, 0, 0, 0.8, 0.4, 8)
		ball(K, WHITE, 0, 1.4, 0, 0.75, 1.05, 0.7, 8)
		ball(K, WHITE, 0, 2.7, -0.05, 0.7, 0.62, 0.62, 8)
		for _, s in { -1, 1 } do
			cyl(K, WHITE, s * 0.42, 3.1, 0, 0.24, 0.45, 4, { r2 = 0.02 })
			bx(K, DARK, s * 0.26, 2.72, -0.64, 0.12, 0.16, 0.08)
		end
		bx(K, RED, 0, 2.1, -0.35, 0.9, 0.18, 0.7)
		ball(K, GOLD, 0, 1.95, -0.78, 0.18, nil, nil, 6)
		bx(K, WHITE, 0.72, 1.9, -0.2, 0.32, 1.5, 0.35)
	end)
	pot(K, -2.4, -1.4, 0.9, "#2f3a44", "bamboo")
end
function M.PR_gelato(K)
	bx(K, "#ff9ec2", 0, 0.8, -1.7, 3.6, 2, 1.8)
	bx(K, WHITE, 0, 2.8, -1.7, 3.8, 0.2, 2)
	for i = 0, 3 do
		cyl(K, ({ "#8fe0c4", "#ffd9a8", "#ff7fb0", "#b9824d" })[i + 1], -1.2 + i * 0.8, 3, -1.7, 0.32, 0.22, 8)
	end
	for _, s in { -1, 1 } do
		K:color(GOLD)
		K:wheel(s * 1.95, 0.8, -1.7, 0.8, 0.18, 10)
		bx(K, WHITE, s * 1.6, 3, -0.9, 0.14, 3, 0.14)
	end
	for i = 0, 5 do
		local c = if i % 2 == 0 then "#ff7fb0" else WHITE
		at(K, -1.75 + i * 0.7, 6.2, -0.8, -14, 0, 0, function()
			bx(K, c, 0, 0, -1, 0.7, 0.14, 2.6)
			bx(K, c, 0, -0.4, -2.26, 0.7, 0.45, 0.1)
		end)
	end
end
function M.PR_bread(K)
	for r = 0, 2 do
		bx(K, WOOD, 0, 0.9 + r * 1.3, -1.2 - (2 - r) * 0.35, 4.6, 0.18, 1.2)
		for i = 0, 4 do
			local x, y, z = -1.8 + i * 0.9, 1.35 + r * 1.3, -1.2 - (2 - r) * 0.35
			if r == 1 then
				K:color("#d98f3e")
				at(K, x, y + 0.05, z, 0, 90, 0, function()
					K:wheel(0, 0, 0, 0.26, 1.05, 7)
				end)
			else
				ball(K, if r == 0 then "#e8a850" else "#c97f35", x, y, z, 0.4, 0.3, 0.46, 7)
			end
		end
	end
	for _, s in { -1, 1 } do
		bx(K, "#7a4a2a", s * 2.35, 0, -1.3, 0.2, 4.4, 1.7)
	end
end
function M.PR_screens(K)
	for i, p in { { -1.4, 0, 2.6, 1.8 }, { 1.4, 0, 2.2, 1.6 }, { -1.2, 1.9, 2, 1.5 }, { 1.2, 1.7, 2.4, 1.7 }, { 0, 3.5, 2.2, 1.5 } } do
		bx(K, "#2a2d38", p[1], p[2], -1.2, p[3], p[4], 1.5)
		bx(K, ({ "#3ce0ff", "#ff4fd8", "#7cff9a", "#ffe14d", "#8a7bff" })[i], p[1], p[2] + 0.25, -1.98, p[3] - 0.5, p[4] - 0.5, 0.06)
	end
	at(K, 2.9, 0, -2.1, 0, 0, 0, function()
		bx(K, "#c3ccd6", 0, 0.5, 0, 0.9, 1.1, 0.7)
		bx(K, "#c3ccd6", 0, 1.7, 0, 0.75, 0.7, 0.65)
		bx(K, "#3ce0ff", 0, 1.95, -0.35, 0.5, 0.16, 0.06)
		bx(K, DARK, 0, 0, 0, 0.8, 0.5, 0.8)
	end)
end
function M.PR_pawn(K)
	bx(K, "#3d4654", -1.5, 0, -1.3, 2, 2.4, 1.8)
	disc(K, GOLD, -1.5, 1.2, -2.2, 0.42, 0.14, 8)
	bx(K, STEEL, -0.8, 0.9, -2.24, 0.14, 0.7, 0.12)
	at(K, 0.9, 0.2, -1.2, 0, 0, -8, function()
		ball(K, "#c8642c", 0, 0.8, -0.2, 0.75, 0.8, 0.25, 9)
		ball(K, "#c8642c", 0, 1.8, -0.2, 0.55, 0.55, 0.25, 9)
		disc(K, DARK, 0, 1.4, -0.42, 0.24, 0.06, 8)
		bx(K, "#5f381f", 0, 2.1, -0.3, 0.24, 2.6, 0.18)
		bx(K, DARK, 0, 4.6, -0.3, 0.42, 0.6, 0.2)
	end)
	bx(K, "#7a4a2a", 2.2, 0, -1.4, 1.3, 1, 1.3)
	cyl(K, GOLD, 2.2, 1, -1.4, 0.35, 0.2, 8)
	cyl(K, GOLD, 2.2, 1.2, -1.4, 0.12, 0.5, 6)
	cyl(K, GOLD, 2.2, 1.7, -1.4, 0.2, 0.8, 8, { r2 = 0.5 })
	bx(K, "#2a2d38", -1.5, 2.4, -1.3, 1.7, 1.3, 1.3)
	bx(K, "#7f9bb5", -1.5, 2.6, -1.98, 1.3, 0.9, 0.06)
end
function M.PR_pharmacy(K)
	bx(K, WHITE, -1.6, 0, -1.2, 1.5, 0.4, 1.5)
	cyl(K, STEEL, -1.6, 0.4, -0.9, 0.14, 3.4, 6)
	disc(K, WHITE, -1.6, 4.3, -0.8, 0.75, 0.3, 12)
	bx(K, RED, -1.6, 4.3, -1.14, 0.08, 0.5, 0.05)
	bx(K, "#26b36b", 1.2, 1.3, -1.4, 2.8, 0.2, 1.3)
	bx(K, "#26b36b", 1.2, 1.7, -0.75, 2.8, 1, 0.16)
	for _, s in { -1, 1 } do
		bx(K, DARK, 1.2 + s * 1.1, 0, -1.4, 0.2, 1.3, 1.2)
	end
end
function M.PR_luggage(K)
	bx(K, "#e8564a", -1.6, 0.2, -1.5, 1.7, 2.6, 1)
	bx(K, "#3d7fe0", 0.2, 0.2, -1.4, 1.5, 2, 0.9)
	bx(K, "#ffc83d", 0.2, 2.2, -1.4, 1.9, 1, 1.2)
	for _, p in { { -1.6, 2.8, 0.7 }, { 0.2, 3.2, 0.6 } } do
		bx(K, DARK, p[1] - 0.3, p[2], -1.4, 0.1, p[3], 0.1)
		bx(K, DARK, p[1] + 0.3, p[2], -1.4, 0.1, p[3], 0.1)
		bx(K, DARK, p[1], p[2] + p[3], -1.4, 0.7, 0.1, 0.1)
	end
	for _, y in { 0.9, 1.6, 2.2 } do
		bx(K, "#b53c33", -1.6, y, -2.03, 1.6, 0.1, 0.06)
	end
	cyl(K, WOOD, 2, 0, -1.5, 0.7, 0.3, 8)
	cyl(K, GOLD, 2, 0.3, -1.5, 0.12, 0.8, 6)
	ball(K, "#4fa8e0", 2, 2.2, -1.5, 1.05, nil, nil, 10)
	ball(K, "#5cb85a", 1.75, 2.45, -2.1, 0.55, 0.5, 0.4, 6)
	ball(K, "#5cb85a", 2.45, 1.8, -2.05, 0.4, 0.35, 0.4, 6)
end
function M.PR_pets(K)
	bx(K, "#c9824a", -1.5, 0, -1.5, 2.2, 1.8, 2)
	K:gable(-1.5, 1.8, -1.5, 2.3, 1.2, 2.7, { yaw = 90, thick = 0.2 })
	disc(K, DARK, -1.5, 0.85, -2.45, 0.6, 0.1, 8)
	at(K, 0.2, 0, -2.4, 0, 20, 0, function() -- a dog
		bx(K, "#d9a566", 0, 0.7, 0, 0.7, 0.75, 1.4)
		bx(K, "#d9a566", 0, 1.3, -0.8, 0.7, 0.7, 0.7)
		bx(K, "#8a5a30", 0, 1.35, -1.25, 0.35, 0.3, 0.3)
		for _, s in { -1, 1 } do
			bx(K, "#8a5a30", s * 0.38, 1.4, -0.75, 0.12, 0.6, 0.35)
			bx(K, "#d9a566", s * 0.22, 0, -0.5, 0.2, 0.7, 0.2)
			bx(K, "#d9a566", s * 0.22, 0, 0.5, 0.2, 0.7, 0.2)
		end
		bx(K, "#8a5a30", 0, 1.3, 0.75, 0.16, 0.7, 0.16)
	end)
	bx(K, DARK, 2, 0, -1.3, 1.9, 1.5, 1.3)
	bx(K, "#5cc4f0", 2, 1.5, -1.3, 1.8, 1.5, 1.2)
	ball(K, ORANGE, 1.7, 2.3, -1.92, 0.24, 0.16, 0.08, 6)
	ball(K, "#ffe14d", 2.4, 2, -1.92, 0.2, 0.14, 0.08, 6)
	bx(K, DARK, 2, 3, -1.3, 1.9, 0.2, 1.3)
end
function M.PR_tools(K)
	at(K, -1.4, 0, -1.7, 0, 25, 0, function()
		bx(K, "#3f9b4f", 0, 1, 0, 1.5, 0.9, 2.2, { taper = { 1.25, 1.2 } })
		K:color(DARK)
		K:wheel(0, 0.5, -1.3, 0.5, 0.3, 8)
		for _, s in { -1, 1 } do
			at(K, s * 0.55, 1, 0.6, -8, 0, 0, function()
				bx(K, WOOD, 0, 0, 0.8, 0.16, 0.16, 2.2)
			end)
		end
	end)
	for i, c in { "#e8362c", "#ffc83d", "#3d7fe0", "#23b3a3", WHITE, ORANGE } do
		local r = (i - 1) // 3
		cyl(K, "#c3ccd6", 0.6 + (i - 1) % 3 * 0.85 + r * 0.4, r * 0.85, -1.7, 0.38, 0.8, 8, { top = c })
	end
	at(K, 2.7, 0, -0.5, 10, 0, 0, function()
		for _, s in { -1, 1 } do
			bx(K, GOLD, s * 0.5, 0, 0, 0.16, 6, 0.16)
		end
		for k = 1, 6 do
			bx(K, GOLD, 0, k * 0.9, 0, 1, 0.12, 0.12)
		end
	end)
end
function M.PR_laundry(K)
	for i, p in { { -1.6, -1.5 }, { 0.1, -1.9 } } do
		cyl(K, if i == 1 then "#7fc6e8" else "#ffd9a8", p[1], 0, p[2], 0.65, 1.3, 9, { r2 = 0.85 })
		for k = 0, 3 do
			ball(K, ({ WHITE, "#ff7fb0", "#5cb85a", "#3d7fe0" })[(k + i) % 4 + 1], p[1] + cos(k * 1.6) * 0.4, 1.45, p[2] + sin(k * 1.6) * 0.4, 0.45, 0.32, 0.45, 6)
		end
	end
	chair(K, 2, -1.7, 0, "#ff9b45")
	bx(K, "#3d7fe0", 2, 1.6, -1.7, 0.9, 1.1, 0.5)
end
function M.PR_tea(K)
	bx(K, "#7a2f1c", 0, 1.1, -1.9, 2.6, 0.2, 1.7)
	for _, s in { -1, 1 } do
		bx(K, "#5f2416", s * 1.1, 0, -1.9, 0.2, 1.1, 1.4)
		cyl(K, "#c8372b", s * 2.1, 0, -1.9, 0.55, 0.9, 8)
	end
	ball(K, "#3a7d5c", 0, 1.75, -1.9, 0.5, 0.42, 0.5, 8)
	bx(K, "#3a7d5c", 0.6, 1.7, -1.9, 0.5, 0.14, 0.14)
	ball(K, GOLD, 0, 2.2, -1.9, 0.12, nil, nil, 5)
	for _, p in { { -0.8, -2.3 }, { 0.8, -2.3 }, { -0.8, -1.4 } } do
		cyl(K, WHITE, p[1], 1.3, p[2], 0.16, 0.25, 6, { r2 = 0.24 })
	end
	pot(K, -2.5, -0.9, 0.9, "#2f3a44", "bamboo")
end
function M.PR_herbs(K)
	for i = 0, 2 do
		cyl(K, WOOD, -1.8 + i * 1.8, 0, -1.4, 0.75, 1.9, 9, { r2 = 0.68, top = ({ "#4f8f4a", "#c8642c", "#ffd23e" })[i + 1] })
		cyl(K, DARK, -1.8 + i * 1.8, 0.5, -1.4, 0.78, 0.14, 9)
		ball(K, ({ "#5cb85a", "#e07b3a", "#ffe57a" })[i + 1], -1.8 + i * 1.8, 1.9, -1.4, 0.6, 0.4, 0.6, 7)
	end
	for i = 0, 3 do
		cyl(K, "#dff4ff", -1.5 + i, 0, -2.9, 0.34, 0.8, 7)
		cyl(K, RED, -1.5 + i, 0.8, -2.9, 0.36, 0.16, 7)
	end
end
function M.PR_lions(K)
	for _, s in { -1, 1 } do
		at(K, s * 1.8, 0, -1.6, 0, s * -10, 0, function()
			bx(K, "#a8322a", 0, 0, 0, 1.6, 1, 2)
			bx(K, "#d9d3c4", 0, 1, 0.2, 1.1, 1.3, 1.4, { taper = 0.8 })
			ball(K, "#e6e0d2", 0, 2.7, -0.3, 0.75, 0.72, 0.7, 8)
			for k = 0, 6 do
				local a = k / 7 * pi * 2
				ball(K, "#c4bca8", cos(a) * 0.75, 2.75 + sin(a) * 0.7, 0.05, 0.3, nil, nil, 5)
			end
			bx(K, DARK, -0.25, 2.8, -0.96, 0.14, 0.16, 0.1)
			bx(K, DARK, 0.25, 2.8, -0.96, 0.14, 0.16, 0.1)
			bx(K, "#a8322a", 0, 2.35, -0.95, 0.5, 0.14, 0.1)
			for _, t in { -1, 1 } do
				bx(K, "#d9d3c4", t * 0.35, 1, -0.6, 0.35, 0.8, 0.5)
			end
		end)
	end
end
function M.PR_mart(K)
	bx(K, WHITE, -1.4, 0, -1.2, 2.6, 3.2, 1.7)
	bx(K, "#3d7fe0", -1.4, 2.4, -2.08, 2.4, 0.6, 0.08)
	bx(K, "#bfeaff", -1.4, 0.4, -2.08, 2.2, 1.8, 0.08)
	for i = 0, 5 do
		bx(K, "#e9f9ff", -2.2 + i % 3 * 0.8, 0.5 + i // 3 * 0.8, -2.14, 0.6, 0.6, 0.06)
	end
	for i, x in { 0.8, 1.9 } do
		cyl(K, DARK, x, 0, -1.4, 0.4, 0.16, 7)
		cyl(K, STEEL, x, 0.16, -1.4, 0.12, 1.4, 6)
		bx(K, if i == 1 then RED else GOLD, x, 1.5, -1.4, 0.7, 0.6, 0.7)
		ball(K, "#dff4ff", x, 2.6, -1.4, 0.55, nil, nil, 8)
		for k = 0, 4 do
			ball(K, FRUIT[k + 1], x + cos(k * 1.25) * 0.38, 2.4 + k % 2 * 0.3, -1.4 + sin(k * 1.25) * 0.38, 0.19, nil, nil, 5)
		end
	end
end
function M.PR_fish(K)
	for i = -1, 1 do
		at(K, i * 1.75, 1, -1.6, -14, 0, 0, function()
			bx(K, "#d8e2ea", 0, 0, 0, 1.6, 0.5, 2.4)
			bx(K, "#eefaff", 0, 0.4, 0, 1.4, 0.16, 2.2)
			for k = 0, 2 do
				ball(K, ({ "#8fa9c2", "#ff8a6a", "#c2ccd6" })[(k + i + 3) % 3 + 1], 0, 0.7, -0.7 + k * 0.7, 0.6, 0.18, 0.24, 6)
			end
		end)
		bx(K, "#3d6f9e", i * 1.75, 0, -1.4, 1.5, 1, 1.4)
	end
end
function M.PR_print(K)
	for i = 0, 2 do
		bx(K, "#c9a06a", -1.5, i * 0.9, -1.3, 1.9 - i * 0.25, 0.85, 1.5)
		bx(K, "#8a6a42", -1.5, i * 0.9 + 0.3, -2.07 + i * 0.0, 0.5, 0.2, 0.05)
	end
	for i, c in { "#28b8e8", "#e83f8f", "#ffd23e" } do
		at(K, 0.5 + i * 0.6, 0, -1.2, 4, 0, 0, function()
			cyl(K, c, 0, 0, 0, 0.26, 3.4 + i * 0.4, 8, { top = WHITE })
		end)
	end
	board(K, 0.9, -3, -12, "#f6f3ea", { "#28b8e8", "#e83f8f", "#ffb03b", DARK })
end
function M.PR_guitar(K) -- buskers' corner: amp, guitar, open case
	bx(K, "#26272c", -1.4, 0, -1.2, 2, 1.9, 1.2)
	bx(K, "#8a7b5c", -1.4, 0.2, -1.83, 1.7, 1.2, 0.06)
	at(K, 0.5, 0.3, -1.1, 8, 0, 6, function()
		ball(K, "#d8392f", 0, 0.8, 0, 0.72, 0.75, 0.2, 9)
		ball(K, "#d8392f", 0, 1.7, 0, 0.52, 0.5, 0.2, 9)
		bx(K, "#5f381f", 0, 2, -0.12, 0.22, 2.5, 0.16)
		bx(K, DARK, 0, 4.4, -0.12, 0.4, 0.55, 0.16)
	end)
	bx(K, "#3a2a22", 2.1, 0, -2, 1.5, 0.4, 3)
	bx(K, "#8a2f4a", 2.1, 0.38, -2, 1.3, 0.06, 2.8)
	for i = 0, 5 do
		bx(K, if i % 2 == 0 then GREEN else GOLD, 1.8 + i % 3 * 0.3, 0.44, -2.8 + i * 0.35, 0.35, 0.05, 0.2)
	end
end

-- Awnings ------------------------------------------------------------------------------------------------------------

local function awning(c1, c2, round)
	return function(K)
		local n, w, d, h, v = 12, 12, 4, 2.4, 0.8
		for i = 1, n do
			local a, b = -w / 2 + (i - 1) * w / n, -w / 2 + i * w / n
			local c = if i % 2 == 1 then c1 else c2
			local prof = if round then { { 0, 0 }, { -h * 0.12, -d * 0.4 }, { -h * 0.45, -d * 0.82 }, { -h, -d } } else { { 0, 0 }, { -h, -d } }
			for k = 1, #prof - 1 do
				local p, q = prof[k], prof[k + 1]
				K:quad(V(b, q[1], q[2]), V(a, q[1], q[2]), V(a, p[1], p[2]), V(b, p[1], p[2]), c)
				K:quad(V(a, q[1], q[2]), V(b, q[1], q[2]), V(b, p[1], p[2]), V(a, p[1], p[2]), Color3.fromHex(c1):Lerp(Color3.new(), 0.5))
			end
			local m = (a + b) / 2
			K:poly({ V(b, -h, -d), V(b, -h - v * 0.7, -d), V(m, -h - v, -d), V(a, -h - v * 0.7, -d), V(a, -h, -d) }, c)
			K:poly({ V(a, -h, -d), V(a, -h - v * 0.7, -d), V(m, -h - v, -d), V(b, -h - v * 0.7, -d), V(b, -h, -d) }, c)
		end
		for _, s in { -1, 1 } do
			local x = s * w / 2
			K:tri(V(x, 0, 0), V(x, -h, -d), V(x, -h, 0), c1)
			K:tri(V(x, -h, 0), V(x, -h, -d), V(x, 0, 0), c1)
		end
	end
end
M.AW_red = awning("#d8392f", "#fbf1dc")
M.AW_green = awning("#2f9e6a", "#fbf1dc")
M.AW_blue = awning("#2f6fd6", "#fbf1dc")
M.AW_pink = awning("#f0709c", "#fff3f6", true)
M.AW_orange = awning("#f28a2e", "#fbf1dc", true)
M.AW_teal = awning("#1fa595", "#fbf1dc", true)
M.AW_purple = awning("#7b52e0", "#efe6ff")
M.AW_black = awning("#23262e", "#e8b64a")
-- Downtown: a dark steel canopy; its front strip is a separate neon part that takes the shop's colour.
function M.AW_neon(K)
	K:layer("trim")
	bx(K, "#1b1e29", 0, -0.7, -2, 12, 0.7, 4)
	bx(K, "#2c3142", 0, -0.75, -2, 11.4, 0.1, 3.4)
	for _, x in { -5, 0, 5 } do
		bx(K, "#3a4056", x, -0.05, -1.9, 0.3, 0.3, 3.8)
	end
	K:layer("neon")
	bx(K, "#ffffff", 0, -0.5, -4.08, 12, 0.3, 0.16)
	bx(K, "#ffffff", 0, -0.84, -1.2, 10.6, 0.08, 0.3)
end

local Shops = { list = {} }
for name in M do
	table.insert(Shops.list, name)
end
table.sort(Shops.list)

function Shops.build(name, MK)
	local K = MK.new("SF_" .. name)
	K:layer("trim")
	M[name](K)
	K.collide = { trim = if string.sub(name, 1, 2) == "PR" then "hull" else "none" }
	return K
end

return Shops
