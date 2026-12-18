# Project state

Read this first at the start of every session. Update it at the end of every task.

## Phase

Phase 0, in progress. The code is done and reviewed; the Studio checks and sign-off are still to do.

## Last done

- **Complete:** Tasks 2, 3, 4, 5 and 8.
- **Code done, Studio check pending:** Tasks 6, 7 and 9.
- **Task 10:** Steps 1–4 are done (docs read, spike built in `spikes/server-authority/`). Steps 5–6 (the measured runs and the decision) are pending.
- **Task 11:** not started.
- **Tests:** 60 Lune unit tests (`lune run tests/unit/run`) and 22 simulation tests that run the real engine code against fake Roblox services and a fake ProfileStore (`lune run tests/sim/run`). CI runs both.
- **Whole-branch review:** done, and its fixes are in:
  - the Studio test hook is now an instance
  - the load path is guarded, and migration runs on a copy
  - session starts time out
  - Vector3/CFrame NaN and infinity are rejected
  - server-to-client remotes fired by a client are rejected
  - the client waits for `game.Loaded`
  - analytics can't break `Grant`
  - the spike records both cars in the head-on test

## Next step

A Studio session, in this order:

1. **Task 6 Step 6:** boot lines.
2. **Task 7 Step 6:** Ping round trip, bad type, flood.
3. **Task 9 Steps 5–8.** **Step 8's command has changed.** Studio's command bar gets its own copy of every module, so the plan's `require(...DataService):_endSessionForTest(...)` can't reach the live session. Run this instead:

   ```lua
   game.ServerScriptService.Server.DebugEndSession:Fire(game.Players:GetPlayers()[1])
   ```

4. **Task 10 Steps 5–6:** follow `spikes/server-authority/README.md`. In the head-on hit, record `maxJump` on both clients.
5. **Task 11:** sign-off, which needs CI green on `main`.

## Open bugs

No known bugs. These minor gaps from the review are deferred:

- Rejection warnings aren't throttled. An exploiter can make about 500 warn lines a second; `Net.rejected` still fires every time.
- The bootstraps print only the total boot time. Spec 6.3 asks for a time per module, and `Loader.run` already returns those.
- CI installs the latest Rokit, not the 1.2.0 noted in DECISIONS. The tools themselves are pinned.
- Spike: if your character respawns into a new car slot, the snap counter logs one false snap.

## Assumptions

- ASSUMPTION: Shared modules load each other with relative string requires (`./X`, `../X`). Roblox and Lune both support this.
- ASSUMPTION: `default.project.json` maps `Packages` as optional. Wally creates `Packages/` only once a shared package exists, and Phase 0 has none.
- ASSUMPTION: CI gives Rokit the workflow's GitHub token, so the GitHub API rate limit can't fail installs.
- ASSUMPTION: Phase 0 work lives on branch `phase-0`. `main` holds only an empty first commit; merge after the Studio checks.
- ASSUMPTION: Schema `maxLen` counts bytes, not characters.
- ASSUMPTION: The rate limiter uses `os.clock()`.
- ASSUMPTION: Net listens on every remote:
  - Client-to-server calls are rate-limited and schema-checked even when no handler is set (then dropped).
  - Server-to-client remotes fired by a client are rejected as `wrong direction`.
- ASSUMPTION: Net's misuse errors read `[Net] unknown remote / wrong direction / handler already set / not initialized: <name>`. `clientInit` also errors `[Net] remote missing: <name>`.
- ASSUMPTION: Services register remote handlers in `Init`, so handlers exist before any `Start` code runs.
- ASSUMPTION: `Types.luau` keeps spec 6.6's fields and comments exactly; StyLua decides the whitespace.
- ASSUMPTION: The save template's `version` comes from `Config/Data.schemaVersion`.
- ASSUMPTION: `Grant` logs an analytics economy event, as spec 6.6 asks, inside `pcall`. `reason` is the item SKU, so reasons stay a small fixed set.
- ASSUMPTION: `EconomyService` sets the `Cash` attribute on load, so every write to `Cash` happens in one service.
- ASSUMPTION: A session ending kicks the player only when the end is unexpected (stolen, or the test hook) and the server isn't shutting down.
- ASSUMPTION: Studio uses the Dev experience's live DataStore, not `ProfileStore.Mock`, because the restart check needs saves to persist.
- ASSUMPTION: Migration runs on a copy of the save. On success the copy replaces `profile.Data`.
  - A migration that throws, or a setup error, kicks with "We couldn't load your save" and ends the session with the save unchanged.
  - A missing step, or a save from newer code, kicks with "This server is out of date".
- ASSUMPTION: Starting a session gives up after `Config/Data.loadTimeoutSeconds` (120 s, ProfileStore's own default) and kicks with "We couldn't load your save". `Config/Data` has this fourth key, which the plan didn't list.
- ASSUMPTION: The client bootstrap waits for `game.Loaded` before its first require.
- ASSUMPTION: The Studio session-stolen hook is the `ServerScriptService.Server.DebugEndSession` BindableEvent, created only in Studio.
- ASSUMPTION: The debug panel is built inside `task.spawn` because it waits for `PlayerGui`. The button text comes from `Economy.debugGrant`.
- ASSUMPTION: Spike details:
  - chassis axes: X = 7.5 wide, Y = 5 tall, Z = 16 long, facing −Z
  - suspension damping uses the speed at the wheel mount, so it needs no saved state between steps
  - `k = 20000`, `c = 1500`, chosen with a 1-D drop simulation
  - the bound function touches only Simulation Access members
  - `maxJump` = the movement in one frame beyond speed × dt
- ASSUMPTION: The `tests/sim` simulations prove only the Roblox behavior they fake. Studio checks remain the authority.

## Partner tasks

Claude does all the setup it can reach. These need your accounts or your computer:

1. **Connect GitHub to Claude** at claude.ai/connect-github. Claude then creates the private repo `verano-bay` (you click one form) and pushes. Sign-off needs CI green on `main`.
2. **On your computer:**
   - install Roblox Studio and the Rojo plugin
   - install Claude Code
   - publish a Baseplate as **Verano Bay (Dev)** under your account
   - turn on Game Settings → Security → **Enable Studio Access to API Services**
   - in the Studio Assistant, turn on **Enable Studio as MCP server**, so Claude can run the Studio checks
3. **Confirm the package versions** listed in `docs/DECISIONS.md`.
4. **Only you can do these:**
   - Task 9 Step 9: join the Dev place from the Roblox app and check there's no debug panel and that `DebugAddCash` does nothing.
   - The spike's feel score (1–5) for each mode.
