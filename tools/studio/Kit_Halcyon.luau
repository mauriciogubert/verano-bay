-- Kit_Halcyon: the insides of Halcyon Tower. HL_Lobby (street level) and HL_Suite (the collector's floor) are drawn in
-- the tower's plan: x, z from its middle, front = -Z, y = 0 their own floor. HL_Cabinet, HL_Watch1..6 and HL_Safe /
-- HL_SafeOpen are single pieces that BuildHalcyon puts in place.
--   local H = require(...Kit_Halcyon:Clone())(require(...KitInterior:Clone()))   H.build(name, MK) -> K
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi

return function(I)
	local box, hang, solid, neon, glass, cyl = I.box, I.hang, I.solid, I.neon, I.glass, I.cyl
	local T = {}
	T.LOBBY = { x = 40, z0 = -74, z1 = -14, h = 24 }

	-- a big clock face let into the floor
	local function floorClock(K, x, y, z, r)
		I.flat(K, I.DARK, x, y, z, 0, r, 64)
		I.flat(K, I.GOLD, x, y + 0.012, z, r * 0.94, r * 0.965, 64)
		I.flat(K, I.CREAM, x, y + 0.012, z, r * 0.66, r * 0.92, 64)
		I.flat(K, I.GOLD, x, y + 0.02, z, r * 0.64, r * 0.665, 64)
		I.flat(K, I.GREEN, x, y + 0.012, z, 0, r * 0.62, 48)
		for i = 0, 59 do
			K:at(CF(x, y + 0.02, z) * ANG(0, rad(i * 6), 0), function()
				local five = i % 5 == 0
				box(K, if five then I.GOLD3 else I.DARK, 0, 0, -r * (if five then 0.79 else 0.88), if five then r * 0.035 else r * 0.012, 0.012, r * (if five then 0.2 else 0.05))
			end)
		end
		for i = 0, 11 do -- a star in the middle
			K:at(CF(x, y + 0.03, z) * ANG(0, rad(i * 30), 0), function()
				local l = if i % 3 == 0 then r * 0.6 else r * 0.4
				K:layer("deco"):color(I.GOLD2):tri(V(0, 0, 0), V(0, 0, -l), V(-r * 0.06, 0, -r * 0.09))
				K:color(I.GOLD3):tri(V(0, 0, 0), V(r * 0.06, 0, -r * 0.09), V(0, 0, -l))
			end)
		end
	end

	-- the works of a giant watch, standing on a plinth
	local function movement(K, x, y, z)
		solid(K, I.DARK, x, y, z, 9, 1, 5)
		box(K, I.GOLD, x, y + 1, z, 8.4, 0.25, 4.4)
		solid(K, I.INK, x, y + 1.25, z, 7.8, 1.6, 3.8)
		box(K, I.GOLD2, x, y + 1.7, z - 1.95, 4, 0.7, 0.08)
		local G = function(col, gx, gy, gz, r, teeth, spokes, turn)
			K:at(CF(x + gx, y + gy, z + gz) * ANG(rad(-90), 0, 0), function()
				I.gear(K, col, 0, 0, 0, r, 0.45, teeth, spokes, turn)
			end)
		end
		G(I.GOLD, 0, 7.4, 0.5, 4.4, 36, 5, 0)
		G("#b87a52", 3.9, 5.1, -0.35, 1.9, 18, 4, 8)
		G(I.STEEL2, -3.7, 5.4, -0.35, 2.3, 20, 5, 4)
		G(I.GOLD2, -1.2, 10.7, -0.6, 1.7, 16, 4, 0)
		G("#b87a52", 2.6, 10.2, 1, 2.1, 20, 6, 10)
		G(I.STEEL2, 0.4, 7.2, -1, 1.1, 12, 3, 0)
		for _, r in { { 2.1, -1.2 }, { 2.5, -1.2 }, { 1.7, -1.2 } } do -- the hair spring
			K:at(CF(x + 0.4, y + 7.2, z + r[2]) * ANG(rad(-90), 0, 0), function()
				I.hoop(K, "#3f8fd0", 0, 0, 0, r[1], 0.07, 0.1, 28)
			end)
		end
		for _, s in { -1, 1 } do
			solid(K, I.GOLD3, x + s * 2.2, y + 2.8, z + 1.2, 0.5, 5.5, 0.5)
		end
		neon(K, I.WARM, x, y + 2.86, z - 1.4, 6.8, 0.1, 0.2)
	end

	local function reception(K, y, z)
		-- a curved desk: middle of its circle behind it
		local r, n, span = 15, 14, 84
		for i = 0, n - 1 do
			local a = -span / 2 + (i + 0.5) * span / n
			K:at(CF(0, y, z + r) * ANG(0, rad(-a), 0), function()
				local w = 2 * r * math.tan(rad(span / n / 2)) + 0.06
				solid(K, I.DARK, 0, 0, -r + 1, w, 3.3, 1.4)
				box(K, I.GOLD, 0, 0, -r + 0.9, w, 0.35, 1.6)
				for f = -1, 1 do
					box(K, if f == 0 then I.GOLD2 else I.GOLD, f * w / 3, 0.5, -r + 0.26, 0.22, 2.6, 0.12)
				end
				neon(K, I.WARM, 0, 3.12, -r + 0.18, w, 0.1, 0.12)
				K:layer("solid"):color(I.CREAM):box(0, 3.3, -r + 0.9, w + 0.02, 0.28, 2, { bottom = true })
				hang(K, I.OAK, 0, 2.4, -r + 2.4, w, 0.2, 2)
			end)
		end
		for _, s in { -1, 1 } do
			I.screen(K, s * 4, y + 2.6, z + 2.6, 180 - s * 16, 2.2, 1.4)
			I.keyboard(K, s * 3.9, y + 2.6, z + 3.4, 180 - s * 16)
			I.officeChair(K, s * 4, y, z + 6, 180 + s * 10, I.GREEN)
		end
		I.flowers(K, 0, y + 3.58, z + 0.8, 0.85, { "#f4efe4", "#e8b7b0", "#f1d9a0" }, 4)
		K:layer("deco"):color(I.GOLD2):blob(-7.6, y + 3.75, z + 2.7, 0.26, 0.2, 0.26, 1, 0)
		cyl(K, I.GOLD, -7.6, y + 3.58, z + 2.7, 0.32, 0.08, 14)
		I.tableLamp(K, 8.6, y + 3.58, z + 3.4, I.WINE)
	end

	function T.HL_Lobby(MK)
		local K = I.begin(MK, "HL_Lobby")
		local L = T.LOBBY
		local X, Z0, Z1, H = L.x, L.z0, L.z1, L.h
		K:size(80, 62, 26)
		I.tiles(K, -X, X, Z0, Z1, 0.02, 5, "#ece4d6", "#dccfba")
		-- the way in: a runner from the doors to the desk
		box(K, I.WINE, 0, 0.04, -66.5, 9, 0.05, 13)
		for _, s in { -1, 1 } do
			box(K, I.GOLD, s * 4.2, 0.09, -66.5, 0.25, 0.012, 13)
		end
		floorClock(K, 0, 0.07, -48, 12.5)
		-- walls
		K:at(CF(0, 0, Z1), function() -- back: lifts left and right of the desk
			I.wall(K, 2 * X, H, { n = 8, field = I.GREEN, holes = { { -37, -15 }, { -14, 14 }, { 15, 37 } }, free = 13.1 })
			for i, x in { -32, -20, 20, 32 } do
				K:at(CF(x, 0, 0), function()
					I.lift(K, if x == 20 then "liftroof" else "deco", { floor = ({ 70, -30, 20, -60 })[i] })
				end)
			end
			-- the feature wall behind the desk
			box(K, I.DARK, 0, 0, -0.6, 27, 17.6, 1.2)
			for i = 0, 26 do
				box(K, if i % 2 == 0 then "#27344a" else "#1a2230", -13 + i, 0.4, -1.3, 0.62, 16.8, 0.24)
			end
			for _, s in { -1, 1 } do
				box(K, I.GOLD, s * 13.6, 0, -0.8, 0.5, 18, 1.8)
				neon(K, I.WARM, s * 13.2, 0.4, -1.55, 0.14, 17, 0.14)
			end
			hang(K, I.GOLD, 0, 17.6, -0.8, 27.7, 0.5, 1.8)
			K:sign("HALCYON", 0, 14.4, -1.7, 20, 3.2, "f", { ink = "#ffdf9a", glow = true, font = "Michroma" })
			K:sign("RESIDENCES  \u{B7}  COLLECTION  \u{B7}  SKY TERRACE", 0, 12.4, -1.7, 18, 0.9, "f", { ink = "#e6bf6a", glow = true, font = "Gotham" })
			K:at(CF(0, 8.2, -1.7) * ANG(rad(-90), 0, 0), function() -- a clock without numerals
				I.hoop(K, I.GOLD, 0, 0, 0, 2.9, 0.3, 0.3, 40)
				I.hoop(K, I.WARM, 0, 0.02, 0, 2.65, 0.12, 0.16, 40, "neon")
				for i = 0, 11 do
					K:at(ANG(0, rad(i * 30), 0), function()
						box(K, I.GOLD2, 0, 0, 2.15, if i % 3 == 0 then 0.24 else 0.12, 0.12, if i % 3 == 0 then 0.7 else 0.4)
					end)
				end
				for _, q in { { 58, 1.3, 0.22 }, { -62, 1.9, 0.15 } } do
					K:at(ANG(0, rad(q[1]), 0), function()
						box(K, "#fff3d8", 0, 0.12, q[2] / 2 - 0.1, q[3], 0.08, q[2] + 0.3)
					end)
				end
			end)
		end)
		for _, s in { -1, 1 } do -- sides
			K:at(CF(s * X, 0, (Z0 + Z1) / 2) * ANG(0, rad(90 * s), 0), function()
				-- local x runs along the wall; -z looks into the room
				I.wall(K, Z1 - Z0, H, { n = 5, field = I.GREEN })
				for i = -1, 1 do
					I.picture(K, i * 12, 7.4, -0.78, 6.4, 7.4, (i + 2) + (if s > 0 then 3 else 0))
					neon(K, "#ffe9c4", i * 12, 16.6, -1.5, 3.4, 0.12, 0.3)
					hang(K, I.GOLD, i * 12, 16.7, -1.1, 3.8, 0.22, 1.2)
				end
				for _, x in { -18, -6, 6, 18 } do
					I.sconce(K, x, 8.6, -0.8)
				end
			end)
			-- inside of the front wall
			K:at(CF(s * 32.6, 0, Z0) * ANG(0, pi, 0), function()
				I.wall(K, 14.8, H, { n = 1 })
			end)
		end
		hang(K, I.CREAM, 0, 20.6, Z0 + 0.2, 50, H - 20.6, 0.4)
		I.coffers(K, -X, X, Z0, Z1, H - 0.1, 13, { skip = function(x, z)
			return math.abs(x) < 9 and math.abs(z + 48) < 9
		end })
		I.chandelier(K, 0, 13.4, H - 0.2, -48, 7, 3)
		for _, s in { -1, 1 } do
			for _, z in { -66, -47, -28 } do
				I.column(K, s * 19, 0, z, H - 0.1, 1.5)
			end
		end
		movement(K, 0, 0, -48)
		I.ropes(K, 0, { { -7, -54 }, { -8.6, -48 }, { -7, -42 } })
		I.ropes(K, 0, { { 7, -54 }, { 8.6, -48 }, { 7, -42 } })
		reception(K, 0, -31)
		-- lounge on the left
		I.rug(K, -30, 0.05, -46, 16, 20, { I.NAVY, I.GOLD, I.NAVY, "#d9cba8", "#31508c" })
		I.sofa(K, -36, 0, -46, -90, 4, "#2f6d5c", { throw = I.GOLD2 })
		I.armchair(K, -25, 0, -49.5, 90, "#d9cdb8", I.WINE)
		I.armchair(K, -25, 0, -43, 90, "#d9cdb8", I.WINE)
		I.roundTable(K, -30.4, 0, -46.2, 2.3, 1.7, "#1f2836")
		I.flowers(K, -30.4, 1.7, -46.2, 0.5, { "#e8b7b0", "#f4efe4" }, 8)
		for i, c in { "#c4502f", "#24386a", "#e8e0d0" } do
			K:at(CF(-29.4, 1.66 + i * 0.05, -47.4) * ANG(0, i * 0.3, 0), function()
				box(K, c, 0, 0, 0, 0.9, 0.05, 1.2)
			end)
		end
		I.floorLamp(K, -36.6, 0, -53.4, 7)
		I.floorLamp(K, -36.6, 0, -38.6, 7)
		-- showcase and a second seat on the right
		for i, z in { -60, -53, -46 } do
			I.vitrine(K, 33.5, 0, z, 3.4, 3.4, 3, { cloth = I.NAVY })
		end
		I.bench(K, 27.6, 0, -53, 90, 8, I.WINE)
		I.rug(K, 31, 0.05, -34, 15, 10, { I.WINE, I.GOLD, I.WINE })
		I.sofa(K, 31, 0, -30.4, 0, 3, "#31508c", { throw = I.CREAM })
		I.roundTable(K, 31, 0, -35.4, 1.7, 1.6, I.CREAM)
		I.tableLamp(K, 31, 1.6, -35.4, I.WINE)
		for i, p in { { -37, -70 }, { 37, -70 }, { -37, -18.5 }, { 37, -18.5 }, { -26, -58.5 }, { 26, -26 } } do
			I.palm(K, p[1], 0, p[2], 9 + (i % 3), if i % 2 == 0 then I.GREEN else I.DARK, i)
		end
		-- the concierge's trolley
		K:at(CF(-14.5, 0, -24) * ANG(0, rad(24), 0), function()
			hang(K, I.WINE, 0, 0.7, 0, 5, 0.3, 2.8)
			for _, a in { -1, 1 } do
				for _, b in { -1, 1 } do
					cyl(K, I.GOLD, a * 2.3, 0.9, b * 1.2, 0.1, 5, 8)
					K:layer("deco"):color(I.INK):wheel(a * 2, 0.35, b * 1.1, 0.35, 0.2, 10)
				end
				box(K, I.GOLD, a * 2.3, 5.8, 0, 0.2, 0.2, 2.6)
			end
			hang(K, I.GOLD, 0, 5.8, 0, 4.6, 0.2, 0.2)
			solid(K, "#7a4a28", -0.8, 1, 0, 2.6, 1.5, 1.8)
			box(K, I.GOLD2, -0.8, 1.6, -0.94, 0.5, 0.3, 0.08)
			box(K, "#24386a", -0.5, 2.5, 0, 2, 1, 1.5)
			box(K, "#c9b48a", 1.4, 1, 0, 1.2, 2.2, 1.6)
		end)
		-- outside: the doorway
		for _, s in { -1, 1 } do
			I.palm(K, s * 13.4, 0, -78.2, 8.4, I.DARK, 20 + s)
			I.ropes(K, 0, { { s * 6.2, -76.5 }, { s * 6.2, -80.5 }, { s * 6.2, -84.5 } })
		end
		box(K, I.WINE, 0, -0.02, -80, 11, 0.09, 12)
		-- the glass front: mullions, panes, three open double doors
		for i = 0, 7 do
			local x = -24.5 + i * 7
			solid(K, "#1b2130", x, 0, -74.6, 0.7, 20.4, 0.9)
			box(K, I.GOLD, x, 0, -75.12, 0.24, 20.4, 0.14)
		end
		hang(K, "#1b2130", 0, 10, -74.6, 49.6, 0.8, 0.9)
		hang(K, I.GOLD, 0, 10.3, -75.12, 49.6, 0.22, 0.14)
		for i = 0, 6 do
			local x = -21 + i * 7
			glass(K, x, 10.8, -74.6, 6.4, 9.6, 0.14)
			if i < 2 or i > 4 then
				glass(K, x, 0.4, -74.6, 6.4, 9.6, 0.14)
				box(K, I.GOLD, x, 0, -74.6, 6.4, 0.4, 0.5)
			else
				for _, s in { -1, 1 } do
					K:at(CF(x + s * 3, 0, -74.2) * ANG(0, rad(s * -80), 0), function()
						glass(K, -s * 1.4, 0.4, 0, 2.6, 9, 0.12)
						box(K, I.GOLD, -s * 1.4, 0.05, 0, 2.8, 0.4, 0.24)
						hang(K, I.GOLD, -s * 1.4, 9.3, 0, 2.8, 0.4, 0.24)
						hang(K, I.GOLD2, -s * 2.3, 3.2, -0.3, 0.14, 2.8, 0.14)
						hang(K, I.GOLD2, -s * 2.3, 3.2, 0.3, 0.14, 2.8, 0.14)
					end)
				end
			end
		end
		-- canopy
		hang(K, "#1b2130", 0, 11.2, -80.4, 23, 1.3, 11)
		hang(K, I.GOLD, 0, 11.1, -80.4, 23.5, 0.3, 11.5)
		neon(K, "#22c1ea", 0, 11.6, -86.02, 23.6, 0.3, 0.2)
		for i = -4, 4 do
			for k = 0, 3 do
				K:layer("neon"):color("#ffe2b0"):cyl(i * 2.4, 11, -76.6 - k * 2.5, 0.32, 0.12, 10, { bottom = true })
			end
		end
		K:sign("HALCYON TOWER", 0, 11.95, -86.1, 14, 1.1, "f", { ink = "#ffdf9a", glow = true, font = "Michroma" })
		return K
	end

	function T.HL_Suite(MK)
		local K = I.begin(MK, "HL_Suite")
		K:size(150, 150, 24)
		local C = 22.4
		-- floors: dark planks and marble galleries in front, marble behind
		I.planks(K, -44, 44, -73.6, 15.2, 0.22, 1.5, { "#6a4327", "#734a2c", "#5f3b21", "#6f4629" }, 7)
		for _, s in { -1, 1 } do
			local a, b = s * 59.3 - 14.6, s * 59.3 + 14.6
			I.tiles(K, a, b, -73.6, 15.2, 0.2, 4.6, "#2b3547", "#232c3b", I.INK, I.GOLD)
		end
		I.tiles(K, -73.6, 73.6, 16.8, 73.6, 0.2, 6, "#ece4d6", "#dfd4c2")
		-- ceilings
		I.coffers(K, -44, 44, -73.6, 15.2, C, 14.6, { beam = "#4c3020", field = "#d9cfbd", skip = function(x, z)
			return math.abs(x) < 12 and math.abs(z + 36) < 12
		end })
		for _, s in { -1, 1 } do
			I.coffers(K, s * 59 - 15, s * 59 + 15, -73.6, 15.2, C, 14.8, { beam = "#2a3446", field = "#39455c" })
		end
		I.coffers(K, -73.6, 73.6, 16.8, 73.6, C, 14.4)
		-- window frames
		for i = -4, 4 do
			for _, z in { -73.6, 73.6 } do
				if not (z < 0 and i == 0) then
					box(K, "#1b2130", i * 16, 0, z, 1, C + 1.6, 1.6)
					box(K, I.GOLD, i * 16, 0, z - 0.86 * math.sign(z), 0.3, C + 1.6, 0.14)
				end
			end
			for _, x in { -73.6, 73.6 } do
				box(K, "#1b2130", x, 0, i * 16, 1.6, C + 1.6, 1)
				box(K, I.GOLD, x - 0.86 * math.sign(x), 0, i * 16, 0.14, C + 1.6, 0.3)
			end
		end
		for _, s in { -1, 1 } do
			hang(K, "#1b2130", s * 41, 0.2, -73.8, 65, 0.9, 1.2)
			box(K, "#1b2130", 0, 0.2, s * 73.8 + (if s < 0 then 400 else 0), 147, 0.9, 1.2)
			box(K, "#1b2130", s * 73.8, 0.2, 0, 1.2, 0.9, 147)
			-- the entry bay
			box(K, I.GOLD, s * 8, 0.2, -74.4, 0.9, 13.8, 1.6)
		end
		box(K, I.GOLD, 0, 0.2, -74.4, 0.8, 13.8, 1.4)
		hang(K, I.GOLD, 0, 14, -74.4, 16.9, 0.9, 1.6)
		-- galleries: columns, a lintel with a hidden light
		for _, s in { -1, 1 } do
			for _, z in { -60, -38, -16, 6 } do
				I.column(K, s * 44, 0.2, z, C - 1.6, 1.35, { col = "#e9e0d0" })
			end
			hang(K, "#4c3020", s * 44, C - 2, -29.2, 3, 2.4, 88.8)
			hang(K, I.GOLD, s * 44, C - 2.3, -29.2, 3.4, 0.35, 88.8)
			neon(K, I.WARM, s * 45.9, C - 2, -29.2, 0.2, 0.16, 86)
			I.rug(K, s * 52.5, 0.24, -32, 6, 66, { I.WINE, I.GOLD, I.WINE, "#8f3142" })
			for _, z in { -49, -27, -5 } do
				I.bench(K, s * 47.6, 0.2, z, 90, 6, I.GREEN)
			end
			for i, z in { -70, 11 } do
				I.palm(K, s * 70, 0.2, z, 9 + i, I.DARK, i * 3 + s)
			end
		end
		-- centre: runner, sunk-in light ring, round lounge under a chandelier
		I.rug(K, 0, 0.24, -63.5, 9, 17, { I.WINE, I.GOLD, I.WINE })
		I.flat(K, I.DARK, 0, 0.25, -36, 0, 15, 56)
		I.flat(K, I.GOLD, 0, 0.262, -36, 14.2, 14.6, 56)
		I.flat(K, "#d9cba8", 0, 0.262, -36, 0, 12.6, 48)
		I.flat(K, I.NAVY, 0, 0.274, -36, 0, 12, 48)
		for i = 0, 15 do
			K:at(CF(0, 0.286, -36) * ANG(0, rad(i * 22.5), 0), function()
				K:layer("deco"):color(if i % 2 == 0 then I.GOLD2 else "#31508c"):tri(V(0, 0, 0), V(1.4, 0, -5), V(0, 0, -11))
				K:color(if i % 2 == 0 then I.GOLD3 else "#1c2c56"):tri(V(0, 0, 0), V(0, 0, -11), V(-1.4, 0, -5))
			end)
		end
		for i, a in { 90, 142, 218, 270 } do
			K:at(CF(0, 0.2, -36) * ANG(0, rad(a), 0), function()
				I.sofa(K, 0, 0, 9, 0, 2, if i % 3 == 1 then "#2f6d5c" else "#d9cdb8", { throw = if i % 3 == 1 then I.GOLD2 else I.WINE })
			end)
		end
		I.roundTable(K, 0, 0.2, -36, 3, 1.8, I.CREAM)
		I.flowers(K, 0, 2, -36, 0.7, { "#e0762c", "#f4efe4", "#f1c54a" }, 3)
		I.chandelier(K, 0, 13.6, C + 1, -36, 6.4, 3)
		I.hoop(K, "#4c3020", 0, C - 0.2, -36, 11, 1.4, 1.4, 48)
		I.hoop(K, I.WARM, 0, C - 0.05, -36, 10, 0.3, 0.16, 48, "neon")
		I.piano(K, -29, 0.2, -52, 150)
		-- telescope by the glass
		K:at(CF(27, 0.2, -66), function()
			for i = 0, 2 do
				K:at(ANG(0, rad(i * 120), 0) * ANG(rad(16), 0, 0), function()
					box(K, I.OAK, 0, 0, -1.5, 0.2, 5, 0.2)
				end)
			end
			K:at(CF(0, 5.2, 0) * ANG(rad(-20), 0, 0), function()
				K:at(ANG(rad(-90), 0, 0), function()
					cyl(K, I.GOLD, 0, -1.8, 0, 0.36, 4.4, 14, { r2 = 0.5, bottom = true })
					cyl(K, I.INK, 0, 2.4, 0, 0.58, 0.4, 14)
					cyl(K, I.INK, 0, -2.4, 0, 0.18, 0.7, 10, { bottom = true })
				end)
			end)
		end)
		I.armchair(K, 33, 0.2, -61, 200, "#7a4a28", I.CREAM)
		I.roundTable(K, 29.5, 0.2, -60, 1.1, 2.1, I.WALNUT)
		I.bottle(K, 29.6, 2.3, -60.2, 1)
		-- wall between the rooms; opening x -9..9
		local wood = { field = "#5e3b24", back = "#4a2d1b", pilaster = "#6d4629", dado = "#3a2316" }
		for _, s in { -1, 1 } do
			K:at(CF(s * 41.4, 0.2, 15.2), function()
				I.wall(K, 64.6, C - 0.2, { n = 6, field = wood.field, back = wood.back, pilaster = wood.pilaster, dado = wood.dado })
			end)
			K:at(CF(s * 41.4, 0.2, 16.8) * ANG(0, pi, 0), function()
				I.wall(K, 64.6, C - 0.2, { n = 6, field = I.GREEN })
				I.picture(K, 0, 6, -0.78, 13, 8.6, if s < 0 then 3 else 1)
				I.picture(K, -20, 6.6, -0.78, 7, 7.4, if s < 0 then 5 else 4)
				I.picture(K, 20, 6.6, -0.78, 7, 7.4, if s < 0 then 2 else 6)
				for _, x in { -20, 0, 20 } do
					hang(K, I.GOLD, x, 15.6, -1.1, 4, 0.22, 1.2)
					neon(K, "#ffe9c4", x, 15.5, -1.5, 3.6, 0.12, 0.3)
				end
			end)
			box(K, I.GOLD, s * 9, 0.2, 16, 0.6, 13.2, 2.2)
		end
		hang(K, "#4a2d1b", 0, 13, 16, 18, C - 13, 1.6)
		hang(K, I.GOLD, 0, 13, 16, 18.6, 0.6, 2.2)
		K:sign("THE HALCYON COLLECTION", 0, 17, 15.1, 15, 1.6, "f", { ink = "#ffdf9a", glow = true, font = "Michroma" })
		-- left of it: the library with a fire in the middle
		I.library(K, -36.5, 0.2, 14.6, 10, 15, 3)
		I.library(K, -18, 0.2, 14.6, 10, 15, 5)
		K:at(CF(-27.2, 0.2, 14.6), function()
			for _, s in { -1, 1 } do
				solid(K, I.CREAM, s * 3.1, 0, -1.6, 1.6, 5, 3.2)
				box(K, I.GOLD, s * 3.1, 4.4, -3.24, 1.7, 0.3, 0.1)
			end
			hang(K, I.CREAM, 0, 5, -1.7, 8.6, 0.7, 3.8, "solid")
			solid(K, "#e2d8c8", 0, 5.7, -1.1, 7.6, 9.3, 2.2)
			box(K, "#1a1614", 0, 0, -0.4, 4.6, 5, 0.6)
			box(K, "#2b2521", 0, 0, -1.8, 4.6, 0.4, 2.6)
			for i = 0, 2 do
				K:at(CF(-0.9 + i * 0.9, 0.7 + (i % 2) * 0.35, -1.6) * ANG(0, 0.4 - i * 0.4, 0), function()
					K:layer("deco"):color("#4b2f1d"):wheel(0, 0, 0, 0.28, 2.4, 8)
				end)
			end
			for i, c in { "#ff7a1a", "#ffb347", "#ff5a14", "#ffd27a", "#ff8a2a" } do
				K:layer("neon"):color(c):cyl(-1.4 + i * 0.47, 0.7, -1.5 - (i % 2) * 0.4, 0.34, 1.1 + (i % 3) * 0.5, 5, { r2 = 0.02 })
			end
			I.picture(K, 0, 7, -2.2, 5.4, 5.4, 5)
			I.tableLamp(K, -3.3, 5.7, -2.6, I.WINE)
			I.tableLamp(K, 3.3, 5.7, -2.6, I.WINE)
		end)
		I.armchair(K, -31.5, 0.2, 5.6, 205, "#7a2f22", I.GOLD2)
		I.armchair(K, -23, 0.2, 5.6, 155, "#7a2f22", I.GOLD2)
		I.roundTable(K, -27.2, 0.2, 5, 1.1, 1.8, I.WALNUT)
		I.rug(K, -27.2, 0.24, 6.5, 15, 11, { I.GREEN, I.GOLD, I.GREEN, "#2c6f5d" })
		-- right of it: the safe in its niche, then the bar
		for _, s in { -1, 1 } do
			box(K, I.GOLD, 20 + s * 4.6, 0.2, 13.6, 0.6, 10.4, 2.4)
		end
		hang(K, I.GOLD, 20, 10.4, 13.6, 9.8, 0.6, 2.4)
		box(K, I.INK, 20, 0.2, 14.4, 8.6, 10.2, 0.4)
		neon(K, "#7fd0ff", 20, 10.2, 13.2, 8, 0.14, 0.3)
		K:at(CF(24.9, 1.6, 12.3) * ANG(0, rad(-62), 0), function() -- the painting that hid it, swung aside
			K:at(CF(-4.2, 0, 0) * ANG(0, 0, 0), function()
				I.picture(K, 0, 0, 0, 7, 7, 2)
			end)
		end)
		I.backbar(K, 34.6, 0.2, 14.7, 12, 12)
		I.bar(K, 34.6, 0.2, 5.6, 12, I.GREEN)
		for i = 0, 3 do
			I.stool(K, 30.2 + i * 2.9, 0.2, 2.2, I.WINE)
		end
		-- the desk
		I.rug(K, 0, 0.24, -3.5, 24, 15, { I.GREEN, I.GOLD, I.GREEN })
		solid(K, I.WALNUT, 0, 3.1, -4, 13, 0.5, 6, { bottom = true })
		box(K, "#1f5a3e", 0, 3.6, -4, 9, 0.04, 4)
		for _, s in { -1, 1 } do
			solid(K, I.WALNUT, s * 4.6, 0.2, -4, 3.2, 2.9, 5.2)
			for i = 0, 2 do
				box(K, I.OAK, s * 4.6, 0.6 + i * 0.85, -1.36, 2.7, 0.7, 0.12)
				box(K, I.GOLD2, s * 4.6, 0.9 + i * 0.85, -1.27, 0.7, 0.12, 0.1)
			end
			box(K, I.GOLD, s * 6.52, 3.05, -4, 0.1, 0.6, 6.1)
		end
		box(K, I.WALNUT, 0, 0.8, -6.4, 6, 2.3, 0.3)
		box(K, I.GOLD2, 0, 1.4, -6.6, 4.6, 1.1, 0.08)
		I.officeChair(K, 0, 0.2, 1, 0, "#5a2f1c")
		I.deskLamp(K, -5, 3.6, -4.6, 180)
		I.screen(K, 3.6, 3.6, -4.4, 160, 2.6, 1.6)
		I.keyboard(K, 3.2, 3.62, -3, 170)
		for i, c in { "#e8e2d2", "#f4efe4" } do
			K:at(CF(-1, 3.62 + i * 0.03, -3.4) * ANG(0, i * 0.25, 0), function()
				box(K, c, 0, 0, 0, 1.1, 0.03, 1.5)
			end)
		end
		cyl(K, I.GOLD, -2.6, 3.6, -5.4, 0.5, 0.2, 14) -- a globe
		K:layer("deco"):color("#2f6f9a"):blob(-2.6, 4.7, -5.4, 0.72, 0.72, 0.72, 4, 0.02)
		K:at(CF(-2.6, 4.7, -5.4) * ANG(0, 0, rad(70)), function()
			I.hoop(K, I.GOLD, 0, -0.05, 0, 0.9, 0.08, 0.1, 20)
		end)
		-- behind: the lift hall
		floorClock(K, 0, 0.24, 44, 10)
		I.roundTable(K, 0, 0.2, 44, 3, 2.9, I.DARK)
		I.flowers(K, 0, 3.1, 44, 1.25, { "#f4efe4", "#d8e6ea", "#a8cfe0" }, 11)
		I.chandelier(K, 0, 14.6, C + 0.8, 44, 4.6, 2)
		K:at(CF(0, 0.2, 73), function()
			solid(K, I.DARK, 0, 0, -0.2, 26, C, 1.2)
			for i = 0, 25 do
				if math.abs(i - 12.5) > 6.5 then
					box(K, "#2a374d", -12.5 + i, 0.4, -0.95, 0.6, C - 2, 0.2)
				end
			end
			K:at(CF(0, 0, -0.8), function()
				I.lift(K, "liftdown", { floor = -80 })
			end)
			for _, s in { -1, 1 } do
				box(K, I.GOLD, s * 13, 0, -0.4, 0.5, C, 1.8)
				I.sconce(K, s * 9.4, 7, -0.95)
			end
		end)
		for _, s in { -1, 1 } do
			I.column(K, s * 20, 0.2, 30, C - 0.2, 1.35)
			I.column(K, s * 20, 0.2, 60, C - 0.2, 1.35)
			I.bench(K, s * 12, 0.2, 30, 0, 7, I.WINE)
			I.palm(K, s * 17, 0.2, 69, 10, I.GREEN, 40 + s)
		end
		-- left: the watchmaker's workshop
		I.rug(K, -52, 0.24, 46, 26, 18, { "#39455c", I.GOLD, "#39455c" })
		for i, z in { 40, 52 } do
			solid(K, I.OAK, -52, 2.9, z, 16, 0.4, 4.4, { bottom = true })
			for _, s in { -1, 1 } do
				solid(K, I.WALNUT, -52 + s * 6.6, 0.2, z, 2.4, 2.7, 4)
				for k = 0, 3 do
					box(K, I.GOLD2, -52 + s * 6.6, 0.7 + k * 0.6, z + (if i == 1 then 2.04 else -2.04), 0.5, 0.1, 0.1)
				end
				I.deskLamp(K, -52 + s * 4, 3.3, z, if i == 1 then 0 else 180)
				I.officeChair(K, -52 + s * 3.6, 0.2, z + (if i == 1 then 4 else -4), if i == 1 then 0 else 180, I.INK)
			end
			box(K, "#2f6b4a", -52, 3.3, z, 7, 0.04, 3)
			for k = 0, 4 do
				K:at(CF(-54.4 + k * 1.2, 3.36, z + (k % 2) * 0.8 - 0.4), function()
					I.gear(K, ({ I.GOLD, I.STEEL2, "#b87a52" })[k % 3 + 1], 0, 0, 0, 0.34 + (k % 3) * 0.08, 0.07, 14, 4, k * 9)
				end)
			end
		end
		K:at(CF(-72.4, 0.2, 46) * ANG(0, rad(-90), 0), function()
			solid(K, I.WALNUT, 0, 0, -1, 22, 7.6, 2)
			for a = 0, 10 do
				for b = 0, 5 do
					box(K, I.OAK, -10 + a * 2, 0.5 + b * 1.15, -2.06, 1.8, 0.98, 0.14)
					box(K, I.GOLD2, -10 + a * 2, 0.9 + b * 1.15, -2.18, 0.4, 0.12, 0.1)
				end
			end
			for i = 0, 6 do
				I.tableLamp(K, -9 + i * 3, 7.6, -1, if i % 2 == 0 then I.GREEN else I.GOLD)
			end
		end)
		-- right: a long table under lamps
		I.rug(K, 50, 0.24, 46, 14, 28, { I.NAVY, I.GOLD, I.NAVY })
		solid(K, I.WALNUT, 50, 2.9, 46, 6, 0.4, 22, { bottom = true })
		for _, s in { -1, 1 } do
			solid(K, I.WALNUT, 50, 0.2, 46 + s * 8, 3, 2.7, 1)
			for i = 0, 5 do
				I.chair(K, 50 + s * 4.2, 0.2, 37 + i * 3.6, if s < 0 then -90 else 90, I.GREEN)
				cyl(K, "#f2f0ea", 50 + s * 1.9, 3.3, 37 + i * 3.6, 0.6, 0.06, 18)
				cyl(K, "#dfeaf0", 50 + s * 1.1, 3.3, 37.8 + i * 3.6, 0.12, 0.6, 8, { r2 = 0.2 })
			end
			I.chair(K, 50, 0.2, 46 + s * 12.6, if s < 0 then 180 else 0, I.GREEN)
		end
		for _, z in { 39, 46, 53 } do
			box(K, I.GOLD, 50, 11, z, 0.08, C - 11, 0.08)
			K:layer("neon"):color("#ffdca6"):cyl(50, 10, z, 1.2, 1, 18, { r2 = 0.4, bottom = true })
			I.flowers(K, 50, 3.3, z - 3, 0.4, { "#e8b7b0", "#f4efe4" }, 3)
		end
		for _, p in { { -73, 70, 45 }, { 73, 70, -45 }, { -42, -73, 160 }, { 42, 13, 40 } } do
			I.camera(K, p[1], 20, p[2] - math.sign(p[2]) * 1.5, p[3])
		end
		return K
	end

	function T.HL_Cabinet(MK)
		local K = I.begin(MK, "HL_Cabinet")
		K:size(4.4, 4.4, 8)
		I.vitrine(K, 0, 0, 0, 4.2, 4.2, 3.4, { base = I.WALNUT, cloth = "#1f2f56" })
		box(K, I.DARK, 0, 0, 0, 4.7, 0.5, 4.7)
		for _, s in { -1, 1 } do
			box(K, I.OAK, s * 1.05, 0.9, -2.13, 1.7, 1.3, 0.1)
			box(K, I.OAK, s * 2.13, 0.9, 0, 0.1, 1.3, 3.2)
		end
		cyl(K, I.GOLD, 0, 3.12, 0, 1.1, 0.1, 24)
		cyl(K, "#efe6d4", 0, 3.22, 0, 1, 0.16, 24)
		return K
	end
	for i, w in I.WATCHES do
		T["HL_Watch" .. i] = function(MK)
			local K = I.begin(MK, "HL_Watch" .. i, 40)
			K:size(1.4, 1.8, 1.8)
			I.watch(K, w)
			return K
		end
	end

	-- The collector's safe, 7 wide, 8.4 high, 4 deep, its back at z = 0, looking to -z.
	local function safeBody(K)
		for _, s in { -1, 1 } do
			solid(K, "#39465a", s * 3.1, 0, -2, 0.8, 8.4, 4)
			box(K, I.GOLD, s * 3.1, 0.3, -4.04, 0.16, 7.8, 0.1)
		end
		solid(K, "#39465a", 0, 0, -2, 5.4, 0.9, 4)
		hang(K, "#39465a", 0, 7.5, -2, 5.4, 0.9, 4, "solid")
		box(K, "#39465a", 0, 0.9, -0.3, 5.4, 6.6, 0.6)
		for _, a in { -1, 1 } do
			for _, b in { 0.45, 7.95 } do
				K:layer("deco"):color(I.GOLD2):blob(a * 3.1, b, -4.02, 0.2, 0.2, 0.12, 1, 0)
			end
		end
	end
	local function safeDoor(K) -- hinge at x = 0, leaf towards +x, 5.4 x 6.6, face at -z
		box(K, "#4a5a72", 2.7, 0, 0, 5.36, 6.56, 0.7)
		box(K, I.GOLD, 2.7, 0.35, -0.38, 4.7, 5.9, 0.08)
		box(K, "#414f66", 2.7, 0.5, -0.41, 4.4, 5.6, 0.08)
		K:at(CF(2.7, 4.3, -0.5) * ANG(rad(-90), 0, 0), function()
			cyl(K, I.STEEL2, 0, -0.1, 0, 1, 0.2, 32)
			cyl(K, I.INK, 0, 0.1, 0, 0.86, 0.12, 32)
			for i = 0, 29 do
				K:at(ANG(0, rad(i * 12), 0), function()
					box(K, "#ffffff", 0, 0.22, 0.74, 0.03, 0.012, if i % 5 == 0 then 0.18 else 0.09)
				end)
			end
			cyl(K, I.STEEL2, 0, 0.2, 0, 0.36, 0.4, 20, { r2 = 0.3 })
		end)
		K:at(CF(2.7, 2, -0.5) * ANG(rad(-90), 0, 0), function()
			cyl(K, I.GOLD, 0, 0, 0, 0.3, 0.7, 14)
			for i = 0, 2 do
				K:at(CF(0, 0.55, 0) * ANG(0, rad(i * 60 + 15), 0), function()
					hang(K, I.STEEL2, 0, -0.1, 0, 0.16, 0.2, 2.2)
					for _, s in { -1, 1 } do
						K:layer("deco"):color(I.GOLD2):blob(0, 0, s * 1.15, 0.18, 0.18, 0.18, 1, 0)
					end
				end)
			end
		end)
		for _, y in { 0.8, 5.2 } do
			cyl(K, I.STEEL2, 0, y, -0.3, 0.22, 0.9, 10, { bottom = true })
		end
		for i = 0, 3 do
			hang(K, I.STEEL2, 5.5, 1 + i * 1.4, 0.05, 0.4, 0.3, 0.3)
		end
		box(K, I.GOLD2, 2.7, 5.5, -0.47, 1.9, 0.4, 0.06)
	end
	function T.HL_Safe(MK)
		local K = I.begin(MK, "HL_Safe")
		K:size(7, 4, 8.4)
		safeBody(K)
		K:at(CF(-2.7, 0.92, -3.6), function()
			safeDoor(K)
		end)
		return K
	end
	function T.HL_SafeOpen(MK)
		local K = I.begin(MK, "HL_SafeOpen")
		K:size(7, 8, 8.4)
		safeBody(K)
		K:at(CF(-2.7, 0.92, -4) * ANG(0, rad(108), 0), function()
			safeDoor(K)
		end)
		for _, y in { 3, 5.2 } do
			hang(K, "#5d6b80", 0, y, -1.9, 5.4, 0.14, 2.8)
		end
		neon(K, "#ffe2b0", 0, 7.36, -3.4, 5, 0.12, 0.14)
		box(K, "#2a1b12", -1.4, 0.9, -2, 1.8, 1, 1.4)
		box(K, "#2a1b12", 1.2, 3.14, -2, 2, 0.8, 1.4)
		box(K, "#e8e2d2", -1.3, 3.14, -2, 1.4, 0.3, 1.1)
		return K
	end

	-- The roof, x and z -72..72: pool, bar, fire pit, dance floor. Lift hut x 45..59, z 45..55; the davit stands at (0, -72).
	function T.HL_Terrace(MK)
		local K = I.begin(MK, "HL_Terrace")
		K:size(146, 146, 18)
		K.collide.water, K.collide.leaf = "none", "none"
		local TEAK, TEAK2, STONE, WHITE = "#a8713f", "#8a5a30", "#d9cfbd", "#f7f3ea"
		I.tiles(K, -72, 72, -72, 72, 0.06, 6, STONE, "#cbbfa9", "#39465c", "#b8ab94")
		-- glass all round, open where the ropes go down
		local function rail(l)
			K:layer("clear"):color("#cfe9f2"):box(0, 0.4, 0, l, 3.4, 0.16, { bottom = true })
			box(K, I.GOLD, 0, 3.8, 0, l, 0.22, 0.4)
			box(K, I.DARK, 0, 0, 0, l, 0.4, 0.6)
			for i = 0, math.floor(l / 9) do
				box(K, I.DARK, -l / 2 + i * l / math.floor(l / 9), 0, 0, 0.24, 3.8, 0.4)
			end
		end
		for _, q in { { 0, 71.6, 128, 0 }, { -71.6, 0, 128, 90 }, { 71.6, 0, 128, 90 }, { -37, -71.6, 54, 0 }, { 37, -71.6, 54, 0 } } do
			K:at(CF(q[1], 0, q[2]) * ANG(0, rad(q[4]), 0), function()
				rail(q[3])
			end)
		end
		local function planter(x, z, w, d, seed, palm)
			solid(K, I.DARK, x, 0, z, w, 1.9, d)
			box(K, I.GOLD, x, 1.9, z, w + 0.2, 0.16, d + 0.2)
			box(K, "#5a4030", x, 2.06, z, w - 0.5, 0.06, d - 0.5)
			local n = math.max(2, math.floor(math.max(w, d) / 2.1))
			for i = 1, n do
				local t = (i - 0.5) / n - 0.5
				K:layer("leaf"):color(({ "#3f8f4a", "#55a84f", "#2f7a48" })[(i + seed) % 3 + 1]):blob(x + (if w > d then t * (w - 1) else 0), 2.8, z + (if w > d then 0 else t * (d - 1)), 1.3, 1.1, 1.3, seed * 7 + i, 0.16)
			end
			if palm then
				I.palm(K, x, 1.9, z, 9 + seed % 3, false, seed)
			end
		end
		-- timber decks round the pool and up to the bar, a carpet of light tiles to the lift
		I.planks(K, -66, -3, -5, 44, 0.2, 1.8, { "#a8713f", "#9a6537", "#b57d49", "#8f5d33" }, 5)
		I.planks(K, 22, 58, -13, 25, 0.2, 1.8, { "#a8713f", "#9a6537", "#b57d49", "#8f5d33" }, 9)
		for i = 0, 5 do
			local x = -2 + i * 9
			box(K, I.DARK, x + 4.5, 0.06, 35, 7.6, 0.06, 7.6)
			box(K, I.GOLD, x + 4.5, 0.12, 35, 6.6, 0.02, 6.6)
			box(K, I.CREAM, x + 4.5, 0.14, 35, 6.2, 0.02, 6.2)
		end
		for _, q in { { -8, -30 }, { -8, -20 }, { -58, -20 }, { 8, 6 }, { 8, 14 } } do -- high tables
			I.roundTable(K, q[1], 0.06, q[2], 1.5, 3.4, I.STONE, I.GOLD)
			for e = 0, 2 do
				local a = e * 2.1 + q[1]
				I.stool(K, q[1] + cos(a) * 2.9, 0.06, q[2] + sin(a) * 2.9, if e % 2 == 0 then I.GREEN else I.WINE)
			end
			I.tableLamp(K, q[1], 3.46, q[2], I.GOLD)
		end
		-- pool
		local PX, PZ, PW, PD = -34, 12, 54, 26
		for _, q in { { 0, -PD / 2 + 1, PW, 2 }, { 0, PD / 2 - 1, PW, 2 }, { -PW / 2 + 1, 0, 2, PD - 4 }, { PW / 2 - 1, 0, 2, PD - 4 } } do
			solid(K, WHITE, PX + q[1], 0, PZ + q[2], q[3], 1.7, q[4])
			box(K, TEAK, PX + q[1], 1.7, PZ + q[2], q[3], 0.16, q[4])
		end
		box(K, "#1f9fc4", PX, 0.1, PZ, PW - 4, 0.1, PD - 4)
		for i = 0, 5 do
			box(K, if i % 2 == 0 then "#2fb4d6" else "#178fb4", PX - 20.8 + i * 8.3, 0.2, PZ, 8.3, 0.02, PD - 4)
		end
		for _, z in { -PD / 2 + 2.1, PD / 2 - 2.1 } do
			neon(K, "#8df3ff", PX, 0.5, PZ + z, PW - 5, 0.24, 0.12)
		end
		K:layer("water"):color("#4fd3ee"):box(PX, 1.36, PZ, PW - 4, 0.06, PD - 4)
		for _, x in { -8, 8 } do -- steps over the edge
			solid(K, TEAK2, PX + x, 0, PZ + PD / 2 + 1, 6, 0.9, 2)
			for _, e in { -3.2, 3.2 } do
				cyl(K, I.STEEL2, PX + x + e, 0, PZ + PD / 2 + 0.6, 0.12, 3.6, 8)
				cyl(K, I.STEEL2, PX + x + e, 0, PZ + PD / 2 - 1.6, 0.12, 3.6, 8)
				box(K, I.STEEL2, PX + x + e, 3.5, PZ + PD / 2 - 0.5, 0.24, 0.2, 2.4)
			end
		end
		-- loungers under parasols
		for i = 0, 5 do
			local x = PX - 25 + i * 10
			K:at(CF(x, 0, 36), function()
				solid(K, TEAK, 0, 0.7, 0, 2.8, 0.4, 7)
				for _, q in { { -1.2, -3 }, { 1.2, -3 }, { -1.2, 3 }, { 1.2, 3 } } do
					box(K, TEAK2, q[1], 0, q[2], 0.3, 0.7, 0.3)
				end
				box(K, WHITE, 0, 1.1, -1, 2.6, 0.4, 5)
				K:at(CF(0, 1.1, 1.6) * ANG(rad(-48), 0, 0), function()
					box(K, WHITE, 0, 0, 1.6, 2.6, 0.4, 3.4)
					box(K, ({ I.GREEN, I.GOLD, I.WINE })[i % 3 + 1], 0, 0.4, 2.6, 2.2, 0.3, 1)
				end)
				box(K, ({ "#e8604a", "#2fa8c4", "#f0b23a" })[i % 3 + 1], 0, 1.5, -2.4, 2.64, 0.06, 1.6)
			end)
			if i % 2 == 0 then
				local ux = x + 5
				cyl(K, I.DARK, ux, 0, 37, 1.3, 0.5, 16)
				cyl(K, TEAK, ux, 0.5, 37, 0.16, 9.4, 8)
				for q = 0, 11 do
					local a0, a1 = q * pi / 6, (q + 1) * pi / 6
					local p0, p1 = V(ux + cos(a0) * 5.4, 7.7, 37 + sin(a0) * 5.4), V(ux + cos(a1) * 5.4, 7.7, 37 + sin(a1) * 5.4)
					K:layer("deco"):color(if q % 2 == 0 then I.GREEN else WHITE)
					K:tri(p1, p0, V(ux, 10, 37)):tri(p0, p1, V(ux, 9.7, 37))
					K:quad(p0, p1, p1 - V(0, 0.7, 0), p0 - V(0, 0.7, 0)):quad(p1, p0, p0 - V(0, 0.7, 0), p1 - V(0, 0.7, 0))
				end
				I.roundTable(K, ux, 0, 33.4, 1.2, 2, I.STONE, I.GOLD)
			end
		end
		-- the bar under its pergola
		K:at(CF(-34, 0, -34) * ANG(0, pi, 0), function()
			box(K, TEAK2, 0, 0.06, 6, 34, 0.1, 22)
			I.bar(K, 0, 0.16, 6, 24, I.GREEN)
			I.backbar(K, 0, 0.16, 14.6, 24, 9)
			box(K, I.DARK, 0, 0.16, 14.9, 26, 10.4, 0.5)
			for _, x in { -16, 16 } do
				for _, z in { -4, 15.4 } do
					solid(K, TEAK, x, 0, z, 0.9, 11.6, 0.9)
				end
			end
			for _, z in { -4, 15.4 } do
				hang(K, TEAK, 0, 11.6, z, 35, 0.9, 0.7)
			end
			for i = 0, 16 do
				hang(K, TEAK2, -16 + i * 2, 12.5, 5.7, 0.4, 0.8, 23)
			end
			for i = 0, 7 do
				local x = -14 + i * 4
				cyl(K, I.DARK, x, 9.8, 1.6, 0.05, 2.7, 5)
				K:layer("neon"):color("#ffd58a"):blob(x, 9.5, 1.6, 0.42, 0.5, 0.42, i, 0)
			end
			K:sign("WATCH SHOP", 0, 10.4, 14.5, 18, 1.5, "f", { ink = "#ffdf9a", glow = true, font = "Michroma" })
		end)
		-- fire pit
		K:at(CF(40, 0, 6), function()
			I.flat(K, "#39465c", 0, 0.26, 0, 0, 15, 48)
			I.flat(K, I.GOLD, 0, 0.32, 0, 14, 14.4, 48)
			cyl(K, I.DARK, 0, 0, 0, 4.2, 1.7, 32, { layer = "solid" })
			cyl(K, WHITE, 0, 1.7, 0, 4.5, 0.24, 32)
			cyl(K, "#2a2024", 0, 1.94, 0, 3.2, 0.06, 28)
			for i = 0, 10 do
				local a = i * 2.4
				local r = 0.4 + i * 0.22
				neon(K, ({ "#ff8a2a", "#ffc04a", "#ff5a1f" })[i % 3 + 1], cos(a) * r, 1.98, sin(a) * r, 0.5, 0.9 + (i % 4) * 0.4, 0.5)
				box(K, "#3a2c2a", cos(a + 1) * r * 1.2, 1.96, sin(a + 1) * r * 1.2, 0.8, 0.4, 0.6)
			end
			for i = 0, 3 do
				local a = rad(45 + i * 90)
				K:at(CF(0, 0, 0) * ANG(0, a, 0), function()
					I.sofa(K, 0, 0.1, 10, 0, 3, if i % 2 == 0 then WHITE else I.NAVY, { throw = I.GOLD })
				end)
			end
		end)
		-- dance floor and the DJ
		K:at(CF(40, 0, -36), function()
			solid(K, I.DARK, 0, 0, 0, 28, 0.5, 28)
			for ix = 0, 7 do
				for iz = 0, 7 do
					local c = ({ "#d03bff", "#2fd6ff", "#3a49ff", "#ff3f9a" })[(ix * 3 + iz * 5 + ix * iz) % 4 + 1]
					neon(K, c, -11.7 + ix * 3.34, 0.5, -11.7 + iz * 3.34, 3, 0.08, 3)
				end
			end
			K:at(CF(0, 0, -18) * ANG(0, pi, 0), function()
				solid(K, I.DARK, 0, 0, 0, 14, 1, 7)
				solid(K, "#1b2436", 0, 1, -2, 9, 3.4, 2)
				for i = 0, 8 do
					neon(K, if i % 2 == 0 then "#2fd6ff" else "#d03bff", -4 + i, 1.4, -3.06, 0.4, 0.6 + (i * 5 % 4) * 0.6, 0.1)
				end
				for _, x in { -2.4, 2.4 } do
					cyl(K, I.STEEL, x, 4.4, -2, 1, 0.16, 20)
					cyl(K, I.INK, x, 4.56, -2, 0.9, 0.05, 20)
				end
				box(K, I.STEEL2, 0, 4.4, -2, 1.6, 0.3, 1.4)
				for _, x in { -10.4, 10.4 } do
					solid(K, I.INK, x, 0, 0, 4, 8, 3.4)
					for _, y in { 2.2, 5.6 } do
						K:at(CF(x, y, -1.72) * ANG(rad(-90), 0, 0), function()
							cyl(K, "#39465c", 0, 0, 0, 1.5, 0.12, 20)
							cyl(K, I.STEEL, 0, 0.12, 0, 0.5, 0.12, 14)
						end)
					end
				end
				for _, x in { -7.4, 7.4 } do -- a frame of lamps
					cyl(K, I.DARK, x, 0, 2.6, 0.2, 13, 8)
				end
				hang(K, I.DARK, 0, 12.6, 2.6, 15.4, 0.4, 0.4)
				for i = 0, 4 do
					hang(K, I.INK, -6 + i * 3, 11.4, 2.4, 0.8, 1.2, 1)
					neon(K, if i % 2 == 0 then "#d03bff" else "#2fd6ff", -6 + i * 3, 11.6, 1.86, 0.6, 0.8, 0.1)
				end
			end)
		end)
		-- the name before a green wall
		K:at(CF(-24, 0, 67), function()
			solid(K, I.DARK, 0, 0, 0.8, 58, 13, 1)
			local rng = Random.new(4)
			for i = 0, 27 do
				for r = 0, 4 do
					K:layer("leaf"):color(({ "#3f8f4a", "#55a84f", "#2f7a48", "#6bb85a" })[rng:NextInteger(1, 4)]):blob(-27 + i * 2, 1.4 + r * 2.6, 0.1, 1.4, 1.6, 0.7, i * 9 + r, 0.2)
				end
			end
			box(K, I.DARK, 0, 4.6, -1.1, 48, 5.4, 0.3)
			for _, y in { 4.5, 9.9 } do
				box(K, I.GOLD, 0, y, -1.12, 48.4, 0.2, 0.4)
			end
			K:sign("HALCYON SKY TERRACE", 0, 7.3, -1.34, 44, 4.4, "f", { ink = "#ffe9b8", glow = true, font = "Michroma" })
			box(K, I.GOLD, 0, 13, 0.6, 58.4, 0.3, 1.6)
		end)
		-- the lift hut in slats
		K:at(CF(52, 0, 50), function()
			for _, q in { { 0, 5.1, 14, 0 }, { -7.1, 0, 10, 90 }, { 7.1, 0, 10, -90 } } do
				K:at(CF(q[1], 0, q[2]) * ANG(0, rad(if q[4] == 0 then 180 else q[4]), 0), function()
					box(K, I.DARK, 0, 0, 0, q[3], 12, 0.1)
					for i = 0, q[3] - 1 do
						box(K, if i % 2 == 0 then TEAK else TEAK2, -q[3] / 2 + 0.5 + i, 0, -0.14, 0.7, 12, 0.24)
					end
				end)
			end
			K:at(CF(0, 0, -5.1), function()
				for _, x in { -5.9, 5.9 } do
					box(K, I.DARK, x, 0, 0, 2.2, 12, 0.2)
					box(K, I.GOLD, x * 0.8, 0, -0.5, 0.5, 11, 0.8)
					I.sconce(K, x, 7, -0.1)
				end
				hang(K, I.DARK, 0, 10.4, 0, 14, 1.6, 0.4)
				K:sign("ELEVATORS", 0, 11.2, -1, 5, 1.1, "f", { ink = "#ffdf9a", glow = true, font = "Michroma" })
				-- the doors, a sunburst each
				for _, x in { -2, 2 } do
					box(K, I.GOLD2, x, 0.1, -1.04, 3.9, 9.8, 0.08)
					for i = 0, 6 do -- pleats, longest in the middle
						box(K, if i % 2 == 0 then I.GOLD else I.GOLD3, x + (i - 3) * 0.5, 0.5, -1.05, 0.26, 9.2 - math.abs(i - 3) * 0.9, 0.06)
					end
				end
				box(K, I.INK, 0, 0.1, -1.1, 0.12, 9.8, 0.06)
			end)
			box(K, I.GOLD, 0, 12, 0, 15.4, 0.4, 11.4)
			box(K, I.DARK, 0, 12.4, 0, 14.6, 0.5, 10.6)
		end)
		-- green round the edge, telescopes, floor lamps
		for i, q in { { -62, -66, 14, 4 }, { -20, -66, 14, 4 }, { 22, -66, 12, 4 }, { 60, -66, 14, 4 }, { -67, -30, 4, 16 }, { -67, 40, 4, 16 }, { 67, -36, 4, 18 }, { 67, 6, 4, 18 }, { 24, 66, 20, 4 }, { 67, 44, 4, 14 }, { 2, 34, 4, 10 }, { 2, -10, 4, 12 } } do
			planter(q[1], q[2], q[3], q[4], i, i % 3 ~= 0)
		end
		for _, x in { -12, 12 } do
			K:at(CF(x, 0, -67) * ANG(0, 0, 0), function()
				cyl(K, I.DARK, 0, 0, 0, 0.9, 0.3, 14)
				cyl(K, I.GOLD, 0, 0.3, 0, 0.2, 4, 10)
				K:at(CF(0, 4.6, 0.8) * ANG(rad(-78), 0, 0), function()
					cyl(K, I.STEEL2, 0, -0.6, 0, 0.45, 2.6, 14)
					cyl(K, I.GOLD, 0, 2, 0, 0.55, 0.4, 14)
				end)
			end)
		end
		for _, q in { { 10, 22 }, { 10, -14 }, { 22, 40 }, { -66, 22 }, { -8, -46 } } do
			cyl(K, I.DARK, q[1], 0, q[2], 0.5, 0.3, 12)
			cyl(K, I.DARK, q[1], 0.3, q[2], 0.16, 7, 8)
			neon(K, "#ffe2b0", q[1], 7.3, q[2], 0.9, 1.2, 0.9)
			box(K, I.GOLD, q[1], 8.5, q[2], 1.3, 0.2, 1.3)
		end
		return K
	end

	T.LIST = { "HL_Terrace", "HL_Lobby", "HL_Suite", "HL_Cabinet", "HL_Safe", "HL_SafeOpen" }
	for i = 1, #I.WATCHES do
		table.insert(T.LIST, "HL_Watch" .. i)
	end
	function T.build(name, MK)
		return I.split(T[name](MK))
	end
	return T
end
