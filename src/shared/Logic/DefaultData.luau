--!strict
-- The save a brand-new player starts with (GAME_PROMPT sections 6.6 and 7.8).

local Data = require("../Config/Data")
local Economy = require("../Config/Economy")
local Types = require("../Types")

local DefaultData = {}

-- A fresh table each call, so profiles never share nested tables.
function DefaultData.template(): Types.SaveData
	return {
		version = Data.schemaVersion,
		cash = Economy.startingCash,
		xp = 0,
		rank = 1,
		ownedCars = {},
		garageSlots = Economy.startingGarageSlots,
		ownedWeapons = { [Economy.starterWeapon] = true },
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

-- First load only (createdAt == 0): stamps createdAt and gives the starter car. Returns whether it did.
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
