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

	-- V12 wedge of the 2010s: arrow nose, Y lamps, hexagon vents, slatted engine cover.
	function make.CorsoVento(K)
		local s = car(K, {
			W = 7.25, L = 17.1, H = 4.25, wb = 9.64, r = 1.22, wheel = "WheelY",
			tints = { "#e8641c", "#f2c014", "#7bc62d", "#d4262a", "#e9e7e2", "#26282d", "#2a63c8" },
			body = {
				{ -8.6, 2.3, 0.5, 1.0, 1.28, 1.4, 1.5, 1.5 },
				{ -7.7, 3.2, 0.42, 1.2, 1.75, 1.85, 1.9, 1.9 },
				{ -6.4, 3.45, 0.42, 1.6, 2.5, 2.3, 2.25, 2.1 },
				{ -4.82, 3.55, 0.42, 1.95, 2.92, 2.66, 2.58, 2.25 },
				{ -3.5, 3.4, 0.42, 1.85, 2.84, 2.78, 2.84, 2.45 },
				{ 0.4, 3.22, 0.42, 1.7, 2.84, 2.95, 2.95, 2.45 },
				{ 2.2, 3.5, 0.42, 1.95, 3.05, 3.14, 3.14, 2.3 },
				{ 4.82, 3.58, 0.5, 2.15, 3.22, 3.32, 3.32, 2.2 },
				{ 7.2, 3.42, 0.8, 2.15, 3.1, 3.24, 3.24, 2.1 },
				{ 8.3, 3.1, 1.15, 2.15, 2.8, 3.0, 3.02, 1.9 },
			},
			open = { -3.4, 6.0 }, doors = { { -3.0, 0.9, rake = 0.2 } }, seatY = 0.7, skirt = CARBON,
			cab = {
				base = { -3.6, 0.95, 6.1 }, top = { { 1.72, 4.02, -0.95 }, { 1.78, 4.08, 0.45 }, { 1.4, 3.9, 1.6 } },
				posts = { { 0.18, 0.16 }, { solid = true } }, back = { 0.35, 0.3, 0.12 }, tubEnd = 1.3, floor = 0.5,
			},
			chin = { 3.2, 2.35, -8.75, -7.4, 0.3, 0.5 }, tail = { 3.1, 2.7, 8.45, 7.4, 0.6, 1.15 }, mirror = { out = 0.2, up = 0.3 },
			plate = { rear = 1.5 },
		})
		-- Nose: two big angled intakes either side of a painted arrow.
		face(K, s, -1, { { 0.45, 0.58 }, { 2.0, 0.58 }, { 2.2, 0.95 }, { 0.95, 1.18 } }, BLACK, "trim", 0.04, true)
		decal(K, s, { { -8.5, 0.15 }, { -7.9, 0.15 }, { -7.9, 1.6 }, { -8.5, 1.75 } }, BLACK, "trim", 0.04)
		stroke(K, s, { { -8.45, 1.1 }, { -7.92, 1.2 } }, 0.1, GREY, "trim", 0.08)
		-- Y lamps.
		decal(K, s, { { -8.05, 2.75 }, { -6.55, 2.35 }, { -6.35, 3.0 }, { -7.6, 3.9 } }, BLACK, "trim", 0.04)
		stroke(K, s, { { -7.85, 2.95 }, { -7.2, 2.9 } }, 0.13, WHITE, "neon", 0.09)
		stroke(K, s, { { -7.2, 2.9 }, { -6.6, 2.62 } }, 0.11, WHITE, "neon", 0.09)
		stroke(K, s, { { -7.2, 2.9 }, { -6.85, 3.35 } }, 0.11, WHITE, "neon", 0.09)
		-- Creases of the bonnet.
		stroke(K, s, { { -8.2, 4.5 }, { -5, 4.05 }, { -3.7, 4.0 } }, 0.06, "#3a3b40", "trim", 0.03)
		-- Side: blade and the huge intake ahead of the rear wheel.
		decal(K, s, { { 1.3, 0.95 }, { 3.1, 0.95 }, { 3.0, 2.0 }, { 2.3, 2.6 }, { 1.7, 1.95 } }, BLACK, "trim", 0.05)
		decal(K, s, { { 1.2, 3.05 }, { 3.6, 3.15 }, { 3.3, 3.9 }, { 1.9, 3.9 } }, BLACK, "trim", 0.05)
		-- Tail.
		face(K, s, 1, { { 0, 2.0 }, { 2.85, 2.0 }, { 2.75, 2.72 }, { 0, 2.78 } }, BLACK, "trim", 0.05, true)
		faceLine(K, s, 1, { { 1.0, 2.5 }, { 1.7, 2.5 }, { 2.55, 2.62 } }, 0.11, TAIL, "neon", 0.1, true)
		faceLine(K, s, 1, { { 1.7, 2.5 }, { 2.4, 2.2 } }, 0.11, TAIL, "neon", 0.1, true)
		face(K, s, 1, { { 0.95, 1.2 }, { 2.7, 1.25 }, { 2.75, 1.85 }, { 0.95, 1.95 } }, BLACK, "trim", 0.05, true)
		fins(K, { 0.7, 1.4, 2.1 }, 0.55, 1.2, 7.6, 8.75)
		pipes(K, { 0.3 }, 1.15, 8.75, 0.27)
		slats(K, 5, 5.7, 3.32, 1.75, 2.0, 3.86, 1.2)
		wing(K, 2.75, 3.72, 7.9, 0.95, { legs = { 1.5 }, foot = 3.0, layer = "trim", col = CARBON, topCol = GREY })
	end

	-- Mid-engined V8 berlinetta: soft wings, long narrow lamps, hollow behind the door, four round lamps.
	function make.VarroStrada(K)
		local s = car(K, {
			W = 7.05, L = 16.5, H = 4.3, wb = 9.46, r = 1.22, wheel = "WheelY",
			tints = { "#c8141a", "#c8141a", "#f0c418", "#e9e7e2", "#25282e", "#1f4da0" },
			body = {
				{ -8.35, 2.35, 0.5, 1.15, 1.55, 1.72, 1.8, 1.5 },
				{ -7.5, 3.1, 0.42, 1.35, 2.05, 2.1, 2.08, 1.85 },
				{ -6.2, 3.38, 0.42, 1.75, 2.78, 2.5, 2.35, 2.0 },
				{ -4.73, 3.46, 0.42, 2.0, 3.06, 2.74, 2.6, 2.15 },
				{ -3.3, 3.3, 0.42, 1.9, 2.9, 2.84, 2.86, 2.4 },
				{ 0.6, 3.12, 0.42, 1.8, 2.86, 2.96, 2.96, 2.42 },
				{ 2.6, 3.4, 0.42, 2.0, 3.12, 3.18, 3.18, 2.25 },
				{ 4.73, 3.5, 0.5, 2.2, 3.34, 3.3, 3.3, 2.1 },
				{ 6.9, 3.38, 0.72, 2.2, 3.2, 3.22, 3.22, 2.0 },
				{ 8.05, 2.95, 0.95, 2.1, 2.95, 3.12, 3.14, 1.9 },
			},
			open = { -3.2, 6.1 }, doors = { { -2.9, 1.1, rake = 0.2 } }, seatY = 0.75, seat = "#b9a382", skirt = CARBON, skirtU = 0.45,
			cab = {
				base = { -3.4, 1.15, 6.2 }, top = { { 1.72, 4.08, -1.05 }, { 1.78, 4.15, 0.5 }, { 1.5, 3.98, 1.9 } },
				posts = { { 0.16, 0.14 }, { solid = true } }, back = { 0.3, 0.32, 0.14 }, tubEnd = 1.4, floor = 0.5,
			},
			chin = { 3.05, 2.35, -8.45, -7.2, 0.3, 0.5 }, tail = { 3.0, 2.5, 8.2, 7.2, 0.5, 1.0 },
			plate = { rear = 1.75 }, mirror = { out = 0.2, up = 0.28 },
		})
		-- Wide mouth with a body-colour splitter in the middle.
		face(K, s, -1, { { 0.35, 0.6 }, { 2.1, 0.6 }, { 2.2, 1.2 }, { 0.75, 1.32 } }, BLACK, "trim", 0.04, true)
		decal(K, s, { { -8.3, 0.2 }, { -7.75, 0.2 }, { -7.75, 1.7 }, { -8.3, 1.9 } }, BLACK, "trim", 0.04)
		-- Lamps running up the wing.
		decal(K, s, { { -7.85, 2.7 }, { -7.45, 2.3 }, { -5.7, 2.72 }, { -5.4, 3.02 }, { -7.4, 3.5 } }, BLACK, "trim", 0.04)
		stroke(K, s, { { -7.65, 2.68 }, { -7.2, 2.52 }, { -5.75, 2.88 } }, 0.1, WHITE, "neon", 0.09)
		decal(K, s, { { -7.3, 2.8 }, { -6.85, 2.75 }, { -6.8, 3.05 }, { -7.25, 3.15 } }, WHITE, "neon", 0.08)
		-- S-duct slot in the bonnet.
		decal(K, s, { { -7.35, 4.35 }, { -6.95, 4.25 }, { -6.95, 5 }, { -7.35, 5 } }, BLACK, "trim", 0.04)
		-- Scalloped intake behind the door, with a blade across it.
		decal(K, s, { { 1.35, 1.7 }, { 2.95, 1.5 }, { 3.15, 2.3 }, { 2.9, 2.95 }, { 1.9, 2.8 } }, BLACK, "trim", 0.05)
		stroke(K, s, { { 1.45, 2.05 }, { 3.05, 2.2 } }, 0.16, H.SIDE, "paint", 0.1)
		stroke(K, s, { { -2.8, 1.35 }, { 1.5, 1.75 } }, 0.07, "#50282a", "trim", 0.03)
		-- Tail: four round lamps in a body-colour panel, mesh below.
		face(K, s, 1, { { 0, 1.0 }, { 2.6, 1.05 }, { 2.75, 1.65 }, { 1.0, 1.7 }, { 0, 1.7 } }, BLACK, "trim", 0.05, true)
		both(function(k)
			for _, x in { 1.55, 2.3 } do
				H.roundLamp(K, k * x, 2.55, 8.2, 0.3, 1, TAIL, SILVER)
			end
		end)
		face(K, s, 1, rect(-1.1, 1.1, 2.4, 2.75), BLACK, "trim", 0.05)
		fins(K, { 0, 0.5, 1.0, 1.5 }, 0.42, 1.0, 7.4, 8.4)
		pipes(K, { 1.95 }, 1.3, 8.35, 0.27)
		slats(K, 3, 5.2, 3.38, 1.55, 2.9, 3.78, 1.3, "#222328")
		K:layer("paint")
		hexa(K, { -2.6, 2.6, 7.3, 8.05, 3.1 }, { -2.5, 2.5, 7.9, 8.25, 3.42 }, H.SHOULDER, { skip = "b", back = BLACK, top = H.TOP })
	end

	-- The 1980s turbo racer for the road: flat wedge, slots everywhere, square-set tail with a full-width hoop wing.
	function make.VarroQuaranta(K)
		local s = car(K, {
			W = 7.05, L = 15.9, H = 4.25, wb = 8.75, r = 1.2, wheel = "WheelStar",
			tints = { "#cf1a1a", "#cf1a1a", "#f0c418", "#1d1f24", "#e9e7e2" },
			body = {
				{ -8.0, 2.75, 0.5, 1.15, 1.5, 1.6, 1.62, 1.9 },
				{ -7.2, 3.25, 0.42, 1.35, 1.85, 1.9, 1.9, 2.0 },
				{ -5.8, 3.42, 0.42, 1.7, 2.6, 2.32, 2.25, 2.1 },
				{ -4.38, 3.45, 0.42, 1.85, 2.88, 2.62, 2.56, 2.2 },
				{ -3.1, 3.3, 0.42, 1.8, 2.8, 2.8, 2.84, 2.45 },
				{ 0.6, 3.25, 0.42, 1.8, 2.86, 2.96, 2.96, 2.42 },
				{ 2.4, 3.42, 0.42, 1.95, 3.05, 3.18, 3.18, 2.3 },
				{ 4.38, 3.5, 0.5, 2.1, 3.22, 3.34, 3.34, 2.2 },
				{ 6.8, 3.46, 0.7, 2.1, 3.2, 3.34, 3.34, 2.2 },
				{ 7.8, 3.36, 0.9, 2.1, 3.15, 3.28, 3.28, 2.2 },
			},
			top = 0.2, open = { -3.0, 6.1 }, doors = { { -2.7, 1.2, rake = 0.2 } }, seatY = 0.72, seat = "#a3231f", skirt = CARBON, skirtU = 0.4,
			cab = {
				base = { -3.2, 1.2, 6.2 }, top = { { 1.8, 4.0, -1.0 }, { 1.85, 4.06, 0.6 }, { 1.55, 3.95, 1.8 } },
				posts = { { 0.18, 0.18 }, { solid = true } }, back = { 0.25, 0.3, 0.14 }, tubEnd = 1.4, floor = 0.5,
			},
			chin = { 3.2, 2.8, -8.1, -7.0, 0.32, 0.5 }, tail = { 3.25, 3.1, 7.9, 7.0, 0.55, 0.95 },
			plate = { rear = 1.35 }, mirror = { out = 0.1, up = 0.25 },
		})
		face(K, s, -1, rect(-1.15, 1.15, 0.65, 1.1), BLACK, "trim", 0.04)
		face(K, s, -1, rect(1.45, 2.55, 0.65, 1.1), BLACK, "trim", 0.04, true)
		-- Slim lamps under clear strips, pop-up covers behind.
		decal(K, s, { { -7.85, 3.05 }, { -7.35, 3.05 }, { -7.35, 3.95 }, { -7.85, 3.95 } }, BLACK, "trim", 0.04)
		decal(K, s, { { -7.78, 3.2 }, { -7.45, 3.2 }, { -7.45, 3.8 }, { -7.78, 3.8 } }, WHITE, "neon", 0.07)
		stroke(K, s, { { -7.15, 3.2 }, { -6.0, 3.2 }, { -6.0, 4.05 }, { -7.15, 4.05 }, { -7.15, 3.2 } }, 0.06, "#3a3b40", "trim", 0.03)
		-- NACA ducts on the bonnet and flanks, slots over the arches.
		decal(K, s, { { -5.6, 4.62 }, { -4.6, 4.25 }, { -4.4, 4.8 } }, BLACK, "trim", 0.04)
		decal(K, s, { { -0.6, 1.95 }, { 1.0, 1.6 }, { 1.0, 2.3 } }, BLACK, "trim", 0.05)
		decal(K, s, { { 1.7, 2.35 }, { 2.7, 2.25 }, { 2.7, 2.95 }, { 1.95, 2.95 } }, BLACK, "trim", 0.05)
		for i = 0, 3 do
			decal(K, s, { { 6.55 + i * 0.26, 2.2 }, { 6.68 + i * 0.26, 2.2 }, { 6.68 + i * 0.26, 2.85 }, { 6.55 + i * 0.26, 2.85 } }, BLACK, "trim", 0.04)
		end
		stroke(K, s, { { -7.6, 1.85 }, { -5.95, 1.85 } }, 0.08, BLACK, "trim", 0.04)
		stroke(K, s, { { -2.9, 1.85 }, { 2.9, 1.85 } }, 0.08, BLACK, "trim", 0.04)
		stroke(K, s, { { 5.95, 1.85 }, { 7.7, 1.85 } }, 0.08, BLACK, "trim", 0.04)
		-- Open mesh tail with round lamps and three pipes.
		face(K, s, 1, rect(-3.0, 3.0, 1.95, 2.95), BLACK, "trim", 0.05)
		both(function(k)
			for _, x in { 1.75, 2.5 } do
				H.roundLamp(K, k * x, 2.45, 7.95, 0.32, 1, TAIL, "#5a5d64")
			end
		end)
		pipes(K, { 0 }, 0.8, 8.1, 0.24)
		pipes(K, { 0.55 }, 0.8, 8.1, 0.2)
		slats(K, 6, 5.7, 3.38, 1.6, 2.2, 3.86, 1.3, BLACK)
		-- Hoop wing in body colour.
		K:layer("paint")
		hexa(K, { 3.0, 3.24, 6.3, 7.85, 3.1 }, { 3.0, 3.24, 6.95, 7.95, 4.35 }, H.SIDE, { both = true, skip = "b" })
		wing(K, 3.24, 4.3, 7.45, 1.05)
	end

	-- Teardrop with hollow eye sockets: carbon and air.
	function make.AldaneVelo(K)
		local s = car(K, {
			W = 6.95, L = 16.2, H = 4.3, wb = 9.53, r = 1.2, wheel = "WheelTen",
			tints = { "#f07d12", "#f07d12", "#2b8fd0", "#e9e7e2", "#5c3a96", "#2a2d33", "#b6d22c" },
			body = {
				{ -8.1, 2.2, 0.5, 1.1, 1.5, 1.68, 1.78, 1.4 },
				{ -7.3, 3.05, 0.42, 1.35, 2.0, 2.05, 2.08, 1.8 },
				{ -6.1, 3.34, 0.42, 1.75, 2.76, 2.44, 2.34, 1.9 },
				{ -4.77, 3.42, 0.42, 1.95, 3.0, 2.72, 2.6, 2.05 },
				{ -3.5, 3.26, 0.42, 1.8, 2.82, 2.8, 2.84, 2.3 },
				{ 0.2, 2.98, 0.42, 1.6, 2.76, 2.94, 2.96, 2.4 },
				{ 2.5, 3.36, 0.42, 1.95, 3.1, 3.2, 3.2, 2.15 },
				{ 4.77, 3.44, 0.5, 2.15, 3.3, 3.26, 3.26, 1.95 },
				{ 6.7, 3.3, 0.72, 2.15, 3.12, 3.12, 3.12, 1.85 },
				{ 7.9, 2.8, 1.0, 2.05, 2.75, 2.92, 2.94, 1.7 },
			},
			open = { -3.4, 5.9 }, doors = { { -3.0, 1.0, rake = 0.3 } }, seatY = 0.75, seat = "#222327", skirt = CARBON, skirtU = 0.7,
			cab = {
				base = { -3.7, 1.0, 6.0 }, top = { { 1.62, 4.06, -1.2 }, { 1.7, 4.16, 0.4 }, { 1.35, 3.95, 2.0 } },
				posts = { { 0.12, 0.14 }, { 0.14, 0.8, 0.3, 0.2 } }, back = { 0.25, 0.25, 0.14 }, tubEnd = 1.3, floor = 0.5,
				roofLayer = "trim", roofCol = "#24262b", bevelCol = CARBON,
			},
			chin = { 3.0, 2.1, -8.25, -7.0, 0.28, 0.46 }, tail = { 2.95, 2.3, 8.05, 7.0, 0.5, 1.05 },
			plate = { rear = 1.55 }, mirror = { out = 0.25, up = 0.3 },
		})
		face(K, s, -1, { { 0, 0.55 }, { 1.9, 0.6 }, { 1.7, 0.92 }, { 0, 0.85 } }, BLACK, "trim", 0.04, true)
		-- Eye sockets: big dark hollows with a thin lamp inside.
		decal(K, s, { { -7.75, 2.2 }, { -7.1, 1.75 }, { -6.25, 2.55 }, { -6.45, 3.05 }, { -7.3, 3.35 } }, BLACK, "trim", 0.04)
		stroke(K, s, { { -7.5, 2.75 }, { -6.95, 2.62 }, { -6.5, 2.72 } }, 0.13, WHITE, "neon", 0.09)
		decal(K, s, { { -8.0, 0.3 }, { -7.45, 0.3 }, { -7.4, 1.5 }, { -7.95, 1.55 } }, BLACK, "trim", 0.04)
		-- Bonnet blades.
		stroke(K, s, { { -6.2, 4.15 }, { -3.9, 4.0 } }, 0.1, "#3a3b40", "trim", 0.03)
		-- The door that is really a duct.
		decal(K, s, { { -0.8, 2.75 }, { 1.6, 2.1 }, { 2.7, 2.2 }, { 2.6, 2.95 }, { 0.9, 3.35 } }, BLACK, "trim", 0.05)
		decal(K, s, { { -2.8, 0.7 }, { 2.6, 0.7 }, { 2.9, 1.2 }, { 1.2, 1.35 } }, CARBON, "trim", 0.05)
		-- Tail: thin light lines around an open mesh, two high pipes.
		face(K, s, 1, { { 0, 1.55 }, { 2.45, 1.7 }, { 2.6, 2.2 }, { 2.35, 2.66 }, { 0, 2.72 } }, BLACK, "trim", 0.05, true)
		faceLine(K, s, 1, { { 1.0, 2.6 }, { 2.3, 2.5 }, { 2.5, 2.15 } }, 0.1, TAIL, "neon", 0.1, true)
		fins(K, { 0.45, 1.0, 1.6 }, 0.42, 1.2, 7.2, 8.35)
		pipes(K, { 0.75 }, 2.3, 8.15, 0.28)
		slats(K, 3, 5.4, 3.32, 1.35, 3.4, 3.65, 1.2, "#222328")
		wing(K, 2.55, 3.1, 7.75, 0.8, { legs = { 1.3 }, foot = 2.9 })
	end
end
