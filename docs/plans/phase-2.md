# Verano Bay Phase 2 plan: the first neighborhood (2026-12-18)

Source: GAME_PROMPT sections 7.2, 7.3, 6.4, 6.8, 8 and the Phase 2 entry. Everything is built straight into Place1 in Studio (no Rojo), like Phases 0 and 1.

Context from the user: the game is in the same genre as GTA Online and Jailbreak (open-world cops and robbers). Section 2.4 still applies: genre mechanics yes, but none of their names, maps, layouts, art or music.

## Decisions

**Layout.** Downtown is a 6 × 6 grid of 320-stud blocks centered on the origin. Streets are 48 wide (2+2 lanes of 12), sidewalks 14, curbs 0.5. Block pitch 396; street centerlines at −1188 + 396·i (i = 0..6); Downtown spans ±1212. North is +Z.
- The 2048 Baseplate goes. `Workspace.Map.Ground` is 16 tiles of 2048 × 16 × 2048 covering ±4096, top at y = 0. Roads top at y = 0.05, sidewalks at 0.55.
- Each block holds a 2 × 2 set of buildings (150 × 150, 20-stud alleys) with seeded heights of 60–400. Three blocks are plazas (no towers).
- The Phase 1 test track moves south by 2200 studs (z −2900..−1900) so Downtown is centered per spec. The car lot moves with it.
- `Workspace.Map.Sites` holds tagged `Site` markers for the bank, the jewelers, the dealership, the apartment, PD HQ and the hospital (positions only).
- The SpawnLocation moves to a Downtown sidewalk.

**Road graph** (`Workspace.Map.RoadGraph`, a Model with ModelStreamingMode = Persistent).
- Nodes are invisible, anchored, non-colliding 1-stud Parts tagged `RoadNode`, with the attributes Id, Links, SpeedLimit (48), Lanes (2) and Intersection, plus Approach ("NS"/"EW", only on stop-line nodes).
- Per lane segment (between intersections): entry node 36 studs past the intersection center, two middle nodes, and a stop node 36 studs before the next center. Right-hand traffic: lanes at ±6 (inner) and ±18 (outer) from the centerline.
- Turns at an intersection: the inner lane goes straight or left (into the inner lane), the outer lane goes straight or right (into the outer lane). If a lane gets no option at the city edge, it may take whatever turn exists. No U-turns, no lane changes.
- Edges are the graph's links, in a fixed order (by node Id, then link order), so server and client number them identically.

**Walk graph** (`Workspace.Map.WalkGraph`, server only). Nodes tagged `WalkNode` run along each block's sidewalk ring (corners plus a node every ~80 studs), with two-way links. Crosswalk nodes carry Intersection and Crosses ("NS"/"EW": the axis of the street being crossed). Pedestrians may start crossing only while that axis has a red light and the other axis is in its first 14 s of green.

**Traffic lights.** One state machine per intersection: 20 s green, 3 s yellow, 2 s all-red, then the cross axis, offset per intersection for a green wave. The server sets the intersection model's `Phase` attribute; `TrafficLightController` (client) colors the lamps and the walk signals.

**One driver brain, two tiers.** Every traffic car is an agent `{id, tier, edge, progress, speed, route, specId, color}`.
- Pure logic lives in `Shared.Logic.TrafficLogic` and is unit-tested: IDM (desired gap 6 + 1.2 s headway), the light decision (stop if it can stop at ≤ 0.6 g comfortable decel), random allowed links, and snapshot packing.
- The leader is found from agents on the same edge or the next route edges, so physical and logical cars see each other. Physical cars also cast a forward ray for players, props and peds.
- Physical cars use the Phase 1 chassis through `VehicleService:Spawn(id, cf, ai, opts)`. The AI turns the IDM target speed into throttle and brake and steers toward the point 1.5 s ahead on the route.
- Left turns yield: wait at the stop line while any car is within 70 studs of the opposite stop line heading in, or inside the box. No car enters a box unless there's room on its exit lane.
- Behaviors: honk after 3 s blocked, pull right and stop for a siren within 60 studs behind, panic (+40%, ignores lights for 15 s) after a gunshot within 80, and flee on foot when health ≤ 30%.
- Stuck rule: under 1 stud/s for 20 s while not waiting at a light, despawn when unseen, and log it.

**Caps and rings** (`Shared.Config.Traffic`):
- Physical: 30. It drops by 5 (to a floor of 10) when the 30 s median heartbeat is under 50 Hz, and rises by 5 above 57 Hz.
- Logical: 150. Pedestrians: 40, with 8 per player.
- Spawning happens on a ring 250–450 studs from players, out of line of sight. Logical cars despawn beyond 700 studs from every player.
- Promotion: within 80 studs of a player, or 120 in the player car's direction of travel. Demotion: no player within 150 studs for 5 s, undamaged and on its lane.
- Snapshot: 10 Hz, per client, cars within 400 studs, 7 bytes each (id u16, edge u16, progress u16 as a fraction of edge length, speed u8).
- No night density yet (no day/night clock until WorldService).

**Pedestrians.**
- A pool of 40 R15 models from `Players:CreateHumanoidModelFromDescription`. ASSUMPTION: outfits are body and clothing colors only, with no catalog clothing ids yet. `Config/Pedestrians` has 24 color looks; the user can swap in real catalog outfits later.
- Unused humanoid states are turned off. Pedestrians walk the walk graph with `Humanoid:MoveTo` and wait at crosswalks.
- Reactions:
  - Debug gunshot within 80 studs: flee (50%, PathfindingService) or cower (50%, sit down for 6 s).
  - A car coming at them faster than 30 studs/s within 20 studs: dive sideways.
  - Hit by a car: fall over, and get up after 12 s.

**Carjacking.**
- Traffic cars carry a "Carjack" prompt (hold 0.5 s, 10 studs), live only while the car is under 8 studs/s.
- After a 1.2 s pull-out, the server re-checks speed and distance. The NPC driver spawns as a pedestrian at the door and flees, and the player gets seated.
- `PedestrianService:ReportCrime` finds witnesses (pedestrians and traffic drivers within 60 studs with line of sight). After 4 s it logs `[Crime] Carjack by X: N witnesses` if anyone still sees the player. Heat is stubbed.
- The car leaves the traffic system and becomes an ordinary player car. It despawns 60 s after it's left out of every player's view.

**Load test.** `ServerStorage.Tools.LoadTest` (a Script, cloned in like OvalDriver):
- Adds 30 virtual players that move along the road graph at 40 studs/s.
- Every 30 s it prints the heartbeat median and 5th percentile, and the counts of physical cars, logical cars and pedestrians.
- Traffic and pedestrians read player positions through `Server.Util.PlayerPositions`, which includes the virtual players.

**Testing hook.** `execute_luau` loads its own copies of modules, so tests can't call live services directly. DebugService (Studio only) creates `ServerStorage.DebugCall`, a BindableFunction that calls `service:method(...)` on the live services. It also adds a Studio-only `DebugGunshot` remote on the G key.

**Traffic car specs.**
- Brandt Arlo: Sedan, 176 studs/s, 800 health.
- Halden Hauler: Pickup, 160 studs/s, 1000 health.
- Verano Transit Bus: Traffic, 96 studs/s, 2000 health, 8.5 × 10 × 40.
- Box Van: Traffic, 96 studs/s, 2000 health, 7.5 × 9.5 × 22.
- Traffic-only cars get `price = 0` and `rank = 0`.

## New modules

- **Shared:** `Config.Traffic`, `Config.City`, `Config.Pedestrians`, `Logic.TrafficLogic`, `Traffic.RoadGraph`.
- **Server:** `Services.TrafficService`, `Services.PedestrianService`, `Util.PlayerPositions`.
- **Client:** `Controllers.TrafficLightController`, `Controllers.TrafficRenderController`.
- **Tools:** `GenerateGraybox`, `ValidateRoadGraph`, `LoadTest`.
- **Tests:** `TrafficLogic_spec`, `RoadGraph_spec`.
- **Changed:**
  - `VehicleService` (opts for traffic cars: color, TrafficId, Carjack prompt, AI swap).
  - `Graybox` (color override, `buildProxy`).
  - `Remotes` (TrafficSnapshot, DebugGunshot).
  - `DebugService`, `DebugController`, `BuildTestTrack` (offset), `OvalDriver`.

## Build order and checks

1. **Specs and graybox.** Traffic car specs, Config.City, GenerateGraybox, test-track move. Check: screenshot; the parts are anchored; the Phase 1 lot still spawns.
2. **Graph and validator.** RoadGraph and ValidateRoadGraph, plus specs. Check: **ValidateRoadGraph reports 0 errors**; the specs catch broken graphs.
3. **Lights.** The light state machine and controller. Check: lamps cycle 20/3/2 in Play.
4. **Physical traffic.** TrafficService physical tier and PlayerPositions. Check: cars obey lights, queue, turn and yield; no pile-ups in 5 minutes.
5. **Pedestrians and carjacking.** PedestrianService, carjacking, witnesses, debug gunshot. Check: carjack 10/10 on stopped cars; pedestrians wait at crosswalks and react to G.
6. **Logical tier.** Logical tier, snapshot, TrafficRenderController, promotion and demotion. Check: ≥ 12 moving cars within 250 studs of an intersection; measured promotion pop ≤ 2 studs; no doubles.
7. **Load test and soak.** LoadTest, then a 30-minute soak. Check: median ≥ 55 Hz; < 5 stuck despawns; no permanent gridlock.
8. **Wrap up.** Rerun the unit tests, save, notes.

User-only checks: the promotion video, phone frame rate, feel.

## Built (2026-12-18)

Saved as Place1 version 24. Everything below lives only in Place1 (no local mirror, per the handoff). All new scripts start with `--!strict`.

**Built as planned:** Config.City, Config.Traffic, Logic.TrafficLogic, Traffic.RoadGraph, TrafficService (both tiers, lights, carjacking, behaviors, adaptive cap), PedestrianService, Util.PlayerPositions, TrafficLightController, TrafficRenderController, Tools GenerateGraybox / ValidateRoadGraph / LoadTest, specs TrafficLogic_spec and RoadGraph_spec, DebugCall + DebugGunshot (G key through the Input Action System, plus a panel button).

**Deviations (decided while building):**
- **Right turns** follow a 16-stud arc through two extra "turn" road nodes, into the right street's *inner* lane. A straight chord from the outer lane cut the square curb corner, and a car got stuck on the sidewalk. An outer lane with no straight-on feeder (at the city edge) has no entry node; it starts with a lane change from the inner lane's entry. Graph: 1612 road nodes, 2216 edges, 0 errors; walk graph 576 nodes, 0 errors.
- **Spawning:** ring 120–560 studs (plan: 250–450). A spot must be out of sight *or* beyond the 400-stud snapshot radius, since clients don't draw logical cars there. Of up to 4 valid spots, the nearest wins. Target 140 cars per player within 560; logical cars despawn beyond 640 (plan: 700). Reason: within 250 studs of an intersection the only roads are the two crossing streets, which the player can always see, so the planned out-of-sight 250–450 ring left them nearly empty.
- **Look-ahead raycast** sees only pedestrians, players and non-traffic cars. Traffic-to-traffic following uses the lane data. Letting traffic rays see each other deadlocked side-by-side physical cars at lane changes, which grew into city-wide gridlock in the first soak (moving share fell from 73% to 16% over 17 minutes).
- **Stuck rule:** despawn after 20 s if nobody can see the car, and after 60 s even if someone can.
- **Pedestrians:** R6 rigs (the user asked for R6). Colors are inline in PedestrianService (5 skins × 9 clothing colors); there is no Config.Pedestrians. Fleeing picks a walk node 20–90 studs away from the threat (no PathfindingService). Gunfire: 70% flee for 10 s, 30% cower for 8 s. Dive: a car faster than 15 studs/s within 30 studs and heading at them. Knockdown: inside the car's footprint while it is moving toward them. ReportCrime logs right away (no 4 s re-check).
- **Traffic look:** `TrafficLogic.lookFor(id)` picks the car and its color from the agent id, so the client needs nothing but the id. Traffic cars get a simple seated NPC driver (`Graybox.addDriver`).
- **Proxies** carry on into the next edge where there is only one way to go, so they don't freeze at the end of an edge between snapshots. They are removed the moment the physical car arrives (Vehicles.ChildAdded).
- **Config.Vehicles:** redline 6800 for Halden Hauler, Verano Transit Bus and Box Van (they were added with a lower redline). The gearbox upshifts at 6200, so a lower redline stopped the box van at 53 of 96 studs/s.
- **LoadTest** prints every 10 s; virtual players drive at 36 studs/s.

**Checks run (Studio playtests, solo, this machine):**
- Unit tests: 86 passed, 0 failed (including every car reaching top speed and the two new specs).
- ValidateRoadGraph: 0 errors on both graphs.
- Lights: lamps and walk signals cycle (screenshots); the phase function is unit-tested for 20/3/2.
- No car on a sidewalk in a 60 s scan after the right-turn fix.
- Carjack: 10/10 on stopped cars, covering all 5 traffic cars, each followed by a `[Crime]` line with 1–11 witnesses.
- Pedestrians: walk, wait at crosswalks and cross on the walk signal (states seen: walk/wait/cross). They react to the G key and to DebugCall gunshots (flee and cower seen). No false knockdowns in 90 s with 40 pedestrians and 30 physical cars after the footprint fix.
- Cars within 250 studs of an intersection: 16–20 present, moving median 11 (range 1–17, following the light cycle). **Just under the ≥12 target.**
- Promotion pop: 27 promotions near the player, median 0.4 studs, 23 of 27 ≤ 2 studs, worst 4.7. Demotion pop (always ≥150 studs from the player): median ~5 studs, worst 25.
- Load test, 30 virtual players (150 logical + 30 physical cars, 40 pedestrians): heartbeat median 59.1 Hz, 5th percentile 52.4–55.4 Hz. **Passes ≥55.**
- Phase 1 lot spawns at the moved pads (KaitoMino at (−100, −2180)).
- 30-minute soak (1 real + 8 virtual players, after the raycast fix): **passes.** 180 cars all the way through, 61–81% moving with no downward trend, 3 stuck despawns (< 5), 35–40 pedestrians, heartbeat 59.0–59.3 Hz (50–53 Hz in the first 4 minutes while a client measurement script ran on the same machine).

**Not verified:**
- Siren pull-over, honking, flee at ≤30% health, the adaptive cap stepping down, stolen-car despawn after 60 s unseen.
- Demotion pop after the proxy placement fix (not re-measured). The double fix is verified: 0 frames with a car drawn twice in 3601 frames, 31 physical cars.
- The player character is still R15: Studio keeps the avatar type in Game Settings, which scripts can't change. The user sets Game Settings → Avatar → R6.
- User-only: promotion video, phone frame rate, feel, two-client checks.
