# Visible NPCs, gunpoint carjacking, store clerks, and police crews

The user's requests (2026-12-19), in their words:

- "Police cars spawn police non stop. we dont want that. what we want is like 2 cops and then we can even carjack the police car if we want."
- "You should be able to see the NPCs inside the car and at the stores and shoot them. when you carjack, you just aim your gun at the NPC and press a prompt that gets them to either speed up and try and run you over or flee the car, which then leaves the car open for you to carjack, just like in GTA."

These are genre mechanics only, with our own numbers and our own NPC looks.

## What is there now (verified)

- **The endless-officer bug.** `PoliceAIService.dropOfficer` builds one officer per unit. That officer's `Died` handler sets `unit.officer = nil`, and the next brain tick drops a new one. Downing an officer therefore spawns a replacement every time.
- **Traffic drivers.** `Graybox.addDriver` welds a box torso and a ball head into the car. It has no Humanoid, so it can't be shot.
- **The car cabin.** It is a `Glass` part colored (45, 55, 65) with Transparency 0, so it looks opaque.
- **Carjacking.** A hold-to-carjack ProximityPrompt on traffic cars (`TrafficService.carjack`) pulls the driver out after 1.2 s. The released car has a normal "Drive" prompt (`releaseCar`).
- **Corner stores.** They have RobberyStep prompts (register, grab) and no clerk.
- **NPC hits.** WeaponService's `applyHit` handles player victims, `PoliceOfficer` officers, and pedestrians through `PedestrianService:Shoot`. Any other humanoid gets nothing.
- **Heat crimes** already include Carjack, KnockdownCivilian, AttackPolice and KnockdownPolice.

## Decisions

### Shared NPC rig: `src/server/Util/NpcRig.luau` (new)

Every rig is R6, built with `Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)`. The API:

- `NpcRig.build(look: { skin: Color3, shirt: Color3, pants: Color3 }, name: string): Model`
  - Set `BreakJointsOnDeath = false` and `DisplayDistanceType = None`.
  - Turn off these Humanoid states: Climbing, Swimming, FallingDown, Ragdoll, Flying.
- `NpcRig.pose(rig, kind)`, where kind is `"stand"`, `"sit"`, `"handsUp"`, `"cower"` or `"slump"`.
  - It edits the R6 Motor6D `C0` values, which is allowed on R6 and replicates. The stock C0s are kept in a table so `"stand"` restores them.
  - **sit:** hips pitched −90 degrees (legs forward); arms pitched 60 degrees forward (hands on the wheel).
  - **handsUp:** both shoulders pitched 170 degrees, rolled 15 degrees out.
  - **cower:** arms pitched 120 degrees and rolled in 30 degrees over the head; hips pitched −70 degrees.
  - **slump:** the sit pose, with the neck pitched −50 degrees (chin to chest) and the arms down.
  - Axis signs come from `docs/plans/r6-rig-calibration.md`: a pitch is a rotation about the joint's local axis, applied as `C0 * CFrame.Angles(...)` exactly as the calibration's Transform table gives it.
- `NpcRig.seat(rig, seatCFrame, carModel)`
  - Pose `"sit"`, put the HumanoidRootPart 1.6 studs above `seatCFrame`, and weld it to the car's PrimaryPart with a WeldConstraint.
  - Make every rig part Massless and CanCollide = false.
  - Parent the rig to `carModel`, named `"NpcDriver"` or `"NpcPassenger"`.
  - Set the Humanoid's `PlatformStand = true`, so it doesn't fight the weld.
- `NpcRig.unseat(rig, at: CFrame)`
  - Remove the weld, pose `"stand"`, turn PlatformStand off, restore collisions on the torso and legs, and pivot to `at`.
- `NpcRig.knockDown(rig)`
  - The same server ragdoll HealthService uses: a BallSocketConstraint per Motor6D, then disable the Motor6D.
  - Network owner nil, Humanoid state Physics.
  - Destroy the rig after 20 s.

### Traffic drivers you can see and shoot

- **Graybox.**
  - The Cabin becomes Transparency 0.55, Color (150, 175, 190), Material Glass.
  - `Graybox.addDriver` is removed from the shared module. TrafficService builds drivers with `NpcRig.build` + `NpcRig.seat` at the DriverSeat CFrame, using the existing SKIN and shirt color tables.
- **The car hitbox.** Drivers are humanoids inside a car, and the server's re-cast must reach them. Glass parts already let rays hit whatever they hit first: the Cabin is a part, so the cabin blocks the ray.
  - Set the Cabin's `CanQuery = false` so shots pass through the glass to the driver.
  - The car still takes body damage from hits on the hull.
- **Shooting a driver.** WeaponService routes a hit on a model whose parent is a car and that is named `NpcDriver` or `NpcPassenger` to `TrafficService:ShootOccupant(rig, player, damage, headshot)`.
  - The rig's Humanoid takes damage.
  - At 0 the driver slumps (`pose "slump"`, stays seated) and the agent's target speed goes to 0, so the car brakes and stops.
  - The car is released to the world as abandoned: a normal "Drive" prompt, and `MarkStolen` once taken.
  - When a player takes it with the Drive prompt, the slumped rig is unseated at the door and knocked down.
  - Heat: the existing `KnockdownCivilian` crime, plus `PedestrianService:ReportCrime(player, "KnockdownCivilian", pos)` so witnesses count.
  - Police shooters get the existing strike, as with pedestrians.
- **Gunpoint carjack.**
  - Each traffic driver rig carries a ProximityPrompt `ThreatenPrompt` on its Head:
    - ActionText "Threaten", ObjectText "Driver"
    - KeyboardKeyCode F, GamepadKeyCode ButtonY
    - HoldDuration 0, MaxActivationDistance 30
    - RequiresLineOfSight false (the client gates it), `Exclusivity = OneGlobally`
    - Enabled = true on the server
  - New `src/client/Controllers/CarjackController.luau` decides locally, every frame, which threaten prompts are visible.
    - A prompt is enabled locally only when:
      - the local player has a gun equipped (a Tool with WeaponId other than STUN);
      - the camera aim ray (the same screen-centre ray WeaponController uses) hits that rig or its car within 30 studs;
      - the player is not seated.
    - All others are disabled locally.
    - While a threaten prompt is enabled, the same car's hold "Carjack" prompt is disabled locally.
  - The server's `Triggered` handler validates every one of these:
    - the player is alive, not seated, not Downed or Jailed, and has a gun Tool equipped (not STUN);
    - their head is within 32 studs of the driver's head, with a clear line of sight (a raycast excluding the player's character and the car);
    - the car is a live physical-tier traffic agent with a live, seated driver;
    - the car's speed is below 30 studs/s;
    - the car hasn't been threatened before (one try per car).
  - **Outcome.** A server Random decides: 30 percent ram, 70 percent flee.
    - **Ram:** for 2.5 s the agent's AI steers at the threatening player's current position with full throttle (an override in `aiFor`: `a.ramTarget = player`, `a.ramUntil = os.clock() + 2.5`). Afterwards it drives on its route at its top speed and never stops for the player again. The prompt is removed. Heat: Carjack.
    - **Flee:**
      - The car brakes to a stop.
      - After 0.6 s the driver is unseated at the door, the rig destroyed, and `PedestrianService:SpawnFleeing(door, playerPos)` spawns a fleeing pedestrian there.
      - The car is released with the normal "Drive" prompt (`releaseCar`, with the hold prompt replaced by "Drive").
      - Heat: Carjack, plus ReportCrime for witnesses.
  - The existing unarmed hold-to-carjack stays as it is.

### Store clerks

- **Placement.** Every CornerStore robbery model gets one clerk, built with NpcRig and standing 3 studs behind the register step part, facing it. A new `ClerkService` (`src/server/Services/ClerkService.luau`) owns the clerks.
  - Find the stores through the same tags RobberyService uses: read its code for how it finds a store model and the `register` step part.
  - The clerk is anchored at the HumanoidRootPart, so it never drifts. The clerk can't walk; poses do the reacting.
- **Reactions.**
  - **Threatened at gunpoint.** Same pattern as drivers: `ThreatenPrompt` on the clerk's Head, gated locally by CarjackController (rename its scope in a comment: it handles drivers and clerks). Validated on the server the same way, with a 25-stud range.
    - The clerk poses `"handsUp"`.
    - The store's register step hold time is halved for the current or next robbery of that store, through a new `RobberyService:SetHoldMultiplier(storeModel, 0.5)`. It resets when the robbery ends or after 120 s.
    - Heat: CornerStore's `min = 2` starts at once.
  - **A gunshot within 40 studs** (`PedestrianService:Gunshot` has the hook pattern; ClerkService listens through the same call site in WeaponService): the clerk cowers, unless already handsUp.
  - **Shot.** The clerk takes damage. At 0 the clerk is knocked down (NpcRig.knockDown, `KnockdownCivilian` crime, witnesses).
- **Respawn.** A downed clerk respawns 90 s later, or when that store's cooldown ends, whichever is later. A cowering or handsUp clerk returns to `"stand"` 30 s after the last threat or shot.

### Police crews: two officers, no endless respawn, stealable cruisers

- **Crews.**
  - Each AI unit (kinds car and swat; roadblock units excluded) starts with a crew of 2.
  - Both are NpcRig officers, built with the existing officer colors and tagged `PoliceOfficer`. They sit visibly in the cruiser: the driver at the DriverSeat, the passenger mirrored across the car's centre line.
  - `unit.crew = { alive = 2, out = {} }`.
- **Getting out.** When the existing drop condition fires (stopped near an on-foot suspect), every living crew member gets out at once: unseated at the driver's or passenger's door. Each one becomes an on-foot officer with the existing chase and arrest behaviour (MoveTo, `PoliceOfficer` tag, server network owner).
- **No respawn.**
  - A downed officer (Health 0) is knocked down with NpcRig.knockDown and counts against `alive`.
  - Officers are never rebuilt for that unit.
  - The `Died → unit.officer = nil → drop again` path is deleted.
- **Recall.** When the suspect gets in a car or moves out of `officerRecallRadius`, living officers walk back to their door. Within 4 studs, or after a 6 s timeout, they are re-seated, and the unit drives again.
  - The driver's seat goes to the first officer back.
  - A unit with `alive == 0` never drives again.
- **Abandoned cruisers.** Whenever nobody is seated in the cruiser (crew out or all downed), the cruiser parks: AI input HOLD, siren lights stay on.
  - It shows a "Drive" prompt (VehicleService:SetPrompt) to players who are not police. Police players never see it: hide it client-side with the existing police-only prompt pattern in ArrestService (read it).
  - Taking it:
    - releases the unit from PoliceAIService (`units[id] = nil`; the surviving officers stay on foot as officers with no car);
    - seats the player;
    - `MarkStolen`;
    - Heat crime `StealPoliceCar`, a new entry `{ add = 1, cap = 5 }` in Config.Heat.crimes.
  - The officers on foot keep chasing. When the suspect is gone, they walk off and are destroyed after 30 s unseen.
- **Replacing lost units.** A unit that is abandoned, stolen or has no crew left frees its slot only after 45 s, so the response doesn't refill at once (`Police.replaceDelay = 45`).

## Work groups (files)

- **Group A (rig + traffic):**
  - NpcRig.luau (new)
  - shared/Vehicles/Graybox.luau (cabin; remove addDriver)
  - TrafficService.luau
  - WeaponService.luau (occupant routing and the clerk shot hook)
  - client CarjackController.luau (new)
  - tests
- **Group B (police):**
  - PoliceAIService.luau
  - shared/Config/Police.luau
  - shared/Config/Heat.luau (StealPoliceCar)
  - Uses the NpcRig API exactly as written above.
- **Group C (clerks):**
  - ClerkService.luau (new)
  - RobberyService.luau (SetHoldMultiplier)
  - Uses NpcRig, and CarjackController's gating, which group A builds with `ThreatenPrompt` named prompts on any rig's Head.
- **The WeaponService clerk hook.**
  - ClerkService exposes `ClerkService:Shoot(model, player, damage): boolean` and `ClerkService:Gunshot(pos)`.
  - Group A calls both from WeaponService: Shoot in applyHit before the PedestrianService fallback, Gunshot next to the existing `PedestrianService:Gunshot` call.
  - ClerkService is required lazily by name (`script.Parent:FindFirstChild("ClerkService")`), the way TrafficService requires PedestrianService.

## Acceptance

- [ ] A downed officer is never replaced; a cruiser holds two visible officers who both get out; with both downed or out, a criminal can drive the cruiser off and gets Heat.
- [ ] Traffic drivers are visible through the glass and can be shot; a shot driver slumps, the car stops, and the car can be taken.
- [ ] Aiming a gun at a stopped driver shows "Threaten"; pressing it either makes the car ram the player for about 2.5 s or makes the driver flee and leave the car open.
- [ ] Every corner store has a clerk who puts hands up at gunpoint (faster register), cowers at gunfire, and can be shot down; clerks respawn.
- [ ] Studio unit tests and CI green; the EvilClient remote run still passes (no new remotes: prompts only).
