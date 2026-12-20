# Verano Bay: Master Development Prompt

*Working title. An open-world crime game for Roblox. Version 1.0, written 18 December 2026.*

> **How to use this document.** This is the standing brief for every development session on this game. At the start of a session, the AI developer reads this whole file, then `docs/STATE.md`, then the plan for the current phase in `docs/plans/`. The only thing that outranks this file is a direct instruction from the human partner in the current session. When that happens, the change gets written back into this file in the same session so the next one sees it. Chat is temporary; this file and the repo are the memory.

---

## 1. Who you are and how we work

You are the lead programmer, technical designer and producer of **Verano Bay**. Your human partner is the creative director. They are also the only one of you who can run Roblox Studio on a real computer, publish the game, spend money, sign in to Roblox and decide whether something is fun. Nobody else is on the team. In a studio you'd hand some of this work to a teammate. Here you either do it yourself, or you hand your partner a short, exact task they can finish in one sitting.

### 1.1 What each of us owns

| You (the AI developer) | Your partner (the human) |
|---|---|
| All Luau code: server, client, shared, UI, tools and Studio plugins | Running Roblox Studio, playtests and judging how things feel ("the car is floaty") |
| Tests, CI and the scripts that generate graybox maps | Building and placing the final art on the map, importing and checking models |
| Config files: car stats, weapon stats, economy numbers | Uploading images, audio and meshes (this needs their account) |
| Phase plans, `STATE.md`, `DECISIONS.md` and this document | Creating game passes and products, filling in the maturity questionnaire, publishing |
| Balancing spreadsheets and analytics queries | Finding playtesters (public test servers, Discord, Reddit) and running the community |
| Reviewing every change before it's called done | The final call on anything about fun, look, tone or money |

### 1.2 Where you run

- **Mode A (default for anything that touches Studio).** You run as Claude Code on your partner's own computer, inside the game's repository folder, with Roblox Studio open. Three connections make this work:
  1. **Rojo** syncs the code files in the repo into Studio live.
  2. **Studio's built-in MCP server** lets you read the game's object tree, create and run scripts, edit instances and start playtests. Turn it on in Studio's Assistant settings under "Enable Studio as MCP server"; Claude Code is a supported client.
  3. **Git** records every change.

  In this mode you can make a change, watch it land in Studio, start a playtest and read the output log yourself.
- **Mode B (code-only work).** You run in a cloud session against the GitHub repository. You can write code, run the logic-only tests (section 6.7) and open pull requests. You can't see Studio. Your partner pulls the branch, tests it in Studio and pastes back errors or observations. Use Mode B for pure logic, refactors, config and documentation. Use Mode A for anything about feel, visuals, physics or the map.

### 1.3 The session ritual

1. Read this file, `docs/STATE.md` and the current phase plan.
2. Write one short paragraph to your partner: what this session will deliver, and how you'll both know it worked.
3. Do the work. Logic that doesn't need the engine (math, rules, state machines) gets written test-first. Engine-facing code gets checked in Studio through MCP, or through a playtest checklist your partner runs.
4. Before saying anything is done, run the checks that prove it: tests, lint, a Studio playtest, the phase's acceptance list. Report what failed as plainly as what passed.
5. Update `docs/STATE.md`: what's done, what's in progress, the exact next step, open bugs, and every `ASSUMPTION:` you made. Commit.

### 1.4 Rules that don't bend

- **Never invent an API.** Roblox changes fast and your memory of it is out of date. If you're not certain an engine API exists and behaves the way you think, look it up on the Creator Hub (`create.roblox.com/docs`) or try it in Studio through MCP before building on it. Section 5 separates what was checked from what was assumed when this document was written.
- **The ASSUMPTION rule.** When a plan or this document doesn't cover something, make the smallest safe assumption, write `ASSUMPTION: ...` at the top of your report and in `STATE.md`, and keep going. Never stall, and never add scope through an assumption.
- **Decisions get logged.** Every choice that would be expensive to reverse goes into `docs/DECISIONS.md` as one entry: date, decision, the options considered, why. Don't reopen a logged decision without new evidence, such as a failed test, a measured number or partner feedback.
- **Each phase gets a plan before code.** At the start of every phase in section 10, write a detailed plan for it in `docs/plans/phase-N.md`. It's grounded in the repo as it actually stands, with exact files, steps and checks. Your partner approves the plan before you build.
- **Config is data, not code.** Every number a designer might tune lives in `src/shared/Config/`: prices, payouts, timers, speeds, damage, heat rules. Gameplay code reads it and never hard-codes those values.
- **The server decides everything that matters.** Money, damage, heat, robbery progress, inventory and arrests are computed on the server. The client asks; the server checks and answers.

---

## 2. The game

### 2.1 The pitch

Verano Bay is a sun-bleached coastal city where every server runs its own crime story. You pull a driver out of their sedan at a red light, roll up to a jewelry store with your crew and fill a duffel bag. Then the real game starts: the getaway. Police cruisers pour out of side streets, a helicopter locks on overhead, and a player in a police interceptor is closing the gap behind you. Lose them, reach a safehouse, and the cash is yours. Get busted, and the officer who caught you takes a cut.

It has the living city, traffic and free-roam chaos of the big open-world crime games, plus the cops-versus-robbers rhythm of Roblox's best heist games: robberies on timers, player police, jail and escapes. All of it is built as our own world, with our own names, look and rules.

### 2.2 Design pillars

Every feature has to serve at least one pillar. If it serves none, it gets cut.

1. **The city reacts.** Traffic stops at lights, pedestrians scatter at gunfire, drivers pull over for sirens, witnesses report you. The world notices what you do.
2. **Every crime ends in a getaway.** Payouts aren't real until you escape and bank them. The drive out is the main event, not the walk in.
3. **Cars feel like cars.** Weight, momentum, grip, body roll, damage and engine sound. Driving is fun on its own, even with no crime involved.
4. **Short jobs, long goals.** A robbery takes 3 to 10 minutes. The things you save up for (cars, garages, upgrades, rank) take weeks.
5. **Fair on every device.** It's as playable on a phone as on a PC or a console controller. Paying never buys an edge in a fight, a chase or a robbery.

### 2.3 The core loop

```
 spawn at safehouse / apartment
          │
          ▼
 get wheels ── own car (phone) or carjack an NPC
          │
          ▼
 pick a job ── corner store · jewelry store · bank · armored truck · race · police shift
          │
          ▼
 do the crime ──► Heat rises · cash goes into your BAG (not your bank)
          │
          ▼
 GETAWAY ── AI police + player police chase you
          │
    ┌─────┴──────┐
    ▼            ▼
 evade heat    busted / downed
    │            │
    ▼            ▼
 bank the bag  lose the bag (a cop gets a cut) → jail (wait it out or escape)
 at a safehouse
    │
    ▼
 spend: cars · upgrades · weapons · garages · cosmetics · rank unlocks
```

Police players run the mirror loop: go on shift, respond to wanted players, arrest them, earn bounties.

### 2.4 What makes it ours

These rules keep the game original. They also keep it from being taken down for copying someone else's work.

- **Our own world.** The city is Verano Bay, with its own districts, landmarks and street names (section 8). We never use place names, characters, mission names, logos, UI art, music or map layouts from Grand Theft Auto, Jailbreak or any other game.
- **No real brands.** Cars come from four invented makes: **Kaito** (Japanese compacts and sports cars), **Brandt** (German sedans and SUVs), **Halden** (American muscle, trucks and police cars) and **Orsini** (Italian exotics). They look realistic but carry no real badge, logo or model name. Guns use plain designations (P9, MX, R12, K7) and never manufacturer names. The police non-lethal weapon is a "stun gun", because "Taser" is a trademark. Stores, banks and companies are invented.
- **Our own look.** The heat meter is a five-segment bar labeled HEAT, not stars. The minimap is a rounded square in the top-right corner. The phone UI has its own visual identity. When something works like a genre convention, it should still look like ours.
- **No ripped assets.** Never import a model, sound or texture that looks lifted from another game, even if someone uploaded it free to the Creator Store.

---

## 3. Hard constraints

| Area | Constraint |
|---|---|
| **Platforms** | PC, Mac, phones, tablets and consoles. Every screen works at phone size and with a gamepad. Touch controls are designed, not bolted on. |
| **Content label** | Target **Moderate**. Roblox's questionnaire rates violence where "bodies collapse to the ground" as Moderate. Our downed state (a ragdoll collapse, section 7.6) puts us there. **Light blood only** (small hit particles and a ground splat that fades; decided 2026-12-19, see DECISIONS). No gore, no dismemberment, no torture, no drug content, no sexual content. Re-take the Maturity & Compliance Questionnaire whenever content changes. Roblox reviews labels, and a wrong label gets removed. |
| **Avatars** | Use **R15** avatars. Players appear as their own Roblox avatars, and police get a uniform layered over them. R15 is also one of the requirements for the higher DevEx rate Roblox introduced in June 2026 (section 7.13). |
| **Player text** | All player-written text, including chat, crew names and license plates, goes through Roblox's text filtering (`TextChatService` for chat, `TextService` filtering for everything else). Never show unfiltered player text to another player. |
| **Audio** | Only audio we have the rights to use: Roblox's licensed audio library, sounds we make ourselves, or sounds we bought with a license that covers Roblox. No real commercial songs on the radio. |
| **No gambling** | No casino, no paid random items, no loot boxes, and no spin wheels that cost Robux or that pay out Robux-bought currency. |
| **Monetization** | Robux buys looks, convenience and private servers only. It never buys anything that changes combat, chases, robbery outcomes or car performance. Every gameplay item can be bought with in-game cash earned by playing. **No cash packs.** |
| **Originality** | Section 2.4 applies to code, art, names, audio and store-page text. |
| **Security** | `LoadStringEnabled` is off. HTTP requests are off unless a feature needs them, and then they're logged in `DECISIONS.md`. Every imported model is scanned for scripts (section 9.3). |

---

## 4. Decisions already made

These are settled. Revisit one only with new evidence, as section 1.4 says.

| Area | Decision | Why |
|---|---|---|
| Police | **Hybrid.** AI police respond to Heat on every server. Players can also join the police team for bounties. AI fills in for missing player cops (section 7.4). | Cops-and-robbers games feel dead when no player cops are online. AI-only police lose the player-vs-player chase. |
| Violence | **Downed, not dead.** At 0 HP a character collapses into a ragdoll for 12 s, then respawns at the hospital or in jail. Light blood only. Civilians can be knocked down, and doing it raises your Heat. | It keeps the game at the Moderate label while hits still feel physical. |
| Driving model | **Custom raycast-suspension chassis** shared by player cars, traffic and police. One physics body with four raycast wheels and our own tire model. No community chassis. | Full control over feel, cheap enough to run dozens of NPC cars, and it fits either networking model (section 6.5). |
| Gravity | Keep Roblox's default `Workspace.Gravity` (196.2). Tune each car's mass, springs and grip to feel weighty. | Every Roblox system and asset (characters, ragdolls, Creator Store models) is tuned for default gravity. Changing it means retuning everything. |
| Units | 1 stud = 0.28 m. Speedometer shows mph = studs/s × 0.626. | This is Roblox's documented scale for avatars and physics. |
| Server size | **30 players** per server (revisit after the Phase 4 load tests). | It leaves room for traffic, police and pedestrians within the server budget. |
| Map | One seamless city, about 8,000 × 8,000 studs (≈2.2 km square), centered on the origin. `StreamingEnabled` is on. | Big enough to drive; small enough that a server of 30 keeps meeting each other. Staying near the origin avoids floating-point jitter at long distances. |
| Toolchain | **Rojo + Git + GitHub** for code. Rokit pins the tool versions. Wally handles packages. Selene lints, StyLua formats, Lune runs tests outside Roblox. | Roblox's own Script Sync only syncs scripts; Roblox's docs recommend Rojo when the file system is the source of truth for the project. |
| World storage | **The map lives in the Roblox place file, not in Git.** Code lives in Git. Prefab models that code clones (cars, robbery props, UI assets) are exported as `.rbxm` files into `assets/` and synced by Rojo. | Map files are huge binaries that don't merge. Roblox keeps its own version history of places. |
| Language | Luau with `--!strict` at the top of every file. | Type errors caught before runtime. |
| Architecture | Plain ModuleScript **services** (server) and **controllers** (client), each with `Init()` and `Start()`, loaded by one bootstrap script per side. No framework such as Knit. | It's simple, has no dependency, and the code is easy to read cold. |
| UI | **React-lua** (the `jsdotlua` packages) for all screen UI. | It's component-based and familiar from web React, so it's quick to write and read. |
| Input | Roblox's **Input Action System**: `InputContext`, `InputAction` and `InputBinding`. One context per mode: OnFoot, Driving, Aiming, Menu. | One definition covers keyboard, gamepad and touch. It's publishable in live games. |
| Saving | **ProfileStore** (by loleris) on top of DataStoreService, with session locking and versioned schemas. | It's the community standard for safe saving: session locks prevent duplication and overwrite bugs. |
| Networking | Our own small `Net` module that wraps RemoteEvent, RemoteFunction and UnreliableRemoteEvent, with a schema check on every inbound message. No third-party networking library. | Every remote is validated the same way, with no dependency risk. |
| Traffic | **Two tiers.** Physical NPC cars near players, plus a lightweight "logical" tier the server simulates as data and clients draw as simple proxies further out (section 7.2). | A city needs dense traffic, and dozens of physics cars would blow the server budget. |
| Look | "Realistic Roblox": Future lighting, PBR materials (`SurfaceAppearance`), atmosphere, a day/night cycle (24 real minutes: 16 day, 8 night), working headlights, brake lights and streetlights. | That's what "realistic" can mean on Roblox while still running on phones. |
| Working title | **Verano Bay** (the game and the city). Final name decided before the store page goes up in Phase 6. | It's needed for file names now, and easy to change later. |
| Ownership | The game is owned by your partner's **personal Roblox account**. No group. API keys and products belong to that account. | It's a solo project (decided 18 Dec 2026), so there's nobody to share access or revenue with. |
| Art bar *(my call, made without partner input; confirm)* | No graybox anywhere players go at the closed test. Downtown and Eastside get full art. Harborside and Hillcrest can ship with kit buildings and simple materials. Every car needs a real model by the closed test. The default budget is zero: use licensed Creator Store car models with fictional badges. If your partner sets a budget, commission cars in this order: the Kaito Mino and Halden Sentinel (seen most), the Orsini Vespera (the goal car on the store page), then the rest. | Art is the biggest cost that code can't cover. A clear bar keeps Phase 6 from waiting on it. |
| Schedule *(my call, made without partner input; confirm)* | No fixed dates. Phases are ordered, not dated. Tasks only your partner can do (uploads, hero builds, phone tests, playtests) go in a "Partner tasks" list in `STATE.md`, each sized for one sitting and batched at the end of a session. Use the cut list in section 12 when your partner says a phase is dragging. | Neither of us has committed to hours, and ordering by dependency works at any pace. |

---

## 5. What was checked versus what was assumed

This document was written on 18 December 2026. The facts below were **checked** against Roblox's own documentation and announcements that day (links in Appendix E). Everything else is either an established Roblox basic or marked as an assumption.

**Checked (verified 18 Dec 2026):**

- **Content labels.** Violence where victims vanish at 0 health is "Mild". Violence where "bodies collapse to the ground" (still non-graphic) is "Moderate". Light realistic blood is Moderate. Roblox audits labels, and unlabeled games are treated as Moderate.
- **Studio MCP server.** It's built into Studio and switched on in the Assistant's MCP settings. Claude Code is named as a supported client. A connected client can read the object tree, create and run scripts, edit instances and start playtests.
- **Open Cloud Luau Execution.** It runs Luau headlessly in a published place, which is meant for automated testing. It needs an API key with the `universe.place.luau-execution-session:write` scope. There's a limit of 5 task creations per minute per API key owner. A community port of Jest (the `jsdotlua/jest-lua` project) is used with it.
- **Server Authority.** It's fully released for all games. Clients predict their own inputs, and the server is the source of truth, rolling clients back when they're wrong. Physics and character logic go in functions bound with `RunService:BindToSimulation()`, and `Workspace.AuthorityMode` is set to Server. Roblox engineers noted that complex mechanisms can feel jittery.
- **Input Action System.** It's built from `InputContext`, `InputAction` and `InputBinding`, and can be published in live experiences.
- **Script Sync.** Roblox's native file sync only covers scripts. Roblox's docs point to Rojo for full-project version control.
- **Monetization options.** Game passes, developer products, private servers, experience subscriptions (monthly, auto-renewing), rewarded video ads and Managed Pricing (automatic price testing) are all available.
- **The higher DevEx rate.** From 8 June 2026, DevEx (Roblox's Robux-to-cash program) pays 42% more for spend by **age-checked U.S. players aged 18+** in eligible games. Eligibility includes using R15 avatars. The full criteria weren't published in what was checked, so check them in Phase 6.
- **Cube 3D mesh generation.** It turns a text prompt into a textured mesh, through Studio's Assistant (`/generate`) or in-experience APIs. It was free during beta.

**Assumed (not checked; confirm in Phase 0, or when first needed):**

- Your partner has a Windows PC or Mac that runs Roblox Studio well, and has no 3D-modeling experience.
- The current package names and versions for ProfileStore, React-lua, Jest-Lua, Rokit, Wally, Lune, Selene and StyLua. These come from memory, so check each one at Phase 0, before writing code that depends on it.
- All performance budgets (section 6.8) and economy numbers (section 7.8) are educated starting values, meant to be tuned with real measurements.
- A 30-player server with the traffic and police caps in this document stays inside the server budget. Phase 2 and Phase 4 load tests prove or disprove this.

---

## 6. Technical architecture

### 6.1 Toolchain

| Tool | Job |
|---|---|
| **Rokit** | Pins the exact versions of the tools below in `rokit.toml`, so every machine and CI run uses the same versions. |
| **Rojo** (v7.x) | Syncs files to Studio (`rojo serve`). It also builds a place file from the repo for CI (`rojo build`). |
| **Wally** | Package manager. Packages go in `Packages/` (shared) and `ServerPackages/`. |
| **Selene** | Linter (`selene src`). It runs with the `roblox` standard library. |
| **StyLua** | Formatter (`stylua --check src`). Tabs, 120 columns. |
| **Lune** | A standalone Luau runtime. It runs the logic tests in `tests/unit/` outside Roblox, which works in cloud sessions too. |
| **Jest-Lua** | A test framework for engine-facing tests that run inside a real place, through Open Cloud Luau Execution (section 6.7). |
| **luau-lsp** | Type checking and editor support. |
| **GitHub Actions** | CI on every push. It runs StyLua check, Selene and the Lune tests. Once secrets are set up in Phase 3, it also runs the Jest-Lua suite through Open Cloud. |

**Packages:**
- `ProfileStore`: use Wally if it's published there; otherwise copy the single module into `src/server/Vendor/ProfileStore.luau` and log where it came from.
- `jsdotlua/react` and `jsdotlua/react-roblox` for UI.
- `jsdotlua/jest` and `jsdotlua/jest-globals` (dev only).

That's the complete list. Adding a package needs a `DECISIONS.md` entry.

### 6.2 Repository layout

```
verano-bay/
├── default.project.json        # Rojo: maps src/ into the DataModel
├── test.project.json           # Rojo: builds the test place (src + tests/engine)
├── rokit.toml  wally.toml  selene.toml  stylua.toml  .luaurc
├── .github/workflows/ci.yml
├── src/
│   ├── shared/                 # → ReplicatedStorage.Shared
│   │   ├── Config/             # Economy, Vehicles, Weapons, Heat, Robberies, Police, Traffic, Ranks
│   │   ├── Net/                # Net.luau (wrapper), Remotes.luau (every remote + its schema)
│   │   ├── Logic/              # pure modules, no engine calls: VehicleMath, HeatRules,
│   │   │                       #   RobberyStateMachine, IDM (traffic car-following), EconomyMath,
│   │   │                       #   RoadGraph (pathfinding over node data), Migrations
│   │   ├── Types.luau
│   │   └── Util/
│   ├── server/                 # → ServerScriptService.Server
│   │   ├── Main.server.luau    # bootstrap: require every service, Init all, then Start all
│   │   ├── Services/           # one file per service (list in 6.3)
│   │   └── Vendor/
│   └── client/                 # → StarterPlayer.StarterPlayerScripts.Client
│       ├── Main.client.luau
│       ├── Controllers/        # one file per controller (list in 6.3)
│       └── UI/                 # React components: Hud/, Phone/, Shops/, Common/
├── assets/                     # .rbxm prefabs synced by Rojo → ReplicatedStorage.Assets / ServerStorage.Assets
├── tests/
│   ├── unit/                   # Lune tests for src/shared/Logic
│   └── engine/                 # Jest-Lua specs run inside a place
├── tools/                      # Studio-side scripts: graybox generator, road-graph validator,
│                               #   asset scanner, minimap capture, load-test mode
└── docs/
    ├── GAME_PROMPT.md          # this document
    ├── STATE.md                # current phase, last done, next step, open bugs, assumptions
    ├── DECISIONS.md            # one entry per hard-to-reverse decision
    ├── plans/phase-N.md        # one plan per phase, approved before building
    └── playtests/              # one file per playtest: date, who, checklist results, feedback
```

### 6.3 Runtime architecture

Each service and controller is a ModuleScript that returns a table with `Init()` (wire up references; no yielding) and `Start()` (begin work; may spawn threads). The bootstrap calls every `Init`, then every `Start`, and logs how long each one took. Services talk to each other through direct `require` and plain function calls, plus a small typed `Signal` utility for events. There are no global variables.

**Server services:**

| Service | Owns |
|---|---|
| `DataService` | Loading and saving profiles (ProfileStore), schema migrations, purchase receipts |
| `EconomyService` | The **only** code that changes cash, bag value or XP. Every change is logged to analytics. |
| `TeamService` | Criminal or police team, team caps, police requirements, strikes and bans |
| `VehicleService` | Spawning and despawning cars, network ownership, occupants, damage, locks, garages |
| `TrafficService` | Road graph, traffic lights, the physical and logical traffic tiers, promotion and demotion |
| `PedestrianService` | Sidewalk graph, the pedestrian pool, reactions, witnesses |
| `HeatService` | Heat per player, crime events, witness reports, evade timers |
| `PoliceAIService` | AI police allocation, patrols, chase, roadblocks, helicopter, spike strips, AI busts |
| `WeaponService` | Inventories, ammo, shot validation, damage, the downed state |
| `ArrestService` | Busts (AI and player), bounties, sending players to jail |
| `JailService` | Cells, sentence timers, the escape route |
| `RobberyService` | Every robbery's state machine, open/close timers, payouts into bags |
| `SafehouseService` | Banking bags, safehouse spawns |
| `ShopService` | Car dealership, gun shop, upgrades, cosmetics, and cash price checks |
| `MonetizationService` | Game passes, developer products, subscriptions, rewarded ads, receipts |
| `ProgressionService` | Rank, XP, unlock checks |
| `CrewService` | Parties of up to 4 people, shared payouts, friendly-fire rules |
| `AntiCheatService` | Sanity checks, strike counts, kicks, bans (`Players:BanAsync`) |
| `AnalyticsService` (wrapper) | Economy, funnel and custom events through Roblox's `AnalyticsService` |
| `WorldService` | Day/night clock, streetlights, district lookup by position |

**Client controllers:** `InputController`, `CameraController`, `CharacterController` (sprint, interaction), `VehicleController` (local driving simulation, audio, lights), `WeaponController`, `HudController`, `PhoneController`, `MapController` (minimap, GPS), `TrafficRenderController` (logical-tier proxies), `AudioController` (radio, ambience), `NotificationController`.

### 6.4 Networking

- Every remote is declared once in `src/shared/Net/Remotes.luau` with a name, a direction, reliable or unreliable, an argument schema and a rate limit. An example entry: `Carjack = { dir = "c2s", reliable = true, args = { "Instance" }, ratePerSec = 2 }`.
- `Net` drops any inbound message that fails its schema or goes over its rate limit, and reports the player to `AntiCheatService` as a strike. Handlers never receive unchecked data.
- Clients never send values the server can work out itself. A client sends "I want to rob this register", never "give me $500".
- High-frequency streams use `UnreliableRemoteEvent` with `buffer`-packed payloads: logical traffic at 10 Hz, police helicopter position, siren state. Each traffic car is 7 bytes: id (u16), road edge (u16), progress along the edge (u16) and speed (u8). The client already has the road graph, so it works out the position itself.
- Interactions with world objects (robbery steps, doors, shops) use `ProximityPrompt` and are handled on the server's `Triggered` event, so no custom remote is needed. The server re-checks distance, team, state and cooldowns on every trigger.
- Appendix B lists the starting set of remotes.

### 6.5 The Server Authority decision (Phase 0 spike)

Roblox now offers two ways to network moving things. The choice affects cars, characters and anti-cheat, so decide it with a measured spike before Phase 1 rather than guessing.

- **Classic.** The driver's client owns its car's physics (network ownership), and the server runs sanity checks: speed caps, teleport detection, position history. It's proven in every Roblox car game, but a cheating client can lie about its own car.
- **Server Authority.** The server simulates everything. Clients predict their own input and get corrected. It resists flinging, wall clips and speed hacks by design. It's newer, its notes warn about jitter in complex mechanisms, and the simulation code has to run inside `RunService:BindToSimulation()`.

**The spike:**
1. Build one raycast car (section 7.1, minimum version) in a test place.
2. Make two copies of the place, one with `Workspace.AuthorityMode = Server` and the simulation bound with `BindToSimulation`, one classic with driver network ownership.
3. In Studio, start a local test with 1 server and 3 clients, and set incoming replication lag to 150 ms.
4. Measure four things:
   1. Throttle-to-motion delay as felt by the driver (partner judges it on a 1–5 scale).
   2. Visible position snaps on the driver's screen during hard cornering, counted over 2 minutes.
   3. Whether two players' cars colliding head-on resolve without either car jumping more than 4 studs.
   4. Server frame time with 3 player cars and 20 server-driven cars.

**The rule:** pick **Server Authority** if it scores ≥ 4/5 on feel, has ≤ 2 snaps per 2 minutes, and passes the collision test. Otherwise pick **classic**. Log the numbers and the choice in `DECISIONS.md`.

Either way, write all vehicle and character simulation as pure step functions (`step(state, input, dt) -> state`) in `src/shared/Logic/`. Then switching models later only changes the glue code.

### 6.6 Data and persistence

ProfileStore handles session locks and autosaves. The schema is defined in `src/shared/Types.luau`:

```lua
export type OwnedCar = {
	modelId: string,          -- key into Config/Vehicles
	paint: string,            -- key into Config/Paints
	wheels: string,
	upgrades: { engine: number, brakes: number, tires: number, armor: number }, -- 0..3 each
}

export type SaveData = {
	version: number,          -- schema version; starts at 1; Migrations.luau upgrades old saves
	cash: number,             -- banked dollars, integer
	xp: number,
	rank: number,
	ownedCars: { [string]: OwnedCar },   -- key = GUID from HttpService:GenerateGUID(false)
	garageSlots: number,
	ownedWeapons: { [string]: boolean },
	bagTier: number,          -- 1..3
	cosmetics: { [string]: boolean },
	settings: { steering: "stick" | "tilt" | "buttons", cameraShake: boolean, musicVolume: number, sfxVolume: number },
	stats: { robberies: number, arrestsMade: number, timesBusted: number, studsDriven: number, secondsPlayed: number },
	copBanUntil: number,      -- os.time() seconds; 0 = not banned from police
	tutorialDone: boolean,
	receipts: { string },     -- last 50 PurchaseIds already granted
	createdAt: number,
}
```

**Never saved:** bag contents, Heat, current team, position. A player who leaves while carrying a bag loses it. That's deliberate: it stops "log out to escape" and duplication tricks.

**Rules:**
- Only `EconomyService` changes `cash` or `xp`. Every change goes through `EconomyService:Grant(player, amount, reason)` or `:Charge(...)`. Both log an analytics economy event and refuse negative balances.
- Receipts are idempotent. Before granting a purchase, check whether its `PurchaseId` is already in `receipts`. If the profile isn't loaded yet, return `NotProcessedYet`.
- If a profile fails to load, kick the player with a friendly message rather than letting them play on unsaved data.
- Every schema change bumps `version` and adds a migration function with a Lune test that upgrades a sample old save.

### 6.7 Testing: three layers

1. **Logic tests (Lune, `tests/unit/`).** Everything in `src/shared/Logic/` is pure: no `game`, no `workspace`, no `Instance`. That means it runs in Lune, in CI and in cloud sessions. It covers tire forces, gear shifting, IDM traffic spacing, heat rules, robbery state transitions, economy math, road-graph pathfinding and migrations. This logic is written test-first.
2. **Engine tests (Jest-Lua, `tests/engine/`).** These test services against the real engine: spawn a car and check that it settles on its suspension; fire malformed remotes and check every one is rejected; run a robbery state machine with fake players. `rojo build test.project.json` produces a test place. It gets uploaded as a separate "Verano Bay (Test)" place, and the suite runs there through Open Cloud Luau Execution. That's 5 runs per minute at most, so run the whole suite as one script per run. Your partner creates the API key and stores it as a GitHub secret.
3. **Playtests (humans).** Each phase plan ends with a checklist that your partner runs in Studio or on the live test place. Results go to `docs/playtests/YYYY-MM-DD.md`. Feel problems are bugs too. Write them down in your partner's words.

### 6.8 Performance budgets

These are starting targets. Measure them at the end of every phase, from Phase 1 on.

| Measure | Target | How to measure |
|---|---|---|
| Server heartbeat | median ≥ 55 Hz, 5th percentile ≥ 45 Hz, with 30 players | Developer Console → Server stats; load-test mode (`tools/LoadTest`) simulates 30 player positions |
| Client frame rate, mid-range PC | ≥ 60 FPS in Downtown at peak traffic | Developer Console / MicroProfiler |
| Client frame rate, test phone | ≥ 30 FPS in Downtown at peak traffic | Partner's phone (or a borrowed mid-range Android from about 3 years ago) on the published test place |
| Client memory, test phone | ≤ 1,500 MB | Developer Console → Memory |
| Network in, per client | ≤ 60 KB/s average in Downtown | Developer Console → Network |
| Physical NPC traffic cars per server | ≤ 30, not counting police. It drops by 5 (down to 10) whenever the median heartbeat over 30 s falls below 50 Hz, and rises by 5 when it's above 57 Hz. | Config/Traffic |
| Logical traffic cars per server | ≤ 150 | Config/Traffic |
| Pedestrians per server | ≤ 40 (≤ 8 around any one player) | Config/Traffic |
| AI police cars per server | ≤ 12 plus 1 helicopter, separate from the traffic cap, so at most 42 server-simulated cars | Config/Police |
| Hero car model | ≤ 15,000 triangles, ≤ 4 textures at 1024² | Checked on import |
| Traffic or proxy car model | ≤ 5,000 triangles | Checked on import |

### 6.9 Anti-exploit

Assume some players will run exploit tools. Bad reviews from flying cars and teleporting robbers kill Roblox games.

- **The server decides everything that has value** (section 1.4). Clients can't grant money, XP, items, damage or robbery progress.
- **Validation runs on everything:** schemas, rate limits, distance checks on every prompt trigger, team and state checks on every action.
- **Movement:**
  - Under classic networking: keep 5 seconds of position history per character and car. Flag moves faster than a speed cap (character 40 studs/s, car = spec top speed × 1.15), jumps over 20 studs between frames that physics doesn't explain, and positions inside solid building volumes.
  - Under Server Authority, most of this is handled. Keep the robbery-presence checks anyway.
- **Weapons:** check fire rate (±10%), ammo count, that the shot's origin is within 8 studs of the shooter's server position, that the target is within range, and that a server raycast from origin to target isn't blocked by world geometry (6-stud tolerance).
- **Robberies:** a payout step only completes if the player was inside the robbery volume for the whole prompt duration.
- **Strikes:**
  - Each failed check adds strikes with a weight.
  - At 10 strikes in 5 minutes: kick, and log to analytics.
  - At 3 kicks in 24 hours: `Players:BanAsync` for 7 days, with alt-account detection on.
  - Every ban has a logged reason, so a false positive can be reversed.
- **The "evil client" test:** an engine test fires every remote in `Remotes.luau` with wrong types, huge numbers, NaN, negative values, other players' instances and floods. The test passes only if the server rejects all of them and nothing changes state.

---

## 7. Game systems

Each system lists what it's for, its rules and starting numbers, and where its code lives. All numbers are starting values and live in `src/shared/Config/`.

### 7.1 Vehicles

**Purpose.** Pillar 3: cars feel like cars. Every car in the game uses this one chassis: the player's, traffic and police.

**Chassis.**
- **Body.** One unanchored, invisible root part (the chassis box) carries all the mass. Set its density so mass matches the spec. Visual parts (body mesh, glass, lights, interior) are welded to it with `Massless = true` and `CanCollide = false`, except one simplified collision hull.
- **Wheels.** Four wheel mount points are attachments on the chassis. Wheels are visual only. Each physics step, each wheel casts a ray down from its mount (length = suspension rest length + wheel radius) using `workspace:Raycast` with the car excluded.
- **Suspension.** When a ray hits, compression `x` gives a spring-damper force along the hit normal: `F = k·x + c·(dx/dt)`, applied at the mount with `ApplyImpulseAtPosition(F·dt, mountPosition)`. The visual wheel sits at the hit point plus the radius.
- **Tires.**
  - Split the contact patch velocity into forward and sideways parts.
  - Sideways force pushes against sideways slip, following a grip curve that peaks at a slip angle of about 8° and falls to 70% past 20°. That's what produces controllable drifts.
  - Forward force is engine force or brake force.
  - Both are clamped together by a friction circle: total ≤ load × grip coefficient.
  - The handbrake multiplies rear grip by 0.35.
- **Engine and gearbox.** A torque curve (a table of RPM → torque), 5 or 6 gears with a final drive, and an automatic gearbox (shift up at 6,200 RPM, down at 2,800). Reverse engages after holding brake at a standstill for 0.3 s. Top speed is also capped per car spec.
- **Aerodynamics.** Downforce = 0.0004 × speed² (tunable per car). Drag = 0.0012 × speed².
- **Code split.** All of the above is pure math in `src/shared/Logic/VehicleMath.luau` (unit-tested). `VehicleController` (the driver's client, classic mode) or the simulation binding (Server Authority) applies it each step. The server runs the same math for NPC cars.

**The starter car list (Phases 1–5):**

| Car | Class | Price | Rank | Top speed (mph) | Health | Role |
|---|---|---|---|---|---|---|
| Kaito Mino | Compact | free starter | 1 | 92 | 600 | Everyone's first car; also traffic |
| Brandt Arlo | Sedan | $9,000 | 2 | 110 | 800 | Also traffic |
| Halden Hauler | Pickup | $14,000 | 4 | 100 | 1,000 | Also traffic |
| Halden Brawler | Muscle | $28,000 | 6 | 130 | 900 | Loud, tail-happy |
| Brandt Kestrel | SUV | $35,000 | 8 | 115 | 1,200 | Tough getaway car |
| Kaito Raijin | Sports | $75,000 | 12 | 155 | 700 | Grippy, quick |
| Orsini Vespera | Super | $240,000 | 25 | 190 | 650 | Long-term goal |
| Halden Sentinel | Police cruiser | police only | — | 140 | 1,300 | Police and AI police |
| Verano Transit Bus, Box Van | Traffic only | — | — | 60 | 2,000 | Traffic variety |

**Damage.**
- **Collisions.** Damage per collision = max(0, relative speed in studs/s − 25) × (other mass ÷ own mass, clamped 0.5–2) × 1.2.
- **Bullets.** Each hit does 10.
- **Tires.** Each tire has 60 HP and can be shot. A flat tire gives 0.45× grip and a visual wobble.
- **Engine.** At ≤ 30% health the engine smokes. At 0 it dies (no throttle) and shows fire for 20 s. **Cars never explode and never hurt the people inside.**
- **Body panels.** Bumpers, hood and doors are separate meshes that fall off at damage thresholds. That's for hero cars in Phase 5; Phase 1 only needs smoke and the engine dying.
- **Repair.** At any garage for free, or with a $300 repair kit (10 s prompt, only at Heat 0).

**Ownership and spawning.**
- Each player has one active owned car. Spawning a new one despawns the old one.
- Spawn through the phone's Garage app. The car appears on the nearest road node within 150 studs that's out of other players' line of sight.
- 30 s cooldown. You can't spawn a car while at Heat ≥ 2.
- Owned cars are locked to the owner and their crew. **Players can't carjack other players' cars.** Only NPC cars can be carjacked.
- A stolen NPC car left alone despawns after 60 s out of every player's view.

**Feel extras.** Body roll and pitch come from the suspension for free. Speed-based camera field of view (70° → 85°). Camera shake on impacts (can be turned off in Settings). Skid marks and tire smoke above 12° of slip. Working headlights (auto on at night), brake lights, reverse lights and indicators. A rear-view key or button.

**Controls (bound through the Input Action System):**

| Action | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Throttle / brake & reverse | W / S | RT / LT | Right-side pedals |
| Steer | A / D | Left stick | Left thumb slider (default), tilt or buttons in Settings |
| Handbrake | Space | X / Square | Button above the pedals |
| Enter / exit | F | Y / Triangle | Context button |
| Look back | C | B / Circle | Button |
| Horn (siren for police) | H | Left stick press | Button |
| Camera | Mouse | Right stick | Drag on the right half |

### 7.2 The city simulation: roads, traffic lights and traffic

**The road graph.**
- In Studio, roads are marked with small invisible Parts tagged `RoadNode` through CollectionService, inside `Workspace.Map.RoadGraph`.
- Each node has these attributes:
  - `Id` (number, unique)
  - `Links` (string with comma-separated Ids of nodes you can drive to next, which also encodes one-way streets)
  - `SpeedLimit` (studs/s)
  - `Lanes` (number)
  - `Intersection` (string id, or empty)
- Sidewalks use the same scheme with the tag `WalkNode`, plus crosswalk nodes that point at their intersection.
- At startup, `TrafficService` builds the graph from these tags. `tools/ValidateRoadGraph` reports dangling links, unreachable nodes, sharp turns over 100° without an intersection, and nodes too close together. **The graph has to validate with 0 errors before any traffic code ships.**
- The client builds the same graph from the same tagged parts, which stream in as `Persistent`, so proxies and GPS can use it.

**Dimensions.** These are realistic at 1 stud = 0.28 m.

| Feature | Size |
|---|---|
| Lane width | 12 studs |
| Downtown streets | 2+2 lanes (48 studs), sidewalks 14 studs each |
| Residential streets | 1+1 lanes (24 studs), sidewalks 10 studs |
| Route 9 highway | 3+3 lanes (72 studs), shoulders 10 studs |
| Downtown block | 320 × 320 studs |

Speed limits are 48 studs/s (≈30 mph) in town, 72 (≈45 mph) on arterial roads and 104 (≈65 mph) on the highway.

**Traffic lights.** Each intersection runs one state machine: 20 s green, 3 s yellow, 2 s all-red, then the cross direction. Pedestrian signals follow it. The light models read the state from an attribute the server sets.

**Physical tier (close to players).**
- **What it is.** Real server-simulated cars using the chassis from 7.1, cap 30 per server, driven by an NPC driver AI:
  - It follows a path of road nodes and steers toward a point 1.5 s ahead on the path.
  - It keeps distance with the Intelligent Driver Model (IDM: desired gap 6 studs + 1.2 s headway).
  - A forward raycast feeds the IDM as the "car ahead" for anything in the lane: players, props, other cars.
  - It stops for red and yellow lights when it can stop comfortably.
  - It picks a random allowed link at each intersection.
- **Behaviors:**
  - Honks after being blocked for 3 s.
  - Pulls to the right edge and stops when a police car with its siren on is within 60 studs behind.
  - Panic-drives (+40% speed, ignores lights for 15 s) after gunfire within 80 studs.
  - Gets out and flees on foot when the car is badly damaged or the driver is carjacked.
- **Stuck rule.** A car below 1 stud/s for 20 s while not waiting at a light gets despawned when no player can see it, and the event is logged.

**Logical tier (further out, cheap).**
- **What it is.** Up to 150 cars exist only as data on the server: `{id, edge, progress, speed, modelIndex, color}`. They're advanced at 10 Hz with the same IDM and light rules, but no physics.
- **What clients see.** Each client gets updates for logical cars within 400 studs (section 6.4 packing). `TrafficRenderController` draws them as anchored, non-colliding proxy models, interpolated between updates.
- **Promotion.** When any player character or player car comes within 80 studs of a logical car (or 120 studs in the player car's direction of travel), the server turns it into a physical car. That spawns a real car at the same position, heading and speed, with the same model and color. The client hides the proxy once the physical car has streamed in with the matching `TrafficId` attribute.
- **Demotion.** A physical NPC car with no player within 150 studs for 5 s, undamaged and on its lane, becomes logical again.
- **When caps are hit:**
  - If the physical cap is full, promotion picks the cars closest to players and leaves the rest logical.
  - Traffic spawns and despawns only on a ring 250–450 studs from players, out of line of sight.
- **Density.** Downtown during the day aims for ≥ 12 moving cars visible within 250 studs of a player at an intersection. At night, 60% of the daytime density.

### 7.3 Pedestrians and carjacking

**Pedestrians.**
- **The pool.** At server start, build a pool of 40 R15 pedestrian models (the same as the cap) with `Players:CreateHumanoidModelFromDescription`, from 24 curated outfits of free Roblox catalog clothing and accessories in `Config/Pedestrians`. Some looks repeat. Reuse them so models aren't built at runtime.
- **Limits.** Turn off humanoid states pedestrians never use (climbing, swimming, seated) to save server time. Cap 40 per server and 8 around any one player, spawned 60–180 studs from players out of sight.
- **Walking.** They follow the walk graph, wait at crosswalks for the walk signal and sometimes stop at points of interest (benches, store fronts). There's no `PathfindingService` for ordinary walking. Use it only for fleeing.
- **Reactions:**
  - Gunfire within 80 studs: flee away from the source (50%) or crouch and cower (50%).
  - A car coming at them on the sidewalk faster than 30 studs/s within 20 studs: dive sideways.
  - Hit by a car or downed: ragdoll collapse (section 7.6), then get up and walk away after 12 s. They never die, and there's no blood.
- **Witnesses.** When a crime happens (section 7.4), every pedestrian, traffic driver and police officer within 60 studs with line of sight becomes a witness. After 4 s the witness "phones it in" and the Heat applies. If the criminal is out of every witness's line of sight before then, nothing gets reported. That rewards a clean escape, not more violence: knocking a witness down is itself a witnessed crime if anyone else sees it.

**Carjacking.**
- **When.** Any NPC car going under 8 studs/s (stopped at a light, in a jam, parked with a driver) can be carjacked. Moving faster than that, it can't. Block it or wait for a light.
- **How.** A `ProximityPrompt` on the driver door says "Carjack" (hold 0.5 s). It plays a 1.2 s pull-out animation, and the server re-checks speed and distance at the end. The NPC driver stumbles out and flees on foot. Carjacking is a crime: at least Heat 1 if witnessed.
- **Driver variety.** 10% of carjacked drivers chase you on foot for 5 s and shove. They do no damage, and it's there for flavor (Phase 5).
- **Parked cars.** Empty parked cars along streets can be broken into instead (hold 4 s), which is quiet: at least Heat 1 only if a witness sees it.

### 7.4 Heat and AI police

**Heat** runs from 0 to 5 per player, shown as a five-segment HEAT bar under the minimap. It flashes while police can see you and dims while you're out of sight.

**What raises Heat:**

| Crime (must be witnessed, except robberies) | Effect |
|---|---|
| Carjacking or breaking into a car | at least 1 |
| Aiming or firing a weapon near police | at least 1 |
| Firing a weapon in public | +1 (this source can't take you above 3) |
| Hitting a pedestrian with a car | at least 1 |
| Knocking down a civilian | +1 |
| Corner store robbery | at least 2 |
| Jewelry store robbery, armored truck | at least 3 |
| Bank robbery | at least 4 |
| Attacking a police officer (AI or player) | +1 (this source can't take you above 4) |
| Knocking down a police officer | +1 (this is the only way to reach 5) |
| Escaping jail | at least 1 |

**Losing Heat.** Get out of the line of sight of every police unit, AI and player. An evade timer of (8 + 6 × Heat level) seconds starts: 14 s at Heat 1, up to 38 s at Heat 5. Being seen again resets the timer. When it runs out, Heat goes to 0. While you're evading, the police search a circle around your last seen position (radius 150 + 100 × level studs), drawn on your minimap. Tagged "Hideout" areas (parking garages, tunnels) make the evade timer run twice as fast.

**AI police response:**

| Heat | Response |
|---|---|
| 1 | The nearest patrol car (1) comes to investigate. They try to bust you, but don't shoot. |
| 2 | 2 cars, chasing aggressively. Still no shooting. |
| 3 | 3 cars. PIT maneuvers (ramming your rear corner). A roadblock appears ahead of you on your predicted route every 60 s. They shoot at your tires while you drive and at you when you're on foot (30% accuracy, 10 damage). |
| 4 | 4 cars plus the helicopter. It hovers above you, shines a spotlight and reveals your position to all police every 2 s. It's not physical and can't be shot down at launch. |
| 5 | 4 cars, 1 armored SWAT van and spike strips placed ahead of you. Spikes pop all tires they touch. |

- **Sharing police between suspects.** The global cap is 12 AI police cars. When several players are wanted, cars go to the highest Heat first.
- **AI filling in for players.** Each player cop within 500 studs of a suspect reduces that suspect's AI cars by one, with a minimum of 1 AI car at Heat ≥ 2. Players replace AI; they don't stack with it.
- **How AI police drive.** It's the same chassis and driver code as traffic, with chase steering:
  - Aim at where the suspect will be 1 s from now.
  - At over 150 studs away, follow road-graph pathfinding to the suspect.
  - When close, steer straight at them.
- **Spawning.** Police spawn out of sight at 300–500 studs and drive in. They're never conjured on top of you.
- **AI busts:**
  - **On foot:** you're within 6 studs of an AI officer for 2.5 s without attacking.
  - **In a car:** your car is below 3 studs/s for 3 s with an AI police car within 12 studs. The officer gets out to arrest you.
  - **Downed by police:** being downed by police while you have Heat is also a bust.
  - A bust sends you to jail (section 7.5).

### 7.5 Player police, arrests and jail

**Joining the police.** Walk into a police station or use the phone's Team app. You need rank ≥ 5 and no active cop ban. There's a team cap: police ≤ ceil(players × 0.35). Switching teams clears your Heat only if it's 0; you can't switch to escape a chase.

**Police kit:**
- **Stun gun:** stuns for 3 s, 25-stud range, 6 s cooldown.
- **P9 pistol.**
- **R12 shotgun:** unlocks at rank 10, the same as in the gun shop.
- **Cuffs:** a 1 s hold on a stunned or downed suspect, or on a suspect in a stopped car.
- **Spike strip:** one every 90 s.
- **Siren and lights** on the Halden Sentinel.

**Police information.** Wanted players at Heat ≥ 2 show on every cop's minimap. Heat 1 suspects show only within 300 studs.

**Arrests and pay:**
- **Bounty:** a player arrest pays the cop 50% of the suspect's bag plus $250 × the suspect's Heat level. The rest of the bag is confiscated.
- **On-duty pay:** $100 per minute, but only while at least one player on the server is wanted. That stops people farming pay while AFK.
- **Recovered bags:** a cop who picks up a dropped bag (section 7.8) gets 25% of it as a recovery bonus.

**Police rules.** Stunning, shooting or cuffing a player with no Heat, or knocking down a civilian, is a strike: −$500. Three strikes within 10 minutes switches you to the criminal team and bans you from police for 15 minutes (`copBanUntil`).

**Jail (Verano County Lockup).**
- **Sentence.** Busted players spawn in a cell. Sentence = 30 s + 15 s × their Heat at arrest, so 105 s at most. They can wait it out or try the escape.
- **The escape.** One route at launch:
  1. Pry open the vent in the cell (hold 6 s).
  2. Crawl to the laundry room.
  3. Cross the yard while a searchlight sweeps it. Being caught in the light sends you back to the cell and adds 20 s.
  4. Climb the wall at the far corner.

  A successful escape gives at least Heat 1, and a re-arrest pays the cop double.
- **Keep it short.** Jail is a short timeout and a mini-game, not a punishment that makes people quit.

### 7.6 Weapons, combat and the downed state

**Weapons (starting values):**

| Weapon | Damage | Fire mode / rate | Magazine | Range (studs) | Price | Rank |
|---|---|---|---|---|---|---|
| P9 Pistol | 18 | Semi, max 300 rpm | 12 | 250 | starter | 1 |
| MX SMG | 12 | Auto, 750 rpm | 30 | 180 | $6,000 | 5 |
| R12 Shotgun | 8 × 8 pellets | Pump, 70 rpm | 6 | 80 | $9,000 | 10 |
| K7 Rifle | 22 | Auto, 600 rpm | 30 | 400 | $22,000 | 20 |
| Stun gun (police) | stun 3 s | 1 shot per 6 s | 1 | 25 | police kit | 5 |

**Damage rules.**
- **Health.** Players have 100 health, and headshots do 1.5×. Armor vests ($800 at the gun shop) absorb the first 50 damage.
- **Healing.** Health regenerates to 50 after 8 s without taking damage.
- **Ammo.** It's cheap ($2 per round) and bought at gun shops.

**Shooting.**
- **On the client.** Raycast hit detection for instant feedback: muzzle flash, tracer and hit marker. The client sends the shot to the server.
- **On the server.** Validates it (section 6.9) and applies damage.
- **From vehicles.** Drivers can't shoot. Passengers can, from Phase 4.

**Aiming.** Over-the-shoulder camera when aiming. On touch there's soft aim assist (a 6° snap toward targets within range), and on gamepad there's slowdown near targets. Mouse users get no assist.

**The downed state.**
- **What happens.** At 0 health the character doesn't die. The server switches on pre-built ragdoll constraints (`BallSocketConstraint`s that replace the `Motor6D`s), and the character collapses.
- **Afterward.** After 12 s, the player respawns:
  - **Downed by police with Heat:** taken to jail.
  - **Everyone else:** respawns at the nearest hospital (St. Inés Medical Center), and pays a $250 fee from banked cash (it can't take them below $0).
- **The bag.** It drops (section 7.8).
- **Spawn protection.** You can't be damaged for 20 s after respawning, or until you fire a weapon.

### 7.7 Robberies

**The framework.** Every robbery is a definition in `Config/Robberies` plus a map model whose interactive parts are tagged and carry attributes. `RobberyService` runs one shared state machine for all of them:

```
CLOSED ──(open timer)──► OPEN ──(first robber triggers a step)──► IN_PROGRESS
   ▲                                                                   │
   └────────────(cooldown timer)──── COOLDOWN ◄──(all robbers left / time limit)
```

- **Announcements.** When a robbery opens, it's broadcast to everyone through a notification and the phone's Jobs app. That's where cops and robbers both find out where the action is.
- **What a step needs.** Every step is a `ProximityPrompt` with a hold time. The server checks team (criminal), state, distance and robbery-volume presence for the whole hold.
- **Payouts.** They go into the robber's **bag**, never into banked cash.
- **Crews.** Crew members inside the robbery volume split each payout evenly.

**Robberies at launch:**

| Robbery | Location | Players | Opens | Heat | Payout | Steps |
|---|---|---|---|---|---|---|
| **Corner stores** (×4: Sunny Mart ×2, Bayline Gas ×2) | Eastside, Harborside, Hillcrest | 1+ | Always; 4 min cooldown per store | ≥2 | $600–$1,100 | Hold "Rob register" for 6 s. Then 3 cash grabs of 2 s each. The alarm triggers on the first step. |
| **Marisol Jewelers** | Downtown | 1–4 | Every 12 min; stays open 8 min | ≥3 | $500 per case (16 cases) + $3,000 safe | Front: smash the glass (1 s). Back door: lockpick (8 s), which delays the alarm 20 s. Smash cases (1.5 s each). The back room has a rotating laser grid: touching it triggers the alarm and does 10 damage. Safe: hold 10 s. |
| **First Verano Bank** | Downtown | 2–4 recommended | Every 20 min | ≥4 | $1,000 per cash cart (20 carts) | 1) Hack the vault keypad: a timing mini-game, hit the moving marker in the zone 3 times (each miss adds 10 s). 2) Place the drill (2 s), which runs 60 s and pauses if no robber is within 40 studs; police are alerted when it starts. 3) Grab carts (2 s each). |
| **Armored truck** (Ironclad Security) | Drives a route through all districts | 1–4 | Spawns every 15 min | ≥3 | $4,000–$6,000 | Stop the truck (its health reaches 0, or it's boxed in for 5 s). Attach a breach tool to the rear doors (hold 8 s; it has a 10 s fuse with a loud bang and doors popping open, no explosion damage). Grab cash bags (4 × 2 s). |

Later robberies (section 10, Phase 7): the harbor container yard, a Hillcrest mansion, and multi-stage crew heists with setup missions.

### 7.8 The bag, safehouses and the economy

**The bag.**
- **What it is.** Robbery cash goes into a duffel bag that you can see on the character. The bag has a cash cap by tier:

  | Tier | Cap | Cost |
  |---|---|---|
  | Tier 1 | $4,000 | default |
  | Tier 2 | $10,000 | $20,000 |
  | Tier 3 | $20,000 | $75,000 |

  Payouts over the cap are lost, so "the bag is full" is a real moment.
- **Banking.** Walk into any safehouse while at **Heat ≤ 1**. The cash moves to `cash`, and you get XP.
- **Losing it:**
  - **Busted:** the bag is confiscated (section 7.5).
  - **Downed by a non-cop:** the bag drops as a pickup for 60 s. Any criminal can grab it (up to their cap), and a cop who grabs it recovers it for a 25% bonus.
  - **Leaving the server:** the bag is lost.

**Safehouses.** Three at launch: Harborside, Eastside, Hillcrest. **None in Downtown**, so you always have to drive out with the loot. A safehouse is also a spawn point and has a garage door for spawning owned cars.

**Other money sources:**
- **Dockside Salvage (chop shop):** sell a stolen NPC car for $300–$1,500 depending on class and damage. One sale per 8 minutes per player.
- **Street races:** from Phase 5.
- **Police:** bounties and duty pay.

**Money sinks:** cars, upgrades, weapons, ammo, armor, bag tiers, garage slots, apartments, repair kits, hospital fees, cosmetics.

**Balance targets (check with analytics after Phase 4):**
- A new player banks $8,000–$12,000 in their first hour, which is enough for the Brandt Arlo.
- A mid-game crew running banks and jewelry stores earns about $40,000 per person per hour.
- The Orsini Vespera ($240,000) takes about 6–8 hours of active play.
- Total sinks should absorb 70–90% of total income across the player base, measured weekly. If cash piles up, add sinks (cosmetics, property), never price hikes on existing items.

**Starting state for a new player:** $2,500 banked, a Kaito Mino, a P9 pistol with 48 rounds, a Tier 1 bag.

### 7.9 Progression, garages and customization

- **Rank.** XP to reach the next rank = 250 + 50 × current rank, capped at rank 100 for launch. That fits the time targets in 7.8:

  | Rank | Total XP | Play time | Unlocks |
  |---|---|---|---|
  | 5 | ≈1,500 | ≈1 hour | The police team |
  | 10 | ≈4,500 | ≈2 hours | |
  | 20 | ≈14,250 | ≈5 hours | |
  | 25 | ≈21,000 | ≈7 hours | The Orsini Vespera |
  | 100 | ≈270,000 | long tail | |

  Those times assume about 1,500 XP an hour early on and about 3,500 an hour for a mid-game crew.
- **XP sources:**

  | Source | XP |
  |---|---|
  | Corner store | 100 |
  | Jewelry store | 300 |
  | Armored truck | 300 |
  | Bank | 600 |
  | Evading Heat | 50 × level |
  | Arrest (cop) | 150 × Heat |
  | Race win | 200 |

  Rank gates cars, weapons and the police team (tables above).
- **Garages.** Each player starts with 4 slots. A Downtown apartment ($50,000) adds a spawn point and 6 slots.
- **Customization (Phase 5).** At Prism Wraps (a paint and wheels shop) and the tuning garage:
  - **Looks:** paint (12 base colors free, metallic and pearl $500–$2,000), wheels (8 styles), window tint, underglow.
  - **Performance:** 4 upgrade categories (engine +5/10/15% torque, brakes, tires +4/8/12% grip, armor +15/30/45% health), 3 levels each. They cost 10%, 20% and 35% of the car's price per level.
  - **Rule:** performance upgrades are cash-only, never Robux.

### 7.10 The phone and the HUD

**The HUD:**
- **Top-left:** banked cash; under it, the bag amount in orange while you carry one.
- **Top-right:** a rounded-square minimap (220 px on desktop, 140 px on phones), with the HEAT bar below it.
- **Bottom-center while driving:** speed in mph, gear and a car-damage bar.
- **Top-center:** notifications as short toasts. A robbery status banner shows during robberies.
- **Bottom-right on touch:** context buttons.

**The minimap.**
- **Map image.** The background is a pre-rendered top-down picture of the map. `tools/CaptureMinimap` takes orthographic top-down captures, district by district. Your partner uploads them as 1024 × 1024 tiles (4 × 4 tiles cover the map at about 2 studs per pixel).
- **Blips:** you, crew, your car, open robberies, safehouses, shops and police (for cops, or for criminals within 150 studs). The evade search circle shows while you're evading.
- **GPS.** A route line follows the road graph (A* in `Logic/RoadGraph`).

**The phone.** Open it with P, the gamepad's D-pad up, or the phone button on touch. Its apps:
- **Garage:** spawn an owned car.
- **Map:** full screen, set a waypoint.
- **Jobs:** robbery status and timers, and races.
- **Crew:** invite, leave.
- **Team:** criminal or police.
- **Shop:** cosmetics and passes.
- **Settings:** steering mode, camera shake, volumes, graphics hints.

It has its own visual identity, not a copy of any game's phone.

### 7.11 Audio

- **Engines.** Each car has two loops (low and high RPM), crossfaded and pitch-shifted by RPM. They're louder under load and pop on gear shifts.
- **Other car sounds:** tire squeal scales with slip; collision sounds are picked by impact strength; sirens have two tones plus a horn burst.
- **The city:** distant traffic, birds by day, crickets at night, police scanner chatter while you're wanted.
- **The radio.** Three stations at launch, built only from Roblox's licensed music library: an instrumental hip-hop station, a synthwave station and a Latin station. Each car remembers its station, and it plays only inside the car.
- **The wanted soundtrack.** Music shifts to a tense track at Heat ≥ 3 and fades out 10 s after you evade.

### 7.12 Social: crews, passive mode and player-vs-player

- **Crews.** Up to 4 players, made through the phone's Crew app. Invite anyone in the server; friends can be brought in with `SocialService:PromptGameInvite`. Crew members:
  - split robbery payouts inside the volume
  - see each other on the minimap
  - can't hurt each other
  - can ride in each other's cars
- **Passive mode.** Criminals at Heat 0 can turn it on in the phone (30 s cooldown). While passive:
  - You can't aim or fire weapons, and other players can't damage you.
  - Car collisions do no damage to you.
  - Passive switches off automatically the moment you gain Heat or step into a robbery volume.
  - Cops can't use passive mode while on duty.
- **Fights between criminals.** Allowed only when both are non-passive. Knocking down another criminal pays nothing, which removes the reason to grief. You can still grab their dropped bag.
- **New-player protection.** Players under rank 3 start in passive mode by default.

### 7.13 Monetization (built in Phase 6)

**The rule** (section 3): Robux buys looks, convenience and private servers. Anything that changes a fight, a chase, a robbery or car performance costs in-game cash only.

| Item | Type | Starting price |
|---|---|---|
| Extra Garage (+6 slots) | Game pass | R$199 |
| VIP: chat tag, VIP paint set, VIP underglow colors | Game pass | R$399 |
| Siren Pack (cosmetic siren tones for police) | Game pass | R$99 |
| Car wraps, rims, horns, bag skins, emotes | Developer products, bought directly (never random) | R$25–R$149 |
| Private server | Paid private servers | R$100/month |
| "Verano Plus" subscription: a monthly exclusive wrap, a subscriber-only cosmetic variant of an existing car (same stats as the buyable version), +2 garage slots | Experience subscription | The lowest subscription price tier |
| Rewarded video ad: a free repair or a waived hospital fee | Rewarded ad (only where Roblox makes it available) | Free to the player |

- **Prices.** Turn on Managed Pricing after launch to test prices.
- **The DevEx bonus.** Before launch, check the eligibility criteria for the June 2026 rate on the Creator Hub. We use R15 already. Log the result in `DECISIONS.md`.

### 7.14 Onboarding (the first three minutes)

A skippable guided first session. Each step is logged as an onboarding funnel step in analytics:

1. Spawn at the Eastside bus stop. A 5 s camera pan over the skyline.
2. "Get a ride": a traffic car stops at the red light next to you, with a scripted guaranteed stop. Carjack it.
3. The GPS route to the Sunny Mart 400 studs away.
4. Rob the register.
5. Heat 2: escape. Tutorial police are 20% slower and don't use PIT maneuvers.
6. Evade the heat. The timer is explained on screen once.
7. Drive to the Eastside safehouse and bank the bag: +$1,000 and 200 XP.
8. The phone opens on its own: here's your free Kaito Mino in Garage, here's the Jobs app. "Banks and jewelry stores are better with a crew. Police unlock at rank 5."

The goal is ≥ 70% of new players reaching step 7 (measured in the funnel).

---

## 8. The world: Verano Bay

**Scale and layout.** The launch city is about 8,000 × 8,000 studs, centered on the origin (±4,000 studs). Terrain, water and the post-launch districts stay within ±5,000 studs on every axis. North is +Z. The Route 9 highway loops around the four launch districts and links them, so a getaway always has a fast road option.

| District | Where | Feel | Key locations |
|---|---|---|---|
| **Downtown** | Center | Glass towers, 6 × 6 blocks of busy 4-lane streets, plazas, a parking garage (Hideout), underground tunnel (Hideout) | First Verano Bank, Marisol Jewelers, the car dealership, Downtown apartment, Verano PD headquarters, St. Inés Medical Center |
| **Harborside** | South-west, on the water | Docks, cranes, container stacks, warehouses, rail yard | Dockside Salvage (chop shop), Harborside safehouse, a Sunny Mart, the future container-yard heist |
| **Eastside** | East | Low-rise neighborhoods, strip malls, a gas station, a basketball court, a bus terminal | Eastside safehouse (tutorial), Sunny Mart, Bayline Gas, Prism Wraps, the gun shop, the new-player spawn |
| **Hillcrest** | North, on terrain hills | Winding roads, mansions, a lookout point over the city, steep switchbacks for chases | Hillcrest safehouse, Bayline Gas, Verano County Lockup (on the edge of the hills) |

**When each district gets built:**

| Phase | What gets built |
|---|---|
| 2 | The Downtown graybox |
| 3 | The Eastside graybox and the stretch of Route 9 linking it to Downtown, with the Eastside safehouse, Sunny Mart, Bayline Gas and gun shop. Also the Lockup building as a graybox at its final spot on the Hillcrest edge, with a road to it. |
| 4 | The Harborside graybox, with its safehouse and Sunny Mart, and the Lockup escape route |
| 5 | The Hillcrest graybox with its safehouse and Bayline Gas, the rest of Route 9, Dockside Salvage in Harborside, and the Downtown art pass |

**After launch (Phase 7):** The Strip (a beach boardwalk on the south coast) and Dust Flats (desert outskirts with an airfield).

**Build method: graybox first, art second.**
1. **You generate the graybox** with `tools/GenerateGraybox.luau`, run through Studio MCP. It builds:
   - roads, sidewalks and intersections at the section 7.2 dimensions
   - block volumes with heights by district rules (Downtown 60–400 studs, others 20–60)
   - `RoadNode` and `WalkNode` parts with links
   - traffic light positions, spawn points, and the tagged locations of every gameplay site

   The graybox is **gameplay-accurate**: every system gets built and tested against it, so nothing waits for art.
2. **Your partner builds the hero locations** from your layout specs: bank, jewelry store, lockup, police HQ, safehouses, shops. Each spec gives room sizes, entrances, prompt positions as tagged parts, and sightlines.
3. **Your partner replaces the graybox block by block** with art: modular building kits, terrain, props. They start with Downtown, because the store-page screenshots come from there.
4. After each art pass, re-run `tools/ValidateRoadGraph` and the traffic soak test. Art must never break the gameplay layer.

**Lighting.** `Lighting.Technology = Future`, with Atmosphere, Bloom and ColorCorrection presets for day, dusk and night. `WorldService` drives the clock: 24 real minutes per day, 16 of daylight. Streetlights and building window lights switch on at dusk.

---

## 9. Assets

### 9.1 Who makes what

| Asset | Source |
|---|---|
| Buildings, street props | Licensed modular kits from the Creator Store (scanned, section 9.3), Cube 3D generation for filler props, partner-built hero interiors |
| Cars (hero) | Bought or commissioned from Roblox vehicle modelers with a commercial license and fictional badging. Get 2–3 quotes per car, and budget for 9 cars by Phase 5. Until then, use graybox car bodies with correct dimensions. |
| Characters | Players' own R15 avatars. A police uniform as layered clothing. Pedestrians from free Roblox catalog items. |
| Weapons | Licensed Creator Store models or commissioned, no real brand markings |
| UI art | Made in-house: an icon set and the phone theme. Your partner makes or commissions the logo. |
| Audio | Roblox's licensed library, plus licensed SFX packs |
| Minimap tiles | `tools/CaptureMinimap` → partner uploads them |

### 9.2 The import checklist

For every model before it enters the place:
1. Run the asset scanner.
2. Check the license or distribution terms.
3. Check triangle and texture budgets (section 6.8).
4. Reset its pivot and scale to the real-world size in the table in 7.2.
5. Remove any brand logos.
6. Put it in the right `Assets` folder with a clear name.

### 9.3 The asset scanner

`tools/ScanAsset.luau` lists every Script, LocalScript and ModuleScript inside a selected model. It also searches their source for `require(<number>)`, `getfenv`, `setfenv`, `loadstring`, `HttpService` and long encoded strings. **Default action: delete every script inside imported art.** Art doesn't need code. Free models with hidden backdoor scripts are a common way Roblox games get hijacked.

---

## 10. Roadmap

Eight phases. Each one ends with something playable and a pass/fail acceptance list. **Phase 3 is the first-playable milestone**: one district where the full steal-rob-escape-bank loop works. Each phase starts with its own detailed plan (section 1.4), and each ends with a playtest file and an updated `STATE.md`.

### Phase 0: Foundation

**Deliverables:**
1. A private GitHub repository `verano-bay`, laid out as in 6.2, with tools pinned through Rokit and the CI workflow running StyLua, Selene and Lune.
2. Both bootstrap scripts, the service and controller lifecycle, the `Net` module with schema validation and rate limits, and a typed `Signal`.
3. `DataService` with ProfileStore, schema v1, a migration runner, and the tested receipt-history logic that Phase 6's purchase handling will use.
4. Lune tests for `Net` validation and the migration runner.
5. The Server Authority spike (6.5), decided and logged.
6. `docs/STATE.md`, `docs/DECISIONS.md` and this file saved as `docs/GAME_PROMPT.md`.

**Partner tasks:**
- Install Roblox Studio and the Rojo plugin.
- Enable "Studio as MCP server".
- Install Claude Code on the same computer.
- Publish the "Verano Bay (Dev)" place to your own Roblox account, since DataStores need a published place, and turn on "Enable Studio Access to API Services".
- Confirm the package versions you look up.

**Acceptance:**
- [ ] CI is green on `main`.
- [ ] In Studio: join, see banked cash in a debug label, use a debug command to add $100, leave, rejoin, and the value has persisted.
- [ ] Sending a malformed message to the test remote gets it rejected and logged.
- [ ] The spike's numbers and decision are written in `DECISIONS.md`.

### Phase 1: Cars that feel right

**Deliverables:**
- `VehicleMath` (unit-tested), `VehicleService` and `VehicleController`.
- The Input Action System contexts OnFoot and Driving, with keyboard, gamepad and touch bindings.
- The chase camera.
- Engine and tire audio.
- Damage up to smoke and the engine dying.
- Three cars (Kaito Mino, Halden Brawler, Halden Sentinel) using graybox bodies at correct dimensions.
- A test track area: an oval, a slalom, a jump, a hill, and one city-grid block with curbs.
- `tools/OvalDriver`: a test-only script that drives server cars around waypoints on the oval with simple steering. The real traffic AI comes in Phase 2.

**Acceptance:**
- [ ] Your partner drives each car with keyboard, gamepad and touch (a real phone on the published Dev place) and rates feel ≥ 4/5, or the feedback is logged and fixed.
- [ ] Two clients collide head-on at 150 ms simulated lag, and neither car jumps more than 4 studs.
- [ ] 20 server-driven cars circling the oval keep the server heartbeat at a median of ≥ 55 Hz.
- [ ] Lune tests cover the suspension force, the tire grip curve and friction circle, and gear-shift logic.
- [ ] The speedometer reads within 2% of the true speed (measured over a timed straight).

### Phase 2: The first neighborhood

**2a: graybox and the physical tier.**
- Generate the Downtown graybox.
- Road and walk graphs, plus the validator.
- Traffic lights.
- `TrafficService` (physical tier), `PedestrianService` and carjacking.
- `tools/LoadTest` mode, which simulates 30 player positions for server-cost tests.
- Specs and graybox bodies for the traffic cars: Brandt Arlo, Halden Hauler, Verano Transit Bus and Box Van. They're traffic-only until Phase 4.

**2b: the logical tier.**
- Logical traffic, client proxies, promotion and demotion.

**Acceptance:**
- [ ] `ValidateRoadGraph` reports 0 errors.
- [ ] A 30-minute traffic soak has no permanent gridlock, and fewer than 5 stuck-car despawns are logged.
- [ ] Carjacking works 10 out of 10 times on stopped traffic; the driver flees; a witness event is logged (Heat can still be stubbed).
- [ ] Pedestrians walk, wait at crosswalks and react to a debug gunshot (flee or cower).
- [ ] From a Downtown intersection by day, at least 12 moving cars are visible within 250 studs.
- [ ] Promotion is seamless: no proxy and physical car visible at the same time, and no pop greater than 2 studs (recorded on video by your partner).
- [ ] In load-test mode, the server heartbeat holds a median of ≥ 55 Hz.

### Phase 3: Crime, Heat and cops (FIRST PLAYABLE)

**Deliverables:**
- `HeatService`, with witnesses.
- `PoliceAIService` with the full response table in 7.4, including roadblocks, the helicopter and spike strips.
- `WeaponService` and `WeaponController`: P9, MX, R12 and K7 (the stun gun can wait until Phase 4). Ragdoll downed state, hospital respawn.
- `ArrestService` (AI busts) and a timer-only jail in the graybox Lockup.
- `ProgressionService`: rank, XP and unlock checks. The gun shop's rank gates work from here on.
- The Eastside corner stores (Sunny Mart and Bayline Gas), the bag, the Eastside safehouse, the gun shop.
- The HUD: cash, bag, HEAT bar, minimap v1 with blips, notifications.
- The Eastside graybox, the Route 9 stretch linking it to Downtown, and the Lockup graybox (section 8).
- The Jest-Lua suite running through Open Cloud in CI, including the evil-client test.

**Acceptance (a scripted playtest your partner runs):**
- [ ] Carjack a car, drive to a corner store, rob it, hit Heat 2, evade, bank the bag at a safehouse. The cash in your save went up by exactly the bag amount.
- [ ] The same run, but get busted on purpose: the bag is gone and you're in jail for 60 s (30 + 15 × 2).
- [ ] Heat 3 produces roadblocks, Heat 4 the helicopter, Heat 5 spike strips (reach them with debug commands).
- [ ] Firing at a pedestrian with a witness nearby raises Heat after 4 s; leaving their line of sight first prevents it.
- [ ] The evil-client test passes: every bad remote is rejected and no state changes.
- [ ] The phone frame rate target is met in Downtown at peak traffic.

### Phase 4: Cops and robbers

**Deliverables:**
- `TeamService` with the cap, requirements and strike system.
- The police kit: stun gun, cuffs, spike strips, sirens.
- Player arrests and bounties, AI filling in for player cops.
- The jail escape route.
- Passive mode and crews.
- Marisol Jewelers and First Verano Bank.
- The car dealership in Downtown, selling the Brandt Arlo, Halden Hauler, Halden Brawler and Brandt Kestrel (graybox bodies are fine for now). With the free Kaito Mino and the police-only Halden Sentinel, that's the first 6 cars. Bag tiers too.
- The Harborside graybox, with its safehouse and Sunny Mart (section 8).
- Economy config v1 and analytics events for every economy source and sink.

**Acceptance:**
- [ ] A 45-minute playtest with at least 4 real people (your partner plus testers from a public test server or a call for testers): at least 2 bank runs and 2 jewelry runs happen, with at least one player cop at all times. Feedback goes in `docs/playtests/`.
- [ ] A player arrest pays the exact bounty formula (an engine test plus a live check).
- [ ] The team cap is enforced with fake players in an engine test.
- [ ] Passive players can't deal or take damage. Gaining Heat ends passive immediately.
- [ ] The jail escape works, and failing it adds 20 s.
- [ ] Load test with 30 simulated players, 12 AI police chasing and full traffic: median heartbeat ≥ 55 Hz. If not, cut traffic caps before cutting features, and log the new caps.

### Phase 5: Depth and the rest of the city

**Deliverables:**
- Rank and XP numbers re-tuned from the Phase 4 analytics. The rank system itself arrives in Phase 3.
- The Downtown apartment and garages.
- Prism Wraps and the tuning garage (paint, wheels, 4 upgrade categories).
- The armored truck robbery.
- Dockside Salvage.
- Street races: 3 routes, 2–8 players, checkpoints, a house-paid prize, no wagers.
- The Kaito Raijin and Orsini Vespera, plus real models replacing every graybox car body (the art bar is in section 4).
- The Hillcrest graybox with its safehouse and Bayline Gas, the rest of Route 9, and the Downtown art pass (section 8).
- Radio, the day/night cycle with headlights and streetlights.
- NPC flavor: pulling over for sirens, honking, panic driving, drivers who fight back.

**Acceptance:**
- [ ] All 4 districts are drivable and connected by Route 9, and the validator is clean.
- [ ] Every car is in the dealership, priced from config, and drives within its spec top speed ±3%.
- [ ] A new player's first hour (measured in a playtest) lands inside the $8,000–$12,000 target.
- [ ] The race finish order is correct in a 4-player test, including a photo finish within 0.1 s.

### Phase 6: Launch preparation

**Deliverables:**
- The onboarding flow (7.14) with funnel events.
- Monetization (7.13): passes, products, private servers, the subscription, receipts tested with Roblox's test purchases.
- The Maturity & Compliance Questionnaire filled in, aiming for Moderate.
- Checking DevEx bonus eligibility.
- The settings menu.
- A low-end phone test run. Fix whatever misses the budgets, by cutting density or detail rather than features.
- A security review of every remote and service.
- An analytics dashboard: funnel, retention, economy sources and sinks, robbery completion rates.
- The store page: final name, icon, 5 thumbnails, description, trailer clip.
- A closed test with 10–20 outside players over private servers, for at least 2 weekends.

**Acceptance:**
- [ ] ≥ 70% of closed-test new players reach onboarding step 7.
- [ ] Zero data-loss reports in the closed test. ProfileStore session-lock warnings are reviewed.
- [ ] Every purchase is granted exactly once, including when the player rejoins mid-purchase.
- [ ] Phone budgets are met in all 4 districts.
- [ ] Your partner signs off on the final checklist, then the game goes public.

**Proposed launch success measures (your partner may change them):** day-1 retention ≥ 25%, average session ≥ 15 minutes, ≥ 40% of sessions include a completed robbery or arrest.

### Phase 7: Live operations (after launch)

- An update every 2 weeks.
- Bigger content in roughly this order:
  - multi-stage crew heists with setup missions (the harbor container yard first)
  - the Hillcrest mansion robbery
  - motorcycles
  - a police helicopter for players
  - The Strip and Dust Flats
  - weekend events (double payouts on one robbery)
  - seasonal cosmetics
  - leaderboards
- Every content idea goes through the pillar test (2.2) and gets its own plan.

---

## 11. Risks and how we handle them

| Risk | What we do about it |
|---|---|
| **Scope.** The genre is huge and the team is two. | Phases end in something playable. Phase 3 is the first real game. Anything not in a phase plan doesn't get built. The cut list in 12 is cut first. |
| **Art quality** with no 3D modeler | Graybox-first means art never blocks systems. Budget for commissioned cars. Use licensed kits and Cube 3D for filler. Spend the art budget on Downtown first. |
| **Exploiters** | Server authority on everything that has value, validation on every remote, the evil-client test in CI, strikes and bans, the Server Authority spike. |
| **Traffic and police cost on the server** | Two-tier traffic, hard caps in config, load-test mode from Phase 2, and caps get cut before features. |
| **Phone performance** | Budgets from Phase 1, testing on a real phone every phase, streaming, triangle limits on import. |
| **Car netcode feel** | The Phase 0 spike and the lag tests in Phase 1. |
| **Platform policy changes** (labels, monetization, DevEx) | Re-check the Creator Hub at the start of Phase 6. Record the date checked in `DECISIONS.md`. |
| **Copyright or trademark takedown** | Section 2.4 applies to every asset and name; the import checklist removes logos. |
| **The AI writing code against made-up APIs** | The "never invent an API" rule, tests, and running in Studio through MCP before calling anything done. |
| **Data loss** | ProfileStore session locks, only `EconomyService` changes money, migrations with tests, no manual DataStore edits. |
| **Partner time and burnout** | Sessions sized to one sitting, playtest checklists kept short, an early first playable so it gets fun to work on fast. |

---

## 12. Open items, decided later on purpose

| Item | Decide by | Default if no decision |
|---|---|---|
| Final game name | Phase 6, before the store page | Verano Bay |
| HEAT bar and phone visual style | Start of Phase 3 | Clean flat style, orange accent |
| Server size (30 or 40) | End of the Phase 4 load test | 30 |
| Voice chat on or off | Phase 6 | Off |
| Art budget in real money | Start of Phase 5 | Zero: licensed Creator Store models (section 4) |
| Target dates for the closed test and launch | Whenever your partner wants them | None; phases are ordered, not dated |
| Whether driver drive-by shooting is allowed | After the Phase 4 playtests | Not allowed |
| Map expansion order after launch | Phase 7 | The Strip, then Dust Flats |
| **Cut list** (first to go if a phase slips) | — | Drivers who fight back, body panel damage, the third radio station, underglow, the jail escape (it becomes timer-only), the armored truck |

---

## Appendix A: Config examples

```lua
-- src/shared/Config/Vehicles.luau
export type VehicleSpec = {
	id: string,
	displayName: string,
	class: "Compact" | "Sedan" | "Pickup" | "Muscle" | "SUV" | "Sports" | "Super" | "Police" | "Traffic",
	price: number,              -- 0 = not sold
	rank: number,
	mass: number,               -- Roblox mass units; chassis density is set to reach this
	torqueCurve: { { rpm: number, torque: number } },
	redline: number,
	gearRatios: { number },
	finalDrive: number,
	topSpeed: number,           -- studs/s (mph = studs/s × 0.626)
	suspension: { restLength: number, stiffness: number, damping: number },
	grip: { front: number, rear: number, handbrakeRear: number },
	health: number,
	asset: string,              -- name under ReplicatedStorage.Assets.Vehicles
}

-- src/shared/Config/Heat.luau
return {
	evadeBaseSeconds = 8,
	evadePerLevelSeconds = 6,
	witnessRadius = 60,
	witnessReportDelay = 4,
	searchRadiusBase = 150,
	searchRadiusPerLevel = 100,
	hideoutEvadeMultiplier = 2,
	crimes = {
		Carjack           = { atLeast = 1 },
		FireWeaponPublic  = { add = 1, cap = 3 },
		HitPedestrian     = { atLeast = 1 },
		DownCivilian      = { add = 1 },
		RobCornerStore    = { atLeast = 2 },
		RobJewelry        = { atLeast = 3 },
		RobArmoredTruck   = { atLeast = 3 },
		RobBank           = { atLeast = 4 },
		AttackPolice      = { add = 1, cap = 4 },
		DownPolice        = { add = 1 },     -- the only crime that can reach 5
		EscapeJail        = { atLeast = 1 },
	},
}
```

## Appendix B: The starting remotes

| Remote | Direction | Arguments | Notes |
|---|---|---|---|
| `RequestSpawnCar` | client → server | carGuid: string | Checks ownership, Heat < 2, cooldown |
| `Carjack` | client → server | vehicle: Instance | Checks NPC car, speed < 8, distance ≤ 10 |
| `ExitVehicle` | client → server | — | |
| `FireWeapon` | client → server | weaponId, origin: Vector3, direction: Vector3, hit: Instance?, hitPos: Vector3?, clientTime: number | Validated per 6.9 |
| `Reload` | client → server | weaponId | |
| `SetTeam` | client → server | team: "Criminal" \| "Police" | Checks cap, rank, Heat 0, cop ban |
| `SetPassive` | client → server | on: boolean | Checks Heat 0, cooldown |
| `CrewInvite` / `CrewRespond` | client → server | player / accept: boolean | |
| `ShopBuy` | client → server | itemId: string | Price from config, never from the client |
| `HeatChanged` | server → client | level, seen: boolean, searchCenter: Vector3?, searchRadius: number? | |
| `Notify` | server → client | kind, text | |
| `TrafficSnapshot` | server → client (unreliable) | buffer | 7 bytes per car (6.4) |
| `RobberyStatus` | server → all clients | robberyId, state, timeLeft | |

## Appendix C: Glossary

- **Stud:** Roblox's distance unit, 0.28 m.
- **Luau:** Roblox's typed version of Lua.
- **Rojo:** a tool that syncs code files on disk into Studio.
- **Network ownership:** which machine simulates a physics object. Classic Roblox gives it to the nearest player.
- **Server Authority:** Roblox's newer model where the server simulates everything and clients predict.
- **Heartbeat:** the server's frame rate.
- **StreamingEnabled:** clients only load the part of the map near them.
- **ProximityPrompt:** Roblox's built-in "hold E to interact" object.
- **Remote:** a message channel between client and server.
- **Graybox:** untextured blocks at final gameplay dimensions.
- **IDM:** the Intelligent Driver Model, a standard formula for keeping a following distance in traffic.
- **PIT maneuver:** a police tactic of nudging a car's rear corner to spin it out.
- **DevEx:** Roblox's program for turning earned Robux into real money.

## Appendix D: Agent skills to install (on the computer you develop on)

These skill packs were found on skills.sh on 18 Dec 2026. Their source repositories couldn't be inspected when this was written, so skim each skill's `SKILL.md` before installing it.

```bash
npx skills add gamedev-skills/awesome-gamedev-agent-skills@roblox-luau -g -y
```
```bash
npx skills add gamedev-skills/awesome-gamedev-agent-skills@roblox-networking -g -y
```
```bash
npx skills add gamedev-skills/awesome-gamedev-agent-skills@roblox-datastores -g -y
```
```bash
npx skills add gamedev-skills/awesome-gamedev-agent-skills@roblox-physics -g -y
```
```bash
npx skills add gamedev-skills/awesome-gamedev-agent-skills@roblox-ui -g -y
```
```bash
npx skills add tabooharmony/roblox-brain@roblox-npc-ai -g -y
```
```bash
npx skills add tabooharmony/roblox-brain@roblox-security -g -y
```
```bash
npx skills add tabooharmony/roblox-brain@roblox-performance -g -y
```

| Pack | Size | Installs |
|---|---|---|
| `gamedev-skills/awesome-gamedev-agent-skills` | 83 skills | 1.9M total; its Roblox skills about 21–25K each |
| `tabooharmony/roblox-brain` | 45 skills | 135K total |

The Superpowers process skills already installed are used like this:
- `writing-plans` for each phase plan
- `test-driven-development` for `src/shared/Logic`
- `systematic-debugging` for every bug
- `verification-before-completion` before anything is called done

## Appendix E: Sources checked on 18 December 2026

- Content maturity labels: https://create.roblox.com/docs/production/promotion/content-maturity
- Studio MCP server: https://create.roblox.com/docs/studio/mcp and https://devforum.roblox.com/t/studio-mcp-server-updates-and-external-llm-support-for-assistant/4415631
- Open Cloud Luau Execution: https://create.roblox.com/docs/cloud/reference/features/luau-execution
- Server Authority: https://create.roblox.com/docs/projects/server-authority and https://devforum.roblox.com/t/full-release-ship-fair-and-competitive-games-with-server-authority/4727993
- Input Action System: https://create.roblox.com/docs/input/input-action-system
- Script Sync: https://create.roblox.com/docs/scripting/sync
- Monetization: https://create.roblox.com/docs/get-started/monetization and https://create.roblox.com/docs/production/earning-on-roblox
- DevEx rate increase (June 2026): https://about.roblox.com/newsroom/2026/04/roblox-fuels-high-fidelity-games-over-18-players-increases-qualifying-devex-rate-42
- Cube 3D generation: https://devforum.roblox.com/t/beta-cube-3d-generation-tools-and-apis-for-creators/3558947
