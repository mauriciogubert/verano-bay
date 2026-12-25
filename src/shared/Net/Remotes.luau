--!strict
-- Every remote, declared once. c2s remotes must declare args and a rate limit;
-- s2c remotes declare neither.

local Schema = require("./Schema")

export type RemoteDef = {
	dir: "c2s" | "s2c",
	reliable: boolean,
	args: { Schema.Rule }?,
	ratePerSec: number?,
	burst: number?,
}

local Remotes: { [string]: RemoteDef } = {
	Ping = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 32 } }, ratePerSec = 2, burst = 4 },
	Pong = { dir = "s2c", reliable = true },
	DebugAddCash = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
	-- Vehicles (Phase 1). Entering uses the car's ProximityPrompt, so it needs no remote.
	ExitVehicle = { dir = "c2s", reliable = true, args = {}, ratePerSec = 2, burst = 4 },
	Horn = { dir = "c2s", reliable = true, args = { { type = "boolean" } }, ratePerSec = 6, burst = 10 },
	-- Traffic (Phase 2). Logical-tier cars near each player at 10 Hz, 7 bytes each (6.4).
	-- Carjacking uses the car's ProximityPrompt, so it needs no remote.
	TrafficSnapshot = { dir = "s2c", reliable = false },
	-- Where this client's own crowd is on foot nearby, "x z vx vz;..." in whole studs, so that cars brake for them too.
	CrowdOnFoot = {
		dir = "c2s",
		reliable = false,
		args = { { type = "string", maxLen = 700 } },
		ratePerSec = 6,
		burst = 9,
	},
	-- Studio-only: a fake gunshot at the player's position (no handler on live servers).
	DebugGunshot = { dir = "c2s", reliable = true, args = {}, ratePerSec = 2, burst = 3 },
	-- Phase 3. Notify(text, kind) shows a toast; kind is "info" | "good" | "bad" | "heat" | "doom" (red).
	Notify = { dir = "s2c", reliable = true },
	-- Studio-only: set your own Heat level (no handler on live servers).
	-- Weapons (Phase 3d). FireWeapon(weaponId, origin, direction); the server re-casts.
	FireWeapon = {
		dir = "c2s",
		reliable = true,
		args = { { type = "string", maxLen = 8 }, { type = "Vector3" }, { type = "Vector3" } },
		ratePerSec = 20,
		burst = 26,
	},
	Reload = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 8 } }, ratePerSec = 2, burst = 4 },
	-- Witnesses (WitnessService). The ambient crowd lives on the client, so it is asked for a caller there:
	-- WitnessNeeded(id, pos) -> CitizenCall(id, "start" | "done" | "stop"). CitizenHurt(kind, pos): a citizen of
	-- this client's crowd was shot, run over or blown up; the server only uses it as a crime somebody may report.
	WitnessNeeded = { dir = "s2c", reliable = true },
	CitizenCall = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 1, max = 1e9 }, { type = "string", maxLen = 6 } },
		ratePerSec = 4,
		burst = 8,
	},
	CitizenHurt = {
		dir = "c2s",
		reliable = true,
		args = { { type = "string", maxLen = 6 }, { type = "Vector3" } },
		ratePerSec = 3,
		burst = 6,
	},
	-- CitizenBody(pos): where the body of a citizen this client killed came to rest. LootService makes it searchable
	-- there, for this player only.
	CitizenBody = { dir = "c2s", reliable = true, args = { { type = "Vector3" } }, ratePerSec = 2, burst = 6 },
	-- HitConfirm(kind, headshot): kind is "player" | "npc" | "vehicle".
	HitConfirm = { dir = "s2c", reliable = false },
	-- Gun shop. ShopOpen(shopKind) opens the panel; the server re-checks the counter.
	ShopOpen = { dir = "s2c", reliable = true },
	BuyWeapon = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 8 } }, ratePerSec = 2, burst = 4 },
	BuyAmmo = {
		dir = "c2s",
		reliable = true,
		args = { { type = "string", maxLen = 8 }, { type = "number", integer = true, min = 1, max = 100 } },
		ratePerSec = 3,
		burst = 6,
	},
	BuyArmor = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
	-- Gear and supplies, by their Config/Items id.
	BuyItem = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 12 } }, ratePerSec = 4, burst = 8 },
	-- Inventory. Slots are named by address (Logic/Inventory). InvMove(from, to, n): n 0 = the whole stack, to "q" =
	-- quick move. InvUse(slot): use a consumable, put gear on or off. InvEquip(segment): the weapon on that wheel
	-- segment into the hands, 0 = bare hands. InvSync(model) answers each of them and every other change.
	InvMove = {
		dir = "c2s",
		reliable = true,
		args = {
			{ type = "string", maxLen = 14 },
			{ type = "string", maxLen = 14 },
			{ type = "number", integer = true, min = 0, max = 99 },
		},
		ratePerSec = 12,
		burst = 24,
	},
	InvUse = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 14 } }, ratePerSec = 4, burst = 8 },
	-- InvDrop(slot): what lies in this hotbar slot goes on the ground in front of the player.
	InvDrop = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 4 } }, ratePerSec = 3, burst = 6 },
	-- The bandage in the hand onto a broken limb (Logic/Limbs).
	InvBandage = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 8 } }, ratePerSec = 3, burst = 6 },
	InvEquip = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 0, max = 8 } },
		ratePerSec = 6,
		burst = 12,
	},
	InvSync = { dir = "s2c", reliable = true },
	-- Looks (LookService). LookSync({ look, clothes, customs }): what is worn over the player's own avatar.
	-- LookWear(look) at a closet, barber or clothes counter; LookBuy(key) from the catalog; LookFind(id) looks a
	-- Marketplace item up (answer LookFound(id, kind?, name or why not)), LookBuyId(id) buys it. Looks travel encoded.
	LookSync = { dir = "s2c", reliable = true },
	LookFound = { dir = "s2c", reliable = true },
	LookWear = {
		dir = "c2s",
		reliable = true,
		args = { { type = "string", maxLen = 320 } },
		ratePerSec = 5,
		burst = 10,
	},
	LookBuy = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 24 } }, ratePerSec = 3, burst = 5 },
	LookFind = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 1, max = 9e15 } },
		ratePerSec = 0.5,
		burst = 3,
	},
	LookBuyId = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 1, max = 9e15 } },
		ratePerSec = 1,
		burst = 2,
	},
	DebugSetHeat = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 0, max = 6 } },
		ratePerSec = 2,
		burst = 4,
	},
	-- Player police (Phase 4b). SetTeam("Police" | "Criminals"); the rest act on the
	-- caller's own cruiser and kit.
	SetTeam = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 10 } }, ratePerSec = 1, burst = 2 },
	SpawnCruiser = { dir = "c2s", reliable = true, args = {}, ratePerSec = 0.5, burst = 1 },
	DeploySpikes = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
	-- Blips(list): police see wanted players, crews see each other. 1 Hz.
	Blips = { dir = "s2c", reliable = true },
	-- NpcShotFx(from, to, kind): an officer, guard, soldier or helicopter fired. kind: "gun" | "heavy" | "taser".
	NpcShotFx = { dir = "s2c", reliable = false },
	-- BlastFx(pos, radius, mine): an explosion that is not a grenade; mine: this player set it off.
	BlastFx = { dir = "s2c", reliable = true },
	-- RocketFx(from, to, seconds): a rocket in flight.
	RocketFx = { dir = "s2c", reliable = true },
	-- CarThrown(car, velocity, spin): a blast throws the car this player drives.
	CarThrown = { dir = "s2c", reliable = true },
	-- Tanks. TankAim(yaw, pitch) in radians from the hull, TankFire(aim point); ShellFx(from, to, seconds).
	TankAim = {
		dir = "c2s",
		reliable = false,
		args = { { type = "number", min = -10, max = 10 }, { type = "number", min = -2, max = 2 } },
		ratePerSec = 12,
		burst = 18,
	},
	TankFire = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
	ShellFx = { dir = "s2c", reliable = true },
	-- Quick-time events. QteStart({ id, seed, stages, windowMul, difficulty, title, subtitle, part }): both sides build
	-- the same plan. QteResult(id, inputs) and QteCancel(id, inputs) carry Logic/Qte's encoded input list; the server
	-- judges it. QteStop(id): the server ended the event.
	QteStart = { dir = "s2c", reliable = true },
	QteResult = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 1 }, { type = "string", maxLen = 2400 } },
		ratePerSec = 2,
		burst = 4,
	},
	QteCancel = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 1 }, { type = "string", maxLen = 2400 } },
		ratePerSec = 2,
		burst = 4,
	},
	QteStop = { dir = "s2c", reliable = true },
	-- HeistTake(robberyKind, stepKind, site): the player finished a step of a robbery.
	HeistTake = { dir = "s2c", reliable = true },
	-- Crews and passive mode (Phase 4e). Players are named by UserId.
	CrewInvite = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 1 } },
		ratePerSec = 1,
		burst = 3,
	},
	CrewAnswer = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 1 }, { type = "boolean" } },
		ratePerSec = 2,
		burst = 4,
	},
	CrewLeave = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
	CrewInvited = { dir = "s2c", reliable = true },
	SetPassive = { dir = "c2s", reliable = true, args = { { type = "boolean" } }, ratePerSec = 1, burst = 2 },
	-- Dealership, garage and bag tiers (Phase 4f).
	DealerOpen = { dir = "s2c", reliable = true },
	BuyCar = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 20 } }, ratePerSec = 1, burst = 2 },
	SpawnCar = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 40 } }, ratePerSec = 1, burst = 2 },
	-- Locks (LockService). KeyScan(lock id): find the owner of a smart-key car. KeyCopy(on): the phone is held up to
	-- them. KeyStop: give up on that key. KeyUnlock(lock id): open it from here with the copied key. ToggleLock: your own car's doors.
	KeyScan = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 1, max = 1e9 } },
		ratePerSec = 2,
		burst = 4,
	},
	KeyCopy = { dir = "c2s", reliable = true, args = { { type = "boolean" } }, ratePerSec = 6, burst = 10 },
	KeyStop = { dir = "c2s", reliable = true, args = {}, ratePerSec = 2, burst = 4 },
	KeyUnlock = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 1, max = 1e9 } },
		ratePerSec = 2,
		burst = 4,
	},
	ToggleLock = { dir = "c2s", reliable = true, args = {}, ratePerSec = 2, burst = 4 },
	-- Garages (ModShopService): in the bay, buy (Logic/CarMods kind and value, or "repair" | "tracker" | "register"), out.
	ModOpen = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 3 },
	ModBuy = {
		dir = "c2s",
		reliable = true,
		args = { { type = "string", maxLen = 10 }, { type = "string", maxLen = 14 } },
		ratePerSec = 4,
		burst = 8,
	},
	ModClose = { dir = "c2s", reliable = true, args = {}, ratePerSec = 2, burst = 4 },
	BuyBagTier = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
	-- Combat and movement rework. MoveState is one of Walk Sprint Slide Dive Prone Roll Vault Crouch
	-- WallRun Sidestep (Logic/Movement.names; a Vault is always a ledge grab);
	-- AimPitch(pitch, lookYaw): the barrel's (or the look's) pitch and the camera's yaw, radians (unreliable: only the
	-- newest value matters).
	MoveState = {
		dir = "c2s",
		reliable = true,
		args = { { type = "string", maxLen = 8 } },
		ratePerSec = 8,
		burst = 12,
	},
	AimPitch = {
		dir = "c2s",
		reliable = false,
		args = { { type = "number", min = -1.6, max = 1.6 }, { type = "number", min = -3.2, max = 3.2 } },
		ratePerSec = 12,
		burst = 16,
	},
	-- ShotFx(shooterUserId, origin, hits): hits = { { pos: Vector3, kind: "flesh" | "world" | "none" } }.
	ShotFx = { dir = "s2c", reliable = false },
	-- HitFx(pos, damage, headshot, killed): to the shooter, one per bullet that hit a character or NPC.
	HitFx = { dir = "s2c", reliable = false },
	-- DownedFeed(victimName): sent to the attacker when their hit downs a player.
	DownedFeed = { dir = "s2c", reliable = true },
	-- ThrowGrenade(origin, velocity): the equipped grenade leaves origin at velocity (studs/s); the server flies it.
	ThrowGrenade = {
		dir = "c2s",
		reliable = true,
		args = { { type = "Vector3" }, { type = "Vector3" } },
		ratePerSec = 2,
		burst = 3,
	},
	-- Phone. PhoneSync(kind, payload) is everything the phone is told: "call", "bank", "text", "radio", "ride", "hustle",
	-- "scan" (Client.Phone.Feed hands it on).
	PhoneSync = { dir = "s2c", reliable = true },
	CallDial = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true } },
		ratePerSec = 1,
		burst = 3,
	},
	CallAnswer = { dir = "c2s", reliable = true, args = { { type = "boolean" } }, ratePerSec = 2, burst = 4 },
	CallEnd = { dir = "c2s", reliable = true, args = {}, ratePerSec = 2, burst = 4 },
	-- BankSave(n): n > 0 into savings, n < 0 back out.
	BankSave = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = -1e9, max = 1e9 } },
		ratePerSec = 2,
		burst = 4,
	},
	BankPayBill = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
	-- RideBook(tier, where to). Deliver(car guid): Tow Bros bring it, out of the impound too. FixCar: the mechanic comes.
	RideBook = {
		dir = "c2s",
		reliable = true,
		args = { { type = "string", maxLen = 8 }, { type = "Vector3" } },
		ratePerSec = 1,
		burst = 2,
	},
	RideCancel = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
	Deliver = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 40 } }, ratePerSec = 1, burst = 2 },
	TowPlan = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
	FixCar = { dir = "c2s", reliable = true, args = {}, ratePerSec = 0.5, burst = 2 },
	BuyProperty = {
		dir = "c2s",
		reliable = true,
		args = { { type = "string", maxLen = 14 } },
		ratePerSec = 1,
		burst = 2,
	},
	ScanLandmark = {
		dir = "c2s",
		reliable = true,
		args = { { type = "string", maxLen = 14 } },
		ratePerSec = 2,
		burst = 4,
	},
	HustleAnswer = { dir = "c2s", reliable = true, args = { { type = "boolean" } }, ratePerSec = 1, burst = 3 },
	HustleAsk = { dir = "c2s", reliable = true, args = {}, ratePerSec = 0.5, burst = 2 },
	-- GrenadeFx(throwerUserId, origin, velocity, blastPos, blastDelay): to other players near the throw; blastDelay is
	-- seconds from the release to the blast.
	GrenadeFx = { dir = "s2c", reliable = true },
}

return Remotes
