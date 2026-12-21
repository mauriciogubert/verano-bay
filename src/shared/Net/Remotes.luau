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
	-- Studio-only: a fake gunshot at the player's position (no handler on live servers).
	DebugGunshot = { dir = "c2s", reliable = true, args = {}, ratePerSec = 2, burst = 3 },
	-- Phase 3. Notify(text, kind) shows a toast; kind is "info" | "good" | "bad" | "heat".
	Notify = { dir = "s2c", reliable = true },
	-- Studio-only: set your own Heat level (no handler on live servers).
	-- Weapons (Phase 3d). FireWeapon(weaponId, origin, direction); the server re-casts.
	FireWeapon = {
		dir = "c2s",
		reliable = true,
		args = { { type = "string", maxLen = 8 }, { type = "Vector3" }, { type = "Vector3" } },
		ratePerSec = 14,
		burst = 20,
	},
	Reload = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 8 } }, ratePerSec = 2, burst = 4 },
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
	DebugSetHeat = {
		dir = "c2s",
		reliable = true,
		args = { { type = "number", integer = true, min = 0, max = 5 } },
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
	-- Bank vault hack (Phase 4d): a click while the marker moves; the server times it.
	BankHack = { dir = "c2s", reliable = true, args = {}, ratePerSec = 4, burst = 6 },
	-- HackState(active, startServerTime, hits, lockedUntil) for the hacker's panel.
	HackState = { dir = "s2c", reliable = true },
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
	BuyBagTier = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
	-- Combat and movement rework. MoveState is one of Walk Sprint Slide Dive Prone Roll Vault Crouch
	-- WallRun Sidestep (Logic/Movement.names; a Vault is always a ledge grab);
	-- AimPitch is the barrel pitch in radians (unreliable: only the newest value matters).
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
		args = { { type = "number", min = -1.6, max = 1.6 } },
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
	-- GrenadeFx(throwerUserId, origin, velocity, blastPos, blastDelay): to other players near the throw; blastDelay is
	-- seconds from the release to the blast.
	GrenadeFx = { dir = "s2c", reliable = true },
}

return Remotes
