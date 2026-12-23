--!strict
-- Studio tool: the South Shore railway, its freight train and the motorcycle ramps.
--   require(a copy of this beside HeistKit, SiteKit and BuildHaul).build()
-- Replaces its own earlier build only (Map.HeistSites.RailwayDecor, Map.Robberies.SouthShoreFreight).
-- The track runs along world X at z = TRACK_Z; the train is built around its own middle, front towards +X.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent and script.Parent:FindFirstChild("HeistKit") or game.ServerStorage.Tools.HeistKit) :: any
local C = Kit.C
local M = Enum.Material

local BuildRailway = {}

local TRACK_Z = -1372 -- clear of the bent southern edge of Downtown (z = -1342 at its furthest)
local GROUND = 0.4
local X0, X1 = -1700, 3040 -- the coast road is to the west, Old Town to the east
local HALF_TRAIN = 152
local DECK = 5.6 -- deck height above the ground

function BuildRailway.build(): { [string]: any }
	local map = Workspace:FindFirstChild("Map") :: any
	local home = map:FindFirstChild("HeistSites") or Instance.new("Folder")
	home.Name = "HeistSites"
	home.Parent = map
	for _, old in { home:FindFirstChild("RailwayDecor"), map.Robberies:FindFirstChild("SouthShoreFreight") } do
		old:Destroy()
	end

	-- Track.
	local r = Kit.site("Railway", CFrame.new(0, GROUND, TRACK_Z))
	local length = X1 - X0
	local pieces = math.ceil(length / 1800)
	for k = 0, pieces - 1 do
		local w = length / pieces
		local x = X0 + w * (k + 0.5)
		r:box("Ballast", w, 5.2, 15, x, -4.6, 0, Color3.fromRGB(116, 110, 104), M.Pebble)
		for _, z in { -3.2, 3.2 } do
			r:box("Rail", w, 0.5, 0.4, x, 0.9, z, C.STEEL, M.Metal, { solid = false })
		end
	end
	for x = X0 + 8, X1 - 8, 14 do
		r:box("Sleeper", 2, 0.4, 10, x, 0.55, 0, Color3.fromRGB(82, 66, 54), M.Wood, { solid = false })
	end
	for x = X0 + 400, X1 - 400, 190 do
		r:post("SignalPost", 0.35, 20, x, 0, -11, C.CHARCOAL, M.Metal)
		r:box("SignalArm", 0.6, 3.6, 1.6, x, 16, -10.4, C.CHARCOAL, M.Metal, { solid = false })
		r:box("SignalLight", 0.3, 0.9, 0.9, x + 0.4, 18, -10.4, Color3.fromRGB(80, 220, 120), M.Neon, { solid = false })
	end
	-- A freight shed at each end hides the turnround.
	for _, e in { { X0 + 190, 1 }, { X1 - 190, -1 } } do
		local x = e[1]
		for _, z in { -14, 14 } do
			r:box("ShedWall", 360, 26, 2, x, 0, z, Color3.fromRGB(134, 82, 66), M.Brick)
		end
		for k = -8, 8 do
			r:box("ShedRib", 3, 27, 31, x + k * 21, 0, 0, C.CHARCOAL, M.Metal, { solid = false }).Transparency = 1
			for _, z in { -15.4, 15.4 } do
				r:box("ShedPilaster", 3, 27, 1.4, x + k * 21, 0, z, C.CREAM, M.Limestone, { solid = false })
			end
		end
		r:box("ShedRoof", 366, 1.4, 34, x, 26, 0, C.STEEL, M.CorrodedMetal)
		r:box("ShedMonitor", 340, 5, 12, x, 27, 0, C.TEAL, M.Glass)
		r:sign("SOUTH SHORE FREIGHT", 120, 9, x, 13, 16.6, C.WHITE, C.TEAL, 180)
		r:box("Buffer", 3, 5, 9, x - e[2] * 184, 0, 0, Color3.fromRGB(196, 60, 48), M.Metal)
	end
	for _, d in r.decor:GetChildren() do
		if d.Name == "ShedRib" then
			d:Destroy()
		end
	end

	-- Ramps: a dirt run-up beside the line, then a take-off angled across it. dir = +1 runs with +X.
	local ramps = { { -700, 1 }, { 1750, 1 }, { -600, -1 }, { 2050, -1 } }
	for _, e in ramps do
		local x, dir = e[1], e[2]
		local yaw = math.rad(25)
		local lip = r.origin * CFrame.new(x, 0, 15.5) -- the lip's inner corner clears the train by 1.8
		local heading = Vector3.new(dir * math.cos(yaw), 0, -math.sin(yaw))
		-- A curved take-off: planks that steepen bit by bit, so a bike rides up it instead of hitting its foot.
		local W, PLANK = 12, 7
		local angles = { 1.5, 3, 4.5, 6, 7.5, 9, 10.5, 12, 13.5, 15, 16, 17, 18 }
		local L, H = 0, 0
		for _, a in angles do
			L += PLANK * math.cos(math.rad(a))
			H += PLANK * math.sin(math.rad(a))
		end
		local foot = lip.Position - heading * L
		local at, y = 0, -1.45
		for k, a in angles do
			local run, rise = PLANK * math.cos(math.rad(a)), PLANK * math.sin(math.rad(a))
			local low = foot + heading * at + Vector3.new(0, y, 0)
			local high = low + heading * run + Vector3.new(0, rise, 0)
			local plank = r:box(if k == #angles then "BikeRamp" else "RampPlank", W, 1, PLANK + 0.3, 0, 0, 0, C.WALNUT, M.WoodPlanks)
			plank.CFrame = CFrame.lookAt((low + high) / 2, high) * CFrame.new(0, -0.5, 0)
			if high.Y > 2.5 then
				for _, side in { -W / 2 + 0.6, W / 2 - 0.6 } do
					local post = r:box("RampPost", 0.8, high.Y + 1, 0.8, 0, 0, 0, C.RUST, M.Metal, { solid = false })
					local across = Vector3.new(-heading.Z, 0, heading.X) * side
					post.CFrame = CFrame.new(high.X + across.X, (high.Y - 3) / 2, high.Z + across.Z)
				end
			end
			at += run
			y += rise
		end
		local pad = foot + Vector3.new(-dir * 330, 0, 0)
		local run = r:box("RunUp", 372, 0.3, 24, 0, 0, 0, Color3.fromRGB(150, 122, 88), M.Ground)
		run.CFrame = CFrame.new((foot + pad) / 2 + Vector3.new(dir * 6, -1.3, 0))
		for k = 0, 5 do
			local at = foot + Vector3.new(-dir * (20 + k * 60), -1.4, -13)
			local arrow = r:box("Marker", 1, 5, 1, 0, 0, 0, if k % 2 == 0 then Color3.fromRGB(236, 120, 40) else C.WHITE, M.SmoothPlastic, { solid = false })
			arrow.CFrame = CFrame.new(at + Vector3.new(0, 2.5, 0))
		end
		local bikePad = r:box("BikePad", 8, 0.4, 12, 0, 0, 0, C.CHARCOAL, M.Asphalt)
		bikePad.CFrame = CFrame.lookAt(pad + Vector3.new(0, -1.2, 0), pad + Vector3.new(dir, -1.2, 0))
		CollectionService:AddTag(bikePad, "BikePad")
	end
	r.decor.Parent = home

	-- The train. Built in its own space (local +X = front), then welded to TrainRoot and left anchored for the editor;
	-- TrainService unanchors it. Middle of the train = the site origin.
	local startX = X0 + 190
	local t = Kit.site("SouthShoreFreight", CFrame.new(startX, GROUND, TRACK_Z), "Train", "SOUTH SHORE FREIGHT")
	t.decor:Destroy()
	local cars = Instance.new("Model")
	cars.Name = "Cars"
	t.decor = cars
	local root = t:box("TrainRoot", HALF_TRAIN * 2 - 6, 1.4, 6, 0, 2.8, 0, C.CHARCOAL, M.Metal)
	root.CustomPhysicalProperties = PhysicalProperties.new(4, 0.3, 0, 1, 1)
	local function bogies(x: number)
		for _, bx in { x - 19, x + 19 } do
			t:box("Bogie", 11, 1.8, 7, bx, 1.4, 0, C.CHARCOAL, M.Metal, { solid = false })
			for _, wx in { -3.4, 3.4 } do
				for _, wz in { -3.3, 3.3 } do
					local w = t:box("Wheel", 0.8, 2.8, 2.8, bx + wx, 1.4 - 0.2, wz, C.STEEL, M.Metal, { solid = false })
					w.Shape = Enum.PartType.Cylinder
					w.CFrame *= CFrame.Angles(0, math.rad(90), 0)
				end
			end
		end
	end
	local function deck(x: number, w: number, color: Color3): Part
		local d = t:box("Deck", w, 1.4, 16, x, DECK - 1.4, 0, color, M.DiamondPlate)
		for _, z in { -7.6, 7.6 } do
			t:box("DeckSill", w, 1.6, 0.8, x, DECK - 2.4, z, C.CHARCOAL, M.Metal, { solid = false })
		end
		bogies(x)
		return d
	end
	local S = 60
	-- Locomotive (x = 120).
	deck(2 * S, 58, C.TEAL)
	t:box("LocoHood", 36, 9, 10, 2 * S - 8, DECK, 0, C.TEAL, M.Metal)
	t:box("LocoStripe", 36.2, 1.4, 10.2, 2 * S - 8, DECK + 4, 0, C.GOLD, M.SmoothPlastic, { solid = false })
	t:box("LocoCab", 11, 13, 13, 2 * S + 14, DECK, 0, C.TEAL, M.Metal)
	t:box("LocoGlass", 11.3, 3.4, 12, 2 * S + 14, DECK + 8, 0, Color3.fromRGB(36, 46, 56), M.Glass, { solid = false })
	t:box("LocoNose", 8, 7, 10, 2 * S + 23, DECK, 0, C.TEAL, M.Metal)
	t:box("LocoPlow", 3, 4, 13, 2 * S + 28.5, 0.8, 0, Color3.fromRGB(196, 60, 48), M.Metal, { solid = false })
	for _, z in { -3, 3 } do
		local lamp = t:box("Headlamp", 0.4, 1.4, 1.4, 2 * S + 27.1, DECK + 4.6, z, C.WARM, M.Neon, { solid = false })
		local beam = Instance.new("SpotLight")
		beam.Face, beam.Range, beam.Angle, beam.Brightness = Enum.NormalId.Right, 60, 50, 4
		beam.Parent = lamp
	end
	for k = 0, 3 do
		t:post("LocoFan", 2.2, 0.8, 2 * S - 22 + k * 8, DECK + 9, 0, C.CHARCOAL, M.Metal, { solid = false })
	end
	-- Two landing flatcars either side of the vault car.
	for _, x in { S, -S } do
		deck(x, 58, C.RUST)
		-- Every ramp is on the +Z side, so a rail on the far side catches bikes that land long.
		t:box("CatchRail", 58, 3.4, 0.6, x, DECK, -7.7, C.CHARCOAL, M.Metal)
		for k = -4, 4 do
			t:box("RailStake", 0.6, 3.8, 0.9, x + k * 7, DECK, -7.8, C.GOLD, M.Metal, { solid = false })
		end
		for k = -3, 3 do
			t:box("DeckPlank", 5, 0.12, 15, x + k * 8, DECK, 0, C.WALNUT, M.WoodPlanks, { solid = false })
		end
	end
	t:box("Tarp", 12, 5, 10, S + 20, DECK, 0, Color3.fromRGB(86, 96, 70), M.Fabric)
	t:box("SpoolStack", 10, 6, 10, -S - 22, DECK, 0, C.WALNUT, M.WoodPlanks)
	-- The vault car (x = 0): armoured walls, a hatch at each end.
	deck(0, 58, C.CHARCOAL)
	for _, z in { -7.2, 7.2 } do
		t:box("VaultWall", 54, 11, 1, 0, DECK, z, C.STEEL, M.DiamondPlate)
		for k = -4, 4 do
			t:box("VaultRib", 1.2, 11, 0.6, k * 6.4, DECK, z + (if z > 0 then 0.7 else -0.7), C.CHARCOAL, M.Metal, { solid = false })
		end
	end
	t:box("VaultRoof", 55, 1, 15.4, 0, DECK + 11, 0, C.STEEL, M.DiamondPlate)
	for _, side in { -1, 1 } do
		for _, z in { -5.1, 5.1 } do
			t:box("VaultEnd", 1, 11, 4.2, side * 26.6, DECK, z, C.STEEL, M.DiamondPlate)
		end
		t:box("VaultLintel", 1, 2.6, 6.2, side * 26.6, DECK + 8.4, 0, C.STEEL, M.DiamondPlate)
		t:step(if side < 0 then "hatchA" else "hatchB", 0.8, 8.4, 6, side * 26.6, DECK, 0, C.GOLD, M.CorrodedMetal)
	end
	for k = 0, 2 do
		t:panel(4, 1.4, -16 + k * 16, DECK + 10.6, 0, 20)
	end
	for k = 0, 5 do
		local x, z = -15 + (k % 3) * 15, if k < 3 then -4.6 else 4.6
		t:box("BullionRack", 6, 1.2, 3.4, x, DECK, z, C.CHARCOAL, M.Metal)
		t:step("bullion", 5, 1.6, 2.8, x, DECK + 1.2, z, C.GOLD, M.Foil, { solid = false })
	end
	-- Caboose (x = -120) with the signal box.
	deck(-2 * S, 58, C.RUST)
	t:box("Caboose", 30, 10, 12, -2 * S - 8, DECK, 0, C.RUST, M.Metal)
	t:box("CabooseRoof", 33, 1, 14, -2 * S - 8, DECK + 10, 0, C.CHARCOAL, M.Metal)
	t:box("CabooseGlass", 22, 3, 12.3, -2 * S - 8, DECK + 5, 0, Color3.fromRGB(36, 46, 56), M.Glass, { solid = false })
	t:step("flare", 2, 3.4, 2, -S + 20, DECK, 5.4, Color3.fromRGB(214, 60, 48), M.Metal)
	local pickup = t:box("PickupDeck", 2, 0.2, 2, -S + 4, DECK + 0.1, 0, C.WHITE, nil, { solid = false, clear = 1 })
	pickup.CanQuery = false
	-- Walkways over the couplings.
	for k = -1.5, 1.5 do
		t:box("Walkway", 4, 0.6, 7, k * S, DECK - 0.6, 0, C.STEEL, M.DiamondPlate)
	end
	t:volume(HALF_TRAIN * 2 + 20, 60, 40, 0, -4, 0)
	for _, g in { { S + 6, 0, -90 }, { -S - 8, 3, 90 }, { -2 * S + 14, 0, -90 } } do
		t:guard(g[1], DECK + 0.1, g[2], g[3], nil):SetAttribute("Static", true)
	end

	;(require(script.Parent.BuildHaul) :: any).train(t) -- the models over these blocks
	cars.Parent = t.model
	for _, d in t.model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			d.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = root, d
			weld.Parent = d
		end
	end
	root.RootPriority = 127
	t.model:SetAttribute("Moving", true)
	t.model:SetAttribute("RunFrom", X0 + 190)
	t.model:SetAttribute("RunTo", X1 - 190)
	t.model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(t.model, "HeistTrain")
	t.model.Parent = map.Robberies
	return { track = r.count, train = t.count }
end

return BuildRailway
