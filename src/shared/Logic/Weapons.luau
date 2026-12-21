--!strict
-- Pure weapon maths: damage, armor, fire rate, pellet spread, shop checks, the gun slung on the back.

local Config = require("../Config/Weapons")

local Weapons = {}

-- Seconds between shots.
function Weapons.interval(def: Config.WeaponDef): number
	return 60 / def.rpm
end

-- Damage one bullet does before armor.
function Weapons.damageFor(def: Config.WeaponDef, headshot: boolean): number
	return def.damage * (if headshot then Config.headshot else 1)
end

-- Armor soaks damage first. Returns (damage to health, armor left).
function Weapons.applyArmor(damage: number, armor: number): (number, number)
	local absorbed = math.clamp(armor, 0, damage)
	return damage - absorbed, armor - absorbed
end

-- n unit directions inside a cone of spreadDeg around dir.
function Weapons.spread(dir: Vector3, n: number, spreadDeg: number, rng: Random): { Vector3 }
	local d = dir.Unit
	local helper = if math.abs(d.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
	local right = d:Cross(helper).Unit
	local up = right:Cross(d).Unit
	local out = {}
	for i = 1, n do
		local a = math.rad(spreadDeg) * math.sqrt(rng:NextNumber())
		local theta = rng:NextNumber() * 2 * math.pi
		local off = right * math.cos(theta) + up * math.sin(theta)
		out[i] = (d * math.cos(a) + off * math.sin(a)).Unit
	end
	return out
end

-- Whether a player can buy this weapon. Returns (ok, reason).
function Weapons.canBuy(def: Config.WeaponDef?, rank: number, owned: boolean, cash: number): (boolean, string?)
	if def == nil then
		return false, "unknown weapon"
	end
	if def.policeOnly == true or table.find(Config.order, def.id) == nil then
		return false, "not sold here"
	end
	if owned then
		return false, "already owned"
	end
	if rank < def.rank then
		return false, `needs rank {def.rank}`
	end
	if cash < def.price then
		return false, "not enough cash"
	end
	return true, nil
end

-- The long gun slung on the back: the first id in shop order whose class is in Config.longClasses, that the
-- player carries (carried[id]) and is not holding (held). nil when there is none.
function Weapons.slungId(carried: { [string]: boolean }, held: string?): string?
	for _, id in Config.order do
		local def = Config.list[id]
		if def ~= nil and carried[id] == true and id ~= held and Config.longClasses[def.class] == true then
			return id
		end
	end
	return nil
end

-- Rounds a purchase of `count` can actually add, and its cost.
-- Rounds a purchase adds and what it costs. A def with `restock` (grenades) has its own price and cap.
function Weapons.ammoPurchase(count: number, have: number, def: Config.WeaponDef?): (number, number)
	local restock = if def then def.restock else nil
	local cap = if restock then restock.max else Config.maxAmmo
	local price = if restock then restock.price else Config.ammoPrice
	local add = math.clamp(math.floor(count), 0, math.max(0, cap - have))
	return add, add * price
end

return Weapons
