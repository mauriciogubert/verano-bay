-- Studio tool: road furniture meshes (lane dashes, zebra crossings, signal masts, railway crossing gear) for BuildStreets.
--   require(game.ServerStorage.Tools.Kit_Roads).build()
local MeshKit = require(script.Parent.MeshKit)

local Kit = {}

local WHITE, STEEL, DARK = "#f2f2f0", "#4a4f5c", "#1e2129"

function Kit.Dashes(name, long, gap, width, length)
	local K = MeshKit.new(name)
	K.collide = { trim = "none" }
	K:layer("trim")
	K:color(WHITE)
	local z = -length / 2
	while z + long <= length / 2 + 0.01 do
		local w = width / 2
		K:quad(Vector3.new(-w, 0.05, z + long), Vector3.new(w, 0.05, z + long), Vector3.new(w, 0.05, z), Vector3.new(-w, 0.05, z))
		z += long + gap
	end
	return K:finish()
end

function Kit.Signal()
	local K = MeshKit.new("RD_Signal")
	K:layer("trim")
	K:color(STEEL)
	K:cyl(0, 0, 0, 1.1, 1.6, 6)
	K:cyl(0, 1.6, 0, 0.55, 20, 6, { r2 = 0.4 })
	K:box(7, 20.4, 0, 14, 0.6, 0.6, { bottom = true })
	K:box(2, 18.9, 0, 0.4, 1.8, 0.4)
	K:color(DARK)
	K:box(12, 16, 0, 2.4, 6.2, 1.3, { bottom = true })
	K:box(12, 15.6, 0.1, 3.2, 7, 0.4, { bottom = true })
	for k = -1, 1 do
		K:box(12, 19 + k * 1.8 + 0.7, -1.1, 1.7, 0.2, 1, { bottom = true })
	end
	-- A second, low head on the pole for whoever stands at the line.
	K:box(0, 9, -0.9, 1.6, 4, 1, { bottom = true })
	return K:finish()
end

function Kit.WalkPost()
	local K = MeshKit.new("RD_WalkPost")
	K.collide = { trim = "none" }
	K:layer("trim")
	K:color(STEEL)
	K:cyl(0, 0, 0, 0.28, 8.6, 5)
	K:color(DARK)
	K:box(0, 6.9, 0.35, 1.9, 2.3, 0.5, { bottom = true })
	return K:finish()
end

-- Level crossing: deck between the rails' level and the street, 60 wide (X), 100 long (Z); the track runs along X.
function Kit.Crossing()
	local K = MeshKit.new("RD_Crossing")
	K:layer("trim")
	local W, top = 40, 1.62
	K:color("#46464a")
	for _, s in { 1, -1 } do
		-- ramp up from the street to the deck
		local a, b = Vector3.new(-W / 2, 0, -50 * s), Vector3.new(W / 2, 0, -50 * s)
		local c, d = Vector3.new(W / 2, top, -11 * s), Vector3.new(-W / 2, top, -11 * s)
		if s == 1 then
			K:quad(d, c, b, a)
		else
			K:quad(a, b, c, d)
		end
		for _, x in { -1, 1 } do
			local p, q, r = Vector3.new(x * W / 2, 0, -50 * s), Vector3.new(x * W / 2, top, -11 * s), Vector3.new(x * W / 2, 0, -11 * s)
			if x * s > 0 then
				K:tri(p, q, r)
			else
				K:tri(r, q, p)
			end
		end
	end
	K:color("#8a6a48")
	for _, z in { -8.4, 0, 8.4 } do
		K:box(0, 0, z, W, top, if z == 0 then 5 else 5.4)
	end
	K:color("#f2f2f0")
	for _, s in { 1, -1 } do
		K:box(s * 10, 0.05, s * 46, 20, 0.35, 1.4)
	end
	return K:finish()
end

-- Crossing gate: striped arm (raised), cross sign and lamps; stands beside the street, arm hinge over +X.
function Kit.Gate()
	local K = MeshKit.new("RD_Gate")
	K:layer("trim")
	K:color(STEEL)
	K:box(0, 0, 0, 2.6, 1.2, 2.6)
	K:cyl(0, 1.2, 0, 0.35, 13, 6)
	K:color(DARK)
	K:box(0, 8, -0.5, 5.4, 1.8, 0.5, { bottom = true })
	K:color(WHITE)
	for _, t in { 45, -45 } do
		K:at(CFrame.new(0, 12.6, -0.6) * CFrame.Angles(0, 0, math.rad(t)), function()
			K:box(0, -3.4, 0, 1, 6.8, 0.25, { bottom = true })
		end)
	end
	K:at(CFrame.new(0.4, 3, 0) * CFrame.Angles(0, 0, math.rad(-12)), function()
		for i = 0, 8 do
			K:color(if i % 2 == 0 then "#d83a34" else WHITE)
			K:box(0, i * 2.2, 0, 0.7, 2.2, 0.4, { top = nil })
		end
	end)
	K:layer("neon")
	K:color("#ff4038")
	K:box(-1.8, 8.3, -0.9, 1.1, 1.1, 0.3, { bottom = true })
	K:box(1.8, 8.3, -0.9, 1.1, 1.1, 0.3, { bottom = true })
	return K:finish()
end

function Kit.build()
	Kit.Dashes("RD_Dashes", 10, 14, 0.6, 322)
	local K = MeshKit.new("RD_Zebra")
	K.collide = { trim = "none" }
	K:layer("trim")
	K:color(WHITE)
	for i = 0, 7 do
		local z = -24 + i * 6 + 1.5
		K:quad(Vector3.new(-5, 0.05, z + 3), Vector3.new(5, 0.05, z + 3), Vector3.new(5, 0.05, z), Vector3.new(-5, 0.05, z))
	end
	K:finish()
	Kit.Signal()
	Kit.WalkPost()
	Kit.Crossing()
	Kit.Gate()
	return "ok"
end

return Kit
