--!strict
-- Save-data schema, verbatim from GAME_PROMPT section 6.6.

export type OwnedCar = {
	modelId: string, -- key into Config/Vehicles
	paint: string, -- key into Config/Paints
	wheels: string,
	upgrades: { engine: number, brakes: number, tires: number, armor: number }, -- 0..3 each
	impound: boolean?, -- the police have it
	color: string?, -- hex; the paint a registered car came in
	paid: number?, -- what buying or registering it cost (the car buyer gives part of it back)
	mods: any?, -- Logic/CarMods; what a garage did to it (replaces the three above)
}

export type SaveData = {
	version: number, -- schema version; starts at 1; Migrations.luau upgrades old saves
	cash: number, -- banked dollars, integer
	-- No xp, rank or level: the game has none and never will (docs/DECISIONS.md).
	ownedCars: { [string]: OwnedCar }, -- key = GUID from HttpService:GenerateGUID(false)
	garageSlots: number,
	ownedWeapons: { [string]: boolean },
	ammo: { [string]: number }, -- rounds per weapon, magazine included (schema v2)
	bagTier: number, -- 1..3
	inventory: { [string]: { id: string, n: number, loose: boolean? } }, -- by slot, see Logic/Inventory (schema v3)
	cosmetics: { [string]: boolean },
	look: { [string]: string }, -- Logic/Look
	clothes: { [string]: boolean }, -- owned, by Wardrobe key or "#id"
	customs: { [string]: { k: string, n: string } }, -- "#id" -> kind and name of a Marketplace item bought by id
	savings: number, -- nothing takes this but the player
	owed: number, -- bills that could not be paid
	scans: { [string]: boolean }, -- landmarks (Config/Phone)
	properties: { [string]: boolean }, -- garages bought (Config/Phone)
	tow: { plan: boolean?, day: number?, used: number? }, -- Tow Bros plan (Logic/Phone)
	home: string, -- safehouse they start in, "" for none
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
