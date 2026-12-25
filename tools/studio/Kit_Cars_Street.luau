-- Saloons, hatchbacks and city cars (Kit_Cars module). Proportions follow real cars; names are ours, no badges.
return function(H, make)
	local car, decal, stroke, face, faceLine, rect, disc, orb = H.car, H.decal, H.stroke, H.face, H.faceLine, H.rect, H.disc, H.orb
	local hexa, both, pipes, roundLamp, fins = H.hexa, H.both, H.pipes, H.roundLamp, H.fins
	local BLACK, DARK, GREY, SILVER, WHITE, TAIL, CARBON, WARM = H.BLACK, H.DARK, H.GREY, H.SILVER, H.WHITE, H.TAIL, H.CARBON, H.WARM
	local TOP, SHOULDER, SIDE, LOW = H.TOP, H.SHOULDER, H.SIDE, H.LOW
	local CHROME = "#d9dce1"

	-- A bright line around a window opening, drawn on the greenhouse side.
	local function frame(K, gh, poly, w, col)
		if not gh then
			return
		end
		local n = #poly
		for i = 1, n do
			local p, q = poly[i], poly[i % n + 1]
			local dt, dv = q[1] - p[1], q[2] - p[2]
			local len = math.sqrt(dt * dt * 6 + dv * dv)
			if len > 0.01 then
				local ox, oy = -dv / len * w * 0.4, dt * 2.45 / len * w
				H.lay(K, gh.sideGrid, { { p[1], p[2] }, { q[1], q[2] }, { q[1] - ox, q[2] - oy }, { p[1] - ox, p[2] - oy } }, col, "trim", 0.015)
			end
		end
	end

	-- Flagship limousine: long bonnet, upright chrome grille, one long arc of a roof, sweeping lamps, dropping flank line.
	function make.BrandtRegent(K)
		local s, _, _, gh = car(K, {
			W = 6.85, L = 18.9, H = 5.15, wb = 11.4, r = 1.3, wheel = "WheelDisc", arch = 0.12, round = 0.3, smooth = 36,
			tints = { "#17191e", "#c9ccd2", "#e9e7e2", "#1d2c4a", "#4a4d55", "#5a1a22" },
			top = 0.24, flare = { out = 3.41, band = 0.16, lip = 0.06 },
			body = {
				{ -9.1, 2.75, 0.7, 1.7, 2.42, 2.74, 2.9, 2.0 },
				{ -8.3, 3.14, 0.58, 1.92, 2.86, 2.98, 3.08, 2.2 },
				{ -5.7, 3.35, 0.54, 2.2, 3.24, 3.3, 3.42, 2.45 },
				{ -3.2, 3.28, 0.54, 2.2, 3.32, 3.44, 3.56, 2.68 },
				{ 1, 3.24, 0.54, 2.2, 3.36, 3.52, 3.52, 2.76 },
				{ 5.7, 3.36, 0.56, 2.32, 3.44, 3.6, 3.6, 2.66 },
				{ 8.4, 3.2, 0.78, 2.28, 3.32, 3.5, 3.54, 2.45 },
				{ 9.35, 2.86, 1.0, 2.18, 3.08, 3.3, 3.38, 2.2 },
			},
			open = { -2.7, 7.0 }, doors = { { -2.35, 1.1, handle = CHROME }, { 1.1, 4.4, 0.9, handle = CHROME } }, seatY = 1.2, seat = "#c9b99a",
			cab = {
				base = { -2.65, 1.1, 4.6, 7.1 }, top = { { 2.06, 4.78, -0.5 }, { 2.18, 5.08, 1.1 }, { 2.12, 5.0, 3.4 }, { 1.92, 4.7, 5.1 } }, floor = 0.7,
				bow = 0.55, bowTop = 0.35, rearBow = 0.45, rearTop = 0.35, crown = 0.18, bulge = 0.12,
				side = {
					H.soft({ { 0.09, 0.06 }, { 0.97, 0.06 }, { 0.97, 0.89 }, { 0.09, 0.88 } }, 0.08),
					H.soft({ { 1.03, 0.06 }, { 1.95, 0.06 }, { 1.95, 0.88 }, { 1.03, 0.89 } }, 0.06),
					H.soft({ { 2.02, 0.06 }, { 2.3, 0.08 }, { 2.56, 0.36 }, { 2.36, 0.76 }, { 2.02, 0.87 } }, 0.14),
				},
				sideStyle = function(t, v)
					return if (t > 0.94 and t < 1.06 or t > 1.92 and t < 2.05) and v > 0.03 and v < 0.9 then "#1b1c20" else nil
				end,
				rear = H.soft({ { -0.86, 0.08 }, { 0.86, 0.08 }, { 0.86, 0.92 }, { -0.86, 0.92 } }, 0.12),
				roofGlass = { H.soft({ { 0.2, -0.68 }, { 1.7, -0.68 }, { 1.7, 0.68 }, { 0.2, 0.68 } }, 0.08) },
			},
			chin = { 3.0, 2.6, -9.05, -8.2, 0.42, 0.58 }, tail = { 3.0, 2.6, 9.25, 8.4, 0.6, 0.95 },
			plate = { rear = 2.0 }, bench = { 4.0 }, bowFront = 0.75, bowRear = 0.55, bowReach = 2.2,
		})
		-- Upright grille: bright frame, four double bars over a hollow, ornament on the bonnet.
		local shield = H.soft({ { -0.95, 1.38 }, { 0.95, 1.38 }, { 1.32, 1.7 }, { 1.24, 2.5 }, { -1.24, 2.5 }, { -1.32, 1.7 } }, 0.12)
		H.faceHole(K, s, -1, shield, { depth = 0.3, lip = 0.09, lipLayer = "trim", lipCol = CHROME })
		local ring = {}
		for i, p in shield do
			ring[i] = p
		end
		ring[#ring + 1] = shield[1]
		faceLine(K, s, -1, ring, 0.08, CHROME, "trim", 0.03)
		for i = 0, 3 do
			face(K, s, -1, rect(-1.22, 1.22, 1.55 + i * 0.24, 1.63 + i * 0.24), CHROME, "trim", -0.05)
		end
		face(K, s, -1, rect(-0.05, 0.05, 1.4, 2.48), CHROME, "trim", -0.045)
		K:layer("trim")
		hexa(K, { -0.03, 0.03, -8.75, -8.6, 2.98 }, { -0.02, 0.02, -8.72, -8.62, 3.32 }, CHROME, { skip = "b" })
		-- Lower openings.
		H.faceHole(K, s, -1, H.soft(rect(-1.05, 1.05, 0.8, 1.16), 0.15), { depth = 0.35 })
		H.faceHole(K, s, -1, H.soft({ { 1.3, 0.8 }, { 2.45, 0.82 }, { 2.6, 1.3 }, { 1.45, 1.22 } }, 0.14), { depth = 0.35 }, true)
		faceLine(K, s, -1, { { 1.35, 0.86 }, { 2.5, 0.9 } }, 0.06, CHROME, "trim", 0.02, true)
		-- Large lamps: a brow of light over two lenses.
		H.hole(K, s, H.soft({ { -8.95, 2.12 }, { -7.6, 2.3 }, { -7.15, 2.72 }, { -7.4, 3.0 }, { -8.6, 3.35 } }, 0.16), { depth = 0.13, lip = 0.03, wall = "#5a5e66", floor = "#26282d" })
		stroke(K, s, { { -8.5, 3.12 }, { -7.9, 2.96 }, { -7.4, 2.78 } }, 0.07, WHITE, "neon", -0.05)
		orb(K, s, -8.35, 2.62, 0.2, "#8a9099", "trim", -0.08)
		orb(K, s, -8.35, 2.62, 0.14, WHITE, "neon", -0.06)
		orb(K, s, -7.85, 2.6, 0.17, "#8a9099", "trim", -0.08)
		orb(K, s, -7.85, 2.6, 0.11, WHITE, "neon", -0.06)
		-- Folds: bonnet ribs, the line that falls towards the back wheel, one along the sill.
		stroke(K, s, { { -8.7, 4.4 }, { -5.5, 4.2 }, { -3.0, 4.15 } }, 0.04, "#3a3d45", "trim", 0.012)
		stroke(K, s, { { -4.2, 2.72 }, { 1, 2.5 }, { 6.8, 2.02 } }, 0.04, "#5a5d64", "trim", 0.012)
		stroke(K, s, { { -3.6, 0.72 }, { 3.6, 0.95 } }, 0.035, "#5a5d64", "trim", 0.012)
		stroke(K, s, { { -3.9, 0.35 }, { 3.9, 0.35 } }, 0.08, CHROME, "trim", 0.02)
		if gh then
			for _, p in gh.sidePolys or {} do
				frame(K, gh, p, 0.045, CHROME)
			end
		end
		stroke(K, s, { { -2.5, 3.98 }, { 6.6, 3.98 } }, 0.06, CHROME, "trim", 0.02)
		-- Tail: wide drop-shaped lamps, bright strip, two oval outlets.
		H.faceHole(K, s, 1, H.soft({ { 1.3, 2.36 }, { 2.88, 2.26 }, { 2.76, 2.92 }, { 1.5, 2.9 } }, 0.2), { depth = 0.07, lip = 0.02, floor = "#5a0d0c" }, true)
		for i = 0, 2 do
			faceLine(K, s, 1, { { 1.5 + i * 0.06, 2.48 + i * 0.16 }, { 2.76 - i * 0.02, 2.42 + i * 0.17 } }, 0.08, TAIL, "neon", -0.03, true)
		end
		decal(K, s, H.soft({ { 8.3, 2.3 }, { 9.33, 2.08 }, { 9.33, 2.72 }, { 8.45, 2.7 } }, 0.15), TAIL, "neon", 0.012)
		face(K, s, 1, rect(-1.2, 1.2, 2.68, 2.76), CHROME, "trim", 0.02)
		for _, k in { -1, 1 } do
			H.faceHole(K, s, 1, H.soft(rect(k * 1.85 - 0.5, k * 1.85 + 0.5, 1.12, 1.36), 0.3), { depth = 0.3, lip = 0.06, lipLayer = "trim", lipCol = CHROME })
		end
		stroke(K, s, { { 8.0, 1.05 }, { 9.3, 1.05 } }, 0.05, CHROME, "trim", 0.015)
	end

	-- The grandest thing on the road: a temple front, coach doors, two-tone paint, a tail that falls away.
	function make.AshcombeMonarch(K)
		local s, _, _, gh = car(K, {
			W = 7.2, L = 20, H = 5.75, wb = 12.6, r = 1.44, wheel = "WheelDisc", arch = 0.12, round = 0.2, smooth = 34,
			tints = { "#20243a", "#17191e", "#5a1a22", "#e9e7e2", "#1f3b33", "#8d929a" },
			top = 0.2, tuck = 0.2, lean = 0.06, flare = { out = 3.57, band = 0.14, lip = 0.05 },
			body = {
				{ -9.2, 2.95, 0.8, 2.1, 3.0, 3.36, 3.5, 2.2 },
				{ -8.6, 3.28, 0.66, 2.25, 3.32, 3.5, 3.64, 2.35 },
				{ -6.3, 3.48, 0.62, 2.45, 3.54, 3.66, 3.82, 2.5 },
				{ -3.2, 3.44, 0.62, 2.45, 3.62, 3.8, 3.94, 2.76 },
				{ 1, 3.42, 0.62, 2.45, 3.64, 3.84, 3.84, 2.8 },
				{ 6.3, 3.5, 0.64, 2.45, 3.6, 3.78, 3.78, 2.68 },
				{ 9.2, 3.26, 0.9, 2.3, 3.26, 3.48, 3.54, 2.4 },
				{ 10.15, 2.9, 1.1, 2.15, 2.9, 3.18, 3.24, 2.15 },
			},
			open = { -2.7, 7.6 }, doors = { { -2.4, 1.35, handle = false }, { 1.45, 5.0, 0.9, handle = false } }, seatY = 1.4, seat = "#e0d3bd",
			cab = {
				base = { -2.65, 1.4, 5.3, 7.7 }, top = { { 2.14, 5.3, -0.8 }, { 2.26, 5.62, 1.2 }, { 2.22, 5.54, 4.0 }, { 2.04, 5.26, 6.0 } }, floor = 0.85,
				bow = 0.45, bowTop = 0.3, rearBow = 0.35, rearTop = 0.3, crown = 0.16, bulge = 0.08,
				side = {
					H.soft({ { 0.09, 0.06 }, { 0.96, 0.06 }, { 0.96, 0.88 }, { 0.09, 0.87 } }, 0.08),
					H.soft({ { 1.03, 0.06 }, { 1.98, 0.06 }, { 2.08, 0.4 }, { 1.98, 0.87 }, { 1.03, 0.88 } }, 0.1),
				},
				rear = H.soft({ { -0.66, 0.16 }, { 0.66, 0.16 }, { 0.7, 0.88 }, { -0.7, 0.88 } }, 0.16),
			},
			chin = { 3.2, 2.8, -9.25, -8.4, 0.5, 0.72 }, tail = { 3.1, 2.75, 10.1, 9.2, 0.7, 1.05 },
			plate = { rear = 1.7 }, bench = { 4.5 }, bowFront = 0.4, bowRear = 0.5, bowReach = 2,
		})
		-- Upright grille with a pediment, columns, and a small winged ornament of our own.
		K:layer("trim")
		hexa(K, { -1.36, 1.36, -9.42, -8.8, 1.5 }, { -1.36, 1.36, -9.42, -8.5, 1.62 }, CHROME, { skip = "k" })
		hexa(K, { -1.36, 1.36, -9.42, -8.8, 3.2 }, { -1.36, 1.36, -9.42, -8.5, 3.45 }, CHROME, { skip = "k" })
		both(function(k)
			hexa(K, { k * 1.27 - 0.09, k * 1.27 + 0.09, -9.42, -8.8, 1.62 }, { k * 1.27 - 0.09, k * 1.27 + 0.09, -9.42, -8.5, 3.2 }, CHROME, { skip = "ktb" })
		end)
		hexa(K, { -1.18, 1.18, -9.14, -9.05, 1.62 }, { -1.18, 1.18, -9.14, -9.05, 3.2 }, "#131417", { skip = "kbtrl" })
		for i = -6, 6 do
			hexa(K, { i * 0.18 - 0.04, i * 0.18 + 0.04, -9.46, -9.3, 1.62 }, { i * 0.18 - 0.04, i * 0.18 + 0.04, -9.46, -9.3, 3.2 }, CHROME, { skip = "tb" })
		end
		hexa(K, { -1.4, 1.4, -9.46, -8.7, 3.42 }, { -0.1, 0.1, -9.46, -8.7, 3.74 }, CHROME, { skip = "b" })
		hexa(K, { -0.05, 0.05, -9.3, -9.1, 3.72 }, { -0.02, 0.02, -9.12, -8.98, 4.12 }, CHROME, { skip = "b" })
		H.faceHole(K, s, -1, H.soft(rect(1.6, 2.78, 2.46, 2.94), 0.12), { depth = 0.12, lip = 0.03, wall = "#5a5e66", floor = "#26282d" }, true)
		faceLine(K, s, -1, { { 1.66, 2.52 }, { 2.72, 2.52 }, { 2.72, 2.88 }, { 1.66, 2.88 }, { 1.66, 2.52 } }, 0.05, WHITE, "neon", -0.05, true)
		face(K, s, -1, rect(1.95, 2.32, 2.62, 2.78), WHITE, "neon", -0.05, true)
		face(K, s, -1, disc(2.2, 1.35, 0.24, 18), CHROME, "trim", 0.02, true)
		face(K, s, -1, disc(2.2, 1.35, 0.17, 16), "#aeb4bd", "trim", 0.03, true)
		H.faceHole(K, s, -1, H.soft(rect(-1.6, 1.6, 0.98, 1.3), 0.15), { depth = 0.3 })
		-- Silver bonnet: the second tone, with a fine line along the flank.
		decal(K, s, { { -9.15, 3.98 }, { -2.7, 3.98 }, { -2.7, 5 }, { -9.15, 5 } }, "#c3c7ce", "trim", 0.012)
		stroke(K, s, { { -8.9, 2.95 }, { 9.7, 2.95 } }, 0.04, CHROME, "trim", 0.015)
		stroke(K, s, { { -4.6, 0.4 }, { 4.6, 0.4 } }, 0.1, CHROME, "trim", 0.02)
		stroke(K, s, { { -2.5, 3.98 }, { 7.2, 3.98 } }, 0.07, CHROME, "trim", 0.02)
		if gh then
			for _, p in gh.sidePolys or {} do
				frame(K, gh, p, 0.045, CHROME)
			end
		end
		for _, z in { 1.1, 1.72 } do
			decal(K, s, { { z - 0.17, 2.62 }, { z + 0.17, 2.62 }, { z + 0.17, 2.76 }, { z - 0.17, 2.76 } }, CHROME, "trim", 0.05)
		end
		H.faceHole(K, s, 1, H.soft(rect(2.05, 2.6, 1.72, 2.72), 0.1), { depth = 0.06, lip = 0.04, lipLayer = "trim", lipCol = CHROME, floor = "#5a0d0c" }, true)
		faceLine(K, s, 1, { { 2.16, 1.84 }, { 2.49, 1.84 }, { 2.49, 2.6 }, { 2.16, 2.6 }, { 2.16, 1.84 } }, 0.07, TAIL, "neon", -0.025, true)
		face(K, s, 1, rect(-1.0, 1.0, 2.36, 2.44), CHROME, "trim", 0.02)
		H.faceHole(K, s, 1, H.soft(rect(1.3, 2.15, 1.18, 1.42), 0.25), { depth = 0.25, lip = 0.05, lipLayer = "trim", lipCol = CHROME }, true)
	end

	-- The sensible four-door everyone drives.
	function make.KaitoSora(K)
		local s, _, _, gh = car(K, {
			W = 6.55, L = 17.4, H = 5.1, wb = 10.1, r = 1.2, wheel = "WheelSport", arch = 0.13, round = 0.26, smooth = 34,
			tints = { "#c9ccd2", "#e9e7e2", "#3b4048", "#17191e", "#8c1f25", "#2d4a78", "#6d7680" },
			top = 0.24, flare = { out = 3.25, band = 0.15, lip = 0.06 },
			body = {
				{ -8.5, 2.55, 0.68, 1.6, 2.1, 2.42, 2.58, 1.8 },
				{ -7.6, 3.0, 0.56, 1.82, 2.68, 2.76, 2.86, 2.05 },
				{ -5.05, 3.19, 0.54, 2.1, 3.1, 3.14, 3.28, 2.3 },
				{ -3.1, 3.12, 0.54, 2.1, 3.2, 3.36, 3.5, 2.56 },
				{ 1, 3.08, 0.54, 2.15, 3.3, 3.48, 3.48, 2.64 },
				{ 5.05, 3.2, 0.56, 2.3, 3.46, 3.62, 3.62, 2.54 },
				{ 7.8, 3.05, 0.78, 2.28, 3.4, 3.58, 3.62, 2.35 },
				{ 8.7, 2.72, 1.0, 2.18, 3.16, 3.42, 3.48, 2.1 },
			},
			open = { -2.5, 6.4 }, doors = { { -2.2, 0.95 }, { 0.95, 3.8, 0.9 } }, seatY = 1.2, seat = "#6b6d73",
			cab = {
				base = { -2.45, 0.95, 4.0, 6.5 }, top = { { 1.98, 4.7, -0.55 }, { 2.1, 5.02, 0.95 }, { 2.04, 4.94, 2.95 }, { 1.84, 4.64, 4.5 } }, floor = 0.7,
				bow = 0.6, bowTop = 0.35, rearBow = 0.4, rearTop = 0.3, crown = 0.18, bulge = 0.12,
				side = {
					H.soft({ { 0.09, 0.06 }, { 0.97, 0.06 }, { 0.97, 0.88 }, { 0.09, 0.87 } }, 0.08),
					H.soft({ { 1.03, 0.06 }, { 1.93, 0.06 }, { 1.93, 0.86 }, { 1.03, 0.88 } }, 0.06),
					H.soft({ { 2.0, 0.07 }, { 2.38, 0.09 }, { 2.52, 0.3 }, { 2.26, 0.74 }, { 2.0, 0.84 } }, 0.12),
				},
				sideStyle = function(t, v)
					return if (t > 0.94 and t < 1.06 or t > 1.9 and t < 2.03) and v > 0.03 and v < 0.89 then "#1b1c20" else nil
				end,
				rear = H.soft({ { -0.86, 0.08 }, { 0.86, 0.08 }, { 0.86, 0.92 }, { -0.86, 0.92 } }, 0.12),
			},
			chin = { 2.9, 2.45, -8.45, -7.6, 0.42, 0.58 }, tail = { 2.85, 2.5, 8.6, 7.8, 0.58, 0.95 },
			plate = { rear = 2.2 }, bench = { 3.5 }, bowFront = 0.85, bowRear = 0.5, bowReach = 2.2,
		})
		-- Wide lower grille with blades, slim upper bar flowing into the lamps.
		H.faceHole(K, s, -1, H.soft({ { -2.15, 0.82 }, { 2.15, 0.82 }, { 1.85, 1.74 }, { -1.85, 1.74 } }, 0.08), { depth = 0.4, lip = 0.05 })
		for i = 0, 4 do
			face(K, s, -1, rect(-1.92, 1.92, 0.94 + i * 0.17, 0.98 + i * 0.17), "#4a4d54", "trim", -0.12)
		end
		face(K, s, -1, { { -2.2, 2.02 }, { -1.4, 1.96 }, { 1.4, 1.96 }, { 2.2, 2.02 }, { 0, 2.1 } }, CHROME, "trim", 0.02)
		H.hole(K, s, H.soft({ { -8.4, 2.3 }, { -7.2, 2.3 }, { -6.5, 2.7 }, { -7.0, 2.92 }, { -8.2, 3.22 } }, 0.14), { depth = 0.12, lip = 0.03, wall = "#5a5e66", floor = "#26282d" })
		stroke(K, s, { { -8.2, 2.56 }, { -7.5, 2.46 }, { -6.9, 2.62 } }, 0.06, WHITE, "neon", -0.05)
		orb(K, s, -7.95, 2.82, 0.17, "#8a9099", "trim", -0.08)
		orb(K, s, -7.95, 2.82, 0.11, WHITE, "neon", -0.06)
		orb(K, s, -7.5, 2.76, 0.14, "#8a9099", "trim", -0.08)
		H.hole(K, s, H.soft({ { -8.35, 0.6 }, { -7.85, 0.55 }, { -7.8, 1.35 }, { -8.2, 1.4 } }, 0.2), { depth = 0.15 })
		stroke(K, s, { { -3.6, 2.4 }, { 1, 2.55 }, { 7.5, 2.55 } }, 0.035, "#8a8d93", "trim", 0.012)
		stroke(K, s, { { -3.4, 0.9 }, { 3.6, 1.1 } }, 0.035, "#8a8d93", "trim", 0.012)
		stroke(K, s, { { -2.3, 3.98 }, { 6.0, 3.98 } }, 0.05, CHROME, "trim", 0.02)
		H.faceHole(K, s, 1, H.soft({ { 1.15, 2.6 }, { 2.72, 2.36 }, { 2.56, 3.1 }, { 1.15, 3.04 } }, 0.12), { depth = 0.07, lip = 0.02, floor = "#5a0d0c" }, true)
		faceLine(K, s, 1, { { 1.25, 2.92 }, { 2.4, 2.94 }, { 2.56, 2.56 }, { 1.7, 2.68 } }, 0.09, TAIL, "neon", -0.03, true)
		face(K, s, 1, rect(1.25, 1.62, 2.74, 2.84), "#e9e6da", "trim", -0.03, true)
		decal(K, s, H.soft({ { 7.7, 2.35 }, { 8.68, 2.12 }, { 8.68, 2.78 }, { 7.85, 2.65 } }, 0.12), TAIL, "neon", 0.012)
		face(K, s, 1, rect(-1.0, 1.0, 2.78, 2.86), CHROME, "trim", 0.02)
		H.faceHole(K, s, 1, H.soft(rect(-2.3, 2.3, 1.1, 1.34), 0.1), { depth = 0.12, floor = "#1b1c20" })
		pipes(K, { 1.8 }, 0.95, 8.65, 0.17)
	end

	-- Electric saloon: no grille, glass roof, flush handles, one smooth arc from nose to tail.
	function make.VoltraArc(K)
		local s, _, _, gh = car(K, {
			W = 6.95, L = 17.7, H = 4.95, wb = 10.55, r = 1.29, wheel = "WheelSport", arch = 0.12, round = 0.42, smooth = 40,
			tints = { "#e9e7e2", "#b01f24", "#26282d", "#2f5fae", "#8d929a" },
			top = 0.26, flare = { out = 3.45, band = 0.16, lip = 0.06 },
			body = {
				{ -8.45, 2.35, 0.62, 1.4, 1.9, 2.18, 2.34, 1.6 },
				{ -7.5, 3.04, 0.5, 1.72, 2.54, 2.6, 2.72, 1.95 },
				{ -5.28, 3.37, 0.48, 2.1, 3.14, 3.08, 3.18, 2.25 },
				{ -3.4, 3.24, 0.48, 2.1, 3.16, 3.26, 3.38, 2.55 },
				{ 1, 3.16, 0.48, 2.1, 3.24, 3.42, 3.42, 2.66 },
				{ 5.28, 3.42, 0.5, 2.34, 3.5, 3.62, 3.62, 2.54 },
				{ 8.0, 3.18, 0.76, 2.28, 3.38, 3.56, 3.6, 2.3 },
				{ 8.85, 2.78, 1.0, 2.18, 3.12, 3.38, 3.44, 2.05 },
			},
			open = { -2.7, 7.2 }, doors = { { -2.35, 0.95, handle = SILVER }, { 0.95, 4.0, 0.9, handle = SILVER } }, seatY = 1.05, seat = "#e6e4df",
			cab = {
				base = { -2.75, 0.95, 4.2, 7.3 }, top = { { 1.96, 4.58, -0.6 }, { 2.08, 4.88, 0.95 }, { 2.0, 4.78, 3.1 }, { 1.72, 4.44, 5.1 } }, floor = 0.62,
				bow = 0.8, bowTop = 0.45, rearBow = 0.5, rearTop = 0.4, crown = 0.22, bulge = 0.18,
				side = {
					H.soft({ { 0.08, 0.06 }, { 0.97, 0.06 }, { 0.97, 0.89 }, { 0.08, 0.88 } }, 0.08),
					H.soft({ { 1.03, 0.06 }, { 1.94, 0.06 }, { 1.94, 0.88 }, { 1.03, 0.89 } }, 0.06),
					H.soft({ { 2.0, 0.07 }, { 2.3, 0.09 }, { 2.52, 0.36 }, { 2.3, 0.72 }, { 2.0, 0.86 } }, 0.16),
				},
				sideStyle = function(t, v)
					return if (t > 0.94 and t < 1.06 or t > 1.9 and t < 2.03) and v > 0.03 and v < 0.9 then "#1b1c20" else nil
				end,
				roofStyle = function()
					return "#14161c"
				end,
				roofGlass = { H.soft({ { 0.1, -0.84 }, { 1.9, -0.84 }, { 1.9, 0.84 }, { 0.1, 0.84 } }, 0.05) },
				rear = H.soft({ { -0.88, 0.06 }, { 0.88, 0.06 }, { 0.88, 0.95 }, { -0.88, 0.95 } }, 0.12),
			},
			chin = { 2.95, 2.4, -8.35, -7.4, 0.38, 0.52 }, tail = { 2.95, 2.5, 8.75, 7.9, 0.55, 0.95 },
			plate = { rear = 2.0 }, bench = { 3.8 }, bowFront = 1.05, bowRear = 0.65, bowReach = 2.6,
		})
		H.faceHole(K, s, -1, H.soft({ { -1.9, 0.74 }, { 1.9, 0.74 }, { 1.7, 1.02 }, { -1.7, 1.02 } }, 0.15), { depth = 0.35 })
		face(K, s, -1, { { -1.35, 1.92 }, { 1.35, 1.92 }, { 1.0, 1.82 }, { -1.0, 1.82 } }, "#24262b", "trim", 0.012)
		stroke(K, s, { { -8.3, 3.6 }, { -6.5, 4.05 }, { -3.0, 4.1 } }, 0.035, "#a5a7ab", "trim", 0.012)
		H.hole(K, s, H.soft({ { -8.1, 2.68 }, { -7.35, 2.28 }, { -6.05, 2.72 }, { -6.3, 2.96 }, { -7.6, 3.28 } }, 0.2), { depth = 0.12, lip = 0.03, wall = "#3a3d44", floor = "#1b1c20" })
		stroke(K, s, { { -7.75, 3.0 }, { -7.3, 2.52 }, { -6.45, 2.76 } }, 0.06, WHITE, "neon", -0.05)
		orb(K, s, -7.25, 2.84, 0.15, WHITE, "neon", -0.06)
		orb(K, s, -6.85, 2.84, 0.12, "#8a9099", "trim", -0.07)
		H.hole(K, s, H.soft({ { -8.1, 0.7 }, { -7.6, 0.65 }, { -7.5, 1.4 }, { -7.95, 1.5 } }, 0.25), { depth = 0.18 })
		stroke(K, s, { { -4.0, 0.4 }, { 4.0, 0.4 } }, 0.12, CARBON, "trim", 0.02)
		stroke(K, s, { { -3.6, 1.15 }, { 3.6, 1.35 } }, 0.035, "#a5a7ab", "trim", 0.012)
		stroke(K, s, { { -2.6, 3.98 }, { 6.8, 3.98 } }, 0.05, "#1b1c20", "trim", 0.02)
		H.faceHole(K, s, 1, H.soft({ { 1.05, 2.56 }, { 2.76, 2.3 }, { 2.6, 3.04 }, { 1.05, 2.96 } }, 0.14), { depth = 0.07, lip = 0.02, floor = "#5a0d0c" }, true)
		faceLine(K, s, 1, { { 1.15, 2.8 }, { 2.4, 2.9 }, { 2.62, 2.45 } }, 0.08, TAIL, "neon", -0.03, true)
		face(K, s, 1, rect(1.15, 1.9, 2.64, 2.7), "#e9e6da", "trim", -0.03, true)
		decal(K, s, H.soft({ { 7.8, 2.35 }, { 8.83, 2.08 }, { 8.83, 2.7 }, { 8.0, 2.62 } }, 0.15), TAIL, "neon", 0.012)
		face(K, s, 1, rect(-0.95, 0.95, 2.74, 2.8), CHROME, "trim", 0.02)
		fins(K, { 0.4, 1.0, 1.6 }, 0.5, 0.95, 7.9, 8.7)
		K:layer("paint")
		hexa(K, { -2.05, 2.05, 8.1, 8.7, 3.5 }, { -2.0, 2.0, 8.45, 8.85, 3.64 }, SHOULDER, { skip = "b", top = TOP })
	end

	-- Hot hatch: red line through the grille, thick rear pillar, roof spoiler.
	function make.BrandtArlo(K)
		local s = car(K, {
			W = 6.5, L = 15.3, H = 5.2, wb = 9.4, r = 1.2, wheel = "WheelStar", arch = 0.13, round = 0.2, smooth = 32,
			tints = { "#e9e7e2", "#b01f24", "#3b4048", "#17191e", "#2d4a78", "#8d929a" },
			top = 0.2, tuck = 0.24, flare = { out = 3.22, band = 0.16, lip = 0.06 },
			body = {
				{ -7.6, 2.78, 0.65, 1.7, 2.2, 2.52, 2.66, 2.05 },
				{ -6.9, 3.02, 0.54, 1.86, 2.74, 2.86, 2.98, 2.2 },
				{ -4.7, 3.17, 0.52, 2.12, 3.14, 3.24, 3.38, 2.4 },
				{ -3.0, 3.12, 0.52, 2.14, 3.24, 3.4, 3.56, 2.6 },
				{ 1, 3.08, 0.52, 2.18, 3.32, 3.5, 3.5, 2.66 },
				{ 4.7, 3.19, 0.54, 2.28, 3.4, 3.58, 3.58, 2.6 },
				{ 6.7, 3.1, 0.7, 2.28, 3.4, 3.6, 3.6, 2.5 },
				{ 7.4, 2.9, 0.9, 2.2, 3.3, 3.54, 3.54, 2.42 },
			},
			open = { -2.45, 7.0 }, doors = { { -2.15, 0.95 }, { 0.95, 3.6, 0.9 } }, seatY = 1.2, seat = "#4a4d55",
			cab = {
				base = { -2.45, 0.95, 3.9, 7.1 }, top = { { 2.0, 4.8, -0.7 }, { 2.12, 5.06, 0.95 }, { 2.1, 5.02, 3.3 }, { 1.98, 4.88, 5.9 } }, floor = 0.7,
				bow = 0.5, bowTop = 0.3, rearBow = 0.35, rearTop = 0.25, crown = 0.14, bulge = 0.08,
				side = {
					H.soft({ { 0.09, 0.06 }, { 0.97, 0.06 }, { 0.97, 0.88 }, { 0.09, 0.87 } }, 0.07),
					H.soft({ { 1.03, 0.06 }, { 1.95, 0.06 }, { 1.95, 0.88 }, { 1.03, 0.88 } }, 0.05),
					H.soft({ { 2.02, 0.07 }, { 2.26, 0.09 }, { 2.2, 0.82 }, { 2.02, 0.87 } }, 0.1),
				},
				sideStyle = function(t, v)
					return if (t > 0.94 and t < 1.06 or t > 1.92 and t < 2.05) and v > 0.03 and v < 0.89 then "#1b1c20" else nil
				end,
				rear = H.soft({ { -0.84, 0.1 }, { 0.84, 0.1 }, { 0.84, 0.86 }, { -0.84, 0.86 } }, 0.12),
			},
			chin = { 2.95, 2.65, -7.6, -6.8, 0.42, 0.56 }, tail = { 2.95, 2.7, 7.4, 6.6, 0.55, 0.95 },
			plate = { rear = 1.62 }, bench = { 3.5 }, bowFront = 0.55, bowRear = 0.35, bowReach = 1.8,
		})
		H.faceHole(K, s, -1, H.soft(rect(-1.5, 1.5, 2.04, 2.42), 0.06), { depth = 0.3 })
		for i = 0, 2 do
			face(K, s, -1, rect(-1.48, 1.48, 2.13 + i * 0.1, 2.15 + i * 0.1), "#3a3c42", "trim", -0.12)
		end
		face(K, s, -1, rect(-2.66, 2.66, 1.94, 2.0), "#d01510", "neon", 0.02)
		face(K, s, -1, disc(0, 2.22, 0.2, 18), CHROME, "trim", -0.04)
		H.faceHole(K, s, -1, H.soft({ { -2.35, 0.8 }, { 2.35, 0.8 }, { 2.1, 1.5 }, { -2.1, 1.5 } }, 0.08), { depth = 0.4 })
		for i = 0, 3 do
			face(K, s, -1, rect(-2.1, 2.1, 0.92 + i * 0.15, 0.95 + i * 0.15), "#3a3c42", "trim", -0.15)
		end
		H.faceHole(K, s, -1, H.soft({ { 1.62, 2.06 }, { 2.76, 2.06 }, { 2.62, 2.44 }, { 1.62, 2.48 } }, 0.1), { depth = 0.13, lip = 0.03, wall = "#3a3d44", floor = "#1b1c20" }, true)
		for _, x in { 1.94, 2.36 } do
			face(K, s, -1, disc(x, 2.26, 0.15, 16), WHITE, "neon", -0.07, true)
			face(K, s, -1, disc(x, 2.26, 0.09, 12), "#8a9099", "trim", -0.055, true)
		end
		decal(K, s, H.soft({ { -7.55, 2.45 }, { -6.6, 2.55 }, { -6.5, 2.8 }, { -7.5, 2.98 } }, 0.12), "#2b2d33", "trim", 0.012)
		stroke(K, s, { { -7.45, 2.7 }, { -6.85, 2.7 } }, 0.06, WHITE, "neon", 0.02)
		stroke(K, s, { { -3.4, 2.55 }, { 7.0, 2.6 } }, 0.035, "#8a8d93", "trim", 0.012)
		stroke(K, s, { { -3.3, 0.4 }, { 3.3, 0.4 } }, 0.12, CARBON, "trim", 0.02)
		H.faceHole(K, s, 1, H.soft({ { 1.5, 2.46 }, { 2.84, 2.4 }, { 2.72, 3.12 }, { 1.62, 3.12 } }, 0.14), { depth = 0.07, lip = 0.02, floor = "#5a0d0c" }, true)
		faceLine(K, s, 1, { { 1.7, 2.6 }, { 1.76, 2.98 }, { 2.6, 2.98 }, { 2.7, 2.56 } }, 0.1, TAIL, "neon", -0.03, true)
		decal(K, s, H.soft({ { 6.7, 2.35 }, { 7.38, 2.28 }, { 7.38, 2.85 }, { 6.85, 2.75 } }, 0.12), TAIL, "neon", 0.012)
		face(K, s, 1, disc(0, 2.82, 0.27, 20), CHROME, "trim", 0.02)
		H.faceHole(K, s, 1, H.soft(rect(-2.25, 2.25, 1.02, 1.34), 0.1), { depth = 0.15, floor = "#1b1c20" })
		pipes(K, { 1.75 }, 1.08, 7.55, 0.2)
		K:layer("paint")
		hexa(K, { -1.95, 1.95, 5.4, 6.4, 4.96, 4.88 }, { -1.85, 1.85, 5.2, 6.6, 5.16, 5.04 }, SHOULDER, { top = TOP, under = LOW })
	end

	-- Cheeky little city car: round eyes, contrasting roof, bonnet stripes, wheels at the corners.
	function make.KaitoMino(K)
		local roof = "#f1f0ea"
		local s = car(K, {
			W = 6.2, L = 13.7, H = 5.2, wb = 9, r = 1.17, wheel = "WheelStar", arch = 0.12, round = 0.4, smooth = 38,
			tints = { "#c2231f", "#1f5fae", "#1f5b3b", "#e6c31e", "#26282d", "#58b4c8" },
			top = 0.2, tuck = 0.2, lean = 0.08, flare = { out = 3.1, band = 0.26, lip = 0.14, layer = "trim", cols = { "#1b1c20", "#26272c", "#26272c" } },
			body = {
				{ -6.5, 2.4, 0.65, 1.6, 2.2, 2.58, 2.76, 1.7 },
				{ -6.0, 2.78, 0.56, 1.76, 2.72, 2.9, 3.04, 1.95 },
				{ -4.5, 2.98, 0.54, 2.02, 3.04, 3.18, 3.34, 2.2 },
				{ -2.9, 2.94, 0.54, 2.08, 3.12, 3.32, 3.46, 2.5 },
				{ 1, 2.92, 0.54, 2.12, 3.18, 3.38, 3.38, 2.54 },
				{ 4.5, 2.98, 0.56, 2.18, 3.24, 3.44, 3.44, 2.48 },
				{ 6.0, 2.88, 0.7, 2.18, 3.24, 3.46, 3.46, 2.38 },
				{ 6.6, 2.62, 0.9, 2.12, 3.14, 3.4, 3.4, 2.25 },
			},
			open = { -2.5, 6.15 }, doors = { { -2.15, 2.2, handle = CHROME } }, seatY = 1.2, seat = "#3a3b41",
			cab = {
				base = { -2.55, 1.9, 6.25 }, top = { { 2.06, 4.86, -1.45 }, { 2.14, 5.02, 1.7 }, { 2.04, 4.9, 5.3 } }, floor = 0.7,
				bow = 0.5, bowTop = 0.35, rearBow = 0.35, rearTop = 0.3, crown = 0.12, bulge = 0.1,
				side = {
					H.soft({ { 0.06, 0.06 }, { 0.98, 0.06 }, { 0.98, 0.88 }, { 0.06, 0.87 } }, 0.08),
					H.soft({ { 1.03, 0.06 }, { 1.9, 0.07 }, { 1.9, 0.87 }, { 1.03, 0.88 } }, 0.08),
				},
				sideStyle = function(_, v)
					return if v > 0.9 then roof elseif v > 0.03 then "#1b1c20" else nil
				end,
				roofStyle = function()
					return roof
				end,
				frontStyle = function(_, v)
					return if v > 0.88 then roof else "#1b1c20"
				end,
				rear = H.soft({ { -0.84, 0.1 }, { 0.84, 0.1 }, { 0.84, 0.86 }, { -0.84, 0.86 } }, 0.14),
			},
			chin = { 2.7, 2.3, -6.5, -5.8, 0.44, 0.6 }, tail = { 2.65, 2.35, 6.6, 5.8, 0.55, 0.95 },
			plate = { rear = 1.5 }, bench = { 4.0 }, mirror = { layer = "trim", col = roof }, bowFront = 0.7, bowRear = 0.45, bowReach = 2,
		})
		H.hole(K, s, H.around(s, -6.0, 3.05, 0.5), { depth = 0.08, lip = 0.05, lipLayer = "trim", lipCol = CHROME, wall = CHROME, floor = "#5a5e66" })
		orb(K, s, -6.0, 3.05, 0.42, "#c9ced6", "trim", -0.055)
		orb(K, s, -6.0, 3.05, 0.34, WARM, "neon", -0.03)
		orb(K, s, -6.0, 3.05, 0.14, "#e9e6da", "trim", -0.015)
		local mouth = H.soft({ { -1.3, 1.5 }, { 1.3, 1.5 }, { 1.5, 1.88 }, { 1.25, 2.36 }, { -1.25, 2.36 }, { -1.5, 1.88 } }, 0.16)
		H.faceHole(K, s, -1, mouth, { depth = 0.3, lip = 0.08, lipLayer = "trim", lipCol = CHROME })
		for i = 0, 2 do
			face(K, s, -1, rect(-1.32, 1.32, 1.7 + i * 0.19, 1.75 + i * 0.19), CHROME, "trim", -0.06)
		end
		H.faceHole(K, s, -1, H.soft(rect(-1.9, 1.9, 0.82, 1.14), 0.15), { depth = 0.25 })
		both(function(k)
			roundLamp(K, k * 1.8, 1.34, -6.45, 0.18, -1, WARM, CHROME)
		end)
		decal(K, s, { { -6.4, 4.1 }, { -2.7, 4.25 }, { -2.7, 4.7 }, { -6.4, 4.62 } }, roof, "trim", 0.012)
		stroke(K, s, { { -3.0, 0.4 }, { 3.0, 0.4 } }, 0.24, "#1b1c20", "trim", 0.02)
		stroke(K, s, { { -2.4, 3.97 }, { 6.0, 3.97 } }, 0.07, CHROME, "trim", 0.02)
		decal(K, s, { { -3.2, 2.1 }, { -2.75, 2.3 }, { -2.85, 2.75 }, { -3.3, 2.6 } }, CHROME, "trim", 0.02)
		H.faceHole(K, s, 1, H.soft(rect(1.75, 2.42, 1.98, 3.0), 0.16), { depth = 0.06, lip = 0.06, lipLayer = "trim", lipCol = CHROME, floor = "#5a0d0c" }, true)
		face(K, s, 1, H.soft(rect(1.86, 2.31, 2.1, 2.88), 0.14), TAIL, "neon", -0.03, true)
		face(K, s, 1, rect(1.9, 2.27, 2.4, 2.58), "#f0ece2", "trim", -0.015, true)
		face(K, s, 1, rect(-0.9, 0.9, 2.06, 2.14), CHROME, "trim", 0.02)
		pipes(K, { 0.28 }, 0.9, 6.75, 0.17)
		K:layer("trim")
		hexa(K, { -1.95, 1.95, 4.9, 5.7, 4.98, 4.92 }, { -1.85, 1.85, 4.7, 5.85, 5.16, 5.06 }, roof)
	end

	-- The big body-on-frame saloon of taxi ranks and police yards.
	local function crown(K, o)
		local s, base, top, gh = car(K, {
			W = 6.95, L = 18.5, H = 5.3, wb = 10.45, r = 1.26, wheel = "WheelSteel", arch = 0.13, round = 0.2, smooth = 32, tints = o.tints,
			top = 0.2, tuck = 0.24, flare = { out = 3.44, band = 0.12, lip = 0.05, layer = o.flareLayer, cols = o.flareCols },
			body = {
				{ -8.95, 2.96, 0.72, 1.85, 2.4, 2.68, 2.78, 2.2 },
				{ -8.2, 3.22, 0.6, 2.0, 2.88, 3.0, 3.1, 2.3 },
				{ -5.22, 3.39, 0.56, 2.16, 3.14, 3.22, 3.36, 2.45 },
				{ -2.9, 3.34, 0.56, 2.2, 3.24, 3.38, 3.54, 2.7 },
				{ 1, 3.32, 0.56, 2.2, 3.28, 3.44, 3.44, 2.76 },
				{ 5.22, 3.39, 0.58, 2.28, 3.34, 3.5, 3.5, 2.62 },
				{ 8.4, 3.25, 0.75, 2.24, 3.24, 3.44, 3.48, 2.45 },
				{ 9.1, 3.0, 0.95, 2.14, 3.06, 3.32, 3.38, 2.3 },
			},
			special = o.special,
			open = { -2.4, 6.2 }, doors = { { -2.1, 1.1, handle = o.handle }, { 1.1, 4.0, 0.9, handle = o.handle } }, line = o.line, seatY = 1.2, seat = o.seat or "#2f3036",
			cab = {
				base = { -2.4, 1.1, 4.1, 6.3 }, top = { { 2.12, 4.94, -0.85 }, { 2.22, 5.18, 1.0 }, { 2.18, 5.12, 3.3 }, { 2.0, 4.88, 4.65 } }, floor = 0.75,
				bow = 0.45, bowTop = 0.3, rearBow = 0.35, rearTop = 0.3, crown = 0.14, bulge = 0.08,
				side = {
					H.soft({ { 0.09, 0.06 }, { 0.97, 0.06 }, { 0.97, 0.88 }, { 0.09, 0.87 } }, 0.06),
					H.soft({ { 1.03, 0.06 }, { 1.93, 0.06 }, { 1.93, 0.87 }, { 1.03, 0.88 } }, 0.05),
					H.soft({ { 1.99, 0.07 }, { 2.32, 0.08 }, { 2.34, 0.4 }, { 2.2, 0.8 }, { 1.99, 0.86 } }, 0.1),
				},
				rear = H.soft({ { -0.86, 0.08 }, { 0.86, 0.08 }, { 0.86, 0.92 }, { -0.86, 0.92 } }, 0.1),
				roofStyle = o.roofStyle, sideStyle = o.sideStyle,
			},
			chin = { 3.15, 2.9, -9.1, -8.1, 0.45, 1.05 }, tail = { 3.15, 2.95, 9.3, 8.4, 0.6, 1.3 },
			plate = { rear = 1.75 }, bench = { 3.9 }, bowFront = 0.45, bowRear = 0.3, bowReach = 1.8,
		})
		H.faceHole(K, s, -1, H.soft(rect(-1.32, 1.32, 1.86, 2.42), 0.06), { depth = 0.25, lip = 0.08, lipLayer = "trim", lipCol = CHROME })
		for i = 0, 3 do
			face(K, s, -1, rect(-1.24, 1.24, 1.96 + i * 0.11, 1.99 + i * 0.11), "#8a8d93", "trim", -0.1)
		end
		for i = -5, 5 do
			face(K, s, -1, rect(i * 0.22 - 0.012, i * 0.22 + 0.012, 1.9, 2.38), "#5a5d64", "trim", -0.11)
		end
		H.faceHole(K, s, -1, H.soft(rect(1.45, 2.82, 1.9, 2.4), 0.08), { depth = 0.12, lip = 0.03, wall = "#c3c7ce", floor = "#8a9099" }, true)
		face(K, s, -1, H.soft(rect(1.54, 2.38, 1.98, 2.32), 0.1), WARM, "neon", -0.07, true)
		face(K, s, -1, rect(2.46, 2.76, 1.98, 2.32), "#e88a1c", "trim", -0.06, true)
		decal(K, s, { { -8.92, 2.2 }, { -8.35, 2.2 }, { -8.35, 2.72 }, { -8.92, 2.8 } }, "#e88a1c", "trim", 0.012)
		H.faceHole(K, s, -1, H.soft(rect(-1.5, 1.5, 1.24, 1.5), 0.1), { depth = 0.2 })
		stroke(K, s, { { -8.6, 1.5 }, { 8.9, 1.55 } }, 0.05, "#5a5d64", "trim", 0.012)
		face(K, s, 1, rect(-1.2, 1.2, 2.14, 2.92), o.boot or "#33353b", "trim", 0.012)
		H.faceHole(K, s, 1, H.soft(rect(1.25, 2.86, 2.14, 2.92), 0.08), { depth = 0.06, lip = 0.03, floor = "#5a0d0c" }, true)
		face(K, s, 1, rect(1.72, 2.78, 2.22, 2.84), TAIL, "neon", -0.03, true)
		face(K, s, 1, rect(1.33, 1.67, 2.22, 2.5), "#f0ece2", "trim", -0.03, true)
		face(K, s, 1, rect(1.33, 1.67, 2.54, 2.84), TAIL, "neon", -0.03, true)
		decal(K, s, { { 8.5, 2.1 }, { 9.08, 2.1 }, { 9.08, 2.75 }, { 8.5, 2.75 } }, TAIL, "neon", 0.012)
		pipes(K, { 1.9 }, 0.72, 9.45, 0.17)
		return s, base, top, gh
	end

	-- Patrol car: black and white, push bar, spotlight. The two flashing lights come from Graybox and sit on this base.
	function make.HaldenSentinel(K)
		K.lightbar = true
		local NIGHT = "#16171b"
		local s = crown(K, {
			tints = { "#f1f2f4" }, boot = "#c9ccd2", flareLayer = "trim", flareCols = { "#0f1012", NIGHT, NIGHT },
			-- Doors stay white; the rest of the body is black.
			special = function(j, z)
				if z < -2.1 or z > 4.0 then
					return NIGHT, "trim"
				end
			end,
		})
		H.words(K, s, "POLICE", 2, 0.75, 4.4, 1.0, { ink = "#16171b" })
		stroke(K, s, { { -2.0, 0.8 }, { 3.9, 0.8 } }, 0.16, "#1f4da0", "trim", 0.02)
		K:layer("trim")
		both(function(k)
			hexa(K, { k * 0.95 - 0.1, k * 0.95 + 0.1, -9.6, -9.0, 0.7 }, { k * 0.95 - 0.1, k * 0.95 + 0.1, -9.55, -9.0, 2.45 }, DARK)
			hexa(K, { k * 2.3 - 0.07, k * 2.3 + 0.07, -9.45, -8.9, 1.1 }, { k * 2.3 - 0.07, k * 2.3 + 0.07, -9.4, -8.8, 2.4 }, DARK)
		end)
		hexa(K, { -2.35, 2.35, -9.66, -9.5, 1.15 }, { -2.35, 2.35, -9.66, -9.5, 1.3 }, GREY)
		hexa(K, { -2.35, 2.35, -9.63, -9.47, 2.22 }, { -2.35, 2.35, -9.63, -9.47, 2.37 }, GREY)
		roundLamp(K, -2.62, 3.95, -1.95, 0.22, -1, WHITE, SILVER)
		hexa(K, { -1.8, 1.8, -0.3, 1.0, 5.14 }, { -1.8, 1.8, -0.25, 0.95, 5.46 }, DARK, { skip = "b", top = GREY })
		hexa(K, { -0.02, 0.02, 6.9, 6.94, 3.5 }, { -0.01, 0.01, 7.3, 7.33, 5.3 }, DARK)
	end

	-- City cab: chequer band, roof sign, partition.
	function make.TaxiCab(K)
		local s = crown(K, { tints = { "#f4b81a" }, handle = "#26282d", boot = "#d99f10", seat = "#1f2024" })
		for i = 0, 12 do
			for row = 0, 1 do
				local z0 = -3.2 + i * 0.5 + row * 0.25
				decal(K, s, { { z0, 2.0 + row * 0.22 }, { z0 + 0.25, 2.0 + row * 0.22 }, { z0 + 0.25, 2.22 + row * 0.22 }, { z0, 2.22 + row * 0.22 } }, BLACK, "trim", 0.012)
			end
		end
		H.words(K, s, "TAXI", 2, 2.5, 2.0, 0.6, { ink = "#16171b" })
		K:layer("trim")
		hexa(K, { -1.35, 1.35, 0.4, 1.3, 5.24 }, { -1.2, 1.2, 0.55, 1.15, 5.4 }, DARK, { skip = "b" })
		K:layer("neon")
		hexa(K, { -1.2, 1.2, 0.55, 1.15, 5.4 }, { -1.05, 1.05, 0.7, 1.0, 5.96 }, "#ffe48a", { skip = "b" })
		K:sign("TAXI", 0, 5.66, 0.56, 1.7, 0.42, "f", { ink = "#16171b" })
		K:sign("TAXI", 0, 5.66, 1.14, 1.7, 0.42, "k", { ink = "#16171b" })
	end
end
