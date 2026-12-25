# Project state

Read this first at the start of every session. Update it at the end of every task.

## Phase

Phase 4 (cops and robbers) is built and checked in Studio. Phases 1–4 were built straight in the Studio place, and this repo was synced from it once on 2026-12-19 (branch `studio-sync-phase-1-4`). Phase 5 hasn't started.

## Where things live

- **Scripts:** this repo is the copy of every script in the place (`default.project.json` maps them). Between syncs, Studio is the source of truth. To sync, export the place's scripts over `src/`, `tests/studio/` and `tools/studio/`.
- **In the place only, not in Rojo:**
  - `Workspace.Map`: the graybox city, rebuilt by `require(game.ServerStorage.Tools.GenerateGraybox).build()` plus hand edits that the generator also has (vent positions, the PIER STOP sign)
  - `Workspace.TestTrack`: built by `Tools.BuildTestTrack`
  - `ReplicatedStorage.Inputs`: the OnFoot and Driving InputContexts with their actions and bindings
  - game settings: StreamingEnabled on, classic physics (`AuthorityMode` Automatic), R6 avatars
- **Plans and results:** `docs/plans/phase-0.md` to `phase-4.md`. Each plan from Phase 1 on ends with a "Built" section listing what changed against the plan, the checks run and the open items.

## Last done

- **2026-12-23, aircraft:** five aircraft to fly (`Logic/Flight`, `Vehicles/Aircraft`, `Util/Pilot`, `AircraftController`, `Tools.BuildAircraft`). A simulated body flew the same model at 30, 60 and 240 steps a second. 507 Studio tests pass. Nobody has flown one in the game yet.
- **2026-12-23, music:** it plays in every building interior one can walk into, not only lobbies (`MusicController`). Not listened to yet.
- **2026-12-23, sounds:** only guns, car engines, an occasional bird and music indoors; the rest of the sound pass and the older horn, siren, tire and crash sounds were removed at the owner's request (`DECISIONS.md`).
- **2026-12-23, mod garages:** the room stands inside the shop building, with dimmer lamps. Driving in was seen working in a playtest. Not seen yet: driving out after turning the car in the menu (`ModShopController.straighten`), and the light level.
- **2026-12-23 batch:** lockable safehouses with breakable windows, silver and gold garages, price tags, drive-in mod garages, searchable bodies, moving and dropping items on the wheel, and a train loop with ramps around the island.
  - Seen working in a playtest: claiming and selling a car, the door, the lock, police coming in through a window, looting a civilian, an officer and a soldier, moving and dropping a gun on the wheel, losing stolen guns on death, and the mod garage.
  - Not seen yet: a Rico car job, walking while pickpocketing, a full train lap, hopping on from a ramp, the level crossings and the helicopter.
  - 483 Studio tests pass.
- **Phase 1, cars:** VehicleMath and Chassis with a classic driver-owned network model, 9 vehicle specs, HUD, damage, smoke and fire, and the test track.
- **Phase 2, the city:** a 6 × 6-block Downtown, a road graph and walk graph, a two-tier traffic system (150 logical plus 30 physical cars), traffic lights, pedestrians and carjacking.
- **Phase 3, crime:** Eastside, the Lockup, Heat, the robbery bag, corner-store robberies, police AI (cars, officers, helicopter, roadblocks, spikes), arrests and jail, weapons, health with a downed state, the shop and the HUD. The save schema moved to v2 (`ammo`).
- **Phase 4, cops and robbers:**
  - the Harborside district
  - the player police team, with stun, cuffs, bounties, strikes, a cruiser and spikes
  - the jail escape
  - scheduled jewelry and bank heists, with hack, drill, vault and lasers
  - crews and passive mode
  - the phone
  - the car dealer, garage and bag tiers
  - analytics
  - a review pass whose 10 confirmed bugs are fixed (place version 51)
- **Code:** 20 server services and 13 client controllers.
- **Tests:**
  - 118 unit tests pass in Studio (`tests/studio`, Studio runner)
  - the same specs are ported to Lune (`tests/unit`, plus the 5-test harness self-check)
  - the simulations (`tests/sim`) boot the Phase 0 engine services against fake Roblox services
  - the EvilClient run passes on every remote
  - a 30-virtual-player load test ran at a 58.4–58.9 Hz median server heartbeat
- **Sync review:** the Studio code's Phase 0 modules were written in Studio, apart from this repo's Phase 0 code. A review found that every Phase 0 guarantee is kept: schema NaN/infinity checks, wrong-direction remotes, rate limits with no handler, migration on a copy, load timeouts, the Studio-only debug hooks, the client waiting for `game.Loaded`, and analytics that can't break Grant.

## Next step

1. Get CI green on `studio-sync-phase-1-4`, then merge it into `main`.
2. The user's checks (below).
3. Phase 5 from `docs/GAME_PROMPT.md`.

## Open bugs and gaps

- The client `Loader` stops at the first controller whose `Start` throws, so one bad controller blocks every later one. Isolate each `Start`.
- Police driving works but is rough: cars sometimes overshoot a turn and loop back.
- Traffic: a median of 11 cars moving within 250 studs of an intersection, just under the target of 12.
- There are no minimap tiles (no art assets yet).
- The gun, engine and lobby sounds were balanced by measurement. Listen for loop points and balance.
- Not verified:
  - siren pull-over, honking, flee at ≤30% health, the adaptive traffic cap stepping down, and the 60 s despawn of an unseen stolen car
  - the bank drill pausing with no robber within 40 studs
  - natural roadblocks and spikes against a moving suspect car (checked through `PoliceAIService:DebugProp`)
- Rejection warnings aren't throttled. An exploiter can cause about 500 warn lines a second; `Net.rejected` still fires every time.
- The bootstraps print only the total boot time, though `Loader.run` returns per-module times.
- CI installs the latest Rokit, not the 1.2.0 noted in DECISIONS. The tools themselves are pinned.

## Assumptions

- ASSUMPTION: The bank stays open 600 s per opening.
- ASSUMPTION: Scheduled robberies first open 60 s after server start, so a playtest doesn't wait 12–20 minutes.
- ASSUMPTION: Player-to-player paths are covered by the specs and the code review, not live: a cop cuffing a player, crew invites between two clients, and the crew split. One MCP client can't drive them.
- ASSUMPTION: `tests/sim` proves only the Roblox behavior it fakes, and boots only the Phase 0 engine services. Studio checks stay the authority.
- ASSUMPTION: Shared modules load each other with relative string requires (`./X`, `../X`). Roblox and Lune both support them, and `tests/unit/loadShared.luau` supplies the Roblox datatypes in Lune.

## Partner tasks

These need your accounts, your devices or a second person:

1. **Publish** the place as Verano Bay (Dev) and turn on **Enable Studio Access to API Services**. Until then, ProfileStore runs on its mock and saves don't persist between sessions.
2. **Two-client checks:** a cop cuffing a criminal, crew invites and the crew split, and a head-on crash at 150 ms of lag.
3. **Feel:** driving on keyboard, gamepad and a real phone (target 4/5), the phone frame rate, and the traffic promotion video.
4. **R6:** playtests still show R15 characters after the Game Settings change. The code handles both rigs.
5. **Playtest:** 45 minutes with 4+ people, with feedback in `docs/playtests/`.
6. **Live check (Phase 0 Task 9 Step 9):** join the Dev place from the Roblox app and check there's no debug panel and that `DebugAddCash` does nothing.
