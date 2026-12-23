-- Kit_Haul: Pelican Field's cargo plane, hangar and ground gear, and the South Shore freight train.
--   local T = require(...Kit_Haul:Clone())(I, Parts)   I = KitInterior, Parts = Kit_Vaults(I).parts
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, pi, abs, sign = math.rad, math.sin, math.cos, math.pi, math.abs, math.sign

return function(I, P)
	local box, hang, solid, neon, glass, cyl = I.box, I.hang, I.solid, I.neon, I.glass, I.cyl
	local face, tri = P.face, P.tri
	local T = {}
	local WHITE, CREAM, TEAL, TEAL2, GOLD, DARK, RUBBER = "#eef1f4", "#dfe4e8", "#0f7f86", "#0a5f68", "#f2b233", "#23283a", "#1c1d22"
	local STEEL, STEEL2, RED, ORANGE, WOOD, WOOD2 = "#8792a3", "#b4becb", "#d33a2c", "#ee7a24", "#8a5a34", "#7a4d2b"

	-- a cross-section across z, counter-clockwise seen from the nose (-z). cut = height below which it is left out
	local function ring(z, cy, rx, ry, n, cut, k)
		local e, t = 2.4, {}
		k = k or 1
		rx, ry = rx * k, ry * k
		local a0, span = 0, 2 * pi * (n - 1) / n
		if cut then
			local q = math.clamp((cut - cy) / ry, -1, 1)
			a0 = math.asin(sign(q) * abs(q) ^ (e / 2))
			span = pi - 2 * a0
		end
		for i = 0, n - 1 do
			local a = a0 + span * i / (n - 1)
			local c, s = cos(a), sin(a)
			t[i + 1] = V(-sign(c) * abs(c) ^ (2 / e) * rx, cy + sign(s) * abs(s) ^ (2 / e) * ry, z)
		end
		return t
	end
	local function back(list)
		local out = {}
		for i, r in list do
			local q = {}
			for j = #r, 1, -1 do
				q[#q + 1] = r[j]
			end
			out[i] = q
		end
		return out
	end
	local function paint(n, fn)
		local t = {}
		for j = 1, n do
			t[j] = fn((j - 0.5) / n * 2 * pi, j)
		end
		return t
	end
	-- a tube along z, as a loft: list of { z, half width, half height, middle height }
	local function pod(K, x, y, list, n, col, caps)
		K:layer("deco"):at(CF(x, y, 0), function()
			local r = {}
			for i, q in list do
				r[i] = ring(q[1], q[4] or 0, q[2], q[3] or q[2], n)
			end
			K:loft(r, if type(col) == "table" then col else { col }, { caps = caps })
		end)
	end
	-- a wing: list of { x, y, z of the leading edge, chord, thickness }, from the tip to the root; side = 1 or -1
	local function wing(K, side, list, top, under)
		local r = {}
		for i, q in list do
			local x, y, z, c, t = q[1] * side, q[2], q[3], q[4], q[5]
			r[i] = {
				V(x, y, z), V(x, y + t * 0.7, z + c * 0.08), V(x, y + t, z + c * 0.3), V(x, y + t * 0.6, z + c * 0.65),
				V(x, y + t * 0.05, z + c), V(x, y - t * 0.35, z + c * 0.6), V(x, y - t * 0.55, z + c * 0.25), V(x, y - t * 0.4, z + c * 0.06),
			}
		end
		local cols = { top, top, top, top, under, under, under, under }
		if side < 0 then
			r = back(r)
			cols = { under, under, under, top, top, top, top, under }
		end
		K:layer("deco"):loft(r, cols, { caps = true })
	end
	-- a fin standing up: list of { y, z of the leading edge, chord, half thickness }, from the top down
	local function fin(K, x, list, col)
		local r = {}
		for i, q in list do
			local y, z, c, t = q[1], q[2], q[3], q[4]
			r[i] = { V(x + t, y, z + c * 0.35), V(x + t * 0.6, y, z + c * 0.08), V(x, y, z), V(x - t * 0.6, y, z + c * 0.08), V(x - t, y, z + c * 0.35), V(x - t * 0.5, y, z + c * 0.75), V(x, y, z + c), V(x + t * 0.5, y, z + c * 0.75) }
		end
		K:layer("deco"):loft(r, { col }, { caps = true })
	end
	local function tyre(K, x, y, z, r, w, hub)
		K:layer("deco"):color(RUBBER):wheel(x, y, z, r, w, 22)
		K:color(hub or STEEL2):wheel(x, y, z, r * 0.55, w + 0.08, 14)
		K:color(DARK):wheel(x, y, z, r * 0.2, w + 0.16, 10)
	end
	local function prop(K, x, y, z, r, blades, turn)
		pod(K, x, y, { { z - 1.7, 0.12 }, { z - 1.1, 0.75 }, { z - 0.2, 1.1 }, { z + 0.5, 1.15 } }, 16, GOLD, true)
		for i = 0, blades - 1 do
			K:at(CF(x, y, z - 0.2) * ANG(0, 0, rad(i * 360 / blades + turn)) * CF(0, 0.6, 0), function()
				local a, b, c, d = V(-0.45, 0, -0.25), V(0.45, 0, 0.25), V(0.62, r * 0.72, 0.12), V(-0.62, r * 0.72, -0.12)
				local e, f = V(0.34, r - 0.6, 0.05), V(-0.34, r - 0.6, -0.05)
				for _, s in { 1, -1 } do
					K:layer("deco"):color(DARK)
					face(K, a, b, c, d, V(0, 0, s))
					K:color(GOLD)
					face(K, d, c, e, f, V(0, 0, s))
				end
			end)
		end
	end
	-- yellow and black slanted stripes on the top (or front) of a flat strip, l long and w wide, lying on y = 0
	local function hazard(K, l, w)
		local n = math.floor(l / w / 1.1 + 0.5)
		local s = l / n
		K:layer("deco")
		for i = 0, n - 1 do
			local x = -l / 2 + i * s
			for q = 0, 1 do
				K:color(if q == 0 then GOLD else RUBBER)
				local a, b = x + q * s / 2, x + (q + 1) * s / 2
				local k = math.min(s / 2, w)
				local function at(px, z)
					return V(math.clamp(px, -l / 2, l / 2), 0, z)
				end
				face(K, at(a, -w / 2), at(b, -w / 2), at(b + k, w / 2), at(a + k, w / 2), V(0, 1, 0))
			end
		end
	end

	-- THE PLANE --------------------------------------------------------------------------------------------------------
	-- nose to -Z, on the ground at y = 0; the hold is x -8.5..8.5, floor y 7, z -91..0, the ramp comes down to z 20.
	function T.AF_Plane(MK)
		local K = I.begin(MK, "AF_Plane", 32)
		K:size(180, 165, 52)
		local N, M = 40, 28
		local livery = paint(N, function(a)
			local s = sin(a)
			return if s < -0.42 then TEAL elseif s < -0.3 then GOLD elseif s > 0.93 then CREAM else WHITE
		end)
		K:layer("deco")
		local nose = {}
		for i, q in { { -120.5, 10, 0.25, 0.25 }, { -119.6, 10, 1.7, 1.6 }, { -117, 10.3, 3.6, 3.4 }, { -112.6, 11, 5.9, 5.6 }, { -107.5, 11.8, 7.9, 7.6 } } do
			nose[i] = ring(q[1], q[2], q[3], q[4], N)
		end
		K:loft(nose, livery, { caps = true })
		local w1 = ring(-101.6, 12.9, 9.7, 9.4, N)
		K:loft({ nose[5], w1 }, paint(N, function(a, j) -- the windscreen
			local s = sin(a)
			if s > 0.5 and s < 0.9 then
				return if j % 3 == 0 then WHITE else "#18283f"
			end
			return livery[j]
		end))
		K:loft({ w1, ring(-96, 13.4, 10.6, 10.2, N), ring(-90, 13.6, 11.2, 10.4, N), ring(-45, 13.6, 11.2, 10.4, N), ring(0, 13.6, 11.2, 10.4, N) }, livery)
		-- the tail, open below over the ramp
		local out, inn = {}, {}
		for i, q in { { 0, 13.6, 11.2, 10.4, 7 }, { 8, 14.1, 10.8, 10.1, 9.4 }, { 16, 15, 9.9, 9.3, 12.6 }, { 25, 16.4, 8.5, 8, 16.4 } } do
			out[i] = ring(q[1], q[2], q[3], q[4], M, q[5])
			inn[i] = ring(q[1], q[2], q[3], q[4], M, q[5], 0.95)
		end
		K:loft(out, { WHITE }, { open = true })
		K:loft(back(inn), { "#a9b5bd" }, { open = true })
		for i = 1, #out - 1 do -- the rim of the opening
			for _, j in { 1, M } do
				K:color(GOLD)
				face(K, out[i][j], out[i + 1][j], inn[i + 1][j], inn[i][j], V(0, -1, 0))
			end
		end
		local last = ring(50, 22.8, 1, 1.2, M, 22.8)
		K:loft({ out[#out], ring(33, 18.4, 6.3, 6, M, 18.6), ring(42, 20.8, 3.6, 3.6, M, 20.9), last }, { WHITE })
		K:color("#8d99a5"):poly(inn[#inn])
		K:color(TEAL):poly(back({ last })[1])
		local low = {}
		for _, p in ring(0, 13.6, 11.2, 10.4, N) do
			if p.Y < 7 then
				low[#low + 1] = p
			end
		end
		for i = 2, #low - 1 do
			K:color("#3a4454")
			tri(K, low[1], low[i], low[i + 1], V(0, 0, 1))
		end
		-- the hold
		local wall = {}
		for i, z in { -91, -60, -30, 0 } do
			wall[i] = ring(z, 13.6, 11.2, 10.4, M, 7, 0.95)
		end
		K:loft(back(wall), paint(M, function(_, j)
			return if j < 4 or j > M - 5 then "#6d7a86" elseif j % 4 == 0 then "#98a5ae" else "#b3bec6"
		end), { open = true })
		K:color("#8d99a5"):poly(back({ ring(-91, 13.6, 11.2, 10.4, M, 7, 0.95) })[1])
		hang(K, "#98a5ae", 0, 21.72, -47, 9.8, 1.8, 37) -- the wing box runs through the roof here
		for _, z in { -65.6, -28.4 } do
			hang(K, GOLD, 0, 21.68, z, 9.9, 1.84, 0.4)
		end
		for i = 0, 9 do -- ribs
			local z = -88 + i * 9.6
			local a, b = ring(z, 13.6, 11.2, 10.4, M, 7, 0.95), ring(z, 13.6, 11.2, 10.4, M, 7, 0.9)
			local c, d = ring(z + 0.9, 13.6, 11.2, 10.4, M, 7, 0.95), ring(z + 0.9, 13.6, 11.2, 10.4, M, 7, 0.9)
			K:loft({ a, b }, { "#5d6975" }, { open = true })
			K:loft({ d, c }, { "#5d6975" }, { open = true })
			K:loft(back({ b, d }), { "#7b8894" }, { open = true })
		end
		box(K, "#4a5563", 0, 6.7, -45.5, 18.4, 0.32, 91)
		for _, x in { -6.4, -3, 3, 6.4 } do -- roller tracks
			box(K, STEEL2, x, 7.02, -45.5, 0.7, 0.08, 90)
			for i = 0, 44 do
				box(K, DARK, x, 7.08, -89 + i * 2, 0.5, 0.05, 0.5)
			end
		end
		for _, s in { -1, 1 } do
			box(K, GOLD, s * 8.1, 7.02, -45.5, 0.3, 0.06, 90)
			neon(K, "#fff1d6", s * 4.6, 21.4, -45.5, 0.5, 0.16, 88)
			for i = 0, 8 do -- folding seats of red webbing
				local z = -84 + i * 9.6
				box(K, "#b2342c", s * 9.3, 9.2, z + 0.6, 0.3, 3.2, 7.6)
				box(K, "#93271f", s * 8.9, 8.8, z + 0.6, 0.9, 0.3, 7.6)
				for q = -1, 1 do
					box(K, "#e6dcc6", s * 9.1, 9.2, z + 0.6 + q * 2.4, 0.2, 3.2, 0.2)
				end
			end
		end
		box(K, "#39465a", 0, 7, -90.7, 4.6, 8.6, 0.4) -- the way to the flight deck
		box(K, GOLD, 1.7, 10.6, -90.4, 0.3, 0.9, 0.3)
		K:sign("MAX LOAD 42 T", 0, 17.4, -90.4, 7, 1, "k", { ink = "#f2b233" })
		neon(K, "#ff4a38", 5.4, 16, -90.5, 0.9, 0.5, 0.2)
		-- the ramp
		K:at(CF(0, 7, 0) * ANG(rad(19.4), 0, 0), function()
			hang(K, "#5d6975", 0, -0.8, 10.4, 16.6, 0.8, 21)
			for i = 0, 12 do
				box(K, STEEL2, 0, 0, 1.4 + i * 1.5, 12, 0.08, 0.3)
			end
			for _, s in { -1, 1 } do
				K:at(CF(s * 7.4, 0.02, 10.4) * ANG(0, rad(90), 0), function()
					hazard(K, 20.6, 1.4)
				end)
			end
		end)
		for _, s in { -1, 1 } do -- its rams
			K:at(CF(s * 8.6, 8.4, 1) * ANG(rad(52), 0, 0), function()
				cyl(K, STEEL2, 0, -7.4, 0, 0.22, 7.4, 10)
				cyl(K, DARK, 0, -3.4, 0, 0.36, 3.6, 10)
			end)
		end
		-- wings on the shoulders, four turboprops
		pod(K, 0, 24.3, { { -64, 0.4, 0.2 }, { -60, 6.6, 1.5 }, { -50, 8, 2.2 }, { -38, 7, 1.7 }, { -30, 1, 0.3 } }, 20, WHITE, true)
		for _, s in { -1, 1 } do
			wing(K, s, { { 87, 24.9, -45, 5.6, 0.7 }, { 84, 24.8, -47, 8, 1 }, { 46, 24.3, -53.4, 14, 1.9 }, { 0, 24, -58, 18.6, 2.6 } }, WHITE, "#c9d2da")
			wing(K, s, { { 87.1, 26.8, -43.4, 5, 0.3 }, { 86.4, 25, -45, 6, 0.6 } }, TEAL, TEAL)
			neon(K, if s > 0 then "#2fd06a" else "#ff3a3a", s * 87.4, 25, -44.6, 0.4, 0.4, 1)
			for i, x in { 30, 56 } do
				local y, z = 21.8 + i * 0.35, -52 + i * 2.2
				pod(K, s * x, y, { { z - 15, 1.3, 1.4, -0.3 }, { z - 13.8, 1.9, 2.1, -0.2 }, { z - 8, 2.4, 2.7 }, { z, 2.3, 2.5, 0.3 }, { z + 7, 1.5, 1.2, 1 }, { z + 10, 0.5, 0.4, 1.2 } }, 22, paint(22, function(a)
					return if sin(a) < -0.2 then TEAL2 else TEAL
				end), true)
				pod(K, s * x, y - 1.9, { { z - 14.4, 0.9, 0.6 }, { z - 10, 0.8, 0.5 } }, 12, DARK, true)
				for _, q in { -1, 1 } do
					cyl(K, "#5b4a40", s * x + q * 2.2, y - 0.6, z - 4, 0.4, 0.5, 10)
				end
				prop(K, s * x, y - 0.25, z - 15.2, 8.2, 6, i * 17 + s * 8)
			end
			-- flap lines
			box(K, "#aab4bf", s * 40, 24.95, -42.6, 58, 0.06, 0.16)
			-- main gear in pods along the hull
			pod(K, s * 11, 4.6, { { -66, 0.3 }, { -62, 2, 1.8 }, { -54, 2.7, 2.7 }, { -38, 2.7, 2.7 }, { -30, 1.9, 1.7 }, { -25, 0.3 } }, 20, TEAL, true)
			for _, z in { -54, -48, -42, -36 } do
				tyre(K, s * 12.6, 2.1, z, 2.1, 1.7)
				tyre(K, s * 9.6, 2.1, z, 2.1, 1.5)
			end
			tyre(K, s * 1.1, 1.7, -100, 1.7, 1.2)
			-- portholes, a crew door, the name
			for i = 0, 5 do
				K:layer("deco"):color(GOLD):wheel(s * 11.06, 15.4, -84 + i * 5.4 + (if i > 2 then 46 else 0), 0.95, 0.24, 18)
				K:color("#18283f"):wheel(s * 11.08, 15.4, -84 + i * 5.4 + (if i > 2 then 46 else 0), 0.72, 0.3, 18)
			end
			K:sign("PELICAN CARGO", s * 11.45, 15.6, -55, 25, 3.2, if s > 0 then "r" else "l", { ink = "#0a5f68", font = "Michroma" })
			K:sign("N88PC", s * 7.4, 21, 27, 9, 1.8, if s > 0 then "r" else "l", { ink = "#0a5f68", font = "Michroma" })
			-- the tailplane, high on the fin
			wing(K, s, { { 27, 48.6, 45, 5, 0.6 }, { 0, 48, 37, 11, 1.2 } }, WHITE, "#c9d2da")
		end
		cyl(K, STEEL2, 0, 1.6, -100, 0.4, 4, 12)
		fin(K, 0, { { 49, 36, 11.4, 0.7 }, { 36, 28.6, 15.4, 1 }, { 26, 20.6, 21, 1.3 }, { 22.6, 8, 34, 1.2 } }, TEAL)
		for _, s in { -1, 1 } do -- the pelican's gold disc on the fin
			K:layer("deco"):color(GOLD):wheel(s * 0.98, 39, 36.4, 3.6, 0.5, 30)
			K:color(WHITE):wheel(s * 1.02, 39, 36.4, 3.1, 0.56, 30)
			K:color(TEAL):blob(s * 1.3, 38.6, 36.8, 0.1, 1.1, 1.7, 1, 0)
			K:color(TEAL):blob(s * 1.3, 40.2, 35.2, 0.1, 0.8, 0.7, 1, 0)
			K:color(ORANGE)
			tri(K, V(s * 1.36, 40.5, 34.9), V(s * 1.36, 39.6, 34.9), V(s * 1.36, 38.7, 33.4), V(s, 0, 0))
		end
		pod(K, 0, 48.5, { { 34, 0.2 }, { 37, 0.9 }, { 46, 1 }, { 50, 0.3 } }, 14, WHITE, true)
		neon(K, "#ff3a3a", 0, 49.6, 42, 0.5, 0.5, 0.8)
		return K
	end

	-- what is in the hold: a banded chest of gold on a pallet, about 5 x 3 x 6 above it
	local function pallet(K, w, d, col)
		for i = 0, 5 do
			box(K, if i % 2 == 0 then WOOD else WOOD2, -w / 2 + (i + 0.5) * w / 6, 0.42, 0, w / 6 - 0.12, 0.18, d)
		end
		for q = -1, 1 do
			box(K, WOOD2, 0, 0, q * (d / 2 - 0.4), w, 0.42, 0.6)
		end
		_ = col
	end
	function T.AF_Crate(MK)
		local K = I.begin(MK, "AF_Crate")
		K:size(6.4, 7.4, 4)
		pallet(K, 6.2, 7)
		box(K, "#4c5a3c", 0, 0.6, 0, 5, 2.7, 6)
		box(K, "#5d6d49", 0, 3.3, 0, 5.2, 0.4, 6.2)
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(K, STEEL2, a * 2.4, 0.6, b * 2.9, 0.5, 3.1, 0.5)
			end
			box(K, "#e9862c", 0, 0.6, a * 1.6, 5.16, 3.14, 0.36) -- straps
			box(K, STEEL2, 1.2, 3.72, a * 1.6, 0.9, 0.2, 0.5)
			K:layer("deco"):color(GOLD):wheel(a * 2.56, 2, 0, 0.8, 0.1, 6)
			box(K, STEEL, a * 2.66, 2.4, 0, 0.2, 0.16, 0)
		end
		K:sign("GOLD", 0, 2.1, -3.04, 2.8, 1, "f", { ink = "#f2c94c", font = "Michroma" })
		K:sign("GOLD", 0, 2.1, 3.04, 2.8, 1, "k", { ink = "#f2c94c", font = "Michroma" })
		return K
	end
	function T.AF_CrateGone(MK)
		local K = I.begin(MK, "AF_CrateGone")
		K:size(6.4, 7.4, 2)
		pallet(K, 6.2, 7)
		K:at(CF(-1.6, 0.6, 1) * ANG(0, rad(24), 0), function() -- the lid, and loose straps
			box(K, "#5d6d49", 0, 0, 0, 5.2, 0.36, 3)
		end)
		box(K, "#e9862c", 1.4, 0.6, -2, 0.36, 0.06, 2.6)
		box(K, "#e9862c", 2.2, 0.6, -0.6, 1.8, 0.06, 0.36)
		return K
	end
	function T.AF_Barrier(MK, up)
		local K = I.begin(MK, "AF_Barrier" .. (if up then "Up" else ""))
		K:size(32, 4, 6)
		box(K, GOLD, 15.6, 0, 0, 2.2, 4.4, 2.2)
		box(K, DARK, 15.6, 4.4, 0, 2.4, 0.3, 2.4)
		neon(K, "#ff4a38", 15.6, 4.7, 0, 0.5, 0.4, 0.5)
		if not up then
			box(K, STEEL, -13.6, 0, 0, 0.5, 3.2, 0.5)
		end
		K:at(CF(15.6, 3.6, -1.4) * ANG(0, 0, rad(if up then -76 else 0)), function()
			for i = 0, 14 do
				hang(K, if i % 2 == 0 then RED else WHITE, -1 - i * 2 - 1, -0.3, 0, 2, 0.6, 0.4)
			end
			hang(K, DARK, 1.6, -0.7, 0, 3, 1.4, 0.8)
			K:layer("deco"):color(RED):wheel(0, 0, 0, 0.1, 0.1, 6)
			K:at(CF(-14, 0, -0.3), function()
				hang(K, RED, 0, -0.9, 0, 2.6, 1.8, 0.16)
				hang(K, WHITE, 0, -0.2, -0.1, 1.9, 0.4, 0.1)
			end)
		end)
		return K
	end
	function T.AF_BarrierUp(MK)
		return T.AF_Barrier(MK, true)
	end

	-- 14 of chain-link fence along x, posts at both ends, 10 high; hole = the middle is cut open
	local function link(K, l, hole)
		local step, h = 0.95, 9.6
		K:layer("deco"):color("#9aa5b2")
		local n = math.ceil((l + h) / step)
		for dir = -1, 1, 2 do
			for i = 0, n do
				local x0 = -l / 2 - h + i * step
				local a, b = V(x0, 0.2, 0), V(x0 + h, h + 0.2, 0) -- clipped to the panel
				local t0, t1 = math.max(0, (-l / 2 - x0) / h), math.min(1, (l / 2 - x0) / h)
				if t1 - t0 > 0.02 then
					local p, q = a:Lerp(b, t0), a:Lerp(b, t1)
					local pieces = { { p, q } }
					if hole then
						local mid = (3.4 + -x0) / 2 -- where it passes the hole (a diamond round (0, 3.4))
						local m = V(x0 + mid, 0.2 + mid, 0)
						local off = abs(m.X) + abs(m.Y - 3.4)
						local r = 3.3 - off * 0.55
						if r > 0.2 then
							local d = V(0.707, 0.707, 0) * r
							pieces = { { p, m - d }, { m + d, q } }
						end
					end
					for _, s in pieces do
						if (s[2] - s[1]).X > 0.05 then
							local w = V(-0.045, 0.045, 0)
							local z = V(0, 0, dir * 0.03)
							local g, e = s[1], s[2]
							local function m_(v)
								return V(v.X * dir, v.Y, 0) + z
							end
							for _, k in { 1, -1 } do
								face(K, m_(g - w), m_(e - w), m_(e + w), m_(g + w), V(0, 0, k))
							end
						end
					end
				end
			end
		end
		for _, y in { 0.2, 5, 9.8 } do
			hang(K, STEEL2, 0, y, 0, l, 0.16, 0.16)
		end
	end
	function T.AF_Fence(MK)
		local K = I.begin(MK, "AF_Fence")
		K:size(14, 2, 12)
		link(K, 14)
		cyl(K, STEEL2, -7, 0, 0, 0.3, 10.4, 10)
		K:at(CF(-7, 10.2, 0) * ANG(rad(-40), 0, 0), function()
			box(K, STEEL2, 0, 0, 0, 0.2, 2, 0.2)
		end)
		for q = 1, 3 do -- barbed wire, leaning out
			local y, z = 10.2 + q * 0.5, -q * 0.42
			hang(K, STEEL, 0, y, z, 14, 0.07, 0.07)
			for i = 0, 8 do
				hang(K, STEEL2, -6 + i * 1.6 + q * 0.3, y - 0.14, z, 0.07, 0.36, 0.07)
			end
		end
		return K
	end
	function T.AF_Gate(MK, cut)
		local K = I.begin(MK, "AF_Gate" .. (if cut then "Cut" else ""))
		K:size(10, 2, 12)
		link(K, 10, cut)
		for _, s in { -1, 1 } do
			cyl(K, GOLD, s * 5, 0, 0, 0.32, 11.4, 10)
		end
		K:sign("KEEP OUT", 0, 7.6, -0.12, 4, 1.8, "f", { ink = "#ffffff", board = "#c4242f" })
		if cut then -- a flap folded back
			K:at(CF(-1.6, 0.3, 0) * ANG(0, rad(58), 0), function()
				for i = 0, 6 do
					K:at(CF(-0.2 - i * 0.4, 0.6 + (i % 3) * 0.3, 0) * ANG(0, 0, rad(45)), function()
						hang(K, "#9aa5b2", 0, 0, 0, 0.08, 3, 0.06)
					end)
				end
			end)
		end
		return K
	end
	function T.AF_GateCut(MK)
		return T.AF_Gate(MK, true)
	end
	-- the gate's guardhouse, 10 x 10
	function T.AF_Guardhouse(MK)
		local K = I.begin(MK, "AF_Guardhouse")
		K:size(14, 14, 13)
		box(K, "#c9ced6", 0, 0, 0, 11, 0.5, 11)
		box(K, WHITE, 0, 0.5, 0, 10, 3.5, 10)
		box(K, TEAL, 0, 0.9, 0, 10.1, 0.7, 10.1)
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(K, WHITE, a * 4.7, 4, b * 4.7, 0.6, 5, 0.6)
			end
			K:layer("clear"):color("#bfe3ea"):box(a * 4.8, 4, 0, 0.12, 4.8, 9)
			K:layer("clear"):color("#bfe3ea"):box(0, 4, a * 4.8, 9, 4.8, 0.12)
		end
		hang(K, "#d5dae1", 0, 8.8, 0, 13, 0.4, 13)
		box(K, TEAL, 0, 9.2, 0, 13.4, 0.8, 13.4)
		box(K, GOLD, 0, 10, 0, 13.6, 0.2, 13.6)
		neon(K, "#fff1d6", 0, 8.66, 0, 4, 0.14, 4)
		box(K, WOOD, 0, 4, 0, 4, 0.2, 3)
		I.screen(K, 0, 4.2, 0, 0, 2.4, 1.4)
		K:sign("CHECKPOINT", -5.12, 2.4, 0, 7, 1.1, "l", { ink = "#0a5f68", font = "Michroma" })
		box(K, "#8792a3", 3, 10.2, 3, 2.4, 1.2, 2)
		cyl(K, STEEL2, -3.6, 10.2, 3.6, 0.1, 5, 8)
		return K
	end

	-- ground gear -------------------------------------------------------------------------------------------------------
	function T.AF_Tug(MK) -- nose to -z
		local K = I.begin(MK, "AF_Tug")
		K:size(8, 13, 8)
		solid(K, GOLD, 0, 1, -0.4, 6.4, 2.4, 11)
		box(K, DARK, 0, 0.8, -0.4, 6.7, 0.7, 11.3)
		box(K, "#d99a1e", 0, 3.4, -3.6, 5.6, 0.5, 4.4)
		for i = -2, 2 do
			box(K, DARK, i * 0.9, 2.1, -5.94, 0.5, 1, 0.1)
		end
		for _, s in { -1, 1 } do
			neon(K, "#fff3d0", s * 2.4, 2.4, -5.95, 0.8, 0.6, 0.12)
			neon(K, "#ff3a2a", s * 2.4, 2.2, 5.12, 0.8, 0.4, 0.1)
			tyre(K, s * 3.1, 1.3, -3.6, 1.3, 1.1, GOLD)
			tyre(K, s * 3.1, 1.5, 2.8, 1.5, 1.3, GOLD)
			for _, z in { -0.6, 4 } do
				box(K, DARK, s * 2.8, 3.4, z, 0.3, 3.6, 0.3)
			end
		end
		box(K, DARK, 0, 3.4, 3.6, 4.6, 0.9, 1.6)
		box(K, DARK, 0, 4.3, 4.1, 4.6, 1.8, 0.6)
		K:at(CF(0, 3.9, 0.4) * ANG(rad(60), 0, 0), function()
			I.hoop(K, DARK, 0, 0.6, 0, 0.8, 0.16, 0.16, 18)
			cyl(K, DARK, 0, -1, 0, 0.1, 1.6, 8)
		end)
		hang(K, WHITE, 0, 7, 1.7, 6.6, 0.4, 5.6)
		neon(K, "#ff9a2a", 0, 7.4, 1.7, 0.6, 0.6, 0.6)
		K:layer("clear"):color("#bfe3ea"):box(0, 3.9, -0.7, 5.4, 3, 0.1)
		K:sign("12", 0, 2.6, 5.16, 1.6, 1.2, "k", { ink = "#23283a", font = "Michroma" })
		box(K, STEEL, 0, 0.9, 5.8, 0.5, 0.4, 1.4)
		return K
	end
	function T.AF_Cart(MK) -- baggage and boxes on a low trailer
		local K = I.begin(MK, "AF_Cart")
		K:size(7, 11, 6)
		solid(K, STEEL, 0, 1.3, 0, 6, 0.4, 9)
		box(K, DARK, 0, 0.9, 0, 5, 0.4, 8.4)
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				tyre(K, a * 2.6, 0.7, b * 3, 0.7, 0.7)
				box(K, STEEL2, a * 2.85, 1.7, b * 4.3, 0.2, 3.6, 0.2)
			end
			box(K, STEEL2, 0, 5.2, a * 4.3, 5.8, 0.16, 0.16)
		end
		hang(K, TEAL, 0, 5.3, 0, 6.2, 0.24, 9.2)
		box(K, STEEL, 0, 1, 5.2, 0.4, 0.3, 1.8)
		for i, q in { { -1.4, 1.7, -2.6, 2.6, 1.8, 3 }, { 1.4, 1.7, -2.8, 2.4, 2.2, 2.6 }, { -1.3, 1.7, 0.8, 2.8, 1.4, 3 }, { 1.5, 1.7, 0.6, 2.4, 2.6, 3.4 }, { 0, 1.7, 3.2, 4.6, 1.6, 1.8 }, { -1.3, 3.5, -2.5, 2.2, 1, 2.4 }, { -1.2, 3.1, 1, 2, 1.3, 2 } } do
			solid(K, ({ "#c94f3a", "#2f5f9e", "#d9a441", "#3f7f5a", "#7a4d8f", "#23283a", "#c98f6a" })[i], q[1], q[2], q[3], q[4], q[5], q[6])
			box(K, DARK, q[1], q[2] + q[5], q[3], 0.9, 0.14, 0.2)
		end
		return K
	end
	function T.AF_Loader(MK) -- a scissor lift beside the plane
		local K = I.begin(MK, "AF_Loader")
		K:size(9, 16, 9)
		solid(K, ORANGE, 0, 1, 0, 7, 1.6, 14)
		for _, a in { -1, 1 } do
			for _, b in { -4.8, 4.8 } do
				tyre(K, a * 3.2, 1.2, b, 1.2, 1, ORANGE)
			end
			for i = 0, 1 do
				for _, q in { -1, 1 } do
					K:at(CF(a * 2.6, 2.6 + i * 2.2, 0) * ANG(rad(q * 13), 0, 0), function()
						hang(K, DARK, q * 0.2, 1, 0, 0.4, 0.4, 10.4)
					end)
				end
			end
		end
		solid(K, STEEL, 0, 7, 0, 7.4, 0.6, 14, { bottom = true })
		for i = 0, 11 do
			box(K, STEEL2, 0, 7.6, -6.2 + i * 1.12, 6, 0.16, 0.3)
		end
		for _, a in { -1, 1 } do
			for i = 0, 4 do
				box(K, GOLD, a * 3.6, 7.6, -6.6 + i * 3.3, 0.16, 2.4, 0.16)
			end
			box(K, GOLD, a * 3.6, 9.9, 0, 0.18, 0.18, 13.4)
		end
		return K
	end
	function T.AF_Pod(MK) -- an air freight container
		local K = I.begin(MK, "AF_Pod")
		K:size(8, 8, 8)
		solid(K, "#c3ccd6", 0, 0, 0, 7.6, 6.8, 7.6)
		for _, a in { -1, 1 } do
			for i = 0, 5 do
				box(K, "#a4afbb", -3 + i * 1.2, 0.5, a * 3.82, 0.3, 5.8, 0.08)
				box(K, "#a4afbb", a * 3.82, 0.5, -3 + i * 1.2, 0.08, 5.8, 0.3)
			end
			box(K, TEAL, 0, 3, a * 3.88, 7.6, 1.2, 0.06)
			K:sign("PELICAN", 0, 3.6, a * 3.94, 4.4, 0.9, if a > 0 then "k" else "f", { ink = "#ffffff", font = "Michroma" })
		end
		box(K, STEEL, 0, 6.8, 0, 7.8, 0.2, 7.8)
		return K
	end
	-- light aircraft, nose to -z
	for i, col in { "#c93a2e", "#1f5fae", "#e0962a", "#1f8a72" } do
		T["AF_Light" .. i] = function(MK)
			local K = I.begin(MK, "AF_Light" .. i, 32)
			K:size(40, 30, 12)
			local n = 24
			local two = paint(n, function(a)
				return if sin(a) < -0.25 then col else WHITE
			end)
			pod(K, 0, 0, { { -13.4, 1, 1, 4.8 }, { -12.6, 1.9, 1.7, 4.9 }, { -9, 2.2, 2.2, 5 }, { -6.4, 2.3, 2.5, 5.1 } }, n, two, true)
			pod(K, 0, 0, { { -6.4, 2.3, 2.5, 5.1 }, { -4.2, 2.35, 3.2, 5.7 } }, n, paint(n, function(a)
				return if sin(a) > 0.35 then "#1c2c44" elseif sin(a) < -0.25 then col else WHITE
			end))
			pod(K, 0, 0, { { -4.2, 2.35, 3.2, 5.7 }, { 2, 2.3, 3.1, 5.7 } }, n, paint(n, function(a, j)
				return if sin(a) > 0.3 and sin(a) < 0.85 then (if j % 3 == 0 then WHITE else "#1c2c44") elseif sin(a) < -0.25 then col else WHITE
			end))
			pod(K, 0, 0, { { 2, 2.3, 3.1, 5.7 }, { 7, 1.5, 1.7, 5.9 }, { 15, 0.4, 0.6, 6.6 } }, n, two, true)
			for _, s in { -1, 1 } do
				wing(K, s, { { 19, 9.6, -3.6, 3.8, 0.3 }, { 12, 9.3, -4.4, 5, 0.5 }, { 0, 9, -4.4, 5.2, 0.6 } }, WHITE, "#cfd7de")
				wing(K, s, { { 19.1, 9.7, -3.6, 3.8, 0.32 }, { 16.4, 9.55, -3.9, 4.2, 0.4 } }, col, col)
				wing(K, s, { { 6.6, 7, 13, 2, 0.16 }, { 0, 6.9, 11.4, 3.6, 0.3 } }, WHITE, "#cfd7de")
				K:at(CF(s * 2.2, 3.4, -2.2) * ANG(0, 0, rad(s * -57)), function()
					box(K, STEEL2, 0, 0, 0, 0.3, 10.6, 0.5)
				end)
				K:at(CF(s * 1.6, 3.2, -1) * ANG(0, 0, rad(s * -140)), function()
					box(K, STEEL2, 0, 0, 0, 0.3, 3, 0.6)
				end)
				tyre(K, s * 3.7, 0.9, -1, 0.9, 0.7)
			end
			cyl(K, STEEL2, 0, 0.8, -10.4, 0.16, 2.8, 8)
			tyre(K, 0, 0.75, -10.4, 0.75, 0.5)
			fin(K, 0, { { 11.4, 13.4, 2.6, 0.14 }, { 6.6, 9.6, 5.6, 0.2 } }, col)
			pod(K, 0, 4.8, { { -14.6, 0.08 }, { -13.4, 0.6 } }, 12, col, true)
			for q = 0, 1 do
				K:at(CF(0, 4.8, -13.7) * ANG(0, 0, rad(q * 180 + 24)), function()
					box(K, DARK, 0, 0.3, 0, 0.5, 3.4, 0.14)
					box(K, GOLD, 0, 3.7, 0, 0.5, 0.4, 0.15)
				end)
			end
			return K
		end
	end

	-- THE HANGAR --------------------------------------------------------------------------------------------------------
	-- inside: x -77..77, z 41..145, 38 high; office x 48..77, z 104..145, 13 high, its door in the wall x = 48 at z 112
	local function crate(K, x, y, z, w, h, d, col, yaw)
		K:at(CF(x, y, z) * ANG(0, rad(yaw or 0), 0), function()
			solid(K, col, 0, 0, 0, w, h, d)
			local dark = "#" .. Color3.fromHex(col):Lerp(Color3.new(), 0.25):ToHex()
			for _, a in { -1, 1 } do
				for _, b in { -1, 1 } do
					box(K, dark, a * (w / 2 - 0.2), 0, b * (d / 2 + 0.03), 0.4, h, 0.08)
					box(K, dark, a * (w / 2 + 0.03), 0, b * (d / 2 - 0.2), 0.08, h, 0.4)
				end
				box(K, dark, 0, h - 0.4, a * (d / 2 + 0.03), w, 0.4, 0.08)
				box(K, dark, 0, 0, a * (d / 2 + 0.03), w, 0.4, 0.08)
				box(K, dark, a * (w / 2 + 0.03), h - 0.4, 0, 0.08, 0.4, d)
			end
		end)
	end
	-- pallet racking along x, bays of 12, three shelves, looking to -z
	local function rack(K, bays, seed)
		local rng = Random.new(seed)
		local l = bays * 12
		for i = 0, bays do
			for _, z in { 0.4, 5 } do
				solid(K, "#23559c", -l / 2 + i * 12, 0, z, 0.6, 24, 0.6)
			end
			for q = 0, 5 do
				K:at(CF(-l / 2 + i * 12, 2 + q * 3.6, 2.7) * ANG(rad(if q % 2 == 0 then 38 else -38), 0, 0), function()
					box(K, "#2f68b8", 0, 0, 0, 0.2, 0.2, 5.4)
				end)
			end
		end
		for _, y in { 0.3, 8, 16 } do
			for _, z in { 0.4, 5 } do
				box(K, ORANGE, 0, y - 0.3, z, l, 0.8, 0.4)
			end
			hang(K, "#a4afbb", 0, y + 0.4, 2.7, l, 0.14, 5)
			for i = 0, bays - 1 do
				local x = -l / 2 + i * 12 + 0.8
				while x < -l / 2 + i * 12 + 9.4 do
					local w = rng:NextNumber(2.6, 4.6)
					if rng:NextNumber() < 0.84 then
						crate(K, x + w / 2, y + 0.54, 2.6, w - 0.3, rng:NextNumber(2.4, 5.8), 4, ({ "#b98d58", "#a87c49", "#c9a36c", "#2f7f86", "#8d99a5", "#c96a2c", "#3a5f9e" })[rng:NextInteger(1, 7)], 0)
					end
					x += w + 0.2
				end
			end
		end
	end
	function T.AF_Hangar(MK)
		local K = I.begin(MK, "AF_Hangar")
		K:size(156, 106, 42)
		local function dress(l, h, cut)
			box(K, "#dfe5ea", 0, 0, -0.1, l, h, 0.2)
			box(K, TEAL2, 0, 0, -0.18, l, 7, 0.3)
			box(K, GOLD, 0, 7, -0.2, l, 0.5, 0.4)
			for i = 0, math.floor(l / 2) - 1 do
				box(K, "#cdd5dc", -l / 2 + 1 + i * 2, 7.5, -0.26, 0.7, h - 7.5, 0.16)
			end
			for i = 0, math.floor(l / 18 + 0.5) do
				box(K, "#39465a", math.clamp(-l / 2 + i * 18, -l / 2 + 0.6, l / 2 - 0.6), 0, -0.8, 1.2, h, 1.6)
			end
			_ = cut
		end
		K:at(CF(0, 0, 145), function()
			dress(154, 38)
			box(K, TEAL, -14, 20, -1.7, 72, 11, 0.5)
			box(K, GOLD, -14, 19.4, -1.7, 72, 0.6, 0.7)
			K:sign("PELICAN CARGO", -14, 25.6, -2.1, 62, 7, "f", { ink = "#ffffff", font = "Michroma" })
		end)
		for _, s in { -1, 1 } do
			K:at(CF(s * 77, 0, 93) * ANG(0, rad(90 * s), 0), function()
				dress(104, 38)
			end)
		end
		-- a painted floor: slabs, lanes, bays
		for a = 0, 10 do
			for b = 0, 7 do
				box(K, if (a + b) % 2 == 0 then "#a5adb6" else "#9fa7b0", -70 + a * 14, 0.1, 47.6 + b * 13, 13.86, 0.06, 12.86)
			end
		end
		for _, x in { -14, 14 } do
			box(K, GOLD, x, 0.18, 84, 0.6, 0.02, 84)
		end
		K:at(CF(0, 0.2, 42.6), function()
			hazard(K, 100, 2.4)
		end)
		for _, q in { { -44, 74, 44, 40 }, { 42, 74, 40, 40 } } do
			for _, s in { -1, 1 } do
				box(K, WHITE, q[1] + s * q[3] / 2, 0.18, q[2], 0.4, 0.02, q[4])
				box(K, WHITE, q[1], 0.18, q[2] + s * q[4] / 2, q[3], 0.02, 0.4)
			end
		end
		K:layer("deco")
		for _, s in { -1, 1 } do -- arrows on the lane
			for z = 60, 120, 30 do
				K:color(WHITE)
				tri(K, V(-1.6, 0.21, z), V(1.6, 0.21, z), V(0, 0.21, z + s * 2.4), V(0, 1, 0))
			end
		end
		-- racks at the back left, and along the left wall
		K:at(CF(-26, 0, 143) * ANG(0, 0, 0) * CF(0, 0, -6), function()
			rack(K, 5, 3)
		end)
		K:at(CF(-75.4, 0, 122) * ANG(0, rad(-90), 0) * CF(0, 0, -6), function()
			rack(K, 3, 8)
		end)
		-- the workshop at the right: an engine on its stand, benches, a tool chest
		K:at(CF(44, 0, 78) * ANG(0, rad(30), 0), function()
			for _, z in { -4, 4 } do
				for _, s in { -1, 1 } do
					K:at(CF(s * 2.6, 0, z) * ANG(0, 0, rad(s * 18)), function()
						box(K, GOLD, 0, 0.6, 0, 0.6, 5, 0.6)
					end)
					tyre(K, s * 2.8, 0.6, z, 0.6, 0.5)
				end
				box(K, GOLD, 0, 1.4, z, 5.4, 0.5, 0.5)
			end
			box(K, GOLD, 0, 1.4, 0, 0.6, 0.5, 8)
			solid(K, STEEL, 0, 4.4, 0, 3.6, 3.6, 8)
			pod(K, 0, 6.4, { { -7, 1.4 }, { -6.4, 2 }, { -3, 2.3 }, { 1, 2.3 }, { 4, 1.7 }, { 7, 1.1 } }, 22, STEEL2, true)
			for i = 0, 5 do
				K:at(CF(0, 6.4, -3 + i * 1.3), function()
					pod(K, 0, 0, { { 0, 2.44 }, { 0.3, 2.44 } }, 22, if i % 2 == 0 then "#c98a4a" else DARK, true)
				end)
			end
			for i = 0, 7 do
				K:at(CF(0, 6.4, 0) * ANG(0, 0, rad(i * 45)), function()
					box(K, if i % 2 == 0 then "#b0452f" else "#39465a", 0, 2.2, 0.6, 0.3, 0.5, 6)
				end)
			end
			prop(K, 0, 6.4, -7.2, 5.4, 4, 45)
		end)
		K:at(CF(76, 0, 72) * ANG(0, rad(90), 0), function()
			for i = 0, 1 do
				local x = -14 + i * 24
				solid(K, WOOD, x, 3.2, -2.8, 18, 0.4, 4, { bottom = true })
				for _, s in { -1, 1 } do
					solid(K, "#39465a", x + s * 7.6, 0, -2.8, 2.6, 3.2, 3.6)
				end
				box(K, "#39465a", x, 5, -0.6, 18, 6, 0.4)
				for q = 0, 11 do
					box(K, ({ RED, STEEL2, "#24386a", GOLD })[q % 4 + 1], x - 8 + q * 1.45, 7.4 - (q % 3) * 0.7, -0.9, 0.3, 2.2 + (q % 3) * 0.7, 0.2)
				end
				I.deskLamp(K, x - 7, 3.6, -2.4, 180)
				box(K, RED, x + 4, 3.6, -2.6, 3, 1.6, 1.8)
				box(K, STEEL2, x + 4, 5.2, -2.6, 1.6, 0.4, 0.3)
				cyl(K, "#2f7f86", x, 3.6, -2.4, 0.5, 1.4, 12)
			end
			for i = 0, 1 do -- a roll cabinet
				solid(K, RED, 0 + i * 0, 0.6, -2.4, 5, 5.4, 3)
			end
			for i = 0, 5 do
				box(K, "#b22c20", 0, 1 + i * 0.82, -3.94, 4.6, 0.7, 0.08)
				box(K, STEEL2, 0, 1.3 + i * 0.82, -4, 3.6, 0.12, 0.1)
			end
		end)
		for i, q in { { 62, 52 }, { 65.6, 53.4 }, { 63, 56 }, { -70, 50 }, { -66.6, 51.4 } } do -- drums
			K:layer("solid"):color(({ "#2f5f9e", RED, "#2f7f86", GOLD, "#2f5f9e" })[i]):cyl(q[1], 0.1, q[2], 1.6, 4.4, 20)
			for _, y in { 1.4, 2.9 } do
				I.hoop(K, DARK, q[1], y, q[2], 1.62, 0.1, 0.14, 20)
			end
			cyl(K, STEEL2, q[1], 4.5, q[2], 1.4, 0.08, 20)
		end
		-- crates stacked near the lane
		for i, q in { { -66, 0, 92, 7, 6, 7, 6 }, { -58, 0, 95, 6, 5, 6, -9 }, { -65, 6, 92, 5, 4, 5, 20 }, { 22, 0, 132, 7, 6, 7, 5 }, { 29.6, 0, 134, 6, 6, 6, -4 }, { 23, 6, 133, 6, 5, 6, 12 }, { 36.4, 0, 131, 5, 4, 5, 14 }, { 20, 0, 58, 5, 4, 5, -12 } } do
			crate(K, q[1], q[2] + 0.1, q[3], q[4], q[5], q[6], if i % 3 == 0 then "#4c5a3c" else (if i % 2 == 0 then "#b98d58" else "#a87c49"), q[7])
		end
		-- a travelling crane
		for _, s in { -1, 1 } do
			hang(K, GOLD, s * 74.6, 30, 93, 1.6, 1.4, 103)
		end
		hang(K, GOLD, 0, 31.4, 88, 150, 2.4, 2)
		hang(K, DARK, 0, 31, 88, 150, 0.4, 2.6)
		hang(K, RED, -18, 28.6, 88, 5, 2.8, 4)
		cyl(K, DARK, -18, 20.4, 88, 0.1, 8.4, 6)
		hang(K, GOLD, -18, 18.8, 88, 1.2, 1.8, 1.2)
		I.hoop(K, STEEL2, -18, 18, 88, 0.01, 0.3, 0.3, 8)
		K:sign("5 T", -18, 30, 85.9, 3, 1.4, "f", { ink = "#ffffff" })
		-- lamps on rods
		for _, x in { -54, -18, 18, 54 } do
			for _, z in { 56, 100 } do
				cyl(K, DARK, x, 33, z, 0.1, 6, 6)
				cyl(K, TEAL2, x, 31.6, z, 2.6, 1.8, 20, { r2 = 0.8 })
				K:layer("neon"):color("#fff1d6"):cyl(x, 31.4, z, 2.2, 0.2, 20, { bottom = true })
			end
		end
		-- the office: a box of its own with windows on the hangar
		local OX, OZ = 48, 104
		local function clad(l, x0, x1)
			box(K, "#e9edf1", (x0 + x1) / 2, 0, -0.1, x1 - x0, 13.4, 0.2)
			box(K, TEAL, (x0 + x1) / 2, 0, -0.16, x1 - x0, 3.2, 0.3)
			box(K, GOLD, (x0 + x1) / 2, 3.2, -0.18, x1 - x0, 0.3, 0.4)
			_ = l
		end
		K:at(CF(OX + 14.5, 0, OZ - 0.5), function()
			clad(29, -15, 14.5)
			box(K, DARK, 1, 4.6, -0.3, 22, 6, 0.4)
			neon(K, "#9fd0dc", 1, 4.9, -0.36, 21.4, 5.4, 0.4)
			for i = 0, 10 do
				box(K, "#d5dde4", 1, 5.2 + i * 0.48, -0.6, 21.2, 0.12, 0.1)
			end
			K:sign("CARGO OFFICE", 0, 12, -0.5, 14, 1.4, "f", { ink = "#0a5f68", font = "Michroma" })
		end)
		K:at(CF(OX - 0.5, 0, 124.5) * ANG(0, rad(90), 0), function() -- seen from the hangar; local x runs to -z
			clad(41, -20.5, 9.4)
			clad(41, 15.6, 21)
			hang(K, "#e9edf1", 12.5, 9.2, -0.1, 6.4, 4.2, 0.2)
			for _, s in { -1, 1 } do
				box(K, GOLD, 12.5 + s * 3.2, 0, -0.3, 0.4, 9.4, 0.5)
			end
			hang(K, GOLD, 12.5, 9.2, -0.3, 6.8, 0.4, 0.5)
			box(K, DARK, -6, 4.6, -0.3, 20, 6, 0.4)
			neon(K, "#9fd0dc", -6, 4.9, -0.36, 19.4, 5.4, 0.4)
			for i = 0, 10 do
				box(K, "#d5dde4", -6, 5.2 + i * 0.48, -0.6, 19.2, 0.12, 0.1)
			end
		end)
		for i = 0, 8 do -- boxes and a rail on its roof
			box(K, GOLD, OX, 13.8, OZ + 1 + i * 5, 0.2, 3, 0.2)
			box(K, GOLD, OX + 0.4 + i * 3.4, 13.8, OZ, 0.2, 3, 0.2)
		end
		box(K, GOLD, OX, 16.6, OZ + 20.5, 0.24, 0.24, 41)
		box(K, GOLD, OX + 14, 16.6, OZ, 28, 0.24, 0.24)
		crate(K, 62, 13.8, 118, 6, 4, 6, "#b98d58", 10)
		crate(K, 70, 13.8, 130, 7, 5, 7, "#a87c49", -6)
		crate(K, 58, 13.8, 134, 5, 5, 5, "#2f7f86", 4)
		-- inside the office
		I.planks(K, 49, 77, 104.6, 145, 0.2, 1.4, { "#8a6a4a", "#7d5f42", "#95744f" }, 3)
		for _, q in { { 0, 145, 0, 28, 63 }, { 0, 104.5, 180, 28, 63 } } do
			K:at(CF(q[5], 0, q[2]) * ANG(0, rad(q[3]), 0), function()
				box(K, "#e6e0d2", 0, 0, -0.3, q[4], 12.6, 0.3)
				box(K, TEAL2, 0, 0, -0.4, q[4], 3, 0.4)
			end)
		end
		K:at(CF(76.8, 0, 124.5) * ANG(0, rad(90), 0), function()
			box(K, "#e6e0d2", 0, 0, -0.3, 40.4, 12.6, 0.3)
			box(K, TEAL2, 0, 0, -0.4, 40.4, 3, 0.4)
			-- the map of routes
			box(K, WOOD, 6.4, 4.6, -0.6, 14, 6.6, 0.3)
			box(K, "#9fd3e0", 6.4, 4.9, -0.7, 13.4, 6, 0.3)
			for i, p in { { 2.4, 7.6, 1.5, 1 }, { 5.8, 8.4, 1.8, 1.2 }, { 10, 7, 1.9, 1.5 }, { 4.8, 6, 1, 0.7 } } do
				K:layer("deco"):color(if i % 2 == 0 then "#8fbf7a" else "#a8cc88"):blob(p[1], p[2], -0.86, p[3], p[4], 0.08, i, 0.2)
			end
			for i = 0, 2 do
				K:at(CF(5.8, 8.4, -0.98) * ANG(0, 0, rad(({ 205, 338, 262 })[i + 1])), function()
					box(K, RED, 2, 0, 0, 4, 0.1, 0.04)
				end)
			end
			for i = 0, 3 do -- lockers
				solid(K, if i % 2 == 0 then "#3f7f9e" else "#4c8fae", -17 + i * 2.7, 0, -1.5, 2.6, 8, 2.2)
				for q = 0, 2 do
					box(K, "#23486a", -17 + i * 2.7, 6.4 + q * 0.4, -2.64, 1.4, 0.16, 0.06)
				end
			end
		end)
		solid(K, WOOD, 68, 3, 126, 5, 0.4, 14, { bottom = true })
		for _, s in { -1, 1 } do
			solid(K, WOOD2, 68, 0.2, 126 + s * 5.6, 4.6, 2.8, 2.4)
		end
		I.officeChair(K, 72.6, 0.2, 126, -90, "#2f6d5c")
		I.keyboard(K, 69.4, 3.42, 126, -90)
		I.deskLamp(K, 67.4, 3.4, 121, 90)
		for i = 0, 4 do
			box(K, if i % 2 == 0 then "#f4efe4" else "#dfe7c9", 68.4 + (i % 2) * 0.3, 3.42 + i * 0.06, 130.4, 1.6, 0.06, 1.2)
		end
		cyl(K, WHITE, 67.4, 3.4, 129, 0.3, 0.6, 12)
		I.sofa(K, 60, 0.2, 142, 0, 3, "#2f6d5c", { throw = GOLD })
		I.palm(K, 74, 0.2, 142, 7, TEAL2, 6)
		solid(K, "#8792a3", 52, 0.2, 143, 4, 6, 2.6)
		for i = 0, 3 do
			box(K, "#a4afbb", 52, 0.5 + i * 1.44, 141.6, 3.6, 1.26, 0.14)
			box(K, DARK, 52, 1.1 + i * 1.44, 141.5, 1, 0.14, 0.1)
		end
		I.rug(K, 62, 0.2, 128, 9, 12, { "#0a5f68", GOLD, "#0a5f68" })
		neon(K, "#fff1d6", 62, 12.5, 124, 3, 0.16, 16)
		return K
	end
	function T.AF_Terminal(MK) -- the manifest, on the office desk; seen from -x ... the clerk sits at +x
		local K = I.begin(MK, "AF_Terminal")
		K:size(2, 5, 3.4)
		box(K, DARK, 0, 0, 0, 1.2, 0.2, 2)
		box(K, DARK, 0, 0.2, 0, 0.3, 0.8, 0.4)
		box(K, DARK, 0, 0.8, 0, 0.36, 2.6, 4.2)
		for _, s in { -1, 1 } do
			neon(K, "#0f3a46", s * 0.2, 0.95, 0, 0.06, 2.3, 3.9)
			for i = 0, 5 do
				neon(K, if i == 3 then "#ffd23b" else "#7fe3ec", s * 0.24, 2.8 - i * 0.34, (i % 3) * 0.2 - 0.3, 0.05, 0.14, 2.6 - (i % 3) * 0.4)
			end
		end
		return K
	end

	-- THE TRAIN ---------------------------------------------------------------------------------------------------------
	-- every piece is drawn round the middle of its car, front to +X; the ground is y = 0, the deck's top y 5.6
	local D = 5.6
	local function bogies(K)
		for _, bx in { -19, 19 } do
			for _, s in { -1, 1 } do
				box(K, "#2f3442", bx, 1.7, s * 3.9, 11, 1.1, 0.6)
				box(K, "#454c5e", bx, 2.7, s * 3.95, 4, 0.9, 0.7)
				for _, wx in { -3.4, 3.4 } do
					K:at(CF(bx + wx, 2.6, s * 3.2) * ANG(0, rad(90), 0), function()
						K:layer("deco"):color(STEEL):wheel(0, 0, 0, 1.45, 0.8, 22)
						K:color("#5d6779"):wheel(0, 0, 0, 1.05, 0.9, 16)
						K:color(DARK):wheel(0, 0, 0, 0.4, 1.6, 10)
					end)
					box(K, GOLD, bx + wx, 2.2, s * 4.3, 0.9, 0.9, 0.24)
				end
				for q = -1, 1 do -- springs
					cyl(K, "#c9562f", bx + q * 0.9, 1.9, s * 4.3, 0.34, 1.3, 8)
				end
			end
			box(K, "#2f3442", bx, 2.2, 0, 3, 1, 7)
		end
	end
	local function under(K, l, col)
		hang(K, col, 0, D - 1.4, 0, l, 1.34, 15.6)
		for _, s in { -1, 1 } do
			box(K, "#2f3442", 0, D - 2.4, s * 7.4, l, 1.6, 0.7)
			box(K, GOLD, 0, D - 1.1, s * 7.84, l, 0.36, 0.1)
			box(K, "#2f3442", s * (l / 2 + 0.7), D - 2.2, 0, 1.6, 1, 1.4) -- couplers
			box(K, STEEL, s * (l / 2 + 1.4), D - 2.4, 0, 0.8, 1.4, 1.9)
			for _, q in { -1, 1 } do -- steps
				for i = 0, 2 do
					box(K, STEEL2, s * (l / 2 - 1.2), 1.4 + i * 1.2, q * 7.7, 1.9, 0.16, 0.7)
				end
				box(K, "#2f3442", s * (l / 2 - 0.3), 1.4, q * 7.7, 0.14, 4, 0.6)
				box(K, "#2f3442", s * (l / 2 - 2.1), 1.4, q * 7.7, 0.14, 4, 0.6)
			end
		end
		box(K, "#2f3442", 0, 2.4, 0, 14, 1.8, 5)
		bogies(K)
	end
	local function rail(K, x0, x1, z, y, h)
		local n = math.max(1, math.floor((x1 - x0) / 5 + 0.5))
		for i = 0, n do
			box(K, GOLD, x0 + (x1 - x0) * i / n, y, z, 0.16, h, 0.16)
		end
		for _, q in { h, h / 2 } do
			box(K, GOLD, (x0 + x1) / 2, y + q - 0.1, z, x1 - x0, 0.14, 0.14)
		end
	end
	function T.FT_Loco(MK)
		local K = I.begin(MK, "FT_Loco")
		K:size(62, 17, 20)
		under(K, 58, TEAL2)
		K:layer("deco"):color(STEEL):wheel(-1, 2.8, 0, 1.9, 16, 24) -- the tank
		for _, x in { -7, -1, 5 } do
			K:color(DARK):wheel(x, 2.8, 0, 1.96, 0.4, 24)
		end
		-- the long hood
		K:layer("deco"):color(TEAL):box(-8.5, D, 0, 37, 7.6, 9)
		K:box(-8.5, D + 7.6, 0, 37, 1.4, 9, { taper = 0.9 })
		for _, s in { -1, 1 } do
			box(K, GOLD, -8.5, D + 3.4, s * 4.52, 37.04, 1.6, 0.08)
			box(K, CREAM, -8.5, D + 5.1, s * 4.52, 37.04, 0.3, 0.08)
			box(K, CREAM, -8.5, D + 3, s * 4.52, 37.04, 0.3, 0.08)
			for i = 0, 4 do -- doors with handles
				box(K, TEAL2, -10 + i * 4, D + 0.6, s * 4.54, 3.5, 2.2, 0.1)
				box(K, STEEL2, -8.8 + i * 4, D + 1.5, s * 4.64, 0.2, 0.7, 0.12)
			end
			for g = 0, 1 do -- radiator grilles
				box(K, DARK, -24 + g * 7.4, D + 5.6, s * 4.54, 6.6, 1.9, 0.12)
				for i = 0, 5 do
					box(K, STEEL, -24 + g * 7.4, D + 5.7 + i * 0.3, s * 4.62, 6.4, 0.1, 0.14)
				end
			end
			for i = 0, 11 do
				box(K, DARK, -4 + i * 0.9, D + 6, s * 4.54, 0.5, 1.2, 0.1)
			end
			K:sign("SOUTH SHORE", -9, D + 4.25, s * 4.64, 15, 1.5, if s > 0 then "k" else "f", { ink = "#0a4650", font = "Michroma" })
			rail(K, -28.4, 8, s * 7.2, D, 3.2)
			rail(K, 20, 28.2, s * 7.2, D, 3.2)
		end
		for i = 0, 3 do -- fans on the roof
			local x = -22 + i * 7
			cyl(K, DARK, x, D + 9, 0, 2.4, 0.5, 24)
			I.hoop(K, STEEL2, x, D + 9.1, 0, 2.4, 0.3, 0.5, 24)
			for b = 0, 5 do
				K:at(CF(x, D + 9.52, 0) * ANG(0, rad(b * 60), 0), function()
					box(K, STEEL, 0, 0, 1.2, 0.5, 0.06, 2.1)
				end)
			end
		end
		for i = 0, 1 do
			cyl(K, "#5b4a40", 4 + i * 2, D + 8.8, 0, 0.6, 1.8, 12)
			cyl(K, DARK, 4 + i * 2, D + 10.6, 0, 0.5, 0.04, 12)
		end
		-- the cab
		box(K, TEAL, 14.5, D, 0, 11, 6.6, 12.4)
		box(K, GOLD, 14.5, D + 3.4, 0, 11.1, 1.6, 12.5)
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(K, TEAL, 14.5 + a * 5.1, D + 6.6, b * 5.8, 0.8, 4.4, 0.8)
			end
			box(K, "#16263d", 14.5, D + 6.6, a * 6, 9.4, 4.2, 0.2)
			box(K, TEAL, 14.5, D + 6.6, a * 6.05, 0.5, 4.2, 0.3)
			box(K, "#16263d", 14.5 + a * 5.2, D + 6.6, 0, 0.2, 4.2, 10.8)
			box(K, TEAL, 14.5 + a * 5.26, D + 6.6, 0, 0.3, 4.2, 0.6)
			box(K, STEEL2, 14.5 - 4, D + 0.8, a * 6.3, 0.14, 5, 0.14) -- door, grab bars
			box(K, TEAL2, 14.5 - 2, D + 0.3, a * 6.24, 3, 6, 0.14)
			box(K, WHITE, 14.5 + 6.2, D + 7.6, a * 6.4, 0.2, 1.8, 0.9) -- mirrors
			K:sign("88", 14.5 + 2.4, D + 1.8, a * 6.34, 3.4, 2, if a > 0 then "k" else "f", { ink = "#f2b233", font = "Michroma" })
		end
		hang(K, CREAM, 14.5, D + 11, 0, 12.6, 0.6, 13.6)
		box(K, TEAL, 14.5, D + 11.6, 0, 11, 0.6, 11.6)
		neon(K, "#ff8a2a", 14.5, D + 12.2, 0, 0.8, 0.8, 0.8)
		for q = -1, 1 do -- horns
			K:at(CF(17.4, D + 12.5, q * 0.6) * ANG(0, 0, rad(-90)), function()
				cyl(K, GOLD, 0, 0, 0, 0.12, 2, 10, { r2 = 0.34 })
			end)
		end
		neon(K, "#fff3d0", 20.3, D + 11.2, 0, 0.16, 0.5, 4)
		-- the nose
		K:layer("deco"):color(TEAL):box(23.5, D, 0, 7.2, 5.4, 9.4)
		K:box(23, D + 5.4, 0, 6.2, 1, 9.4, { taper = 0.8 })
		box(K, GOLD, 23.5, D + 3.4, 0, 7.3, 1.6, 9.5)
		for _, z in { -3, 3 } do
			K:color(DARK):wheel(27.1, D + 4.3, z, 1, 0.5, 18)
			K:layer("neon"):color("#fff3d0"):wheel(27.3, D + 4.3, z, 0.74, 0.3, 18)
			K:layer("neon"):color("#ff4a38"):wheel(27.2, D + 1.6, z * 1.2, 0.4, 0.2, 14)
			K:layer("deco")
		end
		K:sign("88", 27.24, D + 1.7, 0, 3, 1.8, "r", { ink = "#f2b233", font = "Michroma" })
		for i = 0, 8 do -- the plough
			K:at(CF(29.4 - abs(i - 4) * 0.42, 0.8, (i - 4) * 1.6) * ANG(0, 0, rad(-20)), function()
				box(K, if i % 2 == 0 then RED else WHITE, 0, 0, 0, 0.6, 3.4, 1.5)
			end)
		end
		return K
	end
	local function planked(K)
		for i = 0, 27 do
			box(K, ({ WOOD, WOOD2, "#94643c" })[i * 7 % 3 + 1], -28 + i * 2.074, D - 0.06, 0, 1.96, 0.14, 15.2)
		end
		box(K, "#2f3442", 0, D, -7.7, 58, 0.5, 0.7)
		for i = 0, 8 do
			box(K, "#2f3442", -28 + i * 7, D, -7.8, 0.6, 3.8, 0.8)
			box(K, GOLD, -28 + i * 7, D + 3.8, -7.8, 0.7, 0.24, 0.9)
		end
		for _, y in { 1.2, 2.8 } do
			box(K, "#c9562f", 0, D + y, -7.6, 58, 0.5, 0.3)
		end
	end
	function T.FT_FlatA(MK) -- a machine under a tarpaulin at x = 20
		local K = I.begin(MK, "FT_FlatA")
		K:size(60, 17, 14)
		under(K, 58, "#a8492e")
		planked(K)
		K:at(CF(20, D, 0), function()
			K:layer("deco"):color("#5f7048"):box(0, 0, 0, 12, 3.2, 10, { taper = 0.96 })
			K:color("#6b7d52"):box(-0.6, 3.2, 0, 11, 1.9, 9.4, { taper = 0.74 })
			for i = -2, 2 do
				box(K, "#4f5e3b", i * 2.6, 0, 5.02, 0.3, 3, 0.2)
				box(K, "#4f5e3b", i * 2.6, 0, -5.02, 0.3, 3, 0.2)
			end
			for _, x in { -3.6, 3.6 } do
				box(K, GOLD, x, 0, 0, 0.3, 3.3, 10.4)
				box(K, GOLD, x * 0.9, 3.2, 0, 0.3, 1.94, 8.6)
			end
		end)
		for i = 0, 2 do -- coils of rope
			I.hoop(K, "#c9b48a", -24, D + 0.1 + i * 0.4, 5, 1.4, 0.5, 0.36, 18)
		end
		return K
	end
	function T.FT_FlatB(MK) -- cable drums at x = -22
		local K = I.begin(MK, "FT_FlatB")
		K:size(60, 17, 14)
		under(K, 58, "#a8492e")
		planked(K)
		for i, q in { { -24, -2.6 }, { -24, 2.6 }, { -18.6, 0 } } do
			K:at(CF(q[1], D + 3, q[2]) * ANG(0, rad(90), 0), function()
				for _, s in { -1, 1 } do
					K:layer("deco"):color(WOOD):wheel(s * 1.9, 0, 0, 3, 0.4, 22)
					K:color(WOOD2):wheel(s * 2.1, 0, 0, 0.8, 0.3, 12)
				end
				K:color(({ "#23283a", ORANGE, "#2f5f9e" })[i]):wheel(0, 0, 0, 2.3, 3.6, 22)
			end)
			box(K, WOOD2, q[1] + 2.4, D, q[2], 0.9, 0.7, 4)
			box(K, WOOD2, q[1] - 2.4, D, q[2], 0.9, 0.7, 4)
		end
		return K
	end
	function T.FT_Vault(MK) -- the armoured car: walls z +-7.2, open ends 6 wide and 8.4 high at x +-26.6
		local K = I.begin(MK, "FT_Vault")
		K:size(60, 17, 20)
		under(K, 58, "#2f3442")
		local NAVY, PLATE = "#2b3650", "#3a4766"
		for _, s in { -1, 1 } do
			K:at(CF(0, D, s * 7.7) * ANG(0, if s > 0 then pi else 0, 0), function() -- seen from outside
				box(K, NAVY, 0, 0, 0.1, 54, 11, 0.4)
				for i = -4, 4 do
					box(K, PLATE, i * 6, 0.5, -0.2, 5.3, 10, 0.3)
					box(K, "#4a5878", i * 6, 1.1, -0.36, 4.5, 8.8, 0.12)
					for q = 0, 3 do
						for _, e in { -1, 1 } do
							if q % 3 ~= 0 and math.abs(i * 6 + e * 2.44) < 15 then
								continue -- the name stands here
							end
							K:at(CF(i * 6 + e * 2.44, 1 + q * 3, -0.34) * ANG(rad(-90), 0, 0), function()
								cyl(K, STEEL2, 0, 0, 0, 0.17, 0.12, 6)
							end)
						end
					end
				end
				box(K, GOLD, 0, 8.4, -0.44, 54.2, 0.8, 0.2)
				box(K, GOLD, 0, 1, -0.44, 54.2, 0.4, 0.2)
				K:sign("VERANO MINT", 0, 5, -0.52, 26, 3.2, "f", { ink = "#f2c94c", font = "Michroma" })
				for _, x in { -18, 18 } do
					K:at(CF(x, 5, -0.4) * ANG(rad(-90), 0, 0), function()
						cyl(K, GOLD, 0, 0, 0, 1.9, 0.2, 24)
						cyl(K, NAVY, 0, 0.2, 0, 1.6, 0.06, 24)
						cyl(K, GOLD, 0, 0.26, 0, 1, 0.06, 5)
					end)
				end
			end)
			-- inside: deposit lockers and a rail of light
			K:at(CF(0, D, s * 6.7) * ANG(0, if s > 0 then 0 else pi, 0), function()
				P.boxes(K, 53, 8.6, 5 + s)
				box(K, "#39465a", 0, 8.6, -0.2, 53, 2.4, 0.4)
				neon(K, "#dff0ff", 0, 9.2, -0.46, 50, 0.2, 0.1)
			end)
			-- the ends
			for _, z in { -5.1, 5.1 } do
				box(K, NAVY, s * 26.6, D, z, 1.1, 11, 4.3)
				box(K, PLATE, s * 27.2, D + 0.6, z, 0.2, 9.6, 3.2)
			end
			hang(K, NAVY, s * 26.6, D + 8.4, 0, 1.1, 2.6, 6)
			for _, z in { -3.05, 3.05 } do
				box(K, GOLD, s * 26.6, D, z, 1.4, 8.6, 0.24)
			end
			hang(K, GOLD, s * 26.6, D + 8.4, 0, 1.4, 0.24, 6.3)
			neon(K, "#ff4a38", s * 27.3, D + 9.6, 0, 0.2, 0.6, 1.2)
			K:at(CF(s * 28, D + 0.02, 0) * ANG(0, rad(90), 0), function()
				hazard(K, 14, 1.6)
			end)
		end
		hang(K, NAVY, 0, D + 11, 0, 55.4, 0.9, 16)
		box(K, PLATE, 0, D + 11.9, 0, 50, 0.4, 11)
		for i = -2, 2 do
			box(K, STEEL, i * 10, D + 12.3, 0, 4, 0.7, 4)
			for q = 0, 4 do
				box(K, DARK, i * 10, D + 13, -1.5 + q * 0.75, 3.4, 0.06, 0.3)
			end
		end
		for i = 0, 26 do
			box(K, if i % 2 == 0 then "#6b7789" else "#626e80", -26 + i * 2, D - 0.04, 0, 1.94, 0.1, 13.6)
		end
		for i = -1, 1 do
			neon(K, "#dff0ff", i * 16, D + 10.8, 0, 6, 0.16, 1.4)
		end
		for i = 0, 5 do -- racks for the bullion
			local x, z = -15 + (i % 3) * 15, if i < 3 then -4.6 else 4.6
			box(K, "#2f3442", x, D, z, 6, 1.1, 3.4)
			box(K, GOLD, x, D + 1.1, z, 6.1, 0.1, 3.5)
		end
		return K
	end
	function T.FT_Hatch(MK, open) -- a plate door across x, 6 wide, 8.4 high
		local K = I.begin(MK, "FT_Hatch" .. (if open then "Cut" else ""))
		K:size(2, 6.4, 8.6)
		local function leaf(z)
			box(K, "#6b7789", 0, 0, z, 0.7, 8.3, 5.9)
			for _, s in { -1, 1 } do
				box(K, "#8792a3", s * 0.4, 0.4, z, 0.14, 7.5, 5)
				K:layer("deco"):color(GOLD)
				K:wheel(s * 0.6, 4.2, z, 0.5, 0.5, 14)
				for i = 0, 3 do
					K:at(CF(s * 0.7, 4.2, z) * ANG(rad(i * 45), 0, 0), function()
						hang(K, STEEL2, 0, -1.5, 0, 0.2, 3, 0.2)
					end)
				end
				for i = 0, 3 do
					box(K, STEEL2, s * 0.5, 0.9 + i * 2.1, z - 2.2, 0.2, 0.3, 0.3)
					box(K, STEEL2, s * 0.5, 0.9 + i * 2.1, z + 2.2, 0.2, 0.3, 0.3)
				end
			end
		end
		if not open then
			leaf(0)
		else -- hinged at z = -3, thrown back; glowing where it was cut
			K:at(CF(0.4, 0, -3) * ANG(0, rad(100), 0) * CF(0, 0, 3), function()
				leaf(0)
				for i = 0, 6 do
					neon(K, "#ff7a2a", 0, 0.7 + i * 1.1, 2.98, 0.4, 0.8, 0.06)
				end
			end)
		end
		return K
	end
	function T.FT_HatchCut(MK)
		return T.FT_Hatch(MK, true)
	end
	function T.FT_Gold(MK)
		local K = I.begin(MK, "FT_Gold")
		K:size(5.4, 2.8, 1.8)
		P.bars(K, -1.3, 0, 0, 4, 4)
		P.bars(K, 1.3, 0, 0, 4, 5)
		return K
	end
	function T.FT_Flare(MK, lit)
		local K = I.begin(MK, "FT_Flare" .. (if lit then "Lit" else ""))
		K:size(2.4, 2.4, 4)
		box(K, "#2f3442", 0, 0, 0, 2, 0.4, 2)
		box(K, RED, 0, 0.4, 0, 1.7, 1.9, 1.5)
		box(K, WHITE, 0, 0.9, 0, 1.74, 0.5, 1.54)
		K:sign("FLARES", 0, 1.16, 0.8, 1.5, 0.42, "k", { ink = "#d33a2c" })
		if lit then
			K:at(CF(0, 2.3, -0.7) * ANG(rad(-70), 0, 0), function()
				box(K, RED, 0, 0, 0, 1.7, 1.5, 0.14)
			end)
			cyl(K, RED, 0.3, 2.3, 0, 0.14, 1.1, 10)
			K:layer("neon"):color("#ff4a5e"):blob(0.3, 3.7, 0, 0.36, 0.6, 0.36, 2, 0.3)
			K:color("#ffd0a0"):blob(0.3, 3.6, 0, 0.2, 0.36, 0.2, 2, 0.2)
		else
			box(K, "#b22c20", 0, 2.3, 0, 1.8, 0.24, 1.6)
			for i = -1, 1 do
				cyl(K, if i == 0 then ORANGE else RED, i * 0.44, 2.54, 0, 0.16, 0.9, 10)
				cyl(K, WHITE, i * 0.44, 3.44, 0, 0.12, 0.14, 10)
			end
		end
		return K
	end
	function T.FT_FlareLit(MK)
		return T.FT_Flare(MK, true)
	end
	function T.FT_Caboose(MK) -- the house is x -23..7, 12 wide; the rest is an open platform
		local K = I.begin(MK, "FT_Caboose")
		K:size(62, 17, 24)
		local BRICK, BRICK2 = "#b5432f", "#96321f"
		under(K, 58, BRICK2)
		planked(K)
		K:at(CF(-8, D, 0), function()
			box(K, BRICK, 0, 0, 0, 30, 9.6, 12)
			for i = 0, 14 do
				for _, s in { -1, 1 } do
					box(K, BRICK2, -14 + i * 2, 0, s * 6.02, 0.2, 9.6, 0.1)
				end
			end
			for _, s in { -1, 1 } do
				box(K, CREAM, 0, 0.3, s * 6.08, 30.2, 0.4, 0.14)
				box(K, CREAM, 0, 8.8, s * 6.08, 30.2, 0.5, 0.14)
				for i = -1, 1 do
					box(K, CREAM, i * 9, 3.8, s * 6.12, 4.4, 4.2, 0.2)
					neon(K, "#ffd58a", i * 9, 4.1, s * 6.16, 3.8, 3.6, 0.2)
					box(K, CREAM, i * 9, 4.1, s * 6.24, 0.24, 3.6, 0.2)
					box(K, CREAM, i * 9, 5.8, s * 6.24, 3.8, 0.24, 0.2)
				end
				K:sign("SOUTH SHORE", 0, 2.1, s * 6.2, 16, 1.7, if s > 0 then "k" else "f", { ink = "#f3e6cc", font = "Michroma" })
				-- doors at the ends
				box(K, CREAM, s * 15.06, 0, 0, 0.16, 7.4, 3.8)
				box(K, BRICK2, s * 15.1, 0.2, 0, 0.2, 7, 3.2)
				neon(K, "#ffd58a", s * 15.14, 4.2, 0, 0.2, 2.4, 2.2)
				neon(K, "#ff4a38", s * 15.3, 8, 4, 0.4, 0.7, 0.7)
			end
			hang(K, "#39465a", 0, 9.6, 0, 33, 0.6, 14)
			box(K, "#454f63", 0, 10.2, 0, 31, 0.5, 10)
			-- the cupola
			box(K, BRICK, -2, 10.2, 0, 10, 4, 9)
			for _, s in { -1, 1 } do
				neon(K, "#ffd58a", -2, 11.4, s * 4.54, 8, 1.9, 0.1)
				neon(K, "#ffd58a", -2 + s * 5.04, 11.4, 0, 0.1, 1.9, 7)
				for i = -1, 1 do
					box(K, CREAM, -2 + i * 2.7, 11.4, s * 4.6, 0.3, 1.9, 0.14)
				end
			end
			hang(K, "#39465a", -2, 14.2, 0, 12, 0.6, 11)
			cyl(K, DARK, 10, 10.6, 3, 0.7, 3.4, 12)
			cyl(K, DARK, 10, 14, 3, 1.1, 0.5, 12, { r2 = 0.4 })
			for i = 0, 5 do -- a ladder to the roof
				box(K, GOLD, 15.5, 1 + i * 1.6, -4.6, 0.14, 0.14, 1.8)
			end
			for _, z in { -5.5, -3.7 } do
				box(K, GOLD, 15.5, 0, z, 0.16, 10.4, 0.16)
			end
		end)
		rail(K, 8, 28.4, 7.2, D, 3.4)
		K:at(CF(20, D, -4.4), function() -- the brake wheel, a stove, a bench
			cyl(K, STEEL, 6, 0, 0, 0.16, 3.6, 8)
			I.hoop(K, RED, 6, 3.6, 0, 1.3, 0.2, 0.2, 20)
			box(K, RED, 6, 3.6, 0, 2.4, 0.16, 0.16)
			box(K, WOOD, -4, 1.4, -1, 7, 0.3, 1.8)
			box(K, WOOD, -4, 1.7, -1.8, 7, 1.8, 0.24)
			for _, x in { -7, -1 } do
				box(K, "#2f3442", x, 0, -1, 0.3, 1.4, 1.6)
			end
		end)
		for i, q in { { 12, 4.6, 3 }, { 15.4, 5, 2.4 }, { 24, 4.8, 3.2 } } do
			box(K, if i % 2 == 0 then "#b98d58" else "#a87c49", q[1], D, q[2], q[3], q[3] * 0.8, q[3])
			box(K, "#d8c39c", q[1], D, q[2], 0.5, q[3] * 0.8 + 0.02, q[3] + 0.02)
		end
		return K
	end
	function T.FT_Walk(MK) -- the plate over a coupling
		local K = I.begin(MK, "FT_Walk")
		K:size(4, 7, 5)
		hang(K, STEEL, 0, D - 0.6, 0, 4.6, 0.6, 7)
		for i = -3, 3 do
			box(K, STEEL2, i * 0.6, D, 0, 0.16, 0.06, 6.4)
		end
		for _, s in { -1, 1 } do
			for _, x in { -1.9, 1.9 } do
				box(K, GOLD, x, D, s * 3.4, 0.16, 3, 0.16)
			end
			box(K, GOLD, 0, D + 2.7, s * 3.4, 3.9, 0.12, 0.12)
			box(K, GOLD, 0, D + 1.4, s * 3.4, 3.9, 0.12, 0.12)
		end
		return K
	end

	T.LIST = { "AF_Plane", "AF_Hangar", "AF_Crate", "AF_CrateGone", "AF_Barrier", "AF_BarrierUp", "AF_Fence", "AF_Gate", "AF_GateCut", "AF_Guardhouse", "AF_Tug", "AF_Cart", "AF_Loader", "AF_Pod", "AF_Light1", "AF_Light2", "AF_Light3", "AF_Light4", "AF_Terminal",
		"FT_Loco", "FT_FlatA", "FT_FlatB", "FT_Vault", "FT_Hatch", "FT_HatchCut", "FT_Gold", "FT_Flare", "FT_FlareLit", "FT_Caboose", "FT_Walk" }
	function T.build(name, MK)
		return I.split(T[name](MK))
	end
	return T
end
