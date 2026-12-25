--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector2 = roblox.Vector2

local SCREENS = { Vector2.new(1920, 1080), Vector2.new(1280, 720), Vector2.new(1024, 768) }
local PHONES = { Vector2.new(844, 390), Vector2.new(667, 375) }

local function makeTests(): { [string]: () -> () }
	local HudLayout = loadShared("Logic/HudLayout")
	local CaptionQueue = loadShared("Logic/CaptionQueue")

	return {
		["the map and the speed stay on screen and apart"] = function()
			for touch, list in { [false] = SCREENS, [true] = PHONES } :: any do
				for _, screen in list do
					local map, speed = HudLayout.map(screen, touch), HudLayout.speed(screen, touch)
					for _, r in { map, speed } do
						expect.truthy(
							r.x >= 0 and r.y >= 0 and r.x + r.w <= screen.X and r.y + r.h <= screen.Y,
							tostring(screen)
						)
					end
					local body = HudLayout.body(screen, touch)
					expect.truthy(
						body.y >= 0 and (body.x > map.x + map.w or body.y + body.h < map.y),
						"the figure is clear of the map"
					)
					expect.truthy(body.x + body.w < speed.x or body.y + body.h < speed.y, "and of the dial")
					expect.truthy(speed.x >= map.x + map.w or speed.y >= map.y + map.h, "apart")
				end
			end
			local ref = HudLayout.map(Vector2.new(1600, 900), false)
			expect.eq(ref.x, 27)
			expect.eq(ref.y, 736)
			expect.eq(HudLayout.needle(0), -HudLayout.SWEEP / 2)
			expect.eq(HudLayout.needle(2), HudLayout.SWEEP / 2)
		end,
		["the map turns so that ahead is up"] = function()
			-- Facing east, something to the east is straight ahead and south is to the right.
			local r, u = HudLayout.turn(10, 0, 1, 0)
			expect.truthy(math.abs(r) < 1e-6 and math.abs(u - 10) < 1e-6)
			r, u = HudLayout.turn(0, 10, 1, 0)
			expect.truthy(math.abs(r - 10) < 1e-6 and math.abs(u) < 1e-6)
			-- Facing north, east is to the right.
			r, u = HudLayout.turn(10, 0, 0, -1)
			expect.truthy(math.abs(r - 10) < 1e-6 and math.abs(u) < 1e-6)
		end,
		["rim markers land on the rim"] = function()
			local x, y = HudLayout.edge(50, 30, 1, 0, 100, 60)
			expect.eq(x, 100)
			expect.eq(y, 30)
			x, y = HudLayout.edge(50, 30, 0, -5, 100, 60)
			expect.eq(y, 0)
			x, y = HudLayout.edge(50, 30, -100, 60, 100, 60)
			expect.truthy(math.abs(x) < 1e-6 or math.abs(y - 60) < 1e-6)
		end,
		["captions wait their turn"] = function()
			local q = CaptionQueue.new()
			q:say("one", 0, 3)
			q:say("two", 0, 3)
			expect.eq(q:step(0), "one")
			expect.eq(q:step(1), "one")
			expect.eq(q:step(1.8), "two") -- the first gives way early because one waits
			expect.eq(q:step(4), "two")
			expect.eq(q:step(4.9), nil)
		end,
		["an urgent caption goes first, a repeat is not queued"] = function()
			local q = CaptionQueue.new()
			q:say("a", 0, 5)
			q:step(0)
			q:say("b", 0, 5)
			q:say("b", 0, 5)
			q:say("now", 0.1, 5, true)
			expect.eq(q:step(0.8), "now")
			expect.eq(#q.waiting, 1)
		end,
		["held captions show when nothing else does"] = function()
			local q = CaptionQueue.new()
			q:hold("jail", "0:30", 1)
			q:hold("down", "5", 5)
			expect.eq(q:step(0), "5")
			q:say("hi", 0, 2)
			expect.eq(q:step(0), "hi")
			q:hold("down", nil)
			expect.eq(q:step(3), "0:30")
		end,
	}
end

return makeTests()
