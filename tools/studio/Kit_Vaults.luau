-- Kit_Vaults: the insides of the bank and the jewelers, and what is taken there (also used by the casino).
-- Drawn in the shell's own space: y = 0 its floor, street at -Z.
--   local V = require(...Kit_Vaults:Clone())(require(...KitInterior:Clone()))   V.build(name, MK) -> K
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi

return function(I)
	local box, hang, solid, neon, glass, cyl = I.box, I.hang, I.solid, I.neon, I.glass, I.cyl
	local T, P = {}, {}
	T.parts = P -- shared with Kit_Casino

	-- a quad that looks towards dir, whatever the order of its corners
	local function face(K, a, b, c, d, dir)
		if (b - a):Cross(c - a):Dot(dir) < 0 then
			a, b, c, d = d, c, b, a
		end
		K:quad(a, b, c, d)
	end
	P.face = face
	local function tri(K, a, b, c, dir)
		if (b - a):Cross(c - a):Dot(dir) < 0 then
			a, b = b, a
		end
		K:tri(a, b, c)
	end
	P.tri = tri

	-- a cut stone, point down; r = radius of its girdle
	function P.gem(K, x, y, z, r, col, col2, n)
		n = n or 8
		local c1 = Color3.fromHex(col)
		local c2 = Color3.fromHex(col2 or "#ffffff")
		local function at(rr, h, i)
			local a = i / n * 2 * pi
			return V(x + cos(a) * rr, y + h, z + sin(a) * rr)
		end
		K:layer("deco")
		for i = 0, n - 1 do
			local mid = V(cos((i + 0.5) / n * 2 * pi), 0.2, sin((i + 0.5) / n * 2 * pi))
			K:color("#" .. c1:Lerp(c2, (i % 3) * 0.28):ToHex())
			face(K, at(r, 0, i), at(r, 0, i + 1), at(r * 0.58, r * 0.36, i + 1), at(r * 0.58, r * 0.36, i), mid)
			K:color("#" .. c1:Lerp(c2, ((i + 1) % 4) * 0.2):ToHex())
			tri(K, at(r, 0, i), at(r, 0, i + 1), V(x, y - r * 0.95, z), mid)
			K:color("#" .. c1:Lerp(c2, 0.62):ToHex())
			tri(K, at(r * 0.58, r * 0.36, i), at(r * 0.58, r * 0.36, i + 1), V(x, y + r * 0.36, z), V(0, 1, 0))
		end
	end

	-- a clock on a wall that looks to -z
	function P.clock(K, x, y, z, r, metal)
		metal = metal or I.GOLD
		K:at(CF(x, y, z) * ANG(rad(-90), 0, 0), function()
			cyl(K, metal, 0, 0, 0, r, 0.3, 40)
			cyl(K, "#f7f1e2", 0, 0.3, 0, r * 0.88, 0.05, 40)
			for i = 0, 11 do
				K:at(ANG(0, rad(i * 30), 0), function()
					box(K, I.INK, 0, 0.35, r * 0.74, r * (if i % 3 == 0 then 0.07 else 0.035), 0.03, r * 0.16)
				end)
			end
			for _, q in { { 55, 0.46, 0.07 }, { -65, 0.7, 0.045 } } do
				K:at(ANG(0, rad(q[1]), 0), function()
					box(K, I.INK, 0, 0.4, r * q[2] / 2, r * q[3], 0.04, r * q[2])
				end)
			end
			cyl(K, metal, 0, 0.38, 0, r * 0.07, 0.1, 12)
		end)
	end

	-- banknotes in banded bricks: nx by nz stacks, up to `high` bricks each
	function P.bills(K, x, y, z, nx, nz, high, seed)
		local rng = Random.new(seed or 1)
		for i = 0, nx - 1 do
			for k = 0, nz - 1 do
				local h = math.max(1, high - rng:NextInteger(0, 2)) * 0.2
				K:at(CF(x + (i - (nx - 1) / 2) * 0.94, y, z + (k - (nz - 1) / 2) * 0.5) * ANG(0, rad(rng:NextNumber(-4, 4)), 0), function()
					box(K, if (i + k) % 2 == 0 then "#7fa878" else "#6d9a6b", 0, 0, 0, 0.86, h, 0.42)
					box(K, "#efe9d2", 0, 0, 0, 0.18, h + 0.012, 0.432)
					for q = 1, math.floor(h / 0.2 + 0.1) - 1 do
						box(K, "#4f7751", 0, q * 0.2 - 0.012, 0, 0.872, 0.024, 0.432)
					end
					box(K, "#c5dcb8", -0.28, h, 0, 0.2, 0.012, 0.26)
					box(K, "#c5dcb8", 0.28, h, 0, 0.2, 0.012, 0.26)
				end)
			end
		end
	end

	-- gold bars, crosswise in layers; about 2.6 wide with n = 4
	function P.bars(K, x, y, z, n, rows)
		for r = 0, rows - 1 do
			for i = 0, n - 1 do
				K:layer("deco"):color(if (i + r) % 2 == 0 then "#e9b93a" else "#d9a42c")
				if r % 2 == 0 then
					K:box(x + (i - (n - 1) / 2) * 0.58, y + r * 0.32, z, 0.54, 0.31, 1.7, { taper = 0.8 })
				elseif i < 3 then
					K:box(x, y + r * 0.32, z + (i - 1) * 0.58, n * 0.56, 0.31, 0.54, { taper = 0.86 })
				end
			end
		end
	end

	local function trolley(K)
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				K:layer("deco"):color(I.INK):wheel(a * 1.6, 0.34, b * 1.1, 0.34, 0.22, 12)
				cyl(K, I.STEEL2, a * 1.8, 0.55, b * 1.3, 0.09, 2.5, 8)
			end
			box(K, I.STEEL2, a * 1.8, 3, 0, 0.14, 0.14, 2.7)
			for k = -2, 2 do
				box(K, I.STEEL, a * 1.8, 0.9, k * 0.5, 0.05, 2.1, 0.05)
			end
		end
		hang(K, I.STEEL, 0, 0.66, 0, 3.8, 0.18, 2.8)
		hang(K, I.STEEL, 0, 1.7, 0, 3.7, 0.12, 2.7)
		for _, y in { 0.86, 1.84 } do
			box(K, I.STEEL2, 0, y, 1.36, 3.6, 0.12, 0.08)
			box(K, I.STEEL2, 0, y, -1.36, 3.6, 0.12, 0.08)
		end
	end
	function T.BK_CartEmpty(MK)
		local K = I.begin(MK, "BK_CartEmpty")
		K:size(4, 3, 3.2)
		trolley(K)
		box(K, "#efe9d2", 0.6, 1.83, 0.3, 0.5, 0.02, 0.2)
		box(K, "#6d9a6b", -0.9, 0.85, -0.4, 0.86, 0.02, 0.42)
		return K
	end
	function T.BK_Cart1(MK)
		local K = I.begin(MK, "BK_Cart1")
		K:size(4, 3, 3.2)
		trolley(K)
		P.bills(K, 0, 0.84, 0, 3, 5, 4, 1)
		P.bills(K, 0, 1.82, 0, 3, 5, 6, 2)
		return K
	end
	function T.BK_Cart2(MK)
		local K = I.begin(MK, "BK_Cart2")
		K:size(4, 3, 3.2)
		trolley(K)
		P.bills(K, 0, 0.84, 0, 3, 5, 4, 3)
		P.bills(K, 0.95, 1.82, 0, 1, 5, 6, 4)
		for i, q in { { -0.9, -0.5, 0.75 }, { -0.7, 0.55, 0.7 } } do -- canvas bags
			K:layer("deco"):color(if i == 1 then "#c9b48a" else "#bba577"):blob(q[1], 2.35, q[2], q[3], 0.6, 0.55, i, 0.12)
			cyl(K, "#c9b48a", q[1], 2.8, q[2], 0.16, 0.34, 8, { r2 = 0.3 })
			cyl(K, "#8a2b2b", q[1], 2.86, q[2], 0.2, 0.09, 8)
			box(K, "#2f5a3a", q[1], 2.2, q[2] - 0.56, 0.34, 0.36, 0.06)
		end
		return K
	end
	function T.BK_Cart3(MK)
		local K = I.begin(MK, "BK_Cart3")
		K:size(4, 3, 3.2)
		trolley(K)
		P.bars(K, 0, 1.82, 0, 5, 4)
		P.bars(K, -0.9, 0.84, 0, 2, 2)
		P.bars(K, 0.9, 0.84, 0, 2, 2)
		return K
	end

	-- a wall of safe-deposit boxes, l long and h high, looking to -z
	function P.boxes(K, l, h, seed)
		local rng = Random.new(seed or 1)
		box(K, "#3a4454", 0, 0, -0.12, l, h, 0.24)
		local x = -l / 2
		while x < l / 2 - 1 do
			local w = math.min(({ 2, 2.6, 3.2 })[rng:NextInteger(1, 3)], l / 2 - x)
			local y = 0.5
			while y < h - 0.9 do
				local hh = math.min(({ 0.9, 1.3, 1.9 })[rng:NextInteger(1, 3)], h - 0.3 - y)
				local gold = rng:NextNumber() < 0.16
				box(K, if gold then "#c89b3f" else ({ "#8b97a8", "#7f8b9c", "#98a4b4" })[rng:NextInteger(1, 3)], x + w / 2, y + 0.05, -0.26, w - 0.12, hh - 0.1, 0.2)
				box(K, if gold then "#a87f2e" else "#69758a", x + w / 2, y + 0.16, -0.38, w - 0.4, hh - 0.32, 0.06)
				box(K, I.GOLD2, x + w / 2 + w * 0.24, y + hh / 2 - 0.09, -0.44, 0.18, 0.18, 0.08)
				y += hh
			end
			x += w
		end
	end

	-- the round door: its middle at the origin, looking to -z
	local function leaf(K, bolts)
		K:at(ANG(rad(-90), 0, 0), function()
			cyl(K, "#8f9aac", 0, -1, 0, 5.7, 1.2, 48, { bottom = true })
			cyl(K, "#a9b4c4", 0, 0.2, 0, 5.95, 0.5, 48)
			cyl(K, I.GOLD, 0, 0.7, 0, 5.3, 0.12, 48)
			cyl(K, "#77839a", 0, 0.82, 0, 5, 0.16, 48)
			cyl(K, "#a9b4c4", 0, 0.98, 0, 3.3, 0.35, 40, { r2 = 3 })
			for i = 0, 15 do
				local a = i / 16 * 2 * pi
				cyl(K, "#cfd7e2", cos(a) * 4.2, 0.98, sin(a) * 4.2, 0.27, 0.2, 10)
			end
			cyl(K, I.GOLD, 0, 1.33, 0, 0.7, 0.9, 20)
			I.hoop(K, "#cfd7e2", 0, 1.9, 0, 2.3, 0.26, 0.26, 36)
			for i = 0, 4 do
				K:at(CF(0, 2.02, 0) * ANG(0, rad(i * 72), 0), function()
					box(K, "#cfd7e2", 0, -0.12, 1.5, 0.24, 0.24, 2.6)
					K:layer("deco"):color(I.GOLD2):blob(0, 0, 2.95, 0.3, 0.3, 0.3, 1, 0)
				end)
			end
			if bolts then
				for i = 0, 11 do
					K:at(CF(0, -0.5, 0) * ANG(0, rad(i * 30), 0) * CF(0, 0, 5.4) * ANG(rad(90), 0, 0), function()
						cyl(K, I.GOLD, 0, 0, 0, 0.34, 1, 12)
					end)
				end
			end
		end)
	end
	-- the steel plate it closes: w wide, h high from y = 0, a round hole of radius r at (0, cy); d deep behind z = 0
	local function plate(K, w, h, cy, r, d)
		local n = 48
		local function rim(i)
			local a = i / n * 2 * pi
			local c, s = cos(a), sin(a)
			local k = 1e9
			if math.abs(c) > 1e-6 then
				k = math.min(k, (w / 2) / math.abs(c))
			end
			if s > 1e-6 then
				k = math.min(k, (h - cy) / s)
			elseif s < -1e-6 then
				k = math.min(k, cy / -s)
			end
			return V(c * k, cy + s * k, 0), V(c * r, cy + s * r, 0)
		end
		for i = 0, n - 1 do
			local a, b = rim(i)
			local c, e = rim(i + 1)
			K:layer("deco"):color(if i % 6 < 3 then "#5b677a" else "#626e82")
			face(K, a, b, e, c, V(0, 0, -1))
			K:color("#8f9aac")
			face(K, b, e, e + V(0, 0, d), b + V(0, 0, d), V(0, cy, 0) - (b + e) / 2)
		end
		K:at(CF(0, cy, 0) * ANG(rad(-90), 0, 0), function()
			I.hoop(K, I.GOLD, 0, 0, 0, r + 0.5, 0.36, 0.2, 48)
			for i = 0, 23 do
				local a = (i + 0.5) / 24 * 2 * pi
				cyl(K, "#cfd7e2", cos(a) * (r + 0.95), 0, sin(a) * (r + 0.95), 0.17, 0.16, 8)
			end
		end)
		for _, s in { -1, 1 } do
			box(K, I.GOLD, s * (w / 2 - 0.2), 0, -0.16, 0.4, h, 0.32)
		end
		hang(K, I.GOLD, 0, h - 0.4, -0.16, w, 0.4, 0.32)
	end
	local function hinge(K)
		for _, y in { 3.4, 9 } do
			cyl(K, "#cfd7e2", 7, y, -0.7, 0.5, 1.6, 14, { bottom = true })
		end
	end
	function T.BK_Door(MK)
		local K = I.begin(MK, "BK_Door")
		K:size(17, 4, 16)
		plate(K, 17, 16, 6.7, 6.1, 1.6)
		hinge(K)
		for _, y in { 4.2, 9.8 } do
			hang(K, "#77839a", 4.6, y - 0.4, -0.75, 5, 0.8, 0.5)
		end
		K:at(CF(0, 6.7, 0), function()
			leaf(K, false)
		end)
		return K
	end
	function T.BK_DoorOpen(MK)
		local K = I.begin(MK, "BK_DoorOpen")
		K:size(17, 14, 16)
		plate(K, 17, 16, 6.7, 6.1, 1.6)
		hinge(K)
		K:at(CF(7, 6.7, -0.9) * ANG(0, rad(-104), 0), function()
			for _, y in { -2.5, 3.1 } do
				hang(K, "#77839a", -2.6, y - 0.4, 0.1, 5, 0.8, 0.5)
			end
			K:at(CF(-6.8, 0, 0), function()
				leaf(K, true)
			end)
		end)
		return K
	end
	-- the drill on its stand, its bit at the origin looking to +z
	function T.BK_Drill(MK)
		local K = I.begin(MK, "BK_Drill")
		K:size(3, 5, 6)
		K:at(CF(0, 4.6, 0) * ANG(rad(90), 0, 0), function()
			cyl(K, "#cfd7e2", 0, -1.6, 0, 0.16, 1.6, 10, { r2 = 0.05 })
			cyl(K, I.INK, 0, -2.1, 0, 0.42, 0.5, 14)
			cyl(K, "#e0962a", 0, -3.6, 0, 0.75, 1.5, 18, { bottom = true })
			for i = 0, 4 do
				cyl(K, I.INK, 0, -3.4 + i * 0.22, 0, 0.78, 0.07, 18)
			end
			cyl(K, I.INK, 0, -4.2, 0, 0.5, 0.6, 14, { bottom = true })
		end)
		box(K, "#e0962a", 0, 5.1, -2.9, 0.4, 0.9, 1)
		neon(K, "#ff5038", 0, 6, -2.9, 0.2, 0.16, 0.2)
		for i = 0, 2 do
			K:at(CF(0, 4.1, -2.9) * ANG(0, rad(i * 120 + 60), 0) * ANG(rad(24), 0, 0), function()
				box(K, I.STEEL2, 0, -4.4, 0, 0.18, 4.4, 0.18)
				box(K, I.INK, 0, -4.5, 0, 0.4, 0.2, 0.4)
			end)
		end
		solid(K, "#3a4454", 1.8, 0, -3.8, 1.6, 1.2, 1.1)
		neon(K, "#5fe08a", 1.8, 0.7, -4.37, 0.8, 0.24, 0.04)
		return K
	end

	-- a desk: the clerk behind it (+z), two chairs before it
	local function desk(K, x, y, z, yaw, col)
		K:at(CF(x, y, z) * ANG(0, rad(yaw), 0), function()
			solid(K, I.WALNUT, 0, 2.9, 0, 8, 0.35, 3.8, { bottom = true })
			box(K, col, 0, 3.25, -0.2, 5, 0.03, 2.4)
			for _, s in { -1, 1 } do
				solid(K, I.WALNUT, s * 3, 0, 0.1, 1.7, 2.9, 3.2)
				for i = 0, 2 do
					box(K, I.OAK, s * 3, 0.4 + i * 0.8, 1.74, 1.4, 0.66, 0.08)
					box(K, I.GOLD2, s * 3, 0.68 + i * 0.8, 1.8, 0.4, 0.08, 0.08)
				end
			end
			box(K, I.WALNUT, 0, 0.7, -1.3, 4.4, 2.2, 0.2)
			box(K, I.GOLD2, 0, 1.4, -1.42, 3.4, 0.1, 0.06)
			I.officeChair(K, 0, 0, 3.4, 0, I.INK)
			I.armchair(K, -1.9, 0, -4, 180, col, I.GOLD2)
			I.armchair(K, 2.4, 0, -4, 180, col, I.GOLD2)
			I.screen(K, 1.9, 3.25, 0.4, 200, 1.9, 1.2)
			I.keyboard(K, 1.4, 3.27, 1.1, 190)
			I.deskLamp(K, -3, 3.25, 0.4, 180)
			box(K, "#f4efe4", -0.6, 3.28, 0.4, 0.9, 0.03, 1.2)
		end)
	end
	P.desk = desk

	function T.BK_Hall(MK)
		local K = I.begin(MK, "BK_Hall")
		K:size(118, 88, 29)
		local H = 28.9
		-- the hall
		I.tiles(K, -59, 59, -44, 4, 0.02, 5.9, "#e9e2d2", "#cfc4ae")
		for _, s in { -1, 1 } do
			box(K, I.GREEN, s * 57.4, 0.03, -20, 3, 0.02, 48)
			box(K, I.GOLD, s * 55.7, 0.03, -20, 0.3, 0.025, 48)
		end
		box(K, I.GREEN, 0, 0.04, -25, 78, 0.02, 3)
		I.flat(K, I.GREEN, 0, 0.12, -35, 0, 7.6, 48)
		I.flat(K, I.GOLD, 0, 0.15, -35, 6.6, 7.1, 48)
		I.flat(K, "#e9e2d2", 0, 0.15, -35, 0, 5.9, 48)
		K:layer("deco"):color(I.GOLD) -- a V for Verano
		for _, s in { -1, 1 } do
			face(K, V(s * 3.4, 0.19, -32), V(s * 1.7, 0.19, -32), V(0, 0.19, -37.2), V(0, 0.19, -39.8), V(0, 1, 0))
		end
		K:at(CF(0, 0, 4), function()
			I.wall(K, 118, H, { n = 10, field = I.GREEN, holes = { { -8.6, 8.6 } }, free = 16.6 })
			box(K, I.GOLD, 0, 16.7, -0.5, 22, 7.8, 1)
			box(K, I.DARK, 0, 17, -0.55, 21.4, 7.2, 1.1)
			K:sign("FIRST VERANO BANK", 0, 22.4, -1.2, 20, 2.4, "f", { ink = "#ffdf9a", glow = true, font = "Michroma" })
			P.clock(K, 0, 19.2, -1.1, 1.8)
			for i, x in { -41.3, -17.7, 17.7, 41.3 } do
				I.picture(K, x, 8, -0.78, 7, 8, ({ 1, 3, 2, 6 })[i])
			end
			for _, x in { -11.8, 11.8 } do
				I.sconce(K, x, 9, -0.8)
			end
			-- the keypad's plate
			box(K, "#39465a", 11.6, 3.2, -0.8, 2.2, 3, 0.3)
			box(K, I.INK, 11.6, 4.9, -0.98, 1.6, 0.9, 0.1)
			neon(K, "#5fe08a", 11.6, 5.1, -1.04, 1.2, 0.34, 0.05)
			for i = 0, 11 do
				box(K, "#cfd7e2", 11.1 + (i % 3) * 0.5, 3.5 + (i // 3) * 0.33, -1, 0.34, 0.22, 0.1)
			end
		end)
		for _, s in { -1, 1 } do
			K:at(CF(s * 59, 0, -20) * ANG(0, rad(90 * s), 0), function()
				I.wall(K, 48, H, { n = 4, field = I.GREEN })
				for i = 0, 3 do
					I.picture(K, -18 + i * 12, 8.4, -0.78, 6.6, 7.4, (i + (if s > 0 then 2 else 0)) % 6 + 1)
				end
				for _, x in { -12, 0, 12 } do
					I.sconce(K, x, 9, -0.8)
				end
			end)
			K:at(CF(s * 34, 0, -44) * ANG(0, pi, 0), function()
				I.wall(K, 50, H, { n = 4, field = I.GREEN })
				for i = 0, 3 do -- tall windows, daylight behind milky glass
					local x = -18.75 + i * 12.5
					box(K, I.GOLD, x, 5, -0.5, 7.4, 17, 0.7)
					neon(K, "#cfe6f2", x, 5.4, -0.6, 6.6, 16.2, 0.6)
					for _, q in { -1.1, 1.1 } do
						box(K, I.GOLD, x + q, 5.4, -0.95, 0.16, 16.2, 0.1)
					end
					for q = 1, 4 do
						box(K, I.GOLD, x, 5.4 + q * 3.24, -0.95, 6.6, 0.16, 0.1)
					end
				end
			end)
		end
		hang(K, I.CREAM, 0, 9.7, -43.6, 18, H - 9.7, 0.8)
		hang(K, I.GOLD, 0, 9.7, -43.1, 17, 0.5, 0.4)
		I.coffers(K, -59, 59, -44, 4, H - 1.5, 11.8, { skip = function(x, z)
			return math.abs(z + 32) < 7 and math.abs(math.abs(x) - 22) < 7
		end })
		for _, s in { -1, 1 } do
			for _, z in { -34, -7 } do
				I.column(K, s * 36, 0, z, H - 1.4, 1.5)
			end
			I.chandelier(K, s * 22, 17, H - 0.6, -32, 4.2, 2)
		end
		-- the tellers: z -21.5 .. -18.5, x -30 .. 30
		solid(K, I.DARK, 0, 0, -20, 60.4, 0.5, 3.4)
		solid(K, I.WALNUT, 0, 0.5, -20, 60, 3.1, 3)
		hang(K, I.CREAM, 0, 3.6, -20.2, 61, 0.35, 4, "solid")
		for i = 0, 6 do
			local x = -25.8 + i * 8.6
			for q = -1, 1 do
				box(K, I.OAK, x + q * 2.6, 0.9, -21.55, 2.2, 2.3, 0.12)
				box(K, I.GOLD, x + q * 2.6, 1.2, -21.63, 1.6, 0.08, 0.06)
				box(K, I.GOLD, x + q * 2.6, 2.8, -21.63, 1.6, 0.08, 0.06)
			end
			-- grille and glass, a gap to hand things through
			glass(K, x, 5, -20.8, 7.6, 3.6, 0.1)
			for q = -5, 5 do
				if math.abs(q) > 1 then
					cyl(K, I.GOLD2, x + q * 0.66, 3.95, -20.8, 0.06, 5, 6)
				end
			end
			hang(K, I.GOLD, x, 8.8, -20.8, 8.6, 0.4, 0.5)
			for _, s in { -1, 1 } do
				solid(K, I.WALNUT, x + s * 4.3, 3.95, -20.4, 0.5, 5.2, 2)
				box(K, I.GOLD, x + s * 4.3, 9.15, -20.4, 0.9, 0.4, 2.3)
				K:layer("deco"):color(I.GOLD2):blob(x + s * 4.3, 9.9, -20.4, 0.36, 0.42, 0.36, 1, 0)
			end
			box(K, I.GREEN, x, 9.2, -20.8, 3, 1.3, 0.4)
			K:sign(tostring(i + 1), x, 9.85, -21.05, 1.6, 1.1, "f", { ink = "#ffdf9a", glow = true, font = "Michroma" })
			I.screen(K, x + 2, 3.95, -19.4, 190, 1.8, 1.1)
			I.deskLamp(K, x - 2.4, 3.95, -19.4, 200)
			if i % 2 == 0 then
				P.bills(K, x, 3.95, -19.2, 1, 2, 3, i)
			else
				box(K, "#f4efe4", x, 3.95, -19.3, 0.9, 0.06, 1.2)
			end
		end
		-- queue, writing tables
		for _, x in { -4.6, 4.6 } do
			I.ropes(K, 0, { { x, -37.6 }, { x, -33 }, { x, -28.6 }, { x * 2.6, -28.6 } })
		end
		for _, s in { -1, 1 } do
			solid(K, I.CREAM, s * 21, 3.3, -33, 8, 0.3, 2.6, { bottom = true })
			for _, q in { -1, 1 } do
				cyl(K, I.GOLD, s * 21 + q * 3, 0.2, -33, 0.25, 3.1, 12)
				cyl(K, I.GOLD, s * 21 + q * 3, 0, -33, 0.8, 0.2, 16)
			end
			I.deskLamp(K, s * 21, 3.6, -33, 180)
			for q = -1, 1, 2 do
				box(K, "#f4efe4", s * 21 + q * 2.2, 3.6, -33.2, 0.9, 0.05, 1.2)
				cyl(K, I.INK, s * 21 + q * 3.2, 3.6, -32.6, 0.2, 0.4, 10)
			end
			-- advisers' corners
			desk(K, s * 47, 0, -32, s * 90, "#2f6d5c")
			desk(K, s * 47, 0, -12, s * 90, "#2f6d5c")
			I.rug(K, s * 46, 0.05, -32, 15, 11, { I.WINE, I.GOLD, I.WINE })
			I.rug(K, s * 46, 0.05, -12, 15, 11, { I.WINE, I.GOLD, I.WINE })
			I.palm(K, s * 55.6, 0, -41, 9, I.GREEN, s + 5)
			I.palm(K, s * 55.6, 0, -22, 10, I.DARK, s + 9)
			I.palm(K, s * 55.6, 0, 0.6, 9, I.GREEN, s + 13)
			I.palm(K, s * 12.6, 0, -41, 8, I.DARK, s + 17)
			I.camera(K, s * 57, 23, 1.5, s * 40)
		end
		-- behind the tellers: files
		for _, s in { -1, 1 } do
			solid(K, I.WALNUT, s * 23, 0, 2, 16, 4, 2.4)
			for i = 0, 7 do
				for q = 0, 1 do
					box(K, I.OAK, s * 23 - 7 + i * 2, 0.5 + q * 1.7, 0.76, 1.8, 1.5, 0.1)
					box(K, I.GOLD2, s * 23 - 7 + i * 2, 1.3 + q * 1.7, 0.7, 0.5, 0.1, 0.08)
				end
			end
			I.tableLamp(K, s * 18, 4, 2, I.GREEN)
			I.flowers(K, s * 28, 4, 2, 0.6, { "#f4efe4", "#e8b7b0" }, s + 3)
		end
		-- the vault: z 6 .. 44, a steel box 17 high
		local VH = 17
		for a = 0, 9 do
			for b = 0, 3 do
				box(K, if (a + b) % 2 == 0 then "#5d697c" else "#667287", -53.1 + a * 11.8, 0.01, 10.6 + b * 9.5, 11.6, 0.03, 9.3)
			end
		end
		for _, z in { 10, 18, 26, 34, 42 } do -- lanes for the trolleys
			box(K, "#e0b23a", 0, 0.05, z, 96, 0.012, 0.2)
		end
		K:at(CF(0, 0, 44), function()
			P.boxes(K, 118, 12.6, 4)
			box(K, "#77839a", 0, 12.6, -0.3, 118, 0.6, 0.6)
			box(K, "#4a5567", 0, 13.2, -0.1, 118, VH - 13.2, 0.2)
		end)
		for _, s in { -1, 1 } do
			K:at(CF(s * 59, 0, 25) * ANG(0, rad(90 * s), 0), function()
				P.boxes(K, 38, 12.6, 7 + s)
				box(K, "#77839a", 0, 12.6, -0.3, 38, 0.6, 0.6)
				box(K, "#4a5567", 0, 13.2, -0.1, 38, VH - 13.2, 0.2)
			end)
			K:at(CF(s * 33.8, 0, 6) * ANG(0, pi, 0), function()
				box(K, "#4a5567", 0, 0, -0.1, 50.4, VH, 0.2)
				for i = 0, 4 do -- cages of gold along the front
					local x = -20 + i * 10
					box(K, "#39465a", x, 0, -1.7, 8.6, 0.5, 3)
					box(K, "#39465a", x, 6.6, -1.7, 8.6, 0.3, 3)
					box(K, "#39465a", x, 3.4, -1.7, 8.6, 0.2, 3)
					for q = 0, 14 do
						box(K, "#a9b4c4", x - 4.2 + q * 0.6, 0.5, -3.16, 0.1, 6.1, 0.1)
					end
					for q = -1, 1 do
						P.bars(K, x + q * 2.7, 0.5, -1.7, 4, 3 + (i + q) % 3)
						if (i + q) % 2 == 0 then
							P.bars(K, x + q * 2.7, 3.6, -1.7, 4, 3)
						else
							P.bills(K, x + q * 2.7, 3.6, -1.7, 2, 4, 6, i + q)
						end
					end
					for _, q in { -1, 1 } do
						box(K, "#39465a", x + q * 4.3, 0, -1.7, 0.24, 6.8, 3)
					end
				end
			end)
		end
		hang(K, "#4a5567", 0, 16, 6.2, 17.2, VH - 16, 0.4)
		hang(K, "#39465a", 0, VH, 25, 118, 0.3, 38)
		for i = 0, 8 do
			hang(K, "#77839a", -56 + i * 14, VH - 0.9, 25, 0.8, 0.9, 38)
		end
		for i = 0, 7 do
			neon(K, "#dff0ff", -49 + i * 14, VH - 0.3, 25, 1, 0.24, 30)
			hang(K, "#39465a", -49 + i * 14, VH - 0.16, 25, 1.8, 0.16, 31)
		end
		for i = 0, 11 do -- steel posts between the lockers
			box(K, "#77839a", -55 + i * 10, 0, 43.6, 0.7, VH, 0.9)
		end
		I.camera(K, -57, 14, 42.4, 220)
		I.camera(K, 57, 14, 42.4, 140)
		return K
	end

	-- JEWELERS ----------------------------------------------------------------------------------------------------
	local BLUSH, ROSE, NOIR = "#e6bdb4", "#c98f8a", "#23202c"

	-- a case on a gold base, 5 x 3, the velvet at y = 2.5
	function T.JW_Case(MK)
		local K = I.begin(MK, "JW_Case")
		K:size(5.2, 3.2, 4.6)
		solid(K, NOIR, 0, 0, 0, 4.6, 0.4, 2.6)
		solid(K, "#f1e6dc", 0, 0.4, 0, 5, 1.9, 3)
		for _, s in { -1, 1 } do
			for i = 0, 1 do
				box(K, BLUSH, -1.2 + i * 2.4, 0.7, s * 1.5, 2, 1.3, 0.1)
				box(K, I.GOLD, -1.2 + i * 2.4, 1.3, s * 1.56, 0.5, 0.1, 0.08)
			end
			box(K, I.GOLD, 0, 2.28, s * 1.5, 5.1, 0.2, 0.12)
			box(K, I.GOLD, s * 2.52, 2.28, 0, 0.12, 0.2, 3.1)
		end
		box(K, "#3a2136", 0, 2.3, 0, 4.8, 0.2, 2.8)
		return K
	end
	local function pane(K, broken)
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(K, I.GOLD, a * 2.45, 2.4, b * 1.45, 0.12, 2, 0.12)
			end
			box(K, I.GOLD, 0, 4.36, a * 1.45, 5, 0.1, 0.12)
			box(K, I.GOLD, a * 2.45, 4.36, 0, 0.12, 0.1, 3)
		end
		if not broken then
			glass(K, 0, 2.5, 0, 4.8, 1.9, 2.8)
			neon(K, "#fff0d8", 0, 4.3, 1.3, 4.6, 0.06, 0.1)
			return
		end
		local rng = Random.new(3)
		for i = 0, 25 do -- what is left of the glass
			local s = i % 4
			local along = rng:NextNumber(-1, 1)
			local h = rng:NextNumber(0.15, 0.7)
			local p = if s < 2 then V(along * 2.3, 2.5, if s == 0 then -1.45 else 1.45) else V(if s == 2 then -2.4 else 2.4, 2.5, along * 1.3)
			local side = if s < 2 then V(0.3, 0, 0) else V(0, 0, 0.3)
			K:layer("clear"):color("#dff3f6")
			K:tri(p - side, p + side, p + V(0, h, 0))
			K:tri(p + side, p - side, p + V(0, h, 0))
			local q = V(rng:NextNumber(-2.2, 2.2), 2.52, rng:NextNumber(-1.2, 1.2))
			K:layer("deco"):color("#e6f5f7")
			tri(K, q, q + V(0.05, 0, 0.3), q + V(0.26, 0, 0.08), V(0, 1, 0))
		end
	end
	function T.JW_Glass(MK)
		local K = I.begin(MK, "JW_Glass")
		K:size(5.2, 3.2, 4.6)
		pane(K, false)
		return K
	end
	function T.JW_Smashed(MK)
		local K = I.begin(MK, "JW_Smashed")
		K:size(5.2, 3.2, 4.6)
		pane(K, true)
		return K
	end
	-- a bust with a necklace of stones
	local function bust(K, x, y, z, col, stone, drop)
		box(K, col, x, y, z, 0.8, 0.4, 0.46)
		K:layer("deco"):color(col):blob(x, y + 0.6, z, 0.56, 0.42, 0.3, 1, 0)
		cyl(K, col, x, y + 0.8, z + 0.03, 0.19, 0.6, 14, { r2 = 0.15 })
		for i = -5, 5 do
			local a = i / 5
			K:at(CF(x + a * 0.36, y + 0.42 + a * a * 0.5, z - 0.32 + a * a * 0.14) * ANG(rad(-80), 0, 0), function()
				P.gem(K, 0, 0, 0, if i == 0 then 0.17 else 0.075, stone, "#ffffff", 6)
			end)
		end
		if drop then
			K:at(CF(x, y + 0.2, z - 0.31) * ANG(rad(-80), 0, 0), function()
				P.gem(K, 0, 0, 0, 0.12, stone, "#ffffff", 8)
			end)
		end
	end
	local function ring(K, x, y, z, stone, metal)
		cyl(K, "#f1e6dc", x, y, z, 0.24, 0.5, 12, { r2 = 0.08 })
		I.hoop(K, metal, x, y + 0.26, z, 0.17, 0.05, 0.09, 14)
		P.gem(K, x, y + 0.36, z - 0.19, 0.1, stone, "#ffffff", 8)
	end
	local function tiara(K, x, y, z, stone)
		cyl(K, "#4a2c46", x, y, z, 0.78, 0.4, 20)
		for i = -6, 6 do
			local a = rad(i * 14)
			local h = 0.85 - math.abs(i) * 0.09
			K:at(CF(x + sin(a) * 0.74, y + 0.4, z - cos(a) * 0.74) * ANG(0, -a, 0), function()
				box(K, I.GOLD2, 0, 0, 0, 0.2, 0.14, 0.06)
				box(K, I.GOLD2, 0, 0, 0, 0.05, h, 0.05)
				K:at(CF(0, h, -0.03) * ANG(rad(-85), 0, 0), function()
					P.gem(K, 0, 0, 0, if i % 2 == 0 then 0.12 else 0.07, if i % 2 == 0 then stone else "#eaf6ff", "#ffffff", 6)
				end)
			end)
		end
	end
	local function bracelets(K, x, y, z, metal, stone)
		cyl(K, "#f1e6dc", x, y, z, 0.1, 0.9, 10)
		cyl(K, "#f1e6dc", x, y, z, 0.36, 0.08, 14)
		K:at(CF(x - 0.8, y + 0.85, z) * ANG(0, 0, rad(-90)), function()
			cyl(K, "#f1e6dc", 0, 0, 0, 0.17, 1.6, 12, { bottom = true })
			for i = 0, 3 do
				I.hoop(K, if i % 2 == 0 then metal else I.STEEL2, 0, 0.18 + i * 0.36, 0, 0.29, 0.08, 0.16, 16)
				for q = 0, 5 do
					local a = q / 6 * 2 * pi
					K:layer("deco"):color(stone):blob(cos(a) * 0.35, 0.26 + i * 0.36, sin(a) * 0.35, 0.05, 0.05, 0.05, 1, 0)
				end
			end
		end)
	end
	local SETS = {
		function(K) -- diamonds
			bust(K, 0, 2.5, 0.3, "#2c2436", "#dff1ff", true)
			ring(K, -1.6, 2.5, -0.5, "#dff1ff", I.GOLD2)
			ring(K, 1.6, 2.5, -0.5, "#dff1ff", I.GOLD2)
			bracelets(K, -1.5, 2.5, 0.5, I.GOLD, "#dff1ff")
			bracelets(K, 1.5, 2.5, 0.5, I.GOLD, "#dff1ff")
		end,
		function(K) -- rubies
			tiara(K, 0, 2.5, 0.2, "#d3123a")
			bust(K, -1.6, 2.5, 0.3, "#f1e6dc", "#d3123a")
			bust(K, 1.6, 2.5, 0.3, "#f1e6dc", "#d3123a", true)
			ring(K, 0, 2.5, -0.95, "#d3123a", I.GOLD2)
		end,
		function(K) -- emeralds
			bust(K, -1.2, 2.5, 0.2, "#2c2436", "#0d9a5b", true)
			bust(K, 1.2, 2.5, 0.2, "#2c2436", "#0d9a5b")
			for i = -1, 1 do
				ring(K, i * 0.7, 2.5, -0.85, "#0d9a5b", I.GOLD2)
			end
		end,
		function(K) -- sapphires
			tiara(K, -1.2, 2.5, 0.2, "#1b4fd1")
			bust(K, 1.2, 2.5, 0.3, "#f1e6dc", "#1b4fd1", true)
			ring(K, 0.2, 2.5, -0.85, "#1b4fd1", I.STEEL2)
			ring(K, 2, 2.5, -0.85, "#1b4fd1", I.STEEL2)
		end,
		function(K) -- one great stone
			cyl(K, "#4a2c46", 0, 2.5, 0.1, 0.9, 0.3, 24)
			cyl(K, I.GOLD, 0, 2.8, 0.1, 0.34, 0.2, 16, { r2 = 0.2 })
			P.gem(K, 0, 3.62, 0.1, 0.66, "#ff9ec4", "#ffffff", 12)
			ring(K, -1.6, 2.5, -0.4, "#ff9ec4", I.GOLD2)
			ring(K, 1.6, 2.5, -0.4, "#ff9ec4", I.GOLD2)
			bracelets(K, -1.6, 2.5, 0.6, I.GOLD, "#ff9ec4")
			bracelets(K, 1.6, 2.5, 0.6, I.GOLD, "#ff9ec4")
		end,
	}
	T.SETS = #SETS
	for i, fn in SETS do
		T["JW_Set" .. i] = function(MK)
			local K = I.begin(MK, "JW_Set" .. i)
			K:size(5, 3, 4.4)
			fn(K)
			return K
		end
	end

	-- the glass wall in the doorway: 14 wide, 9.6 high
	function T.JW_Front(MK)
		local K = I.begin(MK, "JW_Front")
		K:size(14, 1, 9.6)
		for i = 0, 3 do
			glass(K, -5.25 + i * 3.5, 0.3, 0, 3.4, 9, 0.12)
		end
		for i = 0, 4 do
			box(K, I.GOLD, -7 + i * 3.5, 0, 0, 0.2, 9.6, 0.3)
		end
		box(K, I.GOLD, 0, 0, 0, 14, 0.3, 0.3)
		hang(K, I.GOLD, 0, 9.3, 0, 14, 0.3, 0.3)
		for _, s in { -1, 1 } do
			hang(K, I.GOLD2, s * 0.5, 3, -0.3, 0.14, 2.6, 0.14)
			hang(K, I.GOLD2, s * 0.5, 3, 0.3, 0.14, 2.6, 0.14)
		end
		return K
	end
	function T.JW_FrontBroken(MK)
		local K = I.begin(MK, "JW_FrontBroken")
		K:size(14, 3, 9.6)
		local rng = Random.new(8)
		for _, x in { -7, 7 } do
			box(K, I.GOLD, x, 0, 0, 0.2, 9.6, 0.3)
		end
		hang(K, I.GOLD, 0, 9.3, 0, 14, 0.3, 0.3)
		for i = 0, 27 do
			local x = -6.7 + i * 0.5
			local up = i % 2 == 0
			local y, h = if up then 9.3 else 0, rng:NextNumber(0.4, 1.8) * (if up then -1 else 0.35)
			local tip = V(x + rng:NextNumber(-0.3, 0.3), y + h, 0)
			K:layer("clear"):color("#dff3f6")
			K:tri(V(x - 0.3, y, 0), V(x + 0.3, y, 0), tip)
			K:tri(V(x + 0.3, y, 0), V(x - 0.3, y, 0), tip)
			local q = V(rng:NextNumber(-6, 6), 0.1, rng:NextNumber(-1, 3))
			K:layer("deco"):color("#e6f5f7")
			tri(K, q, q + V(0.1, 0, 0.6), q + V(0.5, 0, 0.16), V(0, 1, 0))
		end
		return K
	end
	function T.JW_Door(MK)
		local K = I.begin(MK, "JW_Door")
		K:size(8, 1, 10)
		box(K, "#4a5567", 0, 0, 0, 8, 9.6, 0.8)
		for _, s in { -1, 1 } do
			for _, z in { -1, 1 } do
				box(K, "#5d697c", s * 1.95, 0.5, z * 0.42, 3.4, 4, 0.1)
				box(K, "#5d697c", s * 1.95, 5, z * 0.42, 3.4, 4, 0.1)
				box(K, "#e0b23a", s * 1.95, 0.08, z * 0.46, 3.4, 0.4, 0.06)
			end
			hang(K, I.STEEL2, s * 0.5, 3.6, 0.7, 0.2, 1.8, 0.2)
			hang(K, I.STEEL2, s * 0.5, 3.6, -0.7, 0.2, 1.8, 0.2)
		end
		box(K, I.INK, 0, 0, 0, 0.1, 9.6, 0.86)
		return K
	end
	function T.JW_DoorOpen(MK)
		local K = I.begin(MK, "JW_DoorOpen")
		K:size(12, 5, 10)
		for _, s in { -1, 1 } do
			K:at(CF(s * 4, 0, 0) * ANG(0, rad(s * -100), 0), function()
				box(K, "#4a5567", -s * 2, 0, 0, 3.9, 9.6, 0.5)
				box(K, "#5d697c", -s * 2, 0.5, 0.26, 3.3, 8.4, 0.1)
				box(K, "#5d697c", -s * 2, 0.5, -0.26, 3.3, 8.4, 0.1)
			end)
		end
		return K
	end

	function T.JW_Hall(MK)
		local K = I.begin(MK, "JW_Hall")
		K:size(89, 69, 19)
		local H = 19
		I.tiles(K, -44, 44, -34, 9.5, 0.02, 4, "#f6ece4", "#e9d5ca", "#c9a27a")
		box(K, NOIR, 0, 0.03, -32.6, 88, 0.02, 1.4)
		I.rug(K, 0, 0.05, -7.6, 78, 5.4, { ROSE, I.GOLD, ROSE, "#dba7a0" })
		I.rug(K, 0, 0.05, -25, 13, 14, { "#7a2f45", I.GOLD, "#7a2f45", "#8f3f56" })
		local function dress(l, n, holes, free)
			I.wall(K, l, H, { field = BLUSH, dado = NOIR, back = "#f6ece4", pilaster = "#f6ece4", n = n, holes = holes, free = free })
		end
		K:at(CF(0, 0, 9.5), function()
			dress(88, 8, { { 26, 34 } }, 10.4)
			box(K, I.GOLD, -10, 3.6, -0.7, 30, 14, 1.2)
			box(K, "#5a2338", -10, 3.6, -0.75, 29.2, 13.6, 1.3)
			K:sign("MARISOL", -10, 14.2, -1.5, 18, 3.6, "f", { ink = "#ffe2b0", glow = true, font = "Michroma" })
			-- the counter below the name
			box(K, NOIR, -10, 0, -4.8, 26, 0.4, 2.6)
			solid(K, "#f1e6dc", -10, 0.4, -4.8, 26.4, 3, 3)
			hang(K, NOIR, -10, 3.4, -4.9, 27, 0.3, 3.6, "solid")
			for i = 0, 10 do
				box(K, I.GOLD, -22 + i * 2.4, 0.6, -6.32, 0.14, 2.6, 0.08)
			end
			box(K, "#e2d5c8", -4, 3.7, -4.8, 2, 0.9, 1.6)
			I.screen(K, -4, 4.4, -4.6, 180, 1.6, 1)
			I.flowers(K, -20, 3.7, -4.8, 0.7, { "#f4efe4", "#e8b7b0", "#d98a9a" }, 2)
			I.tableLamp(K, -12, 3.7, -4.6, "#7a2f45")
			for i = -1, 1 do -- shelves of boxes behind
				local x = -10 + i * 9
				for y = 0, 2 do
					box(K, I.GOLD, x, 5 + y * 2.2, -1.9, 7, 0.14, 1.1)
					for q = 0, 3 do
						local c = ({ "#7a2f45", "#f1e6dc", ROSE, "#23202c" })[(q + y + i) % 4 + 1]
						box(K, c, x - 2.2 + q * 1.45, 5.14 + y * 2.2, -1.9, 0.95, 0.5 + (q % 2) * 0.4, 0.7)
						box(K, I.GOLD2, x - 2.2 + q * 1.45, 5.16 + y * 2.2, -1.9, 0.14, 0.52 + (q % 2) * 0.4, 0.74)
					end
				end
			end
			for _, x in { 26, 34 } do
				box(K, I.GOLD, x, 0, -0.4, 0.7, 10, 1.4)
			end
			hang(K, I.GOLD, 30, 9.7, -0.4, 8.7, 0.7, 1.4)
		end)
		for _, s in { -1, 1 } do
			K:at(CF(s * 44, 0, -12.25) * ANG(0, rad(90 * s), 0), function()
				dress(43.5, 4)
				for i = 0, 3 do
					local x = -16.3 + i * 10.875
					if i % 2 == 0 then -- a mirror
						K:at(CF(x, 7.6, -0.8) * ANG(rad(-90), 0, 0), function()
							cyl(K, I.GOLD, 0, 0, 0, 2.7, 0.2, 40)
							K:layer("mirror"):color("#dfeaf0"):cyl(0, 0.2, 0, 2.4, 0.04, 40)
						end)
					else
						I.picture(K, x, 5, -0.78, 5, 6.4, (i + s) % 6 + 1)
					end
				end
				for _, x in { -10.9, 0, 10.9 } do
					I.sconce(K, x, 7, -0.8)
				end
			end)
			K:at(CF(s * 25.5, 0, -34) * ANG(0, pi, 0), function()
				dress(37, 3)
				for i = -1, 1 do -- the shop window from behind: curtains
					local x = i * 12.33
					box(K, I.GOLD, x, 4.5, -0.6, 7.6, 9.6, 0.7)
					neon(K, "#cfe6f2", x, 4.8, -0.7, 7, 9, 0.62)
					for _, q in { -1, 1 } do
						for f = 0, 3 do
							box(K, if f % 2 == 0 then "#8f3f56" else "#7a2f45", x + q * (2.3 + f * 0.42), 4.2, -1.15 - (f % 2) * 0.12, 0.42, 9.8, 0.3)
						end
					end
					box(K, I.GOLD, x, 14, -1.2, 8.6, 0.24, 0.24)
				end
			end)
			box(K, I.GOLD, s * 7.3, 0, -33.8, 0.6, 10, 1)
			-- seats at the ends of the room
			I.sofa(K, s * 40, 0, -24, s * 90, 2, "#8f3f56", { throw = I.GOLD2 })
			I.roundTable(K, s * 35.4, 0, -24, 1.4, 1.6, I.CREAM)
			I.flowers(K, s * 35.4, 1.6, -24, 0.5, { "#f4efe4", "#e8b7b0" }, s + 4)
			I.palm(K, s * 41, 0, -31, 8, NOIR, s + 3)
			I.palm(K, s * 10.4, 0, -31.4, 7, NOIR, s + 8)
			I.camera(K, s * 42.4, 15, 7, s * 40)
		end
		hang(K, "#f6ece4", 0, 9.7, -33.7, 15, H - 9.7, 0.6)
		I.coffers(K, -44, 44, -34, 9.5, H - 1.5, 11, { beam = "#f6ece4", field = "#e6cfc4", skip = function(x, z)
			return math.abs(z + 12.25) < 6 and (math.abs(x) < 6 or math.abs(math.abs(x) - 27.5) < 6)
		end })
		for _, x in { -27.5, 0, 27.5 } do
			I.chandelier(K, x, 12, H - 0.5, -12.25, if x == 0 then 4.4 else 3.4, 2)
		end
		-- the great stone by the door
		cyl(K, NOIR, 0, 0, -25, 2, 0.6, 32)
		cyl(K, I.GOLD, 0, 0.6, -25, 1.7, 0.2, 32)
		cyl(K, "#f1e6dc", 0, 0.8, -25, 1.2, 2.6, 24, { r2 = 0.9 })
		cyl(K, I.GOLD, 0, 3.4, -25, 0.5, 0.3, 16, { r2 = 0.3 })
		P.gem(K, 0, 5.4, -25, 1.8, "#8fd4f2", "#ffffff", 16)
		-- the back room: bench, drawers, boxes
		for a = 0, 10 do
			for b = 0, 2 do
				box(K, if (a + b) % 2 == 0 then "#6b6f7a" else "#737784", -40 + a * 8, 0.01, 14.5 + b * 8, 7.9, 0.03, 7.9)
			end
		end
		K:at(CF(0, 0, 34), function()
			box(K, "#c9bfb6", -9, 0, -0.1, 70, H, 0.2)
			box(K, "#c9bfb6", 39, 0, -0.1, 10, H, 0.2)
			hang(K, "#c9bfb6", 30, 9.7, -0.1, 8, H - 9.7, 0.2)
			box(K, "#6a5a55", -9, 0, -0.2, 70, 3, 0.3)
			for i = 0, 4 do -- tool boards
				local x = -28 + i * 9
				box(K, I.OAK, x, 5, -0.4, 7, 5.4, 0.5)
				for q = 0, 5 do
					box(K, ({ "#c4502f", I.STEEL2, "#24386a" })[q % 3 + 1], x - 2.6 + q * 1.05, 7.2 - (q % 2) * 0.8, -0.75, 0.24, 2 + (q % 2) * 0.8, 0.16)
				end
			end
		end)
		for _, s in { -1, 1 } do
			K:at(CF(s * 44, 0, 22.2) * ANG(0, rad(90 * s), 0), function()
				box(K, "#c9bfb6", 0, 0, -0.1, 23.4, H, 0.2)
				box(K, "#6a5a55", 0, 0, -0.2, 23.4, 3, 0.3)
			end)
		end
		K:at(CF(0, 0, 10.5) * ANG(0, pi, 0), function()
			box(K, "#c9bfb6", 9, 0, -0.1, 70, H, 0.2)
			box(K, "#c9bfb6", -39, 0, -0.1, 10, H, 0.2)
			hang(K, "#c9bfb6", -30, 9.7, -0.1, 8, H - 9.7, 0.2)
			for i = 0, 6 do -- drawers of stock
				local x = 40 - i * 4.6
				solid(K, I.WALNUT, x, 0, -1.4, 4.2, 6.6, 2.4)
				for r = 0, 6 do
					box(K, I.OAK, x, 0.4 + r * 0.86, -2.66, 3.8, 0.72, 0.1)
					box(K, I.GOLD2, x, 0.72 + r * 0.86, -2.74, 0.6, 0.1, 0.08)
				end
			end
		end)
		hang(K, "#b8aea6", 0, H - 0.7, 22.2, 88, 0.2, 23.4)
		for i = 0, 4 do
			neon(K, "#f2f7ff", -34 + i * 17, H - 0.95, 22, 9, 0.2, 0.8)
			hang(K, "#39465a", -34 + i * 17, H - 0.8, 22, 10, 0.16, 1.4)
		end
		for _, x in { -24, -8 } do -- goldsmiths' benches
			solid(K, I.OAK, x, 2.9, 31, 11, 0.4, 3.6, { bottom = true })
			for _, s in { -1, 1 } do
				solid(K, I.WALNUT, x + s * 4.4, 0, 31, 1.8, 2.9, 3.2)
			end
			I.deskLamp(K, x - 3.6, 3.3, 31.6, 180)
			I.deskLamp(K, x + 3.6, 3.3, 31.6, 180)
			I.stool(K, x, 0, 27.6, I.WINE)
			box(K, "#2f6b4a", x, 3.3, 30.8, 5, 0.04, 2.2)
			for q = 0, 6 do
				P.gem(K, x - 1.8 + q * 0.6, 3.5, 30.4 + (q % 3) * 0.4, 0.13, ({ "#d3123a", "#dff1ff", "#0d9a5b", "#1b4fd1" })[q % 4 + 1], "#ffffff", 6)
			end
			cyl(K, I.INK, x + 1.9, 3.3, 31.6, 0.4, 0.2, 14)
			cyl(K, I.STEEL2, x + 1.9, 3.5, 31.6, 0.1, 1, 8)
			K:layer("mirror"):color("#dfeaf0"):cyl(x + 1.9, 4.5, 31.2, 0.5, 0.06, 18)
		end
		for i, q in { { 10, 31.4, 3 }, { 14, 31, 2.4 }, { 17.6, 31.6, 3 }, { 40.6, 30.4, 3.4 }, { 40.8, 26.4, 2.6 }, { 11.4, 28.4, 1.8 } } do
			solid(K, if i % 2 == 0 then "#b08a5c" else "#a37d50", q[1], 0, q[2], q[3], q[3] * 0.8, q[3] * 0.9)
			box(K, "#d8c39c", q[1], 0, q[2], 0.4, q[3] * 0.8 + 0.02, q[3] * 0.9 + 0.02)
		end
		cyl(K, I.INK, 0, 0, 22.5, 0.7, 0.3, 16) -- the foot of the laser cross
		cyl(K, "#39465a", 0, 0.3, 22.5, 0.4, 1.9, 14)
		cyl(K, "#ff4040", 0, 2.2, 22.5, 0.24, 0.2, 12)
		return K
	end

	T.LIST = { "BK_Hall", "BK_CartEmpty", "BK_Cart1", "BK_Cart2", "BK_Cart3", "BK_Door", "BK_DoorOpen", "BK_Drill", "JW_Hall", "JW_Case", "JW_Glass", "JW_Smashed", "JW_Front", "JW_FrontBroken", "JW_Door", "JW_DoorOpen" }
	for i = 1, #SETS do
		table.insert(T.LIST, "JW_Set" .. i)
	end
	function T.build(name, MK)
		return I.split(T[name](MK))
	end
	return T
end
