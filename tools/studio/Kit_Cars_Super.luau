-- Supercars (Kit_Cars module). Proportions follow real cars of the type; names are ours and nothing carries a badge.
return function(H, make)
	local car, decal, stroke, face, faceLine, rect, disc = H.car, H.decal, H.stroke, H.face, H.faceLine, H.rect, H.disc
	local hexa, both, wing, pipes, fins = H.hexa, H.both, H.wing, H.pipes, H.fins
	local BLACK, DARK, GREY, SILVER, WHITE, TAIL, CARBON = H.BLACK, H.DARK, H.GREY, H.SILVER, H.WHITE, H.TAIL, H.CARBON

	-- Engine cover: slats across the slope between two points of the rear deck.
	local function slats(K, n, z0, y0, w0, z1, y1, w1, col)
		K:layer("trim")
		for i = 0, n - 1 do
			local t = (i + 0.5) / n
			local z, y, w = z0 + (z1 - z0) * t, y0 + (y1 - y0) * t, w0 + (w1 - w0) * t
			hexa(K, { -w, w, z - 0.22, z + 0.22, y + 0.02, y - 0.02 }, { -w, w, z - 0.2, z + 0.24, y + 0.18, y + 0.08 }, col or DARK, { skip = "b", top = GREY })
		end
	end

	-- V12 wedge of the 2010s: arrow nose between two huge intakes, Y lamps, shoulder cut open behind the door, slatted back,
	-- hexagon outlets in a tail that leans over the diffuser.
	function make.CorsoVento(K)
		local s, _, _, gh = car(K, {
			W = 7.25, L = 17.1, H = 4.15, wb = 9.67, r = 1.27, wheel = "WheelY", arch = 0.11, round = 0.1, smooth = 24,
			tints = { "#e8641c", "#f2c014", "#7bc62d", "#d4262a", "#e9e7e2", "#26282d", "#2a63c8" },
			body = {
				{ -8.55, 2.55, 0.62, 1.12, 1.36, 1.46, 1.5, 1.2 },
				{ -7.6, 3.2, 0.45, 1.3, 1.82, 1.86, 1.9, 1.7 },
				{ -6.3, 3.48, 0.42, 1.7, 2.5, 2.24, 2.16, 2.0 },
				{ -4.83, 3.57, 0.42, 1.95, 2.86, 2.58, 2.5, 2.3 },
				{ -3.4, 3.42, 0.42, 1.85, 2.78, 2.76, 2.82, 2.62 },
				{ 0.4, 3.2, 0.42, 1.65, 2.84, 2.96, 2.98, 2.72 },
				{ 2.4, 3.44, 0.42, 1.95, 3.12, 3.22, 3.22, 2.55 },
				{ 4.83, 3.6, 0.5, 2.2, 3.3, 3.42, 3.42, 2.35 },
				{ 7.1, 3.48, 0.85, 2.3, 3.2, 3.36, 3.4, 2.3 },
				{ 8.35, 3.2, 1.25, 2.4, 3.05, 3.24, 3.32, 2.3 },
			},
			noseLean = { 0.35, 0.05, -0.1, 0.05, 0.2, 0.1 }, tailLean = { -0.75, -0.3, 0.1, 0.02, -0.12, -0.08 },
			open = { -3.1, 6.6 }, doors = { { -2.7, 1.0, rake = 0.5, rake2 = 0.1, handle = false } }, seatY = 0.7, skirt = CARBON, skirtU = 0.5,
			cab = {
				base = { -3.0, 0.75, 6.75 }, top = { { 1.86, 3.92, -0.55 }, { 1.95, 4.04, 0.5 }, { 1.45, 3.88, 1.6 } }, tubEnd = 1.3, floor = 0.5,
				bow = 1.05, bowTop = 0.4, rearBow = 0.15, rearTop = 0.15, crown = 0.13, bulge = 0.06,
				side = { { { 0.1, 0.08 }, { 0.98, 0.1 }, { 1.2, 0.5 }, { 0.98, 0.84 }, { 0.1, 0.86 } } },
				rear = { { -0.72, 0.1 }, { 0.72, 0.1 }, { 0.86, 0.5 }, { 0.72, 0.9 }, { -0.72, 0.9 }, { -0.86, 0.5 }, floor = "#131417", floorLayer = "trim", depth = 0.3 },
			},
			chin = { 3.12, 2.2, -8.2, -7.2, 0.36, 0.46 }, tail = { 3.1, 2.7, 7.75, 6.9, 0.55, 0.85 }, mirror = { out = 0.32, up = 0.2 },
			plate = { rear = 2.45 }, bowFront = 1.3, bowRear = 0.2, bowReach = 2.4,
		})
		-- Nose: two big intakes either side of a painted arrow, with a blade through each.
		H.faceHole(K, s, -1, { { 0.4, 0.72 }, { 2.25, 0.7 }, { 2.38, 1.1 }, { 1.2, 1.32 }, { 0.4, 0.95 } }, { depth = 0.6, lip = 0.05 }, true)
		face(K, s, -1, { { 0.7, 0.9 }, { 2.2, 0.8 }, { 2.2, 0.86 }, { 0.7, 0.96 } }, GREY, "trim", -0.2, true)
		H.hole(K, s, { { -8.2, 0.25 }, { -7.45, 0.3 }, { -7.2, 1.55 }, { -8.1, 1.8 } }, { depth = 0.45 })
		-- Y lamps in angular housings.
		H.hole(K, s, { { -8.0, 2.62 }, { -6.75, 2.3 }, { -6.3, 2.72 }, { -6.75, 3.35 }, { -7.75, 3.6 } }, { depth = 0.14, lip = 0.03, wall = "#26272b", floor = "#17181b" })
		stroke(K, s, { { -7.8, 2.85 }, { -7.2, 2.82 } }, 0.1, WHITE, "neon", -0.05)
		stroke(K, s, { { -7.2, 2.82 }, { -6.65, 2.5 } }, 0.08, WHITE, "neon", -0.05)
		stroke(K, s, { { -7.2, 2.82 }, { -6.85, 3.2 } }, 0.08, WHITE, "neon", -0.05)
		-- Creases of the bonnet meet at the point of the nose.
		stroke(K, s, { { -8.3, 4.6 }, { -5, 4.05 }, { -3.7, 4.0 } }, 0.05, "#5b2408", "trim", 0.015)
		-- The cut behind the door: a tall opening and a lower one, a painted blade between.
		H.hole(K, s, { { 1.35, 2.35 }, { 3.1, 1.95 }, { 3.2, 2.5 }, { 2.7, 3.3 }, { 1.95, 3.45 } }, { depth = 0.6, lip = 0.08, dir = Vector3.new(-0.85, 0, 0.5), taper = 0.02 })
		H.hole(K, s, { { 1.2, 0.75 }, { 3.1, 0.7 }, { 3.15, 1.6 }, { 1.75, 1.85 } }, { depth = 0.5, lip = 0.06, dir = Vector3.new(-0.85, 0, 0.5), taper = 0.02 })
		-- Tail: hexagon outlets, three-pointed lamps, wide pipes in the middle.
		H.faceHole(K, s, 1, { { 1.0, 1.7 }, { 2.5, 1.62 }, { 2.85, 2.0 }, { 2.6, 2.42 }, { 1.05, 2.42 } }, { depth = 0.5, lip = 0.06, floor = "#101114" }, true)
		for i = 0, 3 do
			face(K, s, 1, rect(1.15, 2.7, 1.78 + i * 0.16, 1.81 + i * 0.16), "#3a3c42", "trim", -0.2, true)
		end
		H.faceHole(K, s, 1, { { 1.15, 2.62 }, { 2.75, 2.62 }, { 2.7, 2.98 }, { 1.25, 3.0 } }, { depth = 0.12, lip = 0.02, wall = "#1b1c20", floor = "#1b1c20" }, true)
		faceLine(K, s, 1, { { 1.4, 2.82 }, { 1.75, 2.82 }, { 2.05, 2.92 } }, 0.07, TAIL, "neon", -0.05, true)
		faceLine(K, s, 1, { { 1.75, 2.82 }, { 2.05, 2.7 } }, 0.07, TAIL, "neon", -0.05, true)
		faceLine(K, s, 1, { { 2.15, 2.82 }, { 2.35, 2.82 }, { 2.62, 2.92 } }, 0.07, TAIL, "neon", -0.05, true)
		faceLine(K, s, 1, { { 2.35, 2.82 }, { 2.62, 2.7 } }, 0.07, TAIL, "neon", -0.05, true)
		H.faceHole(K, s, 1, { { -0.85, 1.35 }, { 0.85, 1.35 }, { 0.65, 1.85 }, { -0.65, 1.85 } }, { depth = 0.3, lip = 0 })
		pipes(K, { 0.24, 0.62 }, 1.58, 8.15, 0.17)
		fins(K, { 0.5, 1.1, 1.7, 2.3 }, 0.5, 1.15, 6.9, 7.95)
		if gh then
			H.louvers(K, gh.rear, { 0.16, 0.32, 0.48, 0.64 }, 0.74, 0.12, 0.1, H.g(0.9), "paint")
		end
		K:layer("paint")
		hexa(K, { -2.6, 2.6, 7.5, 8.2, 3.2, 3.24 }, { -2.5, 2.5, 7.9, 8.42, 3.34, 3.42 }, H.SHOULDER, { skip = "b", back = H.SIDE, top = H.TOP })
	end

	-- Mid-engined V8 berlinetta: one line from nose to tail, wide low mouth, long narrow lamps, hollow behind the side
	-- window, louvred glass over the engine, four round lamps.
	function make.VarroStrada(K)
		local s, _, _, gh = car(K, {
			W = 7.05, L = 16.5, H = 4.3, wb = 9.46, r = 1.25, wheel = "WheelY", arch = 0.12,
			tints = { "#c8141a", "#c8141a", "#f0c418", "#e9e7e2", "#25282e", "#1f4da0" },
			body = {
				{ -8.3, 2.5, 0.62, 1.2, 1.62, 1.74, 1.78, 1.5 },
				{ -7.6, 3.02, 0.45, 1.35, 2.05, 2.02, 2.0, 1.85 },
				{ -6.2, 3.36, 0.42, 1.75, 2.72, 2.42, 2.3, 2.1 },
				{ -4.73, 3.47, 0.42, 2.0, 3.04, 2.74, 2.62, 2.35 },
				{ -3.3, 3.34, 0.42, 1.9, 2.92, 2.88, 2.92, 2.68 },
				{ 0.6, 3.16, 0.42, 1.75, 2.9, 3.02, 3.02, 2.74 },
				{ 2.6, 3.4, 0.42, 2.0, 3.18, 3.26, 3.26, 2.62 },
				{ 4.73, 3.52, 0.5, 2.2, 3.4, 3.42, 3.42, 2.35 },
				{ 6.9, 3.4, 0.72, 2.2, 3.28, 3.32, 3.34, 2.15 },
				{ 8.0, 3.02, 1.0, 2.1, 3.0, 3.16, 3.22, 1.95 },
			},
			open = { -2.9, 6.1 }, doors = { { -2.6, 1.25, rake = 0.25, rake2 = 0.35, handle = false } }, seatY = 0.75, seat = "#b9a382", skirt = CARBON, skirtU = 0.4,
			cab = {
				base = { -2.75, 0.9, 6.3 }, top = { { 1.95, 4.02, -0.7 }, { 2.02, 4.16, 0.55 }, { 1.62, 3.98, 1.75 } }, tubEnd = 1.4, floor = 0.5,
				bow = 0.95, bowTop = 0.45, rearBow = 0.3, rearTop = 0.2, crown = 0.2, bulge = 0.16,
				side = { H.soft({ { 0.1, 0.06 }, { 1.02, 0.06 }, { 1.3, 0.3 }, { 1.12, 0.78 }, { 0.72, 0.88 }, { 0.1, 0.87 } }, 0.22) },
				rear = H.soft({ { -0.8, 0.1 }, { 0.8, 0.1 }, { 0.84, 0.9 }, { -0.84, 0.9 } }, 0.12),
			},
			chin = { 3.0, 2.3, -8.22, -7.2, 0.34, 0.44 }, tail = { 3.0, 2.6, 8.05, 7.2, 0.5, 0.86 },
			plate = { rear = 2.0 }, mirror = { out = 0.2, up = 0.2 }, bowFront = 1.1, bowRear = 0.55, bowReach = 2.6,
		})
		-- Mouth: one wide opening with a blade in it; upright ducts at the corners.
		H.faceHole(K, s, -1, H.soft({ { -1.95, 0.7 }, { 1.95, 0.7 }, { 2.12, 1.05 }, { 1.45, 1.36 }, { -1.45, 1.36 }, { -2.12, 1.05 } }, 0.2), { depth = 0.55, lip = 0.08, floor = "#0d0e10" })
		face(K, s, -1, rect(-1.98, 1.98, 0.96, 1.0), GREY, "trim", -0.22)
		face(K, s, -1, rect(-1.8, 1.8, 1.14, 1.18), GREY, "trim", -0.3)
		face(K, s, -1, rect(-1.95, 1.95, 0.8, 0.84), GREY, "trim", -0.3)
		H.hole(K, s, H.soft({ { -7.95, 0.35 }, { -7.55, 0.35 }, { -7.3, 1.75 }, { -7.75, 1.85 } }, 0.2), { depth = 0.35 })
		-- Lamps running up the wing.
		H.hole(K, s, H.soft({ { -7.72, 2.72 }, { -7.2, 2.42 }, { -5.75, 2.72 }, { -5.45, 2.95 }, { -7.1, 3.42 } }, 0.14), { depth = 0.13, lip = 0.03, wall = "#26272b", floor = "#1b1c20" })
		stroke(K, s, { { -7.45, 2.68 }, { -7.05, 2.58 }, { -5.8, 2.82 } }, 0.07, WHITE, "neon", -0.05)
		H.orb(K, s, -7.05, 2.92, 0.17, WHITE, "neon", -0.06)
		H.orb(K, s, -6.6, 2.92, 0.13, "#9ea3ab", "trim", -0.07)
		-- Air slot across the bonnet, which leaves through a dip behind it.
		H.hole(K, s, { { -7.35, 4.2 }, { -7.0, 4.12 }, { -6.95, 5 }, { -7.3, 5 } }, { depth = 0.22, dir = Vector3.new(0, -0.7, 0.7), open = { [3] = true }, taper = 0 })
		stroke(K, s, { { -6.9, 4.05 }, { -5, 4.0 }, { -3.4, 4.05 } }, 0.04, "#77090d", "trim", 0.015)
		-- Hollow behind the side window, split by a blade; scallop low on the door.
		H.hole(K, s, H.soft({ { 1.45, 3.35 }, { 2.9, 2.72 }, { 3.35, 2.95 }, { 3.15, 3.72 }, { 2.0, 3.82 } }, 0.2), { depth = 0.5, lip = 0.1, dir = Vector3.new(-0.9, -0.1, 0.45), taper = 0.02 })
		stroke(K, s, { { -2.9, 1.2 }, { 0.5, 1.45 }, { 2.9, 1.95 } }, 0.05, "#6d0b10", "trim", 0.015)
		H.hole(K, s, H.soft({ { 2.2, 0.55 }, { 3.15, 0.5 }, { 3.05, 1.2 } }, 0.2), { depth = 0.25 })
		-- Tail: four round lamps, mesh between them, black lower half with the pipes in it.
		H.eye(K, s, 1, 1.58, 2.6, 0.29, TAIL)
		H.eye(K, s, 1, 2.24, 2.6, 0.29, TAIL)
		H.faceHole(K, s, 1, H.soft(rect(-1.15, 1.15, 2.48, 2.78), 0.2), { depth = 0.25 })
		H.faceHole(K, s, 1, H.soft({ { -2.35, 1.12 }, { 2.35, 1.12 }, { 2.62, 1.55 }, { 2.3, 1.86 }, { -2.3, 1.86 }, { -2.62, 1.55 } }, 0.15), { depth = 0.4, floor = "#101114" })
		fins(K, { 0, 0.5, 1.0, 1.5 }, 0.42, 0.9, 7.2, 8.0)
		pipes(K, { 1.75 }, 1.5, 8.02, 0.24)
		if gh then
			H.louvers(K, gh.rear, { 0.2, 0.38, 0.56 }, 0.62, 0.11, 0.09, "#222328")
		end
		K:layer("paint")
		hexa(K, { -2.7, 2.7, 7.2, 7.95, 3.22 }, { -2.55, 2.55, 7.85, 8.1, 3.5 }, H.SHOULDER, { skip = "b", back = H.SIDE, top = H.TOP })
	end

	-- The 1980s turbo racer for the road: flat wedge, square lamps behind clear strips, ducts and slots everywhere, a black
	-- line around the waist, slotted window over the engine and a hoop wing as wide as the car.
	function make.VarroQuaranta(K)
		local s, _, _, gh = car(K, {
			W = 7.1, L = 15.7, H = 4.1, wb = 8.83, r = 1.22, wheel = "WheelStar", arch = 0.13, round = 0.16, smooth = 30,
			tints = { "#cf1a1a", "#cf1a1a", "#f0c418", "#1d1f24", "#e9e7e2" },
			body = {
				{ -7.95, 2.85, 0.55, 1.12, 1.5, 1.62, 1.66, 2.0 },
				{ -7.1, 3.28, 0.42, 1.35, 1.88, 1.96, 1.98, 2.1 },
				{ -5.8, 3.42, 0.42, 1.7, 2.5, 2.34, 2.3, 2.2 },
				{ -4.41, 3.48, 0.42, 1.88, 2.84, 2.62, 2.6, 2.35 },
				{ -3.0, 3.36, 0.42, 1.85, 2.78, 2.8, 2.86, 2.62 },
				{ 0.6, 3.3, 0.42, 1.85, 2.84, 2.98, 2.98, 2.66 },
				{ 2.4, 3.44, 0.42, 1.95, 3.02, 3.18, 3.18, 2.55 },
				{ 4.41, 3.54, 0.5, 2.05, 3.2, 3.36, 3.36, 2.5 },
				{ 6.8, 3.5, 0.7, 2.05, 3.2, 3.38, 3.38, 2.5 },
				{ 7.75, 3.4, 0.95, 2.05, 3.12, 3.32, 3.32, 2.45 },
			},
			top = 0.18, open = { -2.7, 6.4 }, doors = { { -2.5, 1.25, rake = 0.3, handle = false } }, seatY = 0.72, seat = "#a3231f", skirt = CARBON, skirtU = 0.35,
			cab = {
				base = { -2.75, 1.1, 6.6 }, top = { { 1.88, 3.94, -0.75 }, { 1.95, 4.04, 0.7 }, { 1.68, 3.92, 1.85 } }, tubEnd = 1.4, floor = 0.5,
				bow = 0.8, bowTop = 0.35, rearBow = 0.1, rearTop = 0.12, crown = 0.12, bulge = 0.08,
				side = {
					H.soft({ { 0.09, 0.07 }, { 0.96, 0.07 }, { 0.98, 0.86 }, { 0.09, 0.86 } }, 0.08),
					H.soft({ { 1.04, 0.1 }, { 1.34, 0.12 }, { 1.24, 0.72 }, { 1.05, 0.84 } }, 0.12),
				},
				rear = H.soft({ { -0.8, 0.12 }, { 0.8, 0.12 }, { 0.84, 0.9 }, { -0.84, 0.9 } }, 0.08),
			},
			chin = { 3.25, 2.75, -7.95, -7.0, 0.34, 0.5 }, tail = { 3.3, 3.1, 7.75, 7.0, 0.55, 0.85 },
			mirror = { out = 0.12, up = 0.2 }, bowFront = 0.75, bowRear = 0.12, bowReach = 1.8,
		})
		H.faceHole(K, s, -1, H.soft(rect(-1.2, 1.2, 0.66, 1.08), 0.12), { depth = 0.45 })
		H.faceHole(K, s, -1, H.soft(rect(1.5, 2.5, 0.66, 1.08), 0.2), { depth = 0.45 }, true)
		-- Lamps under clear strips, pop-up covers behind them.
		H.hole(K, s, H.soft({ { -7.72, 2.72 }, { -6.75, 2.62 }, { -6.65, 3.85 }, { -7.62, 3.95 } }, 0.1), { depth = 0.14, lip = 0.03, wall = "#2b2c31", floor = "#202126" })
		decal(K, s, { { -7.5, 3.45 }, { -6.95, 3.42 }, { -6.95, 3.8 }, { -7.5, 3.83 } }, WHITE, "neon", -0.06)
		H.orb(K, s, -7.2, 3.05, 0.2, "#c9ced6", "trim", -0.06)
		-- NACA ducts on the bonnet and flanks.
		H.hole(K, s, { { -5.55, 4.62 }, { -4.55, 4.3 }, { -4.45, 4.78 } }, { depth = 0.16, taper = 0 })
		H.hole(K, s, { { -0.9, 1.5 }, { 0.75, 1.2 }, { 0.8, 1.72 } }, { depth = 0.25, taper = 0 })
		H.hole(K, s, H.soft({ { 1.6, 2.35 }, { 2.75, 2.15 }, { 2.85, 2.9 }, { 1.95, 3.1 } }, 0.12), { depth = 0.5, dir = Vector3.new(-0.85, 0, 0.5), taper = 0.02 })
		H.hole(K, s, H.soft({ { 1.9, 0.5 }, { 2.9, 0.45 }, { 2.95, 1.3 }, { 2.1, 1.4 } }, 0.12), { depth = 0.35 })
		for i = 0, 3 do
			H.hole(K, s, { { 6.05 + i * 0.3, 2.2 }, { 6.2 + i * 0.3, 2.2 }, { 6.2 + i * 0.3, 2.8 }, { 6.05 + i * 0.3, 2.8 } }, { depth = 0.12, lip = 0 })
		end
		for _, z in { { -7.7, -5.8 }, { -3.05, 3.05 }, { 5.85, 7.65 } } do
			stroke(K, s, { { z[1], 1.8 }, { z[2], 1.8 } }, 0.07, BLACK, "trim", 0.015)
		end
		-- Open mesh tail with round lamps and three pipes.
		H.faceHole(K, s, 1, H.soft(rect(-3.0, 3.0, 1.9, 2.92), 0.06), { depth = 0.4, floor = "#121316" })
		for i = 0, 4 do
			face(K, s, 1, rect(-2.95, 2.95, 2.0 + i * 0.19, 2.03 + i * 0.19), "#33353b", "trim", -0.25)
		end
		K:layer("trim")
		both(function(k)
			for _, x in { 1.72, 2.45 } do
				H.lamp(K, k * x, 2.42, 7.78, 0.33, 8, 1, 0.3, "#24262b", "#24262b")
				K:layer("neon")
				H.lamp(K, k * x, 2.42, 7.8, 0.26, 8, 1, 0.05, TAIL, nil)
				K:layer("trim")
				H.lamp(K, k * x, 2.42, 7.82, 0.12, 8, 1, 0.05, "#24262b", nil)
			end
		end)
		H.faceHole(K, s, 1, H.soft(rect(-0.95, 0.95, 0.99, 1.24), 0.2), { depth = 0.3 })
		pipes(K, { 0 }, 1.1, 8.05, 0.16)
		pipes(K, { 0.42 }, 1.1, 8.05, 0.2)
		if gh then
			H.louvers(K, gh.rear, { 0.18, 0.29, 0.4, 0.51, 0.62, 0.73 }, 0.7, 0.07, 0.06, "#2a2c31")
		end
		-- Hoop wing in body colour.
		K:layer("paint")
		hexa(K, { 3.0, 3.2, 5.9, 7.7, 3.2 }, { 3.0, 3.18, 6.75, 7.9, 4.3 }, H.SIDE, { both = true, skip = "b" })
		wing(K, 3.18, 4.22, 7.35, 1.05)
	end

	-- Teardrop with hollow eye sockets: black glass canopy, a duct hidden in the door, pipes high in a black tail.
	function make.AldaneVelo(K)
		local BLACKROOF = "#1b1c20"
		local s, _, _, gh = car(K, {
			W = 6.95, L = 16.3, H = 4.3, wb = 9.62, r = 1.25, wheel = "WheelTen", arch = 0.11, round = 0.36,
			tints = { "#f07d12", "#f07d12", "#2b8fd0", "#e9e7e2", "#5c3a96", "#2a2d33", "#b6d22c" },
			body = {
				{ -8.15, 2.35, 0.58, 1.05, 1.4, 1.6, 1.72, 1.3 },
				{ -7.4, 3.0, 0.42, 1.3, 1.95, 2.04, 2.1, 1.7 },
				{ -6.1, 3.32, 0.42, 1.75, 2.76, 2.5, 2.42, 1.95 },
				{ -4.81, 3.42, 0.42, 2.0, 3.04, 2.76, 2.68, 2.15 },
				{ -3.4, 3.22, 0.42, 1.75, 2.86, 2.86, 2.92, 2.5 },
				{ 0.2, 2.98, 0.42, 1.5, 2.72, 2.96, 3.0, 2.62 },
				{ 2.5, 3.34, 0.42, 1.95, 3.12, 3.24, 3.26, 2.45 },
				{ 4.81, 3.46, 0.5, 2.2, 3.36, 3.38, 3.38, 2.15 },
				{ 6.8, 3.28, 0.75, 2.2, 3.18, 3.2, 3.22, 1.95 },
				{ 7.95, 2.85, 1.05, 2.05, 2.8, 2.96, 3.02, 1.8 },
			},
			open = { -3.2, 6.0 }, doors = { { -2.8, 0.85, rake = 0.5, rake2 = 0.3, handle = false } }, seatY = 0.75, seat = "#2a2b30", skirt = CARBON, skirtU = 0.6,
			cab = {
				base = { -3.05, 0.8, 6.1 }, top = { { 1.8, 4.02, -0.95 }, { 1.92, 4.22, 0.4 }, { 1.42, 3.98, 2.1 } }, tubEnd = 1.3, floor = 0.5,
				bow = 1.1, bowTop = 0.5, rearBow = 0.3, rearTop = 0.25, crown = 0.22, bulge = 0.2,
				side = {
					H.soft({ { 0.08, 0.05 }, { 0.98, 0.05 }, { 1.03, 0.9 }, { 0.08, 0.9 } }, 0.1),
					H.soft({ { 1.07, 0.06 }, { 1.52, 0.2 }, { 1.4, 0.72 }, { 1.09, 0.9 } }, 0.16),
				},
				sideStyle = function(t, v)
					return if v > 0.78 or t < 0.06 or (t > 0.9 and t < 1.15) then BLACKROOF else nil
				end,
				frontStyle = function()
					return BLACKROOF
				end,
				roofStyle = function()
					return BLACKROOF
				end,
				rear = H.soft({ { -0.86, 0.1 }, { 0.86, 0.1 }, { 0.88, 0.92 }, { -0.88, 0.92 } }, 0.12),
				roofGlass = { H.soft({ { 0.35, -0.72 }, { 1.5, -0.66 }, { 1.5, 0.66 }, { 0.35, 0.72 } }, 0.12) },
			},
			chin = { 3.0, 2.1, -8.05, -7.0, 0.3, 0.42 }, tail = { 2.95, 2.4, 7.8, 7.0, 0.5, 0.88 },
			plate = { rear = 1.5 }, mirror = { out = 0.34, up = 0.2 }, bowFront = 1.25, bowRear = 0.6, bowReach = 2.8,
		})
		H.faceHole(K, s, -1, H.soft({ { -1.95, 0.66 }, { 1.95, 0.66 }, { 1.6, 0.98 }, { -1.6, 0.98 } }, 0.15), { depth = 0.5 })
		H.hole(K, s, H.soft({ { -7.95, 0.35 }, { -7.4, 0.35 }, { -7.2, 1.3 }, { -7.9, 1.5 } }, 0.2), { depth = 0.35 })
		-- Eye sockets: deep hollows with a thin lamp across them.
		H.hole(K, s, H.soft({ { -7.85, 2.3 }, { -7.15, 1.85 }, { -6.2, 2.45 }, { -6.05, 2.95 }, { -6.9, 3.35 }, { -7.75, 3.2 } }, 0.2), { depth = 0.5, lip = 0.12, floor = "#131417", taper = 0.2 })
		stroke(K, s, { { -7.55, 2.85 }, { -6.95, 2.72 }, { -6.35, 2.8 } }, 0.1, WHITE, "neon", -0.12)
		stroke(K, s, { { -7.5, 2.62 }, { -6.95, 2.45 }, { -6.45, 2.58 } }, 0.05, "#4a4d55", "trim", -0.14)
		-- Blades of the bonnet, and the slot where the air leaves.
		H.hole(K, s, { { -6.3, 4.1 }, { -5.0, 3.85 }, { -4.9, 4.1 }, { -5.9, 4.42 } }, { depth = 0.16, taper = 0 })
		-- The door is really a duct: a long hollow that opens towards the engine.
		H.hole(K, s, H.soft({ { -0.4, 3.05 }, { 1.7, 2.45 }, { 2.65, 2.55 }, { 2.6, 3.1 }, { 1.4, 3.55 } }, 0.18), { depth = 0.45, lip = 0.1, dir = Vector3.new(-0.85, -0.05, 0.5), taper = 0.02 })
		stroke(K, s, { { -3.1, 1.3 }, { 0.4, 1.7 }, { 2.7, 2.2 } }, 0.05, "#7a3c05", "trim", 0.015)
		H.hole(K, s, H.soft({ { 1.7, 0.7 }, { 2.95, 0.65 }, { 2.95, 1.25 }, { 2.2, 1.4 } }, 0.15), { depth = 0.35 })
		-- Tail: thin light lines around an open black mesh, two pipes in the middle, a wing across it all.
		H.faceHole(K, s, 1, H.soft({ { -2.4, 1.6 }, { 2.4, 1.6 }, { 2.6, 2.15 }, { 2.3, 2.62 }, { -2.3, 2.62 }, { -2.6, 2.15 } }, 0.14), { depth = 0.35, floor = "#121316" })
		faceLine(K, s, 1, { { 0.9, 2.56 }, { 2.25, 2.54 }, { 2.5, 2.16 } }, 0.07, TAIL, "neon", -0.06, true)
		for i = 0, 3 do
			face(K, s, 1, rect(-2.3, 2.3, 1.78 + i * 0.18, 1.8 + i * 0.18), "#3a3c42", "trim", -0.22)
		end
		pipes(K, { 0.42 }, 2.18, 8.25, 0.25)
		fins(K, { 0.45, 1.0, 1.6 }, 0.42, 1.0, 7.0, 7.95)
		if gh then
			H.louvers(K, gh.rear, { 0.16, 0.3 }, 0.6, 0.09, 0.07, "#222328")
		end
		wing(K, 2.6, 3.08, 7.6, 0.75, { legs = { 1.3 }, foot = 2.9 })
	end

	-- The poster wedge of the 1970s: one straight line from bumper to roof, air boxes on the shoulders, NACA ducts in the
	-- doors, slanted arches, a wing as wide as the car.
	function make.CorsoCuneo(K)
		local s, _, _, gh = car(K, {
			W = 7.1, L = 15.3, H = 4.1, wb = 9.05, r = 1.22, wheel = "WheelStar", arch = 0.13, round = 0.07, smooth = 20,
			tints = { "#e9e7e2", "#d4262a", "#f2c014", "#2a63c8", "#26282d", "#e85c20" },
			body = {
				{ -7.65, 2.75, 0.55, 0.95, 1.24, 1.34, 1.36, 2.2 },
				{ -6.9, 3.15, 0.45, 1.15, 1.6, 1.68, 1.7, 2.2 },
				{ -5.6, 3.3, 0.42, 1.55, 2.2, 2.14, 2.14, 2.2 },
				{ -4.53, 3.36, 0.42, 1.8, 2.5, 2.44, 2.44, 2.25 },
				{ -3.2, 3.2, 0.42, 1.75, 2.62, 2.76, 2.78, 2.5 },
				{ 0.8, 3.12, 0.42, 1.7, 2.8, 2.98, 2.98, 2.55 },
				{ 2.3, 3.36, 0.42, 1.9, 3.0, 3.16, 3.16, 2.4 },
				{ 4.53, 3.54, 0.5, 2.05, 3.12, 3.3, 3.3, 2.2 },
				{ 6.5, 3.48, 0.85, 2.15, 3.08, 3.28, 3.28, 2.15 },
				{ 7.4, 3.3, 1.2, 2.2, 3.0, 3.2, 3.2, 2.1 },
			},
			top = 0.42, tailLean = { -0.6, -0.25, 0.1, 0, -0.1, -0.1 }, open = { -2.9, 6.3 }, doors = { { -2.7, 1.0, rake = 0.6, handle = false } }, seatY = 0.7, seat = "#d8d4cb",
			cab = {
				base = { -2.95, 0.85, 6.4 }, top = { { 1.72, 3.98, -0.5 }, { 1.78, 4.06, 0.5 }, { 1.5, 3.95, 1.4 } }, tubEnd = 1.3, floor = 0.5,
				bow = 0.35, bowTop = 0.15, rearBow = 0.05, rearTop = 0.05, crown = 0.06, bulge = 0.02,
				side = { { { 0.1, 0.06 }, { 0.72, 0.06 }, { 0.72, 0.85 }, { 0.12, 0.88 } }, { { 0.76, 0.06 }, { 1.05, 0.1 }, { 1.12, 0.7 }, { 0.76, 0.85 } } },
				rear = { { -0.62, 0.12 }, { 0.62, 0.12 }, { 0.72, 0.86 }, { -0.72, 0.86 }, floor = "#131417", floorLayer = "trim", depth = 0.2 },
			},
			chin = { 3.1, 2.8, -7.65, -6.8, 0.32, 0.5 }, tail = { 3.15, 2.8, 7.0, 6.3, 0.55, 0.85 },
			plate = { rear = 1.62 }, mirror = { out = 0.15, up = 0.2 }, bowFront = 0.35, bowRear = 0.05, bowReach = 1.6,
		})
		H.faceHole(K, s, -1, rect(-1.9, 1.9, 0.68, 0.98), { depth = 0.35 })
		face(K, s, -1, rect(1.95, 2.45, 0.72, 0.92), "#ff9a2a", "neon", 0.02, true)
		-- Lamp strips, pop-up covers.
		H.hole(K, s, { { -7.35, 2.95 }, { -6.95, 2.9 }, { -6.95, 3.95 }, { -7.35, 3.95 } }, { depth = 0.08, lip = 0.02, floor = "#202126" })
		decal(K, s, { { -7.28, 3.1 }, { -7.02, 3.08 }, { -7.02, 3.85 }, { -7.28, 3.85 } }, WHITE, "neon", -0.03)
		stroke(K, s, { { -6.7, 3.1 }, { -5.7, 3.1 }, { -5.7, 3.98 }, { -6.7, 3.98 }, { -6.7, 3.1 } }, 0.04, "#55565c", "trim", 0.015)
		-- NACA duct in the door, slats behind the window.
		H.hole(K, s, { { -0.9, 2.2 }, { 1.7, 1.75 }, { 2.35, 1.95 }, { 2.3, 2.75 }, { 1.6, 2.85 } }, { depth = 0.35, taper = 0, dir = Vector3.new(-0.9, 0, 0.35) })
		stroke(K, s, { { -3.0, 1.6 }, { -1.2, 1.65 } }, 0.04, "#55565c", "trim", 0.015)
		-- Tail: slanted black panel with three-colour lamps, four pipes.
		H.faceHole(K, s, 1, { { 0.95, 2.32 }, { 2.75, 2.3 }, { 2.65, 2.85 }, { 0.95, 2.85 } }, { depth = 0.1, lip = 0.02, floor = "#1b1c20" }, true)
		face(K, s, 1, rect(1.05, 1.7, 2.42, 2.76), TAIL, "neon", -0.04, true)
		face(K, s, 1, rect(1.74, 2.15, 2.42, 2.76), "#e07a10", "neon", -0.04, true)
		face(K, s, 1, rect(2.19, 2.5, 2.42, 2.76), "#e9e6da", "trim", -0.04, true)
		H.faceHole(K, s, 1, { { -2.5, 1.35 }, { 2.5, 1.35 }, { 2.6, 1.56 }, { -2.6, 1.56 } }, { depth = 0.3, lip = 0 })
		pipes(K, { 0.35, 0.8 }, 1.28, 7.35, 0.18)
		if gh then
			H.louvers(K, gh.rear, { 0.16, 0.28, 0.4, 0.52, 0.64 }, 0.56, 0.08, 0.07, "#2a2c31")
		end
		-- Air boxes on the shoulders.
		K:layer("paint")
		hexa(K, { 1.62, 2.75, 1.7, 4.4, 3.1 }, { 1.62, 2.35, 1.95, 3.6, 3.82, 3.45 }, H.SHOULDER, { both = true, skip = "bf", top = H.TOP })
		K:layer("trim")
		hexa(K, { 1.66, 2.7, 1.78, 1.8, 3.12 }, { 1.66, 2.32, 2.02, 2.04, 3.78 }, BLACK, { both = true, skip = "btkrl" })
		-- Dark arches with a straight slant, and the wing.
		K:layer("paint")
		hexa(K, { 2.95, 3.08, 6.3, 7.2, 3.1 }, { 2.95, 3.08, 6.9, 7.7, 4.3 }, H.SIDE, { both = true, skip = "b" })
		hexa(K, { 1.5, 1.6, 6.3, 6.9, 3.2 }, { 1.5, 1.6, 6.9, 7.4, 4.2 }, H.SIDE, { both = true, skip = "b" })
		wing(K, 3.1, 4.18, 7.3, 1.15)
	end
end
