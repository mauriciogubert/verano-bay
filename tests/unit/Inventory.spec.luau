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
			assert(stack.n >= 1 and stack.n <= Items.list[stack.id].stack, `{stack.n} x {stack.id} in {address}`)
		end
	end

	return {
		["41 slots: 27 bag, 8 wheel, 6 worn"] = function()
			expect.eq(#I.slots, 41)
			expect.eq(I.kindOf("b27"), "bag")
			expect.eq(I.kindOf("b28"), nil)
			expect.eq(I.kindOf("w8"), "wheel")
			expect.eq(I.kindOf("back"), "worn")
		end,
		["add fills stacks, then new slots, and returns what is left"] = function()
			local m = { b3 = { id = "medkit", n = 4 } }
			expect.eq(I.add(m, "medkit", 3), 0)
			expect.deepEq(m, { b3 = { id = "medkit", n = 5 }, b1 = { id = "medkit", n = 2 } })
			local full: any = {}
			local room = I.room(full, "medkit")
			expect.eq(room, 35 * 5, "room")
			expect.eq(I.add(full, "medkit", room + 7), 7, "left over")
			expect.eq(I.count(full, "medkit"), room, "count")
		end,
		["weapons go on the wheel, gear in the bag, one of each"] = function()
			local m: any = {}
			I.add(m, "MX", 1)
			I.add(m, "vest1", 1)
			expect.eq(m.w1.id, "MX")
			expect.eq(m.b1.id, "vest1")
			expect.eq(I.add(m, "vest1", 1), 1, "second vest refused")
			expect.eq(I.add(m, "nonsense", 1), 1, "unknown item")
		end,
		["remove takes from the last slots and says how many"] = function()
			local m = { b1 = { id = "bar", n = 3 }, b9 = { id = "bar", n = 2 } }
			expect.eq(I.remove(m, "bar", 3), 3)
			expect.deepEq(m, { b1 = { id = "bar", n = 2 } })
			expect.eq(I.remove(m, "bar", 9), 2)
			expect.eq(next(m), nil)
		end,
		["move: into empty, swap, merge, split"] = function()
			local m: any = { b1 = { id = "bar", n = 8 }, b2 = { id = "bar", n = 5 }, w1 = { id = "P9", n = 1 } }
			expect.eq((I.move(m, "b1", "b2")), true, "merge")
			expect.eq(m.b1.n, 3)
			expect.eq(m.b2.n, 10)
			expect.eq((I.move(m, "b1", "b2")), false, "full stack")
			expect.eq((I.move(m, "b2", "b5", 5)), true, "split")
			expect.eq(m.b2.n, 5)
			expect.eq(m.b5.n, 5)
			expect.eq((I.move(m, "b1", "w1")), true, "swap")
			expect.eq(m.b1.id, "P9")
			expect.eq(m.w1.id, "bar")
			expect.eq((I.move(m, "b2", "b1", 2)), false, "part of a stack onto another item")
			expect.eq((I.move(m, "b1", "b7")), true, "empty")
			expect.eq(m.b1, nil)
		end,
		["slot kinds: worn slots take their own gear only, the wheel no gear, the back nothing"] = function()
			local m: any = {
				b1 = { id = "vest1", n = 1 },
				b2 = { id = "helmet1", n = 1 },
				w1 = { id = "P9", n = 1 },
				back = { id = "bag1", n = 1 },
			}
			expect.eq((I.move(m, "b1", "head")), false, "vest on the head")
			expect.eq((I.move(m, "b1", "w2")), false, "vest on the wheel")
			expect.eq((I.move(m, "w1", "chest")), false, "gun on the chest")
			expect.eq((I.move(m, "back", "b3")), false, "bag off")
			expect.eq((I.move(m, "b1", "back")), false, "on the back")
			expect.eq((I.move(m, "b1", "chest")), true, "vest on")
			expect.eq((I.move(m, "chest", "b2")), false, "swap would put a helmet on the chest")
			expect.eq((I.move(m, "nowhere", "b9")), false, "unknown from")
			expect.eq((I.move(m, "b2", "b99")), false, "unknown to")
		end,
		["quick move: bag to wheel, wheel to bag, gear on and off with a swap"] = function()
			local m: any = {
				b1 = { id = "bar", n = 8 },
				w2 = { id = "bar", n = 9 },
				b2 = { id = "vest2", n = 1 },
				chest = { id = "vest1", n = 1 },
			}
			I.quickMove(m, "b1")
			expect.eq(m.w2.n, 10, "tops up")
			expect.eq(m.w1.n, 7, "rest in a free slot")
			I.quickMove(m, "b2")
			expect.eq(m.chest.id, "vest2", "on")
			expect.eq(m.b2.id, "vest1", "old one back")
			I.quickMove(m, "chest")
			expect.eq(m.chest, nil, "off")
			expect.eq(m.b1.id, "vest2", "in the bag")
		end,
		["use: one consumable at a time, gear on and off, weapons nothing"] = function()
			local m: any = { w1 = { id = "soda", n = 2 }, b1 = { id = "mask1", n = 1 }, w2 = { id = "P9", n = 1 } }
			expect.eq((I.use(m, "w1")), "consumed")
			expect.eq(m.w1.n, 1)
			I.use(m, "w1")
			expect.eq(m.w1, nil)
			expect.eq((I.use(m, "w1")), nil, "empty slot")
			expect.eq((I.use(m, "b1")), "worn")
			expect.eq(m.face.id, "mask1")
			expect.eq((I.use(m, "w2")), nil, "weapon")
		end,
		["reconcile adds owned weapons, drops others, shows the bag tier, keeps places"] = function()
			local m: any = { w5 = { id = "P9", n = 1 }, w1 = { id = "SR1", n = 1 }, b1 = { id = "bar", n = 1 } }
			I.reconcile(m, { P9 = true, MX = true, FRAG = false }, 3)
			expect.deepEq(m, {
				w5 = { id = "P9", n = 1 },
				w1 = { id = "MX", n = 1 },
				b1 = { id = "bar", n = 1 },
				back = { id = "bag3", n = 1 },
			})
		end,
		["validate cleans damaged data and round-trips good data"] = function()
			expect.deepEq(I.validate("junk"), {})
			expect.deepEq(I.validate(nil), {})
			local m = I.validate({
				b1 = { id = "bar", n = 500 },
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
			expect.deepEq(totals(m), { bar = 10, vest1 = 1, helmet1 = 1, medkit = 2 })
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
			local moved = 0
			for _ = 1, 2000 do
				local from = I.slots[rng:NextInteger(1, #I.slots)]
				local to = I.slots[rng:NextInteger(1, #I.slots)]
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
			assert(moved > 300, `only {moved} moves happened`)
		end,
		["worn gear adds up and the armour cap tops out at 130"] = function()
			local m: any = {}
			expect.eq(I.armorCap(m), 50, "bare")
			m.head = { id = "helmet2", n = 1 }
			m.chest = { id = "vest2", n = 1 }
			m.face = { id = "mask2", n = 1 }
			m.hands = { id = "gloves2", n = 1 }
			m.feet = { id = "shoes1", n = 1 }
			expect.eq(I.armorCap(m), 130, "best")
			local e = I.effects(m)
			expect.eq(e.qteForgive, 2)
			expect.eq(e.qteWindow, 1.25)
			expect.eq(e.speed, 1.04)
			m.hands.id = "gloves1"
			expect.eq(I.effects(m).reload, 0.9)
			m.b1 = { id = "vest1", n = 1 }
			expect.eq(I.armorCap(m), 130, "gear in the bag does nothing")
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
