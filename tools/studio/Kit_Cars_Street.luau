-- Saloons, hatchbacks and city cars (Kit_Cars module). Proportions follow real cars; names are ours, no badges.
return function(H, make)
	local car, decal, stroke, face, faceLine, rect, disc, orb = H.car, H.decal, H.stroke, H.face, H.faceLine, H.rect, H.disc, H.orb
	local hexa, both, pipes, roundLamp = H.hexa, H.both, H.pipes, H.roundLamp
	local BLACK, DARK, GREY, SILVER, WHITE, TAIL, CARBON, WARM = H.BLACK, H.DARK, H.GREY, H.SILVER, H.WHITE, H.TAIL, H.CARBON, H.WARM
	local TOP, SHOULDER, SIDE, LOW = H.TOP, H.SHOULDER, H.SIDE, H.LOW
	local CHROME = "#d9dce1"

	-- Flagship limousine: long bonnet, upright chrome grille, arched roof, sweeping lamps.
	function make.BrandtRegent(K)
		local s = car(K, {
			W = 6.85, L = 18.6, H = 5.2, wb = 11.3, r = 1.28, wheel = "WheelDisc",
			tints = { "#17191e", "#c9ccd2", "#e9e7e2", "#1d2c4a", "#4a4d55", "#5a1a22" },
			top = 0.24, flare = { out = 3.44, band = 0.24, lip = 0.1 },
			body = {
				{ -9.0, 2.6, 0.7, 1.7, 2.4, 2.72, 2.85, 1.9 },
				{ -8.2, 3.12, 0.58, 1.9, 2.84, 2.95, 3.02, 2.1 },
				{ -5.65, 3.32, 0.54, 2.15, 3.2, 3.24, 3.34, 2.3 },
				{ -3.2, 3.28, 0.54, 2.15, 3.26, 3.36, 3.46, 2.52 },
				{ 1, 3.26, 0.54, 2.18, 3.32, 3.44, 3.44, 2.55 },
				{ 5.65, 3.34, 0.56, 2.3, 3.42, 3.52, 3.52, 2.45 },
				{ 8.4, 3.16, 0.78, 2.25, 3.28, 3.42, 3.44, 2.25 },
				{ 9.2, 2.8, 1.0, 2.15, 3.05, 3.24, 3.28, 2.05 },
			},
			open = { -3.1, 7.2 }, doors = { { -2.7, 1.1, handle = CHROME }, { 1.1, 4.3, 0.9, handle = CHROME } }, seatY = 1.2, seat = "#c9b99a",
			cab = {
				base = { -3.2, 1.0, 5.0, 7.3 }, top = { { 1.95, 4.88, -0.9 }, { 2.04, 5.04, 1.0 }, { 1.98, 4.96, 3.6 }, { 1.86, 4.78, 5.0 } },
				posts = { { 0.15, 0.1 }, { 0.1, 0.1 }, { 0.1, 0.7 } }, back = { 0.22, 0.26, 0.18 }, floor = 0.7,
			},
			chin = { 3.0, 2.5, -9.1, -8.0, 0.4, 0.66 }, tail = { 3.0, 2.5, 9.3, 8.3, 0.6, 1.1 },
			plate = { front = 0.85, rear = 2.0 }, bench = { 4.0 },
		})
		face(K, s, -1, { { 0, 1.3 }, { 1.05, 1.3 }, { 1.3, 1.6 }, { 1.2, 2.45 }, { 0, 2.62 } }, CHROME, "trim", 0.06, true)
		face(K, s, -1, { { 0, 1.4 }, { 0.98, 1.4 }, { 1.2, 1.62 }, { 1.1, 2.37 }, { 0, 2.52 } }, BLACK, "trim", 0.1, true)
		for i = 0, 2 do
			face(K, s, -1, rect(-1.12, 1.12, 1.6 + i * 0.28, 1.68 + i * 0.28), CHROME, "trim", 0.13)
		end
		face(K, s, -1, { { 1.45, 0.8 }, { 2.4, 0.8 }, { 2.4, 1.2 }, { 1.55, 1.15 } }, BLACK, "trim", 0.05, true)
		decal(K, s, { { -8.95, 2.25 }, { -7.5, 2.35 }, { -7.3, 2.8 }, { -8.8, 3.4 } }, "#2b2d33", "trim", 0.05)
		stroke(K, s, { { -8.8, 2.95 }, { -8.2, 2.75 }, { -7.5, 2.66 } }, 0.1, WHITE, "neon", 0.09)
		decal(K, s, { { -8.7, 2.4 }, { -8.2, 2.4 }, { -8.2, 2.62 }, { -8.7, 2.72 } }, WHITE, "neon", 0.09)
		stroke(K, s, { { -8.6, 4.35 }, { -3.4, 4.1 } }, 0.06, "#33353b", "trim", 0.03)
		stroke(K, s, { { -4.1, 2.25 }, { 7.9, 2.25 } }, 0.05, "#5a5d64", "trim", 0.03)
		stroke(K, s, { { -3.7, 0.5 }, { 3.7, 0.5 } }, 0.1, CHROME, "trim", 0.05)
		stroke(K, s, { { -3.0, 3.95 }, { 7.0, 3.95 } }, 0.09, CHROME, "trim", 0.05)
		face(K, s, 1, { { 1.1, 2.4 }, { 2.78, 2.35 }, { 2.62, 2.9 }, { 1.2, 2.8 } }, TAIL, "neon", 0.06, true)
		decal(K, s, { { 8.0, 2.35 }, { 9.15, 2.15 }, { 9.15, 2.75 }, { 8.2, 2.7 } }, TAIL, "neon", 0.06)
		face(K, s, 1, rect(-1.1, 1.1, 2.62, 2.72), CHROME, "trim", 0.08)
		face(K, s, 1, rect(1.3, 2.2, 1.1, 1.35), CHROME, "trim", 0.08, true)
	end

	-- The grandest thing on the road: a temple front, coach doors, two-tone paint, a tail that falls away.
	function make.AshcombeMonarch(K)
		local s = car(K, {
			W = 7.2, L = 19.8, H = 5.75, wb = 12.4, r = 1.42, wheel = "WheelDisc",
			tints = { "#20243a", "#17191e", "#5a1a22", "#e9e7e2", "#1f3b33", "#8d929a" },
			top = 0.2, tuck = 0.2, lean = 0.06, flare = { out = 3.6, band = 0.2, lip = 0.09 },
			body = {
				{ -9.2, 2.85, 0.8, 2.1, 3.0, 3.35, 3.5, 2.1 },
				{ -8.6, 3.25, 0.66, 2.25, 3.3, 3.46, 3.6, 2.2 },
				{ -6.2, 3.46, 0.62, 2.45, 3.5, 3.6, 3.76, 2.3 },
				{ -3.4, 3.44, 0.62, 2.45, 3.58, 3.72, 3.86, 2.6 },
				{ 1, 3.42, 0.62, 2.45, 3.6, 3.76, 3.76, 2.62 },
				{ 6.2, 3.48, 0.64, 2.45, 3.56, 3.7, 3.7, 2.5 },
				{ 9.2, 3.2, 0.9, 2.3, 3.2, 3.4, 3.44, 2.25 },
				{ 10.1, 2.85, 1.1, 2.15, 2.85, 3.1, 3.14, 2.05 },
			},
			open = { -3.3, 7.6 }, doors = { { -2.9, 1.3, handle = false }, { 1.4, 5.0, 0.9, handle = false } }, seatY = 1.4, seat = "#e0d3bd",
			cab = {
				base = { -3.4, 1.2, 5.6, 7.7 }, top = { { 2.05, 5.4, -1.4 }, { 2.14, 5.58, 1.0 }, { 2.1, 5.5, 4.4 }, { 1.95, 5.28, 5.9 } },
				posts = { { 0.16, 0.12 }, { 0.12, 0.12 }, { solid = true } }, back = { 0.3, 0.45, 0.3 }, floor = 0.85,
			},
			chin = { 3.2, 2.7, -9.3, -8.3, 0.5, 0.8 }, tail = { 3.1, 2.7, 10.2, 9.2, 0.7, 1.2 },
			plate = { front = 0.95, rear = 1.7 }, bench = { 4.5 },
		})
		-- Upright grille with a pediment, columns, and a small winged ornament of our own.
		K:layer("trim")
		hexa(K, { -1.3, 1.3, -9.42, -8.8, 1.5 }, { -1.3, 1.3, -9.42, -8.5, 3.45 }, CHROME, { skip = "kb" })
		hexa(K, { -1.12, 1.12, -9.46, -9.4, 1.62 }, { -1.12, 1.12, -9.46, -9.4, 3.18 }, BLACK, { skip = "kb" })
		for i = -5, 5 do
			hexa(K, { i * 0.2 - 0.045, i * 0.2 + 0.045, -9.52, -9.42, 1.62 }, { i * 0.2 - 0.045, i * 0.2 + 0.045, -9.52, -9.42, 3.18 }, CHROME, { skip = "kb" })
		end
		hexa(K, { -1.34, 1.34, -9.46, -8.7, 3.42 }, { -0.1, 0.1, -9.46, -8.7, 3.72 }, CHROME, { skip = "b" })
		hexa(K, { -0.04, 0.04, -9.3, -9.1, 3.7 }, { -0.02, 0.02, -9.1, -8.95, 4.05 }, CHROME, { skip = "b" })
		face(K, s, -1, rect(1.55, 2.68, 2.5, 2.92), "#2b2d33", "trim", 0.05, true)
		faceLine(K, s, -1, { { 1.62, 2.55 }, { 2.62, 2.55 }, { 2.62, 2.87 }, { 1.62, 2.87 }, { 1.62, 2.55 } }, 0.07, WHITE, "neon", 0.09, true)
		face(K, s, -1, rect(1.95, 2.3, 2.62, 2.8), WHITE, "neon", 0.1, true)
		face(K, s, -1, disc(2.15, 1.35, 0.26, 8), CHROME, "trim", 0.06, true)
		face(K, s, -1, rect(-1.5, 1.5, 1.05, 1.35), BLACK, "trim", 0.05)
		-- Silver bonnet and shoulder: the second tone.
		decal(K, s, { { -9.1, 3.98 }, { -3.5, 3.98 }, { -3.5, 5 }, { -9.1, 5 } }, "#c3c7ce", "trim", 0.03)
		stroke(K, s, { { -8.9, 2.95 }, { 9.6, 2.95 } }, 0.08, CHROME, "trim", 0.05)
		stroke(K, s, { { -4.6, 0.4 }, { 4.6, 0.4 } }, 0.12, CHROME, "trim", 0.05)
		decal(K, s, { { 0.95, 2.6 }, { 1.25, 2.6 }, { 1.25, 2.8 }, { 0.95, 2.8 } }, CHROME, "trim", 0.08)
		decal(K, s, { { 1.5, 2.6 }, { 1.8, 2.6 }, { 1.8, 2.8 }, { 1.5, 2.8 } }, CHROME, "trim", 0.08)
		face(K, s, 1, rect(2.05, 2.55, 1.75, 2.7), TAIL, "neon", 0.06, true)
		faceLine(K, s, 1, { { 2.05, 1.75 }, { 2.55, 1.75 }, { 2.55, 2.7 }, { 2.05, 2.7 }, { 2.05, 1.75 } }, 0.06, CHROME, "trim", 0.1, true)
		face(K, s, 1, rect(-1.0, 1.0, 2.3, 2.42), CHROME, "trim", 0.08)
		face(K, s, 1, rect(1.3, 2.1, 1.12, 1.4), CHROME, "trim", 0.08, true)
	end

	-- The sensible four-door everyone drives.
	function make.KaitoSora(K)
		local s = car(K, {
			W = 6.55, L = 17.3, H = 5.15, wb = 10.0, r = 1.17, wheel = "WheelTen",
			tints = { "#c9ccd2", "#e9e7e2", "#3b4048", "#17191e", "#8c1f25", "#2d4a78", "#6d7680" },
			top = 0.24, flare = { out = 3.28, band = 0.22, lip = 0.09 },
			body = {
				{ -8.5, 2.45, 0.68, 1.6, 2.1, 2.4, 2.55, 1.7 },
				{ -7.6, 2.98, 0.56, 1.8, 2.66, 2.72, 2.8, 1.95 },
				{ -5.0, 3.16, 0.54, 2.05, 3.06, 3.08, 3.2, 2.15 },
				{ -3.1, 3.14, 0.54, 2.08, 3.16, 3.28, 3.4, 2.42 },
				{ 1, 3.12, 0.54, 2.12, 3.26, 3.4, 3.4, 2.45 },
				{ 5.0, 3.18, 0.56, 2.26, 3.42, 3.52, 3.52, 2.35 },
				{ 7.8, 3.02, 0.78, 2.25, 3.36, 3.5, 3.52, 2.15 },
				{ 8.7, 2.65, 1.0, 2.15, 3.12, 3.34, 3.38, 1.95 },
			},
			open = { -3.0, 6.5 }, doors = { { -2.5, 0.9 }, { 0.9, 3.7, 0.9 } }, seatY = 1.2, seat = "#6b6d73",
			cab = {
				base = { -3.1, 0.85, 4.3, 6.6 }, top = { { 1.88, 4.84, -1.0 }, { 1.96, 5.0, 0.85 }, { 1.92, 4.94, 3.2 }, { 1.78, 4.76, 4.5 } },
				posts = { { 0.15, 0.1 }, { 0.1, 0.1 }, { 0.1, 0.6 } }, back = { 0.22, 0.26, 0.18 }, floor = 0.7,
			},
			chin = { 2.85, 2.3, -8.6, -7.5, 0.4, 0.66 }, tail = { 2.85, 2.35, 8.8, 7.8, 0.58, 1.1 },
			plate = { front = 1.0, rear = 2.15 }, bench = { 3.5 },
		})
		face(K, s, -1, { { 0, 0.8 }, { 2.05, 0.8 }, { 1.8, 1.7 }, { 0, 1.78 } }, BLACK, "trim", 0.05, true)
		for i = 0, 2 do
			face(K, s, -1, rect(-1.85, 1.85, 0.98 + i * 0.26, 1.04 + i * 0.26), GREY, "trim", 0.09)
		end
		face(K, s, -1, { { 0, 2.0 }, { 1.5, 1.98 }, { 2.3, 2.05 }, { 0, 2.12 } }, CHROME, "trim", 0.08, true)
		decal(K, s, { { -8.45, 2.35 }, { -7.0, 2.35 }, { -6.7, 2.75 }, { -8.3, 3.3 } }, "#2b2d33", "trim", 0.05)
		stroke(K, s, { { -8.35, 2.62 }, { -7.6, 2.52 }, { -7.0, 2.5 } }, 0.09, WHITE, "neon", 0.09)
		decal(K, s, { { -8.1, 2.72 }, { -7.65, 2.66 }, { -7.65, 2.92 }, { -8.05, 3.05 } }, WHITE, "neon", 0.09)
		stroke(K, s, { { -3.6, 2.3 }, { 7.5, 2.45 } }, 0.05, "#5a5d64", "trim", 0.03)
		stroke(K, s, { { -2.9, 3.95 }, { 6.2, 3.95 } }, 0.07, CHROME, "trim", 0.05)
		face(K, s, 1, { { 1.0, 2.55 }, { 2.62, 2.35 }, { 2.45, 3.05 }, { 1.0, 2.95 } }, TAIL, "neon", 0.06, true)
		decal(K, s, { { 7.5, 2.3 }, { 8.65, 2.15 }, { 8.65, 2.85 }, { 7.7, 2.6 } }, TAIL, "neon", 0.06)
		face(K, s, 1, rect(-1.0, 1.0, 2.66, 2.78), CHROME, "trim", 0.08)
		face(K, s, 1, rect(-2.3, 2.3, 1.05, 1.35), BLACK, "trim", 0.05)
	end

	-- Electric saloon: no grille, glass roof, flush handles, one smooth arc from nose to tail.
	function make.VoltraArc(K)
		local s = car(K, {
			W = 6.95, L = 17.6, H = 5.0, wb = 10.5, r = 1.26, wheel = "WheelDisc",
			tints = { "#e9e7e2", "#b01f24", "#26282d", "#2f5fae", "#8d929a" },
			top = 0.26, flare = { out = 3.48, band = 0.26, lip = 0.1 },
			body = {
				{ -8.4, 2.2, 0.62, 1.4, 1.9, 2.15, 2.3, 1.5 },
				{ -7.5, 3.02, 0.5, 1.7, 2.5, 2.56, 2.66, 1.85 },
				{ -5.25, 3.34, 0.48, 2.05, 3.1, 3.02, 3.1, 2.1 },
				{ -3.4, 3.26, 0.48, 2.05, 3.12, 3.18, 3.28, 2.42 },
				{ 1, 3.2, 0.48, 2.1, 3.2, 3.32, 3.32, 2.48 },
				{ 5.25, 3.4, 0.5, 2.3, 3.44, 3.52, 3.52, 2.35 },
				{ 8.0, 3.14, 0.76, 2.25, 3.34, 3.48, 3.5, 2.1 },
				{ 8.9, 2.7, 1.0, 2.15, 3.08, 3.3, 3.34, 1.9 },
			},
			open = { -3.3, 7.4 }, doors = { { -2.8, 0.9, handle = SILVER }, { 0.9, 3.9, 0.9, handle = SILVER } }, seatY = 1.05, seat = "#e6e4df",
			cab = {
				base = { -3.5, 0.8, 4.4, 7.5 }, top = { { 1.84, 4.64, -1.0 }, { 1.94, 4.84, 0.8 }, { 1.88, 4.76, 3.2 }, { 1.7, 4.5, 4.9 } },
				posts = { { 0.14, 0.09 }, { 0.09, 0.1 }, { 0.1, 0.6 } }, back = { 0.2, 0.24, 0.12 }, floor = 0.62,
				roofLayer = "trim", roofCol = "#1a1f2b", bevelCol = "#1f2430",
			},
			chin = { 2.95, 2.2, -8.55, -7.3, 0.36, 0.58 }, tail = { 2.95, 2.4, 9.0, 7.9, 0.55, 1.1 },
			plate = { rear = 1.9 }, bench = { 3.8 },
		})
		face(K, s, -1, { { 0, 0.72 }, { 1.9, 0.72 }, { 1.7, 1.02 }, { 0, 1.05 } }, BLACK, "trim", 0.05, true)
		stroke(K, s, { { -8.35, 3.2 }, { -7.6, 3.6 }, { -6.0, 4.0 }, { -3.6, 4.0 } }, 0.05, "#5a5d64", "trim", 0.03)
		decal(K, s, { { -8.2, 2.7 }, { -7.4, 2.35 }, { -6.3, 2.75 }, { -6.6, 3.0 }, { -7.8, 3.3 } }, "#24262b", "trim", 0.05)
		stroke(K, s, { { -8.0, 2.95 }, { -7.4, 2.6 }, { -6.6, 2.82 } }, 0.1, WHITE, "neon", 0.09)
		decal(K, s, { { -8.1, 0.9 }, { -7.6, 0.9 }, { -7.55, 1.5 }, { -8.05, 1.55 } }, BLACK, "trim", 0.05)
		stroke(K, s, { { -3.9, 0.45 }, { 3.9, 0.45 } }, 0.16, CARBON, "trim", 0.05)
		face(K, s, 1, { { 0.95, 2.5 }, { 2.66, 2.3 }, { 2.5, 2.98 }, { 0.95, 2.85 } }, "#5a0d0c", "trim", 0.06, true)
		faceLine(K, s, 1, { { 1.0, 2.76 }, { 2.4, 2.86 }, { 2.56, 2.42 } }, 0.1, TAIL, "neon", 0.1, true)
		decal(K, s, { { 7.7, 2.3 }, { 8.85, 2.1 }, { 8.85, 2.75 }, { 7.9, 2.6 } }, TAIL, "neon", 0.06)
		face(K, s, 1, rect(-1.0, 1.0, 2.66, 2.78), CHROME, "trim", 0.08)
		K:layer("paint")
		hexa(K, { -2.0, 2.0, 8.2, 8.85, 3.42 }, { -1.95, 1.95, 8.6, 9.0, 3.58 }, SHOULDER, { skip = "b", top = TOP })
	end

	-- Hot hatch: red line through the grille, thick rear pillar, roof spoiler.
	function make.BrandtArlo(K)
		local s = car(K, {
			W = 6.5, L = 15.2, H = 5.2, wb = 9.4, r = 1.17, wheel = "WheelStar",
			tints = { "#e9e7e2", "#b01f24", "#3b4048", "#17191e", "#2d4a78", "#8d929a" },
			top = 0.2, tuck = 0.24, flare = { out = 3.25, band = 0.24, lip = 0.1 },
			body = {
				{ -7.6, 2.7, 0.65, 1.7, 2.2, 2.5, 2.62, 1.95 },
				{ -6.9, 3.0, 0.54, 1.85, 2.72, 2.82, 2.92, 2.1 },
				{ -4.7, 3.16, 0.52, 2.1, 3.1, 3.18, 3.3, 2.25 },
				{ -3.0, 3.14, 0.52, 2.12, 3.2, 3.32, 3.46, 2.46 },
				{ 1, 3.12, 0.52, 2.16, 3.28, 3.42, 3.42, 2.48 },
				{ 4.7, 3.18, 0.54, 2.24, 3.36, 3.5, 3.5, 2.42 },
				{ 6.7, 3.08, 0.7, 2.24, 3.36, 3.52, 3.52, 2.36 },
				{ 7.4, 2.85, 0.9, 2.18, 3.26, 3.46, 3.46, 2.28 },
			},
			open = { -2.9, 6.8 }, doors = { { -2.4, 0.9 }, { 0.9, 3.4, 0.9 } }, seatY = 1.2, seat = "#4a4d55",
			cab = {
				base = { -3.0, 0.8, 4.0, 6.9 }, top = { { 1.92, 4.86, -1.1 }, { 2.0, 5.02, 0.8 }, { 1.98, 4.98, 3.4 }, { 1.86, 4.84, 5.7 } },
				posts = { { 0.15, 0.1 }, { 0.1, 0.1 }, { solid = true } }, back = { 0.25, 0.24, 0.24 }, floor = 0.7,
			},
			chin = { 2.95, 2.6, -7.75, -6.8, 0.4, 0.64 }, tail = { 2.95, 2.65, 7.55, 6.6, 0.55, 1.1 },
			plate = { front = 1.15, rear = 1.55 }, bench = { 3.5 },
		})
		face(K, s, -1, rect(-1.55, 1.55, 1.95, 2.35), BLACK, "trim", 0.05)
		face(K, s, -1, rect(-2.6, 2.6, 1.9, 1.98), "#d01510", "trim", 0.1)
		face(K, s, -1, { { 0, 0.75 }, { 2.3, 0.75 }, { 2.05, 1.45 }, { 0, 1.45 } }, BLACK, "trim", 0.05, true)
		face(K, s, -1, { { 1.62, 2.0 }, { 2.68, 2.0 }, { 2.5, 2.38 }, { 1.62, 2.42 } }, "#2b2d33", "trim", 0.06, true)
		face(K, s, -1, disc(1.95, 2.2, 0.15, 8), WHITE, "neon", 0.1, true)
		face(K, s, -1, disc(2.35, 2.18, 0.13, 8), WHITE, "neon", 0.1, true)
		decal(K, s, { { -7.58, 2.45 }, { -6.5, 2.5 }, { -6.4, 2.8 }, { -7.58, 3.1 } }, "#2b2d33", "trim", 0.05)
		decal(K, s, { { -7.45, 2.6 }, { -6.95, 2.6 }, { -6.95, 2.76 }, { -7.45, 2.84 } }, WHITE, "neon", 0.09)
		stroke(K, s, { { -3.4, 2.45 }, { 7.0, 2.45 } }, 0.05, "#5a5d64", "trim", 0.03)
		stroke(K, s, { { -3.3, 0.4 }, { 3.3, 0.4 } }, 0.16, CARBON, "trim", 0.05)
		face(K, s, 1, { { 1.4, 2.4 }, { 2.78, 2.35 }, { 2.66, 3.05 }, { 1.55, 3.05 } }, TAIL, "neon", 0.06, true)
		decal(K, s, { { 6.6, 2.25 }, { 7.38, 2.2 }, { 7.38, 2.85 }, { 6.8, 2.7 } }, TAIL, "neon", 0.06)
		face(K, s, 1, disc(0, 2.75, 0.3, 10), CHROME, "trim", 0.06)
		face(K, s, 1, rect(-2.2, 2.2, 0.95, 1.4), BLACK, "trim", 0.05)
		pipes(K, { 1.75 }, 1.0, 7.7, 0.24)
		K:layer("paint")
		hexa(K, { -1.85, 1.85, 5.3, 6.3, 4.92, 4.84 }, { -1.75, 1.75, 5.1, 6.4, 5.12, 5.02 }, SHOULDER, { top = TOP, under = LOW })
	end

	-- Cheeky little city car: round eyes, contrasting roof, bonnet stripes, wheels at the corners.
	function make.KaitoMino(K)
		local roof = "#f1f0ea"
		local s = car(K, {
			W = 6.2, L = 13.6, H = 5.2, wb = 9, r = 1.14, wheel = "WheelStar",
			tints = { "#c2231f", "#1f5fae", "#1f5b3b", "#e6c31e", "#26282d", "#58b4c8" },
			top = 0.2, tuck = 0.2, lean = 0.08, flare = { out = 3.12, band = 0.3, lip = 0.24, layer = "trim", cols = { "#1b1c20", "#26272c", "#26272c" } },
			body = {
				{ -6.5, 2.3, 0.65, 1.6, 2.2, 2.55, 2.7, 1.6 },
				{ -6.0, 2.75, 0.56, 1.75, 2.7, 2.86, 2.96, 1.85 },
				{ -4.5, 2.98, 0.54, 2.0, 3.0, 3.12, 3.24, 2.05 },
				{ -2.9, 2.96, 0.54, 2.05, 3.08, 3.24, 3.36, 2.38 },
				{ 1, 2.94, 0.54, 2.1, 3.14, 3.3, 3.3, 2.4 },
				{ 4.5, 2.98, 0.56, 2.15, 3.2, 3.36, 3.36, 2.35 },
				{ 6.0, 2.86, 0.7, 2.15, 3.2, 3.38, 3.38, 2.25 },
				{ 6.6, 2.55, 0.9, 2.1, 3.1, 3.32, 3.32, 2.15 },
			},
			open = { -2.8, 6.0 }, doors = { { -2.3, 2.1, handle = CHROME } }, seatY = 1.2, seat = "#3a3b41",
			cab = {
				base = { -2.9, 1.7, 6.1 }, top = { { 1.96, 4.9, -1.7 }, { 2.02, 5.0, 1.6 }, { 1.92, 4.88, 5.1 } },
				posts = { { 0.16, 0.12, dark = { false, true, false, true } }, { 0.12, 0.5, dark = { false, true, false, true } } }, back = { 0.25, 0.28, 0.2 }, floor = 0.7,
				roofLayer = "trim", roofCol = roof, bevelCol = "#dddcd6",
			},
			chin = { 2.7, 2.2, -6.65, -5.8, 0.42, 0.7 }, tail = { 2.65, 2.3, 6.75, 5.8, 0.55, 1.05 },
			plate = { front = 0.95, rear = 1.45 }, bench = { 4.0 }, mirror = { layer = "trim", col = roof },
		})
		orb(K, s, -6.12, 3.0, 0.52, CHROME, "trim", 0.05)
		orb(K, s, -6.12, 3.0, 0.43, WARM, "neon", 0.09)
		face(K, s, -1, { { 0, 1.5 }, { 1.25, 1.5 }, { 1.45, 1.85 }, { 1.25, 2.3 }, { 0, 2.35 } }, CHROME, "trim", 0.06, true)
		face(K, s, -1, { { 0, 1.6 }, { 1.18, 1.6 }, { 1.34, 1.86 }, { 1.18, 2.2 }, { 0, 2.25 } }, BLACK, "trim", 0.1, true)
		face(K, s, -1, rect(-1.2, 1.2, 1.84, 1.92), CHROME, "trim", 0.13)
		both(function(k)
			roundLamp(K, k * 1.7, 1.25, -6.6, 0.22, -1, WARM, CHROME)
		end)
		decal(K, s, { { -6.45, 4.1 }, { -3.0, 4.25 }, { -3.0, 4.7 }, { -6.45, 4.62 } }, roof, "trim", 0.05)
		stroke(K, s, { { -3.0, 0.4 }, { 3.0, 0.4 } }, 0.3, "#1b1c20", "trim", 0.05)
		stroke(K, s, { { -2.7, 3.95 }, { 5.8, 3.95 } }, 0.09, CHROME, "trim", 0.05)
		face(K, s, 1, rect(1.75, 2.42, 1.95, 2.95), CHROME, "trim", 0.05, true)
		face(K, s, 1, rect(1.82, 2.35, 2.02, 2.88), TAIL, "neon", 0.09, true)
		face(K, s, 1, rect(1.82, 2.35, 2.32, 2.55), "#f0ece2", "trim", 0.12, true)
		face(K, s, 1, rect(-0.9, 0.9, 1.95, 2.07), CHROME, "trim", 0.08)
		pipes(K, { 0.3 }, 0.8, 6.9, 0.2)
		K:layer("trim")
		hexa(K, { -1.85, 1.85, 4.7, 5.55, 4.98, 4.92 }, { -1.75, 1.75, 4.5, 5.65, 5.18, 5.1 }, roof)
	end

	-- The big body-on-frame saloon of taxi ranks and police yards.
	local function crown(K, o)
		local s, base, top = car(K, {
			W = 6.95, L = 18.4, H = 5.35, wb = 10.4, r = 1.24, wheel = "WheelSteel", tints = o.tints,
			top = 0.2, tuck = 0.24, flare = { out = 3.46, band = 0.16, lip = 0.07, layer = o.flareLayer, cols = o.flareCols },
			body = {
				{ -8.9, 2.9, 0.72, 1.85, 2.4, 2.66, 2.74, 2.1 },
				{ -8.2, 3.2, 0.6, 2.0, 2.86, 2.96, 3.04, 2.2 },
				{ -5.2, 3.38, 0.56, 2.15, 3.1, 3.16, 3.28, 2.3 },
				{ -2.9, 3.36, 0.56, 2.18, 3.2, 3.3, 3.44, 2.55 },
				{ 1, 3.34, 0.56, 2.2, 3.24, 3.36, 3.36, 2.58 },
				{ 5.2, 3.38, 0.58, 2.25, 3.3, 3.42, 3.42, 2.45 },
				{ 8.4, 3.22, 0.75, 2.22, 3.2, 3.36, 3.38, 2.3 },
				{ 9.1, 2.95, 0.95, 2.12, 3.02, 3.24, 3.28, 2.2 },
			},
			special = o.special,
			open = { -2.8, 6.3 }, doors = { { -2.4, 1.1, handle = o.handle }, { 1.1, 3.9, 0.9, handle = o.handle } }, line = o.line, seatY = 1.2, seat = o.seat or "#2f3036",
			cab = {
				base = { -2.9, 1.0, 4.3, 6.4 }, top = { { 2.02, 5.0, -1.2 }, { 2.1, 5.14, 0.9 }, { 2.06, 5.08, 3.5 }, { 1.92, 4.92, 4.6 } },
				posts = { { 0.15, 0.1 }, { 0.1, 0.1 }, { 0.1, 0.45 } }, back = { 0.22, 0.26, 0.2 }, floor = 0.75,
				roofLayer = o.roofLayer, roofCol = o.roofCol, bevelCol = o.bevelCol,
			},
			chin = { 3.15, 2.85, -9.1, -8.0, 0.45, 1.05 }, tail = { 3.15, 2.9, 9.35, 8.4, 0.6, 1.3 },
			plate = { front = 1.15, rear = 1.7 }, bench = { 3.9 },
		})
		face(K, s, -1, rect(-1.35, 1.35, 1.85, 2.4), CHROME, "trim", 0.05)
		face(K, s, -1, rect(-1.27, 1.27, 1.93, 2.32), BLACK, "trim", 0.09)
		face(K, s, -1, rect(-1.27, 1.27, 2.09, 2.16), CHROME, "trim", 0.12)
		face(K, s, -1, rect(1.45, 2.72, 1.88, 2.38), "#c3c7ce", "trim", 0.05, true)
		face(K, s, -1, rect(1.52, 2.4, 1.95, 2.32), WARM, "neon", 0.09, true)
		face(K, s, -1, rect(2.44, 2.72, 1.95, 2.32), "#e88a1c", "trim", 0.09, true)
		decal(K, s, { { -8.88, 2.1 }, { -8.35, 2.1 }, { -8.35, 2.8 }, { -8.88, 2.9 } }, "#e88a1c", "trim", 0.05)
		face(K, s, 1, rect(1.2, 2.8, 2.1, 2.85), TAIL, "neon", 0.06, true)
		face(K, s, 1, rect(1.25, 1.65, 2.2, 2.5), "#f0ece2", "trim", 0.1, true)
		face(K, s, 1, rect(-1.2, 1.2, 2.1, 2.85), o.boot or "#33353b", "trim", 0.05)
		decal(K, s, { { 8.5, 2.0 }, { 9.05, 2.0 }, { 9.05, 2.75 }, { 8.5, 2.75 } }, TAIL, "neon", 0.05)
		pipes(K, { 1.9 }, 0.72, 9.5, 0.2)
		return s, base, top
	end

	-- Patrol car: black and white, push bar, spotlight. The two flashing lights come from Graybox and sit on this base.
	function make.HaldenSentinel(K)
		K.lightbar = true
		local NIGHT = "#16171b"
		local s = crown(K, {
			tints = { "#f1f2f4" }, boot = "#c9ccd2", flareLayer = "trim", flareCols = { "#0f1012", NIGHT, NIGHT },
			-- Doors stay white; the rest of the body is black.
			special = function(j, z)
				if z < -2.4 or z > 3.9 then
					return NIGHT, "trim"
				end
			end,
		})
		H.words(K, s, "POLICE", 2, 0.75, 4.4, 1.0, { ink = "#16171b" })
		stroke(K, s, { { -2.3, 0.8 }, { 3.8, 0.8 } }, 0.16, "#1f4da0", "trim", 0.05)
		K:layer("trim")
		both(function(k)
			hexa(K, { k * 0.95 - 0.1, k * 0.95 + 0.1, -9.55, -9.0, 0.7 }, { k * 0.95 - 0.1, k * 0.95 + 0.1, -9.5, -9.0, 2.45 }, DARK)
		end)
		hexa(K, { -1.6, 1.6, -9.6, -9.45, 1.15 }, { -1.6, 1.6, -9.6, -9.45, 1.32 }, GREY)
		hexa(K, { -1.6, 1.6, -9.58, -9.43, 2.2 }, { -1.6, 1.6, -9.58, -9.43, 2.37 }, GREY)
		roundLamp(K, -2.5, 3.75, -2.2, 0.22, -1, WHITE, SILVER)
		hexa(K, { -1.7, 1.7, -0.35, 0.95, 5.1 }, { -1.7, 1.7, -0.3, 0.9, 5.42 }, DARK, { skip = "b", top = GREY })
	end

	-- City cab: chequer band, roof sign, partition.
	function make.TaxiCab(K)
		local s = crown(K, { tints = { "#f4b81a" }, handle = "#26282d", boot = "#d99f10", seat = "#1f2024" })
		for i = 0, 12 do
			for row = 0, 1 do
				local z0 = -3.2 + i * 0.5 + row * 0.25
				decal(K, s, { { z0, 2.0 + row * 0.22 }, { z0 + 0.25, 2.0 + row * 0.22 }, { z0 + 0.25, 2.22 + row * 0.22 }, { z0, 2.22 + row * 0.22 } }, BLACK, "trim", 0.05)
			end
		end
		H.words(K, s, "TAXI", 2, 2.5, 2.0, 0.6, { ink = "#16171b" })
		K:layer("trim")
		hexa(K, { -1.35, 1.35, 0.2, 1.1, 5.2 }, { -1.2, 1.2, 0.35, 0.95, 5.36 }, DARK, { skip = "b" })
		K:layer("neon")
		hexa(K, { -1.2, 1.2, 0.35, 0.95, 5.36 }, { -1.05, 1.05, 0.5, 0.8, 5.92 }, "#ffe48a", { skip = "b" })
		K:sign("TAXI", 0, 5.62, 0.36, 1.7, 0.42, "f", { ink = "#16171b" })
		K:sign("TAXI", 0, 5.62, 0.94, 1.7, 0.42, "k", { ink = "#16171b" })
	end
end
