-- Kit_Mart: inside the corner stores (Sunny Mart, Pier Stop, Bayline Gas), and the money that is taken there.
-- Drawn in the shell's own space: y = 0 its floor, street at -Z; inside x -34..34, z -24..24, 17 high; the door x -6..6.
-- Live parts stand at: counter (0, 13) 30 x 4 x 4 with the register, cash on (-28, 0), (28, 0) and (0, 22), all 4 high.
-- Layer "paint" takes the store's colour.   local T = require(...Kit_Mart:Clone())(I, Parts)   T.build(name, MK) -> K
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi

return function(I, P)
	local box, hang, solid, neon, cyl = I.box, I.hang, I.solid, I.neon, I.cyl
	local T = {}
	local WHITE, CREAM, STEEL, STEEL2, DARK, WOOD = "#f4f6f8", "#f1ead9", "#9aa6b6", "#c8d1dc", "#262c3c", "#a9764a"
	local BRIGHT = { "#d8402f", "#f08a24", "#f5c531", "#58a83c", "#2f8fc9", "#3a4fa8", "#8a49b0", "#e0609a", "#e9e4d6", "#7a4a2e", "#2fa89a", "#c9302c" }
	local function paint(K, x, y, z, w, h, d)
		K:layer("paint"):color("#ffffff"):box(x, y, z, w, h, d, { bottom = true })
	end

	-- a row of packets standing on y, from x0 to x1, their faces to -z at zf
	local function row(K, rng, x0, x1, y, zf, high, kind)
		local x = x0
		while x < x1 - 0.5 do
			local col = BRIGHT[rng:NextInteger(1, #BRIGHT)]
			local n = rng:NextInteger(1, 3)
			local w = if kind == "tin" then 0.62 else rng:NextNumber(0.7, 1.15)
			local h = if kind == "tin" then rng:NextNumber(0.7, 0.9) else rng:NextNumber(high * 0.6, high)
			for _ = 1, n do
				if x + w > x1 then
					x = x1
					break
				end
				if rng:NextNumber() < 0.93 then
					if kind == "tin" then
						cyl(K, col, x + w / 2, y, zf + 0.34, 0.29, h, 10)
						cyl(K, "#f7f2e6", x + w / 2, y + h * 0.3, zf + 0.34, 0.297, h * 0.4, 10)
						cyl(K, STEEL2, x + w / 2, y + h, zf + 0.34, 0.26, 0.03, 10)
					elseif kind == "bag" then
						K:layer("deco"):color(col):box(x + w / 2, y, zf + 0.35, w - 0.08, h, 0.5, { taper = 0.86 })
						box(K, "#f7f2e6", x + w / 2, y + h * 0.36, zf + 0.09, w * 0.56, h * 0.3, 0.06)
					else
						box(K, col, x + w / 2, y, zf + 0.35, w - 0.07, h, 0.66)
						box(K, "#f7f2e6", x + w / 2, y + h * 0.5, zf + 0.02, w * 0.62, h * 0.28, 0.05)
					end
				end
				x += w
			end
		end
	end
	-- a bottle in a fridge
	local function drink(K, x, y, z, col, tall)
		cyl(K, col, x, y, z, 0.22, if tall then 1 else 0.72, 8)
		if tall then
			cyl(K, col, x, y + 1, z, 0.22, 0.3, 8, { r2 = 0.09 })
			cyl(K, "#ffffff", x, y + 1.3, z, 0.1, 0.12, 8)
			cyl(K, "#ffffff", x, y + 0.36, z, 0.225, 0.36, 8)
		else
			cyl(K, STEEL2, x, y + 0.72, z, 0.19, 0.03, 8)
		end
	end
	-- fridges along x, n doors of 3 wide, looking to -z with their backs at z = 0
	local function fridges(K, rng, n, name)
		local l = n * 3
		solid(K, DARK, 0, 0, -1.6, l + 0.4, 1.2, 3.2)
		box(K, DARK, 0, 1.2, -0.12, l, 9, 0.24)
		solid(K, DARK, 0, 9.6, -1.6, l + 0.4, 2.4, 3.2)
		paint(K, 0, 9.9, -3.28, l + 0.4, 1.8, 0.16)
		K:sign(name, 0, 10.8, -3.42, l * 0.72, 1.2, "f", { ink = "#ffffff", glow = true })
		for i = 0, n do
			solid(K, DARK, -l / 2 + i * 3, 1.2, -1.6, 0.24, 8.4, 3.1)
		end
		for i = 0, n - 1 do
			local x = -l / 2 + 1.5 + i * 3
			neon(K, "#eaf6ff", x, 9.4, -2.9, 2.6, 0.12, 0.16)
			local a, b = BRIGHT[rng:NextInteger(1, 12)], BRIGHT[rng:NextInteger(1, 12)]
			for r = 0, 4 do
				box(K, STEEL2, x, 1.3 + r * 1.6, -1.6, 2.7, 0.08, 2.6)
				for q = 0, 4 do
					drink(K, x - 1.04 + q * 0.52, 1.38 + r * 1.6, -2.5, if (q + r) % 2 == 0 then a else b, (r + i) % 3 ~= 0)
				end
			end
			K:layer("clear"):color("#d5eef8"):box(x, 1.3, -3.14, 2.6, 8.2, 0.08, { bottom = true })
			box(K, STEEL2, x + 1.1, 4.4, -3.32, 0.12, 2.2, 0.2)
		end
	end
	-- shelves to walk round: along z, l long, goods on both sides, goods at the ends
	local function gondola(K, rng, x, z, l, name, kinds)
		solid(K, STEEL2, x, 0, z, 2.6, 0.5, l)
		solid(K, "#dfe5ec", x, 0.5, z, 0.3, 5.3, l)
		for _, s in { -1, 1 } do
			K:at(CF(x, 0, z) * ANG(0, rad(90 * s), 0), function()
				for r = 0, 3 do
					local d = if r == 0 then 1.3 else 1.1
					box(K, STEEL2, 0, 0.5 + r * 1.36, -0.15 - d / 2, l, 0.1, d)
					paint(K, 0, 0.42 + r * 1.36, -0.17 - d, l, 0.24, 0.06)
					row(K, rng, -l / 2 + 0.1, l / 2 - 0.1, 0.6 + r * 1.36, -0.1 - d, 1.08, kinds[(r + (if s > 0 then 1 else 0)) % #kinds + 1])
				end
			end)
		end
		solid(K, STEEL2, x, 5.8, z, 1.4, 0.14, l)
		for _, s in { -1, 1 } do
			K:at(CF(x, 0, z + s * l / 2) * ANG(0, if s > 0 then pi else 0, 0), function()
				box(K, STEEL2, 0, 0, -0.1, 2.6, 5.8, 0.2)
				for r = 0, 2 do
					box(K, STEEL2, 0, 0.6 + r * 1.6, -0.6, 2.4, 0.1, 0.9)
					row(K, rng, -1.1, 1.1, 0.7 + r * 1.6, -1, 1.2, "bag")
				end
			end)
		end
		for _, q in { -l / 2 + 1, l / 2 - 1 } do
			cyl(K, STEEL, x, 11.2, z + q, 0.05, 6, 6)
		end
		paint(K, x, 9.6, z, 0.24, 1.7, l * 0.62)
		for _, s in { "l", "r" } do
			K:sign(name, x + (if s == "l" then -0.14 else 0.14), 10.45, z, l * 0.5, 1.1, s, { ink = "#ffffff" })
		end
	end

	function T.ST_Hall(MK)
		local K = I.begin(MK, "ST_Hall")
		K.collide.paint = "none"
		K:size(70, 50, 18)
		local rng = Random.new(11)
		I.tiles(K, -34, 34, -24, 24, 0.05, 3, "#e9edf1", "#cfd8e1", "#b7c3cf", "#c3cdd8")
		-- walls: a coloured band, white above, tiles below
		local function wall(l, holes)
			for _, h in holes or { { -l / 2, l / 2 } } do
				local w, x = h[2] - h[1], (h[1] + h[2]) / 2
				box(K, CREAM, x, 0, -0.1, w, 17, 0.2)
				box(K, "#dfe6ec", x, 0, -0.16, w, 4.4, 0.24)
				paint(K, x, 12.6, -0.2, w, 1.6, 0.24)
				box(K, WHITE, x, 12.3, -0.2, w, 0.2, 0.3)
				box(K, DARK, x, 0, -0.24, w, 0.5, 0.2)
			end
		end
		K:at(CF(0, 0, 24), function()
			wall(68)
		end)
		for _, s in { -1, 1 } do
			K:at(CF(s * 34, 0, 0) * ANG(0, rad(90 * s), 0), function()
				wall(48)
			end)
		end
		K:at(CF(0, 0, -24) * ANG(0, pi, 0), function()
			wall(68, { { -34, -6 }, { 6, 34 } })
			hang(K, CREAM, 0, 9.6, -0.1, 12, 7.4, 0.2)
			paint(K, 0, 12.6, -0.2, 12, 1.6, 0.24)
			for _, s in { -1, 1 } do
				box(K, STEEL, s * 6.1, 0, -0.3, 0.4, 9.8, 0.6)
			end
			hang(K, STEEL, 0, 9.6, -0.3, 12.6, 0.4, 0.6)
			K:sign("THANKS! COME BACK SOON", 0, 11, -0.3, 11, 1, "f", { ink = "#38445a" })
			for i, q in { { -27, "2 FOR $3" }, { -13, "ICE COLD" }, { 13, "HOT COFFEE" }, { 27, "LOTTO TODAY" } } do -- posters in the windows
				box(K, BRIGHT[({ 1, 5, 10, 4 })[i]], q[1], 5.4, -0.34, 7, 5.4, 0.16)
				box(K, "#f7f2e6", q[1], 5.8, -0.44, 6.2, 1.6, 0.06)
				K:sign(q[2], q[1], 6.6, -0.52, 5.8, 1.2, "f", { ink = "#262c3c" })
				cyl(K, "#f5c531", q[1], 7.9, -0.44, 0.01, 0.01, 3)
				if i == 2 then
					for k = -1, 1 do
						drink(K, q[1] + k * 0.8, 8, -0.8, BRIGHT[5 + k], true)
					end
				elseif i == 3 then
					cyl(K, "#ffffff", q[1], 8, -0.8, 0.8, 1.6, 16, { r2 = 1 })
				end
			end
		end)
		-- the ceiling: grid and lights
		hang(K, "#eef1f4", 0, 16.9, 0, 68, 0.2, 48)
		for i = -5, 5 do
			hang(K, "#d3dae2", i * 6, 16.84, 0, 0.16, 0.1, 48)
		end
		for i = -3, 3 do
			hang(K, "#d3dae2", 0, 16.84, i * 6, 68, 0.1, 0.16)
		end
		for _, x in { -27, -9, 9, 27 } do
			for _, z in { -15, 3, 15 } do
				neon(K, "#fdfaf0", x, 16.74, z, 5.4, 0.12, 2.6)
			end
		end
		-- the shelves, two each side of the way to the counter
		gondola(K, rng, -11.6, -7.6, 17, "SNACKS", { "bag", "box" })
		gondola(K, rng, 11.6, -7.6, 17, "GROCERIES", { "tin", "box" })
		gondola(K, rng, -20, -8.6, 15, "SWEETS", { "box", "bag" })
		gondola(K, rng, 20, -8.6, 15, "HOME", { "box", "tin" })
		-- fridges in both back corners and along the left
		K:at(CF(-25, 0, 23.8), function()
			fridges(K, rng, 5, "DRINKS")
		end)
		K:at(CF(25, 0, 23.8), function()
			fridges(K, rng, 5, "COLD BEER")
		end)
		-- left: coffee and slush; the cash box on it is the live one
		solid(K, WOOD, -28, 0, 0, 6, 3.9, 6)
		paint(K, -28, 3.3, 0, 6.1, 0.3, 6.1)
		solid(K, WOOD, -32.2, 0, -10, 3.4, 3.6, 13)
		box(K, "#ffffff", -32.2, 3.6, -10, 3.6, 0.24, 13.2)
		K:at(CF(-32.6, 3.84, 0) * ANG(0, rad(-90), 0), function()
			for i = 0, 1 do -- coffee machines
				box(K, DARK, -14 + i * 3, 0, 0, 2.4, 3, 2)
				box(K, STEEL2, -14 + i * 3, 0.1, -1, 1.8, 0.2, 0.8)
				neon(K, "#ffb95c", -14 + i * 3, 2.2, -1.03, 1.2, 0.4, 0.06)
				cyl(K, "#ffffff", -14 + i * 3, 0.3, -1, 0.26, 0.5, 10)
			end
			for i = 0, 2 do -- slush
				box(K, STEEL2, -8.6 + i * 1.9, 0, 0, 1.7, 0.8, 1.8)
				cyl(K, ({ "#e2352b", "#2f8fe0", "#8ad14a" })[i + 1], -8.6 + i * 1.9, 0.8, 0, 0.7, 1.7, 14)
				cyl(K, "#ffffff", -8.6 + i * 1.9, 2.5, 0, 0.74, 0.3, 14)
				box(K, DARK, -8.6 + i * 1.9, 0.6, -1, 0.3, 0.5, 0.3)
			end
			for i = 0, 5 do
				cyl(K, "#ffffff", -4 + (i % 3) * 0.7 - 0.6, 0, -0.4 + (i // 3) * 0.8, 0.28, 1.2 + (i % 2) * 0.4, 10)
			end
			K:sign("COFFEE + SLUSH", -9.6, 5.8, 0.98, 12, 1.4, "f", { ink = "#8a4a22" })
		end)
		-- right: magazines, lottery, chest of ice cream
		solid(K, "#dfe5ec", 28, 0, 0, 6, 3.9, 6)
		paint(K, 28, 3.3, 0, 6.1, 0.3, 6.1)
		K:sign("LOTTO", 28, 2, -3.1, 4, 1.4, "f", { ink = "#d8402f" })
		K:at(CF(33.8, 0, -8) * ANG(0, rad(90), 0), function()
			box(K, "#3a4458", 0, 0, -0.3, 13, 8, 0.6)
			for r = 0, 3 do
				box(K, STEEL2, 0, 1.4 + r * 1.7, -1, 12.6, 0.12, 0.9)
				for i = 0, 10 do
					K:at(CF(-5.6 + i * 1.12, 1.5 + r * 1.7, -0.95) * ANG(rad(-12), 0, 0), function()
						box(K, BRIGHT[(i * 5 + r * 3) % 12 + 1], 0, 0, 0, 0.98, 1.36, 0.1)
						box(K, "#f7f2e6", 0, 0.96, -0.06, 0.8, 0.26, 0.04)
					end)
				end
			end
			K:sign("MAGAZINES", 0, 8.8, -0.4, 9, 1.2, "f", { ink = "#38445a" })
		end)
		solid(K, "#ffffff", 30.6, 0, -20.4, 6, 3, 4)
		paint(K, 30.6, 1.2, -20.4, 6.1, 0.8, 4.1)
		K:layer("clear"):color("#d5eef8"):box(30.6, 3, -20.4, 5.6, 0.24, 3.6)
		for i = 0, 11 do
			box(K, BRIGHT[i % 12 + 1], 28.4 + (i % 6) * 0.88, 2.5, -21.2 + (i // 6) * 1.5, 0.7, 0.46, 1.2)
		end
		-- fruit by the door
		for _, s in { -1, 1 } do
			K:at(CF(s * -27.6, 0, -20.4), function()
				if s > 0 then
					solid(K, WOOD, 0, 0, 0, 9, 2.2, 4)
					for i = 0, 2 do
						box(K, "#7d5230", -3 + i * 3, 2.2, 0, 2.8, 0.7, 3.7)
						for q = 0, 11 do
							K:layer("deco"):color(({ "#e2352b", "#f5a623", "#8fc53a" })[i + 1]):blob(-3 + i * 3 - 0.9 + (q % 4) * 0.6, 3, -1.2 + (q // 4) * 1.2, 0.34, 0.32, 0.34, q, 0.08)
						end
					end
				end
			end)
		end
		-- the counter
		solid(K, WOOD, 0, 0, 13, 30, 3.84, 4)
		for i = 0, 14 do
			box(K, "#96663d", -14 + i * 2, 0.4, 10.95, 1.7, 2.7, 0.14)
		end
		paint(K, 0, 3.1, 10.92, 30, 0.4, 0.2)
		box(K, "#ffffff", 0, 3.84, 13, 30.6, 0.2, 4.6)
		box(K, DARK, 0, 0, 10.9, 30, 0.4, 0.2)
		for i = 0, 1 do -- racks of gum in front of it
			K:at(CF(-5.4 + i * 10.8, 0, 10.4), function()
				box(K, STEEL2, 0, 0, 0, 4.2, 3.2, 0.5)
				for r = 0, 2 do
					row(K, rng, -2, 2, 0.4 + r * 1, -0.5, 0.7, "box")
				end
			end)
		end
		K:at(CF(-10.6, 4.04, 13), function() -- hot dogs turning
			box(K, STEEL, 0, 0, 0, 4.6, 1, 2.4)
			for i = 0, 4 do
				K:at(CF(-1.9, 1.16, -0.9 + i * 0.44) * ANG(0, 0, rad(-90)), function()
					cyl(K, "#c2572f", 0, 0, 0, 0.16, 3.8, 8)
				end)
			end
			K:layer("clear"):color("#d5eef8"):box(0, 1, 0, 4.4, 1.2, 2.2)
			neon(K, "#ff9a4a", 0, 2.24, 0, 4.4, 0.1, 0.3)
		end)
		for i = 0, 2 do -- jars, a stand with lighters, papers
			cyl(K, BRIGHT[i * 2 + 1], 5.6 + i * 1.1, 4.04, 12, 0.42, 0.8, 12)
			K:layer("clear"):color("#ffffff"):cyl(5.6 + i * 1.1, 4.04, 12, 0.46, 1.1, 12)
			cyl(K, "#d8402f", 5.6 + i * 1.1, 5.14, 12, 0.44, 0.16, 12)
		end
		box(K, "#f7f2e6", 10.6, 4.04, 12.6, 1.8, 0.5, 2.4)
		box(K, "#38445a", 10.6, 4.54, 12.6, 1.6, 0.03, 0.4)
		-- behind the counter: shelves of bottles and smokes, a clock, the sign
		K:at(CF(0, 0, 23.8), function()
			solid(K, WOOD, 0, 0, -1.6, 27, 3.9, 3.2)
			box(K, "#7d5230", 0, 3.9, -0.3, 29, 8.4, 0.4)
			for r = 0, 2 do
				box(K, WOOD, 0, 6.4 + r * 1.9, -0.9, 29, 0.16, 1.3)
				for i = 0, 27 do
					if r == 0 then
						row(K, rng, -14 + i * 1, -13 + i * 1, 6.56, -1.4, 0.9, "box")
					else
						I.bottle(K, -13.5 + i, 6.56 + r * 1.9, -0.9, (i * 3 + r) % 8 + 1, 1)
					end
				end
			end
			neon(K, "#ffe2b0", 0, 12.1, -0.8, 28, 0.16, 0.3)
			P.clock(K, 0, 14.6, -0.3, 1.3, STEEL)
			for _, s in { -1, 1 } do
				K:sign("SMILE, YOU'RE ON CAMERA", s * 8, 14.6, -0.3, 11, 0.9, "f", { ink = "#38445a" })
			end
		end)
		for _, s in { -1, 1 } do
			I.camera(K, s * 32.8, 15.4, 22.8, if s > 0 then -135 else 135)
		end
		for i, q in { { -32, -21.6 }, { 32.4, 9 } } do -- bin, extinguisher
			if i == 1 then
				cyl(K, "#3f8f5a", q[1], 0.05, q[2], 1, 3, 14)
				cyl(K, DARK, q[1], 3.05, q[2], 1.06, 0.4, 14)
			else
				cyl(K, "#d8402f", q[1] + 0.8, 3, q[2], 0.4, 1.8, 12)
				cyl(K, DARK, q[1] + 0.8, 4.8, q[2], 0.16, 0.4, 8)
			end
		end
		box(K, "#5d6a80", 0, 0.05, -21.4, 10, 0.08, 4.4)
		return K
	end
	function T.ST_Register(MK, open) -- on the counter, the clerk's side is +z
		local K = I.begin(MK, "ST_Register" .. (if open then "Open" else ""))
		K:size(3, 5, 3)
		box(K, DARK, 0, 0, 0, 2.6, 0.7, 2.2)
		box(K, "#39435a", 0, 0.7, -0.1, 2.4, 0.5, 1.8)
		K:at(CF(0, 1.1, -0.2) * ANG(rad(-22), 0, 0), function()
			box(K, "#39435a", 0, 0, 0, 2.2, 1.4, 0.3)
			neon(K, "#7fe3ec", 0, 0.16, 0.18, 1.9, 1.06, 0.06)
			for i = 0, 5 do
				neon(K, BRIGHT[i * 2 + 1], -0.6 + (i % 3) * 0.6, 0.3 + (i // 3) * 0.44, 0.22, 0.46, 0.3, 0.04)
			end
		end)
		box(K, DARK, 0.6, 1.2, -0.7, 0.2, 1.4, 0.2)
		neon(K, "#ffb03a", 0.6, 2.5, -0.8, 1.2, 0.5, 0.16)
		box(K, "#f7f2e6", -1, 1.2, -0.5, 0.5, 0.6, 0.05)
		if open then
			box(K, STEEL, 0, 0.1, 1.9, 2.4, 0.12, 1.8)
			for i = 0, 4 do
				box(K, STEEL2, -1.16 + i * 0.58, 0.2, 1.9, 0.06, 0.4, 1.7)
			end
			for _, z in { 1.04, 2.76 } do
				box(K, STEEL2, 0, 0.1, z, 2.4, 0.5, 0.08)
			end
			box(K, "#7fa878", 0.3, 0.24, 1.8, 0.4, 0.03, 0.9)
		else
			box(K, STEEL, 0, 0.12, 1.14, 2.3, 0.46, 0.1)
			box(K, STEEL2, 0, 0.3, 1.24, 0.6, 0.12, 0.1)
		end
		return K
	end
	function T.ST_RegisterOpen(MK)
		return T.ST_Register(MK, true)
	end
	function T.ST_Cash(MK, gone) -- a cash box, 3 x 2, opened
		local K = I.begin(MK, "ST_Cash" .. (if gone then "Gone" else ""))
		K:size(4, 4, 3)
		box(K, "#2f6a4a", 0, 0, 0, 3.6, 0.14, 2.4)
		for _, s in { -1, 1 } do
			box(K, "#37805a", s * 1.76, 0, 0, 0.12, 1, 2.4)
			box(K, "#37805a", 0, 0, s * 1.16, 3.6, 1, 0.12)
		end
		K:at(CF(0, 1, 1.2) * ANG(rad(16), 0, 0), function()
			box(K, "#37805a", 0, 0, 0, 3.6, 2.2, 0.12)
			box(K, "#2f6a4a", 0, 0.2, -0.08, 3.2, 1.8, 0.06)
		end)
		if gone then
			for i = 0, 4 do
				cyl(K, if i % 2 == 0 then "#d9b45a" else STEEL2, -1.2 + i * 0.5, 0.15, 0.3 - (i % 3) * 0.4, 0.12, 0.04, 10)
			end
			box(K, "#7fa878", 1, 0.15, 0.4, 0.86, 0.02, 0.42)
		else
			P.bills(K, 0, 0.14, 0, 3, 4, 6, 3)
		end
		return K
	end
	function T.ST_CashGone(MK)
		return T.ST_Cash(MK, true)
	end

	T.LIST = { "ST_Hall", "ST_Register", "ST_RegisterOpen", "ST_Cash", "ST_CashGone" }
	function T.build(name, MK)
		return I.split(T[name](MK))
	end
	return T
end
