# Decisions

Newest last. Each entry: date, decision, why.

## 2026-12-18 — Toolchain versions

Pinned in `rokit.toml`: Rojo 7.8.0, Wally 0.3.2, Selene 0.33.0, StyLua 2.7.0, Lune 0.11.2 (installed with Rokit 1.2.0). Wally package: `lm-loleris/profilestore@1.0.3` (server realm). These were the latest releases on 2026-12-18. Upgrade only on purpose, one tool at a time, with CI green before and after.

## 2026-12-18 — Ownership: personal account, no group

Verano Bay is a solo project. The experience and all assets are owned by the developer's personal Roblox account; there is no Roblox group. Revisit only if a second person joins or revenue splits are needed.

## 2026-12-18 — String requires only inside `src/shared/`

Modules under `src/shared/` load each other with relative string requires (`require("./X")`, `require("../Util/Signal")`) so the same files run in Roblox and in Lune, where the unit tests live. Server and client code keeps instance-path requires (`ReplicatedStorage.Shared...`). No `init.luau` and no `@self` aliases under `src/shared/`, because Lune and Roblox resolve those differently.

## 2026-12-18 — Server Authority vs classic physics (DRAFT: measurements pending)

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

**Decision:** pending.

## 2026-12-18 — Save store and keys

Player saves use ProfileStore (session-locked) in the DataStore `PlayerData`, keyed by `tostring(player.UserId)`, with schema v1. Renaming the store or changing the key format would orphan every save, so treat both as permanent; schema changes go through `MigrationSteps`. Studio uses the Dev experience's live store (not `ProfileStore.Mock`), so Studio tests touch real Dev-place saves, but never production ones, which will live in a separate experience.

## 2026-12-18 — Engine code gets simulation tests

`tests/sim/` runs the real `Net`, services and bootstraps in Lune against fake Roblox services and a fake ProfileStore that mirrors 1.0.3's documented behavior (`EndSession` fires `OnSessionEnd` straight away). CI runs them next to the unit tests. They catch logic regressions in engine code between Studio sessions. They don't replace the Studio checks, which stay the authority for real engine behavior.
