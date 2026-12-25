-- Army vehicles (Kit_Cars module): the wide patrol truck and the tank. No real names or badges.
return function(H, make)
	local V, hexa, both = H.V, H.hexa, H.both
	local BLACK, DARK, GREY, SILVER, WHITE = H.BLACK, H.DARK, H.GREY, H.SILVER, H.WHITE
	local TOP, SHOULDER, SIDE, LOW, LIP = H.TOP, H.SHOULDER, H.SIDE, H.LOW, H.LIP

	-- Slab sided, very wide, wheels at the corners, gun ring on the roof.
	function make.HaldenBulwark(K)
		K:size(8.2, 18, 7.2)
		K.wheelbase, K.tall, K.tints = 11.6, 7.2, { "#7c8257", "#b7a47a", "#565d44" }
		K.wheels = { x = 3.55, r = 1.6, kind = "WheelTruck" }
		K:layer("paint")
		-- hull between the wheels, bonnet, tail
		hexa(K, { -3.0, 3.0, -4.0, 4.0, 1.5 }, { -4.0, 4.0, -4.0, 4.0, 2.4 }, LOW, { skip = "tb" })
		hexa(K, { -4.0, 4.0, -4.0, 4.0, 2.4 }, { -3.95, 3.95, -4.0, 4.0, 4.4 }, SIDE, { skip = "tb" })
		hexa(K, { -2.5, 2.5, -8.8, -4.0, 1.7 }, { -2.5, 2.5, -8.8, -4.0, 3.2 }, SIDE, { skip = "tbk" })
		-- wings over the wheels
		both(function(s)
			hexa(K, { s * 3.2 - 0.85, s * 3.2 + 0.85, -8.6, -4.0, 3.3 }, { s * 3.15 - 0.85, s * 3.15 + 0.75, -8.2, -4.0, 4.1 }, SHOULDER, { skip = "tk" })
			hexa(K, { s * 3.2 - 0.85, s * 3.2 + 0.85, 4.0, 9.0, 3.3 }, { s * 3.15 - 0.85, s * 3.15 + 0.75, 4.0, 8.9, 4.4 }, SHOULDER, { skip = "tf" })
			hexa(K, { s * 3.2 - 0.85, s * 3.2 + 0.85, -9.0, -8.1, 2.2 }, { s * 3.2 - 0.85, s * 3.2 + 0.85, -8.6, -8.0, 3.3 }, SIDE, { skip = "t" })
		end)
		hexa(K, { -4.0, 4.0, -8.6, -4.0, 3.6 }, { -3.9, 3.9, -8.2, -3.8, 4.35, 4.6 }, TOP, { skip = "bk" })
		hexa(K, { -2.5, 2.5, 4.0, 9.0, 1.7 }, { -2.5, 2.5, 4.0, 9.0, 4.4 }, SIDE, { skip = "tbf" })
		-- sloped back
		hexa(K, { -3.9, 3.9, 4.0, 8.9, 4.4 }, { -3.2, 3.2, 3.6, 6.4, 6.9 }, SHOULDER, { skip = "bf", top = TOP })
		-- cab posts and roof
		hexa(K, { -3.35, 3.35, -2.9, 3.8, 6.55 }, { -3.2, 3.2, -2.7, 3.8, 6.95 }, SHOULDER, { top = TOP })
		both(function(s)
			for _, z in { { -4.0, -2.7 }, { 0.2, 0.2 }, { 3.6, 3.6 } } do
				hexa(K, { s * 3.8 - 0.14, s * 3.8 + 0.14, z[1] - 0.2, z[1] + 0.2, 4.4 }, { s * 3.25 - 0.14, s * 3.25 + 0.14, z[2] - 0.2, z[2] + 0.2, 6.6 }, SIDE, { skip = "tb" })
			end
		end)
		hexa(K, { -0.14, 0.14, -4.1, -3.8, 4.4 }, { -0.14, 0.14, -2.9, -2.6, 6.6 }, SIDE, { skip = "tb" })
		K:layer("glass")
		hexa(K, { -3.7, 3.7, -4.0, -3.95, 4.4 }, { -3.15, 3.15, -2.75, -2.7, 6.6 }, "#22375e", { skip = "tbk" })
		both(function(s)
			hexa(K, { s * 3.8 - 0.03, s * 3.8 + 0.03, -3.8, 3.6, 4.45 }, { s * 3.22 - 0.03, s * 3.22 + 0.03, -2.6, 3.6, 6.6 }, "#22375e", { skip = "tbfk" })
		end)
		K:layer("trim")
		K:color(BLACK):box(0, 1.2, 0, 5.8, 0.4, 17, { bottom = true })
		-- slats, lamps, bumper with winch
		for i = -3, 3 do
			K:color(BLACK):box(i * 0.6, 2.1, -8.86, 0.34, 1, 0.12)
		end
		K:color(DARK):box(0, 1.2, -9.25, 7.6, 0.9, 0.6, { bottom = true })
		K:color(GREY):box(0, 1.35, -9.7, 2, 0.7, 0.6, { bottom = true })
		K:color(DARK):box(0, 1.2, 9.25, 7.4, 0.8, 0.5, { bottom = true })
		K:color("#232428"):box(0, 1.6, 0, 5.6, 0.3, 7.4)
		both(function(s)
			K:color(DARK):box(s * 3.95, 1.9, 0, 0.5, 0.35, 7.6, { bottom = true })
			K:color(DARK):box(s * 3.98, 3.9, -1.2, 0.14, 0.25, 0.8, { bottom = true })
			K:color(DARK):box(s * 3.98, 3.9, 2.4, 0.14, 0.25, 0.8, { bottom = true })
			K:color(DARK):box(s * 4.4, 4.6, -3.6, 0.6, 1.1, 0.25, { bottom = true })
			K:color("#33353b"):box(s * 1.7, 1.9, -0.6, 1.9, 0.7, 2) -- seats
			K:box(s * 1.7, 2.4, 0.5, 1.9, 2.4, 0.5)
			K:box(s * 1.7, 1.9, 2.4, 1.9, 0.7, 2)
			K:box(s * 1.7, 2.4, 3.4, 1.9, 2.2, 0.4)
		end)
		-- ring mount with a heavy gun
		K:color(DARK):cyl(0, 6.95, 0.6, 1.5, 0.35, 12)
		K:color("#565d44"):box(0, 7.2, -0.8, 2.4, 1.5, 0.2, { bottom = true })
		K:color(BLACK):box(0, 7.7, -0.6, 0.5, 0.5, 2.4, { bottom = true })
		K:box(0, 7.85, -3.1, 0.2, 0.2, 3.2, { bottom = true })
		K:color("#4d5736"):box(0.55, 7.5, -0.3, 0.5, 0.6, 0.8, { bottom = true })
		-- jerry cans, spare, aerial
		K:color("#565d44"):box(-1.8, 4.4, 8.2, 1, 1.5, 0.6)
		K:box(-0.6, 4.4, 8.2, 1, 1.5, 0.6)
		K:color(BLACK):box(3.2, 4.4, 8, 0.12, 6, 0.12)
		K:layer("neon")
		both(function(s)
			K:color(WHITE):box(s * 3.1, 2.45, -9.02, 0.8, 0.65, 0.1, { bottom = true })
			K:color("#b8140f"):box(s * 3.1, 2.6, 9.04, 0.7, 0.45, 0.1, { bottom = true })
		end)
		K:sign("VERANO ARMY", 4.12, 3.35, 0, 4.4, 0.7, -90, { ink = "#2e3322" })
		K:sign("VERANO ARMY", -4.12, 3.35, 0, 4.4, 0.7, 90, { ink = "#2e3322" })
	end

	-- Main battle tank: wedge front, skirts over the tracks; the turret is its own section so that the game can turn it.
	function make.Juggernaut(K)
		K:size(12, 25, 9)
		K.wheelbase, K.tall, K.tints = 15, 9, { "#737a52", "#b7a47a", "#565d44" }
		K.wheels = { x = 4.9, r = 1.7, kind = "WheelTruck" }
		K:layer("paint")
		-- hull tub with a wedge nose
		local secs = {
			{ V(-3.6, 1.2, -9.5), V(3.6, 1.2, -9.5), V(3.6, 3.4, -12.3), V(-3.6, 3.4, -12.3) },
		}
		local _ = secs
		hexa(K, { -3.6, 3.6, -9, 11, 1.2 }, { -3.6, 3.6, -9, 11.6, 4.8 }, SIDE, { skip = "tbf" })
		K:quad(V(3.6, 1.2, -9), V(-3.6, 1.2, -9), V(-3.6, 3.3, -12.4), V(3.6, 3.3, -12.4), LOW)
		K:quad(V(3.6, 3.3, -12.4), V(-3.6, 3.3, -12.4), V(-3.6, 5, -6.4), V(3.6, 5, -6.4), SHOULDER)
		K:tri(V(3.6, 1.2, -9), V(3.6, 3.3, -12.4), V(3.6, 5, -6.4), SIDE)
		K:tri(V(-3.6, 1.2, -9), V(-3.6, 5, -6.4), V(-3.6, 3.3, -12.4), SIDE)
		K:quad(V(3.6, 5, -6.4), V(-3.6, 5, -6.4), V(-3.6, 4.8, 11.6), V(3.6, 4.8, 11.6), TOP)
		both(function(s)
			-- track guards and skirts in five plates
			hexa(K, { s * 4.8 - 1.25, s * 4.8 + 1.25, -11.6, 11.8, 4.1 }, { s * 4.8 - 1.25, s * 4.8 + 1.2, -11, 11.4, 4.75 }, SHOULDER, { top = TOP })
			for i = 0, 4 do
				local z = -9.6 + i * 4.3
				hexa(K, { s * 6.0 - 0.12, s * 6.0 + 0.1, z - 2.05, z + 2.05, 2.1 }, { s * 6.0 - 0.12, s * 6.0 + 0.05, z - 2.05, z + 2.05, 4.3 }, if i % 2 == 0 then SIDE else SHOULDER)
			end
		end)
		K:layer("trim")
		both(function(s)
			-- tracks: a long loop with road wheels
			local loop = { { -11.6, 2.6 }, { -10.8, 3.9 }, { 10.6, 3.9 }, { 11.7, 2.7 }, { 9.4, 0.05 }, { -9.0, 0.05 } }
			for i, p in loop do
				local q = loop[i % #loop + 1]
				local x0, x1 = s * 4.75 - 1.05, s * 4.75 + 1.05
				K:quad(V(x1, p[2], p[1]), V(x0, p[2], p[1]), V(x0, q[2], q[1]), V(x1, q[2], q[1]), if i == 5 then "#0f1012" else "#1c1d20")
			end
			local pts, rev = {}, {}
			for i, p in loop do
				pts[i] = V(s * 5.8, p[2], p[1])
			end
			for i = #pts, 1, -1 do
				rev[#rev + 1] = pts[i]
			end
			K:poly(if s > 0 then rev else pts, "#17181b")
			for i = 0, 6 do
				K:color("#4d5736"):wheel(s * 5.85, 1.45, -8.6 + i * 2.9, 1.3, 0.2, 12, { top = "#6a7250" })
				K:color("#2b2d33"):wheel(s * 5.95, 1.45, -8.6 + i * 2.9, 0.4, 0.2, 8)
			end
			K:color("#3b4429"):box(s * 4.6, 4.75, 7.5, 2, 1.2, 4)
			K:color(DARK):box(s * 2.6, 3.7, -12.2, 0.9, 0.7, 0.5)
		end)
		K:color(DARK):box(0, 1.6, 11.7, 5, 2.4, 0.3, { bottom = true })
		for i = -3, 3 do
			K:color("#33363d"):box(i * 0.9, 4.85, 9, 0.5, 0.15, 4)
		end
		K:color("#2b2d33"):box(2.3, 4.9, -4.8, 1.8, 0.35, 1.8)
		K:layer("neon")
		both(function(s)
			K:color(WHITE):box(s * 2.6, 3.8, -12.5, 0.6, 0.45, 0.1, { bottom = true })
			K:color("#b8140f"):box(s * 3, 3.9, 11.75, 0.6, 0.35, 0.1, { bottom = true })
		end)
		-- turret
		K:layer("paint_Turret")
		hexa(K, { -4.2, 4.2, -4.6, 6.6, 5 }, { -3.0, 3.0, -2.2, 5.8, 8 }, SIDE, { skip = "b", top = TOP, front = SHOULDER })
		hexa(K, { -4.5, -3.2, 1.5, 7, 5.6 }, { -4.3, -2.9, 1.5, 6.8, 7.3 }, SHOULDER, { top = TOP })
		hexa(K, { 3.2, 4.5, 1.5, 7, 5.6 }, { 2.9, 4.3, 1.5, 6.8, 7.3 }, SHOULDER, { top = TOP })
		hexa(K, { -0.9, 0.9, -5.6, -3.2, 5.6 }, { -0.8, 0.8, -5.2, -3.2, 7.2 }, SHOULDER, { top = TOP })
		K:color(SIDE):cyl(1.3, 8, 2.4, 1.35, 0.6, 10, { top = SHOULDER })
		K:cyl(-1.5, 8, 2.8, 1.1, 0.35, 10, { top = SHOULDER })
		K:layer("trim_Turret")
		local function tube(z0, z1, r, col)
			K:color(col)
			K:at(CFrame.new(0, 6.4, z1) * CFrame.Angles(math.rad(-90), 0, 0), function()
				K:cyl(0, 0, 0, r, z1 - z0, 10, { bottom = true })
			end)
		end
		tube(-17.4, -5.2, 0.36, "#5a6142")
		tube(-12.6, -10.2, 0.56, "#4d5736")
		tube(-18.2, -17.2, 0.55, "#2b2d33")
		K:color(BLACK):box(1.3, 9.2, 1.4, 0.3, 0.35, 3, { bottom = true })
		K:box(1.3, 8.6, 2.4, 0.4, 0.8, 0.4)
		K:color("#22375e"):box(1.3, 8.2, 0.98, 1.2, 0.3, 0.12, { bottom = true })
		for i = 0, 2 do
			both(function(s)
				K:color(DARK):box(s * (3.7 + i * 0.12), 6.6, -1.6 + i * 0.8, 0.5, 0.5, 0.9, { bottom = true })
			end)
		end
		K:color(BLACK):box(-2.6, 7.9, 5.4, 0.12, 7, 0.12)
		K:color("#3b4429"):box(0, 5.8, 7.3, 6, 1.6, 1.2, { bottom = true })
	end
end
