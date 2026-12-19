--!strict
-- Pure weapon maths: damage, armor, fire rate, pellet spread, shop checks.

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

-- Rounds a purchase of `count` can actually add, and its cost.
function Weapons.ammoPurchase(count: number, have: number): (number, number)
	local add = math.clamp(math.floor(count), 0, math.max(0, Config.maxAmmo - have))
	return add, add * Config.ammoPrice
end

return Weapons
