--!strict
-- Pure looting rules: whose pockets somebody has, and what a roll of them gives (Config/Loot).

local Config = require("../Config/Loot")
local Weapons = require("../Config/Weapons")
local WeaponLogic = require("./Weapons")

export type Item = { id: string, n: number }
export type Find = { cash: number, items: { Item }, gun: string?, rounds: number }

local Loot = {}

-- Which pockets: by kit, else by the name the rig was built with.
function Loot.kindOf(kit: any, name: any): string
	if type(kit) == "string" and Config.pockets[kit] ~= nil then
		return kit
	end
	return if name == "Clerk" then "clerk" else "civilian"
end

-- Rounds of this gun that still fit on somebody who has `have`.
function Loot.roundsThatFit(id: string, have: number, n: number): number
	local def = Weapons.list[id]
	if def == nil then
		return 0
	end
	return (WeaponLogic.ammoPurchase(math.max(0, n), have, def))
end

-- Turns out somebody's pockets. gun: the weapon they held, if any.
function Loot.roll(kind: string, gun: any, rng: Random): Find
	local pockets = Config.pockets[kind] or Config.pockets.civilian
	local find: Find = { cash = 0, items = {}, gun = nil, rounds = 0 }
	if rng:NextNumber() < pockets.cashChance then
		find.cash = rng:NextInteger(pockets.cash[1], pockets.cash[2])
	end
	for _, item in pockets.items do
		if rng:NextNumber() < item.chance then
			table.insert(find.items, { id = item.id, n = rng:NextInteger(item.min, item.max) })
		end
	end
	local def = if type(gun) == "string" then Weapons.list[gun] else nil
	if def ~= nil and not def.policeOnly then
		find.gun = def.id
		local mags = pockets.mags or { 1, 1 }
		find.rounds = def.mag * rng:NextInteger(mags[1], mags[2])
	end
	return find
end

return Loot
