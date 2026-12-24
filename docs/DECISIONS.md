# Decisions

Newest last. Each entry: date, decision, why.

## 2026-12-18 — Toolchain versions

Pinned in `rokit.toml`: Rojo 7.8.0, Wally 0.3.2, Selene 0.33.0, StyLua 2.7.0, Lune 0.11.2 (installed with Rokit 1.2.0). Wally package: `lm-loleris/profilestore@1.0.3` (server realm). These were the latest releases on 2026-12-18. Upgrade only on purpose, one tool at a time, with CI green before and after.

## 2026-12-18 — Ownership: personal account, no group

Verano Bay is a solo project. The experience and all assets are owned by the developer's personal Roblox account; there is no Roblox group. Revisit only if a second person joins or revenue splits are needed.

## 2026-12-18 — String requires only inside `src/shared/`

Modules under `src/shared/` load each other with relative string requires (`require("./X")`, `require("../Util/Signal")`) so the same files run in Roblox and in Lune, where the unit tests live. Server and client code keeps instance-path requires (`ReplicatedStorage.Shared...`). No `init.luau` and no `@self` aliases under `src/shared/`, because Lune and Roblox resolve those differently.

## 2026-12-18 — Server Authority vs classic physics

**API names, from create.roblox.com/docs/projects/server-authority, its techniques page and the engine reference (read 2026-12-18). The spike uses only these:**

- Authority-mode property: `Workspace.AuthorityMode`, values `Enum.AuthorityMode.Server` and `Enum.AuthorityMode.Automatic` (classic). Setting `Server` also turns on `NextGenerationReplication`, `PlayerScriptsUseInputActionSystem`, `SignalBehavior = Deferred`, `UseFixedSimulation` and `StreamingEnabled`.
- Simulation binding: `RunService:BindToSimulation(function(deltaTime: number), frequency: Enum.StepFrequency = Hz60, priority: int = 2000) -> RBXScriptConnection`. Called at a fixed rate, and re-called by the client during rollback and resimulation. Bind it in a ModuleScript initialized on both server and client. Only "Simulation Access" members may be touched inside it. Use `time()` for timing inside it, never `os.clock()` or `tick()`.
- Player input: `InputContext` → `InputAction` → `InputBinding`, with the context parented under the `Player`. Read `InputAction:GetState()` inside the bound function on both sides. Inputs are replayed during resimulation. Other players' inputs aren't forwarded to clients by default, so the server writes them into attributes inside the bound function (the racing-template pattern).
- Prediction: automatic near the local character. Force it with `RunService:SetPredictionMode(instance, Enum.PredictionMode.On)` (client only), and check it with `RunService:GetPredictionStatus(instance)` (`Predicted` / `Authoritative` / `None`).
- Client network ownership isn't allowed under Server Authority, so `SetNetworkOwner` is classic-only.

**Spike:** `spikes/server-authority/` (see its README for the run protocol).

**Results** (to fill in from the Studio runs: local server, 3 clients, 0.15 s incoming replication lag):

| Mode | Feel (1–5) | Client 1 snaps / 2 min | maxJump in the hit, larger of clients 1 and 2 (studs) | Server median Hz |
|---|---|---|---|---|
| Server Authority | | | | |
| Classic | | | | |

**Rule (GAME_PROMPT 6.5):** pick Server Authority if feel ≥ 4, snaps ≤ 2 per 2 minutes, and maxJump ≤ 4 studs for *either* car in the hit. Otherwise pick classic.

**Decision (2026-12-18): classic physics.** The measured runs never happened: the user skipped them and asked for the game to be built. Rule 6.5 picks classic when Server Authority is not proven. The driver's client owns its car (`SetNetworkOwner`) and steps it in `RunService.PreSimulation`, and the server steps unoccupied and NPC cars. The table above stays empty. Reopen it once two-client numbers exist; the spike in `spikes/server-authority/` still runs.

## 2026-12-18 — Save store and keys

Player saves use ProfileStore (session-locked) in the DataStore `PlayerData`, keyed by `tostring(player.UserId)`, with schema v1. Renaming the store or changing the key format would orphan every save, so treat both as permanent; schema changes go through `MigrationSteps`. Studio uses the Dev experience's live store (not `ProfileStore.Mock`), so Studio tests touch real Dev-place saves, but never production ones, which will live in a separate experience.

## 2026-12-18 — Engine code gets simulation tests

`tests/sim/` runs the real `Net`, services and bootstraps in Lune against fake Roblox services and a fake ProfileStore that mirrors 1.0.3's documented behavior (`EndSession` fires `OnSessionEnd` straight away). CI runs them next to the unit tests. They catch logic regressions in engine code between Studio sessions. They don't replace the Studio checks, which stay the authority for real engine behavior.

## 2026-12-18 — R6 avatars

The user asked for R6. Pedestrians and police officers are built as R6 rigs, and the place's avatar setting is R6 (Game Settings → Avatar; scripts can't set it). Game code still handles R15 rigs with the Avatar Joint Upgrade, because playtests have kept showing R15 characters: the ragdoll switches off AnimationConstraints on those rigs and uses ball sockets for each Motor6D on R6.

## 2026-12-18 — Phases 1–4 built in Studio, synced to the repo once

The user chose to build Phases 1–4 directly in the Studio place through the Studio MCP tools and to sync this repo once Phase 4 was done. During those phases the place was the only copy of the scripts.

Phase 0's engine modules (Net, Schema, RateLimiter, Signal, Loader, the data logic, DataService, EconomyService, DebugService and the bootstraps) were written again in Studio from the spec, apart from this repo's Phase 0 code. Phases 1–4 are built on the Studio versions, so the sync on 2026-12-19 replaced the repo's versions with them. A review compared the two before the overwrite. It found no lost guarantee: schema NaN and infinity checks, wrong-direction rejection, rate limits and schema checks with no handler, migration on a copy, load timeouts, the Studio-only `DebugEndSession` hook, the client waiting for `game.Loaded`, and `pcall` around analytics all hold. The Studio versions also `pcall` the `Net.rejected` listeners, `StartSessionAsync` and the `Loaded` listeners. The API differences, such as Signal connections using `connected` (lowercase), are what the later phases use.

## 2026-12-19 — Rojo manages scripts; the place holds the rest

`default.project.json` maps the scripts in `src/`, the Studio tools in `tools/studio` (ServerStorage.Tools) and the Studio test runner in `tests/studio` (ServerStorage.Tests). These stay in the place file only:

- `Workspace.Map`, made by `Tools.GenerateGraybox`. Hand edits to the map also go into the generator.
- `Workspace.TestTrack`, made by `Tools.BuildTestTrack`.
- `ReplicatedStorage.Inputs`, the edit-time InputContexts.
- The game settings.

So `rojo build` makes a place with every script but no map. CI builds it only to check that the project is valid.

## 2026-12-19 — Unit specs live twice: Studio runner and Lune

The specs are written for the Studio runner (`tests/studio`, each module returns `function(Shared)`, run with `require(ServerStorage.Tests.Run)(Shared)` on a fresh clone) because Phases 1–4 were tested in Studio. `tests/unit` holds Lune ports, converted mechanically. `(require :: any)((Shared :: any).A.B)` becomes `loadShared("A/B")`, and Roblox datatypes come from `@lune/roblox`. `tests/unit/loadShared.luau` loads `src/shared` modules with Color3, Vector3, CFrame, Vector2 and Enum as globals, the way Roblox sees them. When a spec changes, change both copies.

`tests/sim` boots only the Phase 0 engine services by default (`World.PHASE0_SERVICES`). The Phase 1–4 services need Workspace, physics and the map, and those are Studio checks. The sim runner exits explicitly, because engine code leaves background threads running (the Analytics flush loop).

## 2026-12-19 — Saves in Studio use the ProfileStore mock until API access is on

The place isn't published yet and Studio API access is off, so ProfileStore falls back to its mock ("Roblox API services unavailable - data will not be saved"). The store name, keys and schema rules in "Save store and keys" stand. The schema is v2 (`ammo`, migration step 1 → 2). Studio checks of real persistence wait for the partner task.

## 2026-12-19 — Analytics through one module

Every AnalyticsService call goes through `src/server/Util/Analytics.luau`, which wraps each call in `pcall`:

- economy events, from EconomyService only
- the onboarding funnel: Joined, First robbery step, First deposit
- a recurring Robbery funnel: Started, Alarm, Paid, Banked
- custom counters, batched and flushed every 30 s and on leave: Arrest, JailEscape, PoliceJoin, CarBought, CrewJoined

Events record only on a published server.

## 2026-12-19 — The repository is public

The Phase 0 plan called for a private repo. The repo is public on GitHub. Keep secrets, Open Cloud keys and personal data out of it.

## 2026-12-19 — Combat and movement rework: light blood, shoulder camera, classic Humanoid

The user's reference clips set the target feel for guns and movement (plan: `docs/plans/combat-movement.md`).

- **Light blood.** Small blocky hit particles and a ground splat that fades in a few seconds. No pools and no gore. Roblox's questionnaire rates light realistic blood as Moderate, so the label target doesn't change. `Config.Fx.blood` turns it off.
- **Over-the-shoulder camera whenever a gun is out**, with "physical aim": the crosshair is drawn where the barrel points, and the barrel follows the camera through a spring with sway and recoil.
- **Moves:** sprint, slide, dive to prone, roll on landing, vault and mantle.
- **Built on the classic Humanoid, not the Character Controller Library.** Roblox recommends CCL for new games, but it is a Studio beta the user must switch on, and cars (VehicleSeat), the downed ragdoll, pedestrians and police all rely on Humanoid. Revisit when CCL leaves beta.
- Body tilt (slide, dive, prone) is physical (`AlignOrientation` on the root), so hitboxes match on every machine. Limb poses are procedural `Transform` offsets on each client, because there are no animation assets yet.

## 2026-12-23 — No ranks, avatars, keys, police dogs and stolen guns

The owner's decisions:

- **Never add ranks, levels or XP.** The game has none and never will. Guns are gated by price only (the note and the prices are in `src/shared/Config/Weapons.luau`). The save schema v5 drops the old rank and XP fields. Police heat levels are not player levels and stay.
- **Players are their own Roblox avatar.** There is no character maker.
- **Keys.** F aims (as does right mouse), ` swaps the camera shoulder, and E is for prompts.
- **Police dogs.** A dog that is shot runs away and despawns once nobody can see it.
- **Stolen guns** are carried, not owned.

## 2026-12-23 — Safehouses, garages, loot and the train

The owner's decisions, and how they are built:

- **Safehouses lock.** E opens and closes the door, K locks it. Police cannot use a locked door: they warn, shoot out a window and climb in. Panes break with one bullet and mend after two minutes. Built by `Tools.BuildSafeDoors` on all 14 safehouses.
- **Two garages beside a safehouse.** The silver one parks. The gold one, with the dollar sign, sells any car you drive in; Rico sometimes asks for one model in one color and pays extra. Both open by themselves. Built by `Tools.BuildSafeGarages` at the 6 safehouses with room beside them: Eastside, Docks, South Coast, Eastvale, Sunfield and North Loop.
- **Price tags.** A stolen car standing in a silver garage or a mod garage gets a price tag. Hold T to pay and keep it. Bikes, wrecks, law cars and story cars never get one.
- **Mod garages** open their shutter first. The menu comes up once the car stands inside (`Tools.BuildGarages`, 36 sites). The room stands inside the shop building, behind its middle bay, not on the forecourt. The shop is only drawn; plain unseen parts (`Solid`) stop people, cars and bullets.
- **Leaving a mod garage.** The menu turns the car on this screen only. It is put back nose to the door before the server lets go of it, because it drives off from wherever the driver's client has it.
- **Standing still means horizontal speed** (`GarageCars.speed`). The suspension keeps a parked car bobbing at 2 to 9 studs/s, so the full speed never reads zero.
- **Loot.** Hold E on a body. Civilians carry cash and food; police and soldiers carry their gun, rounds and gear. A looted gun is lost on death, in jail and on leaving, and cannot go into the stash.
- **The wheel.** Press and hold an item to move it to another slot, or pull it out of the ring to drop it.
- **The train** runs one closed loop around the island (`Config/Railway`, `Logic/TrackPath`, `Tools.BuildRailway`), 31,915 studs with ramps along all of it. What stood in the way is in `ServerStorage.SetAside`, with the old parent in the attribute `From`; nothing was deleted.
- **Crowds** stay out of garages and driveways: `Tools.BuildCrowd` leaves those places free.

## 2026-12-23 — Only guns, engines, a bird and music indoors

- **The owner heard a sound for everything and had it undone.** What stays of it: the guns (shots, handling, reloads, bullets landing and passing, grenades, rockets, explosions, the tank's cannon), an engine of its own for every car, a bird chirp now and then by day, and music inside buildings. Do not add menu, phone, door, voice, crowd, shop, club, heist, weather or place sounds again unless asked.
- **Music indoors.** First only lobbies; then the owner asked for it "in building interiors in general". It plays in every room one can walk into: lobbies, banks, shops, the casino, garages, police stations, the hangar and safehouses, each kind with its own tracks (`Config/Sounds/Music`, `MusicController`). Shop fronts without a room get none, and there is none outdoors.
- **Cars have no horn, siren, tire or crash sounds.** The owner had those older ones removed too. The horn key still turns a police car's lights on, and traffic pulls over for them; in any other car it does nothing now.
- **Left from before:** the police helicopter's rotor (a Creator Store upload, not from the licensed library), a safehouse window breaking, and Roblox's own jump and landing sounds.
- **No footsteps**, for anyone. The owner had them removed; `Sounds_spec` fails if a profile is named after them.
- **One engine, data by area.** `Util/Sfx` plays the profiles and loops in `Config/Sounds/*` (Guns, Engines, Birds, Music). It uses the Audio API, reuses its voices, and plays nothing that is too far away to hear. New recordings come only from Roblox's licensed library.
- **Volumes come from measurement** (`AudioPlayer:GetWaveformAsync`), so a new recording needs its own volume, not a copied one.
- The removed sounds are in commit `24bc161`.

## 2026-12-23 — Helicopters, planes and jets to fly

- **Aircraft are vehicles** like the cars, with an `air` table in their spec (`Config/Vehicles`): same seats, doors, damage, fire and network ownership. `Chassis.step` hands them to `Vehicles/Aircraft`; the rules are pure, in `Logic/Flight`, and `Flight_spec` flies them.
- **Five of them:** Halden Heron (helicopter), Halden Warden (army helicopter), Brandt Swift (propeller plane), Valmont Azur (business jet), Halden Wasp (fighter). None is sold, none has weapons.
- **Easy on purpose.** A helicopter hovers when nothing is pressed. A plane flies where its nose points once it is fast enough; the mouse turns it. W and S power, A and D turn, Space up, Shift or Ctrl down.
- **Limits.** They climb no further than about 1,300 studs, and 8,200 studs from the middle of the island the stick turns them back.
- **Crashing.** A firm landing does nothing, a hard one costs health, a real crash or the sea is the end of it (`VehicleService.checkAir`). There is no crumpling.
- **Where they stand** (`Tools.BuildAircraft`, in `Map.Aircraft`): Pelican Field, two helipads (Eastvale side and the lavender fields in the south) and Fort Gannet. Civil ones are free to take; taking one from the fort is the same crime as taking a truck there. They come back 90 seconds after they are taken, once nobody is near.
- **The bodies:** the helicopters are the police helicopter's kit, the Swift is the airfield's own plane (which used to be scenery there), the jets are made of parts. No mesh was uploaded for them.
- **Sound:** a licensed Huey recording for the rotors; the propeller and the jets reuse licensed engine recordings, because the licensed library has no clean loop of either.
