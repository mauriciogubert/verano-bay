-- Kit_Show: inside the Corso Marina showroom, and what is broken, opened or taken there.
-- Drawn in the site's own space (BuildSites.showroom): y = 0 its floor, street at -Z; inside x -63..63, z -39..39, 22 high.
--   local T = require(...Kit_Show:Clone())(I, Parts)   T.build(name, MK) -> K
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi

return function(I, P)
	local box, hang, solid, neon, cyl = I.box, I.hang, I.solid, I.neon, I.cyl
	local face, tri = P.face, P.tri
	local T = {}
	local NIGHT, SLATE, CHAR, ORANGE, SILVER, SILVER2, RUBBER = "#1c2233", "#2b3348", "#141824", "#ff7a2e", "#a9b4c4", "#d8dfe8", "#191a20"
	local WALNUT, WALNUT2, CREAM, GOLD = "#7a5236", "#69442c", "#f3ede0", "#d9b45a"

	-- the side of a low car as a flat sign that looks to -z, l long, its nose at -x
	local SIDE = { { 0, 0.055, 0.1 }, { 0.04, 0.04, 0.13 }, { 0.18, 0.04, 0.17 }, { 0.32, 0.04, 0.25 }, { 0.42, 0.04, 0.285 }, { 0.55, 0.04, 0.28 }, { 0.72, 0.04, 0.22 }, { 0.9, 0.05, 0.2 }, { 0.97, 0.06, 0.2 }, { 1, 0.09, 0.15 } }
	local function side(K, x, y, z, l, col, glow, dark)
		K:at(CF(x, y, z), function()
			K:layer("deco")
			for i = 1, #SIDE - 1 do
				local a, b = SIDE[i], SIDE[i + 1]
				K:color(col)
				face(K, V((a[1] - 0.5) * l, a[2] * l, 0), V((b[1] - 0.5) * l, b[2] * l, 0), V((b[1] - 0.5) * l, b[3] * l, 0), V((a[1] - 0.5) * l, a[3] * l, 0), V(0, 0, -1))
				if glow then
					K:layer("neon"):color(glow)
					local p, q = V((a[1] - 0.5) * l, a[3] * l, -0.03), V((b[1] - 0.5) * l, b[3] * l, -0.03)
					local up = V(0, 0.012 * l, 0)
					face(K, p, q, q + up, p + up, V(0, 0, -1))
					K:layer("deco")
				end
			end
			K:color(dark or CHAR) -- glasshouse
			face(K, V(-0.16 * l, 0.18 * l, -0.03), V(0.14 * l, 0.19 * l, -0.03), V(0.05 * l, 0.265 * l, -0.03), V(-0.075 * l, 0.27 * l, -0.03), V(0, 0, -1))
			for _, u in { -0.32, 0.31 } do
				K:at(CF(u * l, 0.075 * l, -0.04) * ANG(rad(-90), 0, 0), function()
					cyl(K, dark or CHAR, 0, 0, 0, 0.077 * l, 0.03, 26)
					cyl(K, if glow then glow else SILVER, 0, 0.03, 0, 0.046 * l, 0.02, 20)
				end)
			end
		end)
	end
	-- a wheel that looks to -z
	local function alloy(K, x, y, z, r, style, metal)
		K:at(CF(x, y, z) * ANG(rad(-90), 0, 0), function()
			I.hoop(K, RUBBER, 0, 0, 0, r, r * 0.26, r * 0.62, 32)
			I.hoop(K, metal, 0, 0.04, 0, r * 0.76, r * 0.09, r * 0.6, 32)
			cyl(K, CHAR, 0, 0.02, 0, r * 0.68, r * 0.2, 24)
			local n = ({ 5, 10, 7, 6, 12, 5 })[style]
			for i = 0, n - 1 do
				K:at(ANG(0, i * 2 * pi / n, 0), function()
					if style == 1 or style == 6 then -- split spokes
						for _, s in { -1, 1 } do
							K:at(ANG(0, s * rad(if style == 1 then 9 else 15), 0), function()
								box(K, metal, 0, r * 0.22, r * 0.36, r * 0.1, r * 0.3, r * 0.68)
							end)
						end
					elseif style == 4 then
						box(K, metal, 0, r * 0.22, r * 0.36, r * 0.24, r * 0.28, r * 0.68)
					else
						box(K, metal, 0, r * 0.22, r * 0.36, r * 0.09, r * 0.3, r * 0.68)
					end
				end)
			end
			cyl(K, metal, 0, r * 0.2, 0, r * 0.17, r * 0.42, 16)
			cyl(K, ORANGE, 0, r * 0.62, 0, r * 0.09, r * 0.03, 14)
		end)
	end
	-- a V12 on its stand; nose to -z, about 5 x 4 x 8
	local function v12(K, x, y, z, yaw)
		K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
			for _, s in { -1, 1 } do
				for _, q in { -2.6, 2.6 } do
					box(K, CHAR, s * 1.3, 0, q, 0.3, 1.2, 0.3)
				end
			end
			box(K, "#5b6577", 0, 1, 0, 2.6, 1.4, 6.6)
			box(K, "#454e60", 0, 0.7, 0, 2, 0.5, 6)
			for _, s in { -1, 1 } do
				K:at(CF(s * 0.7, 1.9, 0) * ANG(0, 0, rad(-s * 32)), function()
					box(K, "#79859a", 0, 0, 0, 1.5, 1.5, 6.4)
					box(K, "#d3382b", 0, 1.5, 0, 1.4, 0.5, 6.2)
					for i = 0, 5 do
						box(K, GOLD, 0, 2, -2.6 + i * 1.04, 1.1, 0.06, 0.16)
						K:at(CF(s * 0.76, 0.6, -2.6 + i * 1.04) * ANG(0, 0, rad(-s * 104)), function()
							cyl(K, "#c99a62", 0, 0, 0, 0.2, 1.1, 10)
						end)
					end
				end)
				cyl(K, SILVER, s * 2.3, 0.9, 3, 0.36, 0.5, 14)
				K:at(CF(s * 2.35, 1.1, -3) * ANG(rad(90), 0, 0), function()
					cyl(K, "#c99a62", 0, 0, 0, 0.34, 6.2, 14)
				end)
			end
			for i = 0, 5 do -- intake trumpets between the banks
				for _, s in { -1, 1 } do
					cyl(K, SILVER2, s * 0.36, 2.7, -2.6 + i * 1.04, 0.2, 1.2, 12)
					cyl(K, SILVER2, s * 0.36, 3.9, -2.6 + i * 1.04, 0.22, 0.24, 12, { r2 = 0.36 })
				end
			end
			for _, q in { { 0, 1.7, 0.75 }, { -0.95, 2.9, 0.45 }, { 0.95, 2.9, 0.45 }, { 0, 3.4, 0.3 } } do -- pulleys
				K:at(CF(q[1], q[2], -3.3) * ANG(rad(-90), 0, 0), function()
					cyl(K, CHAR, 0, 0, 0, q[3], 0.3, 20)
					cyl(K, SILVER2, 0, 0.3, 0, q[3] * 0.6, 0.06, 16)
				end)
			end
			box(K, SILVER, 0, 1.2, 3.7, 1.8, 1.8, 1.2)
		end)
	end
	local function plinth(K, x, z, w, d, h)
		solid(K, CHAR, x, 0.1, z, w, h - 0.1, d)
		box(K, SLATE, x, h, z, w - 0.3, 0.06, d - 0.3)
		neon(K, ORANGE, x, 0.12, z, w + 0.12, 0.14, d + 0.12)
	end

	function T.SH_Hall(MK)
		local K = I.begin(MK, "SH_Hall", 28)
		K:size(130, 82, 24)
		-- the floor: dark stone with light joints, a paler road to the shutter
		I.tiles(K, -63, 63, -39, 39, 0.17, 6.3, "#454e62", "#4b556a", "#343c4e", "#59647a")
		box(K, "#cfd5de", 0, 0.16, -25, 15, 0.08, 29)
		for _, s in { -1, 1 } do
			neon(K, "#ffe2c4", s * 7.8, 0.16, -24, 0.24, 0.1, 29)
		end
		for i = 0, 4 do -- chevrons on the way out
			for _, s in { -1, 1 } do
				K:layer("deco"):color(ORANGE)
				local z = -15 - i * 5
				face(K, V(0, 0.26, z - 1.4), V(s * 3, 0.26, z + 0.6), V(s * 3, 0.26, z + 1.6), V(0, 0.26, z - 0.4), V(0, 1, 0))
			end
		end
		for _, q in { { 0, 2 }, { -40, 6 }, { 40, 6 } } do
			I.flat(K, "#cfd5de", q[1], 0.25, q[2], 12.2, 13.6, 48)
			I.flat(K, GOLD, q[1], 0.26, q[2], 14, 14.2, 48)
		end

		-- the back wall
		K:at(CF(0, 0, 39.2), function()
			box(K, NIGHT, -9, 0, -0.2, 108, 22, 0.4)
			box(K, NIGHT, 57.4, 0, -0.2, 12.4, 22, 0.4)
			hang(K, NIGHT, 48, 9, -0.2, 6.4, 13, 0.4)
			box(K, CHAR, -9, 0, -0.4, 108, 0.9, 0.5)
			neon(K, "#ffd9b0", -9, 20.6, -0.6, 108, 0.24, 0.3)
			-- slats behind the desk
			for i = 0, 23 do
				box(K, if i % 2 == 0 then WALNUT else WALNUT2, -58 + i * 1.6, 0.9, -0.7, 0.9, 19, 0.7)
			end
			box(K, CHAR, -40, 9.2, -1.3, 27, 7.4, 0.5)
			box(K, GOLD, -40, 9, -1.3, 27.4, 0.2, 0.6)
			box(K, GOLD, -40, 16.6, -1.3, 27.4, 0.2, 0.6)
			K:sign("CORSO", -40, 14, -1.62, 18, 3, "f", { ink = "#f6e3b8", glow = true, font = "Michroma" })
			K:sign("MARINA", -40, 11, -1.62, 14, 2, "f", { ink = "#ff9a5a", glow = true, font = "Michroma" })
			-- the niche round the key cabinet
			box(K, SLATE, -14, 1.4, -0.5, 9.4, 11.4, 0.5)
			neon(K, ORANGE, -14, 1.3, -0.5, 9.7, 11.6, 0.3)
			K:sign("KEYS", -14, 11.2, -0.8, 5, 1.1, "f", { ink = "#ffffff", font = "Michroma" })
			-- the wheel wall
			box(K, CHAR, 14, 2, -0.7, 34, 15.4, 0.7)
			for row = 0, 1 do
				for i = 0, 5 do
					local x = 0 + i * 5.6
					alloy(K, x, 5.6 + row * 7.4, -1.1, 2.3, (i + row * 2) % 6 + 1, ({ SILVER2, "#8d99ab", GOLD, SILVER, "#c0673a", "#3a4358" })[(i * 5 + row) % 6 + 1])
				end
				neon(K, "#fff0d8", 14, 9 + row * 7.4, -1.2, 32, 0.16, 0.4)
				box(K, SILVER, 14, 2.9 + row * 7.4, -1.7, 32, 0.2, 1.8)
			end
			-- a film of the car, round the corner of the door
			box(K, CHAR, 38, 5.6, -0.6, 11, 7, 0.5)
			neon(K, "#16324e", 38, 5.9, -0.7, 10.4, 6.4, 0.5)
			side(K, 38, 7.4, -1, 9, ORANGE, "#ffd0a0", "#0d1726")
			for i = 0, 5 do
				box(K, "#3f6d92", 38 + (i % 3) * 2 - 3, 6.6 - i * 0.12, -0.98, 2, 0.06, 0.04)
			end
			-- the back door
			for _, s in { -1, 1 } do
				box(K, SILVER, 48 + s * 3.2, 0, -0.5, 0.5, 9.2, 0.8)
			end
			hang(K, SILVER, 48, 9, -0.5, 6.9, 0.5, 0.8)
			box(K, "#1d7a4c", 48, 10, -0.6, 4, 1.4, 0.4)
			K:sign("EXIT", 48, 10.7, -0.84, 3, 1, "f", { ink = "#ffffff", glow = true })
			I.picture(K, 57.6, 9.6, -0.4, 7, 8, 5, GOLD)
		end)
		-- the desk
		K:at(CF(-40, 0, 28), function()
			solid(K, CREAM, 0, 0.1, 0, 18, 3.9, 4)
			box(K, CHAR, 0, 0.1, -2, 18.2, 0.6, 0.3)
			for i = 0, 19 do
				box(K, WALNUT, -8.4 + i * 0.885, 0.9, -2.08, 0.5, 2.8, 0.2)
			end
			neon(K, ORANGE, 0, 3.7, -2.1, 18, 0.12, 0.16)
			box(K, "#ffffff", 0, 4, 0, 18.8, 0.3, 4.8)
			box(K, GOLD, 0, 4, 0, 18.86, 0.08, 4.86)
			for _, x in { -5, 5 } do
				I.screen(K, x, 4.3, 0.4, 180, 3.4, 2)
				I.keyboard(K, x, 4.32, 1.7, 0)
				I.officeChair(K, x, 0.17, 5.4, 0, "#c9673a")
			end
			I.flowers(K, 0, 4.3, 0, 1.1, { ORANGE, "#ffffff", "#ffc65c" }, 4)
			K:layer("deco"):color(ORANGE)
			side(K, -8, 4.3, -1.2, 1.6, "#d3382b")
		end)
		-- the V12 in glass, and a cutaway brake on its stand
		plinth(K, -21, 24, 9, 11, 1.6)
		v12(K, -21, 1.6, 24, 25)
		I.glass(K, -21, 1.6, 24, 8.4, 6, 10.4)
		plinth(K, 24, 25, 7, 6, 2.6)
		K:at(CF(24, 2.6, 25) * ANG(0, rad(-28), 0), function()
			box(K, SILVER, 0, 0, 0.8, 0.8, 2.6, 0.6)
			K:at(CF(0, 2.7, 0.4) * ANG(rad(-90), 0, 0), function()
				cyl(K, "#7d8798", 0, 0, 0, 2.4, 0.4, 36)
				for i = 0, 17 do
					K:at(ANG(0, rad(i * 20), 0), function()
						cyl(K, "#4a5366", 0, 0.4, 1.7 + (i % 2) * 0.3, 0.12, 0.03, 8)
					end)
				end
				cyl(K, CHAR, 0, 0.4, 0, 1.1, 0.4, 24)
				for i = 0, 4 do
					K:at(ANG(0, rad(i * 72), 0), function()
						cyl(K, SILVER2, 0, 0.8, 0.66, 0.13, 0.4, 8)
					end)
				end
			end)
			box(K, "#e0a12c", 1.9, 1.9, 0.1, 1.5, 1.8, 1.5)
			K:sign("CORSO", 1.9, 2.8, -0.68, 1.3, 0.4, "f", { ink = "#ffffff" })
		end)

		-- side walls: left the lounge with a racing mural, right the paint and leather samples
		K:at(CF(-63.2, 0, 0) * ANG(0, rad(-90), 0), function() -- local x runs to... the front is at x = 39
			box(K, NIGHT, 0, 0, -0.2, 78, 22, 0.4)
			box(K, CHAR, 0, 0, -0.4, 78, 0.9, 0.5)
			neon(K, "#ffd9b0", 0, 20.6, -0.6, 78, 0.24, 0.3)
			box(K, SLATE, 4, 3, -0.5, 62, 15, 0.3)
			for i = 0, 6 do -- speed lines
				neon(K, ({ ORANGE, "#ffb45c", "#ff5a4a" })[i % 3 + 1], 8 + (i * 17) % 23, 6 + i * 1.6, -0.7, 18 + (i * 11) % 17, 0.16, 0.06)
			end
			side(K, -10, 4, -0.75, 30, "#e8edf3", nil, "#1c2233")
			side(K, 19, 9.4, -0.72, 22, ORANGE, nil, "#1c2233")
			K:sign("BORN ON THE COAST ROAD", 2, 16.4, -0.75, 42, 1.7, "f", { ink = "#f6e3b8", font = "Michroma" })
		end)
		K:at(CF(63.2, 0, 0) * ANG(0, rad(90), 0), function() -- local x = -z of the hall
			box(K, NIGHT, 0, 0, -0.2, 78, 22, 0.4)
			box(K, CHAR, 0, 0, -0.4, 78, 0.9, 0.5)
			neon(K, "#ffd9b0", 0, 20.6, -0.6, 78, 0.24, 0.3)
			box(K, CREAM, 4, 3, -0.5, 40, 14.6, 0.4)
			K:sign("PAINT TO SAMPLE", 4, 16.2, -0.8, 26, 1.6, "f", { ink = "#1c2233", font = "Michroma" })
			local hues = { "#d3382b", "#ff7a2e", "#ffc22e", "#8fd14a", "#1fa38a", "#2f8fe0", "#2b4bb8", "#7a48c0", "#e04c93", "#f4f5f7", "#9aa5b5", "#23283a" }
			for i = 0, 11 do
				for r = 0, 3 do
					local c = Color3.fromHex(hues[i + 1]):Lerp(if r < 2 then Color3.new(1, 1, 1) else Color3.new(), ({ 0.35, 0, 0.22, 0.45 })[r + 1])
					side(K, 4 - 17.6 + i * 3.2, 12.6 - r * 2.7, -0.76, 2.9, "#" .. c:ToHex(), nil, "#1c2233")
				end
			end
			for i = 0, 5 do -- hides on a rail
				K:at(CF(-30 + i * 1.7, 4, -1.4) * ANG(0, rad(18), 0), function()
					box(K, ({ "#a5562c", "#2a2c34", "#d9c4a0", "#7d1f2a", "#e9e4d8", "#4f6a5a" })[i + 1], 0, 0, 0, 1.4, 9, 0.24)
				end)
			end
			box(K, SILVER, -25.8, 13.2, -1.4, 12, 0.2, 0.2)
			-- a seat, a steering wheel
			K:at(CF(-26, 0, -5), function()
				cyl(K, CHAR, 0, 0.17, 0, 2.6, 0.4, 28)
				box(K, "#a5562c", 0, 1.2, 0, 3.2, 1, 3.2)
				K:at(CF(0, 2, 1.4) * ANG(rad(14), 0, 0), function()
					box(K, "#a5562c", 0, 0, 0, 3, 4.2, 0.8)
					box(K, "#8c4623", 0, 0.3, -0.42, 1.4, 3.6, 0.2)
					box(K, "#a5562c", 0, 4.3, 0, 1.6, 1, 0.7)
				end)
				for _, s in { -1, 1 } do
					box(K, "#8c4623", s * 1.6, 1.2, 0, 0.5, 1.6, 3.2)
				end
				box(K, SILVER, 0, 0.5, 0, 1.4, 0.8, 1.6)
			end)
		end)

		-- the lounge, front left
		I.rug(K, -50, 0.18, -25, 20, 16, { "#8a3d22", "#e9b27a", "#6d2f1c" })
		I.sofa(K, -58.6, 0.2, -25, 90, 3, "#c9673a", { throw = "#f3ede0" })
		I.armchair(K, -47, 0.2, -18.6, 0, "#e9e4d8", ORANGE)
		I.armchair(K, -53, 0.2, -18.6, 0, "#e9e4d8", ORANGE)
		I.roundTable(K, -50.6, 0.2, -26, 2.4, 1.7, "#1c2233", GOLD)
		for i = 0, 2 do
			box(K, ({ "#ff7a2e", "#e8edf3", "#2b4bb8" })[i + 1], -50.6 + (i - 1) * 0.3, 1.94 + i * 0.09, -26 + i * 0.12, 1.5, 0.09, 1.1)
		end
		I.floorLamp(K, -60.6, 0.2, -35.4, 9)
		I.palm(K, -60, 0.2, -13, 10, CHAR, 3)
		-- espresso bar along the front of the lounge
		solid(K, WALNUT, -45, 0.1, -36.2, 14, 3.7, 2.8)
		box(K, "#ffffff", -45, 3.8, -36.2, 14.6, 0.28, 3.4)
		neon(K, ORANGE, -45, 3.5, -34.7, 13.8, 0.12, 0.12)
		box(K, SILVER, -48, 4.08, -36.4, 3.6, 2.4, 1.9)
		box(K, "#d3382b", -48, 6.48, -36.4, 3.8, 0.3, 2.1)
		for i = 0, 2 do
			box(K, CHAR, -49 + i, 5, -35.2, 0.3, 0.3, 0.7)
			cyl(K, "#ffffff", -44 + i * 0.8, 4.08, -36.2, 0.26, 0.4, 12)
		end
		for i = 0, 3 do
			I.bottle(K, -41.6 + i * 0.7, 4.08, -36.8, i + 1, 1)
		end

		-- the counter for choosing trims, front right, with model cars under glass
		for i = 0, 2 do
			local x = 38 + i * 9
			plinth(K, x, -30, 6.4, 4, 3.2)
			K:at(CF(x, 3.3, -30), function()
				local col = ({ "#ffc22e", "#1fa38a", "#7a48c0" })[i + 1]
				K:layer("deco"):color(col):box(0, 0.36, 0, 4.4, 0.5, 1.9, { taper = 0.92 })
				K:color(CHAR):box(0.1, 0.86, 0, 2.2, 0.5, 1.6, { taper = 0.62 })
				K:color(col):box(0.1, 1.3, 0, 1.3, 0.06, 1)
				K:color(col):box(1.9, 0.86, 0, 0.5, 0.3, 1.8)
				for _, a in { -1.35, 1.3 } do
					for _, b in { -0.8, 0.8 } do
						K:at(CF(a, 0.4, b) * ANG(0, rad(90), 0), function()
							K:color(RUBBER):wheel(0, 0, 0, 0.4, 0.36, 16)
							K:color(SILVER2):wheel(0, 0, 0, 0.24, 0.4, 10)
						end)
					end
				end
				box(K, CHAR, 0, 0, 0, 5.2, 0.12, 2.8)
			end)
			I.glass(K, x, 3.26, -30, 6, 2.6, 3.6)
		end
		I.palm(K, 59.6, 0.2, -35, 11, CHAR, 8)
		I.palm(K, 60, 0.2, 34, 10, CHAR, 5)
		I.bench(K, 58.4, 0.2, -12, 90, 9, "#c9673a")
		for _, q in { { -40, 6, 14.8 }, { 40, 6, 14.8 } } do -- ropes on the side of the room
			local pts = {}
			for i = 0, 3 do
				local a = rad(210 + i * 40)
				pts[#pts + 1] = { q[1] + cos(a) * q[3], q[2] + sin(a) * q[3] }
			end
			I.ropes(K, 0.2, pts, "#8a2b2b")
		end

		-- the ceiling: black fins, and a ring of light over every car
		hang(K, CHAR, 0, 21.6, 0, 126.4, 0.4, 78.4)
		for i = 0, 25 do
			hang(K, "#262d40", 0, 20.2, -37.6 + i * 3, 126, 1.4, 0.3)
		end
		for i, q in { { 0, 2 }, { -40, 6 }, { 40, 6 } } do
			I.hoop(K, "#fff1dc", q[1], 18.4, q[2], 10, 0.8, 0.5, 48, "neon")
			I.hoop(K, SILVER, q[1], 18.9, q[2], 10.1, 1, 0.3, 48)
			I.hoop(K, ORANGE, q[1], 17.9, q[2], 6.4, 0.4, 0.4, 40, "neon")
			I.hoop(K, SILVER, q[1], 18.3, q[2], 6.5, 0.6, 0.24, 40)
			for k = 0, 3 do
				local a = rad(45 + k * 90)
				cyl(K, SILVER, q[1] + cos(a) * 9.6, 19, q[2] + sin(a) * 9.6, 0.07, 2.6, 6)
				cyl(K, SILVER, q[1] + cos(a) * 6.2, 18.4, q[2] + sin(a) * 6.2, 0.07, 3.2, 6)
			end
			_ = i
		end
		for _, x in { -20, 20 } do
			neon(K, "#fff1dc", x, 20, 0, 0.8, 0.24, 70)
		end
		-- the inside of the front: lintel, posts between the panes
		box(K, NIGHT, 0, 16.2, -38.9, 126, 5.4, 0.3)
		neon(K, ORANGE, 0, 16.2, -38.7, 126, 0.16, 0.2)
		for _, s in { -1, 1 } do
			I.camera(K, s * 61, 19, 37, if s > 0 then -135 else 135)
		end
		return K
	end
	function T.SH_Table(MK)
		local K = I.begin(MK, "SH_Table")
		K:size(23, 23, 2)
		cyl(K, CHAR, 0, 0.1, 0, 11, 0.3, 48)
		I.hoop(K, ORANGE, 0, 0.16, 0, 11.1, 0.3, 0.14, 48, "neon")
		cyl(K, SILVER, 0, 0.4, 0, 10.8, 0.06, 48)
		cyl(K, "#39435a", 0, 0.46, 0, 10.4, 0.04, 48)
		I.hoop(K, GOLD, 0, 0.5, 0, 8, 0.12, 0.01, 48)
		for i = 0, 23 do
			K:at(ANG(0, rad(i * 15), 0), function()
				box(K, "#566179", 0, 0.5, 9.2, 0.1, 0.01, 2)
			end)
		end
		return K
	end
	function T.SH_Pane(MK) -- 15.4 wide, 16 high, in its frame; stands at y = 0.2
		local K = I.begin(MK, "SH_Pane")
		K:size(16, 2, 17)
		I.glass(K, 0, 0, 0, 15.2, 15.8, 0.3)
		for _, q in { { -4.8, 3 }, { 4, 8 } } do -- reflections
			K:layer("clear"):color("#ffffff")
			face(K, V(q[1], 1, -0.2), V(q[1] + 1.6, 1, -0.2), V(q[1] + 1.6 + q[2], 14, -0.2), V(q[1] + q[2], 14, -0.2), V(0, 0, -1))
		end
		K:sign("CORSO MARINA", 0, 4, -0.22, 9, 1, "f", { ink = "#ffffff", font = "Michroma" })
		return K
	end
	function T.SH_PaneBroken(MK)
		local K = I.begin(MK, "SH_PaneBroken")
		K:size(16, 8, 17)
		local rng = Random.new(5)
		K:layer("clear"):color("#dff2fa")
		local function shard(a, b, c)
			K:tri(a, b, c)
			K:tri(c, b, a)
		end
		for i = 0, 9 do -- what is left along the frame
			local x = -7.6 + i * 1.52
			shard(V(x, 0, 0), V(x + 1.5, 0, 0), V(x + rng:NextNumber(0.2, 1.3), rng:NextNumber(1, 3.6), 0))
			shard(V(x, 15.8, 0), V(x + 1.5, 15.8, 0), V(x + rng:NextNumber(0.2, 1.3), 15.8 - rng:NextNumber(1, 4.4), 0))
		end
		for i = 0, 7 do
			for _, s in { -1, 1 } do
				shard(V(s * 7.6, i * 2, 0), V(s * 7.6, i * 2 + 1.9, 0), V(s * (7.6 - rng:NextNumber(0.7, 2.6)), i * 2 + rng:NextNumber(0.3, 1.6), 0))
			end
		end
		for _ = 1, 46 do -- on the floor, mostly inside
			local x, z, r, a = rng:NextNumber(-7.4, 7.4), rng:NextNumber(-1.6, 5.4), rng:NextNumber(0.2, 0.8), rng:NextNumber(0, 6)
			K:color(if rng:NextNumber() < 0.5 then "#dff2fa" else "#b9dcea")
			K:layer("deco")
			P.tri(K, V(x, 0.05, z), V(x + cos(a) * r, 0.05, z + sin(a) * r), V(x + cos(a + 1.3) * r * 0.8, 0.05, z + sin(a + 1.3) * r * 0.8), V(0, 1, 0))
		end
		return K
	end
	function T.SH_Shutter(MK, up)
		local K = I.begin(MK, "SH_Shutter" .. (if up then "Up" else ""))
		K:size(17, 3, 19)
		for _, s in { -1, 1 } do
			box(K, CHAR, s * 7.8, 0, 0, 0.6, 16, 1.4)
		end
		hang(K, "#39435a", 0, if up then 14.2 else 15, 0, 16, if up then 2 else 1.2, 2)
		for i = 0, (if up then 0 else 14) do
			hang(K, if i % 2 == 0 then "#97a3b4" else "#8a96a8", 0, (if up then 13.4 else 1) + i, 0, 15, 0.94, 0.5)
			hang(K, "#7a8698", 0, (if up then 13.3 else 0.9) + i, 0, 15, 0.14, 0.6)
		end
		for i = 0, 9 do
			hang(K, if i % 2 == 0 then "#f2b233" else CHAR, -6.75 + i * 1.5, if up then 12.4 else 0, 0, 1.5, 0.9, 0.7)
		end
		if not up then
			K:sign("DELIVERIES", 0, 9, -0.34, 9, 1.4, "f", { ink = "#23283a", font = "Michroma" })
		end
		return K
	end
	function T.SH_ShutterUp(MK)
		return T.SH_Shutter(MK, true)
	end
	function T.SH_Door(MK, open) -- 6 wide, 9 high; the street side is +z
		local K = I.begin(MK, "SH_Door" .. (if open then "Open" else ""))
		K:size(8, 8, 10)
		K:at(CF(-3, 0, 0) * ANG(0, rad(if open then 98 else 0), 0) * CF(3, 0, 0), function()
			box(K, "#56627a", 0, 0.05, 0, 5.9, 8.9, 0.5)
			for _, s in { -1, 1 } do
				box(K, "#64718a", 0, 0.7, s * 0.28, 4.8, 3.4, 0.1)
				box(K, "#64718a", 0, 4.8, s * 0.28, 4.8, 3.5, 0.1)
				box(K, SILVER2, 2.3, 4.2, s * 0.4, 0.5, 0.9, 0.3)
				hang(K, SILVER2, 1.9, 4.5, s * 0.6, 1.2, 0.2, 0.2)
			end
			box(K, "#d3382b", 0, 4.1, -0.44, 5, 0.5, 0.3)
			K:sign("STAFF ONLY", 0, 6.8, 0.36, 3.4, 0.9, "k", { ink = "#ffffff", board = "#d3382b" })
		end)
		return K
	end
	function T.SH_DoorOpen(MK)
		return T.SH_Door(MK, true)
	end
	function T.SH_Keys(MK, open) -- on the wall z = 0, looking to -z; its middle at the origin, 5 x 6
		local K = I.begin(MK, "SH_Keys" .. (if open then "Open" else ""))
		K:size(12, 8, 7)
		K:at(CF(0, -3, 0), function()
			box(K, "#39435a", 0, 0, -0.1, 5.2, 6, 0.2)
			for _, s in { -1, 1 } do
				box(K, "#4a566f", s * 2.55, 0, -0.7, 0.2, 6, 1.4)
			end
			hang(K, "#4a566f", 0, 5.8, -0.7, 5.3, 0.24, 1.4)
			box(K, "#4a566f", 0, 0, -0.7, 5.3, 0.24, 1.4)
			neon(K, "#ffe2c4", 0, 5.6, -0.4, 4.6, 0.12, 0.3)
			for r = 0, 3 do
				box(K, GOLD, 0, 1.5 + r * 1.2, -0.3, 4.6, 0.08, 0.2)
				for i = 0, 6 do
					if not (open and r == 2 and i == 3) then -- the one that was taken
						local x = -1.95 + i * 0.65
						box(K, SILVER2, x, 1.1 + r * 1.2, -0.36, 0.08, 0.4, 0.06)
						box(K, ({ "#d3382b", ORANGE, "#ffc22e", "#1fa38a", "#2f8fe0", "#f4f5f7", "#23283a" })[(i + r * 3) % 7 + 1], x, 0.72 + r * 1.2, -0.38, 0.34, 0.44, 0.14)
					end
				end
			end
			if not open then
				box(K, "#56627a", 0, 0.1, -1.5, 5.1, 5.8, 0.24)
				box(K, "#46526a", 0, 0.7, -1.66, 4.1, 4.6, 0.12)
				K:at(CF(-1.1, 3.1, -1.7) * ANG(rad(-90), 0, 0), function() -- the dial
					cyl(K, CHAR, 0, 0, 0, 0.9, 0.2, 28)
					cyl(K, SILVER2, 0, 0.2, 0, 0.6, 0.24, 24)
					cyl(K, ORANGE, 0, 0.44, 0, 0.1, 0.05, 8)
				end)
				box(K, SILVER2, 1.2, 2.5, -1.9, 0.3, 1.4, 0.3)
				neon(K, "#ff4a38", 1.2, 4.4, -1.72, 0.4, 0.2, 0.08)
			else
				K:at(CF(-2.6, 0, -1.4) * ANG(0, rad(-112), 0) * CF(2.6, 0, -0.1), function()
					box(K, "#56627a", 0, 0.1, 0, 5.1, 5.8, 0.24)
					box(K, "#46526a", 0, 0.7, 0.16, 4.1, 4.6, 0.12)
				end)
				neon(K, "#3ddc7e", 2.2, 5.2, -1.42, 0.4, 0.2, 0.08)
			end
		end)
		return K
	end
	function T.SH_KeysOpen(MK)
		return T.SH_Keys(MK, true)
	end

	T.LIST = { "SH_Hall", "SH_Table", "SH_Pane", "SH_PaneBroken", "SH_Shutter", "SH_ShutterUp", "SH_Door", "SH_DoorOpen", "SH_Keys", "SH_KeysOpen" }
	function T.build(name, MK)
		return I.split(T[name](MK))
	end
	return T
end
