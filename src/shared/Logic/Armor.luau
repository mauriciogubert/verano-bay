--!strict
-- Armor by region, pure. Worn gear guards the head, the chest, the arms and the legs, each with its own pool that soaks up
-- hits there and nowhere else.

export type Pools = { [string]: number }

local Armor = {}

Armor.REGIONS = { "Head", "Chest", "Arms", "Legs" }
local REGION = {
	Head = "Head",
	Chest = "Chest",
	RightArm = "Arms",
	LeftArm = "Arms",
	RightLeg = "Legs",
	LeftLeg = "Legs",
} :: { [string]: string }

-- The player attribute that carries a region's pool, and its capacity.
Armor.ATTRIBUTE =
	{ Head = "ArmorHead", Chest = "Armor", Arms = "ArmorArms", Legs = "ArmorLegs" } :: { [string]: string }
Armor.CAP_ATTRIBUTE =
	{ Head = "ArmorHeadCap", Chest = "ArmorCap", Arms = "ArmorArmsCap", Legs = "ArmorLegsCap" } :: { [string]: string }

function Armor.none(): Pools
	return { Head = 0, Chest = 0, Arms = 0, Legs = 0 }
end

function Armor.regionOf(limb: string): string
	return REGION[limb] or "Chest"
end

-- A hit of `damage` on a limb: takes it out of that region's pool and returns what gets through.
function Armor.absorb(pools: Pools, limb: string, damage: number): number
	local region = Armor.regionOf(limb)
	local took = math.clamp(pools[region] or 0, 0, math.max(0, damage))
	pools[region] = (pools[region] or 0) - took
	return damage - took
end

-- Everything left on a player, from the attributes.
function Armor.total(player: Instance): number
	local n = 0
	for _, region in Armor.REGIONS do
		n += (player:GetAttribute(Armor.ATTRIBUTE[region]) :: number?) or 0
	end
	return n
end

-- How whole a region's armor is, 0..1, from the attributes; 0 with nothing worn there.
function Armor.share(player: Instance, region: string): number
	local cap = (player:GetAttribute(Armor.CAP_ATTRIBUTE[region]) :: number?) or 0
	local left = (player:GetAttribute(Armor.ATTRIBUTE[region]) :: number?) or 0
	return if cap > 0 then math.clamp(left / cap, 0, 1) else 0
end

function Armor.isFull(pools: Pools, caps: Pools): boolean
	for _, region in Armor.REGIONS do
		if (pools[region] or 0) < (caps[region] or 0) then
			return false
		end
	end
	return true
end

-- Gives `amount` back to every region, up to its cap.
function Armor.repair(pools: Pools, caps: Pools, amount: number)
	for _, region in Armor.REGIONS do
		pools[region] = math.min(caps[region] or 0, (pools[region] or 0) + amount)
	end
end

return Armor
