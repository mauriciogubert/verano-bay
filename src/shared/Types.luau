--!strict
-- Save-data schema, verbatim from GAME_PROMPT section 6.6.

export type OwnedCar = {
	modelId: string, -- key into Config/Vehicles
	paint: string, -- key into Config/Paints
	wheels: string,
	upgrades: { engine: number, brakes: number, tires: number, armor: number }, -- 0..3 each
	color: string?, -- hex; the paint a registered car came in
	mods: any?, -- Logic/CarMods; what a garage did to it (replaces the three above)
}

export type SaveData = {
	version: number, -- schema version; starts at 1; Migrations.luau upgrades old saves
	cash: number, -- banked dollars, integer
	xp: number,
	rank: number,
	ownedCars: { [string]: OwnedCar }, -- key = GUID from HttpService:GenerateGUID(false)
	garageSlots: number,
	ownedWeapons: { [string]: boolean },
	ammo: { [string]: number }, -- rounds per weapon, magazine included (schema v2)
	bagTier: number, -- 1..3
	inventory: { [string]: { id: string, n: number } }, -- slot address -> stack, see Logic/Inventory (schema v3)
	cosmetics: { [string]: boolean },
	settings: {
		steering: "stick" | "tilt" | "buttons",
		cameraShake: boolean,
		musicVolume: number,
		sfxVolume: number,
	},
	stats: {
		robberies: number,
		arrestsMade: number,
		timesBusted: number,
		studsDriven: number,
		secondsPlayed: number,
	},
	copBanUntil: number, -- os.time() seconds; 0 = not banned from police
	tutorialDone: boolean,
	receipts: { string }, -- last 50 PurchaseIds already granted
	createdAt: number,
}

return {}
