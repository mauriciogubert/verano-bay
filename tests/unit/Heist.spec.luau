--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local Vector2 = roblox.Vector2
local CFrame = roblox.CFrame

local EVENTS = { "approach", "first", "alarm", "last", "police", "escaped", "busted" }

local function makeTests(): { [string]: () -> () }
	local Heist = loadShared("Logic/Heist")
	local Lines = loadShared("Config/HeistLines")
	local Contracts = loadShared("Config/Contracts")
	local Art = loadShared("Config/Art")
	local defs = loadShared("Config/Robberies").defs

	return {
		["every prompt step belongs to an objective"] = function()
			for id, def in defs do
				for key, step in def.steps do
					if step.gate ~= "never" then
						local objective = Heist.objective(id, { [key] = true })
						expect.truthy(objective, `{id}.{key}`)
						local title, hint = Heist.objectiveText(id, objective)
						expect.truthy(title and hint, `{id}.{key} text`)
					end
				end
			end
			for id in Lines.extra do
				expect.truthy(Heist.objectiveText("Bank", id), id)
			end
		end,
		["objectives come in order"] = function()
			expect.eq(Heist.objective("Casino", { cage = true, keycard = true }), "card")
			expect.eq(Heist.objective("Casino", { cage = true }), "cage")
			expect.eq(Heist.objective("Casino", {}), nil)
		end,
		["every robbery has two to four lines per event"] = function()
			for id in defs do
				for _, event in EVENTS do
					local list = Lines.lines[id] and Lines.lines[id][event]
					expect.truthy(list and #list >= 2 and #list <= 4, `{id}.{event}`)
					for _, line in list do
						expect.truthy(#line <= 80, `{id}.{event} is short`)
					end
				end
				for step, show in Lines.items[id] or {} do
					expect.truthy(defs[id].steps[step], `{id}.{step} exists`)
					expect.truthy(#show.list > 0, `{id}.{step} has names`)
				end
			end
		end,
		["one contract per robbery, with real icons"] = function()
			local seen = {}
			for _, contract in Contracts do
				expect.truthy(defs[contract.kind], contract.kind)
				expect.falsy(seen[contract.kind], contract.kind .. " once")
				seen[contract.kind] = true
				expect.truthy(Art.icons[contract.icon], contract.kind .. " icon")
				for _, name in contract.props do
					expect.truthy(Art.icons[name], `{contract.kind} prop {name}`)
				end
			end
			for id, def in defs do
				expect.truthy(seen[id], id .. " has a contract")
				expect.truthy(def.difficulty >= 1 and def.difficulty <= 5, id .. " difficulty")
			end
		end,
		["rewards"] = function()
			local low, high = Heist.reward(defs.CornerStore)
			expect.eq(low, 600)
			expect.eq(high, 1100)
			low, high = Heist.reward(defs.Bank, 20000)
			expect.eq(low, 1000)
			expect.eq(high, 20000)
			low, high = Heist.reward(defs.Exotic)
			expect.eq(low, 3000)
			expect.eq(high, 9000)
			expect.eq(Heist.commas(1234567), "1,234,567")
			expect.eq(Heist.commas(-120), "-120")
			expect.eq(Heist.clock(125), "2:05")
		end,
		["when a job can be done"] = function()
			local one = Heist.status({ { State = "OPEN", ClosesAt = 0 } }, 100)
			expect.eq(one.text, "Ready")
			expect.eq(one.ready, true)
			expect.eq(Heist.status({ { State = "OPEN", ClosesAt = 165 } }, 100).text, "Ready, closes in 1:05")
			local shops =
				Heist.status({ { State = "COOLDOWN", ReopensAt = 130 }, { State = "OPEN" }, { State = "OPEN" } }, 100)
			expect.eq(shops.text, "Ready, 2 of 3 places")
			expect.eq(Heist.status({ { State = "IN_PROGRESS" } }, 100).ready, false)
			local shut =
				Heist.status({ { State = "CLOSED", OpensAt = 400 }, { State = "COOLDOWN", ReopensAt = 160 } }, 100)
			expect.eq(shut.text, "Opens in 1:00")
			expect.eq(Heist.status({}, 100).ready, false)
		end,
		["text never drops below 14"] = function()
			expect.eq(Heist.textSize(15, Heist.scale(Vector2.new(667, 317))), 14)
			expect.truthy(Heist.textSize(20, Heist.scale(Vector2.new(1920, 1080))) > 20)
		end,
		["the freight train leads to a bike first, then to the train"] = function()
			local ride = defs.Train.ride
			expect.eq(ride, "bike")
			expect.eq(Heist.bikeFirst(ride, false, false), true, "marked on foot or in a car")
			expect.eq(Heist.bikeFirst(ride, true, false), false, "once on a bike")
			expect.eq(Heist.bikeFirst(ride, false, true), false, "already robbing it")
			expect.eq(Heist.bikeFirst(defs.Bank.ride, false, false), false, "other jobs go straight there")
		end,
		["the close-up sits between the head and the target"] = function()
			local head = Vector3.new(0, 5, 8)
			local eye, aim = Heist.closeUp(head, CFrame.new(0, 3, 0), Vector3.new(14, 10, 0.6))
			expect.truthy(math.abs(aim.Z - 0.3) < 1e-5, "aims at the near face")
			local d = (eye - aim).Magnitude
			expect.truthy(d >= 2.39 and d <= 4.21, `distance {d}`)
			expect.truthy((head - eye).Magnitude <= (head - aim).Magnitude, "not behind the player")
			local inside = Heist.closeUp(Vector3.new(0, 3, 0), CFrame.new(0, 3, 0), Vector3.new(4, 4, 4))
			expect.truthy(inside == inside, "no NaN when standing in it")
		end,
	}
end

return makeTests()
