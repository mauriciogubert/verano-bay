--!strict
-- Fresh save data (section 7.8 values plus Config) and first-session setup.

local Data = require("../Config/Data")
local Economy = require("../Config/Economy")
local Types = require("../Types")
local Weapons = require("../Config/Weapons")

local DefaultData = {}

function DefaultData.template(): Types.SaveData
	return {
		version = Data.schemaVersion,
		cash = Economy.startingCash,
		xp = 0,
		rank = 1,
		ownedCars = {},
		garageSlots = Economy.startingGarageSlots,
		ownedWeapons = { [Economy.starterWeapon] = true },
		ammo = { [Economy.starterWeapon] = Weapons.starterAmmo },
		bagTier = 1,
		cosmetics = {},
		settings = { steering = "stick", cameraShake = true, musicVolume = 0.5, sfxVolume = 0.8 },
		stats = { robberies = 0, arrestsMade = 0, timesBusted = 0, studsDriven = 0, secondsPlayed = 0 },
		copBanUntil = 0,
		tutorialDone = false,
		receipts = {},
		createdAt = 0,
	}
end

-- Only when data.createdAt == 0: sets createdAt = now and adds the starter car.
-- Returns whether it did.
function DefaultData.initNew(data: Types.SaveData, now: number, starterCarGuid: string): boolean
	if data.createdAt ~= 0 then
		return false
	end
	data.createdAt = now
	data.ownedCars[starterCarGuid] = {
		modelId = Economy.starterCarModelId,
		paint = "White",
		wheels = "Stock",
		upgrades = { engine = 0, brakes = 0, tires = 0, armor = 0 },
	}
	return true
end

return DefaultData
