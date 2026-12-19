# Verano Bay Phase 3 plan: crime, Heat and cops, the first playable (2026-12-18)

Source: GAME_PROMPT sections 7.4 to 7.10, 8 and the Phase 3 entry. Built straight into Place1 in Studio (no Rojo, no repo), like Phases 0 to 2. The user said "just work on everything else now", so this plan is built without a separate approval step.

The goal is the loop in the Phase 3 acceptance list: carjack a car, rob an Eastside corner store, reach Heat 2, evade, and bank the bag at the Eastside safehouse.

## Ground truth (read from the place on 2026-12-18)
- Services: Data, Debug, Economy, Pedestrian, Ping, Traffic, Vehicle. Controllers: Debug, Ping, Vehicle, VehicleFx, TrafficLight, TrafficRender.
- Save schema v1 (Types.SaveData) already has xp, rank, ownedWeapons, bagTier, stats and copBanUntil. It has no ammo.
- ProfileStore runs on its mock store because API access is off, so saves don't persist between playtests yet.
- `PedestrianService:ReportCrime(player, kind, pos)` already counts witnesses after 4 s. It only logs.
- The player rig is decided by the user's Avatar Settings. Game code must work on both R6 and R15: use HumanoidRootPart, Head and Humanoid only, never body-part names.

## Build order
1. **3a World.** Generalize GenerateGraybox to a list of intersections, then add Eastside, the connector roads and the Lockup.
2. **3b Loop without cops.** Progression, the bag, corner stores, the safehouse, notifications.
3. **3c Heat and AI police.** Heat, police cars, busts and jail.
4. **3d Combat.** Weapons, the downed state, hospital respawn, the gun shop and ammo (schema v2).
5. **3e HUD and checks.** HUD and minimap, the evil-client test, the acceptance run, then save.

## 3a World
- **The generator works from intersections, not one fixed grid.** Each intersection is `{id, x, z, district}`, with a neighbor in each of the four headings or none. Road segments, lanes, turns and markings are built per segment from that table, exactly as now. Downtown keeps the same geometry; node ids change, which is fine because everything reads the tags.
- **Long segments** get an extra middle node every 130 studs or so, so steering and proxies stay on the lane.
- **Eastside** is a 4 × 4 grid of the same 396 pitch, low-rise.
  - Intersection x = 1980 + 396·k (k = 0..4); z = streetCenter(1..5), which is −792..792.
  - Buildings are 1–2 storeys (14–40 studs). No plazas.
  - Speed limit 48.
- **Connector roads** run east-west from Downtown's east edge (x = 1188) to Eastside's west edge (x = 1980), at z = −792, 0 and 792. Each is one 792-stud segment with no intersections in between.
  - The z = 0 road is the Route 9 stretch: speed limit 64, and an attribute Road = "Route9" on its nodes.
  - Connectors have no sidewalks.
- **Walk graph.** Eastside gets its own block rings and crosswalks. The walk graph may have two separate parts (Downtown and Eastside), so the walk validation allows that.
- **Lockup graybox.** A walled compound on the grass north of Eastside, centered at (2772, 1300).
  - It has 8 cells (tagged `JailCell`), a yard, and a gate.
  - A `JailExit` part sits outside the gate next to Eastside's north street (z = 792).
- **Sites** are tagged parts in Map.Sites with a Site attribute:
  - Eastside: SunnyMart and BaylineGas (corner stores), EastsideSafehouse, GunShop, BusTerminal, NewPlayerSpawn.
  - Downtown: HospitalSpawn, on the sidewalk outside St. Inés Medical.
- **Store buildings** are graybox shells, enterable through a door gap. Inside each:
  - a register prompt part (`RobberyStep`, Step = "register") and 3 cash piles (Step = "grab");
  - a robbery volume (a transparent, non-colliding box tagged `RobberyVolume`).
- **The safehouse** is a small building with a `SafehouseZone` box inside.
- **The gun shop** has a counter with a `ShopCounter` prompt part.
- **The SpawnLocation** moves to NewPlayerSpawn in Eastside.
- **Checks:** ValidateRoadGraph reports 0 road errors. A car can drive Downtown → Route 9 → Eastside and back. A 5-minute traffic run shows no stuck cars at the connector junctions.

## 3b Loop without cops
- **`Config.Progression`** and **`Logic.Progression`** (unit-tested):
  - XP to the next rank = 250 + 50 × rank, capped at rank 100.
  - `rankForXp(totalXp)` and `xpIntoRank`.
  - XP per source, from the 7.9 table.
- **`ProgressionService`:**
  - `AddXP(player, amount, reason)` updates data.xp and data.rank.
  - It sets the player attributes XP, Rank and XPNext.
  - `HasRank(player, n)`.
- **`EconomyService`** gains `Spend(player, amount, reason) -> boolean`. It is still the only code that changes cash.
- **`Config.Bag`:**
  - tier caps 4000, 10000 and 20000;
  - safehouse banking needs Heat ≤ 1.
- **`BagService`:**
  - The bag lives in the session only. It is lost when the player leaves.
  - `Add(player, cash, xp)` clamps to the cap. Anything over is lost, and the player gets a "Bag full" notification.
  - `Take(player)` empties the bag and returns it; `Peek(player)`.
  - It sets the player attributes Bag and BagCap.
  - A visible duffel (graybox) is welded to HumanoidRootPart while the bag is non-empty.
- **Banking:** standing in a SafehouseZone with a bag and Heat ≤ 1 banks it.
  - The cash goes in with `EconomyService:Grant(..., "bank")`, and the pending robbery XP is added.
  - stats.robberies goes up by 1 per robbery banked.
  - ASSUMPTION: robbery XP is paid when the bag is banked, not during the robbery, so getting busted loses it.
- **`Config.Robberies`:** the corner store definition.
  - Rob register: hold 6 s. Then 3 grabs of 2 s each.
  - Cooldown 240 s. Heat at least 2. Payout $600–$1,100 total.
- **`RobberyService`:** one state machine (CLOSED / OPEN / IN_PROGRESS / COOLDOWN) per tagged robbery model.
  - Steps are ProximityPrompts. On trigger, the server re-checks state, distance and that the robber is inside the volume.
  - The first step sets the alarm (Heat ≥ 2 through HeatService, a stub until 3c) and starts IN_PROGRESS.
  - The payout is split into 4 parts: the register gets 40%, each grab 20%.
  - The robbery ends when all steps are done, every robber has left the volume, or after 120 s. Then it goes to COOLDOWN.
  - Announcements go out through `Notify`.
- **Remotes:** `Notify` (s2c: text, kind).
- **Check:** in solo Play, rob Sunny Mart and see the bag fill and the cooldown start. Bank at the safehouse: cash rises by exactly the bag amount, and XP rises by 100.

## 3c Heat and AI police
- **`Config.Heat`:**
  - crime rules from 7.4 (minimum level, +1, and a cap per source);
  - evade time 8 + 6 × level s, and twice as fast in a Hideout;
  - search radius 150 + 100 × level;
  - police sight 350 studs with line of sight, helicopter reveal every 2 s;
  - witness delay 4 s;
  - the response table.
- **`Logic.Heat`** (unit-tested): `applyCrime(level, kind) -> level`, `evadeSeconds(level, inHideout)`, `searchRadius(level)`, `response(level)`.
- **`HeatService`:**
  - Per player it keeps level, lastSeen, seen and evadeLeft. It updates at 4 Hz.
  - `Crime(player, kind, pos, witnessed: boolean)`.
  - `PedestrianService:ReportCrime` calls it after the witness check, and carjacking and pedestrian hits go through that path.
  - Robberies call it directly, unwitnessed.
  - `SetHeat` (debug), `Clear`, `GetHeat`.
  - Player attributes: Heat, HeatSeen, HeatEvade, SearchX, SearchZ, SearchR.
  - Evading Heat pays 50 XP × level.
- **`PoliceAIService`:**
  - **Units.** Police cars are HaldenSentinel chassis spawned through `VehicleService:Spawn` with an AI callback, siren on, tagged `PoliceUnit`. Global cap 12.
  - **Spawning.** Units spawn on the road graph 300–500 studs from the suspect, out of sight, and drive in.
  - **Assignment.** Cars per suspect come from the response table. When several players are wanted, the highest Heat is served first.
  - **Driving:**
    - aim at the suspect's position 1 s ahead;
    - over 150 studs away, follow an A* path on the road graph;
    - closer, steer straight at the suspect;
    - ignore lights;
    - reuse the traffic steering math.
  - **Heat 3:**
    - PIT: within 25 studs, aim at the rear corner;
    - a roadblock (2 parked units and a barrier) on the suspect's predicted road about 250 studs ahead, every 60 s;
    - shooting: suspects on foot within 80 studs take 10 damage at 30% hit chance, once per second per unit; drivers take tire damage, which lowers grip through a Chassis hook.
  - **Heat 4:** a helicopter. An anchored, non-colliding model hovers 120 studs above the suspect with a SpotLight, and counts as police sight every 2 s.
  - **Heat 5:** an armored van (new `SWATVan` spec, BoxVan size, 2.5× health), plus spike strips laid on the predicted road ahead. Spikes pop the tires of cars that touch them.
  - **On foot:** a car within 60 studs of an on-foot suspect drops an R6 officer who chases with MoveTo.
  - **Despawn.** Units despawn when their suspect has Heat 0 and they are unseen, or when they are farther than 800 studs from every suspect.
- **`ArrestService`:**
  - **On foot:** within 6 studs of an officer for 2.5 s.
  - **In a car:** under 3 studs/s for 3 s with a unit within 12 studs.
  - **Downed by police with Heat** is also a bust.
  - **What a bust does:**
    - the bag is confiscated;
    - stats.timesBusted goes up by 1;
    - the sentence is 30 + 15 × Heat;
    - the player is teleported to a JailCell;
    - Heat goes to 0.
  - Release teleports the player to JailExit. Attributes: Jailed, JailUntil.
- **Debug:** a Studio-only `DebugSetHeat(level)` remote and H/J keys in the debug panel.
- **Checks:** a debug Heat of 1–5 brings the right unit counts. A roadblock appears at Heat 3, the helicopter at Heat 4, and spikes at Heat 5. An on-foot bust works, and so does a car bust. The jail timer runs 60 s at Heat 2. Evading clears Heat after the timer.

## 3d Combat
- **`Config.Weapons`:** the 7.6 table (P9, MX, R12, K7), ammo price $2, armor $800 (absorbs 50).
- **Save schema v2** adds `ammo: {[string]: number}`, through a migration step. A new player gets 48 P9 rounds. Unit tests cover the migration.
- **`WeaponService`:**
  - Owned weapons become Tools in the Backpack (graybox handles).
  - **`FireWeapon` (c2s):** weaponId, origin, direction, and an optional hit instance.
    - The server checks that the weapon is owned and equipped, ammo, fire rate (60 / rpm), that the origin is within 6 studs of the Head, and that the direction is a unit vector.
    - It re-raycasts on the server within range. Shotgun pellets are spread on the server with a seed.
    - It applies damage: headshot 1.5×, armor first.
  - **Gunfire raises Heat:**
    - public fire is reported as a crime (+1, capped at 3);
    - fire within 300 studs of police counts as at least 1;
    - hitting police is +1 (capped at 4), and downing police is +1.
  - `Reload` (c2s).
  - Pedestrians and officers take damage too. A shot that drops a pedestrian knocks them down.
- **`HealthService`:**
  - Players have 100 health, regenerating to 50 after 8 s with no damage.
  - **The downed state.** Damage never lets Humanoid.Health reach 0 through our code. At 0 the character is downed instead:
    - Motor6Ds are swapped for BallSocketConstraints, which works on R6 and R15;
    - PlatformStand is set;
    - the bag drops as a pickup for 60 s;
    - after 12 s the player respawns, at jail if it was a police down with Heat, otherwise at HospitalSpawn with a $250 fee (never below 0).
  - **Respawning.** `Players.CharacterAutoLoads` is set to false, and the server calls LoadCharacter then moves the character. Humanoid.Died from other causes takes the same respawn path.
  - **Spawn protection** lasts 20 s, or until the player fires.
- **`WeaponController`:**
  - An InputContext "Weapon" with Fire and Reload actions, plus Aim (right mouse or L2) for an over-the-shoulder camera offset.
  - Client raycast, muzzle flash, tracer and hit marker.
  - Touch: a fire button, and a 6° aim assist.
- **Gun shop:**
  - The `ShopCounter` prompt opens a ShopController panel listing weapons (price, rank lock), ammo packs (+30 / +100) and armor.
  - Remotes: `BuyWeapon(id)`, `BuyAmmo(id, count)`, `BuyArmor()`.
  - The server checks the distance to the counter, rank, ownership and cash.
- **Checks:**
  - Damage numbers, including headshots and armor.
  - A downed player respawns at the hospital with the fee paid.
  - Shooting a pedestrian in front of a witness raises Heat after 4 s; breaking line of sight first prevents it.
  - The rank gate blocks a rank-1 player from the MX.

## 3e HUD and checks
- **`HudController`:**
  - top-left: cash, and the bag in orange;
  - top-right: the minimap, 220 px (140 on touch);
  - the HEAT bar under the minimap: 5 segments in the orange accent, flashing while HeatSeen, dimmed while evading;
  - notification toasts at top-center;
  - a jail timer.
- **Minimap v1:**
  - streets drawn as rotated Frames from the intersection table (no pre-rendered tiles yet);
  - blips for you, your car, the stores (open or closed), the safehouse, the gun shop, police within 150 studs, and the search circle.
- **Evil-client test** (`ServerStorage.Tests.EvilClient`, run in Play from the client): every c2s remote is fired with wrong types, out-of-range values, a flood, and requests from a player who doesn't qualify (buying without cash or rank, firing an unowned weapon, firing too fast, firing from far away). It checks that cash, ammo, health and Heat didn't change.
- **Acceptance run (solo, by MCP):** carjack → Sunny Mart → Heat 2 → evade → bank, with cash up by exactly the bag amount. A busted run sends you to jail for 60 s with the bag gone. Debug Heat 3, 4 and 5 show a roadblock, the helicopter and spikes. Then save the place.

## Not doable here (ASSUMPTIONS)
- ASSUMPTION: the Jest-Lua suite through Open Cloud in CI is replaced by the in-Studio spec runner plus the EvilClient script, because there is no repo or CI.
- ASSUMPTION: the minimap draws streets from data instead of pre-rendered tiles until the partner uploads tile images.
- The phone frame-rate check is the user's.

## Built (2026-12-18, Place1 saved as place version 38)
- **3a World:** Eastside (4 x 4 low-rise blocks), the three connectors including Route 9, the Verano County Lockup (8 cells), Sunny Mart, Bayline Gas, the Eastside safehouse, the gun shop and the bus terminal. The road graph has 2486 nodes and 0 errors.
- **3b Loop:** ProgressionService, HeatService, BagService and RobberyService. Robbing a store fills the bag, and banking at the safehouse only works at Heat 1 or below. A robbery ends after its robbers have been outside the store for 3 s in a row (a 3-second grace, added during acceptance).
- **3c Police:**
  - PoliceAIService: Sentinel cars and the armored van, up to 12 units. Units follow an A* route on the road graph, plan braking for turns, and only re-plan when the suspect moves 80 studs, the car leaves its route, or 10 s pass. They steer straight at the suspect only within 150 studs and with line of sight. Also: PIT, officers on foot (R6), shooting, roadblocks, the helicopter and spike strips.
  - ArrestService: foot and car busts, jail for 30 + 15 x Heat seconds, and release at the gate.
  - The debug panel has Heat buttons 0 to 5.
- **3d Combat:**
  - Config and Logic for Weapons; save schema v2 adds `ammo` through a migration.
  - WeaponService: server-checked shots, pellets spread on the server, and Heat from gunfire.
  - HealthService: armor, regen to 50, and the downed state. The ragdoll works on both rig types: Avatar Joint Upgrade rigs switch off their AnimationConstraints and use the built-in ball sockets; R6 rigs get a ball socket for each Motor6D. After 12 s: the hospital with a $250 fee, or jail if police downed you while wanted. Spawn protection lasts 20 s.
  - ShopService and ShopController, plus WeaponController (Input Action System, aim, tracers, hit markers, touch FIRE button, 6° touch assist).
  - The default Health regen script is replaced by an empty one.
- **3e HUD:**
  - HudController: cash and bag, the minimap drawn from City.network() with blips (from MapService, because StreamingEnabled is on), police blips within 150 studs, the search circle, the HEAT bar, toasts, and the jail and downed timers.
  - `ServerStorage.Tests.EvilClient` (paste its body into a Client execute_luau).

### Checks run
- Unit tests: 107 passed, 0 failed. These cover the RoadGraph path, Weapons and the v1 -> v2 migration.
- Police:
  - At Heat 2, two cars drove in from about 400 studs, dropped officers and busted the player on foot: 60 s in jail, held in the cell, released at the gate.
  - At Heat 5: the helicopter, 4 cars, the armored van, and shooting (HP 100 -> 81).
  - The roadblock (through the DebugProp hook) and spikes (TireGrip 0.3) work, and both are removed at Heat 0.
- Weapons:
  - A hit knocked down a pedestrian, and witnesses raised Heat to 2.
  - These shots were rejected: a far origin, a non-unit direction, an unowned weapon, and too fast (10 in one frame counted as 1).
- Health:
  - Armor and damage numbers are right: 27 into 50 armor leaves 0 health damage and 23 armor; 30 into 23 armor does 7 damage.
  - Downed by a gun: the bag drops, then the player respawns at the hospital for $250 with Heat cleared.
  - Downed by police at Heat 3: jailed for 75 s with the bag confiscated.
  - The ragdoll collapses the body (the head drops from Y 6.4 to 2.2).
- Shop:
  - Rank 1 can't buy the MX.
  - Ammo +30 costs $60 and armor costs $800.
  - Buying ammo for a weapon you don't own is refused.
- Evil client: cash, Heat, owned weapons, armor, health and ammo were unchanged; there were 512 rejections and 0 handler errors.
- Acceptance:
  - Carjack -> Heat 1 (4 witnesses).
  - Sunny Mart -> Heat 2.
  - Evade, then bank: cash went up by exactly the $656 bag.
  - Bayline Gas: all 4 steps paid $1,031 and the store went into cooldown.

### Open items
- The player is still R15 in playtests (the user said they set R6). Game code works with both.
- A natural roadblock or spike strip needs a suspect car that is moving, and that couldn't be driven by MCP. Both were checked through `PoliceAIService:DebugProp` instead.
- Police driving is usable but rough: cars sometimes overshoot a turn and loop back. Tune it in Phase 4.
- There are no weapon sounds or robbery banner yet (no audio assets), and the minimap has no tiles yet.
- The phone frame-rate check is still the user's.
