--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local function makeTests(): { [string]: () -> () }
	local Safehouse = loadShared("Logic/Safehouse")
	local function who(inside: boolean, home: boolean, crew: boolean, police: boolean)
		return { inside = inside, home = home, crew = crew, police = police }
	end
	return {
		["an unlocked door opens for everybody"] = function()
			expect.eq(Safehouse.mayOpen(false, who(false, false, false, false)), true)
			expect.eq(Safehouse.mayOpen(false, who(false, false, false, true)), true)
		end,
		["a locked one only for people inside, the owner and their crew"] = function()
			expect.eq(Safehouse.mayOpen(true, who(false, false, false, false)), false)
			expect.eq(Safehouse.mayOpen(true, who(true, false, false, false)), true)
			expect.eq(Safehouse.mayOpen(true, who(false, true, false, false)), true)
			expect.eq(Safehouse.mayOpen(true, who(false, false, true, false)), true)
		end,
		["police stay out of a locked house, their own home too, but can get out of it"] = function()
			expect.eq(Safehouse.mayOpen(true, who(false, true, true, true)), false)
			expect.eq(Safehouse.mayOpen(true, who(true, false, false, true)), true)
		end,
		["strangers outside and police never lock it"] = function()
			expect.eq(Safehouse.mayLock(who(false, false, false, false)), false)
			expect.eq(Safehouse.mayLock(who(true, true, true, true)), false)
			expect.eq(Safehouse.mayLock(who(true, false, false, false)), true)
			expect.eq(Safehouse.mayLock(who(false, false, true, false)), true)
		end,
		["it unlocks a while after the last one left"] = function()
			expect.eq(Safehouse.unlocks(nil), false)
			expect.eq(Safehouse.unlocks(1), false)
			expect.eq(Safehouse.unlocks(Safehouse.EMPTY_SECONDS), true)
		end,
		["glass is put back late and only when nobody is near"] = function()
			expect.eq(Safehouse.mends(60, 500), false)
			expect.eq(Safehouse.mends(130, 10), false)
			expect.eq(Safehouse.mends(130, 500), true)
		end,
		["the police know the house they saw somebody run into"] = function()
			expect.eq(Safehouse.known(true, nil), true)
			expect.eq(Safehouse.known(false, nil), false)
			expect.eq(Safehouse.known(false, Vector3.new(0, 3, -30)), true)
			expect.eq(Safehouse.known(false, Vector3.new(200, 3, 0)), false)
		end,
		["inside is between the walls"] = function()
			expect.eq(Safehouse.inside(Vector3.new(0, 3.5, 0)), true)
			expect.eq(Safehouse.inside(Vector3.new(0, 3.5, -22)), false)
			expect.eq(Safehouse.inside(Vector3.new(27, 3.5, 0)), false)
			expect.eq(Safehouse.inside(Vector3.new(0, 20, 0)), false)
		end,
		["walking to the front from anywhere never crosses the house"] = function()
			local starts = {
				Vector3.new(0, 3, 60),
				Vector3.new(-50, 3, 5),
				Vector3.new(27, 3, 22),
				Vector3.new(25.5, 3, 0),
				Vector3.new(10, 3, -22),
				Vector3.new(0, 3, -80),
			}
			for _, from in starts do
				for _, x in { 0, 12, 18 } do
					local p, arrived = from, false
					for _ = 1, 400 do
						local way, through = Safehouse.wayIn(p, x)
						if through then
							arrived = true
							break
						end
						local step = way - p
						p += if step.Magnitude > 1 then step.Unit else step
						expect.eq(Safehouse.inside(p), false)
					end
					expect.eq(arrived, true)
				end
			end
		end,
		["and out by the door from the back room"] = function()
			local p = Vector3.new(15, 3, 12)
			for _ = 1, 200 do
				local way = Safehouse.wayOut(p, 0)
				local step = way - p
				if step.Magnitude < 0.5 then
					break
				end
				p += if step.Magnitude > 1 then step.Unit else step
			end
			expect.eq(math.abs(p.Z - Safehouse.OUT) < 1, true)
			expect.eq(math.abs(p.X) < 2, true)
		end,
		["from a window to anywhere in the room without walking into the bed"] = function()
			for _, x in { 12.125, 17.875 } do
				for _, goal in { Vector3.new(20, 3, 0), Vector3.new(17.9, 3, 10), Vector3.new(-10, 3, 12) } do
					local p = Vector3.new(x, 3, Safehouse.IN)
					for _ = 1, 200 do
						local step = (Safehouse.roundBed(p, goal) or goal) - p
						if step.Magnitude < 0.3 then
							break
						end
						p += if step.Magnitude > 0.5 then step.Unit * 0.5 else step
						expect.eq(p.X > 12.6 and p.Z > -14.6 and p.Z < -6.4, false)
					end
					expect.eq((p - goal).Magnitude < 0.5, true)
				end
			end
		end,
		["officers wait next to each other, off the walls"] = function()
			for a = 1, 8 do
				expect.eq(Safehouse.post(a, 12).Z < Safehouse.OUT, true)
				for b = a + 1, 8 do
					expect.eq((Safehouse.post(a, 12) - Safehouse.post(b, 12)).Magnitude > 3, true)
				end
			end
		end,
	}
end

return makeTests()
