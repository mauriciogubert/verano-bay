-- Hypercar, sports and muscle cars (Kit_Cars module). Proportions follow real cars; names are ours, no badges.
return function(H, make)
	local car, decal, stroke, face, faceLine, rect, disc = H.car, H.decal, H.stroke, H.face, H.faceLine, H.rect, H.disc
	local hexa, both, wing, pipes, fins, roundLamp = H.hexa, H.both, H.wing, H.pipes, H.fins, H.roundLamp
	local BLACK, DARK, GREY, SILVER, WHITE, TAIL, CARBON, WARM = H.BLACK, H.DARK, H.GREY, H.SILVER, H.WHITE, H.TAIL, H.CARBON, H.WARM
	local TOP, SHOULDER, SIDE, LOW = H.TOP, H.SHOULDER, H.SIDE, H.LOW

	local HOLLOW = "#131417"

	-- 1,500 hp grand tourer: horseshoe grille, four-element lamps, the big C behind the door, spine over the roof, one long
	-- light across an open tail.
	function make.ValmontSouverain(K)
		local C = "#dfe2e6"
		local s, _, _, gh = car(K, {
			W = 7.3, L = 16.3, H = 4.45, wb = 9.7, r = 1.3, wheel = "WheelY", arch = 0.11, round = 0.4,
			tints = { "#1c56b8", "#1c56b8", "#15171c", "#e9e7e2", "#7a1620", "#c9ccd2" },
			body = {
				{ -8.05, 2.6, 0.55, 1.4, 1.95, 2.24, 2.42, 1.5 },
				{ -7.3, 3.12, 0.42, 1.6, 2.4, 2.52, 2.62, 1.9 },
				{ -6.2, 3.46, 0.42, 1.95, 2.98, 2.8, 2.82, 2.15 },
				{ -4.85, 3.58, 0.42, 2.15, 3.22, 2.98, 2.96, 2.35 },
				{ -3.4, 3.4, 0.42, 2.0, 3.04, 3.04, 3.08, 2.68 },
				{ 0.6, 3.22, 0.42, 1.8, 2.98, 3.12, 3.12, 2.78 },
				{ 2.6, 3.5, 0.42, 2.1, 3.26, 3.34, 3.34, 2.6 },
				{ 4.85, 3.64, 0.5, 2.35, 3.46, 3.5, 3.5, 2.35 },
				{ 6.9, 3.46, 0.8, 2.35, 3.28, 3.34, 3.36, 2.15 },
				{ 7.95, 3.08, 1.15, 2.25, 2.95, 3.12, 3.18, 2.0 },
			},
			open = { -2.8, 6.2 }, doors = { { -2.6, 1.05, rake = 0.3, handle = false } }, seatY = 0.85, seat = "#7a4a2c", skirt = CARBON, skirtU = 0.45,
			cab = {
				base = { -2.7, 0.95, 6.3 }, top = { { 1.86, 4.16, -0.75 }, { 1.96, 4.32, 0.5 }, { 1.45, 4.06, 2.2 } }, tubEnd = 1.4, floor = 0.55,
				bow = 0.95, bowTop = 0.45, rearBow = 0.3, rearTop = 0.25, crown = 0.22, bulge = 0.2,
				side = { H.soft({ { 0.1, 0.06 }, { 1.0, 0.06 }, { 1.16, 0.4 }, { 1.08, 0.8 }, { 0.8, 0.89 }, { 0.1, 0.88 } }, 0.2) },
				sideStyle = function(t)
					return if t > 1.2 then "#1b1c20" else nil
				end,
				rear = H.soft({ { -0.8, 0.12 }, { -0.12, 0.12 }, { -0.12, 0.88 }, { -0.8, 0.88 } }, 0.1),
			},
			chin = { 3.05, 2.5, -7.95, -7.0, 0.32, 0.46 }, tail = { 3.05, 2.7, 7.75, 7.0, 0.5, 0.9 },
			plate = { rear = 1.42 }, mirror = { out = 0.26, up = 0.2 }, bowFront = 1.0, bowRear = 0.45, bowReach = 2.6,
		})
		-- Horseshoe with a bright rim, mesh intakes beside it.
		local shoe = H.soft({ { -0.52, 0.66 }, { 0.52, 0.66 }, { 0.85, 1.15 }, { 0.8, 1.8 }, { 0.42, 2.2 }, { -0.42, 2.2 }, { -0.8, 1.8 }, { -0.85, 1.15 } }, 0.25)
		H.faceHole(K, s, -1, shoe, { depth = 0.4, lip = 0.1, lipCol = C, lipLayer = "trim", floor = "#1d1f24" })
		for i = 0, 5 do
			face(K, s, -1, rect(-0.72, 0.72, 0.9 + i * 0.2, 0.92 + i * 0.2), "#4a4d55", "trim", -0.25)
		end
		local rim = {}
		for i, p in shoe do
			rim[i] = p
		end
		rim[#rim + 1] = shoe[1]
		faceLine(K, s, -1, rim, 0.09, C, "trim", 0.03)
		H.faceHole(K, s, -1, H.soft({ { 1.15, 0.7 }, { 2.2, 0.7 }, { 2.38, 1.25 }, { 1.2, 1.3 } }, 0.15), { depth = 0.45 }, true)
		H.hole(K, s, H.soft({ { -7.85, 0.25 }, { -7.25, 0.25 }, { -7.1, 1.45 }, { -7.7, 1.6 } }, 0.2), { depth = 0.35 })
		-- Lamps: a slot with four square eyes.
		H.hole(K, s, H.soft({ { -7.85, 2.62 }, { -6.45, 2.3 }, { -6.2, 2.75 }, { -7.7, 3.35 } }, 0.12), { depth = 0.15, lip = 0.03, wall = "#26272b", floor = "#17181b" })
		for i = 0, 3 do
			local z, u = -7.6 + i * 0.34, 2.72 - i * 0.055
			decal(K, s, { { z, u }, { z + 0.22, u - 0.03 }, { z + 0.22, u + 0.28 - i * 0.045 }, { z, u + 0.31 - i * 0.045 } }, WHITE, "neon", -0.06)
		end
		-- The C: a hollow behind the door inside a bright sweep that carries on over the window.
		H.hole(K, s, H.soft({ { 1.5, 1.05 }, { 2.9, 0.95 }, { 3.0, 2.6 }, { 2.3, 3.45 }, { 1.6, 2.7 } }, 0.2), { depth = 0.55, lip = 0.05, dir = Vector3.new(-0.88, 0, 0.45), taper = 0.02 })
		stroke(K, s, { { 2.0, 3.98 }, { 1.68, 3.4 }, { 1.45, 2.6 }, { 1.36, 1.7 }, { 1.45, 0.95 }, { 1.9, 0.62 }, { 3.1, 0.55 } }, 0.11, C, "trim", 0.03)
		if gh then
			local function sweep(list, w)
				for i = 1, #list - 1 do
					local p, q = list[i], list[i + 1]
					H.lay(K, gh.sideGrid, { { p[1] - w, p[2] }, { p[1] + w, p[2] }, { q[1] + w, q[2] }, { q[1] - w, q[2] } }, C, "trim", 0.03)
				end
			end
			sweep({ { 1.24, 0.0 }, { 1.27, 0.35 }, { 1.24, 0.65 }, { 1.12, 0.92 } }, 0.022)
			for v = 0, 9 do -- the spine, from the roof down the back
				local p, q = gh.rear(0, v / 10), gh.rear(0, (v + 1) / 10)
				K:layer("trim")
				hexa(K, { -0.09, 0.09, q.Z, p.Z, q.Y, p.Y }, { -0.05, 0.05, q.Z, p.Z, q.Y + 0.14, p.Y + 0.14 }, C, { skip = "b" })
			end
		end
		-- Tail: open black panel with one light line, two fat pipes in the middle.
		H.faceHole(K, s, 1, H.soft({ { -2.7, 1.86 }, { 2.7, 1.86 }, { 2.85, 2.35 }, { 2.5, 2.84 }, { -2.5, 2.84 }, { -2.85, 2.35 } }, 0.12), { depth = 0.4, floor = "#121316" })
		faceLine(K, s, 1, { { 0, 2.62 }, { 2.0, 2.58 }, { 2.62, 2.4 } }, 0.09, TAIL, "neon", -0.1, true)
		H.faceHole(K, s, 1, H.soft(rect(-0.85, 0.85, 1.18, 1.36), 0.1), { depth = 0.1, lip = 0 })
		pipes(K, { 0.33 }, 1.05, 8.15, 0.27)
		fins(K, { 0.95, 1.5, 2.05 }, 0.5, 1.05, 7.0, 7.95)
		K:layer("paint")
		hexa(K, { -2.7, 2.7, 7.0, 7.85, 3.2 }, { -2.55, 2.55, 7.4, 8.05, 3.36 }, SHOULDER, { skip = "b", top = TOP })
	end

	-- Rear-engined track car: round upright eyes, low bonnet between tall wings, back sloping to the tail, slotted arches,
	-- wing on two stalks.
	function make.ReinhardtNeun(K)
		local s, _, _, gh = car(K, {
			W = 6.75, L = 16.1, H = 4.75, wb = 8.83, r = 1.27, wheel = "WheelTen", arch = 0.11, round = 0.4,
			tints = { "#d9dce0", "#8fcf3c", "#e8641c", "#c8141a", "#2a63c8", "#f2c014", "#26282d" },
			body = {
				{ -7.6, 2.5, 0.6, 1.3, 1.78, 1.92, 1.98, 1.4 },
				{ -7.0, 2.98, 0.48, 1.6, 2.5, 2.2, 2.2, 1.55 },
				{ -5.9, 3.22, 0.46, 1.95, 3.1, 2.62, 2.58, 1.72 },
				{ -4.41, 3.3, 0.46, 2.1, 3.34, 2.98, 2.94, 2.0 },
				{ -3.0, 3.12, 0.46, 2.0, 3.16, 3.16, 3.2, 2.4 },
				{ 0.8, 3.0, 0.46, 1.9, 3.1, 3.24, 3.24, 2.6 },
				{ 2.8, 3.24, 0.46, 2.1, 3.32, 3.4, 3.4, 2.5 },
				{ 4.41, 3.38, 0.5, 2.3, 3.46, 3.5, 3.5, 2.3 },
				{ 6.6, 3.24, 0.7, 2.25, 3.14, 3.18, 3.22, 2.05 },
				{ 7.95, 2.85, 1.05, 2.05, 2.6, 2.76, 2.84, 1.85 },
			},
			open = { -2.5, 6.5 }, doors = { { -2.25, 1.55, rake = 0.2, rake2 = 0.25 } }, seatY = 0.95, seat = "#26272b", skirt = CARBON, skirtU = 0.35,
			cab = {
				base = { -2.45, 1.45, 6.6 }, top = { { 1.86, 4.46, -0.95 }, { 1.98, 4.64, 0.6 }, { 1.6, 4.32, 2.9 } }, floor = 0.6,
				bow = 0.75, bowTop = 0.4, rearBow = 0.4, rearTop = 0.35, crown = 0.2, bulge = 0.2,
				side = {
					H.soft({ { 0.09, 0.06 }, { 0.96, 0.06 }, { 0.97, 0.89 }, { 0.09, 0.88 } }, 0.1),
					H.soft({ { 1.02, 0.08 }, { 1.46, 0.16 }, { 1.52, 0.42 }, { 1.38, 0.74 }, { 1.03, 0.88 } }, 0.24),
				},
				rear = H.soft({ { -0.84, 0.36 }, { 0.84, 0.36 }, { 0.84, 0.92 }, { -0.84, 0.92 } }, 0.14),
			},
			chin = { 2.95, 2.4, -7.6, -6.6, 0.32, 0.5 }, tail = { 2.95, 2.5, 7.9, 7.0, 0.55, 0.95 },
			plate = { rear = 1.4 }, mirror = { out = 0.2, up = 0.2 }, bowFront = 1.0, bowRear = 0.65, bowReach = 2.6,
		})
		-- Round eyes standing on the wings.
		H.hole(K, s, H.around(s, -6.72, 2.95, 0.55, 1.05), { depth = 0.1, lip = 0.03, wall = "#c9ccd2", floor = "#1d1f24" })
		H.orb(K, s, -6.72, 2.95, 0.5, "#8a9099", "trim", -0.07, 1.05)
		H.orb(K, s, -6.72, 2.95, 0.44, "#202227", "trim", -0.05, 1.05)
		for _, p in { { -0.2, -0.17 }, { 0.2, -0.17 }, { -0.2, 0.19 }, { 0.2, 0.19 } } do
			H.orb(K, s, -6.72 + p[1], 2.95 + p[2], 0.12, WHITE, "neon", -0.02)
		end
		-- Three big openings, a lip and thin lights over the outer ones.
		H.faceHole(K, s, -1, H.soft(rect(-0.95, 0.95, 0.72, 1.22), 0.12), { depth = 0.45 })
		H.faceHole(K, s, -1, H.soft({ { 1.15, 0.72 }, { 2.15, 0.72 }, { 2.35, 1.2 }, { 1.15, 1.22 } }, 0.12), { depth = 0.45 }, true)
		face(K, s, -1, rect(1.25, 2.25, 1.28, 1.34), WHITE, "neon", 0.02, true)
		H.hole(K, s, H.soft({ { -7.4, 0.35 }, { -6.95, 0.35 }, { -6.9, 1.35 }, { -7.3, 1.5 } }, 0.2), { depth = 0.3 })
		-- Bonnet: two nostrils in a black panel; louvres over the wheels.
		decal(K, s, { { -6.4, 4.2 }, { -3.1, 4.15 }, { -3.1, 5 }, { -6.4, 5 } }, CARBON, "trim", 0.012)
		H.hole(K, s, H.soft({ { -5.7, 4.3 }, { -5.0, 4.24 }, { -4.9, 4.78 }, { -5.6, 4.84 } }, 0.16), { depth = 0.14, lipCol = CARBON, lipLayer = "trim" })
		for i = 0, 4 do
			H.hole(K, s, { { -5.1 + i * 0.27, 3.15 }, { -4.98 + i * 0.27, 3.15 }, { -4.98 + i * 0.27, 3.72 }, { -5.1 + i * 0.27, 3.72 } }, { depth = 0.09, lip = 0, taper = 0 })
		end
		H.hole(K, s, H.soft({ { -3.02, 0.75 }, { -2.72, 0.75 }, { -2.7, 2.2 }, { -2.95, 2.3 } }, 0.2), { depth = 0.2 })
		-- Air for the engine, cut into the rear wings.
		H.hole(K, s, H.soft({ { 1.85, 2.25 }, { 2.7, 2.05 }, { 2.85, 2.75 }, { 2.35, 3.1 } }, 0.2), { depth = 0.5, lip = 0.08, dir = Vector3.new(-0.85, 0, 0.5), taper = 0.02 })
		-- Tail: narrow lamps joined by a dark strip.
		face(K, s, 1, rect(-1.7, 1.7, 2.24, 2.36), "#1b1c20", "trim", 0.02)
		H.faceHole(K, s, 1, H.soft({ { 1.55, 2.02 }, { 2.66, 2.06 }, { 2.56, 2.44 }, { 1.7, 2.42 } }, 0.15), { depth = 0.08, lip = 0.02, floor = "#4a0a0a" }, true)
		faceLine(K, s, 1, { { 1.72, 2.24 }, { 2.55, 2.26 } }, 0.14, TAIL, "neon", -0.04, true)
		H.faceHole(K, s, 1, H.soft(rect(1.75, 2.55, 1.2, 1.55), 0.2), { depth = 0.25 }, true)
		pipes(K, { 0.27 }, 1.0, 8.2, 0.21)
		fins(K, { 0.9, 1.5, 2.1 }, 0.5, 0.98, 7.1, 7.95)
		if gh then
			H.louvers(K, gh.rear, { 0.08, 0.16, 0.24 }, 0.62, 0.05, 0.06, BLACK)
		end
		K:layer("paint")
		hexa(K, { -2.2, 2.2, 6.9, 7.75, 2.84 }, { -2.1, 2.1, 7.4, 8.1, 3.2 }, SHOULDER, { skip = "b", back = SIDE, top = TOP })
		wing(K, 3.05, 4.5, 7.7, 1.1, { legs = { 1.25 }, foot = 3.0, plates = 0.5, layer = "trim", col = CARBON, topCol = "#2c2e34", lean = -0.5 })
	end

	-- American mid-engined V8: sharp nose, boomerang hollow in the flank, slanted lamps, four pipes in the middle.
	function make.HaldenManta(K)
		local s, _, _, gh = car(K, {
			W = 6.95, L = 16.6, H = 4.4, wb = 9.76, r = 1.27, wheel = "WheelY", arch = 0.11, round = 0.14, smooth = 28,
			tints = { "#c8141a", "#f2c014", "#2f6fd0", "#e9e7e2", "#26282d", "#8d929a", "#e8641c" },
			body = {
				{ -8.25, 2.35, 0.58, 1.08, 1.5, 1.72, 1.86, 1.4 },
				{ -7.4, 3.02, 0.42, 1.4, 2.1, 2.14, 2.2, 1.8 },
				{ -6.2, 3.34, 0.42, 1.85, 2.86, 2.54, 2.5, 2.05 },
				{ -4.88, 3.43, 0.42, 2.05, 3.06, 2.8, 2.78, 2.3 },
				{ -3.5, 3.24, 0.42, 1.9, 2.92, 2.92, 2.98, 2.62 },
				{ 0.4, 3.0, 0.42, 1.7, 2.88, 3.04, 3.04, 2.68 },
				{ 2.6, 3.34, 0.42, 2.05, 3.2, 3.32, 3.32, 2.5 },
				{ 4.88, 3.47, 0.5, 2.35, 3.42, 3.52, 3.52, 2.35 },
				{ 7.0, 3.4, 0.75, 2.4, 3.36, 3.5, 3.5, 2.3 },
				{ 8.0, 3.16, 1.1, 2.3, 3.12, 3.38, 3.42, 2.2 },
			},
			open = { -2.9, 6.5 }, doors = { { -2.7, 0.95, rake = 0.3, handle = false } }, seatY = 0.78, seat = "#2a2b30", skirt = CARBON, skirtU = 0.4,
			cab = {
				base = { -2.85, 0.95, 6.6 }, top = { { 1.86, 4.12, -0.85 }, { 1.95, 4.26, 0.5 }, { 1.6, 4.1, 2.0 } }, tubEnd = 1.4, floor = 0.5,
				bow = 1.0, bowTop = 0.45, rearBow = 0.25, rearTop = 0.2, crown = 0.18, bulge = 0.12,
				side = { H.soft({ { 0.09, 0.06 }, { 1.0, 0.06 }, { 1.24, 0.32 }, { 1.06, 0.84 }, { 0.09, 0.87 } }, 0.12) },
				roofStyle = function()
					return "#1b1c20"
				end,
				rear = H.soft({ { -0.78, 0.12 }, { 0.78, 0.12 }, { 0.84, 0.9 }, { -0.84, 0.9 } }, 0.08),
			},
			chin = { 3.05, 2.3, -8.15, -7.0, 0.3, 0.44 }, tail = { 3.1, 2.8, 7.85, 7.1, 0.5, 0.88 },
			plate = { rear = 1.7 }, mirror = { out = 0.28, up = 0.2 }, bowFront = 1.25, bowRear = 0.35, bowReach = 2.6,
		})
		H.faceHole(K, s, -1, { { -1.7, 0.7 }, { 1.7, 0.7 }, { 1.25, 1.14 }, { -1.25, 1.14 } }, { depth = 0.5 })
		H.hole(K, s, { { -8.1, 0.3 }, { -7.4, 0.3 }, { -7.15, 1.5 }, { -7.85, 1.75 } }, { depth = 0.4, lip = 0.05 })
		stroke(K, s, { { -8.0, 1.0 }, { -7.3, 0.9 } }, 0.08, GREY, "trim", -0.15)
		-- Lamps: long, slanted, hooked at the front.
		H.hole(K, s, { { -7.75, 2.62 }, { -7.25, 2.2 }, { -5.8, 2.68 }, { -5.65, 2.92 }, { -7.0, 3.32 } }, { depth = 0.13, lip = 0.03, wall = "#26272b", floor = "#17181b" })
		stroke(K, s, { { -7.3, 3.05 }, { -7.2, 2.5 }, { -6.05, 2.76 } }, 0.07, WHITE, "neon", -0.05)
		decal(K, s, { { -6.95, 2.72 }, { -6.55, 2.76 }, { -6.6, 2.95 }, { -6.95, 3.02 } }, WHITE, "neon", -0.05)
		-- Bonnet: a V of creases and two outlets.
		stroke(K, s, { { -8.0, 4.7 }, { -6, 4.25 }, { -3.5, 4.0 } }, 0.05, "#5f0a0d", "trim", 0.015)
		H.hole(K, s, { { -5.8, 4.3 }, { -4.9, 4.2 }, { -4.7, 4.55 }, { -5.5, 4.7 } }, { depth = 0.15, taper = 0 })
		-- Boomerang: a deep hollow with a bright blade along its front edge.
		H.hole(K, s, { { 1.35, 2.1 }, { 2.2, 0.95 }, { 3.1, 0.8 }, { 3.05, 2.2 }, { 2.75, 3.15 }, { 2.05, 3.55 } }, { depth = 0.6, lip = 0.06, dir = Vector3.new(-0.88, 0, 0.45), taper = 0.02 })
		stroke(K, s, { { 2.0, 3.6 }, { 1.28, 2.1 }, { 2.18, 0.88 } }, 0.1, "#1b1c20", "trim", 0.03)
		stroke(K, s, { { -3.1, 1.3 }, { 1.0, 1.9 } }, 0.05, "#5f0a0d", "trim", 0.015)
		-- Tail: angular lamps in black corners, outlets, pipes.
		H.faceHole(K, s, 1, { { 0.95, 2.42 }, { 2.95, 2.5 }, { 2.72, 3.1 }, { 0.95, 3.12 } }, { depth = 0.14, lip = 0.03, floor = "#17181b" }, true)
		face(K, s, 1, { { 1.18, 2.56 }, { 1.76, 2.56 }, { 1.68, 2.98 }, { 1.05, 2.98 } }, TAIL, "neon", -0.05, true)
		face(K, s, 1, { { 1.98, 2.58 }, { 2.76, 2.6 }, { 2.6, 2.98 }, { 1.88, 2.98 } }, TAIL, "neon", -0.05, true)
		face(K, s, 1, { { 1.3, 2.7 }, { 1.62, 2.7 }, { 1.57, 2.86 }, { 1.24, 2.86 } }, "#3a0706", "trim", -0.03, true)
		face(K, s, 1, { { 2.1, 2.7 }, { 2.58, 2.71 }, { 2.48, 2.86 }, { 2.04, 2.86 } }, "#3a0706", "trim", -0.03, true)
		H.faceHole(K, s, 1, { { 1.55, 1.3 }, { 2.7, 1.3 }, { 2.95, 1.95 }, { 1.9, 1.9 } }, { depth = 0.35 }, true)
		H.faceHole(K, s, 1, H.soft(rect(-1.15, 1.15, 1.14, 1.6), 0.15), { depth = 0.3, lip = 0 })
		pipes(K, { 0.28, 0.8 }, 1.32, 8.2, 0.21)
		fins(K, { 0.4, 1.4, 2.0 }, 0.5, 1.0, 7.0, 7.9)
		if gh then
			H.louvers(K, gh.rear, { 0.2, 0.4, 0.6 }, 0.6, 0.1, 0.08, "#222328")
		end
		wing(K, 2.95, 3.68, 7.7, 0.75, { legs = { 2.1 }, foot = 3.4 })
	end

	-- All-wheel-drive giant killer: square shoulders, kinked pillar, one deep mouth, four ringed tail lamps.
	function make.KaitoRyujin(K)
		local s = car(K, {
			W = 6.85, L = 16.9, H = 5.0, wb = 10.0, r = 1.29, wheel = "WheelTen", arch = 0.12, round = 0.2, smooth = 32,
			tints = { "#8d929a", "#2a3f9c", "#c8141a", "#e9e7e2", "#26282d", "#e8641c", "#c9ccd2" },
			body = {
				{ -8.4, 2.75, 0.6, 1.6, 2.2, 2.46, 2.58, 2.0 },
				{ -7.5, 3.16, 0.5, 1.75, 2.68, 2.72, 2.8, 2.15 },
				{ -6.3, 3.32, 0.48, 2.0, 3.08, 2.98, 3.06, 2.25 },
				{ -5.0, 3.4, 0.48, 2.2, 3.3, 3.16, 3.24, 2.4 },
				{ -3.1, 3.2, 0.48, 2.1, 3.24, 3.32, 3.4, 2.62 },
				{ 1.0, 3.1, 0.48, 2.1, 3.28, 3.42, 3.42, 2.68 },
				{ 3.2, 3.32, 0.48, 2.25, 3.46, 3.58, 3.58, 2.6 },
				{ 5.0, 3.43, 0.5, 2.4, 3.58, 3.68, 3.68, 2.5 },
				{ 7.2, 3.36, 0.75, 2.45, 3.56, 3.7, 3.7, 2.42 },
				{ 8.2, 3.1, 1.05, 2.4, 3.34, 3.58, 3.62, 2.3 },
			},
			open = { -2.6, 6.4 }, doors = { { -2.0, 2.1, rake = 0.1 } }, seatY = 1.05, seat = "#2a2b30", skirt = CARBON, skirtU = 0.35,
			cab = {
				base = { -2.55, 2.0, 6.5 }, top = { { 1.98, 4.7, -0.75 }, { 2.08, 4.88, 1.3 }, { 1.86, 4.68, 3.5 } }, floor = 0.65,
				bow = 0.6, bowTop = 0.35, rearBow = 0.35, rearTop = 0.3, crown = 0.18, bulge = 0.1,
				side = {
					H.soft({ { 0.08, 0.06 }, { 0.96, 0.06 }, { 0.97, 0.88 }, { 0.08, 0.87 } }, 0.08),
					H.soft({ { 1.02, 0.07 }, { 1.3, 0.08 }, { 1.52, 0.4 }, { 1.32, 0.8 }, { 1.03, 0.88 } }, 0.1),
				},
				rear = H.soft({ { -0.86, 0.1 }, { 0.86, 0.1 }, { 0.86, 0.92 }, { -0.86, 0.92 } }, 0.1),
			},
			chin = { 3.15, 2.7, -8.35, -7.3, 0.36, 0.52 }, tail = { 3.12, 2.8, 8.1, 7.3, 0.55, 0.98 },
			plate = { rear = 1.9 }, bench = { 3.4 }, bowFront = 0.75, bowRear = 0.35, bowReach = 2.2,
		})
		-- One big trapezoid mouth with a bar, ducts outside, upright slanted lamps.
		H.faceHole(K, s, -1, H.soft({ { -1.4, 0.72 }, { 1.4, 0.72 }, { 1.72, 1.35 }, { 1.4, 2.05 }, { -1.4, 2.05 }, { -1.72, 1.35 } }, 0.08), { depth = 0.5 })
		for i = 0, 4 do
			face(K, s, -1, rect(-1.45, 1.45, 0.92 + i * 0.22, 0.94 + i * 0.22), "#3a3c42", "trim", -0.3)
		end
		face(K, s, -1, { { -1.62, 1.44 }, { 1.62, 1.44 }, { 1.56, 1.58 }, { -1.56, 1.58 } }, "#34363c", "trim", -0.06)
		H.faceHole(K, s, -1, H.soft({ { 1.98, 0.8 }, { 2.6, 0.8 }, { 2.62, 1.35 }, { 2.12, 1.28 } }, 0.15), { depth = 0.35 }, true)
		H.hole(K, s, { { -8.15, 2.5 }, { -7.5, 2.05 }, { -6.1, 2.72 }, { -6.05, 2.95 }, { -7.6, 3.3 } }, { depth = 0.14, lip = 0.03, wall = "#26272b", floor = "#17181b" })
		stroke(K, s, { { -7.75, 3.1 }, { -7.55, 2.35 }, { -6.45, 2.8 } }, 0.07, WHITE, "neon", -0.05)
		H.orb(K, s, -7.2, 2.72, 0.16, WHITE, "neon", -0.06)
		H.orb(K, s, -6.8, 2.8, 0.13, "#9ea3ab", "trim", -0.07)
		-- Ducts in the bonnet, gill behind the front wheel.
		H.hole(K, s, H.soft({ { -5.6, 4.15 }, { -5.0, 4.12 }, { -4.95, 4.5 }, { -5.5, 4.55 } }, 0.15), { depth = 0.14, taper = 0 })
		stroke(K, s, { { -8.0, 4.1 }, { -3.0, 4.0 } }, 0.045, "#4a4d54", "trim", 0.012)
		H.hole(K, s, { { -3.42, 1.0 }, { -3.05, 1.0 }, { -2.7, 2.5 }, { -3.2, 2.5 } }, { depth = 0.25 })
		-- Afterburners.
		H.eye(K, s, 1, 1.36, 2.78, 0.36, TAIL, "#3a3c42", 0.16)
		H.eye(K, s, 1, 2.3, 2.76, 0.44, TAIL, "#3a3c42", 0.16)
		H.faceHole(K, s, 1, H.soft({ { -2.4, 1.1 }, { 2.4, 1.1 }, { 2.7, 1.68 }, { -2.7, 1.68 } }, 0.1), { depth = 0.3, floor = "#17181b" })
		pipes(K, { 1.45, 2.05 }, 1.3, 8.42, 0.24)
		fins(K, { 0.3, 0.9 }, 0.5, 1.05, 7.3, 8.15)
		wing(K, 2.8, 4.18, 7.75, 0.85, { legs = { 2.1 }, foot = 3.55, legLayer = "paint", legCol = SIDE })
	end

	-- 1990s twin-turbo legend: round and smooth, triple lamps under glass, tall hoop wing.
	function make.KaitoTora(K)
		local s = car(K, {
			W = 6.6, L = 16.4, H = 4.75, wb = 9.27, r = 1.23, wheel = "WheelStar", arch = 0.12, round = 0.42,
			tints = { "#ef7a18", "#e9e7e2", "#c8141a", "#26282d", "#2b8fd0", "#8d929a" },
			body = {
				{ -8.0, 2.35, 0.6, 1.4, 1.95, 2.12, 2.24, 1.6 },
				{ -7.1, 2.92, 0.5, 1.6, 2.5, 2.46, 2.52, 1.9 },
				{ -6.0, 3.16, 0.48, 1.9, 2.92, 2.78, 2.84, 2.1 },
				{ -4.63, 3.25, 0.48, 2.1, 3.12, 3.0, 3.08, 2.25 },
				{ -2.8, 3.06, 0.48, 1.95, 3.04, 3.16, 3.26, 2.5 },
				{ 1.0, 2.96, 0.48, 1.95, 3.1, 3.26, 3.26, 2.58 },
				{ 3.0, 3.14, 0.48, 2.12, 3.3, 3.42, 3.42, 2.48 },
				{ 4.63, 3.3, 0.5, 2.3, 3.46, 3.52, 3.52, 2.35 },
				{ 6.8, 3.16, 0.75, 2.3, 3.32, 3.42, 3.44, 2.15 },
				{ 7.95, 2.7, 1.05, 2.2, 2.95, 3.2, 3.26, 1.9 },
			},
			open = { -2.2, 6.2 }, doors = { { -1.9, 1.95, rake = 0.15 } }, seatY = 0.95, seat = "#7d7368",
			cab = {
				base = { -2.15, 1.75, 6.3 }, top = { { 1.88, 4.5, -0.55 }, { 1.98, 4.68, 1.0 }, { 1.7, 4.42, 3.1 } }, floor = 0.62,
				bow = 0.7, bowTop = 0.4, rearBow = 0.45, rearTop = 0.35, crown = 0.2, bulge = 0.16,
				side = {
					H.soft({ { 0.09, 0.06 }, { 0.96, 0.06 }, { 0.97, 0.88 }, { 0.09, 0.87 } }, 0.1),
					H.soft({ { 1.03, 0.08 }, { 1.4, 0.14 }, { 1.46, 0.42 }, { 1.3, 0.76 }, { 1.04, 0.87 } }, 0.24),
				},
				rear = H.soft({ { -0.86, 0.1 }, { 0.86, 0.1 }, { 0.86, 0.92 }, { -0.86, 0.92 } }, 0.16),
			},
			chin = { 2.85, 2.2, -7.95, -6.9, 0.38, 0.54 }, tail = { 2.85, 2.3, 7.85, 7.0, 0.6, 0.95 },
			plate = { rear = 1.6 }, bench = {}, mirror = { out = 0.16, up = 0.2 }, bowFront = 1.0, bowRear = 0.6, bowReach = 2.6,
		})
		H.faceHole(K, s, -1, H.soft({ { -1.85, 0.72 }, { 1.85, 0.72 }, { 1.65, 1.3 }, { -1.65, 1.3 } }, 0.16), { depth = 0.5 })
		face(K, s, -1, rect(-1.75, 1.75, 0.98, 1.03), "#3a3c42", "trim", -0.25)
		H.hole(K, s, H.soft({ { -7.7, 2.45 }, { -7.1, 2.15 }, { -6.05, 2.55 }, { -6.1, 3.0 }, { -7.2, 3.5 } }, 0.22), { depth = 0.14, lip = 0.03, wall = "#3a3c42", floor = "#26282d" })
		H.orb(K, s, -7.2, 2.78, 0.25, "#8a9099", "trim", -0.1)
		H.orb(K, s, -7.2, 2.78, 0.19, WHITE, "neon", -0.07)
		H.orb(K, s, -6.78, 2.72, 0.2, "#8a9099", "trim", -0.1)
		H.orb(K, s, -6.78, 2.72, 0.15, WHITE, "neon", -0.07)
		H.orb(K, s, -6.42, 2.76, 0.14, "#e88a1c", "trim", -0.08)
		H.hole(K, s, H.soft({ { -7.6, 0.6 }, { -7.15, 0.55 }, { -7.1, 1.3 }, { -7.5, 1.4 } }, 0.2), { depth = 0.3 })
		H.hole(K, s, H.soft({ { 2.0, 1.55 }, { 2.85, 1.35 }, { 2.9, 2.1 }, { 2.4, 2.35 } }, 0.2), { depth = 0.35, dir = Vector3.new(-0.85, 0, 0.5), taper = 0.02 })
		stroke(K, s, { { -7.4, 4.1 }, { -2.6, 4.0 } }, 0.045, "#7a3c08", "trim", 0.012)
		-- Clusters of round lamps, one big pipe.
		H.faceHole(K, s, 1, H.soft({ { 0.92, 2.28 }, { 2.42, 2.24 }, { 2.55, 2.55 }, { 2.4, 2.92 }, { 0.98, 2.92 } }, 0.22), { depth = 0.12, lip = 0.03, floor = "#2a2c31" }, true)
		for _, x in { { 1.24, 0.2 }, { 1.68, 0.2 }, { 2.14, 0.23 } } do
			face(K, s, 1, disc(x[1], 2.58, x[2], 16), TAIL, "neon", -0.06, true)
			face(K, s, 1, disc(x[1], 2.58, x[2] * 0.45, 12), "#5c0c0a", "trim", -0.045, true)
		end
		pipes(K, { 1.45 }, 0.98, 8.2, 0.3)
		K:layer("paint")
		hexa(K, { 2.3, 2.5, 6.2, 7.3, 3.35 }, { 2.45, 2.65, 7.05, 7.9, 4.6 }, SIDE, { both = true, skip = "b" })
		wing(K, 2.65, 4.52, 7.5, 0.9)
	end

	-- 1980s mountain-pass hatch: folded paper lines, two-tone paint, pop-up lamps.
	function make.KaitoHachi(K)
		local s = car(K, {
			W = 6.1, L = 15, H = 4.95, wb = 8.57, r = 1.12, wheel = "WheelStar", arch = 0.14, round = 0.1, smooth = 24,
			tints = { "#f1f0ea", "#f1f0ea", "#c8141a", "#c9ccd2", "#e8c33a" },
			top = 0.16, tuck = 0.18, lean = 0.05, flare = { out = 3.05, band = 0.16, lip = 0.07 },
			body = {
				{ -7.35, 2.78, 0.75, 1.75, 2.12, 2.24, 2.28, 2.3 },
				{ -6.9, 2.9, 0.62, 1.8, 2.42, 2.5, 2.54, 2.35 },
				{ -4.28, 2.94, 0.58, 1.95, 2.8, 2.9, 2.96, 2.45 },
				{ -2.6, 2.94, 0.58, 2.02, 2.98, 3.08, 3.16, 2.52 },
				{ 1.2, 2.94, 0.58, 2.05, 3.04, 3.16, 3.16, 2.54 },
				{ 4.28, 2.94, 0.6, 2.08, 3.1, 3.24, 3.24, 2.5 },
				{ 6.6, 2.9, 0.7, 2.08, 3.1, 3.24, 3.24, 2.45 },
				{ 7.3, 2.78, 0.85, 2.02, 2.98, 3.12, 3.12, 2.35 },
			},
			special = function(j)
				if j <= 2 then
					return "#1b1c20", "trim"
				end
			end,
			open = { -2.2, 6.6 }, doors = { { -1.85, 1.95, rake = 0.05, handle = "#1b1c20" } }, seatY = 1.1, seat = "#5a2b2b",
			cab = {
				base = { -2.2, 1.85, 6.7 }, top = { { 2.0, 4.64, -0.75 }, { 2.06, 4.76, 1.2 }, { 1.96, 4.66, 3.5 } }, floor = 0.7,
				bow = 0.35, bowTop = 0.18, rearBow = 0.15, rearTop = 0.12, crown = 0.1, bulge = 0.03,
				side = {
					H.soft({ { 0.08, 0.05 }, { 0.96, 0.05 }, { 0.97, 0.9 }, { 0.08, 0.9 } }, 0.05),
					H.soft({ { 1.03, 0.06 }, { 1.62, 0.08 }, { 1.72, 0.3 }, { 1.62, 0.86 }, { 1.04, 0.9 } }, 0.07),
				},
				rear = H.soft({ { -0.88, 0.08 }, { 0.88, 0.08 }, { 0.88, 0.93 }, { -0.88, 0.93 } }, 0.06),
			},
			chin = { 2.95, 2.8, -7.6, -6.8, 0.45, 1.1 }, tail = { 2.95, 2.8, 7.6, 6.8, 0.6, 1.15 },
			plate = { rear = 1.35 }, bench = { 3.3 }, mirror = { layer = "trim", col = "#1b1c20" }, bowFront = 0.2, bowRear = 0.12, bowReach = 1.2,
		})
		H.faceHole(K, s, -1, rect(-1.95, 1.95, 1.72, 2.06), { depth = 0.15, lipLayer = "trim", lipCol = "#1b1c20" })
		face(K, s, -1, rect(-1.95, 1.95, 1.86, 1.9), GREY, "trim", -0.08)
		face(K, s, -1, rect(2.05, 2.65, 1.74, 2.04), "#e88a1c", "neon", 0.02, true)
		H.faceHole(K, s, -1, H.soft(rect(-1.6, 1.6, 1.25, 1.45), 0.1), { depth = 0.2, lipLayer = "trim", lipCol = "#1b1c20" })
		-- Pop-up lamps, up.
		K:layer("paint")
		hexa(K, { 1.35, 2.35, -7.0, -6.2, 2.42 }, { 1.4, 2.3, -6.9, -6.0, 3.02, 2.66 }, SHOULDER, { both = true, skip = "b", top = TOP })
		K:layer("trim")
		hexa(K, { 1.45, 2.25, -7.05, -6.9, 2.47 }, { 1.48, 2.22, -7.0, -6.85, 2.96 }, BLACK, { both = true, skip = "kb" })
		K:layer("neon")
		hexa(K, { 1.55, 2.15, -7.1, -7.0, 2.54 }, { 1.56, 2.14, -7.06, -6.95, 2.88 }, WARM, { both = true, skip = "kb" })
		stroke(K, s, { { -6.8, 4.0 }, { -2.4, 4.0 } }, 0.04, "#6b6d72", "trim", 0.012)
		stroke(K, s, { { -6.6, 3.0 }, { 7.0, 3.0 } }, 0.03, "#a5a49e", "trim", 0.01)
		H.faceHole(K, s, 1, rect(-2.62, 2.62, 2.0, 2.72), { depth = 0.08, lip = 0.02, floor = "#1b1c20" })
		face(K, s, 1, rect(1.45, 2.52, 2.08, 2.64), TAIL, "neon", -0.03, true)
		face(K, s, 1, rect(1.0, 1.4, 2.08, 2.64), "#e88a1c", "trim", -0.03, true)
		pipes(K, { 1.9 }, 0.72, 7.75, 0.18)
		K:layer("trim")
		hexa(K, { -2.15, 2.15, 6.7, 7.25, 3.2 }, { -2.1, 2.1, 6.95, 7.45, 3.46 }, "#1b1c20", { skip = "b" })
	end

	-- German coupe: wide twin nostrils between ringed lamps, big outer intakes, domed bonnet, black roof, kinked rear window,
	-- L-shaped tail lamps, four pipes.
	function make.BrandtFalke(K)
		local s = car(K, {
			W = 6.85, L = 17, H = 5.0, wb = 10.22, r = 1.28, wheel = "WheelTen", arch = 0.12, round = 0.24, smooth = 32,
			tints = { "#2a63c8", "#e6c31e", "#e9e7e2", "#26282d", "#3f7d4a", "#8d929a", "#b01f24" },
			body = {
				{ -8.35, 2.72, 0.66, 1.72, 2.36, 2.6, 2.7, 1.9 },
				{ -7.6, 3.1, 0.52, 1.85, 2.74, 2.84, 2.94, 2.1 },
				{ -6.4, 3.28, 0.5, 2.05, 3.06, 3.06, 3.18, 2.25 },
				{ -5.11, 3.38, 0.5, 2.2, 3.26, 3.22, 3.34, 2.4 },
				{ -2.9, 3.16, 0.5, 2.15, 3.26, 3.36, 3.5, 2.66 },
				{ 1.2, 3.06, 0.5, 2.15, 3.3, 3.46, 3.46, 2.72 },
				{ 3.4, 3.22, 0.5, 2.25, 3.44, 3.58, 3.58, 2.64 },
				{ 5.11, 3.4, 0.52, 2.4, 3.56, 3.68, 3.68, 2.55 },
				{ 7.4, 3.26, 0.75, 2.4, 3.5, 3.68, 3.7, 2.45 },
				{ 8.35, 2.95, 1.05, 2.35, 3.28, 3.56, 3.62, 2.3 },
			},
			open = { -2.4, 5.8 }, doors = { { -1.85, 2.45, rake = 0.12 } }, seatY = 1.1, seat = "#a63b2a", skirt = CARBON, skirtU = 0.3,
			cab = {
				base = { -2.4, 2.3, 5.9 }, top = { { 2.0, 4.72, -0.55 }, { 2.12, 4.92, 1.6 }, { 1.88, 4.7, 3.8 } }, floor = 0.68,
				bow = 0.6, bowTop = 0.35, rearBow = 0.35, rearTop = 0.3, crown = 0.18, bulge = 0.12,
				side = {
					H.soft({ { 0.08, 0.06 }, { 0.965, 0.06 }, { 0.97, 0.89 }, { 0.08, 0.88 } }, 0.08),
					H.soft({ { 1.02, 0.06 }, { 1.38, 0.06 }, { 1.62, 0.34 }, { 1.4, 0.78 }, { 1.03, 0.88 } }, 0.12),
				},
				sideStyle = function(t, v)
					return if v > 0.9 then CARBON else nil
				end,
				roofStyle = function()
					return CARBON
				end,
				rear = H.soft({ { -0.86, 0.1 }, { 0.86, 0.1 }, { 0.86, 0.92 }, { -0.86, 0.92 } }, 0.1),
			},
			chin = { 3.08, 2.6, -8.3, -7.3, 0.38, 0.54 }, tail = { 3.0, 2.6, 8.25, 7.5, 0.55, 0.98 },
			plate = { rear = 2.0 }, bench = { 3.7 }, bowFront = 0.85, bowRear = 0.45, bowReach = 2.2,
		})
		-- Twin nostrils with bright rims and upright bars.
		local nostril = H.soft({ { 0.1, 1.82 }, { 0.95, 1.8 }, { 1.18, 2.14 }, { 1.02, 2.5 }, { 0.1, 2.54 } }, 0.2)
		H.faceHole(K, s, -1, nostril, { depth = 0.3, lip = 0.06, lipLayer = "trim", lipCol = "#33353b" }, true)
		local ring = {}
		for i, p in nostril do
			ring[i] = p
		end
		ring[#ring + 1] = nostril[1]
		faceLine(K, s, -1, ring, 0.06, "#1b1c20", "trim", 0.025, true)
		for i = 0, 4 do
			face(K, s, -1, rect(0.22 + i * 0.17, 0.27 + i * 0.17, 1.8, 2.54), "#3a3c42", "trim", -0.1, true)
		end
		-- Lamps: two rings of light behind a slanted glass.
		H.faceHole(K, s, -1, H.soft({ { 1.42, 1.98 }, { 2.72, 1.95 }, { 2.62, 2.38 }, { 1.36, 2.42 } }, 0.14), { depth = 0.14, lip = 0.03, wall = "#26272b", floor = "#17181b" }, true)
		for _, x in { 1.76, 2.3 } do
			face(K, s, -1, disc(x, 2.19, 0.19, 16), WHITE, "neon", -0.07, true)
			face(K, s, -1, disc(x, 2.19, 0.13, 14), "#26282d", "trim", -0.06, true)
			face(K, s, -1, disc(x, 2.19, 0.075, 10), "#aeb4bd", "trim", -0.05, true)
		end
		H.hole(K, s, H.soft({ { -8.33, 2.35 }, { -7.55, 2.42 }, { -7.4, 2.7 }, { -8.33, 2.88 } }, 0.1), { depth = 0.08, lip = 0.02, floor = "#1b1c20" })
		stroke(K, s, { { -8.25, 2.55 }, { -7.65, 2.56 } }, 0.05, WHITE, "neon", -0.03)
		-- Lower face: wide centre, big outer openings with a blade.
		H.faceHole(K, s, -1, H.soft({ { -1.0, 0.76 }, { 1.0, 0.76 }, { 1.2, 1.42 }, { -1.2, 1.42 } }, 0.1), { depth = 0.45 })
		H.faceHole(K, s, -1, H.soft({ { 1.32, 0.76 }, { 2.4, 0.78 }, { 2.62, 1.2 }, { 2.2, 1.62 }, { 1.5, 1.4 } }, 0.1), { depth = 0.45 }, true)
		faceLine(K, s, -1, { { 1.35, 1.0 }, { 2.5, 1.05 } }, 0.06, "#3a3c42", "trim", -0.2, true)
		-- Two folds up the bonnet, gill behind the wheel.
		stroke(K, s, { { -8.0, 4.42 }, { -5, 4.3 }, { -2.8, 4.3 } }, 0.045, "#173a7a", "trim", 0.012)
		stroke(K, s, { { -8.1, 4.02 }, { -2.8, 4.0 } }, 0.04, "#173a7a", "trim", 0.012)
		H.hole(K, s, { { -3.5, 1.15 }, { -3.2, 1.1 }, { -2.75, 2.25 }, { -3.2, 2.3 } }, { depth = 0.2 })
		stroke(K, s, { { -3.0, 2.62 }, { 5.0, 2.72 }, { 8.0, 2.62 } }, 0.035, "#1c468f", "trim", 0.01)
		-- L-shaped lamps, four pipes in a black valance.
		H.faceHole(K, s, 1, H.soft({ { 1.25, 2.5 }, { 2.98, 2.42 }, { 2.82, 3.08 }, { 1.25, 3.02 } }, 0.1), { depth = 0.08, lip = 0.02, floor = "#4a0a0a" }, true)
		faceLine(K, s, 1, { { 1.35, 2.64 }, { 2.35, 2.6 }, { 2.62, 2.95 } }, 0.12, TAIL, "neon", -0.035, true)
		faceLine(K, s, 1, { { 1.35, 2.86 }, { 2.2, 2.86 } }, 0.05, TAIL, "neon", -0.035, true)
		decal(K, s, { { 7.55, 2.2 }, { 8.33, 2.15 }, { 8.33, 2.72 }, { 7.65, 2.45 } }, TAIL, "neon", 0.012)
		H.faceHole(K, s, 1, H.soft({ { -2.3, 1.12 }, { 2.3, 1.12 }, { 2.6, 1.6 }, { -2.6, 1.6 } }, 0.1), { depth = 0.25, floor = "#17181b" })
		pipes(K, { 1.25, 1.82 }, 1.28, 8.55, 0.23, "#5a5d64")
		fins(K, { 0.3, 0.75 }, 0.5, 1.05, 7.5, 8.35)
		K:layer("trim")
		hexa(K, { -2.25, 2.25, 7.55, 8.2, 3.64 }, { -2.2, 2.2, 7.9, 8.4, 3.84 }, CARBON, { skip = "b" })
	end

	-- 1967 fastback: shark mouth, stripes, side scoops, three-bar lamps.
	function make.HaldenStallion(K)
		local st = "#f1f0ea"
		local s, _, _, gh = car(K, {
			W = 6.6, L = 16.9, H = 4.8, wb = 10.0, r = 1.26, wheel = "WheelStar", arch = 0.14, round = 0.2, smooth = 32,
			tints = { "#565c66", "#1f3a7a", "#b01f24", "#2f5d3a", "#e9e7e2", "#26282d" },
			top = 0.2, tuck = 0.26,
			body = {
				{ -8.3, 2.9, 0.95, 1.9, 2.46, 2.66, 2.76, 2.1, { 0.35, 0.18, -0.05, -0.12, -0.08, -0.08 } },
				{ -7.4, 3.04, 0.62, 1.95, 2.84, 2.9, 3.0, 2.25 },
				{ -5.0, 3.16, 0.58, 2.1, 3.04, 3.14, 3.28, 2.4 },
				{ -2.8, 3.1, 0.58, 2.12, 3.1, 3.22, 3.38, 2.56 },
				{ 1.2, 3.04, 0.58, 2.15, 3.12, 3.28, 3.28, 2.62 },
				{ 3.2, 3.18, 0.58, 2.28, 3.3, 3.42, 3.42, 2.55 },
				{ 5.0, 3.27, 0.6, 2.35, 3.38, 3.48, 3.48, 2.45 },
				{ 7.5, 3.1, 0.8, 2.32, 3.32, 3.42, 3.44, 2.35 },
				{ 8.25, 2.88, 1.05, 2.22, 3.16, 3.32, 3.36, 2.25 },
			},
			open = { -2.2, 7.4 }, doors = { { -1.85, 1.95, rake = 0.05 } }, seatY = 1.0, seat = "#26272b",
			cab = {
				base = { -2.25, 1.7, 7.5 }, top = { { 1.98, 4.54, -0.9 }, { 2.06, 4.68, 0.7 }, { 1.92, 4.5, 2.9 } }, floor = 0.7,
				bow = 0.5, bowTop = 0.25, rearBow = 0.3, rearTop = 0.2, crown = 0.15, bulge = 0.08,
				side = {
					H.soft({ { 0.08, 0.06 }, { 0.98, 0.06 }, { 1.1, 0.5 }, { 1.03, 0.86 }, { 0.08, 0.88 } }, 0.1),
				},
				rear = H.soft({ { -0.8, 0.34 }, { 0.8, 0.34 }, { 0.84, 0.92 }, { -0.84, 0.92 } }, 0.14),
			},
			chin = { 3.0, 2.7, -8.3, -7.4, 0.55, 0.92 }, tail = { 3.05, 2.8, 8.3, 7.5, 0.75, 1.15 },
			plate = { rear = 1.4 }, bench = {}, bowFront = 0.5, bowRear = 0.2, bowReach = 1.8,
			mirror = { out = 0.05, up = 0.14, layer = "trim", col = SILVER },
		})
		-- Deep grille, round lamps at its ends and two in the middle.
		H.faceHole(K, s, -1, H.soft({ { -2.7, 1.52 }, { 2.7, 1.52 }, { 2.6, 2.46 }, { -2.6, 2.46 } }, 0.05), { depth = 0.4, lip = 0.06, lipLayer = "trim", lipCol = SILVER })
		for i = 0, 5 do
			face(K, s, -1, rect(-1.75, 1.75, 1.62 + i * 0.15, 1.64 + i * 0.15), "#3a3c42", "trim", -0.22)
		end
		both(function(k)
			for _, p in { { 2.2, 0.4 }, { 0.62, 0.29 } } do
				K:layer("trim")
				H.lamp(K, k * p[1], 1.98, -8.38, p[2], 8, -1, 0.4, SILVER, SILVER)
				K:layer("neon")
				H.lamp(K, k * p[1], 1.98, -8.4, p[2] * 0.82, 8, -1, 0.05, WARM, nil)
			end
		end)
		K:layer("trim")
		hexa(K, { -2.95, 2.95, -8.72, -8.5, 1.2 }, { -2.95, 2.95, -8.72, -8.5, 1.42 }, SILVER)
		hexa(K, { -2.95, 2.95, 8.38, 8.6, 1.3 }, { -2.95, 2.95, 8.38, 8.6, 1.52 }, SILVER)
		-- Twin stripes nose to tail.
		decal(K, s, { { -8.2, 4.42 }, { -2.4, 4.52 }, { -2.4, 4.9 }, { -8.2, 4.88 } }, st, "trim", 0.015)
		if gh then
			H.lay(K, gh.roofGrid, { { 0.02, 0.12 }, { 1.98, 0.12 }, { 1.98, 0.42 }, { 0.02, 0.42 } }, st, "trim", 0.015)
			H.lay(K, gh.roofGrid, { { 0.02, -0.42 }, { 1.98, -0.42 }, { 1.98, -0.12 }, { 0.02, -0.12 } }, st, "trim", 0.015)
			H.lay(K, gh.rearGrid, { { 0.12, 0.0 }, { 0.42, 0.0 }, { 0.42, 0.32 }, { 0.12, 0.32 } }, st, "trim", 0.015)
			H.lay(K, gh.rearGrid, { { -0.42, 0.0 }, { -0.12, 0.0 }, { -0.12, 0.32 }, { -0.42, 0.32 } }, st, "trim", 0.015)
			for i = 0, 3 do -- louvres in the pillar
				H.lay(K, gh.sideGrid, { { 1.24 + i * 0.07, 0.34 }, { 1.27 + i * 0.07, 0.34 }, { 1.26 + i * 0.07, 0.76 - i * 0.03 }, { 1.23 + i * 0.07, 0.76 - i * 0.03 } }, BLACK, "trim", 0.012)
			end
		end
		K:layer("paint")
		hexa(K, { -1.1, 1.1, -5.6, -3.2, 3.2 }, { -0.9, 0.9, -5.2, -3.3, 3.62 }, SHOULDER, { skip = "bf", top = TOP })
		K:layer("trim")
		hexa(K, { -1.1, 1.1, -5.62, -5.5, 3.2 }, { -0.9, 0.9, -5.22, -5.1, 3.62 }, BLACK, { skip = "btkrl" })
		-- Scoops on the flank, sill stripe.
		H.hole(K, s, H.soft({ { 1.95, 1.3 }, { 2.9, 1.15 }, { 3.0, 2.2 }, { 2.25, 2.4 } }, 0.12), { depth = 0.4, lip = 0.06, dir = Vector3.new(-0.85, 0, 0.5), taper = 0.02 })
		stroke(K, s, { { -3.3, 0.55 }, { 3.3, 0.55 } }, 0.12, st, "trim", 0.015)
		stroke(K, s, { { -8.0, 2.2 }, { 1.6, 2.05 } }, 0.035, "#33363c", "trim", 0.01)
		-- Tail: concave panel with three bars each side.
		H.faceHole(K, s, 1, rect(-2.68, 2.68, 2.08, 2.98), { depth = 0.1, lip = 0.03, floor = "#34373d" })
		for i = 0, 2 do
			face(K, s, 1, rect(1.24 + i * 0.47, 1.6 + i * 0.47, 2.18, 2.88), TAIL, "neon", -0.04, true)
		end
		face(K, s, 1, disc(0, 2.52, 0.24, 18), SILVER, "trim", -0.05)
		pipes(K, { 1.9 }, 0.72, 8.5, 0.21)
		K:layer("paint")
		hexa(K, { -2.8, 2.8, 7.5, 8.15, 3.3 }, { -2.7, 2.7, 7.95, 8.4, 3.76 }, SHOULDER, { skip = "b", back = SIDE, top = TOP })
	end

	-- Modern muscle: slab sides, hollow dark grille with four ringed lamps, scooped bonnet, wide tail lamps.
	function make.HaldenBrawler(K)
		local black = "#202126"
		local s = car(K, {
			W = 6.98, L = 17.8, H = 5.1, wb = 10.45, r = 1.31, wheel = "WheelStar", arch = 0.13, round = 0.18, smooth = 32,
			tints = { "#7a2fa0", "#e2641b", "#c2231f", "#5fae2e", "#26282d", "#e9e7e2", "#1f4f9c" },
			top = 0.22,
			body = {
				{ -8.8, 3.0, 0.8, 1.95, 2.56, 2.8, 2.88, 2.3 },
				{ -7.9, 3.24, 0.6, 2.05, 2.96, 3.04, 3.12, 2.45 },
				{ -6.6, 3.34, 0.55, 2.18, 3.18, 3.24, 3.36, 2.5 },
				{ -5.22, 3.44, 0.55, 2.3, 3.32, 3.36, 3.48, 2.56 },
				{ -2.8, 3.24, 0.55, 2.22, 3.34, 3.48, 3.62, 2.72 },
				{ 1.2, 3.18, 0.55, 2.25, 3.36, 3.52, 3.52, 2.76 },
				{ 3.4, 3.34, 0.55, 2.4, 3.58, 3.72, 3.72, 2.68 },
				{ 5.22, 3.47, 0.58, 2.5, 3.68, 3.82, 3.82, 2.6 },
				{ 7.8, 3.34, 0.8, 2.5, 3.64, 3.8, 3.8, 2.5 },
				{ 8.65, 3.1, 1.05, 2.4, 3.46, 3.68, 3.7, 2.4 },
			},
			open = { -2.3, 5.9 }, doors = { { -1.8, 2.55, rake = 0.08 } }, seatY = 1.15, seat = "#2a2b30",
			cab = {
				base = { -2.3, 2.3, 6.0 }, top = { { 2.04, 4.82, -0.75 }, { 2.16, 4.98, 1.5 }, { 1.98, 4.8, 3.6 } }, floor = 0.7,
				bow = 0.55, bowTop = 0.3, rearBow = 0.3, rearTop = 0.25, crown = 0.16, bulge = 0.08,
				side = {
					H.soft({ { 0.08, 0.06 }, { 0.98, 0.06 }, { 0.99, 0.88 }, { 0.08, 0.87 } }, 0.07),
					H.soft({ { 1.03, 0.08 }, { 1.24, 0.1 }, { 1.3, 0.45 }, { 1.2, 0.8 }, { 1.03, 0.86 } }, 0.12),
				},
				rear = H.soft({ { -0.84, 0.1 }, { 0.84, 0.1 }, { 0.84, 0.92 }, { -0.84, 0.92 } }, 0.1),
			},
			chin = { 3.2, 2.95, -8.8, -7.9, 0.42, 0.62 }, tail = { 3.15, 2.9, 8.6, 7.9, 0.6, 1.0 },
			plate = { rear = 1.6 }, bench = { 3.6 }, bowFront = 0.45, bowRear = 0.25, bowReach = 1.8,
		})
		-- Hollow grille with the lamps standing in it.
		H.faceHole(K, s, -1, H.soft({ { -2.85, 1.76 }, { 2.85, 1.76 }, { 2.7, 2.54 }, { -2.7, 2.54 } }, 0.06), { depth = 0.45, lip = 0.1 })
		face(K, s, -1, rect(-1.05, 1.05, 1.86, 1.92), "#5a5d64", "trim", -0.15)
		face(K, s, -1, rect(-1.05, 1.05, 2.36, 2.42), "#5a5d64", "trim", -0.15)
		for i = 0, 2 do
			face(K, s, -1, rect(-1.05, 1.05, 1.98 + i * 0.12, 2.0 + i * 0.12), "#33353b", "trim", -0.25)
		end
		both(function(k)
			for _, x in { 1.5, 2.3 } do
				K:layer("trim")
				H.lamp(K, k * x, 2.15, -8.78, 0.33, 8, -1, 0.35, "#33353b", "#33353b")
				K:layer("neon")
				H.lamp(K, k * x, 2.15, -8.8, 0.3, 8, -1, 0.04, WHITE, nil)
				K:layer("trim")
				H.lamp(K, k * x, 2.15, -8.82, 0.21, 8, -1, 0.04, "#33353b", nil)
				H.lamp(K, k * x, 2.15, -8.84, 0.11, 8, -1, 0.04, "#aeb4bd", nil)
			end
		end)
		H.faceHole(K, s, -1, H.soft({ { -2.3, 0.88 }, { 2.3, 0.88 }, { 2.5, 1.42 }, { -2.5, 1.42 } }, 0.08), { depth = 0.45 })
		face(K, s, -1, rect(-2.3, 2.3, 1.12, 1.17), "#33353b", "trim", -0.22)
		-- Bonnet: black centre with a scoop; stripe along the shoulder.
		decal(K, s, { { -8.5, 4.5 }, { -2.6, 4.45 }, { -2.6, 5 }, { -8.5, 5 } }, black, "trim", 0.012)
		K:layer("trim")
		hexa(K, { -0.95, 0.95, -6.6, -4.2, 3.32 }, { -0.75, 0.75, -6.4, -4.4, 3.74 }, black, { skip = "bf", top = "#2c2e34" })
		hexa(K, { -0.93, 0.93, -6.5, -6.4, 3.32 }, { -0.75, 0.75, -6.32, -6.2, 3.7 }, "#0a0a0b", { skip = "btkrl" })
		stroke(K, s, { { -8.2, 2.62 }, { -7.0, 2.62 } }, 0.15, black, "trim", 0.012)
		stroke(K, s, { { -3.5, 2.62 }, { 3.6, 2.62 } }, 0.15, black, "trim", 0.012)
		stroke(K, s, { { -3.3, 1.2 }, { 3.3, 1.35 } }, 0.035, "#40185a", "trim", 0.01)
		-- Tail: two wide lamps in one dark hollow.
		H.faceHole(K, s, 1, H.soft({ { -2.92, 2.42 }, { 2.92, 2.42 }, { 2.75, 3.24 }, { -2.75, 3.24 } }, 0.07), { depth = 0.14, lip = 0.04, floor = "#17181b" })
		face(K, s, 1, H.soft({ { 0.85, 2.56 }, { 2.74, 2.56 }, { 2.62, 3.1 }, { 0.85, 3.1 } }, 0.1), TAIL, "neon", -0.06, true)
		face(K, s, 1, H.soft({ { 1.1, 2.72 }, { 2.5, 2.72 }, { 2.44, 2.94 }, { 1.1, 2.94 } }, 0.1), "#2a0605", "trim", -0.045, true)
		pipes(K, { 2.0 }, 0.86, 8.85, 0.27)
		K:layer("trim")
		hexa(K, { -2.75, 2.75, 7.8, 8.55, 3.72 }, { -2.65, 2.65, 8.25, 8.75, 4.06 }, black, { skip = "b" })
	end
end
