--!strict
-- Fresh save data (section 7.8 values plus Config) and first-session setup.

local Data = require("../Config/Data")
local Economy = require("../Config/Economy")
local Inventory = require("./Inventory")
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
		-- Stays empty here: missing keys are filled in from this template on every load, so anything listed would
		-- come back after it was used. initNew adds the starting items once.
		inventory = {},
		cosmetics = {},
		look = {}, -- Logic/Look; empty until the player made their character
		lookDone = false,
		clothes = {},
		customs = {},
		savings = 0,
		owed = 0,
		scans = {},
		properties = {},
		tow = {},
		home = "", -- the safehouse whose bed they last slept in
		settings = { steering = "stick", cameraShake = true, musicVolume = 0.5, sfxVolume = 0.8 },
		stats = { robberies = 0, arrestsMade = 0, timesBusted = 0, studsDriven = 0, secondsPlayed = 0 },
		copBanUntil = 0,
		tutorialDone = false,
		receipts = {},
		createdAt = 0,
	}
end

-- Only when data.createdAt == 0: sets createdAt = now, adds the starter car and the starting items.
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
	data.inventory = Inventory.starting(data.ownedWeapons)
	return true
end

return DefaultData
