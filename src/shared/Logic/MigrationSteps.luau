--!strict
-- steps[v] upgrades a version-v save to version v + 1.

local Weapons = require("../Config/Weapons")

local steps: { [number]: (data: { [string]: any }) -> () } = {}

-- v1 -> v2: ammo per weapon. Old saves get the starter P9 rounds.
steps[1] = function(data)
	if type(data.ammo) ~= "table" then
		data.ammo = { P9 = Weapons.starterAmmo }
	end
end

return steps
