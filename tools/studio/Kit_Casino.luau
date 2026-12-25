-- Kit_Casino: the inside of the Golden Tern, its tables and machines, the jewelers' shopfront and the casino fountain.
-- CS_Hall is drawn in the building's own space (x -90..90, z -60..60, street at -Z).
--   local T = require(...Kit_Casino:Clone())(I, Parts)   I = KitInterior, Parts = Kit_Vaults(I).parts
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi

return function(I, P)
	local box, hang, solid, neon, glass, cyl = I.box, I.hang, I.solid, I.neon, I.glass, I.cyl
	local face, tri = P.face, P.tri
	local T = {}
	local FELT, RED, BLACK = "#1d7a4d", "#c4242f", "#17181c"
	local CHIPS = { "#c4242f", "#1f4fb0", "#17181c", "#2f9a5a", "#e9b93a", "#f2f0ea" }

	local function chips(K, x, y, z, high, c)
		for i = 0, high - 1 do
			cyl(K, if i % 4 == 3 then "#f2f0ea" else CHIPS[c], x, y + i * 0.09, z, 0.2, 0.085, 10)
		end
	end
	P.chips = chips
	local function card(K, x, y, z, yaw, red)
		K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
			box(K, "#f7f5ef", 0, 0, 0, 0.42, 0.015, 0.6)
			box(K, if red then RED else BLACK, 0, 0.015, 0, 0.14, 0.004, 0.16)
			box(K, if red then RED else BLACK, -0.14, 0.015, -0.22, 0.06, 0.004, 0.08)
		end)
	end

	-- the bird of the house, wings up; about 9 wide at s = 1
	function T.tern(K, x, y, z, yaw, s, col)
		local g1, g2 = col or I.GOLD, I.GOLD2
		K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
			K:layer("deco"):color(g1):blob(0, 0, 0, 0.7 * s, 0.62 * s, 2 * s, 2, 0)
			K:color(g2):blob(0, 0.42 * s, -1.9 * s, 0.46 * s, 0.42 * s, 0.6 * s, 3, 0)
			K:at(CF(0, 0.4 * s, -2.3 * s) * ANG(rad(-96), 0, 0), function()
				cyl(K, I.GOLD3, 0, 0, 0, 0.14 * s, 1.1 * s, 6, { r2 = 0.01 })
			end)
			for _, q in { -1, 1 } do
				local A, B = V(q * 0.4 * s, 0.3 * s, -0.8 * s), V(q * 0.4 * s, 0.3 * s, 0.9 * s)
				local C, D = V(q * 2.6 * s, 2.1 * s, -1.2 * s), V(q * 2.5 * s, 1.9 * s, 0.9 * s)
				local E = V(q * 5.2 * s, 3 * s, 1.4 * s)
				for _, up in { 1, -1 } do
					K:color(if up > 0 then g2 else g1)
					face(K, A, B, D, C, V(0, up, 0))
					K:color(if up > 0 then I.GOLD3 else g1)
					tri(K, C, D, E, V(0, up, 0))
				end
				for _, up in { 1, -1 } do -- the forked tail
					K:color(g2)
					tri(K, V(0, 0.1 * s, 1.5 * s), V(q * 0.6 * s, 0.1 * s, 1.6 * s), V(q * 1 * s, 0.2 * s, 4.1 * s), V(0, up, 0))
				end
			end
		end)
	end

	-- slot machines, 2.8 wide, 7.4 high, looking to -z
	local STYLE = {
		{ "#b3202f", "#ffcf4a", "#ff4a5e", "777" },
		{ "#1c3f9a", "#8fe3ff", "#39c4ff", "WILD REEF" },
		{ "#5b2a8a", "#ffb3f0", "#ff5ad0", "LUCKY 8" },
		{ "#0e6b52", "#f6e27a", "#4dffb0", "GOLD RUSH" },
	}
	for i, q in STYLE do
		T["CS_Slot" .. i] = function(MK)
			local K = I.begin(MK, "CS_Slot" .. i)
			K:size(2.8, 3, 8)
			solid(K, BLACK, 0, 0, 0.4, 2.6, 0.4, 2)
			solid(K, q[1], 0, 0.4, 0.4, 2.8, 2, 2.2)
			box(K, BLACK, 0, 0.8, -0.72, 2.2, 1.2, 0.08)
			neon(K, q[3], 0, 1.7, -0.78, 1.9, 0.08, 0.04)
			hang(K, "#2b2d36", 0, 2.4, -0.2, 2.8, 0.25, 2.8, "solid") -- the console
			for b = 0, 4 do
				cyl(K, if b == 4 then "#e23b3b" else I.GOLD2, -1 + b * 0.5, 2.65, -1.2, 0.17, 0.08, 10)
			end
			solid(K, q[1], 0, 2.65, 0.6, 2.8, 3.1, 1.8)
			box(K, I.GOLD, 0, 2.9, -0.34, 2.5, 2.5, 0.1)
			box(K, BLACK, 0, 3, -0.38, 2.3, 2.3, 0.1)
			for r = -1, 1 do -- the reels
				neon(K, "#fff8ea", r * 0.74, 3.35, -0.42, 0.66, 1.6, 0.08)
				for y = 0, 2 do
					local c = ({ "#d3123a", "#e9a400", "#2f9a5a", "#7a2fb0" })[(r + y + i) % 4 + 1]
					K:at(CF(r * 0.74, 3.62 + y * 0.52, -0.48) * ANG(rad(-90), 0, 0), function()
						cyl(K, c, 0, 0, 0, 0.17, 0.05, if y == 1 then 4 else 9)
					end)
				end
			end
			box(K, "#ff3b3b", 0, 4.12, -0.5, 2.3, 0.04, 0.03)
			hang(K, BLACK, 0, 5.75, 0.5, 2.8, 1.5, 1.6)
			neon(K, q[3], 0, 5.75, -0.33, 2.8, 0.08, 0.06)
			neon(K, q[3], 0, 7.15, -0.33, 2.8, 0.08, 0.06)
			K:sign(q[4], 0, 6.5, -0.34, 2.5, 1.1, "f", { ink = q[2], glow = true, font = "Bangers" })
			cyl(K, q[1], 0, 7.25, 0.4, 0.5, 0.3, 16)
			neon(K, q[2], 0, 7.55, 0.4, 0.5, 0.3, 0.5)
			cyl(K, I.STEEL2, 1.55, 3.4, 0.2, 0.09, 1.5, 8) -- the arm
			K:layer("deco"):color("#e23b3b"):blob(1.55, 5, 0.2, 0.22, 0.22, 0.22, 1, 0)
			I.stool(K, 0, 0, -3.4, I.WINE)
			return K
		end
	end

	local function legs(K, col, w, d, h)
		for _, a in { -1, 1 } do
			solid(K, col, a * w, 0, 0, 1.4, h, d)
			box(K, I.GOLD, a * w, 0.2, 0, 1.5, 0.2, d + 0.1)
		end
	end
	local function padded(K, outline, y, col)
		K:layer("deco"):color(col):prism(outline, y, y + 0.35, { bottom = true })
	end
	function T.CS_Roulette(MK)
		local K = I.begin(MK, "CS_Roulette")
		K:size(15, 8, 5)
		legs(K, I.WALNUT, 4.6, 4, 2.9)
		solid(K, I.WALNUT, 0, 2.7, 0, 15, 0.5, 6.6, { bottom = true })
		box(K, I.OAK, 0, 3.2, 0, 15.2, 0.24, 6.8)
		box(K, FELT, 0, 3.3, 0, 14.4, 0.16, 6)
		-- the layout: 12 x 3 numbers
		for a = 0, 11 do
			for b = 0, 2 do
				box(K, if (a * 5 + b * 3) % 7 % 2 == 0 then RED else BLACK, -1.6 + a * 0.72, 3.46, -1.1 + b * 0.86, 0.66, 0.012, 0.8)
				box(K, "#f7f5ef", -1.6 + a * 0.72, 3.47, -1.1 + b * 0.86, 0.12, 0.008, 0.22)
			end
		end
		for a = 0, 2 do
			box(K, "#e9e2c8", 0.8 + (a - 1) * 2.9, 3.46, 1.5, 2.8, 0.01, 0.06)
			box(K, "#e9e2c8", 0.8 + (a - 1) * 2.9, 3.46, 2.4, 2.8, 0.01, 0.06)
		end
		box(K, "#2f9a5a", -2.4, 3.46, -0.25, 0.7, 0.012, 2.5)
		-- the wheel
		K:at(CF(-5.2, 3.3, 0), function()
			cyl(K, I.OAK, 0, 0, 0, 2.6, 0.75, 40, { r2 = 2.7 })
			I.hoop(K, I.WALNUT, 0, 0.75, 0, 2.55, 0.3, 0.18, 40)
			for i = 0, 36 do
				local a, b = i / 37 * 2 * pi, (i + 1) / 37 * 2 * pi
				K:layer("deco"):color(if i == 0 then "#2f9a5a" elseif i % 2 == 0 then RED else BLACK)
				face(K, V(cos(a) * 2.35, 0.82, sin(a) * 2.35), V(cos(b) * 2.35, 0.82, sin(b) * 2.35), V(cos(b) * 1.6, 0.78, sin(b) * 1.6), V(cos(a) * 1.6, 0.78, sin(a) * 1.6), V(0, 1, 0))
			end
			I.hoop(K, I.GOLD, 0, 0.78, 0, 1.56, 0.1, 0.1, 37)
			cyl(K, I.OAK, 0, 0.76, 0, 1.5, 0.25, 30, { r2 = 0.5 })
			cyl(K, I.GOLD, 0, 1, 0, 0.2, 0.6, 12, { r2 = 0.12 })
			for i = 0, 3 do
				K:at(CF(0, 1.5, 0) * ANG(0, rad(i * 90), 0), function()
					box(K, I.GOLD2, 0, 0, 0.4, 0.08, 0.08, 0.8)
				end)
			end
			K:layer("deco"):color("#ffffff"):blob(1.9, 0.9, 0.3, 0.09, 0.09, 0.09, 1, 0)
		end)
		for i, p in { { -1.4, -0.9, 4, 1 }, { 0.8, 0, 6, 2 }, { 2.9, -1, 3, 5 }, { 4.4, 0.7, 7, 1 }, { 1.6, 1.9, 5, 4 }, { 5.6, -1.6, 8, 3 }, { -2.6, 2.2, 9, 5 }, { -2, 2.4, 6, 2 } } do
			chips(K, p[1], 3.47, p[2], p[3], p[4])
			_ = i
		end
		for i = 0, 3 do
			I.stool(K, -1.6 + i * 2.6, 0, -5, I.WINE)
		end
		return K
	end
	local function half(r, n, back)
		local o = {}
		for i = 0, n do
			local a = pi + i / n * pi
			o[#o + 1] = { cos(a) * r, sin(a) * r * 0.86 }
		end
		o[#o + 1] = { r, back }
		o[#o + 1] = { -r, back }
		return o
	end
	function T.CS_Blackjack(MK)
		local K = I.begin(MK, "CS_Blackjack")
		K:size(12, 8, 5)
		cyl(K, I.WALNUT, 0, 0, -0.6, 1.6, 2.8, 20, { r2 = 1.1 })
		cyl(K, I.GOLD, 0, 0.1, -0.6, 1.8, 0.24, 20)
		K:layer("solid"):color(I.WALNUT):prism(half(5.4, 18, 1.2), 2.7, 3.2, { bottom = true })
		padded(K, half(5.7, 18, 1.3), 3.05, "#4a1a22")
		K:layer("deco"):color("#1c5f8a"):prism(half(5.1, 18, 0.9), 3.4, 3.44, {})
		K:sign("BLACKJACK PAYS 3 TO 2", 0, 3.47, -1.1, 6, 0.7, "f", { ink = "#ffe6a8", font = "Garamond" })
		box(K, BLACK, 0, 3.44, 0.7, 3.6, 0.2, 0.7) -- the dealer's rack
		for i = 0, 7 do
			box(K, CHIPS[i % 6 + 1], -1.5 + i * 0.43, 3.6, 0.7, 0.36, 0.12, 0.6)
		end
		box(K, RED, 3.4, 3.44, 0.4, 0.8, 0.5, 1)
		for i = 0, 4 do
			local a = rad(200 + i * 35)
			local x, z = cos(a), sin(a) * 0.86
			I.hoop(K, "#ffe6a8", x * 3.9, 3.445, z * 3.9, 0.42, 0.05, 0.01, 18)
			card(K, x * 3.1 - 0.1, 3.45, z * 3.1, -90 - math.deg(a) + 8, i % 2 == 0)
			card(K, x * 3.1 + 0.2, 3.465, z * 3.1, -90 - math.deg(a) - 6, i % 2 == 1)
			chips(K, x * 3.9, 3.45, z * 3.9, 3 + i % 3 * 2, i % 5 + 1)
			chips(K, x * 4.6 + 0.4, 3.45, z * 4.6, 6 - i % 3, (i + 2) % 5 + 1)
			I.stool(K, x * 7.6, 0, z * 7.6, I.GREEN)
		end
		card(K, -0.3, 3.45, 0, 0, true)
		card(K, 0.3, 3.45, 0, 4, false)
		return K
	end
	function T.CS_Craps(MK)
		local K = I.begin(MK, "CS_Craps")
		K:size(16, 8, 5)
		legs(K, I.WALNUT, 5, 4.6, 2.7)
		solid(K, I.WALNUT, 0, 2.5, 0, 15.6, 0.4, 7, { bottom = true })
		box(K, FELT, 0, 2.9, 0, 15, 0.04, 6.4)
		for _, s in { -1, 1 } do
			solid(K, I.WALNUT, 0, 2.9, s * 3.4, 15.6, 1.3, 0.4)
			solid(K, I.WALNUT, s * 7.6, 2.9, 0, 0.4, 1.3, 7)
			box(K, "#2f9a5a", 0, 3, s * 3.18, 14.8, 1.1, 0.06)
			box(K, "#2f9a5a", s * 7.38, 3, 0, 0.06, 1.1, 6.4)
			box(K, "#4a1a22", 0, 4.2, s * 3.4, 16, 0.3, 0.8)
			box(K, "#4a1a22", s * 7.6, 4.2, 0, 0.8, 0.3, 7.4)
			-- the layout, mirrored on both ends
			for i = 0, 5 do
				box(K, "#f7f5ef", s * (1.8 + i * 0.86), 2.945, -2, 0.78, 0.006, 1.1)
				box(K, FELT, s * (1.8 + i * 0.86), 2.952, -2, 0.7, 0.004, 1.02)
				box(K, RED, s * (1.8 + i * 0.86), 2.958, -2, 0.24, 0.004, 0.5)
			end
			box(K, "#f7f5ef", s * 4, 2.945, -0.7, 5.4, 0.006, 0.08)
			box(K, RED, s * 4, 2.945, 0, 5, 0.006, 0.8)
			box(K, "#f7f5ef", s * 4, 2.945, 1.2, 5.4, 0.006, 0.9)
			box(K, FELT, s * 4, 2.952, 1.2, 5.3, 0.004, 0.8)
			chips(K, s * 3, 2.95, -2, 4, 1)
			chips(K, s * 5.4, 2.95, 0, 6, 5)
			chips(K, s * 4.4, 2.95, 1.2, 3, 2)
			for i = 0, 3 do
				chips(K, s * (3 + i * 1.1), 4.5, s * 3.4, 4 + i % 3, i % 6 + 1)
			end
		end
		for i = 0, 1 do
			K:at(CF(-0.5 + i * 0.7, 2.94, 0.5 - i * 0.5) * ANG(0, 0.5 + i, 0), function()
				box(K, "#e23b3b", 0, 0, 0, 0.34, 0.34, 0.34)
				box(K, "#ffffff", 0, 0.34, 0, 0.09, 0.006, 0.09)
				box(K, "#ffffff", 0, 0.12, -0.172, 0.09, 0.09, 0.01)
			end)
		end
		return K
	end
	function T.CS_Wheel(MK)
		local K = I.begin(MK, "CS_Wheel")
		K:size(11, 4, 14)
		solid(K, I.WINE, 0, 0, 0, 9, 1, 3.6)
		box(K, I.GOLD, 0, 0.9, 0, 9.3, 0.24, 3.9)
		solid(K, I.DARK, 0, 1, 0.8, 1.6, 6.6, 1)
		K:at(CF(0, 7.6, 0) * ANG(rad(-90), 0, 0), function()
			cyl(K, I.GOLD, 0, -0.1, 0, 5.3, 0.5, 48, { bottom = true })
			for i = 0, 19 do
				local a, b = i / 20 * 2 * pi, (i + 1) / 20 * 2 * pi
				local c = ({ "#c4242f", "#e9b93a", "#1f4fb0", "#2f9a5a", "#7a2fb0" })[i % 5 + 1]
				K:layer("deco"):color(if i == 0 then "#ffffff" else c)
				for k = 0, 1 do
					local p, q = a + (b - a) * k / 2, a + (b - a) * (k + 1) / 2
					tri(K, V(0, 0.42, 0), V(cos(p) * 4.8, 0.42, sin(p) * 4.8), V(cos(q) * 4.8, 0.42, sin(q) * 4.8), V(0, 1, 0))
				end
				K:at(CF(cos(a) * 5.05, 0.4, sin(a) * 5.05), function()
					cyl(K, "#fff2c4", 0, 0, 0, 0.16, 0.16, 8, { layer = "neon" })
				end)
				K:at(ANG(0, -(a + b) / 2, 0), function()
					box(K, "#fff6dc", 3.9, 0.42, 0, 1, 0.02, 0.34)
					box(K, "#fff6dc", 2.6, 0.42, 0, 0.5, 0.02, 0.2)
				end)
			end
			cyl(K, I.GOLD, 0, 0.42, 0, 1, 0.3, 24)
			cyl(K, I.GOLD2, 0, 0.72, 0, 0.5, 0.3, 20, { r2 = 0.3 })
		end)
		K:layer("deco"):color("#e23b3b")
		for _, d in { 1, -1 } do
			tri(K, V(-0.5, 13.4, -0.7), V(0.5, 13.4, -0.7), V(0, 12, -0.7), V(0, 0, d))
		end
		return K
	end
	-- what is taken from the cage: a tray of chips and some notes, 2 x 1 x 1.4 round the origin's top
	for i = 1, 3 do
		T["CS_Till" .. i] = function(MK)
			local K = I.begin(MK, "CS_Till" .. i)
			K:size(2.4, 1.6, 1)
			box(K, BLACK, 0, 0, 0, 2.3, 0.14, 1.4)
			box(K, I.GOLD, 0, 0.14, 0.68, 2.3, 0.1, 0.05)
			box(K, I.GOLD, 0, 0.14, -0.68, 2.3, 0.1, 0.05)
			for a = 0, 3 do
				for b = 0, 1 do
					if i == 2 and a > 1 then
						continue
					end
					chips(K, -0.8 + a * 0.52, 0.14, -0.3 + b * 0.55, 5 + (a * 3 + b + i) % 6, (a + b * 2 + i) % 6 + 1)
				end
			end
			if i == 2 then
				P.bills(K, 0.62, 0.14, 0, 1, 2, 4, 5)
			end
			return K
		end
	end
	function T.CS_Card(MK)
		local K = I.begin(MK, "CS_Card")
		K:size(1.6, 1, 0.3)
		box(K, "#1f2836", 0, 0, 0, 1.5, 0.05, 1)
		box(K, "#e9b93a", 0, 0.05, 0, 1.1, 0.04, 0.7)
		box(K, "#1c3f9a", 0, 0.09, 0.2, 1.1, 0.006, 0.16)
		box(K, "#f7f5ef", -0.3, 0.09, -0.1, 0.32, 0.008, 0.36)
		return K
	end
	local function hatchFrame(K)
		for _, s in { -1, 1 } do
			box(K, "#39465a", s * 5, 0, 0, 1, 11.8, 2.4)
			box(K, I.GOLD, s * 4.7, 0, -1.24, 0.3, 11.4, 0.1)
		end
		hang(K, "#39465a", 0, 11, 0, 11, 0.9, 2.4)
		hang(K, I.GOLD, 0, 11, -1.24, 9.6, 0.3, 0.1)
	end
	local function hatchLeaf(K) -- hinge at x = 0, leaf towards -x, looks to -z
		box(K, "#7f8b9c", -4.5, 0.05, 0, 8.9, 10.9, 1.1)
		box(K, "#94a0b1", -4.5, 0.5, -0.6, 8, 10, 0.12)
		box(K, "#6d798c", -4.5, 0.9, -0.66, 7.2, 9.2, 0.12)
		for _, a in { -1, 1 } do
			for i = 0, 4 do
				K:at(CF(-4.5 + a * 3.8, 1.2 + i * 2.1, -0.66) * ANG(rad(-90), 0, 0), function()
					cyl(K, "#cfd7e2", 0, 0, 0, 0.2, 0.14, 10)
				end)
			end
		end
		K:at(CF(-4.5, 5.6, -0.7) * ANG(rad(-90), 0, 0), function()
			cyl(K, I.GOLD, 0, 0, 0, 0.5, 0.8, 16)
			I.hoop(K, "#cfd7e2", 0, 0.6, 0, 1.6, 0.2, 0.2, 30)
			for i = 0, 2 do
				K:at(CF(0, 0.6, 0) * ANG(0, rad(i * 60), 0), function()
					box(K, "#cfd7e2", 0, 0, 0, 0.2, 0.2, 4)
				end)
			end
		end)
		for i = 0, 3 do
			box(K, I.GOLD, -9.1, 1.6 + i * 2.5, 0, 0.5, 0.5, 0.5)
		end
	end
	function T.CS_Door(MK)
		local K = I.begin(MK, "CS_Door")
		K:size(11, 3, 12)
		hatchFrame(K)
		K:at(CF(4.5, 0, -0.2), function()
			hatchLeaf(K)
		end)
		return K
	end
	function T.CS_DoorOpen(MK)
		local K = I.begin(MK, "CS_DoorOpen")
		K:size(11, 12, 12)
		hatchFrame(K)
		K:at(CF(4.7, 0, -1.2) * ANG(0, rad(-98), 0), function()
			hatchLeaf(K)
		end)
		return K
	end
	-- the podium for the car that can be won: 0.9 high, r 9.5
	function T.CS_Podium(MK)
		local K = I.begin(MK, "CS_Podium")
		K:size(20, 20, 2)
		K:layer("solid"):color(BLACK):cyl(0, 0, 0, 9.6, 0.4, 48)
		K:layer("solid"):color("#e8ebf0"):cyl(0, 0.4, 0, 9, 0.5, 48)
		I.hoop(K, "#ff4fc3", 0, 0.42, 0, 9.4, 0.24, 0.16, 48, "neon")
		I.hoop(K, "#36d6ff", 0, 0.9, 0, 8.4, 0.2, 0.04, 48, "neon")
		I.flat(K, "#2a2d38", 0, 0.92, 0, 0, 8, 48)
		for i = 0, 11 do
			K:at(CF(0, 0.93, 0) * ANG(0, rad(i * 30), 0), function()
				box(K, "#3a3e4c", 0, 0, 5.6, 0.2, 0.01, 4)
			end)
		end
		for i = 0, 5 do
			local a = rad(i * 60 + 30)
			cyl(K, I.GOLD, cos(a) * 11.4, 0, sin(a) * 11.4, 0.6, 0.12, 16)
			cyl(K, I.GOLD, cos(a) * 11.4, 0.1, sin(a) * 11.4, 0.1, 3, 8)
			K:layer("deco"):color(I.GOLD2):blob(cos(a) * 11.4, 3.2, sin(a) * 11.4, 0.2, 0.2, 0.2, 1, 0)
			local b = rad(i * 60 + 90)
			if i ~= 3 then
				for k = 0, 7 do
					local t, u = k / 8, (k + 1) / 8
					local function rope(q)
						return V(cos(a) * (1 - q) + cos(b) * q, 0, sin(a) * (1 - q) + sin(b) * q) * 11.4 + V(0, 2.9 - 4 * q * (1 - q) * 0.8, 0)
					end
					local p, r = rope(t), rope(u)
					K:at(CFrame.lookAt((p + r) / 2, r), function()
						box(K, I.WINE, 0, -0.09, 0, 0.18, 0.18, (r - p).Magnitude + 0.06)
					end)
				end
			end
		end
		return K
	end

	function T.CS_Hall(MK)
		local K = I.begin(MK, "CS_Hall")
		K:size(180, 120, 28)
		local H = 28
		-- carpet of fans and diamonds
		for a = 0, 21 do
			for b = 0, 8 do
				local x, z = -84.8 + a * 8.08, -55.2 + b * 8.1
				box(K, if (a + b) % 2 == 0 then "#5a1530" else "#4c1029", x, 0.16, z, 8.08, 0.02, 8.1)
				K:layer("deco"):color(if (a + b) % 2 == 0 then "#c8973a" else "#1c3f7a")
				local q = V(x, 0.2, z)
				face(K, q + V(0, 0, -3.4), q + V(3.4, 0, 0), q + V(0, 0, 3.4), q + V(-3.4, 0, 0), V(0, 1, 0))
				K:color(if (a + b) % 2 == 0 then "#5a1530" else "#0f274f")
				q += V(0, 0.02, 0)
				face(K, q + V(0, 0, -2.9), q + V(2.9, 0, 0), q + V(0, 0, 2.9), q + V(-2.9, 0, 0), V(0, 1, 0))
				K:color("#e0b85a")
				q += V(0, 0.02, 0)
				for k = -1, 1 do
					tri(K, q + V(0, 0, 1.4), q + V(k * 1.1 - 0.4, 0, -1.3), q + V(k * 1.1 + 0.4, 0, -1.3), V(0, 1, 0))
				end
			end
		end
		I.tiles(K, -17, 17, -59, -47, 0.24, 4, "#f0e8d8", "#1f2836", I.INK, I.GOLD)
		box(K, I.GOLD, 0, 0.2, -46.8, 34, 0.08, 0.4)
		for _, s in { -1, 1 } do
			box(K, I.GOLD, s * 17.2, 0.2, -53, 0.4, 0.08, 12.4)
		end
		local wall = { field = "#5a1530", dado = "#1a1420", back = "#e9dfcc", pilaster = "#e9dfcc", glow = "#ffc46b" }
		local function dress(l, n, holes, free, field)
			local o = table.clone(wall)
			o.n, o.holes, o.free, o.field = n, holes, free, field or wall.field
			I.wall(K, l, H, o)
		end
		for _, s in { -1, 1 } do
			K:at(CF(s * 89, 0, -22.4) * ANG(0, rad(90 * s), 0), function()
				dress(73.2, 6)
				for i = 0, 5 do
					if s > 0 and i > 2 or s < 0 and i < 3 then
						continue -- the bar on one side, the stage on the other
					end
					I.picture(K, -30.5 + i * 12.2, 8, -0.78, 7, 8, i % 6 + 1)
				end
			end)
			K:at(CF(s * 53, 0, -59) * ANG(0, pi, 0), function()
				dress(72, 6)
				for i = 0, 5 do
					I.sconce(K, -24 + i * 12, 9, -0.8)
				end
			end)
		end
		hang(K, "#e9dfcc", 0, 16, -58.8, 36, H - 16, 0.4)
		hang(K, I.GOLD, 0, 16, -58.4, 35, 0.6, 0.6)
		K:sign("GOOD LUCK", 0, 21.4, -58.5, 18, 3.4, "k", { ink = "#8a1a34", font = "Michroma" })
		-- towards the back rooms: vault left, cage middle, office right
		K:at(CF(0, 0, 14.2), function()
			dress(178, 15, { { -63.6, -52.4 }, { -20.6, 20.6 }, { 53, 63 } }, 12)
			for _, x in { 53.4, 62.6 } do
				box(K, I.GOLD, x, 0, -0.4, 0.8, 11.4, 2.4)
			end
			hang(K, I.GOLD, 58, 11, -0.4, 10, 0.7, 2.4)
			K:sign("MANAGER", 58, 12.7, -0.9, 7, 1.2, "f", { ink = "#8a1a34", font = "Michroma" })
			box(K, "#39465a", -51.5, 2.8, -0.5, 1.9, 2.8, 0.5)
			neon(K, "#5fe08a", -51.5, 4.8, -0.78, 1.2, 0.5, 0.06)
			for i = 0, 8 do
				box(K, "#cfd7e2", -51.9 + (i % 3) * 0.4, 3.2 + (i // 3) * 0.42, -0.78, 0.28, 0.28, 0.08)
			end
			-- the cage
			for _, s in { -1, 1 } do
				solid(K, I.GOLD, s * 20.4, 0, -0.6, 1.4, 12, 2.6)
				T.tern(K, s * 20.4, 13.4, -1, 0, 0.42)
			end
			hang(K, "#1a1420", 0, 11, -0.8, 42, 3.4, 2)
			hang(K, I.GOLD, 0, 11, -1.86, 42, 0.3, 0.16)
			hang(K, I.GOLD, 0, 14.1, -1.86, 42, 0.3, 0.16)
			K:sign("CASHIER", 0, 12.75, -1.86, 16, 2, "f", { ink = "#ffdf9a", glow = true, font = "Michroma" })
			for i = 0, 11 do
				for _, y in { 11.8, 13.6 } do
					local x = -19 + i * 3.45
					if math.abs(x) > 9 then
						K:layer("neon"):color("#ffd98a"):blob(x, y, -1.9, 0.18, 0.18, 0.18, 1, 0)
					end
				end
			end
			solid(K, I.WALNUT, 0, 0, -0.2, 40, 4, 3)
			for i = 0, 9 do
				box(K, "#5a1530", -18 + i * 4, 0.7, -1.76, 3.4, 2.6, 0.12)
				box(K, I.GOLD, -18 + i * 4, 1.9, -1.84, 1.6, 0.14, 0.08)
			end
			hang(K, "#1f2836", 0, 4, -0.2, 41, 0.4, 4, "solid")
			box(K, I.GOLD, 0, 4.02, -2.24, 41, 0.36, 0.1)
			for i = 0, 38 do
				local x = -19 + i
				if i % 8 < 1 or i % 8 > 5 or i > 37 then
					cyl(K, I.GOLD2, x, 4.4, 0.8, 0.1, 6.6, 8)
				else
					cyl(K, I.GOLD2, x, 6.6, 0.8, 0.08, 4.4, 6)
				end
			end
			hang(K, I.GOLD, 0, 6.5, 0.8, 39, 0.24, 0.3)
		end)
		-- columns with palms of gold
		for _, x in { -46, -20, 20, 46 } do
			for _, z in { -47, 5 } do
				if math.abs(x) > 30 or z < 0 then
					I.column(K, x, 0.15, z, H - 1.7, 1.5, { col = "#f0e6d2" })
				end
			end
		end
		I.coffers(K, -89, 89, -59, 14.2, H - 1.5, 12.2, { beam = "#2a1420", field = "#5a1530", glow = "#ffc46b", skip = function(x, z)
			return math.abs(z + 24) < 12 and (math.abs(x) < 14 or math.abs(math.abs(x) - 46) < 9)
		end })
		I.chandelier(K, 0, 15.5, H - 0.4, -22, 8, 3)
		I.hoop(K, "#ff4fc3", 0, H - 1.8, -22, 12.4, 0.4, 0.3, 56, "neon")
		I.hoop(K, "#36d6ff", 0, H - 1.7, -22, 11, 0.4, 0.3, 56, "neon")
		for _, x in { -46, 46 } do
			I.chandelier(K, x, 17, H - 0.4, -24, 5, 3)
			I.hoop(K, "#ff4fc3", x, H - 1.8, -24, 8, 0.36, 0.3, 44, "neon")
		end
		-- the bar, on the left
		K:at(CF(-88.2, 0.15, -4) * ANG(0, rad(-90), 0), function()
			I.backbar(K, 0, 0, 0, 24, 13)
			I.bar(K, 0, 0, -9.4, 24, "#5a1530")
			for i = 0, 7 do
				I.stool(K, -10.5 + i * 3, 0, -12.8, I.WINE)
			end
			K:sign("THE NEST", 0, 14.8, -1.6, 12, 2, "f", { ink = "#ff7ad9", glow = true, font = "Michroma" })
		end)
		-- the stage, on the right
		K:at(CF(88.4, 0.15, -4) * ANG(0, rad(90), 0), function()
			solid(K, I.WALNUT, 0, 0, -6.4, 28, 1.6, 12.8)
			box(K, I.GOLD, 0, 1.3, -12.86, 28.2, 0.3, 0.14)
			neon(K, "#ff4fc3", 0, 0.5, -12.86, 27.6, 0.12, 0.08)
			for i = 0, 41 do
				local x = -14 + i * 0.683
				box(K, if i % 2 == 0 then "#8f1d38" else "#6e132a", x, 1.6, -1.2 - (i % 2) * 0.34, 0.69, 13, 0.6)
			end
			for i = 0, 8 do
				hang(K, "#a8243f", -13.2 + i * 3.3, 13, -2.4, 3.2, 2.4 - (i % 2) * 0.5, 0.5)
			end
			hang(K, I.GOLD, 0, 15.2, -2.4, 30, 0.5, 1)
			K:sign("TONIGHT:  LOLA & THE LOW TIDES", 0, 17, -1.4, 20, 1.6, "f", { ink = "#ffdf9a", glow = true, font = "Michroma" })
			I.piano(K, 6.6, 1.6, -6.6, 30)
			cyl(K, BLACK, -4, 1.6, -9, 0.8, 0.1, 16)
			cyl(K, I.STEEL2, -4, 1.7, -9, 0.07, 3.9, 8)
			K:layer("deco"):color(BLACK):blob(-4, 5.8, -9.1, 0.2, 0.3, 0.2, 1, 0)
			for i = 0, 8 do
				K:layer("neon"):color("#ffe9b8"):blob(-12.8 + i * 3.2, 1.8, -12.5, 0.24, 0.2, 0.2, 1, 0)
			end
			for i, q in { { -9, -18.5 }, { 0, -20 }, { 9, -18.5 } } do -- tables before it
				I.roundTable(K, q[1], 0, q[2], 1.6, 2.6, I.WALNUT)
				I.tableLamp(K, q[1], 2.6, q[2], I.WINE)
				I.armchair(K, q[1] - 2.8, 0, q[2] - 1.6, 130, "#5a1530", I.GOLD2)
				I.armchair(K, q[1] + 2.8, 0, q[2] - 1.6, 230, "#5a1530", I.GOLD2)
				_ = i
			end
		end)
		for i, p in { { -20, -56 }, { 20, -56 }, { -86, -56 }, { 86, -56 }, { -24, 11 }, { 24, 11 }, { -66, 11 }, { 68, 11 } } do
			I.palm(K, p[1], 0.15, p[2], 9.5 + i % 2, if i % 2 == 0 then "#1a1420" else I.GOLD, i)
		end
		for _, q in { { -34, 0 }, { -52, 0 }, { 54, 0 } } do -- seats by the front wall
			I.sofa(K, q[1], 0.15, -55.6, 180, 3, "#1c3f7a", { throw = I.GOLD2 })
			I.roundTable(K, q[1], 0.15, -50.4, 1.5, 1.7, I.WALNUT)
			I.flowers(K, q[1], 1.85, -50.4, 0.5, { "#f4efe4", "#e8b7b0", "#e9b93a" }, 5)
		end
		-- the cage room behind the bars
		for a = 0, 6 do
			for b = 0, 4 do
				box(K, if (a + b) % 2 == 0 then "#cfc6b8" else "#c2b8a8", -23.4 + a * 8.1, 0.17, 20 + b * 8.8, 8, 0.02, 8.7)
			end
		end
		K:at(CF(1, 0, 59), function()
			for _, q in { { -6.8, 43.2 }, { 26, 5 } } do
				box(K, "#39465a", q[1], 0, -0.1, q[2], 15, 0.2)
			end
			K:at(CF(-13, 0, 0), function()
				P.boxes(K, 24, 11, 21)
			end)
			for i = 0, 1 do -- a pair of chip cupboards
				local x = 26.4 - i * 0
				_ = x
			end
		end)
		for _, s in { -1, 1 } do
			K:at(CF(1 + s * 28.4, 0, 37.4) * ANG(0, rad(90 * s), 0), function()
				box(K, "#4a5567", 0, 0, -0.1, 43, 15, 0.2)
				for i = 0, 3 do -- racks of chips
					local x = -14 + i * 9.4
					box(K, "#39465a", x, 0, -1, 8, 8.4, 1.8)
					for r = 0, 4 do
						box(K, "#1f2836", x, 0.6 + r * 1.55, -1.5, 7.4, 1.35, 1)
						for c = 0, 8 do
							box(K, CHIPS[(c + r + i) % 6 + 1], x - 3.2 + c * 0.8, 0.66 + r * 1.55, -1.9, 0.6, 0.34 + ((c * 7 + r * 3) % 5) * 0.16, 0.6)
						end
					end
				end
			end)
		end
		for i, x in { -14, -2 } do -- counting tables
			solid(K, "#5d697c", x, 2.9, 34, 9, 0.3, 4.6, { bottom = true })
			for _, s in { -1, 1 } do
				solid(K, "#39465a", x + s * 3.8, 0.15, 34, 0.6, 2.8, 4)
			end
			P.bills(K, x - 2, 3.2, 34, 3, 5, 5, i)
			box(K, "#39465a", x + 2.2, 3.2, 34, 2, 1.4, 2)
			neon(K, "#5fe08a", x + 2.2, 3.9, 32.96, 1, 0.34, 0.04)
			I.officeChair(K, x, 0.15, 38.4, 0, I.INK)
		end
		hang(K, "#39465a", 1, 15, 37.4, 57, 0.3, 43.4)
		for i = 0, 2 do
			neon(K, "#fff2d8", -18 + i * 19, 14.7, 37, 1.2, 0.26, 32)
		end
		-- the manager's office
		I.planks(K, 30.8, 88.8, 16, 59, 0.18, 1.6, { "#5f3b21", "#6a4327", "#56351d" }, 4)
		K:at(CF(60, 0, 59), function()
			I.wall(K, 58, 18, { n = 4, field = "#24463f", back = "#e9dfcc", dado = I.WALNUT, pilaster = "#e9dfcc" })
			box(K, I.INK, 0, 6, -0.9, 38, 9, 0.6) -- the camera wall
			for a = 0, 5 do
				for b = 0, 1 do
					I.screen(K, -15.5 + a * 6.2, 6.4 + b * 4.2, -1.3, 0, 5.6, 3.5)
				end
			end
		end)
		for _, s in { -1, 1 } do
			K:at(CF(59.8 + s * 29, 0, 37.4) * ANG(0, rad(90 * s), 0), function()
				I.wall(K, 43, 18, { n = 4, field = "#24463f", back = "#e9dfcc", dado = I.WALNUT, pilaster = "#e9dfcc" })
				if s < 0 then
					I.library(K, -8, 0.15, -0.9, 10, 13, 9)
					I.library(K, 8, 0.15, -0.9, 10, 13, 14)
				else
					I.picture(K, -5.4, 6, -0.78, 7, 7, 4)
					I.picture(K, 5.4, 6, -0.78, 7, 7, 6)
				end
			end)
		end
		K:at(CF(59.8, 0, 15.8) * ANG(0, pi, 0), function()
			I.wall(K, 58, 18, { n = 4, field = "#24463f", back = "#e9dfcc", dado = I.WALNUT, pilaster = "#e9dfcc", holes = { { -3, 6.8 } }, free = 11.6 })
			-- an aquarium
			solid(K, I.WALNUT, -16, 0.15, -2, 14, 3, 3)
			K:layer("neon"):color("#2f9fd6"):box(-16, 3.2, -1.2, 13.4, 5, 0.3)
			glass(K, -16, 3.15, -2, 13.6, 5.2, 2.8)
			hang(K, I.WALNUT, -16, 8.3, -2, 14, 0.5, 3)
			box(K, "#e2cf9a", -16, 3.15, -2, 13.4, 0.4, 2.6)
			for i = 0, 6 do
				K:layer("deco"):color(({ "#ff8a2a", "#ffd23b", "#ff5a7a" })[i % 3 + 1]):blob(-21 + i * 1.7, 4.6 + (i * 7 % 5) * 0.6, -2.2 + (i % 3) * 0.5, 0.42, 0.26, 0.14, i, 0)
				K:color("#2f9a5a")
				box(K, "#2f9a5a", -21.6 + i * 1.8, 3.5, -1.6, 0.14, 1.4 + i % 3 * 0.8, 0.14)
			end
		end)
		hang(K, "#d9cfbd", 59.8, 18, 37.4, 58, 0.3, 43.4)
		I.chandelier(K, 60, 11.6, 18, 36, 3.6, 2)
		I.rug(K, 60, 0.2, 40, 30, 20, { "#24463f", I.GOLD, "#24463f", "#2f5a50" })
		solid(K, I.WALNUT, 60, 3.1, 44, 14, 0.5, 6, { bottom = true })
		box(K, "#5a1530", 59, 3.6, 44, 8, 0.03, 4)
		for _, s in { -1, 1 } do
			solid(K, I.WALNUT, 60 + s * 5, 0.15, 44, 3.4, 2.95, 5.2)
			box(K, I.GOLD, 60 + s * 7.02, 3.06, 44, 0.1, 0.6, 6.1)
		end
		box(K, I.WALNUT, 60, 0.7, 41.8, 7, 2.4, 0.3)
		T.tern(K, 60, 2, 41.4, 0, 0.3)
		I.officeChair(K, 60, 0.15, 49.4, 0, "#5a1530")
		I.armchair(K, 56, 0.15, 36.4, 180, "#24463f", I.GOLD2)
		I.armchair(K, 64, 0.15, 36.4, 180, "#24463f", I.GOLD2)
		I.deskLamp(K, 55, 3.6, 43.4, 180)
		I.screen(K, 57.6, 3.6, 43.6, 170, 2.6, 1.6)
		I.keyboard(K, 57.8, 3.62, 45, 175)
		I.sofa(K, 84.6, 0.15, 38, 90, 3, "#5a1530", { throw = I.GOLD2 })
		I.floorLamp(K, 84.6, 0.15, 30.6, 7)
		I.palm(K, 84.6, 0.15, 55, 9, I.GOLD, 31)
		-- the count room
		for a = 0, 5 do
			for b = 0, 3 do
				box(K, if (a + b) % 2 == 0 then "#5d697c" else "#667287", -83 + a * 9.9, 0.2, 21.5 + b * 10.8, 9.8, 0.06, 10.7)
			end
		end
		K:at(CF(-58, 0, 59), function()
			P.boxes(K, 58, 12, 31)
			box(K, "#4a5567", 0, 12, -0.1, 58, 4, 0.24)
		end)
		for _, s in { -1, 1 } do
			K:at(CF(-58 + s * 29.2, 0, 37.5) * ANG(0, rad(90 * s), 0), function()
				P.boxes(K, 43, 12, 33 + s)
				box(K, "#4a5567", 0, 12, -0.1, 43, 4, 0.24)
			end)
			K:at(CF(-58 + s * 17.4, 0, 15.8) * ANG(0, pi, 0), function()
				box(K, "#4a5567", 0, 0, -0.1, 23.6, 16, 0.2)
			end)
		end
		hang(K, "#39465a", -58, 16, 37.4, 59, 0.3, 43.4)
		for i = 0, 3 do
			neon(K, "#dff0ff", -80 + i * 14.6, 15.6, 37, 1, 0.24, 34)
			hang(K, "#77839a", -73 + i * 14.6, 15.1, 37.4, 0.8, 0.9, 43)
		end
		for i, z in { 26, 38, 50 } do -- pallets of notes down the middle, round the laser
			if i ~= 2 then
				solid(K, "#8a5a34", -58, 0.24, z + (if i == 1 then -3 else 4), 6, 0.5, 4)
				P.bills(K, -58, 0.74, z + (if i == 1 then -3 else 4), 6, 7, 9, i)
			end
		end
		cyl(K, I.INK, -58, 0.2, 38, 0.8, 0.3, 16)
		cyl(K, "#39465a", -58, 0.4, 38, 0.4, 1.5, 14)
		cyl(K, "#ff4040", -58, 1.9, 38, 0.24, 0.2, 12)
		for _, p in { { -87.6, 57, 220 }, { -29.6, 57, 140 }, { -86, -57, 320 }, { 86, -57, 40 } } do
			I.camera(K, p[1], if p[2] > 0 then 13.4 else 22, p[2], p[3])
		end
		return K
	end

	-- the fountain on the forecourt, r 22, the gold bird on top
	function T.CS_Fountain(MK)
		local K = I.begin(MK, "CS_Fountain")
		K:size(46, 46, 26)
		local function basin(y, r, h, w)
			K:layer("solid"):color("#efe6d4"):cyl(0, y, 0, r * 0.94, 0.4, 40)
			I.hoop(K, "#efe6d4", 0, y, 0, r, w, h, 48)
			I.hoop(K, "#d9ccb2", 0, y + h, 0, r, w * 1.4, 0.35, 48)
			I.flat(K, "#39b5e0", 0, y + h - 0.5, 0, 0, r - w / 2, 48)
			I.flat(K, "#8fe0f4", 0, y + h - 0.47, 0, r * 0.7, r * 0.76, 48)
		end
		basin(0, 21.4, 2, 1.4)
		cyl(K, "#d9ccb2", 0, 1, 0, 4, 5, 24, { r2 = 2.4 })
		basin(5.6, 9, 1.4, 0.8)
		cyl(K, "#d9ccb2", 0, 6.4, 0, 1.8, 4.6, 20, { r2 = 1.2 })
		basin(10.6, 4.4, 1, 0.5)
		for i = 0, 11 do -- water falling from bowl to bowl
			K:at(ANG(0, rad(i * 30), 0), function()
				K:layer("clear"):color("#c4f0fb"):box(0, 1.4, 9.7, 1.5, 5.4, 0.2)
				K:layer("clear"):color("#c4f0fb"):box(0, 6.6, 4.9, 1, 4.8, 0.18)
				neon(K, "#fff0c8", 0, 1.55, 17, 0.5, 0.1, 0.5)
				cyl(K, I.GOLD, 0, 1.2, 14, 0.3, 0.7, 10)
			end)
		end
		cyl(K, I.GOLD, 0, 11, 0, 0.9, 3.4, 16, { r2 = 0.5 })
		T.tern(K, 0, 15.8, 0, 0, 1.7)
		return K
	end

	-- the jewelers' street front, at z = 0 against the wall; the door is x -8 .. 8
	function T.JW_Shop(MK)
		local K = I.begin(MK, "JW_Shop")
		K:size(92, 5, 20)
		local NOIR = "#23202c"
		for _, s in { -1, 1 } do
			for i = 0, 1 do
				local x = s * (17 + i * 17.4)
				box(K, NOIR, x, 0, -0.7, 15.6, 2.4, 1.4)
				box(K, I.GOLD, x, 2.3, -0.75, 15.8, 0.24, 1.6)
				neon(K, "#ffe9d0", x, 2.5, -0.06, 14.6, 7, 0.1)
				for q = -3, 3 do -- pleated silk behind
					box(K, "#c98f8a", x + q * 2, 2.5, -0.16, 1.2, 7, 0.12)
				end
				for q = -1, 1 do
					local h = if q == 0 then 1.6 else 0.8
					cyl(K, "#f1e6dc", x + q * 4.4, 2.5, -0.8, 0.9, h, 20)
					cyl(K, I.GOLD, x + q * 4.4, 2.5 + h, -0.8, 0.95, 0.1, 20)
					if q == 0 then
						P.gem(K, x, 5.6, -0.8, 0.9, ({ "#8fd4f2", "#ff9ec4", "#0d9a5b", "#d3123a" })[(s + 1) + i + 1], "#ffffff", 12)
					else
						box(K, NOIR, x + q * 4.4, 3.4, -0.8, 0.9, 1.1, 0.5)
						K:layer("deco"):color(NOIR):blob(x + q * 4.4, 4.6, -0.8, 0.62, 0.5, 0.34, 1, 0)
						cyl(K, NOIR, x + q * 4.4, 4.8, -0.76, 0.2, 0.8, 12)
						for g = -4, 4 do
							K:at(CF(x + q * 4.4 + g * 0.1, 4.3 + g * g * 0.035, -1.18 + g * g * 0.01) * ANG(rad(-80), 0, 0), function()
								P.gem(K, 0, 0, 0, if g == 0 then 0.18 else 0.08, "#dff1ff", "#ffffff", 6)
							end)
						end
					end
				end
				glass(K, x, 2.5, -1.36, 15.4, 7, 0.1)
				for _, q in { -1, 1 } do
					box(K, I.GOLD, x + q * 7.7, 0, -0.75, 0.4, 9.7, 1.6)
				end
				hang(K, I.GOLD, x, 9.5, -0.75, 15.8, 0.4, 1.6)
			end
			-- box trees in pots
			cyl(K, NOIR, s * 10.6, 0, -3.6, 1, 1.8, 20, { r2 = 1.3 })
			cyl(K, I.GOLD, s * 10.6, 1.7, -3.6, 1.36, 0.2, 20)
			for k = 0, 2 do
				K:layer("deco"):color(({ "#2f8a4e", "#379a58", "#41a863" })[k + 1]):blob(s * 10.6, 3 + k * 1.75, -3.6, 1.35 - k * 0.3, 1.1 - k * 0.2, 1.35 - k * 0.3, k, 0.08)
			end
		end
		K:sign("MARISOL", 0, 13.1, -1.75, 26, 4, "f", { ink = "#ffe2b0", glow = true, font = "Michroma" })
		return K
	end

	T.LIST = { "CS_Hall", "CS_Roulette", "CS_Blackjack", "CS_Craps", "CS_Wheel", "CS_Card", "CS_Door", "CS_DoorOpen", "CS_Podium", "CS_Fountain", "JW_Shop", "CS_Till1", "CS_Till2", "CS_Till3", "CS_Slot1", "CS_Slot2", "CS_Slot3", "CS_Slot4" }
	function T.build(name, MK)
		return I.split(T[name](MK))
	end
	return T
end
