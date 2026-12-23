--!strict
-- steps[v] upgrades a version-v save to version v + 1.

local Weapons = require("../Config/Weapons")
local Inventory = require("./Inventory")

local steps: { [number]: (data: { [string]: any }) -> () } = {}

-- v1 -> v2: ammo per weapon. Old saves get the starter P9 rounds.
steps[1] = function(data)
	if type(data.ammo) ~= "table" then
		data.ammo = { P9 = Weapons.starterAmmo }
	end
end

-- v2 -> v3: the inventory. Owned weapons go on the wheel in shop order; everything else is left alone.
steps[2] = function(data)
	if type(data.inventory) ~= "table" or next(data.inventory) == nil then
		local owned = if type(data.ownedWeapons) == "table" then data.ownedWeapons else {}
		data.inventory = Inventory.fromWeapons(owned, if type(data.bagTier) == "number" then data.bagTier else 1)
	end
end

-- v3 -> v4: no more bag slots. The hotbar and what is worn stay; the rest goes to the stash (validate finds it a place).
steps[3] = function(data)
	data.inventory = Inventory.validate(data.inventory)
end

-- v4 -> v5: ranks and XP are gone for good, and so are made-up characters: everybody is their own Roblox avatar. The
-- clothes somebody bought stay in the closet.
steps[4] = function(data)
	data.xp, data.rank = nil, nil
	data.look, data.lookDone = {}, nil
end

return steps
