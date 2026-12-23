--!strict
-- What the phone's services cost, and where a place is.

local Config = require("../Config/Phone")

local Phone = {}

local function tens(n: number): number
	return math.round(n / 10) * 10
end

function Phone.tier(id: string): Config.Tier?
	for _, t in Config.tiers do
		if t.id == id then
			return t
		end
	end
	return nil
end

function Phone.fare(tier: Config.Tier, distance: number): number
	return tens(tier.base + tier.perStud * math.max(distance, 0))
end

export type Tow = { plan: boolean?, day: number?, used: number? }

-- Free trips left today on the plan.
function Phone.freeLeft(tow: Tow, day: number): number
	if tow.plan ~= true then
		return 0
	end
	return if tow.day == day then math.max(Config.tow.free - (tow.used or 0), 0) else Config.tow.free
end

-- What bringing a car costs.
function Phone.towPrice(worth: number, impounded: boolean, tow: Tow, day: number): number
	if Phone.freeLeft(tow, day) > 0 then
		return 0
	end
	local c = Config.tow
	return tens(if impounded then math.max(c.impoundLeast, worth * c.impoundShare) else c.base + worth * c.share)
end

function Phone.useFree(tow: Tow, day: number)
	if tow.day ~= day then
		tow.day, tow.used = day, 0
	end
	tow.used = (tow.used or 0) + 1
end

function Phone.property(id: string): Config.Property?
	for _, p in Config.properties do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- How many cars fit.
function Phone.capacity(base: number, owned: { [string]: boolean }): number
	local n = base
	for _, p in Config.properties do
		if owned[p.id] then
			n += p.slots
		end
	end
	return n
end

function Phone.area(at: Vector3): string
	local best, d = "Verano", math.huge
	for _, a in Config.areas do
		local away = (at.X - a[2]) ^ 2 + (at.Z - a[3]) ^ 2
		if away < d then
			best, d = a[1], away
		end
	end
	return best
end

-- What of an income goes to an open bill: (to the bill, to the player).
function Phone.garnish(amount: number, owed: number): (number, number)
	local take = math.min(math.floor(amount * Config.bank.billShare), owed)
	return take, amount - take
end

function Phone.interest(savings: number): number
	return math.min(math.floor(savings * Config.bank.savingsRate), Config.bank.savingsMost)
end

function Phone.packagePay(distance: number): (number, number)
	local h = Config.hustle
	return tens(h.packageBase + distance * h.packagePerStud), math.ceil(distance / h.packageSpeed + h.packageSpare)
end

function Phone.carPay(worth: number): number
	return tens(Config.hustle.carBase + math.min(worth, Config.hustle.most_worth) * Config.hustle.carShare)
end

return Phone
