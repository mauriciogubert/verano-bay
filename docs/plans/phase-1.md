# Verano Bay Phase 1 plan: cars that feel right (2026-12-18)

Built straight into Studio in the game place, the same way as Phase 0. Spec: GAME_PROMPT 7.1, 6.3, 6.4, the Phase 1 entry in section 10.

## Decisions

- **Networking: classic.** The user skipped the spike measurements, and the spec's rule (6.5) picks classic when Server Authority isn't proven. The driver's client owns its car (`SetNetworkOwner`) and steps it in `RunService.PreSimulation`. The server steps NPC cars. The spike place stays available if the question is reopened.
- **Code layout** (Studio paths):
  - `ReplicatedStorage.Shared.Config.Vehicles`: one spec per car (Appendix A type, plus dimensions, drive layout, aero coefficients).
  - `ReplicatedStorage.Shared.Logic.VehicleMath`: pure math, no engine calls (tested).
  - `ReplicatedStorage.Shared.Vehicles.Chassis`: engine glue that raycasts and applies impulses using VehicleMath. Shared because the driver's client and the server (NPC cars) both run it. New folder `Shared.Vehicles`.
  - `ReplicatedStorage.Shared.Vehicles.Graybox`: builds a car model from its spec (chassis box, body, cabin, 4 wheel visuals on Motor6Ds, driver seat, lights, smoke and fire emitters).
  - `ServerScriptService.Server.Services.VehicleService`: spawning, ProximityPrompt to enter (F / ButtonY), `ExitVehicle` remote, network ownership, damage, smoke and engine death.
  - `StarterPlayer...Controllers.VehicleController`: drives the local car, chase camera, FOV, HUD (mph, gear, damage bar).
  - `StarterPlayer...Controllers.VehicleFxController`: wheel visuals and engine/tire audio for every nearby car.
  - `StarterPlayer...Controllers.InputController`: the OnFoot and Driving InputContexts (keyboard, gamepad, touch).
  - `ServerStorage.Tools.BuildTestTrack`, `ServerStorage.Tools.OvalDriver`: Studio tools (Section 6.2 `tools/`).
- **Units.** Roblox gravity (196.2 studs/s²) is about 5.6 g at 1 stud = 0.28 m, so grip coefficients sit near 0.2 to give about 1 g of real cornering. Aero coefficients are per-unit-mass accelerations.
- **Masses** (Roblox mass units, chassis density set to match): Kaito Mino 300, Halden Brawler 400, Halden Sentinel 450.
- **Touch steering** starts with left/right buttons (one of the spec's three modes); the default thumb slider comes with the Settings app.
- **Audio** uses the Audio API (AudioPlayer, AudioEmitter, AudioListener, Wire) with free Creator Store sounds, logged by asset id.

## Build order and checks

1. Config.Vehicles + VehicleMath + `ServerStorage.Tests.VehicleMath_spec` (suspension force, grip curve, friction circle, gear shifts, reverse). Check: test runner 0 failed; a straight-line simulation hits each car's top speed and a sane 0–60.
2. Graybox + Chassis + VehicleService + VehicleController (keyboard). Check: Play, press F at a Kaito Mino, drive, exit with F; the car stays upright at full lock.
3. InputController contexts (gamepad, touch), chase camera, FOV, HUD, audio, damage (smoke ≤ 30 %, engine dies at 0, fire 20 s). Check in Play, with key presses and screenshots.
4. BuildTestTrack (oval, slalom, jump, hill, a city block with curbs) + OvalDriver (20 server cars). Check: server median Hz with 20 cars.
5. Acceptance items only the user can do: feel ≥ 4/5 on keyboard, gamepad and a real phone; two-client head-on at 150 ms lag; speedometer within 2 % over a timed straight.

## Built (2026-12-18), and where it differs from the plan above

Place1 saved to Roblox as version 10. Everything lives in Studio; there are no local copies.

**Deviations**
- Networking is classic (driver's client owns its car). The user skipped the spike measurements and said to build the game, so spec rule 6.5's fallback applies. Server Authority can be revisited once two-client numbers exist.
- Touch steering is a slider (drag left and right), not two buttons.
- There is no InputController module. The OnFoot and Driving InputContexts are edit-time instances in `ReplicatedStorage.Inputs`, and VehicleController reads them. OnFoot has no actions yet; entering a car uses the car's ProximityPrompt.
- The HUD is plain Instances, not React (no package source for React yet).
- Aero values are accelerations (downforce 0.0004·v², drag per car), not forces.
- Damage is measured on the server from each car's velocity change. A hit starts at 20 studs/s of change within 0.4 s, then keeps measuring for 0.3 s before it is scored.
- Engine smoke and fire follow the car's Health attribute, so any code that sets Health gets the right effects.
- Tire damage (60 HP) is not in Phase 1.

**Checks run in Studio (solo Play)**
- Unit tests: 69 passed, 0 failed. Run them in a playtest server with `require(game.ServerStorage.Tests.Run)(game.ReplicatedStorage.Shared)`.
- Kaito Mino 0–60 mph in 7.0 s (simulation said 6.9). The HUD reads 60 mph at 96 studs/s, exactly 0.626 mph per stud/s.
- 20 OvalDriver cars on the oval: server heartbeat median 59.2–59.3 Hz (5th percentile 53.8–54.9) over four 30 s windows. All 20 stayed on the road, none flipped or took damage.
- A wall hit at 91.5 studs/s (client) was scored at 101 studs/s on the server (it includes the rebound): 183 damage to the Mino.
- Health ≤ 30%: smoke. Health 0: smoke and fire, and W no longer moves the car.
- Space (handbrake) keeps you seated. H plays the horn. F exits: you stand upright, on-foot controls and camera return, the prompt comes back. The Sentinel's H toggles the siren and the lightbar flashes.
- Nearby cars get local wheels and sound (12 wheels and 3 emitters for the 3 lot cars).

**Not checked yet**
- Gamepad and touch (bindings exist, untested). Real top speeds in game (only simulated in the unit test; the baseplate is too short for the Sentinel). Feel ratings, and the two-client head-on at 150 ms lag, need the user.

**Tools**
- `ServerStorage.Tools.BuildTestTrack`: run `require(game.ServerStorage.Tools.BuildTestTrack).build()` in Edit to rebuild `Workspace.TestTrack` (lot, oval, slalom, jump, hill, city block).
- `ServerStorage.Tools.OvalDriver` (Script): in a playtest server, run `local s = game.ServerStorage.Tools.OvalDriver:Clone(); s:SetAttribute("Cars", 20); s.Parent = game.ServerScriptService`.
