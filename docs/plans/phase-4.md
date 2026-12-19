# Verano Bay Phase 4 plan: cops and robbers (2026-12-18)

Source: GAME_PROMPT sections 7.4, 7.5, 7.7, 7.8, 7.10, 7.12, 8 and the Phase 4 entry. Built straight into Place1 in Studio, like Phases 0 to 3. The user asked "Whats the next phase of the plan? integrate it", so this plan is built without a separate approval step.

## Ground truth (read from the place on 2026-12-18, after Phase 3 was saved as version 38)
- 17 services, 9 controllers, save schema v2. The save schema already has `ownedCars`, `garageSlots`, `bagTier` and `copBanUntil`, so Phase 4 needs no schema change.
- `Config.Vehicles` already has BrandtArlo, HaldenHauler, HaldenBrawler, HaldenSentinel and KaitoMino. **BrandtKestrel is missing**: add it (SUV, $35,000, rank 8, 115 mph, health 1,200).
- `City.network()` builds Downtown (7 × 7 intersections, pitch 396, x and z from −1188 to 1188), Eastside and three connectors. GenerateGraybox builds everything from that table. The Downtown hero sites (bank, jewelers, dealership, PD) are only marker parts; their blocks still get towers.
- RobberyService has one state machine with states OPEN, IN_PROGRESS and COOLDOWN, and step kinds `register` and `grab` that pay a share of a random total.
- EconomyService already logs every Grant and Spend to `AnalyticsService:LogEconomyEvent`.
- There is no phone, no Teams setup, no garage and no dealership.

## Build order (save the place after each part)
1. **4a World.** Harborside, the Downtown hero buildings (bank, jewelers, dealership, PD station) and the Lockup escape route. Then regenerate the map and validate the road graph.
2. **4b Police team.** TeamService, the police kit, player arrests and bounties, duty pay, strikes, AI police filling in for player cops, and police blips.
3. **4c Jail escape.**
4. **4d Robberies.** The CLOSED state and open timers, Marisol Jewelers, First Verano Bank, crew splits and the robbery banner.
5. **4e Social and phone.** Crews, passive mode, new-player protection, and the phone (Team, Crew, Jobs, Garage).
6. **4f Economy.** The dealership and garage, bag tiers, Economy config v1, and analytics events.
7. **4g Checks.** Unit tests, the evil client, live checks, the load test, then save and update notes.

## 4a World
- **Harborside** is a 3 × 3 grid at the same 396 pitch, south-west of Downtown.
  - Street x = −3168 + 396·k (k = 0..3); street z = streetCenter(0..3) = −1188..0.
  - It is low-rise (warehouses 20–40 studs), with container stacks and two crane props on dock blocks.
  - Connectors run from x = −1980 to Downtown's west edge (x = −1188) at z = −792 and z = 0. The z = 0 road is the west Route 9 stretch (speed 64, Road = "Route9").
  - Water is a blue, non-colliding plane, 0.2 studs above the ground, for x < −3400 or z < −1400.
  - Sites (block col, row): HarborSafehouse (0,1); Sunny Mart "HarborsideMart" (2,0); the rest are warehouses.
- **Downtown hero buildings.** Their blocks get no towers.
  - **First Verano Bank (2,3):** lobby, vault room with a keypad, vault door, 20 cash carts.
  - **Marisol Jewelers (3,2):** a front glass panel, a back door, 16 cases, a back room with a rotating laser grid and a safe.
  - **Car dealership (0,1):** showroom with 4 display cars on pads, and a DealerCounter part tagged `ShopCounter` with Shop = "Dealer".
  - **Verano PD (1,4):**
    - a `PoliceStation` prompt part ("Join police" / "Go off duty");
    - a `PoliceSpawn` marker;
    - a `CruiserSpawn` marker on the street in front.
- **Lockup escape route:**
  - each cell gets a `JailVent` part (hold 6 s) in its back-left corner;
  - a duct (6 studs tall) runs above the cell row, west to a laundry room in the yard's north-west corner;
  - a `Searchlight` tower in the yard centre sweeps a 14° cone, 120 studs long, through 360° every 12 s;
  - the `JailWall` climb prompt is at the south-west corner (the far side of the yard from the laundry).

## 4b Police team (GAME_PROMPT 7.5)
- **Teams:** the `Teams` service gets "Criminals" (orange) and "Police" (bright blue), with AutoAssignable off. Players join as Criminals.
- **`Logic.Police`** (pure, unit tested):
  - `teamCap(players) = ceil(players × 0.35)`
  - `canJoin(rank, banUntil, now, police, players, heat, bag) -> (ok, reason)`. It needs rank ≥ 5, no ban, room under the cap, Heat 0 and an empty bag. The empty-bag rule is an ASSUMPTION: a cop can't carry stolen cash.
  - `bounty(bag, heat, escaped) -> (copPay, confiscated)`, where copPay = floor(bag × 0.5) + 250 × heat, doubled if the suspect escaped jail.
  - `strike(list, now) -> (list, banned)`: 3 strikes within 600 s means a ban.
- **TeamService:**
  - `Join(player)` and `Leave(player)`, through the PD prompt or the `SetTeam` remote from the phone.
  - Joining:
    - removes criminal weapon tools and gives the kit: Stun, Cuffs, P9, plus R12 at rank 10+;
    - sets Passive off;
    - teleports the player to the PoliceSpawn.
  - Leaving gives the owned weapons back.
- **Police kit:**
  - **Stun** is a Weapons entry (`policeOnly`, infinite ammo, range 25, one shot per 6 s). A hit sets the target's `StunnedUntil` to now + 3: WalkSpeed 0 and PlatformStand for 3 s.
  - **Cuffs:** an "Arrest" ProximityPrompt (hold 1 s) on every suspect at Heat ≥ 1. Clients that aren't on the Police team disable it locally. The server checks that the cop is Police, the suspect is at Heat ≥ 1, and the suspect is stunned, downed, or seated in a car below 3 studs/s.
  - **Spike strip:** a `DeploySpikes` remote, one per 90 s, placed 8 studs in front of the cop. It reuses PoliceAIService's spike code, so it affects criminal cars only.
  - **Cruiser:** the `SpawnCruiser` remote, near the PD (one per cop). The siren toggles with the `ToggleSiren` remote (key H, the touch SIREN button).
- **Arrests:** `ArrestService:Bust(player, "cuffed", cop)`. The cop gets `Grant(copPay, "bounty")` and `150 × heat` XP, and `stats.arrestsMade` goes up by one. The rest of the bag is confiscated.
- **Duty pay:** $100 per full minute on duty, paid only in minutes when someone in the server is wanted.
- **Strikes:**
  - These count as a strike: a cop hits a Heat-0 player with stun, a gun or cuffs (the hit does no damage, an ASSUMPTION), or knocks down a civilian.
  - Each strike costs `SpendUpTo(500, "strike")`.
  - At 3 strikes the player is forced to Criminals and `copBanUntil = os.time() + 900`.
- **AI fill-in:** each player cop within 500 studs of a suspect takes one AI car away from that suspect's quota, with a minimum of 1 at Heat ≥ 2.
- **Police blips:** a `Blips` remote (server to client) at 1 Hz. Cops get wanted players at Heat ≥ 2 everywhere, and Heat 1 within 300 studs. Crew members get each other.
- **Fire rules:**
  - Cops shooting AI officers or police cars does nothing.
  - Criminals hitting a player cop commit AttackPolice; downing one commits KnockdownPolice.

## 4c Jail escape
- **JailVent** (hold 6 s, the jailed player only): the player's `Escaping` attribute becomes "vent" and they are teleported into the duct above their cell. While escaping, ArrestService stops pinning the player to the cell.
- **Duct exit:** a trigger volume moves the player down into the laundry room. Escaping becomes "yard".
- **Searchlight:** server loop at 10 Hz. If an escapee in the yard is inside the cone, they go back to their cell, `JailUntil` grows by 20 s, and Escaping is cleared.
- **JailWall** (hold 3 s, only when Escaping = "yard"):
  - clears Jailed and teleports the player outside the south-west wall;
  - `HeatService:Crime(player, "JailEscape")` gives at least Heat 1;
  - sets `Escaped = true` until their Heat reaches 0. A re-arrest while Escaped pays the cop double.
- **When the sentence ends during an escape:** the player is released normally.

## 4d Robberies (GAME_PROMPT 7.7)
- **States and timers:** `Config.Robberies` gains `opensEvery`, `openFor` and an optional `cash` per step (a fixed payout).
  - Corner stores are always open, as now.
  - Jewelers: CLOSED → OPEN every 720 s; it stays OPEN for 480 s.
  - Bank: opens every 1200 s and stays OPEN for 600 s (the 600 s is an ASSUMPTION).
  - The first open happens 60 s after server start, so a session doesn't wait 20 min (an ASSUMPTION for playtests).
  - Each open is broadcast with `Notify.all` and shown in MapBlips (State, OpensAt, ClosesAt).
- **Who can rob:** only the Criminals team. Stepping into a robbery volume turns Passive off.
- **Jewelers steps:**
  - `glass` (1 s): removes the front glass and sounds the alarm now.
  - `lockpick` (8 s): opens the back door; the alarm goes off 20 s later.
  - `case` ×16 (1.5 s, $500 each): enabled once either entry is open.
  - `safe` (10 s, $3,000).
  - Laser grid: 3 bars rotating in the back room. Touching one sounds the alarm and does 10 damage, at most once per 1 s.
  - The alarm adds `Jewelry` Heat (min 3) for every robber inside. Robbers who arrive later get it on their first step.
- **Bank steps:**
  - `keypad`: starts a hack session.
    - The server owns the marker: position = triangle wave(t − start, period 1.6 s), and the zone is 0.42–0.58.
    - The client shows it and sends `BankHack()` on a click.
    - A hit counts if the server's marker is within the zone ± 0.06 at receipt.
    - A miss locks the hack for 10 s. 3 hits open the drill step.
  - `drill` (hold 2 s): starts a 60 s drill that pauses while no robber is within 40 studs, and adds `Bank` Heat (min 4) to the robbers in the volume.
  - When the drill finishes, the vault door opens and the `cart` steps enable (×20, 2 s, $1,000 each).
- **Crew split:** each payout is split evenly between the robber's crew members inside the volume (including the robber), with remainders going to the robber. Each member gets the robbery's XP once.
- **Time limits:** jewelers 300 s, bank 420 s, corner stores 120 s.
- **Robbery banner:** top-centre, shown while the local player is inside a robbery volume that's IN_PROGRESS: "<LABEL> · steps left n". It reads MapBlips attributes `StepsLeft` and `State`.

## 4e Social and phone (GAME_PROMPT 7.12, 7.10)
- **SocialService:**
  - **Crews:** a leader plus up to 3 more players. Remotes: `CrewInvite(userId)`, `CrewAnswer(leaderUserId, accept)`, `CrewLeave()`. A player's `Crew` attribute is the leader's UserId as a string.
  - **Crew effects:** crew members can't damage each other (enforced in HealthService:Damage), get each other's blips, and can sit in each other's cars.
  - **Passive:** the `SetPassive(on)` remote.
    - Allowed only for Criminals at Heat 0, outside robbery volumes, with a 30 s cooldown.
    - It turns off on any Heat gain (HeatService changes the Heat attribute) and on entering a robbery volume (checked at 2 Hz).
    - While passive: WeaponService refuses your shots, players can't damage you, and car collisions don't damage your car.
  - **New players:** rank < 3 starts in Passive on join.
- **PhoneController:**
  - Opens with P, ButtonDPadUp or a touch PHONE button (Input Action System).
  - The phone is a flat dark panel with an orange accent and these tabs:
    - **Garage:** owned cars plus "Spawn", and "Cruiser" when on duty.
    - **Jobs:** each robbery's state and timer, from MapBlips.
    - **Crew:** online players with Invite, pending invites with Accept/Decline, Leave, and "Invite friends" (`SocialService:PromptGameInvite`).
    - **Team:** Criminal/Police, with the reason when refused.
    - **Passive:** a toggle.

## 4f Economy
- **Config.Economy v1:** `version = 1`, plus every price and payout source in one table:
  - bag tiers ($20,000 / $75,000);
  - hospital fee, strike fine, duty pay, bounty rates and recovery share;
  - car prices, which stay in Vehicles and are read from there.
  - The existing modules read these values (the hospital fee moves here from HealthService).
- **Analytics wrapper:** `Server.Util.Analytics` with `economy(player, flow, amount, balance, kind, sku)` and `event(player, name, value?, fields?)`, both pcall'd.
  - EconomyService maps each reason to a transaction type through `Economy.analytics[reason]`; an unknown reason means Gameplay.
  - Custom events: RobberyStarted, RobberyFinished, Arrest, JailEscape, BagBanked, BagLost, CarBought.
  - Follow the rbx-instrument-analytics skill (loaded before writing this part).
- **Dealership:** the `DealerOpen` remote (server to client) and `BuyCar(modelId)` (client to server).
  - The server checks price, rank, cash and a free garage slot, Spends, and adds `ownedCars[GUID]`.
  - DealerController draws the list.
- **Garage:** `SpawnCar(guid)` spawns the car on the nearest road lane point within 400 studs of the player. One personal car per player: a new spawn despawns the old one. 10 s cooldown.
  - Only the owner can drive; crew members can be passengers.
  - The `Owner` attribute is the UserId.
- **Bag tiers:** `BuyBagTier()` at the gun shop counter; it sets `data.bagTier`. BagService reads the cap from `Bag.caps[data.bagTier]`.

## 4g Checks
- **Unit specs:**
  - `Police_spec`: cap with fake counts 1..30 players, canJoin reasons, the bounty formula with and without escape, and the strike window.
  - Robbery logic: crew split remainder and the hack marker window.
- **Live checks:**
  - player arrest bounty exact;
  - team cap with fake counts through `TeamService:CanJoinWith(counts)`;
  - passive (no damage either way, Heat turns it off);
  - jail escape plus the +20 s searchlight penalty;
  - jewelry and bank runs, solo;
  - buying and spawning a car;
  - buying a bag tier;
  - the EvilClient extended to the new remotes.
- **Load test:** 30 virtual players, 3 fake suspects at Heat 5 (`PoliceAIService:DebugFakeSuspect`), so 12 AI units chase, with full traffic. Target: median heartbeat ≥ 55 Hz. If it misses, cut traffic caps and log the new caps.

## Not doable here (ASSUMPTIONS)
- The 45-minute playtest with 4+ real people is the user's. Feedback goes in `docs/playtests/`.
- Multi-player behaviour (two real clients) can't be driven by MCP. Cop-vs-criminal interactions are checked with server calls on one player plus the pure-logic specs.
- Dealership cars use graybox bodies.

## Repo (decided 2026-12-19)
The user chose to keep building Phase 4 in Studio and sync to github.com/mauriciogubert/verano-bay once Phase 4 is done. The sync is the last step after 4g: export the scripts to `src/`, port the pure-logic specs to Lune, update `docs/STATE.md` and `docs/DECISIONS.md`, then push on a branch after asking.

## Built (2026-12-19, Place1 versions 41 → 50)
- **4a World (v41):** Harborside 3 × 3 district with docks, water and two west connectors (Route 9); First Verano Bank, Marisol Jewelers, Bayview Motors and Verano PD hero buildings downtown; Lockup escape route (cell vents, duct, laundry room, searchlight tower, climbable wall). City graph: 90 intersections, 153 segments; ValidateRoadGraph 0 errors.
- **4b Police team (v45):** `TeamService` (Criminals/Police teams, PD duty desk + SetTeam, rank 5 / no Heat / empty bag / ceil(35%) cap, cruiser spawn on the nearest road, spike strips every 90 s, $100/min duty pay while anyone is wanted, wanted blips for cops and crew blips), police kit STUN/P9/R12 with full ammo (`WeaponService`), stun 3 s, strikes ($500 each; 3 in 10 min = 15 min ban), cuff prompts on wanted players (`ArrestService`), bounty floor(bag × 0.5) + 250 × Heat to the cop (double for escapees) + 150 XP × Heat, cops recover dropped bags for 25%, cops get no Heat, player cops near a suspect replace AI cars. Client `TeamController` (J spikes, K cruiser, touch buttons) and HUD blips.
- **4c Jail escape (v45):** pry the vent in your cell (6 s) → duct → laundry room → cross the yard under the rotating searchlight (caught = back to the cell, +20 s) → climb the wall (3 s) → outside with Heat ≥ 1 and Escaped. The vents were moved to waist height inside each cell (the prompt never showed when the vent sat in the back wall).
- **4d Robberies (v47):** `Config.Robberies` rewritten (share/cash/after/group/gate/alarm/vanish per step, Hack helpers); `RobberyService` rewritten: CLOSED/OPEN/IN_PROGRESS/COOLDOWN, jewelers every 720 s for 480 s, bank every 1200 s for 600 s, first opening 60 s after start; jewelers glass/lockpick/16 cases/safe + rotating laser; bank server-timed keypad hack, 60 s drill that pauses with no robber within 40 studs, vault, 20 carts; crew split; cops can't rob; robbing turns passive off. Client `RobberyController` (banner with steps left and drill timer, hack panel with HACK button / Space / ButtonA). MapService publishes all robbery kinds plus dealer and PD blips with state and timers. Harborside's store is now "PIER STOP".
- **4e Social and phone (v48):** `SocialService` (crews of 4 with 60 s invites and leader hand-over, passive mode with the 30 s cooldown, off on Heat or entering a robbery, rank < 3 joins passive; passive cars take no crash damage). Client `PhoneController` (P / DPadUp / touch PHONE): Garage, Jobs, Crew (with Invite friends via SocialService:PromptGameInvite), Team, Passive.
- **4f Economy (v49):** `GarageService` (Bayview Motors dealer panel and BuyCar within 40 studs of the counter, one of each model, garage slots; SpawnCar on the nearest road within 400 studs with a 10 s cooldown, owner and crew drive; "Upgrade bag" prompt at the gun shop: $20,000 → $10,000 cap, $75,000 → $20,000). Client `DealerController`. `Server.Util.Analytics` (created with multi_edit per the rbx-instrument-analytics skill): Cash economy events from EconomyService, onboarding funnel (Joined, First robbery step, First deposit, Reached rank 2), recurring Robbery funnel (Started, Alarm, Paid, Banked), batched custom counters (Arrest, JailEscape, PoliceJoin, CarBought, CrewJoined).
- **4g Checks (v50):** 118 unit tests pass (new `Police_spec` ×6, `Robberies_spec` ×5). Live: rank gate, cap with fake counts, kit tools, 3 strikes → ban, cruiser + siren, spikes cooldown, duty pay +$100/min, cuff prompt appears/disappears with Heat, full escape and the +20 s searchlight catch, jewelers (glass → Heat 3, cases $500, safe capped at the bag, laser 10/hit, closes when robbers leave), bank (miss lock 10 s, 3 hits, drill, vault, carts $1,000, Heat 4), passive (join, Heat off, refusals, 0 damage from players), buy/spawn car, dealer panel, bag tier. EvilClient extended to every Phase 4 remote: all PASS. Load test: 30 virtual players + 11 AI police units + full traffic → median 58.4–58.9 Hz, 5th pct 42–48 Hz (target ≥ 55 median met).
- **Deviations:** `PoliceAIService:DebugResponseScale(n)` replaced the planned `DebugFakeSuspect` (one real suspect at Heat 5 with the car response ×3 reaches the 12-unit cap; fake suspects would have needed non-Player targets throughout the AI). Bank stays open 600 s (ASSUMPTION). Player-to-player paths (a cop cuffing another player, crew invites between two clients, crew split with two robbers) can't be driven by one MCP client: covered by the specs and the code review, not live.
- **Found in passing:** the client Loader stops starting controllers after one fails (a bad Enum in PhoneController blocked three controllers until fixed). Worth making each Start isolated.

## Review and fixes (2026-12-19, Place1 version 51)
A read-only review (3 Sonnet reviewers plus a verifier) of every Phase 4 change raised 19 findings. 10 were confirmed and fixed; 9 were refuted.
- **HealthService:** a suspect downed by police who resets or dies now still goes to jail and the cop still gets the bounty (`downedBy` is stored at the down). Before, a reset cleared Heat and sent them to hospital. Crew immunity no longer applies when either side is a cop. Any player-vs-player damage stamps `CombatAt` on both players.
- **SocialService:** cops can't invite or accept crew invites, and going on duty leaves your crew. Passive can't be turned on within 10 s of `CombatAt` ("Not in the middle of a fight").
- **WeaponService:** stunned players (`StunnedUntil` in the future) can't fire or reload.
- **BagService:** grabbing a dropped bag takes only what fits; the rest stays on the ground, and a full bag is refused with the pickup left in place.
- **RobberyService:** the bank hack accepts one hit per marker pass (a burst of presses = 1 hit); it ends if the hacker is downed, jailed or on duty. A successful hack marks the keypad done. A robbery counts as cleaned out once every step is done or closed by its group (jewelers glass/lockpick), so the bank and jewelers now finish → CLOSED. Leaving the game clears the player from robbers, paid XP and prompt holds.
- **Live re-checks:** reset while police-downed → jailed, bag confiscated; passive refused mid-fight; 3-press burst = 1 hit, 3 passes → hack done and keypad closed; drill → vault → all 20 carts → bank CLOSED; dropped bag 4000 into a bag of 3000/4000 → took 1000, 3000 left, full-bag grab refused; stunned fire blocked (unstunned fire works). Unit tests 118/0. Saved as v51.
- **Not live-tested (need two clients):** cop leaves crew on duty, crew invite refusals with cops, crew immunity skipped for cops.
- **Test note:** after a teleport, a ProximityPrompt behind the camera stays hidden and `InputHoldBegin` does nothing; point the camera at the prompt first.
