--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local function makeTests(): { [string]: () -> () }
	local TrackPath = loadShared("Logic/TrackPath")
	local Railway = loadShared("Config/Railway")
	local path = TrackPath.main()

	return {
		["the loop closes: position, heading and length wrap round"] = function()
			local a, b = path:at(0), path:at(path.length)
			expect.truthy((a.Position - b.Position).Magnitude < 0.01, "same place")
			expect.truthy(a.LookVector:Dot(b.LookVector) > 0.99999, "same heading")
			local before, after = path:at(-30), path:at(path.length - 30)
			expect.truthy((before.Position - after.Position).Magnitude < 0.01, "a negative s wraps")
			expect.truthy(path.length > 25000 and path.length < 40000, `once round the island: {path.length}`)
		end,
		["s is measured in studs along the track"] = function()
			local last = path:at(0).Position
			local sum = 0
			for s = 10, path.length, 10 do
				local pos = path:at(s).Position
				local step = (pos - last).Magnitude
				expect.truthy(math.abs(step - 10) < 0.1, `10 studs at {s}: {step}`)
				sum += step
				last = pos
			end
			sum += (path:at(path.length).Position - last).Magnitude
			expect.truthy(math.abs(sum - path.length) < path.length * 0.001, `{sum} against {path.length}`)
		end,
		["it bends gently and without kinks"] = function()
			local last = path:at(0)
			for s = 10, path.length, 10 do
				local here = path:at(s)
				expect.truthy(path:radius(s) > 220, `radius at {s}: {path:radius(s)}`)
				local turn = math.deg(math.acos(math.clamp(here.LookVector:Dot(last.LookVector), -1, 1)))
				expect.truthy(turn < 3, `turn in 10 studs at {s}: {turn}`)
				expect.truthy(here.UpVector.Y > 0.998, `upright at {s}`)
				last = here
			end
		end,
		["it never climbs more than 4 in 100"] = function()
			for s = 0, path.length, 10 do
				expect.truthy(math.abs(path:grade(s)) < 0.04, `grade at {s}: {path:grade(s)}`)
			end
		end,
		["the rail corridor stays straight and level"] = function()
			local from = path:nearest(Vector3.new(-1700, 0.4, -1372))
			local to = path:nearest(Vector3.new(2600, 0.4, -1372))
			expect.truthy(math.abs(to - from - 4300) < 0.5, `{to - from} studs`)
			for s = from, to, 50 do
				local cf = path:at(s)
				expect.truthy(math.abs(cf.Position.Z + 1372) < 0.01, `z at {s}`)
				expect.truthy(math.abs(cf.Position.Y - 0.4) < 0.01, `y at {s}`)
				expect.truthy(cf.LookVector.X > 0.9999, "runs east")
			end
			for _, at in Railway.STATIONS do
				local _, away = path:nearest(Vector3.new(at[1], 0.4, at[2]))
				expect.truthy(away < 0.1, "a station on the track")
			end
		end,
		["nearest finds the way back from beside the track"] = function()
			for _, s in { 5, 4321.5, 12000, path.length - 7 } do
				local cf = path:at(s)
				local found, away = path:nearest((cf * CFrame.new(9, 0, 0)).Position)
				expect.truthy(math.abs(found - s) < 0.5, `{found} for {s}`)
				expect.truthy(math.abs(away - 9) < 0.1, "9 studs off")
			end
		end,
		["a bend leans inwards"] = function()
			local points = {}
			for k = 0, 11 do -- clockwise seen from above (x east, z south): turning right
				local a = k / 12 * math.pi * 2
				table.insert(points, Vector3.new(math.cos(a) * 500, 0, math.sin(a) * 500))
			end
			local ring = TrackPath.new(points, 2)
			local cf = ring:at(100)
			expect.truthy(cf.RightVector:Dot(-cf.Position.Unit) > 0.99, "the middle is on the right")
			expect.truthy(cf.RightVector.Y < -0.02, "the right side is lower")
			expect.truthy(ring:radius(100) > 440 and ring:radius(100) < 500, "about the ring's radius")
		end,
	}
end

return makeTests()
