-- Studio tool: what fills the gaps of the city, built with MeshKit: slim shop houses (NB_Slim_*), food trucks and kiosks
-- (FT_*) and small street things (SX_*). Street.build(name, MK):finish(); Tools.DressShops then dresses the shops.

local V = Vector3.new
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local M = {}

local function L(K, layer, c)
	K:layer(layer):color(c)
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
local function at(K, x, y, z, rx, ry, rz, fn)
	K:at(CFrame.new(x, y, z) * CFrame.fromEulerAnglesYXZ(rad(rx), rad(ry), rad(rz)), fn)
end
local WARM = { "#ffd592", "#ffe2ae", "#ffcc80", "#cfe2ff", "#ffe9c4", "#ffd9a0" }

-- Slim shop houses: one shop below, flats above ------------------------------------------------------------------------

local function slim(o)
	return function(K)
		local w, d, floors = o.w, 44, o.floors
		local shop, fh = 14.6, 9.6
		local H = shop + floors * fh
		local front, back = -d / 2 + 4, d / 2 - 1
		local depth, mid = back - front, (front + back) / 2
		K:size(w, d, H + 8)
		K.tints = o.tints
		L(K, "trim", "#a89f92")
		K:box(0, 0, 0, w, 0.4, d)
		-- body
		L(K, "paint", "#ffffff")
		K:box(0, shop, mid, w, H - shop, depth, { skip = "t" })
		K:color("#d2d2d2")
		K:box(0, 0.4, mid, w, shop - 0.4, depth, { skip = "t" })
		-- shop window
		local ink = o.ink or "#2b2f3a"
		L(K, "trim", ink)
		bx(K, ink, 0, 0.4, front - 0.3, w - 1, 1.4, 0.7)
		bx(K, ink, 0, 9.6, front - 0.4, w - 1, 0.8, 1)
		local doorX = o.door or w / 2 - 4
		for i = 0, 4 do
			bx(K, ink, -w / 2 + 0.9 + (w - 1.8) * i / 4, 0.4, front - 0.35, 0.55, 9.4, 0.7)
		end
		bx(K, o.leaf or "#c8372b", doorX, 0.5, front - 0.55, 3.4, 8, 0.4)
		bx(K, "#dff4ff", doorX, 3.4, front - 0.8, 2.2, 4.2, 0.12)
		bx(K, "#f2b632", doorX - 1.2, 3, front - 0.9, 0.24, 1, 0.24)
		L(K, "lit", "#ffe6b5")
		K:panel("f", 0, 1.8, w - 2, 7.8, -front, 0.12)
		-- sign band
		L(K, "trim", o.board or "#23262e")
		bx(K, o.board or "#23262e", 0, 10.8, front - 0.5, w - 1.2, 3, 1)
		K:sign(o.name, 0, 12.3, front - 1.15, w - 2, 2.5, "f", { ink = o.text or "#ffe7b0", glow = true })
		-- flats
		local n = o.windows
		for f = 0, floors - 1 do
			local y = shop + f * fh
			for i = 1, n do
				local x = -w / 2 + w * (i - 0.5) / n
				local ww, wh = math.min(w / n - 2.2, 5), 5.4
				if o.bay and i == math.ceil(n / 2) then
					L(K, "paint", "#ececec")
					bx(K, "#ececec", x, y + 0.6, front - 1.4, ww + 2.4, fh - 1.4, 2.8, { taper = { 0.86, 1 }, shift = { 0, 0 } })
					L(K, "lit", WARM[(f * 3 + i) % 6 + 1])
					K:panel("f", x, y + 2.2, ww, wh - 0.4, -(front - 2.8), 0.12)
					L(K, "trim", o.frame or "#f3f0e8")
					bx(K, o.frame or "#f3f0e8", x, y + 1.8, front - 3, ww + 0.8, 0.35, 0.4)
					bx(K, o.frame or "#f3f0e8", x, y + 7, front - 3, ww + 0.8, 0.35, 0.4)
				else
					L(K, "lit", WARM[(f * 5 + i * 2) % 6 + 1])
					K:panel("f", x, y + 2, ww, wh, -front, 0.14)
					L(K, "trim", o.frame or "#f3f0e8")
					local c = o.frame or "#f3f0e8"
					for _, s in { -1, 1 } do
						bx(K, c, x + s * (ww / 2 + 0.2), y + 1.8, front - 0.25, 0.45, wh + 0.5, 0.5)
					end
					bx(K, c, x, y + 1.5, front - 0.45, ww + 1.4, 0.45, 0.9)
					bx(K, c, x, y + 2 + wh, front - 0.3, ww + 1, 0.5, 0.7)
					bx(K, c, x, y + 2, front - 0.2, 0.25, wh, 0.3)
					if (f + i) % 3 == 0 then -- flower box
						bx(K, "#8a5a38", x, y + 1.95, front - 1, ww, 0.7, 0.9)
						for k = 0, 4 do
							K:color(({ "#e2453a", "#ffd23e", "#f0709c", "#5cb85a", "#ff9b45" })[(k + f) % 5 + 1])
							K:cyl(x - ww / 2 + 0.5 + k * (ww - 1) / 4, y + 2.6, front - 1, 0.42, 0.55, 5, { r2 = 0.1 })
						end
					elseif (f + i) % 3 == 1 and o.shutters then
						for _, s in { -1, 1 } do
							bx(K, o.shutters, x + s * (ww / 2 + 1), y + 2, front - 0.2, 1.1, wh, 0.35)
						end
					elseif (f + i) % 5 == 2 then -- cooler
						bx(K, "#d8dde3", x, y + 0.4, front - 1, 2.6, 1.5, 1.8)
						bx(K, "#8d949c", x, y + 0.7, front - 1.95, 1.4, 0.9, 0.1)
					end
				end
			end
			bx(K, o.band or "#e6dfcf", 0, y - 0.35, front - 0.3, w, 0.7, 0.8)
		end
		-- back windows
		for f = 0, floors - 1 do
			L(K, "lit", WARM[f % 6 + 1])
			K:panel("k", -w / 4, shop + f * fh + 2, 4, 5, back, 0.14)
			K:panel("k", w / 4, shop + f * fh + 2, 4, 5, back, 0.14)
		end
		-- roof
		local trimC = o.cornice or "#e6dfcf"
		L(K, "trim", trimC)
		bx(K, trimC, 0, H, front - 0.6, w, 1.4, 2)
		bx(K, trimC, 0, H + 1.4, front + 0.2, w, 1.8, 1)
		bx(K, trimC, 0, H, back - 0.4, w, 2.4, 0.8)
		for _, s in { -1, 1 } do
			bx(K, trimC, s * (w / 2 - 0.4), H, mid, 0.8, 2.4, depth)
		end
		bx(K, "#5d6168", 0, H - 0.4, mid, w - 1, 0.8, depth - 1)
		if o.top == "tank" then
			for _, a in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
				bx(K, "#3e4249", a[1] * 2.2, H + 0.4, 6 + a[2] * 2.2, 0.4, 4, 0.4)
			end
			cyl(K, "#9a6338", 0, H + 4.4, 6, 3.4, 5, 10)
			cyl(K, "#6d4a37", 0, H + 9.4, 6, 3.7, 2.2, 10, { r2 = 0.2 })
		elseif o.top == "garden" then
			for i = -1, 1 do
				bx(K, "#8a5a38", i * w / 3.6, H + 0.4, 2, w / 4.4, 1.2, 9)
				K:color(if i == 0 then "#5cb85a" else "#3f9b4f")
				K:blob(i * w / 3.6, H + 2.4, 0, 2.2, 1.7, 2.6, 7 + i)
				K:blob(i * w / 3.6, H + 2.2, 5, 2, 1.5, 2.2, 17 + i)
			end
		else
			for i = 0, 1 do
				bx(K, "#c4cad0", -w / 5 + i * w / 2.6, H + 0.4, 4 + i * 5, 5, 3, 4)
				cyl(K, "#30343b", -w / 5 + i * w / 2.6, H + 3.4, 4 + i * 5, 1.5, 0.3, 8)
			end
			bx(K, "#a9533f", w / 4, H + 0.4, -6, 2.4, 5, 2.4)
		end
		K.collide = { trim = "none", paint = "hull" }
	end
end
M.NB_Slim_A = slim({ w = 24, floors = 3, windows = 3, name = "BRASS KETTLE COFFEE", bay = true, tints = { "#c8674d", "#a9533f", "#d9a05c" }, board = "#234a3c", ink = "#234a3c", leaf = "#d9a05c", top = "tank" })
M.NB_Slim_B = slim({ w = 20, floors = 4, windows = 2, name = "HARU NOODLES", tints = { "#5f8f9e", "#8fb594", "#e0c17a" }, board = "#8a2219", ink = "#8a2219", shutters = "#2f5d6b", top = "ac" })
M.NB_Slim_C = slim({ w = 28, floors = 2, windows = 4, name = "NIMBUS DONUTS", tints = { "#f2b8c6", "#f6e0a8", "#a9d6d0" }, board = "#c43d78", ink = "#fbf3dd", leaf = "#c43d78", text = "#ffffff", top = "garden" })
M.NB_Slim_D = slim({ w = 24, floors = 5, windows = 3, name = "SECOND PAGE BOOKS", tints = { "#8a5a4a", "#6d7f9e", "#b8a58a" }, board = "#20344f", ink = "#20344f", shutters = "#20344f", top = "tank" })
M.NB_Slim_E = slim({ w = 20, floors = 3, windows = 2, name = "LITTLE WING RECORDS", bay = true, tints = { "#e8a13c", "#d9d0bf", "#7f6fae" }, board = "#23262e", ink = "#23262e", leaf = "#ffd23e", top = "garden" })
M.NB_Slim_F = slim({ w = 26, floors = 4, windows = 3, name = "OAK & IVY FLOWERS", tints = { "#dfe6dc", "#bfd0b4", "#e9cdb8" }, board = "#2f6b4a", ink = "#2f6b4a", shutters = "#2f6b4a", top = "garden" })
M.NB_Slim_G = slim({ w = 24, floors = 2, windows = 3, name = "SPIN CITY LAUNDRY", tints = { "#9cc7e0", "#e6e9ee", "#f0c987" }, board = "#1f5fa8", ink = "#dfe8f2", leaf = "#1f5fa8", top = "ac" })
M.NB_Slim_H = slim({ w = 22, floors = 6, windows = 2, name = "GOLDEN HOUR PAWN", tints = { "#c0b7a6", "#8d6e63", "#a7b3b8" }, board = "#5a3a12", ink = "#3a2f28", top = "tank" })

-- Food trucks and kiosks -------------------------------------------------------------------------------------------------

local function truck(o)
	return function(K)
		K:size(20, 12, 12)
		L(K, "trim", o.c)
		bx(K, "#30343b", 0, 1.1, 0.4, 18, 0.6, 6.6)
		bx(K, o.c, -1.6, 1.7, 0.4, 14, 7.6, 7)
		bx(K, o.c2, -1.6, 1.7, 0.4, 14.1, 1.6, 7.1)
		bx(K, o.c, 7.4, 1.7, 0.4, 4, 4, 6.6, { taper = { 0.8, 0.94 }, shift = { -0.4, 0 } })
		bx(K, "#2b3a4d", 6.9, 5.5, 0.4, 3, 2.6, 6, { taper = { 0.7, 0.9 }, shift = { -0.5, 0 } })
		bx(K, "#f3f0e8", -1.6, 9.3, 0.4, 14.4, 0.4, 7.4)
		for _, x in { -6, 6.4 } do
			for _, z in { -2.9, 3.7 } do
				K:color("#26282c")
				at(K, x, 1.3, z, 0, 90, 0, function()
					K:wheel(0, 0, 0, 1.3, 0.9, 10)
				end)
				K:color("#c4cad0")
				at(K, x, 1.3, z, 0, 90, 0, function()
					K:wheel(0, 0, 0, 0.6, 1, 8)
				end)
			end
		end
		-- hatch, counter, awning
		bx(K, "#3a2f28", -2, 4.4, -3.15, 9, 3.4, 0.14)
		bx(K, "#c4cad0", -2, 4.1, -3.9, 9.6, 0.25, 1.6)
		for i = 0, 7 do
			local c = if i % 2 == 0 then o.c2 else "#fbf3dd"
			at(K, -5.94 + i * 1.125, 8.2, -3.1, 16, 0, 0, function()
				bx(K, c, 0, 0, -1.5, 1.13, 0.16, 3)
			end)
		end
		for i, c in { "#e2453a", "#ffd23e", "#7cc04b" } do
			cyl(K, c, -5 + i * 0.6, 4.35, -3.9, 0.18, 0.7, 6)
		end
		-- menu board, stools
		at(K, 6.4, 0, -4.6, -10, 20, 0, function()
			bx(K, "#9a6338", 0, 0, 0, 2, 3.4, 0.2)
			bx(K, "#24352c", 0, 0.5, -0.12, 1.6, 2.5, 0.06)
			for k = 1, 4 do
				bx(K, "#f6f3ea", 0, 0.6 + k * 0.5, -0.17, 0.6 + k % 3 * 0.3, 0.14, 0.04)
			end
		end)
		for i = 0, 2 do
			cyl(K, o.c2, -5 + i * 3, 1.8, -5.3, 0.6, 0.25, 8)
			cyl(K, "#30343b", -5 + i * 3, 0, -5.3, 0.14, 1.8, 6)
		end
		K:sign(o.name, -2, 3.0, -3.35, 11, 1.7, "f", { ink = "#ffffff", glow = true })
		L(K, "lit", "#ffe2ae")
		K:panel("f", -2, 4.6, 8.6, 3, 3.2, 0.05)
	end
end
M.FT_Taco = truck({ c = "#f2b632", c2 = "#d8392f", name = "SOL PIZZA TRUCK" })
M.FT_Burger = truck({ c = "#3a8fd0", c2 = "#23262e", name = "SMASH BURGER BUS" })
M.FT_Icecream = truck({ c = "#f7c6d8", c2 = "#5fc9b8", name = "FROSTY MOCHI ORBIT" })
M.FT_Coffee = truck({ c = "#2f6b4a", c2 = "#e8c46a", name = "ROLLING COFFEE" })

function M.FT_Kiosk(K)
	K:size(12, 11, 13)
	L(K, "trim", "#ffffff")
	cyl(K, "#d6ccb8", 0, 0, 0, 5.6, 0.4, 8, { turn = 22.5 })
	cyl(K, "#2f5d8a", 0, 0.4, 0, 4.4, 3.2, 8, { turn = 22.5 })
	cyl(K, "#20344f", 0, 8, 0, 5.4, 0.8, 8, { turn = 22.5 })
	cyl(K, "#2f5d8a", 0, 8.8, 0, 5, 3, 8, { r2 = 0.8, turn = 22.5 })
	cyl(K, "#e8c46a", 0, 11.8, 0, 0.8, 0.8, 8, { r2 = 0.1 })
	for i = 0, 7 do
		local a = i * pi / 4 + pi / 8
		bx(K, "#20344f", cos(a) * 4.2, 3.6, sin(a) * 4.2, 0.5, 4.4, 0.5)
	end
	for i = 0, 5 do
		bx(K, ({ "#e2453a", "#ffd23e", "#7cc04b", "#f0709c", "#5cc4f0", "#fbf3dd" })[i + 1], -2.4 + i * 0.95, 3.7, -3.95, 0.8, 1.2, 0.14)
	end
	bx(K, "#c4cad0", 0, 3.5, -4.4, 5, 0.25, 1.4)
	K:sign("DAILY MARKET", 0, 8.4, -5.1, 5.4, 0.9, "f", { ink = "#ffe7b0", glow = true })
	L(K, "lit", "#ffe2ae")
	K:cyl(0, 3.6, 0, 3.8, 4.4, 8, { turn = 22.5, noTop = true })
end

-- Small street things ------------------------------------------------------------------------------------------------------

function M.SX_Bikes(K)
	K:size(9, 6, 4)
	L(K, "trim", "#8d949c")
	for i = 0, 3 do
		local x = -3.3 + i * 2.2
		at(K, x, 0, 0, 0, 90, 0, function()
			bx(K, "#8d949c", 0, 0, 0.9, 2.4, 0.2, 0.2)
			bx(K, "#8d949c", -1.1, 0, 0.9, 0.2, 2.2, 0.2)
			bx(K, "#8d949c", 1.1, 0, 0.9, 0.2, 2.2, 0.2)
			bx(K, "#8d949c", 0, 2.1, 0.9, 2.4, 0.2, 0.2)
			if i ~= 2 then
				local c = ({ "#e2453a", "#23b3a3", "#f3f0e8", "#f2b632" })[i + 1]
				for _, w in { -1.5, 1.5 } do
					at(K, w, 1.05, 0, 0, 90, 0, function()
						K:color("#26282c")
						K:wheel(0, 0, 0, 1.05, 0.14, 10)
						K:color("#c4cad0")
						K:wheel(0, 0, 0, 0.8, 0.18, 10)
					end)
				end
				at(K, -0.4, 1.2, 0, 0, 0, 35, function()
					bx(K, c, 0.6, 0, 0, 2.2, 0.2, 0.2)
				end)
				bx(K, c, 0.1, 2.3, 0, 2.2, 0.2, 0.2)
				bx(K, c, -0.8, 1.1, 0, 0.2, 1.7, 0.2)
				bx(K, "#26282c", -0.8, 2.8, 0, 0.9, 0.2, 0.4)
				bx(K, c, 1.3, 1.1, 0, 0.2, 2, 0.2)
				bx(K, "#26282c", 1.3, 3.1, 0, 0.2, 0.2, 1.5)
			end
		end)
	end
end
function M.SX_Scooters(K)
	K:size(8, 5, 5)
	L(K, "trim", "#23b3a3")
	for i = 0, 3 do
		at(K, -3 + i * 2, 0, 0, 0, 12, 0, function()
			local c = if i % 2 == 0 then "#23b3a3" else "#ff7a3c"
			bx(K, "#30343b", 0, 0.5, 0, 0.7, 0.2, 2.8)
			bx(K, c, 0, 0.7, 0.2, 0.6, 0.06, 1.8)
			at(K, 0, 0.6, -1.5, -10, 0, 0, function()
				bx(K, c, 0, 0, 0, 0.24, 3.3, 0.24)
				bx(K, "#30343b", 0, 3.2, 0, 1.6, 0.2, 0.2)
				bx(K, "#ffd23e", 0, 2.7, -0.2, 0.3, 0.3, 0.2)
			end)
			for _, z in { -1.6, 1.4 } do
				K:color("#26282c")
				K:wheel(0, 0.4, z, 0.4, 0.2, 8)
			end
		end)
	end
end
function M.SX_Column(K) -- a round pillar with posters
	K:size(5, 5, 13)
	L(K, "trim", "#20344f")
	cyl(K, "#20344f", 0, 0, 0, 2.1, 1, 12)
	cyl(K, "#e6dfcf", 0, 1, 0, 1.8, 8, 12)
	cyl(K, "#20344f", 0, 9, 0, 2.3, 0.6, 12)
	cyl(K, "#2f5d8a", 0, 9.6, 0, 2.2, 1.8, 12, { r2 = 0.6 })
	cyl(K, "#e8c46a", 0, 11.4, 0, 0.5, 1, 8, { r2 = 0.05 })
	for i = 0, 5 do
		at(K, 0, 0, 0, 0, i * 60, 0, function()
			local c = ({ "#d8392f", "#ffd23e", "#7b52e0", "#23b3a3", "#f0709c", "#23262e" })[i + 1]
			bx(K, c, 0, 2, -1.8, 1.7, 5.6, 0.14)
			bx(K, "#fbf3dd", 0, 2.5, -1.9, 1.2, 0.5, 0.06)
			bx(K, "#fbf3dd", 0, 3.2, -1.9, 0.8, 0.25, 0.06)
			cyl(K, ({ "#ffd23e", "#d8392f", "#ff9ec2", "#fbf3dd", "#ffd23e", "#3ce0ff" })[i + 1], 0, 4.6, -1.8, 0.55, 1.6, 6, { r2 = 0.2 })
		end)
	end
end
function M.SX_Totem(K) -- a city information screen
	K:size(4, 3, 11)
	L(K, "trim", "#1b1e29")
	bx(K, "#3a4056", 0, 0, 0, 3.8, 0.4, 2.2)
	bx(K, "#1b1e29", 0, 0.4, 0, 3, 9.6, 0.9)
	bx(K, "#3a4056", 0, 10, 0, 3.4, 0.5, 1.2)
	L(K, "neon", "#3ce0ff")
	for _, s in { -1, 1 } do
		bx(K, if s < 0 then "#2aa7d6" else "#c43d9c", 0, 3, s * 0.5, 2.4, 6, 0.1)
		bx(K, "#ffffff", 0, 7.6, s * 0.58, 1.6, 0.4, 0.06)
		bx(K, "#ffe14d", -0.3, 5.2, s * 0.58, 1.2, 1.2, 0.06)
		bx(K, "#ffffff", 0, 3.8, s * 0.58, 1.8, 0.2, 0.06)
	end
	bx(K, "#ff4fd8", 0, 10.5, 0, 3.4, 0.16, 1.2)
end
function M.SX_Hedge(K)
	K:size(12, 4, 5)
	L(K, "trim", "#c6c2b8")
	bx(K, "#c6c2b8", 0, 0, 0, 12, 1.6, 3.6)
	bx(K, "#a8a399", 0, 1.6, 0, 12.3, 0.3, 3.9)
	for i = 0, 3 do
		K:color(if i % 2 == 0 then "#3f8a45" else "#54a352")
		K:blob(-4.3 + i * 2.9, 2.9, 0, 1.9, 1.6, 1.6, 31 + i, 0.1)
	end
	for i = 0, 6 do
		K:color(({ "#e2453a", "#ffd23e", "#f0709c", "#fbf3dd" })[i % 4 + 1])
		K:cyl(-5 + i * 1.65, 2.2, -1.5 + i % 2 * 0.3, 0.45, 0.8, 5, { r2 = 0.1 })
	end
end
function M.SX_TreeLights(K) -- a plaza tree with a round bench and strings of lights
	K:size(12, 12, 22)
	L(K, "trim", "#8a5a38")
	cyl(K, "#8a5a38", 0, 0, 0, 0.9, 9, 7, { r2 = 0.6 })
	cyl(K, "#c6c2b8", 0, 0, 0, 2.6, 1.4, 8, { top = "#4b3323" })
	cyl(K, "#a9744a", 0, 1.4, 0, 4, 0.35, 8)
	for i = 0, 3 do
		local a = i * pi / 2 + 0.6
		bx(K, "#30343b", cos(a) * 3.4, 0, sin(a) * 3.4, 0.4, 1.4, 0.4)
	end
	for i, b in { { 0, 13, 0, 5.6, 4.2 }, { 3, 10.6, 1.6, 3.6, 2.8 }, { -2.8, 11, -1.8, 3.8, 2.8 }, { 0.6, 16.6, 0.4, 3.6, 2.8 } } do
		K:color(({ "#4c9a4a", "#5bab55", "#458f45", "#6cba60" })[i])
		K:blob(b[1], b[2], b[3], b[4], b[5], b[4], 40 + i, 0.1)
	end
	L(K, "night", "#ffe2ae")
	for i = 0, 17 do
		local a = i * 1.1
		local r = 5.4 - (i % 5) * 0.25
		K:cyl(cos(a) * r, 9.4 + i * 0.42, sin(a) * r, 0.22, 0.4, 4, { bottom = true })
	end
end
function M.SX_Crates(K)
	K:size(8, 5, 5)
	L(K, "trim", "#c9a06a")
	for _, c in { { -2, 0, 0, 2.6 }, { 0.6, 0, 0.3, 2.2 }, { -1.2, 2.6, 0.1, 2 }, { 2.8, 0, -0.2, 1.7 } } do
		bx(K, "#c9a06a", c[1], c[2], c[3], c[4], c[4], c[4], { yaw = c[1] * 9 })
		bx(K, "#8a6a42", c[1], c[2] + c[4] * 0.4, c[3], c[4] + 0.08, 0.24, c[4] + 0.08, { yaw = c[1] * 9 })
	end
	for i = 0, 2 do
		K:color("#2e3138")
		K:blob(-3.4 + i * 0.6 + i * 2.2, 0.8, -1.8, 1, 0.9, 0.9, 60 + i, 0.16)
	end
end
function M.SX_Roadwork(K)
	K:size(12, 7, 6)
	L(K, "trim", "#ff7a3c")
	for i = -1, 1 do
		at(K, i * 4, 0, -2.4, 0, i * 8, 0, function()
			for k = 0, 4 do
				bx(K, if k % 2 == 0 then "#ff7a3c" else "#fbf3dd", -1.44 + k * 0.72, 2.2, 0, 0.72, 0.9, 0.2)
			end
			bx(K, "#8d949c", -1.4, 0, 0, 0.2, 3.1, 1.2)
			bx(K, "#8d949c", 1.4, 0, 0, 0.2, 3.1, 1.2)
			cyl(K, "#ffd23e", 1.4, 3.1, 0, 0.3, 0.5, 6)
		end)
	end
	for i, x in { -4.6, 0.4, 4.8 } do
		bx(K, "#26282c", x, 0, 0.4 + i % 2, 1.3, 0.16, 1.3)
		cyl(K, "#ff7a3c", x, 0.16, 0.4 + i % 2, 0.5, 1.9, 8, { r2 = 0.12 })
		cyl(K, "#fbf3dd", x, 0.8, 0.4 + i % 2, 0.42, 0.4, 8, { r2 = 0.33 })
	end
	K:color("#a8875c")
	K:blob(1.8, 0.4, 2, 2.6, 1.6, 1.4, 71, 0.16)
	bx(K, "#8d949c", -2, 0, 2.2, 3, 0.8, 1.2)
end
function M.SX_Charger(K)
	K:size(5, 4, 8)
	L(K, "trim", "#f3f0e8")
	bx(K, "#c6c2b8", 0, 0, 0, 4.4, 0.4, 2.6)
	bx(K, "#f3f0e8", 0, 0.4, 0, 2.2, 5.6, 1.4, { taper = { 0.9, 0.9 } })
	bx(K, "#23262e", 0, 3.4, -0.72, 1.5, 1.6, 0.1)
	at(K, 1.2, 3, -0.4, 0, 0, 14, function()
		bx(K, "#23262e", 0, 0, 0, 0.3, 1.4, 0.4)
		bx(K, "#23262e", 0.2, -2.4, 0, 0.16, 2.6, 0.16)
	end)
	L(K, "neon", "#5cff9a")
	bx(K, "#3cd67a", 0, 3.9, -0.8, 0.9, 0.7, 0.06)
	bx(K, "#3cd67a", 0, 6.1, 0, 2, 0.18, 1.3)
end
function M.SX_Photobooth(K)
	K:size(7, 6, 9)
	L(K, "trim", "#d8392f")
	bx(K, "#d8392f", 0, 0, 0, 6, 7.4, 4)
	bx(K, "#23262e", 1.2, 0.8, -2.05, 2.8, 5.6, 0.14)
	for i = 0, 3 do
		bx(K, if i % 2 == 0 then "#5b2fd0" else "#7b52e0", 0.2 + i * 0.68, 2.2, -2.2, 0.66, 4, 0.16)
	end
	for i = 0, 3 do
		bx(K, "#fbf3dd", -1.9, 1.4 + i * 1.3, -2.1, 1.3, 1.1, 0.1)
		cyl(K, "#e8c8a0", -1.9, 1.7 + i * 1.3, -2.15, 0.26, 0.4, 6)
	end
	L(K, "neon", "#ffe14d")
	bx(K, "#e8b93c", 0, 7.4, -1.2, 6.2, 1.3, 1.8)
	bx(K, "#ffffff", 0, 7.8, -2.14, 4.6, 0.5, 0.08)
end
function M.SX_Flowercart(K)
	K:size(8, 5, 8)
	L(K, "trim", "#3f9b7a")
	bx(K, "#3f9b7a", 0, 1.4, 0, 6, 0.8, 3)
	for _, x in { -2.4, 2.4 } do
		at(K, x, 1.2, -1.6, 0, 90, 0, function()
			K:color("#f3e3bd")
			K:wheel(0, 0, 0, 1.2, 0.2, 10)
		end)
		bx(K, "#f3e3bd", x * 1.15, 2.2, 1.2, 0.2, 4.8, 0.2)
	end
	for i = 0, 5 do
		at(K, -2.5 + i, 7.2, 1.2, 14, 0, 0, function()
			bx(K, if i % 2 == 0 then "#f0709c" else "#fbf3dd", 0, 0, -1.8, 1, 0.16, 3.8)
		end)
	end
	for i = 0, 14 do
		K:color(({ "#e2453a", "#ffd23e", "#f0709c", "#8a55d8", "#ff9b45", "#fbf3dd" })[i % 6 + 1])
		K:blob(-2.4 + i % 5 * 1.2, 2.7 + i // 5 * 0.45, -0.9 + i // 5 * 0.95, 0.6, 0.55, 0.55, 80 + i, 0.1)
	end
end
function M.SX_Hotdog(K)
	K:size(7, 6, 9)
	L(K, "trim", "#c4cad0")
	bx(K, "#c4cad0", 0, 1.2, 0, 4.6, 2.6, 2.4)
	bx(K, "#d8392f", 0, 2, -1.25, 4.2, 1.2, 0.1)
	at(K, 0, 4.2, 0, 0, 90, 90, function()
		K:color("#e8a850")
		K:wheel(0, 0, -0.2, 0.001, 0.001, 3)
	end)
	K:color("#e8a850")
	K:wheel(0, 4.2, 0, 0.55, 2.6, 8)
	K:color("#c8382c")
	K:wheel(0, 4.6, -0.1, 0.36, 3.2, 8)
	bx(K, "#ffd23e", 0, 4.9, -0.1, 2.6, 0.14, 0.14)
	for _, x in { -1.6, 1.6 } do
		K:color("#26282c")
		K:wheel(x * 1.5, 0.9, 0, 0.9, 0.3, 10)
	end
	cyl(K, "#30343b", 1.7, 3.8, 0.8, 0.1, 4, 6)
	for i = 0, 7 do
		local a, b = i / 8 * pi * 2, (i + 1) / 8 * pi * 2
		local top = V(1.7, 8.6, 0.8)
		local p, q = V(1.7 + cos(a) * 3, 7.4, 0.8 + sin(a) * 3), V(1.7 + cos(b) * 3, 7.4, 0.8 + sin(b) * 3)
		K:tri(q, p, top, if i % 2 == 0 then "#ffd23e" else "#d8392f")
		K:tri(p, q, top, "#9a2a22")
	end
end

local Street = { List = {} }
for name in M do
	table.insert(Street.List, name)
end
table.sort(Street.List)
function Street.build(name, MK)
	local K = MK.new(name)
	K.collide = { trim = "hull" }
	M[name](K)
	return K
end
return Street
