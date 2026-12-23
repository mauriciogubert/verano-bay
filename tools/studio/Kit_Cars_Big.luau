-- Off-roaders, trucks and vans (Kit_Cars module). Proportions follow real vehicles; names are ours, no badges.
return function(H, make)
	local V, car, decal, stroke, face, faceLine, rect, disc, orb = H.V, H.car, H.decal, H.stroke, H.face, H.faceLine, H.rect, H.disc, H.orb
	local hexa, both, pipes, roundLamp, q1, q2, mir = H.hexa, H.both, H.pipes, H.roundLamp, H.q1, H.q2, H.mir
	local BLACK, DARK, GREY, SILVER, WHITE, TAIL, CARBON, WARM = H.BLACK, H.DARK, H.GREY, H.SILVER, H.WHITE, H.TAIL, H.CARBON, H.WARM
	local TOP, SHOULDER, SIDE, LOW = H.TOP, H.SHOULDER, H.SIDE, H.LOW
	local CHROME, AMBER, PLASTIC = "#d9dce1", "#e88a1c", "#1f2024"
	local BLACKARCH = { "#141518", "#232428", "#2a2b30" }

	-- The upright luxury off-roader: a drawing done with a ruler. Round lamps, turn signals on the wings, spare on the door.
	function make.BrandtKestrel(K)
		local s = car(K, {
			W = 7.0, L = 17.2, H = 7.0, wb = 10.3, r = 1.45, wheel = "WheelTen", arch = 0.2,
			tints = { "#26282d", "#e9e7e2", "#4b5243", "#8d929a", "#5a1a22", "#2d4a78" },
			top = 0.1, tuck = 0.12, lean = 0.02, flare = { out = 3.5, band = 0.3, lip = 0.24 },
			body = {
				{ -8.0, 3.0, 1.35, 2.7, 3.6, 3.72, 3.76, 2.6, { 0.05, 0, 0, 0, 0, 0 } },
				{ -7.6, 3.1, 1.15, 2.75, 3.68, 3.78, 3.84, 2.6 },
				{ -5.15, 3.12, 1.1, 2.75, 3.76, 3.86, 3.94, 2.62 },
				{ -3.0, 3.14, 1.1, 2.75, 3.86, 3.96, 4.06, 2.86 },
				{ 1, 3.14, 1.1, 2.75, 3.86, 3.96, 3.96, 2.88 },
				{ 5.15, 3.14, 1.1, 2.75, 3.86, 3.96, 3.96, 2.88 },
				{ 7.7, 3.12, 1.2, 2.75, 3.86, 3.96, 3.96, 2.88 },
				{ 8.0, 3.04, 1.35, 2.72, 3.82, 3.94, 3.94, 2.86, { -0.05, 0, 0, 0, 0, 0 } },
			},
			open = { -2.9, 7.8 }, doors = { { -2.5, 1.0, handle = BLACK }, { 1.0, 3.4, handle = BLACK } }, seatY = 1.9, seat = "#8a5a36", seatH = 2.2,
			cab = {
				base = { -3.0, 0.9, 4.0, 7.85 }, top = { { 2.6, 6.62, -2.1 }, { 2.66, 6.7, 0.9 }, { 2.66, 6.7, 4.0 }, { 2.6, 6.62, 7.5 } },
				posts = { { 0.16, 0.12 }, { 0.12, 0.14 }, { 0.14, 0.3 } }, back = { 0.3, 0.35, 0.3 }, crown = 0.12, bevel = 0.25, floor = 1.2, floorX = 1.9,
			},
			chin = { 3.35, 3.3, -8.5, -7.7, 1.0, 1.75, lean = 0.02 }, tail = { 3.3, 3.25, 8.4, 7.6, 1.0, 1.6, lean = 0.02 },
			plate = {}, bench = { 3.6 }, mirror = { up = 0.2, layer = "trim", col = PLASTIC },
		})
		face(K, s, -1, rect(-1.5, 1.5, 2.3, 3.45), PLASTIC, "trim", 0.05)
		for i = 0, 2 do
			face(K, s, -1, rect(-1.42, 1.42, 2.44 + i * 0.33, 2.6 + i * 0.33), SILVER, "trim", 0.1)
		end
		both(function(k)
			roundLamp(K, k * 2.2, 2.95, -8.1, 0.5, -1, WHITE, "#8d929a")
			K:layer("trim")
			hexa(K, { k * 2.75 - 0.2, k * 2.75 + 0.2, -7.3, -6.4, 3.7 }, { k * 2.75 - 0.15, k * 2.75 + 0.15, -7.2, -6.5, 3.98 }, AMBER, { skip = "b" })
			hexa(K, { k * 3.4 - 0.18, k * 3.4 + 0.18, -3.2, 3.2, 1.0 }, { k * 3.4 - 0.18, k * 3.4 + 0.18, -3.2, 3.2, 1.2 }, GREY)
		end)
		-- Rub strip, square panel joints.
		decal(K, s, { { -3.3, 1.75 }, { 3.3, 1.75 }, { 3.3, 1.98 }, { -3.3, 1.98 } }, PLASTIC, "trim", 0.07)
		decal(K, s, { { 6.9, 1.75 }, { 7.6, 1.75 }, { 7.6, 1.98 }, { 6.9, 1.98 } }, PLASTIC, "trim", 0.07)
		face(K, s, 1, rect(2.35, 2.95, 1.7, 2.4), TAIL, "neon", 0.06, true)
		-- Spare wheel cover.
		K:layer("trim")
		H.lamp(K, 0.3, 3.35, 8.62, 1.25, 14, 1, 0.65, "#c3c7ce", "#2a2b30")
		H.lamp(K, 0.3, 3.35, 8.65, 0.9, 14, 1, 0.05, "#8d929a")
		stroke(K, s, { { -7.5, 4.02 }, { -3.1, 4.02 } }, 0.06, "#3a3b40", "trim", 0.03)
		pipes(K, { }, 1, 1, 0.2)
	end

	-- Open-air trail car: seven slots, round eyes, black flares standing off the body, spare on the back.
	function make.HaldenRidge(K)
		local s = car(K, {
			W = 6.8, L = 15.4, H = 6.6, wb = 9.2, r = 1.55, wheel = "WheelTruck", arch = 0.24, wellX = 1.7,
			tints = { "#d9761a", "#3f6b3a", "#b01f24", "#e6c31e", "#26282d", "#e9e7e2", "#c2a878" },
			top = 0.08, tuck = 0.08, lean = 0.02, flare = { out = 3.45, band = 0.34, lip = 0.3, layer = "trim", cols = BLACKARCH },
			body = {
				{ -6.95, 2.45, 1.6, 2.6, 3.55, 3.75, 3.8, 1.9, { 0, 0, 0, 0, 0.05, 0.05 } },
				{ -4.6, 2.65, 1.3, 2.7, 3.75, 3.92, 3.98, 2.1 },
				{ -2.7, 2.8, 1.25, 2.7, 3.82, 3.98, 4.06, 2.62 },
				{ 1, 2.84, 1.25, 2.7, 3.82, 3.94, 3.94, 2.66 },
				{ 4.6, 2.84, 1.25, 2.7, 3.82, 3.94, 3.94, 2.66 },
				{ 6.6, 2.8, 1.45, 2.7, 3.82, 3.94, 3.94, 2.64 },
			},
			open = { -2.6, 6.4 }, doors = { { -2.2, 1.1, handle = BLACK } }, seatY = 1.9, seat = "#33353b", seatH = 2.2,
			cab = {
				base = { -2.7, 1.1, 6.45 }, top = { { 2.4, 6.2, -1.7 }, { 2.46, 6.3, 1.1 }, { 2.42, 6.22, 6.1 } },
				posts = { { 0.18, 0.2 }, { 0.2, 0.3 } }, back = { 0.3, 0.3, 0.3 }, crown = 0.12, bevel = 0.25, floor = 1.3, floorX = 1.7,
				roofLayer = "trim", roofCol = "#232428", bevelCol = "#2a2b30", postLayer = "trim", postCol = "#232428", backLayer = "trim", backCol = "#232428",
			},
			chin = { 2.9, 2.6, -7.85, -6.9, 1.35, 1.85, lean = 0.02 }, tail = { 2.8, 2.7, 7.2, 6.5, 1.25, 1.75, lean = 0.02 },
			bench = { 3.7 }, mirror = { up = 0.2, layer = "trim", col = PLASTIC },
		})
		for i = -3, 3 do
			face(K, s, -1, { { i * 0.36 - 0.1, 2.3 }, { i * 0.36 + 0.1, 2.3 }, { i * 0.36 + 0.1, 3.3 }, { i * 0.36, 3.4 }, { i * 0.36 - 0.1, 3.3 } }, BLACK, "trim", 0.05)
		end
		both(function(k)
			roundLamp(K, k * 1.78, 2.98, -7.05, 0.46, -1, WARM, "#5a5d64")
			K:layer("trim")
			hexa(K, { k * 2.95 - 0.35, k * 2.95 + 0.35, -6.42, -6.3, 2.75 }, { k * 2.95 - 0.3, k * 2.95 + 0.3, -6.42, -6.3, 3.0 }, AMBER)
			hexa(K, { k * 2.88 - 0.05, k * 2.88 + 0.1, 1.35, 1.6, 3.2 }, { k * 2.88 - 0.05, k * 2.88 + 0.1, 1.35, 1.6, 3.4 }, DARK)
			hexa(K, { k * 3.1 - 0.2, k * 3.1 + 0.2, -2.7, 2.7, 1.1 }, { k * 3.1 - 0.2, k * 3.1 + 0.2, -2.7, 2.7, 1.3 }, GREY)
			-- Tow hooks.
			hexa(K, { k * 1.5 - 0.09, k * 1.5 + 0.09, -8.15, -7.8, 1.5 }, { k * 1.5 - 0.09, k * 1.5 + 0.09, -8.15, -7.8, 1.7 }, "#b01f24")
		end)
		decal(K, s, { { -6.4, 2.95 }, { -5.9, 2.95 }, { -5.9, 3.2 }, { -6.4, 3.2 } }, DARK, "trim", 0.08)
		face(K, s, 1, rect(2.2, 2.72, 2.5, 3.4), TAIL, "neon", 0.08, true)
		-- Light bar and spare.
		K:layer("trim")
		hexa(K, { -1.9, 1.9, -1.75, -1.45, 6.3 }, { -1.9, 1.9, -1.75, -1.45, 6.6 }, DARK, { skip = "b" })
		K:layer("neon")
		for i = -2, 2 do
			hexa(K, { i * 0.72 - 0.28, i * 0.72 + 0.28, -1.8, -1.74, 6.36 }, { i * 0.72 - 0.28, i * 0.72 + 0.28, -1.8, -1.74, 6.54 }, WHITE, { skip = "k" })
		end
		K:layer("trim")
		H.lamp(K, 0, 3.4, 7.6, 1.45, 14, 1, 0.85, "#1b1c20", "#141518")
		H.lamp(K, 0, 3.4, 7.63, 0.8, 10, 1, 0.05, "#5a5d64")
	end

	-- Full-size luxury SUV: chrome gate of a grille, blade lamps front and back, windows like a boardroom.
	function make.HaldenBaron(K)
		local s = car(K, {
			W = 7.4, L = 19, H = 6.8, wb = 11, r = 1.5, wheel = "WheelY", arch = 0.18,
			tints = { "#17181c", "#e9e7e2", "#8d929a", "#3a1a20", "#20304a" },
			top = 0.16, tuck = 0.18, lean = 0.06, flare = { out = 3.68, band = 0.2, lip = 0.08 },
			body = {
				{ -8.9, 3.1, 0.95, 2.4, 3.4, 3.7, 3.78, 2.5 },
				{ -8.3, 3.4, 0.85, 2.55, 3.66, 3.82, 3.9, 2.55 },
				{ -5.5, 3.56, 0.8, 2.65, 3.82, 3.94, 4.04, 2.65 },
				{ -3.2, 3.56, 0.8, 2.65, 3.92, 4.04, 4.16, 2.9 },
				{ 1, 3.56, 0.8, 2.65, 3.94, 4.06, 4.06, 2.94 },
				{ 5.5, 3.56, 0.82, 2.68, 3.96, 4.08, 4.08, 2.92 },
				{ 9.0, 3.42, 0.95, 2.68, 3.96, 4.08, 4.08, 2.86 },
				{ 9.6, 3.2, 1.15, 2.6, 3.9, 4.04, 4.04, 2.78 },
			},
			open = { -3.1, 9.1 }, doors = { { -2.7, 1.2, handle = CHROME }, { 1.2, 3.85, handle = CHROME } }, seatY = 1.8, seat = "#cbb793", seatH = 2.2,
			cab = {
				base = { -3.2, 1.1, 4.7, 9.2 }, top = { { 2.45, 6.42, -1.5 }, { 2.54, 6.54, 1.1 }, { 2.52, 6.5, 4.7 }, { 2.4, 6.36, 8.5 } },
				posts = { { 0.16, 0.12 }, { 0.12, 0.14 }, { 0.14, 0.4 } }, back = { 0.3, 0.3, 0.28 }, crown = 0.14, bevel = 0.3, floor = 1.0, floorX = 2.0,
			},
			chin = { 3.4, 3.0, -9.05, -8.0, 0.65, 0.95 }, tail = { 3.35, 3.05, 9.75, 8.8, 0.85, 1.4 },
			plate = { front = 1.15, rear = 2.2 }, bench = { 3.9, 7.2 },
		})
		face(K, s, -1, { { -1.75, 1.7 }, { 1.75, 1.7 }, { 1.95, 3.1 }, { 1.7, 3.45 }, { -1.7, 3.45 }, { -1.95, 3.1 } }, CHROME, "trim", 0.05)
		face(K, s, -1, { { -1.62, 1.82 }, { 1.62, 1.82 }, { 1.8, 3.08 }, { 1.6, 3.33 }, { -1.6, 3.33 }, { -1.8, 3.08 } }, "#24262b", "trim", 0.09)
		for i = 0, 4 do
			face(K, s, -1, rect(-1.6, 1.6, 1.95 + i * 0.27, 2.05 + i * 0.27), CHROME, "trim", 0.13)
		end
		face(K, s, -1, { { 2.05, 2.85 }, { 3.0, 2.85 }, { 2.95, 3.3 }, { 1.95, 3.3 } }, "#2b2d33", "trim", 0.05, true)
		face(K, s, -1, rect(2.15, 2.6, 2.95, 3.2), WHITE, "neon", 0.09, true)
		face(K, s, -1, rect(2.72, 2.9, 1.5, 3.2), WHITE, "neon", 0.1, true)
		face(K, s, -1, rect(-1.7, 1.7, 1.02, 1.5), BLACK, "trim", 0.05)
		stroke(K, s, { { -3.9, 0.35 }, { 3.9, 0.35 } }, 0.14, CHROME, "trim", 0.06)
		stroke(K, s, { { -3.0, 3.95 }, { 8.8, 3.95 } }, 0.09, CHROME, "trim", 0.05)
		-- Blade tail lamps, all the way up the pillar.
		face(K, s, 1, rect(2.86, 3.14, 1.9, 4.0), TAIL, "neon", 0.06, true)
		K:layer("neon")
		hexa(K, { 2.62, 2.8, 9.3, 9.42, 4.05 }, { 2.32, 2.46, 8.62, 8.74, 6.3 }, TAIL, { both = true })
		face(K, s, 1, rect(-1.5, 1.5, 2.85, 2.98), CHROME, "trim", 0.08)
		K:layer("trim")
		both(function(k)
			hexa(K, { k * 2.15 - 0.06, k * 2.15 + 0.06, -0.4, 7.6, 6.62 }, { k * 2.15 - 0.06, k * 2.15 + 0.06, -0.2, 7.4, 6.8 }, CHROME)
		end)
	end

	-- An open bed inside the shell: floor, walls, rails. z0 = behind the cab, z1 = inside of the tailgate.
	local function bed(K, x, y0, y1, z0, z1, col)
		K:layer("trim")
		local a, b, c, d = V(x, y0, z0), V(x, y0, z1), V(x, y1, z0), V(x, y1, z1)
		q1(K, b, a, mir(a), mir(b), col or "#26272c")
		q2(K, a, b, d, c, "#2e3036")
		q1(K, a, c, mir(c), mir(a), "#2e3036")
		q1(K, mir(b), mir(d), d, b, "#2e3036")
	end

	-- Desert truck: wide black face, amber markers, crew cab, chunky tyres.
	function make.HaldenHauler(K)
		local s, base, top = car(K, {
			W = 7.6, L = 20.2, H = 6.7, wb = 13, r = 1.6, wheel = "WheelTruck", arch = 0.26,
			tints = { "#b0231f", "#2f5fae", "#26282d", "#e9e7e2", "#4b5243", "#8d929a", "#d9761a" },
			top = 0.16, tuck = 0.2, lean = 0.05, flare = { out = 3.78, band = 0.44, lip = 0.34, layer = "trim", cols = BLACKARCH },
			body = {
				{ -9.7, 3.0, 1.5, 2.6, 3.7, 3.95, 4.02, 2.5 },
				{ -9.1, 3.3, 1.35, 2.75, 3.94, 4.08, 4.18, 2.55 },
				{ -6.5, 3.4, 1.25, 2.8, 4.02, 4.14, 4.26, 2.65 },
				{ -4.4, 3.38, 1.2, 2.8, 4.04, 4.16, 4.28, 2.86 },
				{ 1, 3.36, 1.2, 2.8, 4.02, 4.14, 4.14, 2.9 },
				{ 3.7, 3.36, 1.2, 2.8, 4.02, 4.14, 4.14, 2.9 },
				{ 6.5, 3.4, 1.25, 2.8, 4.06, 4.18, 4.18, 2.9 },
				{ 9.6, 3.36, 1.45, 2.8, 4.06, 4.18, 4.18, 2.9 },
				{ 9.95, 3.25, 1.6, 2.75, 4.04, 4.16, 4.16, 2.88, { -0.04, 0, 0, 0, 0, 0 } },
			},
			open = { -4.3, 9.6 }, doors = { { -3.9, 0.1, handle = BLACK }, { 0.1, 3.2, handle = BLACK } }, seatY = 1.95, seat = "#33353b", seatH = 2.2, seatZ = -1.0,
			cab = {
				base = { -4.4, 0.0, 3.6 }, top = { { 2.42, 6.32, -2.5 }, { 2.52, 6.44, 0.0 }, { 2.44, 6.32, 3.1 } },
				posts = { { 0.18, 0.13 }, { 0.13, 0.25 } }, back = { 0.3, 0.35, 0.3 }, crown = 0.15, bevel = 0.3, floor = 1.35, floorX = 2.0,
			},
			chin = { 3.4, 3.0, -10.1, -9.0, 0.95, 1.7 }, tail = { 3.35, 3.2, 10.3, 9.6, 1.15, 1.7, col = "#2a2b30" },
			plate = {}, bench = { 2.6 }, mirror = { up = 0.2, out = 0.3, layer = "trim", col = PLASTIC },
		})
		bed(K, 2.86, 2.6, 4.18, 3.75, 9.62)
		face(K, s, -1, rect(-1.95, 1.95, 2.1, 3.62), PLASTIC, "trim", 0.05)
		face(K, s, -1, rect(-1.85, 1.85, 2.72, 3.08), "#33353b", "trim", 0.1)
		for i = 0, 2 do
			face(K, s, -1, rect(-0.62 + i * 0.52, -0.42 + i * 0.52, 3.42, 3.54), AMBER, "neon", 0.12)
		end
		face(K, s, -1, { { 2.05, 2.55 }, { 2.95, 2.6 }, { 2.9, 3.55 }, { 2.05, 3.55 } }, "#24262b", "trim", 0.06, true)
		faceLine(K, s, -1, { { 2.85, 3.45 }, { 2.15, 3.45 }, { 2.15, 2.68 }, { 2.85, 2.68 } }, 0.1, WHITE, "neon", 0.1, true)
		face(K, s, -1, rect(2.35, 2.8, 2.9, 3.22), WHITE, "neon", 0.1, true)
		K:layer("paint")
		hexa(K, { -1.15, 1.15, -8.2, -5.4, 4.1 }, { -0.9, 0.9, -7.7, -5.6, 4.46 }, SHOULDER, { skip = "b", top = TOP })
		K:layer("trim")
		hexa(K, { -1.1, 1.1, -8.22, -8.1, 4.12 }, { -0.86, 0.86, -7.74, -7.6, 4.42 }, BLACK, { skip = "btkrl" })
		decal(K, s, { { -4.6, 2.2 }, { -4.2, 2.2 }, { -4.2, 2.8 }, { -4.6, 2.8 } }, BLACK, "trim", 0.05)
		-- Bed graphics, running boards.
		decal(K, s, { { 3.8, 2.75 }, { 4.6, 2.75 }, { 5.0, 2.95 }, { 3.8, 2.95 } }, PLASTIC, "trim", 0.05)
		decal(K, s, { { 8.4, 1.4 }, { 9.5, 2.0 }, { 9.5, 2.9 }, { 8.7, 2.9 } }, PLASTIC, "trim", 0.05)
		both(function(k)
			hexa(K, { k * 3.45 - 0.25, k * 3.45 + 0.25, -4.3, 4.2, 1.05 }, { k * 3.45 - 0.25, k * 3.45 + 0.25, -4.3, 4.2, 1.28 }, DARK, { top = GREY })
		end)
		face(K, s, 1, rect(2.55, 3.14, 2.75, 3.95), "#5a0d0c", "trim", 0.06, true)
		faceLine(K, s, 1, { { 2.65, 2.85 }, { 2.65, 3.85 }, { 3.04, 3.85 }, { 3.04, 2.85 }, { 2.65, 2.85 } }, 0.1, TAIL, "neon", 0.1, true)
		face(K, s, 1, rect(-2.2, 2.2, 2.95, 3.6), PLASTIC, "trim", 0.05)
		pipes(K, { 2.2 }, 1.05, 10.3, 0.26, "#3c3f46")
	end

	-- Folded steel: one peak, flat planes, a light bar from side to side.
	function make.VoltraSlab(K)
		local s, base, top = car(K, {
			W = 7.6, L = 19.6, H = 6.5, wb = 12.6, r = 1.6, wheel = "WheelDisc", arch = 0.26,
			tints = { "#b4b9c0", "#b4b9c0", "#2a2c31" },
			top = 0.12, tuck = 0.3, lean = 0.12, flare = { out = 3.8, band = 0.44, lip = 0.34, layer = "trim", cols = BLACKARCH },
			body = {
				{ -9.1, 3.15, 1.3, 2.75, 3.12, 3.2, 3.22, 2.9, { 0.4, 0.15, -0.15, 0, 0.05, 0.05 } },
				{ -6.3, 3.5, 1.2, 3.1, 3.72, 3.8, 3.82, 3.05 },
				{ -4.5, 3.56, 1.2, 3.25, 3.95, 4.04, 4.06, 3.1 },
				{ 0, 3.56, 1.2, 3.4, 4.02, 4.1, 4.1, 3.12 },
				{ 6.3, 3.56, 1.2, 3.55, 4.08, 4.16, 4.16, 3.12 },
				{ 9.7, 3.46, 1.6, 3.6, 4.1, 4.18, 4.18, 3.05, { -0.3, 0, 0.1, 0, 0, 0 } },
			},
			open = { -4.4, 9.6 }, doors = { { -3.6, 0.6, handle = false }, { 0.6, 3.6, handle = false } }, seatY = 1.75, seat = "#e2e0da", seatH = 2.1, seatZ = -0.4,
			cab = {
				base = { -4.6, 0.4, 3.9 }, top = { { 2.3, 6.3, -0.5 }, { 2.32, 6.22, 0.5 }, { 2.42, 5.72, 3.9 } }, back = false,
				posts = { { 0.12, 0.1 }, { 0.1, 0.2 } }, crown = 0.08, bevel = 0.25, floor = 1.35, floorX = 2.1,
				roofLayer = "trim", roofCol = "#1d2027", bevelCol = "#9ba0a8", frontLayer = "paint",
			},
			chin = { 3.4, 3.1, -9.2, -8.0, 1.05, 1.55 }, tail = { 3.45, 3.3, 9.9, 9.0, 1.15, 1.75 },
			bench = { 2.9 }, mirror = { layer = "trim", col = PLASTIC },
		})
		-- Sail and cover: one plane from the roof to the tailgate.
		local n = #base
		local e = V(3.02, 4.22, 9.62)
		K:layer("paint")
		q2(K, e, base[n], top[n], e + V(-0.35, 0.05, 0), SHOULDER)
		K:layer("trim")
		local r0, r1 = top[n], e + V(-0.35, 0.05, 0)
		q1(K, r1, r0, mir(r0), mir(r1), "#24262b")
		for i = 1, 9 do
			local a, b = r0:Lerp(r1, i / 10), r0:Lerp(r1, i / 10 + 0.012)
			a, b = a + V(-0.12, 0.03, 0), b + V(-0.12, 0.03, 0)
			q1(K, b, a, mir(a), mir(b), "#4a4d55")
		end
		-- One line of light, front and rear.
		face(K, s, -1, rect(-3.1, 3.1, 2.86, 3.0), WHITE, "neon", 0.08)
		face(K, s, -1, rect(-3.05, 3.05, 1.5, 2.3), "#24262b", "trim", 0.05)
		face(K, s, -1, rect(1.9, 2.7, 1.85, 2.0), WHITE, "neon", 0.1, true)
		face(K, s, 1, rect(-3.3, 3.3, 3.72, 3.88), TAIL, "neon", 0.08)
		stroke(K, s, { { -8.6, 2.0 }, { 9.5, 2.0 } }, 0.05, "#7d828b", "trim", 0.03)
		decal(K, s, { { -4.2, 0 }, { 4.2, 0 }, { 4.2, 0.7 }, { -4.2, 0.7 } }, PLASTIC, "trim", 0.05)
		K:layer("trim")
		hexa(K, { -2.0, 2.0, -0.62, -0.5, 6.34 }, { -2.0, 2.0, -0.62, -0.5, 6.44 }, BLACK, { skip = "b" })
	end

	-- Box ambulance: van nose, tall white module, red band, warning lights.
	function make.Ambulance(K)
		local s, base, top = car(K, {
			W = 7.5, L = 22, H = 9.2, wb = 13, r = 1.45, wheel = "WheelSteel", arch = 0.2, wellX = 1.95,
			tints = { "#f4f4f1" },
			top = 0.18, tuck = 0.2, lean = 0.06, flare = { out = 3.62, band = 0.26, lip = 0.12 },
			body = {
				{ -9.7, 2.85, 1.2, 2.4, 3.3, 3.7, 3.8, 2.2 },
				{ -9.0, 3.2, 1.05, 2.6, 3.7, 3.95, 4.05, 2.35 },
				{ -6.5, 3.36, 1.0, 2.7, 4.0, 4.3, 4.42, 2.5 },
				{ -5.6, 3.36, 1.0, 2.7, 4.1, 4.4, 4.52, 2.82 },
				{ -2.6, 3.36, 1.0, 2.7, 4.1, 4.3, 4.3, 2.86 },
				{ 6.5, 3.36, 1.0, 2.7, 4.1, 4.3, 4.3, 2.86 },
				{ 10.6, 3.36, 1.1, 2.7, 4.1, 4.3, 4.3, 2.86 },
			},
			open = { -5.5, -2.4 }, doors = { { -5.4, -2.7, handle = DARK } }, seatZ = -3.2, seatY = 2.3, seat = "#33353b", seatH = 2.2,
			cab = {
				base = { -5.7, -2.5 }, top = { { 2.45, 6.9, -3.9 }, { 2.5, 7.0, -2.5 } }, back = false, opaque = false,
				posts = { { 0.2, 0.2 } }, crown = 0.2, bevel = 0.3, floor = 1.5, floorX = 2.2, tubEnd = -2.5,
			},
			chin = { 3.25, 2.8, -9.95, -8.9, 0.85, 1.7, col = "#33353b" }, tail = { 3.5, 3.4, 11.2, 10.4, 1.0, 1.5 },
			plate = { front = 1.9, rear = 1.75 }, mirror = { up = 0.2, out = 0.45, layer = "trim", col = PLASTIC },
		})
		-- Module.
		K:layer("paint")
		hexa(K, { -3.72, 3.72, -2.55, 10.75, 2.3 }, { -3.72, 3.72, -2.55, 10.75, 8.7 }, SIDE, { top = TOP, front = SHOULDER, back = SHOULDER, skip = "b" })
		hexa(K, { -3.72, 3.72, -2.55, 10.75, 8.7 }, { -3.45, 3.45, -2.3, 10.5, 8.95 }, SHOULDER, { top = TOP, skip = "b" })
		K:layer("trim")
		both(function(k)
			hexa(K, { k * 3.74 - 0.02, k * 3.74 + 0.02, -2.5, 10.7, 4.3 }, { k * 3.74 - 0.02, k * 3.74 + 0.02, -2.5, 10.7, 5.3 }, "#c8231f", { skip = "tb" })
			hexa(K, { k * 3.74 - 0.02, k * 3.74 + 0.02, -2.5, 10.7, 3.95 }, { k * 3.74 - 0.02, k * 3.74 + 0.02, -2.5, 10.7, 4.12 }, "#1f4da0", { skip = "tb" })
			hexa(K, { k * 3.75 - 0.02, k * 3.75 + 0.02, 4.4, 4.46, 2.5 }, { k * 3.75 - 0.02, k * 3.75 + 0.02, 4.4, 4.46, 8.3 }, "#8d929a", { skip = "tb" })
			hexa(K, { k * 3.75 - 0.02, k * 3.75 + 0.02, 7.0, 7.06, 2.5 }, { k * 3.75 - 0.02, k * 3.75 + 0.02, 7.0, 7.06, 8.3 }, "#8d929a", { skip = "tb" })
			hexa(K, { k * 3.75 - 0.02, k * 3.75 + 0.02, 4.9, 6.6, 6.2 }, { k * 3.75 - 0.02, k * 3.75 + 0.02, 4.9, 6.6, 7.6 }, "#2a3d5c", { skip = "tb" })
			hexa(K, { k * 1.7 - 1.0, k * 1.7 + 1.0, 10.74, 10.8, 5.7 }, { k * 1.7 - 1.0, k * 1.7 + 1.0, 10.74, 10.8, 7.5 }, "#2a3d5c", { skip = "f" })
			hexa(K, { k * 3.35 - 0.2, k * 3.35 + 0.2, 10.74, 10.84, 2.6 }, { k * 3.35 - 0.2, k * 3.35 + 0.2, 10.74, 10.84, 3.5 }, TAIL, { skip = "f" })
		end)
		hexa(K, { -3.7, 3.7, 10.74, 10.78, 4.3 }, { -3.7, 3.7, 10.74, 10.78, 5.3 }, "#c8231f", { skip = "f" })
		hexa(K, { -0.04, 0.04, 10.76, 10.82, 2.5 }, { -0.04, 0.04, 10.76, 10.82, 8.2 }, "#8d929a", { skip = "f" })
		K:layer("neon")
		both(function(k)
			for _, x in { 1.2, 2.9 } do
				hexa(K, { k * x - 0.45, k * x + 0.45, -2.75, -2.55, 8.15 }, { k * x - 0.45, k * x + 0.45, -2.75, -2.55, 8.5 }, "#e02018", { skip = "k" })
				hexa(K, { k * x - 0.45, k * x + 0.45, 10.75, 10.92, 8.15 }, { k * x - 0.45, k * x + 0.45, 10.75, 10.92, 8.5 }, "#e02018", { skip = "f" })
			end
			for _, z in { -1.6, 9.8 } do
				hexa(K, { k * 3.8 - 0.1, k * 3.8 + 0.1, z - 0.45, z + 0.45, 8.0 }, { k * 3.8 - 0.1, k * 3.8 + 0.1, z - 0.45, z + 0.45, 8.35 }, "#e02018")
			end
		end)
		hexa(K, { -0.5, 0.5, -2.75, -2.55, 8.15 }, { -0.5, 0.5, -2.75, -2.55, 8.5 }, WHITE, { skip = "k" })
		K:sign("AMBULANCE", 3.8, 6.35, 1.2, 5.6, 1.1, "r", { ink = "#c8231f" })
		K:sign("AMBULANCE", -3.8, 6.35, 1.2, 5.6, 1.1, "l", { ink = "#c8231f" })
		K:sign("AMBULANCE", 0, 7.85, 10.84, 4.6, 0.6, "k", { ink = "#c8231f" })
		face(K, s, -1, rect(-1.5, 1.5, 2.45, 3.3), PLASTIC, "trim", 0.05)
		face(K, s, -1, rect(1.7, 2.62, 2.5, 3.2), WARM, "neon", 0.06, true)
		decal(K, s, { { -9.65, 2.05 }, { -9.1, 2.05 }, { -9.1, 2.8 }, { -9.65, 2.8 } }, AMBER, "trim", 0.05)
	end
end
