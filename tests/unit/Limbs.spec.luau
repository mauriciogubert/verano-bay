--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Limbs = loadShared("Logic/Limbs")

	return {
		["one bullet to the head ends anybody but players and police"] = function()
			for _, kind in { "civilian", "guard" } do
				expect.truthy(Limbs.hit(Limbs.new(kind), "Head", 1, true), kind)
			end
			for _, kind in { "player", "police" } do
				expect.truthy(not Limbs.hit(Limbs.new(kind), "Head", 1, true), kind)
			end
			expect.truthy(not Limbs.hit(Limbs.new("civilian"), "Head", 5), "a knock is not a bullet")
		end,
		["every NPC has less of everything than a player"] = function()
			for kind, limbs in Limbs.MAX do
				for limb, value in limbs do
					expect.truthy(kind == "player" or value < Limbs.MAX.player[limb], `{kind} {limb}`)
				end
			end
		end,
		["an arm breaks, stops counting and passes damage on"] = function()
			local s = Limbs.new("player")
			expect.truthy(not Limbs.hit(s, "RightArm", 45))
			expect.eq(Limbs.brokenText(s), "RightArm")
			expect.eq(s.hp.Chest, 100)
			Limbs.hit(s, "RightArm", 20)
			expect.eq(s.hp.Chest, 93)
			expect.eq(Limbs.armsLeft("RightArm"), 1)
			expect.eq(Limbs.armsLeft("RightArm,LeftArm"), 0)
		end,
		["chest or head at zero is death"] = function()
			local s = Limbs.new("player")
			expect.truthy(Limbs.hit(s, "Chest", 100) and Limbs.isDead(s))
			expect.eq(Limbs.health(s), 0)
		end,
		["one broken leg limps, two crawl"] = function()
			expect.eq(Limbs.pace(""), 1)
			expect.truthy(Limbs.pace("LeftLeg") < 1 and Limbs.pace("RightLeg,LeftLeg") < Limbs.pace("LeftLeg"))
			expect.truthy(Limbs.crawls("RightArm,RightLeg,LeftLeg") and not Limbs.crawls("RightLeg"))
		end,
		["a bandage mends one broken limb, a medkit all of them"] = function()
			local s = Limbs.new("player")
			Limbs.hit(s, "RightArm", 99)
			Limbs.hit(s, "LeftLeg", 99)
			expect.truthy(not Limbs.bandage(s, "RightLeg"), "not broken")
			expect.truthy(Limbs.bandage(s, "RightArm"))
			expect.eq(Limbs.brokenText(s), "LeftLeg")
			Limbs.heal(s, 100)
			expect.truthy(Limbs.isFull(s) and Limbs.brokenText(s) == "")
		end,
		["limbs come back to half, broken ones much later"] = function()
			local s = Limbs.new("player")
			Limbs.hit(s, "Chest", 90)
			Limbs.hit(s, "LeftArm", 45)
			expect.truthy(not Limbs.regen(s, 1, 2), "not yet")
			for _ = 1, 20 do
				Limbs.regen(s, 1, Limbs.REGEN_DELAY)
			end
			expect.truthy(math.abs(s.hp.Chest - 50) < 1e-6)
			expect.eq(Limbs.brokenText(s), "LeftArm")
			for _ = 1, 60 do
				Limbs.regen(s, 1, Limbs.BREAK_DELAY)
			end
			expect.eq(Limbs.brokenText(s), "")
		end,
		["a fall goes to the legs, a killing one to the chest too"] = function()
			local soft, hard = Limbs.split("fall", 30, 0), Limbs.split("fall", 100, 0)
			expect.truthy(soft.RightLeg > 0 and soft.Chest == 0)
			expect.truthy(hard.Chest >= 100)
		end,
		["a shot nobody traced lands on exactly one limb"] = function()
			for i = 0, 100 do
				local n = 0
				for limb, d in Limbs.split("police", 10, i / 100) do
					n += 1
					expect.truthy(Limbs.MAX.player[limb] ~= nil and d == 10)
				end
				expect.eq(n, 1)
			end
		end,
		["green, yellow, orange, red, black"] = function()
			expect.truthy(Limbs.color(1, false).G > Limbs.color(1, false).R)
			expect.truthy(Limbs.color(0.05, false).R > 0.8 and Limbs.color(0.05, false).G < 0.3)
			expect.truthy(Limbs.color(0, true).R < 0.1)
		end,
	}
end

return makeTests()
