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
			W = 7.0, L = 17.4, H = 6.95, wb = 10.4, r = 1.48, wheel = "WheelSport", arch = 0.18, round = 0.1, smooth = 24,
			tints = { "#26282d", "#e9e7e2", "#4b5243", "#8d929a", "#5a1a22", "#2d4a78" },
			top = 0.1, tuck = 0.12, lean = 0.02, flare = { out = 3.5, band = 0.3, lip = 0.22 },
			body = {
				{ -8.0, 3.02, 1.35, 2.7, 3.6, 3.74, 3.8, 2.7, { 0.05, 0, 0, 0, 0, 0 } },
				{ -7.6, 3.1, 1.15, 2.75, 3.7, 3.82, 3.88, 2.72 },
				{ -5.2, 3.12, 1.1, 2.75, 3.78, 3.92, 4.0, 2.76 },
				{ -3.0, 3.14, 1.1, 2.75, 3.88, 4.02, 4.12, 2.92 },
				{ 1, 3.14, 1.1, 2.75, 3.88, 4.02, 4.02, 2.95 },
				{ 5.2, 3.14, 1.1, 2.75, 3.88, 4.02, 4.02, 2.95 },
				{ 7.7, 3.12, 1.2, 2.75, 3.88, 4.02, 4.02, 2.95 },
				{ 8.0, 3.06, 1.35, 2.72, 3.84, 4.0, 4.0, 2.92, { -0.05, 0, 0, 0, 0, 0 } },
			},
			open = { -2.75, 7.8 }, doors = { { -2.45, 1.0, handle = BLACK }, { 1.0, 3.6, handle = BLACK } }, seatY = 1.9, seat = "#8a5a36", seatH = 2.2,
			cab = {
				base = { -2.85, 1.0, 3.9, 7.85 }, top = { { 2.66, 6.56, -2.05 }, { 2.72, 6.72, 1.0 }, { 2.72, 6.72, 3.9 }, { 2.66, 6.6, 7.55 } },
				bow = 0.12, bowTop = 0.08, rearBow = 0.06, rearTop = 0.05, crown = 0.1, bulge = 0.02, floor = 1.2, floorX = 1.9,
				side = {
					H.soft({ { 0.1, 0.08 }, { 0.95, 0.08 }, { 0.95, 0.86 }, { 0.1, 0.86 } }, 0.06),
					H.soft({ { 1.06, 0.08 }, { 1.94, 0.08 }, { 1.94, 0.86 }, { 1.06, 0.86 } }, 0.06),
					H.soft({ { 2.08, 0.08 }, { 2.88, 0.08 }, { 2.88, 0.86 }, { 2.08, 0.86 } }, 0.06),
				},
				front = H.soft({ { -0.92, 0.07 }, { 0.92, 0.07 }, { 0.92, 0.9 }, { -0.92, 0.9 } }, 0.05),
				rear = H.soft({ { -0.82, 0.2 }, { 0.82, 0.2 }, { 0.82, 0.88 }, { -0.82, 0.88 } }, 0.08),
			},
			chin = { 3.35, 3.3, -8.5, -7.7, 1.0, 1.75, lean = 0.02 }, tail = { 3.3, 3.25, 8.4, 7.6, 1.0, 1.6, lean = 0.02 },
			bench = { 3.6 }, mirror = { up = 0.2, layer = "trim", col = PLASTIC }, bowFront = 0.08, bowRear = 0.05, bowReach = 0.8,
		})
		H.faceHole(K, s, -1, H.soft(rect(-1.45, 1.45, 2.36, 3.42), 0.06), { depth = 0.25, lip = 0.07, lipLayer = "trim", lipCol = PLASTIC })
		for i = 0, 2 do
			face(K, s, -1, rect(-1.4, 1.4, 2.5 + i * 0.32, 2.64 + i * 0.32), SILVER, "trim", -0.05)
		end
		face(K, s, -1, disc(0, 2.9, 0.34, 22), SILVER, "trim", -0.02)
		face(K, s, -1, disc(0, 2.9, 0.25, 20), "#33353b", "trim", -0.01)
		for _, k in { -1, 1 } do
			H.faceHole(K, s, -1, disc(k * 2.2, 2.92, 0.52, 22), { depth = 0.12, lip = 0.05, lipLayer = "trim", lipCol = "#8d929a", floor = "#5a5e66" })
			face(K, s, -1, disc(k * 2.2, 2.92, 0.43, 22), "#c9ced6", "trim", -0.07)
			face(K, s, -1, disc(k * 2.2, 2.92, 0.34, 20), WHITE, "neon", -0.05)
			face(K, s, -1, disc(k * 2.2, 2.92, 0.14, 14), "#8a9099", "trim", -0.03)
		end
		H.faceHole(K, s, -1, H.soft(rect(-1.7, 1.7, 1.86, 2.14), 0.1), { depth = 0.2 })
		K:layer("trim")
		both(function(k)
			hexa(K, { k * 2.8 - 0.2, k * 2.8 + 0.2, -7.3, -6.4, 3.74 }, { k * 2.8 - 0.15, k * 2.8 + 0.15, -7.2, -6.5, 4.02 }, AMBER, { skip = "b" })
			hexa(K, { k * 3.4 - 0.18, k * 3.4 + 0.18, -3.2, 3.2, 1.0 }, { k * 3.4 - 0.18, k * 3.4 + 0.18, -3.2, 3.2, 1.2 }, GREY)
			-- Rain rails and hinges, exposed as on the real thing.
			hexa(K, { k * 2.74 - 0.05, k * 2.74 + 0.05, -1.9, 7.5, 6.56 }, { k * 2.74 - 0.05, k * 2.74 + 0.05, -1.9, 7.5, 6.64 }, DARK)
			for _, z in { -2.55, 0.92 } do
				for _, y in { 2.3, 3.4 } do
					hexa(K, { k * 3.16 - 0.05, k * 3.16 + 0.05, z - 0.12, z + 0.05, y }, { k * 3.16 - 0.05, k * 3.16 + 0.05, z - 0.12, z + 0.05, y + 0.2 }, DARK)
				end
			end
		end)
		-- Rub strip, square panel joints.
		for _, z in { { -3.45, 3.45 }, { 7.0, 7.7 } } do
			decal(K, s, { { z[1], 1.75 }, { z[2], 1.75 }, { z[2], 1.95 }, { z[1], 1.95 } }, PLASTIC, "trim", 0.05)
		end
		H.faceHole(K, s, 1, H.soft(rect(2.35, 2.98, 1.72, 2.42), 0.08), { depth = 0.05, lip = 0.03, floor = "#5a0d0c" }, true)
		face(K, s, 1, rect(2.44, 2.89, 1.96, 2.34), TAIL, "neon", -0.02, true)
		face(K, s, 1, rect(2.44, 2.89, 1.8, 1.92), "#e9e6da", "trim", -0.02, true)
		-- Spare wheel cover.
		K:layer("trim")
		H.lamp(K, 0.3, 3.35, 8.62, 1.25, 14, 1, 0.65, "#c3c7ce", "#2a2b30")
		H.lamp(K, 0.3, 3.35, 8.65, 0.95, 14, 1, 0.05, "#8d929a")
		H.lamp(K, 0.3, 3.35, 8.68, 0.3, 14, 1, 0.05, SILVER)
		stroke(K, s, { { -7.5, 4.02 }, { -2.9, 4.02 } }, 0.05, "#3a3b40", "trim", 0.012)
	end

	-- Open-air trail car: seven slots, round eyes, black flares standing off the body, spare on the back.
	function make.HaldenRidge(K)
		local s = car(K, {
			W = 6.8, L = 15.5, H = 6.6, wb = 9.25, r = 1.6, wheel = "WheelTruck", arch = 0.22, wellX = 1.7, round = 0.12, smooth = 26,
			tints = { "#d9761a", "#3f6b3a", "#b01f24", "#e6c31e", "#26282d", "#e9e7e2", "#c2a878" },
			top = 0.08, tuck = 0.08, lean = 0.02, flare = { out = 3.45, band = 0.34, lip = 0.28, layer = "trim", cols = BLACKARCH },
			body = {
				{ -6.95, 2.45, 1.6, 2.6, 3.55, 3.76, 3.82, 1.95, { 0, 0, 0, 0, 0.05, 0.05 } },
				{ -4.62, 2.65, 1.3, 2.7, 3.76, 3.96, 4.04, 2.15 },
				{ -2.7, 2.8, 1.25, 2.7, 3.84, 4.02, 4.12, 2.66 },
				{ 1, 2.84, 1.25, 2.7, 3.84, 3.98, 3.98, 2.7 },
				{ 4.62, 2.84, 1.25, 2.7, 3.84, 3.98, 3.98, 2.7 },
				{ 6.6, 2.8, 1.45, 2.7, 3.84, 3.98, 3.98, 2.68 },
			},
			open = { -2.5, 6.4 }, doors = { { -2.2, 1.2, handle = BLACK } }, seatY = 1.9, seat = "#33353b", seatH = 2.2,
			cab = {
				base = { -2.6, 1.2, 6.45 }, top = { { 2.44, 6.16, -1.75 }, { 2.52, 6.32, 1.2 }, { 2.48, 6.22, 6.15 } },
				bow = 0.1, bowTop = 0.08, rearBow = 0.06, rearTop = 0.05, crown = 0.08, bulge = 0.02, floor = 1.3, floorX = 1.7,
				side = {
					H.soft({ { 0.12, 0.08 }, { 0.93, 0.08 }, { 0.93, 0.85 }, { 0.12, 0.85 } }, 0.06),
					H.soft({ { 1.1, 0.08 }, { 1.9, 0.08 }, { 1.9, 0.85 }, { 1.1, 0.85 } }, 0.06),
				},
				sideStyle = function()
					return "#232428"
				end,
				roofStyle = function()
					return "#232428"
				end,
				rearStyle = function()
					return "#232428"
				end,
				front = H.soft({ { -0.9, 0.07 }, { 0.9, 0.07 }, { 0.9, 0.9 }, { -0.9, 0.9 } }, 0.05),
				rear = H.soft({ { -0.82, 0.12 }, { 0.82, 0.12 }, { 0.82, 0.88 }, { -0.82, 0.88 } }, 0.08),
			},
			chin = { 2.9, 2.6, -7.85, -6.9, 1.35, 1.85, lean = 0.02 }, tail = { 2.8, 2.7, 7.2, 6.5, 1.25, 1.75, lean = 0.02 },
			bench = { 3.7 }, mirror = { up = 0.2, layer = "trim", col = PLASTIC }, bowFront = 0.05, bowRear = 0.02, bowReach = 0.6,
		})
		for i = -3, 3 do
			H.faceHole(K, s, -1, H.soft(rect(i * 0.34 - 0.095, i * 0.34 + 0.095, 2.3, 3.38), 0.3, 5), { depth = 0.2, lip = 0.03 })
		end
		for _, k in { -1, 1 } do
			H.faceHole(K, s, -1, disc(k * 1.8, 2.98, 0.48, 22), { depth = 0.1, lip = 0.05, lipLayer = "trim", lipCol = "#5a5d64", floor = "#5a5e66" })
			face(K, s, -1, disc(k * 1.8, 2.98, 0.42, 22), "#c9ced6", "trim", -0.06)
			face(K, s, -1, disc(k * 1.8, 2.98, 0.34, 20), WARM, "neon", -0.04)
			face(K, s, -1, disc(k * 1.8, 2.98, 0.13, 14), "#8a9099", "trim", -0.02)
		end
		both(function(k)
			K:layer("trim")
			hexa(K, { k * 2.95 - 0.35, k * 2.95 + 0.35, -6.42, -6.3, 2.75 }, { k * 2.95 - 0.3, k * 2.95 + 0.3, -6.42, -6.3, 3.0 }, AMBER)
			for _, z in { -2.3, 1.3 } do
				for _, y in { 2.0, 3.3 } do -- outside hinges
					hexa(K, { k * 2.88 - 0.05, k * 2.88 + 0.08, z - 0.14, z + 0.1, y }, { k * 2.88 - 0.05, k * 2.88 + 0.08, z - 0.14, z + 0.1, y + 0.18 }, DARK)
				end
			end
			hexa(K, { k * 3.1 - 0.2, k * 3.1 + 0.2, -2.7, 2.7, 1.1 }, { k * 3.1 - 0.2, k * 3.1 + 0.2, -2.7, 2.7, 1.3 }, GREY)
			-- Bonnet latches, tow hooks.
			hexa(K, { k * 2.36 - 0.06, k * 2.36 + 0.08, -6.3, -5.9, 3.7 }, { k * 2.36 - 0.06, k * 2.36 + 0.08, -6.3, -5.9, 3.95 }, DARK)
			hexa(K, { k * 1.5 - 0.09, k * 1.5 + 0.09, -8.15, -7.8, 1.5 }, { k * 1.5 - 0.09, k * 1.5 + 0.09, -8.15, -7.8, 1.7 }, "#b01f24")
		end)
		H.hole(K, s, { { -3.0, 2.4 }, { -2.75, 2.4 }, { -2.75, 2.85 }, { -3.0, 2.85 } }, { depth = 0.1 })
		H.faceHole(K, s, 1, H.soft(rect(2.18, 2.74, 2.5, 3.4), 0.1), { depth = 0.05, lip = 0.04, lipLayer = "trim", lipCol = PLASTIC, floor = "#5a0d0c" }, true)
		face(K, s, 1, rect(2.26, 2.66, 2.84, 3.32), TAIL, "neon", -0.02, true)
		face(K, s, 1, rect(2.26, 2.66, 2.58, 2.8), "#e9e6da", "trim", -0.02, true)
		-- Light bar and spare.
		K:layer("trim")
		hexa(K, { -1.9, 1.9, -1.75, -1.45, 6.3 }, { -1.9, 1.9, -1.75, -1.45, 6.6 }, DARK, { skip = "b" })
		K:layer("neon")
		for i = -2, 2 do
			hexa(K, { i * 0.72 - 0.28, i * 0.72 + 0.28, -1.8, -1.74, 6.36 }, { i * 0.72 - 0.28, i * 0.72 + 0.28, -1.8, -1.74, 6.54 }, WHITE, { skip = "k" })
		end
		K:layer("trim")
		H.lamp(K, 0, 3.4, 7.6, 1.45, 14, 1, 0.85, "#1b1c20", "#141518")
		H.lamp(K, 0, 3.4, 7.63, 0.85, 12, 1, 0.05, "#8a9099")
		H.lamp(K, 0, 3.4, 7.66, 0.3, 12, 1, 0.05, "#33353b")
	end

	-- Full-size luxury SUV: chrome gate of a grille, blade lamps front and back, windows like a boardroom.
	function make.HaldenBaron(K)
		local s, _, _, gh = car(K, {
			W = 7.4, L = 19.2, H = 6.8, wb = 11.1, r = 1.54, wheel = "WheelDisc", arch = 0.15, round = 0.16, smooth = 28,
			tints = { "#17181c", "#e9e7e2", "#8d929a", "#3a1a20", "#20304a" },
			top = 0.16, tuck = 0.18, lean = 0.06, flare = { out = 3.68, band = 0.16, lip = 0.06 },
			body = {
				{ -8.95, 3.15, 0.95, 2.4, 3.4, 3.72, 3.82, 2.6 },
				{ -8.3, 3.42, 0.85, 2.55, 3.68, 3.86, 3.96, 2.65 },
				{ -5.55, 3.58, 0.8, 2.65, 3.84, 4.0, 4.1, 2.78 },
				{ -3.2, 3.56, 0.8, 2.65, 3.94, 4.1, 4.22, 2.98 },
				{ 1, 3.54, 0.8, 2.65, 3.96, 4.12, 4.12, 3.0 },
				{ 5.55, 3.58, 0.82, 2.68, 3.98, 4.14, 4.14, 3.0 },
				{ 9.0, 3.44, 0.95, 2.68, 3.98, 4.14, 4.14, 2.92 },
				{ 9.6, 3.24, 1.15, 2.6, 3.92, 4.1, 4.1, 2.84 },
			},
			open = { -2.7, 9.1 }, doors = { { -2.4, 1.25, handle = CHROME }, { 1.25, 4.1, handle = CHROME } }, seatY = 1.8, seat = "#cbb793", seatH = 2.2,
			cab = {
				base = { -2.75, 1.25, 4.6, 9.2 }, top = { { 2.5, 6.32, -1.25 }, { 2.62, 6.56, 1.25 }, { 2.6, 6.52, 4.6 }, { 2.46, 6.34, 8.6 } },
				bow = 0.35, bowTop = 0.2, rearBow = 0.2, rearTop = 0.15, crown = 0.12, bulge = 0.04, floor = 1.0, floorX = 2.0,
				side = {
					H.soft({ { 0.1, 0.07 }, { 0.96, 0.07 }, { 0.96, 0.87 }, { 0.1, 0.86 } }, 0.06),
					H.soft({ { 1.04, 0.07 }, { 1.95, 0.07 }, { 1.95, 0.87 }, { 1.04, 0.87 } }, 0.05),
					H.soft({ { 2.05, 0.07 }, { 2.82, 0.08 }, { 2.78, 0.85 }, { 2.05, 0.87 } }, 0.06),
				},
				sideStyle = function(t, v)
					return if (t > 0.92 and t < 1.08 or t > 1.9 and t < 2.1) and v > 0.03 and v < 0.89 then "#1b1c20" else nil
				end,
				rear = H.soft({ { -0.84, 0.1 }, { 0.84, 0.1 }, { 0.84, 0.88 }, { -0.84, 0.88 } }, 0.08),
				roofGlass = { H.soft({ { 0.2, -0.6 }, { 1.0, -0.6 }, { 1.0, 0.6 }, { 0.2, 0.6 } }, 0.08) },
			},
			chin = { 3.4, 3.05, -9.05, -8.0, 0.65, 0.9 }, tail = { 3.35, 3.1, 9.6, 8.8, 0.85, 1.3 },
			plate = { rear = 2.2 }, bench = { 3.9, 7.2 }, bowFront = 0.4, bowRear = 0.2, bowReach = 1.6,
		})
		local gate = H.soft({ { -1.72, 1.72 }, { 1.72, 1.72 }, { 1.95, 3.0 }, { 1.72, 3.46 }, { -1.72, 3.46 }, { -1.95, 3.0 } }, 0.06)
		H.faceHole(K, s, -1, gate, { depth = 0.25, lip = 0.1, lipLayer = "trim", lipCol = CHROME })
		for i = 0, 5 do
			face(K, s, -1, rect(-1.72, 1.72, 1.86 + i * 0.25, 1.93 + i * 0.25), CHROME, "trim", -0.07)
		end
		for i = -4, 4 do
			face(K, s, -1, rect(i * 0.36 - 0.02, i * 0.36 + 0.02, 1.8, 3.36), "#9a9da4", "trim", -0.09)
		end
		H.faceHole(K, s, -1, H.soft({ { 2.05, 2.8 }, { 3.02, 2.8 }, { 2.98, 3.32 }, { 1.98, 3.32 } }, 0.08), { depth = 0.12, lip = 0.03, wall = "#5a5e66", floor = "#1b1c20" }, true)
		face(K, s, -1, rect(2.15, 2.4, 2.92, 3.2), WHITE, "neon", -0.06, true)
		face(K, s, -1, rect(2.48, 2.72, 2.92, 3.2), "#aeb4bd", "trim", -0.06, true)
		H.faceHole(K, s, -1, rect(2.72, 2.94, 1.4, 2.72), { depth = 0.08, lip = 0.03, floor = "#1b1c20" }, true)
		face(K, s, -1, rect(2.77, 2.89, 1.46, 3.24), WHITE, "neon", 0.02, true)
		H.faceHole(K, s, -1, H.soft(rect(-1.8, 1.8, 1.0, 1.48), 0.08), { depth = 0.3 })
		stroke(K, s, { { -4.0, 0.35 }, { 4.0, 0.35 } }, 0.12, CHROME, "trim", 0.02)
		stroke(K, s, { { -2.5, 3.98 }, { 8.8, 3.98 } }, 0.07, CHROME, "trim", 0.02)
		stroke(K, s, { { -3.8, 2.6 }, { 8.6, 2.65 } }, 0.035, "#4a4d54", "trim", 0.012)
		decal(K, s, { { -3.55, 2.2 }, { -3.2, 2.2 }, { -3.2, 2.7 }, { -3.45, 2.7 } }, CHROME, "trim", 0.02)
		-- Blade tail lamps, all the way up the pillar.
		H.faceHole(K, s, 1, rect(2.84, 3.16, 1.85, 3.9), { depth = 0.05, lip = 0.03, floor = "#5a0d0c" }, true)
		face(K, s, 1, rect(2.93, 3.07, 1.95, 3.8), TAIL, "neon", -0.02, true)
		if gh then
			local top = {}
			for i = 0, 8 do
				top[i] = gh.rear(0.93, i / 8 * 0.92)
			end
			K:layer("neon")
			for i = 0, 7 do
				local a, b = top[i], top[i + 1]
				hexa(K, { a.X - 0.07, a.X + 0.07, a.Z - 0.02, a.Z + 0.05, a.Y }, { b.X - 0.07, b.X + 0.07, b.Z - 0.02, b.Z + 0.05, b.Y }, TAIL, { both = true, skip = "tb" })
			end
		end
		face(K, s, 1, rect(-1.5, 1.5, 2.9, 2.99), CHROME, "trim", 0.02)
		for _, k in { -1, 1 } do
			H.faceHole(K, s, 1, H.soft(rect(k * 2.1 - 0.5, k * 2.1 + 0.5, 1.4, 1.62), 0.25), { depth = 0.25, lip = 0.06, lipLayer = "trim", lipCol = CHROME })
		end
		K:layer("trim")
		both(function(k)
			hexa(K, { k * 2.2 - 0.06, k * 2.2 + 0.06, -0.2, 7.8, 6.64 }, { k * 2.2 - 0.06, k * 2.2 + 0.06, 0, 7.6, 6.82 }, CHROME)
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
			W = 7.6, L = 20.2, H = 6.7, wb = 13, r = 1.66, wheel = "WheelTruck", arch = 0.24, round = 0.16, smooth = 28,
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
			open = { -3.9, 9.6 }, doors = { { -3.6, 0.2, handle = BLACK }, { 0.2, 3.3, handle = BLACK } }, bowFront = 0.4, bowRear = 0.02, bowReach = 1.6, seatY = 1.95, seat = "#33353b", seatH = 2.2, seatZ = -1.0,
			cab = {
				base = { -4.0, 0.2, 3.6 }, top = { { 2.46, 6.2, -2.3 }, { 2.58, 6.46, 0.2 }, { 2.5, 6.3, 3.2 } },
				bow = 0.35, bowTop = 0.2, rearBow = 0.05, rearTop = 0.05, crown = 0.12, bulge = 0.04, floor = 1.35, floorX = 2.0,
				side = {
					H.soft({ { 0.1, 0.07 }, { 0.95, 0.07 }, { 0.95, 0.86 }, { 0.1, 0.85 } }, 0.06),
					H.soft({ { 1.05, 0.07 }, { 1.86, 0.07 }, { 1.84, 0.85 }, { 1.05, 0.86 } }, 0.06),
				},
				rear = H.soft({ { -0.8, 0.14 }, { 0.8, 0.14 }, { 0.8, 0.86 }, { -0.8, 0.86 } }, 0.08),
			},
			chin = { 3.4, 3.0, -10.1, -9.0, 0.95, 1.7 }, tail = { 3.35, 3.2, 10.3, 9.6, 1.15, 1.7, col = "#2a2b30" },
			plate = {}, bench = { 2.6 }, mirror = { up = 0.2, out = 0.3, layer = "trim", col = PLASTIC },
		})
		bed(K, 2.86, 2.6, 4.18, 3.75, 9.62)
		for _, y in { { 2.12, 2.68 }, { 3.02, 3.62 } } do
			H.faceHole(K, s, -1, H.soft(rect(-1.92, 1.92, y[1], y[2]), 0.05), { depth = 0.3, lip = 0.05, lipLayer = "trim", lipCol = PLASTIC })
			for i = 1, 3 do
				face(K, s, -1, rect(-1.88, 1.88, y[1] + i * 0.14, y[1] + i * 0.14 + 0.03), "#3a3c42", "trim", -0.14)
			end
		end
		face(K, s, -1, rect(-1.95, 1.95, 2.7, 3.0), PLASTIC, "trim", 0.02)
		H.faceHole(K, s, -1, H.soft(rect(-1.6, 1.6, 1.72, 1.96), 0.08), { depth = 0.2 })
		for i = 0, 2 do
			face(K, s, -1, rect(-0.62 + i * 0.52, -0.42 + i * 0.52, 3.46, 3.55), AMBER, "neon", -0.03)
		end
		H.faceHole(K, s, -1, H.soft({ { 2.05, 2.55 }, { 2.98, 2.6 }, { 2.92, 3.58 }, { 2.05, 3.58 } }, 0.06), { depth = 0.12, lip = 0.03, wall = "#3a3d44", floor = "#1b1c20" }, true)
		faceLine(K, s, -1, { { 2.85, 3.45 }, { 2.15, 3.45 }, { 2.15, 2.68 }, { 2.85, 2.68 } }, 0.09, WHITE, "neon", -0.05, true)
		face(K, s, -1, rect(2.35, 2.8, 2.92, 3.2), WHITE, "neon", -0.05, true)
		K:layer("paint")
		hexa(K, { -1.15, 1.15, -8.2, -5.4, 4.1 }, { -0.9, 0.9, -7.7, -5.6, 4.46 }, SHOULDER, { skip = "b", top = TOP })
		K:layer("trim")
		hexa(K, { -1.1, 1.1, -8.22, -8.1, 4.12 }, { -0.86, 0.86, -7.74, -7.6, 4.42 }, BLACK, { skip = "btkrl" })
		H.hole(K, s, { { -4.5, 2.2 }, { -4.05, 2.15 }, { -4.0, 2.75 }, { -4.4, 2.85 } }, { depth = 0.15, lip = 0.05, lipLayer = "trim", lipCol = PLASTIC })
		-- Bed graphics, running boards.
		decal(K, s, { { 3.8, 2.75 }, { 4.6, 2.75 }, { 5.0, 2.95 }, { 3.8, 2.95 } }, PLASTIC, "trim", 0.05)
		decal(K, s, { { 8.4, 1.4 }, { 9.5, 2.0 }, { 9.5, 2.9 }, { 8.7, 2.9 } }, PLASTIC, "trim", 0.05)
		both(function(k)
			hexa(K, { k * 3.45 - 0.25, k * 3.45 + 0.25, -4.3, 4.2, 1.05 }, { k * 3.45 - 0.25, k * 3.45 + 0.25, -4.3, 4.2, 1.28 }, DARK, { top = GREY })
		end)
		H.faceHole(K, s, 1, rect(2.55, 3.16, 2.72, 3.95), { depth = 0.06, lip = 0.03, floor = "#5a0d0c" }, true)
		faceLine(K, s, 1, { { 2.65, 2.85 }, { 2.65, 3.85 }, { 3.04, 3.85 }, { 3.04, 2.85 }, { 2.65, 2.85 } }, 0.09, TAIL, "neon", -0.02, true)
		face(K, s, 1, rect(-2.2, 2.2, 2.95, 3.6), PLASTIC, "trim", 0.05)
		pipes(K, { 2.2 }, 1.05, 10.3, 0.26, "#3c3f46")
	end

	-- Folded steel: one peak, flat planes, a light bar from side to side.
	function make.VoltraSlab(K)
		local s, base, top = car(K, {
			W = 7.6, L = 19.6, H = 6.5, wb = 12.6, r = 1.66, wheel = "WheelDisc", arch = 0.24, round = 0.02, smooth = 14, bowFront = 0.25, bowRear = 0.02,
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
		face(K, s, -1, rect(-3.1, 3.1, 2.88, 2.98), WHITE, "neon", 0.02)
		H.faceHole(K, s, -1, { { -3.0, 1.55 }, { 3.0, 1.55 }, { 2.8, 2.3 }, { -2.8, 2.3 } }, { depth = 0.25, lip = 0.05, lipLayer = "trim", lipCol = "#24262b" })
		face(K, s, -1, rect(1.9, 2.65, 1.88, 2.02), WHITE, "neon", -0.1, true)
		face(K, s, 1, rect(-3.3, 3.3, 3.74, 3.85), TAIL, "neon", 0.02)
		stroke(K, s, { { -8.6, 2.0 }, { 9.5, 2.0 } }, 0.05, "#7d828b", "trim", 0.03)
		decal(K, s, { { -4.2, 0 }, { 4.2, 0 }, { 4.2, 0.7 }, { -4.2, 0.7 } }, PLASTIC, "trim", 0.05)
		K:layer("trim")
		hexa(K, { -2.0, 2.0, -0.62, -0.5, 6.34 }, { -2.0, 2.0, -0.62, -0.5, 6.44 }, BLACK, { skip = "b" })
	end

	-- Box ambulance: van nose, tall white module, red band, warning lights.
	function make.Ambulance(K)
		local s, base, top = car(K, {
			W = 7.5, L = 22, H = 9.2, wb = 13, r = 1.5, wheel = "WheelSteel", arch = 0.18, wellX = 1.95, round = 0.2, smooth = 30, bowFront = 0.4, bowRear = 0,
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
		H.faceHole(K, s, -1, H.soft(rect(-1.45, 1.45, 2.45, 3.3), 0.06), { depth = 0.25, lip = 0.07, lipLayer = "trim", lipCol = CHROME })
		for i = 0, 4 do
			face(K, s, -1, rect(-1.42, 1.42, 2.56 + i * 0.15, 2.6 + i * 0.15), "#8a8d93", "trim", -0.08)
		end
		H.faceHole(K, s, -1, H.soft(rect(1.7, 2.68, 2.5, 3.24), 0.08), { depth = 0.12, lip = 0.03, wall = "#c3c7ce", floor = "#8a9099" }, true)
		face(K, s, -1, H.soft(rect(1.8, 2.58, 2.6, 3.14), 0.15), WARM, "neon", -0.06, true)
		decal(K, s, { { -9.65, 2.05 }, { -9.1, 2.05 }, { -9.1, 2.8 }, { -9.65, 2.8 } }, AMBER, "trim", 0.05)
	end
end
