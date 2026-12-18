# Decisions

Newest last. Each entry: date, decision, why.

## 2026-12-18 — Toolchain versions

Pinned in `rokit.toml`: Rojo 7.8.0, Wally 0.3.2, Selene 0.33.0, StyLua 2.7.0, Lune 0.11.2 (installed with Rokit 1.2.0). Wally package: `lm-loleris/profilestore@1.0.3` (server realm). These were the latest releases on 2026-12-18. Upgrade only on purpose, one tool at a time, with CI green before and after.

## 2026-12-18 — Ownership: personal account, no group

Verano Bay is a solo project. The experience and all assets are owned by the developer's personal Roblox account; there is no Roblox group. Revisit only if a second person joins or revenue splits are needed.

## 2026-12-18 — String requires only inside `src/shared/`

Modules under `src/shared/` load each other with relative string requires (`require("./X")`, `require("../Util/Signal")`) so the same files run in Roblox and in Lune, where the unit tests live. Server and client code keeps instance-path requires (`ReplicatedStorage.Shared...`). No `init.luau` and no `@self` aliases under `src/shared/`, because Lune and Roblox resolve those differently.
