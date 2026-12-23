--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local Random = require("./Random")

local function makeTests(): { [string]: () -> () }
	local I = loadShared("Logic/Inventory")
	local Items = loadShared("Config/Items")

	local function totals(model: any): { [string]: number }
		local t: { [string]: number } = {}
		for _, stack in model do
			t[stack.id] = (t[stack.id] or 0) + stack.n
		end
		return t
	end

	local function sound(model: any)
		for address, stack in model do
			assert(I.accepts(address, stack.id), `{stack.id} lies in {address}`)
			assert(stack.n >= 1 and stack.n <= I.stackAt(address, stack.id), `{stack.n} x {stack.id} in {address}`)
		end
	end

	return {
		["8 hotbar slots, 8 worn, and a stash place for every item"] = function()
			expect.eq(#I.slots, 16)
			expect.eq(I.kindOf("w8"), "wheel")
			expect.eq(I.kindOf("w9"), nil)
			expect.eq(I.kindOf("b1"), nil, "no bag slots any more")
			expect.eq(I.kindOf("legs"), "worn")
			expect.eq(I.kindOf("s:MX"), "stash")
			expect.eq(I.kindOf("s:ghost"), nil)
		end,
		["add: onto stacks it has, then free slots, then the stash; returns what is left"] = function()
			local m: any = { w3 = { id = "medkit", n = 4 } }
			expect.eq(I.add(m, "medkit", 3), 0)
			expect.deepEq(m, { w3 = { id = "medkit", n = 5 }, w1 = { id = "medkit", n = 2 } })
			local full: any = {}
			local room = I.room(full, "medkit")
			expect.eq(room, 8 * 5 + 99, "room")
			expect.eq(I.add(full, "medkit", room + 7), 7, "left over")
			expect.eq(I.count(full, "medkit"), room, "count")
			expect.eq(full["s:medkit"].n, 99)
		end,
		["weapons go on the hotbar, then in the stash; gear in the stash; one of each"] = function()
			local m: any = {}
			for _, id in { "MX", "P9", "K7", "R12", "SR1", "M4", "UZI", "DB", "RPG" } do
				expect.eq(I.add(m, id, 1), 0, id)
			end
			I.add(m, "vest1", 1)
			expect.eq(m.w1.id, "MX")
			expect.eq(m["s:RPG"].id, "RPG")
			expect.eq(I.carries(m, "DB"), true)
			expect.eq(I.carries(m, "RPG"), false)
			expect.eq(m["s:vest1"].id, "vest1")
			expect.eq(I.add(m, "vest1", 1), 1, "second vest refused")
			expect.eq(I.add(m, "nonsense", 1), 1, "unknown item")
		end,
		["remove takes from the last slots first, the stash last"] = function()
			local m: any = { w1 = { id = "bar", n = 3 }, w4 = { id = "bar", n = 2 }, ["s:bar"] = { id = "bar", n = 9 } }
			expect.eq(I.remove(m, "bar", 3), 3)
			expect.deepEq(m, { w1 = { id = "bar", n = 2 }, ["s:bar"] = { id = "bar", n = 9 } })
			expect.eq(I.remove(m, "bar", 99), 11)
			expect.eq(next(m), nil)
		end,
		["move: into empty, swap, merge, split"] = function()
			local m: any = { w2 = { id = "bar", n = 8 }, w3 = { id = "bar", n = 5 }, w1 = { id = "P9", n = 1 } }
			expect.eq((I.move(m, "w2", "w3")), true, "merge")
			expect.eq(m.w2.n, 3)
			expect.eq(m.w3.n, 10)
			expect.eq((I.move(m, "w2", "w3")), false, "full stack")
			expect.eq((I.move(m, "w3", "w5", 5)), true, "split")
			expect.eq(m.w5.n, 5)
			expect.eq((I.move(m, "w2", "w1")), true, "swap")
			expect.eq(m.w2.id, "P9")
			expect.eq(m.w1.id, "bar")
			expect.eq((I.move(m, "w3", "w2", 2)), false, "part of a stack onto another item")
			expect.eq((I.move(m, "w2", "w7")), true, "empty")
			expect.eq(m.w2, nil)
		end,
		["from the stash onto a taken slot: the old one goes home"] = function()
			local m: any = {
				w1 = { id = "P9", n = 1 },
				["s:MX"] = { id = "MX", n = 1 },
				["s:bar"] = { id = "bar", n = 40 },
			}
			expect.eq((I.move(m, "s:MX", "w1")), true)
			expect.eq(m.w1.id, "MX")
			expect.eq(m["s:P9"].id, "P9")
			expect.eq((I.move(m, "s:bar", "w1")), true, "a full stack, no more")
			expect.eq(m.w1.n, 10)
			expect.eq(m["s:bar"].n, 30)
			expect.eq(m["s:MX"].id, "MX")
		end,
		["slot kinds: worn slots take their own gear only, the hotbar no gear, the back nothing"] = function()
			local m: any = {
				["s:vest1"] = { id = "vest1", n = 1 },
				["s:helmet1"] = { id = "helmet1", n = 1 },
				w1 = { id = "P9", n = 1 },
				back = { id = "bag1", n = 1 },
			}
			expect.eq((I.move(m, "s:vest1", "head")), false, "vest on the head")
			expect.eq((I.move(m, "s:vest1", "w2")), false, "vest on the hotbar")
			expect.eq((I.move(m, "w1", "chest")), false, "gun on the chest")
			expect.eq((I.move(m, "w1", "s:MX")), false, "another item's place")
			expect.eq((I.move(m, "back", "s:bag1")), false, "bag off")
			expect.eq((I.move(m, "s:vest1", "back")), false, "on the back")
			expect.eq((I.move(m, "s:vest1", "chest")), true, "vest on")
			expect.eq((I.move(m, "nowhere", "w4")), false, "unknown from")
			expect.eq((I.move(m, "w1", "b9")), false, "unknown to")
		end,
		["quick move: stash to hotbar and back, gear on and off with a swap"] = function()
			local m: any = {
				["s:bar"] = { id = "bar", n = 8 },
				w2 = { id = "bar", n = 9 },
				["s:vest2"] = { id = "vest2", n = 1 },
				chest = { id = "vest1", n = 1 },
			}
			I.quickMove(m, "s:bar")
			expect.eq(m.w2.n, 10, "tops up")
			I.quickMove(m, "s:bar")
			expect.eq(m.w1.n, 7, "rest in a free slot")
			I.quickMove(m, "s:vest2")
			expect.eq(m.chest.id, "vest2", "on")
			expect.eq(m["s:vest1"].id, "vest1", "old one home")
			I.quickMove(m, "chest")
			expect.eq(m.chest, nil, "off")
			I.quickMove(m, "w1")
			expect.eq(m["s:bar"].n, 7, "put away")
		end,
		["use: one consumable at a time, gear on and off, weapons nothing"] = function()
			local m: any =
				{ w1 = { id = "soda", n = 2 }, ["s:mask1"] = { id = "mask1", n = 1 }, w2 = { id = "P9", n = 1 } }
			expect.eq((I.use(m, "w1")), "consumed")
			expect.eq(m.w1.n, 1)
			I.use(m, "w1")
			expect.eq(m.w1, nil)
			expect.eq((I.use(m, "w1")), nil, "empty slot")
			expect.eq((I.use(m, "s:mask1")), "worn")
			expect.eq(m.face.id, "mask1")
			expect.eq((I.use(m, "w2")), nil, "weapon")
		end,
		["reconcile adds owned weapons, drops others, shows the bag tier, keeps places"] = function()
			local m: any = {
				w5 = { id = "P9", n = 1 },
				w1 = { id = "SR1", n = 1 },
				["s:K7"] = { id = "K7", n = 1 },
				["s:bar"] = { id = "bar", n = 1 },
			}
			I.reconcile(m, { P9 = true, MX = true, FRAG = false, K7 = true }, 3)
			expect.deepEq(m, {
				w5 = { id = "P9", n = 1 },
				w1 = { id = "MX", n = 1 },
				["s:K7"] = { id = "K7", n = 1 },
				["s:bar"] = { id = "bar", n = 1 },
				back = { id = "bag3", n = 1 },
			})
		end,
		["validate cleans damaged data, homes old bag slots, and round-trips good data"] = function()
			expect.deepEq(I.validate("junk"), {})
			expect.deepEq(I.validate(nil), {})
			local m = I.validate({
				w3 = { id = "bar", n = 500 },
				b2 = { id = "ghost", n = 1 },
				b3 = { id = "vest1", n = 1 },
				b4 = { id = "vest1", n = 1 },
				b5 = { id = "soda", n = 0 / 0 },
				b6 = { id = "soda", n = -4 },
				b7 = "text",
				w1 = { id = "helmet1", n = 1 },
				zz = { id = "medkit", n = 2.7 },
				[3] = { id = "bar", n = 1 },
			})
			sound(m)
			local t = totals(m)
			expect.eq(t.vest1, 1)
			expect.eq(t.helmet1, 1)
			expect.eq(t.medkit, 2)
			expect.eq(t.ghost, nil)
			expect.eq(m.w3.n, 10)
			expect.deepEq(I.validate(m), m, "stable")
		end,
		["nothing is ever duplicated or lost in 2,000 random moves"] = function()
			local rng = Random.new(4242)
			local m = I.starting({ P9 = true, MX = true, SR1 = true, FRAG = true })
			for id, n in { bar = 37, soda = 23, medkit = 14, plate = 11 } do
				expect.eq(I.add(m, id, n), 0)
			end
			for _, id in Items.gear do
				I.add(m, id, 1)
			end
			local before = totals(m)
			local places = table.clone(I.slots)
			for id in before do
				table.insert(places, I.stashOf(id))
			end
			local moved = 0
			for _ = 1, 2000 do
				local from = places[rng:NextInteger(1, #places)]
				local to = places[rng:NextInteger(1, #places)]
				local ok
				if rng:NextNumber() < 0.25 then
					ok = I.quickMove(m, from)
				else
					ok = I.move(m, from, to, rng:NextInteger(0, 6))
				end
				moved += if ok then 1 else 0
				expect.deepEq(totals(m), before)
				sound(m)
			end
			assert(moved > 200, `only {moved} moves happened`)
		end,
		["worn gear adds up by region; the stash adds nothing"] = function()
			local m: any = {}
			expect.deepEq(I.effects(m).guards, { Head = 0, Chest = 0, Arms = 0, Legs = 0 }, "bare")
			m.head = { id = "helmet2", n = 1 }
			m.chest = { id = "vest6", n = 1 }
			m.arms = { id = "arms2", n = 1 }
			m.face = { id = "mask2", n = 1 }
			m.hands = { id = "gloves2", n = 1 }
			m.feet = { id = "shoes1", n = 1 }
			m["s:legs3"] = { id = "legs3", n = 1 }
			local e = I.effects(m)
			expect.deepEq(e.guards, { Head = 45, Chest = 90, Arms = 50, Legs = 0 })
			expect.eq(e.qteForgive, 2)
			expect.eq(e.qteWindow, 1.25)
			assert(math.abs(e.speed - 1.04 * 0.96) < 1e-6, "speed")
			m.hands.id = "gloves1"
			expect.eq(I.effects(m).reload, 0.9)
		end,
		["the police wheel shows the kit and the player's own supplies"] = function()
			local m = I.starting({ P9 = true, K7 = true })
			local low, high = I.wheelView(m, I.kit(1)), I.wheelView(m, I.kit(10))
			expect.eq(low[1].id, "STUN")
			expect.eq(low[2].id, "P9")
			expect.eq(low[1].at, nil, "kit guns live in no slot")
			expect.eq(high[3].id, "R12")
			for _, entry in high do
				assert(entry.id ~= "K7", "own gun shown")
			end
			expect.eq(high[4].id, "medkit", "supplies follow")
			expect.eq(high[4].at, "w6")
			expect.eq(I.fistSlot(low), 8, "five taken, so the last empty one")
		end,
	}
end

return makeTests()
