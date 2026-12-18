# Phase 0 (Foundation) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Verano Bay repository and published Dev place where code syncs into Studio, every remote is schema-checked and rate-limited, player cash saves and loads across rejoins, CI is green, and the Server Authority question is decided with measured numbers.

**Architecture:** Pure logic (schema checks, rate limiting, signals, the bootstrap loader, save-data defaults, migrations, receipts, money checks) lives in `src/shared/` and is tested outside Roblox with Lune. Thin engine glue (the `Net` wrapper, bootstrap scripts, `DataService`, `EconomyService` and debug tools) uses it and is checked in Studio. The spike is throwaway code in `spikes/`.

**Tech Stack:** Luau (`--!strict`), Rojo 7.8.0, Rokit 1.2.0, Wally 0.3.2, Selene 0.33.0, StyLua 2.7.0, Lune 0.11.2, ProfileStore 1.0.3 (`lm-loleris/profilestore`, server realm), GitHub Actions.

**Spec:** `docs/GAME_PROMPT.md` (the Verano Bay master development prompt v1.0, 18 Dec 2026), sections 1, 4, 5, 6 and the Phase 0 entry in section 10.

**Where each task runs:**
- **Mode A** (Claude Code on your computer with Studio open and the Studio MCP server on): needed for Tasks 1, 7, 9, 10 and 11.
- **Either mode:** Tasks 2–6 and 8 are code and Lune tests only, so they can also run in a cloud session against the GitHub repo.

## Global Constraints

- Every `.luau` file starts with `--!strict`.
- Formatting: StyLua with tabs, 120 columns. Lint: Selene with the `roblox` standard library.
- Tool versions are pinned in `rokit.toml`: rojo 7.8.0, wally 0.3.2, selene 0.33.0, stylua 2.7.0, lune 0.11.2.
- Phase 0 adds exactly one package: `lm-loleris/profilestore@1.0.3` (server). React-lua and Jest-Lua wait for the phases that use them. Any other package needs a `docs/DECISIONS.md` entry.
- Config is data. Every tunable number lives in `src/shared/Config/`.
- The server decides everything that matters. Only `EconomyService` changes `cash` or `xp`.
- Never invent an API. Before writing code against ProfileStore or Server Authority, read its current documentation and use only what it documents.
- **Module loading:**
  - Modules under `src/shared/` that are tested with Lune load each other only with relative string requires (`require("./X")`, `require("../Config/X")`). No `init.luau` files and no `@self` anywhere under `src/shared/`.
  - Engine code loads shared modules and packages by instance path, for example `require(ReplicatedStorage.Shared.Util.Loader)`.
- `LoadStringEnabled` stays off. HTTP requests stay off (`HttpService:GenerateGUID` doesn't make a request).
- The game is owned by your personal Roblox account. There is no group.
- Commit after every task. The commit message says what the task delivered.

## Review Focus

1. **Malformed remote data** (NaN, ±infinity, extra arguments, a table where a string belongs, invalid UTF-8, strings over the limit) is rejected with a logged reason, and the handler never runs. Tests: Task 3 unit tests, plus Task 7's Studio check.
2. **A client flooding a remote** is accepted up to its burst size, then rejected until tokens refill. Tests: Task 4 unit tests, plus Task 7's flood check.
3. **A player who leaves while their save is still loading** gets their session ended cleanly: no error in the output and no profile left behind. Test: Task 9, step 7.
4. **A save written by newer code** (an old server meets an updated save) keeps the player out with an "out of date" message, and the save is left untouched. Tests: Task 8 unit test, plus the Task 9 code path.
5. **The debug cash button** does nothing on a live, non-Studio server, even if a client fires the remote by hand. Test: Task 9, step 9.

---

### Task 1: Your setup (manual, about one sitting)

Only you can do these steps. They're written for you, not for Claude.

**Files:** none.

- [ ] **Step 1: Install the basics.**
  - Roblox Studio (signed in to your account)
  - Git
  - Claude Code (desktop app or CLI) on the same computer
  - Rokit, using the install command in its README at github.com/rojo-rbx/rokit

  Expected: `git --version` and `rokit --version` both print versions in a terminal.
- [ ] **Step 2: Create a private GitHub repository named `verano-bay`.** Either on github.com, or with `gh repo create verano-bay --private --clone` if you have the GitHub CLI. Clone it to your computer.
- [ ] **Step 3: Create the Dev place.**
  1. In Studio: File → New → Baseplate.
  2. File → Publish to Roblox, as a new experience named **Verano Bay (Dev)** under your own account.
  3. In Game Settings → Security, turn on **Enable Studio Access to API Services**.

  Expected: the place shows in Creator Hub under your account.
- [ ] **Step 4: Connect Claude to Studio.**
  1. In Studio, open the Assistant, go to MCP settings and turn on **Enable Studio as MCP server**.
  2. Connect Claude Code with Quick connect, or by following create.roblox.com/docs/studio/mcp.

  Expected: Claude Code lists the Studio MCP tools.
- [ ] **Step 5: Start Claude Code in the cloned `verano-bay` folder** and give it this plan and `GAME_PROMPT.md`. The copy buttons on the two published pages put them on your clipboard.

---

### Task 2: Repository skeleton, toolchain, test runner and CI

**Files:**
- Create: `rokit.toml`, `wally.toml`, `default.project.json`, `selene.toml`, `stylua.toml`, `.luaurc`, `.gitignore`
- Create: `.github/workflows/ci.yml`
- Create: `tests/unit/run.luau`, `tests/unit/expect.luau`, `tests/unit/Harness.spec.luau`
- Create: `docs/GAME_PROMPT.md` (the master prompt, verbatim), `docs/STATE.md`, `docs/DECISIONS.md`, `docs/plans/phase-0.md` (this plan, verbatim)
- Create (empty placeholders so Rojo can map them): `src/shared/.gitkeep`, `src/server/Services/.gitkeep`, `src/client/Controllers/.gitkeep`

**Interfaces:**
- Produces: `expect.eq(actual, expected, label?)`, `expect.deepEq(actual, expected, label?)`, `expect.truthy(v, label?)`, `expect.falsy(v, label?)`, `expect.errors(fn, pattern?)`.
- Produces: the spec-file convention. Each `*.spec.luau` returns `{ [testName: string]: () -> () }` and is listed by hand in `tests/unit/run.luau`.
- Produces: the commands later tasks use:
  - `lune run tests/unit/run`
  - `stylua --check src tests`
  - `selene src tests`
  - `rojo build default.project.json -o build.rbxl`

- [ ] **Step 1: Write the config files.**
  - `rokit.toml`, under `[tools]`:
    ```toml
    rojo = "rojo-rbx/rojo@7.8.0"
    wally = "UpliftGames/wally@0.3.2"
    selene = "Kampfkarren/selene@0.33.0"
    stylua = "JohnnyMorganz/StyLua@2.7.0"
    lune = "lune-org/lune@0.11.2"
    ```
  - `wally.toml`: package `verano/verano-bay`, version `0.1.0`, registry `https://github.com/UpliftGames/wally-index`, realm `shared`, and under `[server-dependencies]`: `ProfileStore = "lm-loleris/profilestore@1.0.3"`.
  - `default.project.json` maps:
    | Folder or file | Roblox location |
    |---|---|
    | `src/shared` | `ReplicatedStorage.Shared` |
    | `Packages` | `ReplicatedStorage.Packages` |
    | `src/server` | `ServerScriptService.Server` |
    | `ServerPackages` | `ServerScriptService.ServerPackages` |
    | `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
  - `selene.toml`: `std = "roblox"`.
  - `stylua.toml`: `indent_type = "Tabs"`, `column_width = 120`.
  - `.luaurc`: `{ "languageMode": "strict" }`.
  - `.gitignore`: `Packages/`, `ServerPackages/`, `DevPackages/`, `*.rbxl`, `*.rbxlx`, `sourcemap.json`.
- [ ] **Step 2: Run `rokit install`, then `wally install`.** Expected: `rojo --version` prints `Rojo 7.8.0`, and `ServerPackages/` contains ProfileStore.
- [ ] **Step 3: Write the failing harness tests** in `tests/unit/Harness.spec.luau`:

```lua
--!strict
local expect = require("./expect")

return {
	["eq passes on equal values"] = function()
		expect.eq(1 + 1, 2)
	end,
	["eq fails with expected/got message"] = function()
		expect.errors(function()
			expect.eq(1, 2)
		end, "expected 2, got 1")
	end,
	["deepEq compares nested tables"] = function()
		expect.deepEq({ a = { 1, 2 }, b = "x" }, { a = { 1, 2 }, b = "x" })
	end,
	["deepEq fails on a missing key"] = function()
		expect.errors(function()
			expect.deepEq({ a = 1 }, { a = 1, b = 2 })
		end)
	end,
	["errors fails when fn does not throw"] = function()
		expect.errors(function()
			expect.errors(function() end)
		end, "expected an error")
	end,
}
```

- [ ] **Step 4: Write `tests/unit/run.luau`.**
  - It requires each spec listed in a local `specs` array of `{ name = "Harness", tests = require("./Harness.spec") }`.
  - It runs every test sorted by name inside `pcall`.
  - It prints `PASS <spec>: <test>` or `FAIL <spec>: <test>: <error>` for each test.
  - The last line it prints is `<p> passed, <f> failed`.
  - It calls `require("@lune/process").exit(1)` when `f > 0`.

  Run `lune run tests/unit/run`. Expected: it fails, because `expect.luau` doesn't exist yet.
- [ ] **Step 5: Write `tests/unit/expect.luau`.** The `eq` error message is `<label>: expected <expected>, got <actual>`, with the label part left out when there's no label. `errors` fails with `expected an error` when `fn` doesn't throw, and checks `pattern` with `string.find(msg, pattern, 1, true)` when a pattern is given.
- [ ] **Step 6: Run `lune run tests/unit/run`.** Expected: the last line is `5 passed, 0 failed`.
- [ ] **Step 7: Run the checks.** Run `stylua --check src tests`, then `selene src tests`, then `rojo build default.project.json -o build.rbxl`. Expected: all three exit 0.
- [ ] **Step 8: Write `.github/workflows/ci.yml`.**
  - It runs on push and on pull requests, using `ubuntu-latest`.
  - Steps: check out; install Rokit with the README's Linux command; `rokit install` (if it asks to trust tools, use the non-interactive flag shown by `rokit install --help`); `wally install`; then the four commands from the Interfaces block, in that order.
- [ ] **Step 9: Write the docs.**
  - `docs/STATE.md` has these headings: Phase, Last done, Next step, Open bugs, Assumptions, Partner tasks. Fill them with "Phase 0, in progress", "Task 2", "Task 3", "none", "none", "none".
  - `docs/DECISIONS.md`: three dated entries (2026-12-18):
    1. the tool versions above
    2. the game is owned by a personal account (solo project), with no group
    3. string requires only inside `src/shared/`, so Lune can test those modules
- [ ] **Step 10: Commit and push.** Expected: the GitHub Actions run is green.

```bash
git add -A && git commit -m "Set up repo, toolchain, Lune test runner and CI" && git push -u origin main
```

---

### Task 3: Remote argument schemas

**Files:**
- Create: `src/shared/Net/Schema.luau`
- Test: `tests/unit/Schema.spec.luau` (add it to `run.luau`)

**Interfaces:**
- Produces:
  ```lua
  export type Rule = {
      type: "number" | "string" | "boolean" | "Instance" | "Vector3" | "CFrame" | "EnumItem",
      optional: boolean?,
      min: number?, max: number?, integer: boolean?, -- numbers only
      maxLen: number?,                                  -- strings only; default 200
  }
  Schema.validate(rules: { Rule }, args: { any }, argCount: number) -> (boolean, string?)
  ```
- Callers pass `argCount = select("#", ...)`, so trailing `nil`s still count.
- Checks run in this order: argument count, missing, type, NaN, infinite, integer, min, max, UTF-8, length.

- [ ] **Step 1: Write the failing tests.** Each line below is one test: `local ok, err = Schema.validate(...)`, then `expect.eq(ok, ...)` and `expect.eq(err, ...)`.

```lua
-- name                                  rules                                      args                 count  ok     err
-- "accepts a valid string"              {{type="string"}}                          {"hi"}               1      true   nil
-- "rejects a wrong type"                {{type="string"}}                          {5}                  1      false  "arg 1: expected string, got number"
-- "rejects a table for a string"        {{type="string"}}                          {{}}                 1      false  "arg 1: expected string, got table"
-- "rejects NaN"                         {{type="number"}}                          {0/0}                1      false  "arg 1: NaN"
-- "rejects infinity"                    {{type="number"}}                          {math.huge}          1      false  "arg 1: infinite"
-- "rejects negative infinity"           {{type="number"}}                          {-math.huge}         1      false  "arg 1: infinite"
-- "rejects too many args"               {{type="string"}}                          {"a","b"}            2      false  "too many arguments (got 2, max 1)"
-- "rejects a missing required arg"      {{type="string"}}                          {}                   0      false  "arg 1: missing"
-- "allows a missing optional arg"       {{type="string",optional=true}}            {}                   0      true   nil
-- "rejects a non-integer"               {{type="number",integer=true}}             {1.5}                1      false  "arg 1: not an integer"
-- "rejects below min"                   {{type="number",min=0}}                    {-1}                 1      false  "arg 1: below min 0"
-- "rejects above max"                   {{type="number",max=100}}                  {101}                1      false  "arg 1: above max 100"
-- "rejects a string over maxLen"        {{type="string",maxLen=32}}                {string.rep("a",33)} 1      false  "arg 1: too long (33 > 32)"
-- "default maxLen is 200"               {{type="string"}}                          {string.rep("a",201)} 1     false  "arg 1: too long (201 > 200)"
-- "rejects invalid UTF-8"               {{type="string"}}                          {"\255"}             1      false  "arg 1: invalid UTF-8"
-- "reports the right arg index"         {{type="string"},{type="number"}}          {"a","b"}            2      false  "arg 2: expected number, got string"
```

- [ ] **Step 2: Run `lune run tests/unit/run`.** Expected: the Schema tests FAIL (the module is missing).
- [ ] **Step 3: Implement `Schema.validate` in `src/shared/Net/Schema.luau`.** Use `typeof` for type checks, `v ~= v` for NaN, and `utf8.len(v) == nil` for invalid UTF-8.
- [ ] **Step 4: Run `lune run tests/unit/run`.** Expected: `0 failed`.
- [ ] **Step 5: Run StyLua and Selene, then commit:** `Add remote argument schema validation`.

---

### Task 4: Per-player rate limiter

**Files:**
- Create: `src/shared/Net/RateLimiter.luau`
- Test: `tests/unit/RateLimiter.spec.luau`

**Interfaces:**
- Produces:
  - `RateLimiter.new(ratePerSec: number, burst: number) -> RateLimiter`
  - `limiter:allow(key: string, now: number) -> boolean`
  - `limiter:forget(key: string) -> ()`
- It's a token bucket. A new key starts full (`burst` tokens). Tokens refill at `ratePerSec`, capped at `burst`. `allow` spends 1 token when at least 1 is available.

- [ ] **Step 1: Write the failing tests.** Each uses `RateLimiter.new(2, 4)`.

```lua
-- "allows up to burst at once":     4 × allow("a", 0) are true; the 5th allow("a", 0) is false
-- "refills at the rate":            after spending 4 at t=0: allow("a", 0.5) is true, then allow("a", 0.5) is false
-- "never holds more than burst":    after spending 4 at t=0: at t=100, 4 allows are true and the 5th is false
-- "keys are independent":           after spending "a" at t=0: allow("b", 0) is true
-- "forget resets a key":            after spending "a" at t=0: forget("a"), then allow("a", 0) is true
```

- [ ] **Step 2: Run the tests.** Expected: the RateLimiter tests FAIL.
- [ ] **Step 3: Implement `RateLimiter`.** Store `{ tokens, last }` per key.
- [ ] **Step 4: Run the tests.** Expected: `0 failed`.
- [ ] **Step 5: Commit:** `Add token-bucket rate limiter`.

---

### Task 5: Signal

**Files:**
- Create: `src/shared/Util/Signal.luau`
- Test: `tests/unit/Signal.spec.luau`

**Interfaces:**
- Produces:
  - `Signal.new() -> Signal`
  - `signal:Connect(fn: (...any) -> ()) -> Connection`
  - `connection:Disconnect() -> ()`
  - `signal:Fire(...any) -> ()`
  - `signal:DisconnectAll() -> ()`
- Handlers run synchronously, in connect order, over a snapshot taken when `Fire` starts. A connection disconnected before its turn is skipped. Every handler runs even if an earlier one errors. After all of them have run, `Fire` raises the first error.

- [ ] **Step 1: Write the failing tests.**

```lua
-- "calls handlers in connect order with args":  A and B append "A:1:x" / "B:1:x" to a log; Fire(1, "x"); deepEq(log, {"A:1:x","B:1:x"})
-- "disconnected handler is not called":         connect A, disconnect it, Fire(); the log is empty
-- "disconnect during fire skips that handler":  A disconnects B; handlers A, B, C each append their name; Fire(); deepEq(log, {"A","C"})
-- "all handlers run, then first error raises":  A errors "boom", B appends "B"; expect.errors(fire, "boom"); deepEq(log, {"B"})
-- "DisconnectAll removes every handler":        connect 2, DisconnectAll(), Fire(); the log is empty
```

- [ ] **Step 2: Run the tests.** Expected: FAIL.
- [ ] **Step 3: Implement `Signal`.**
- [ ] **Step 4: Run the tests.** Expected: `0 failed`.
- [ ] **Step 5: Commit:** `Add Signal utility`.

---

### Task 6: Service/controller loader and bootstrap scripts

**Files:**
- Create: `src/shared/Util/Loader.luau`
- Create: `src/server/Main.server.luau`, `src/client/Main.client.luau`
- Test: `tests/unit/Loader.spec.luau`

**Interfaces:**
- Consumes: nothing.
- Produces:
  ```lua
  export type Lifecycle = { Init: ((self: any) -> ())?, Start: ((self: any) -> ())? }
  export type Entry = { name: string, module: Lifecycle }
  export type Timing = { name: string, initSeconds: number, startSeconds: number }
  Loader.run(entries: { Entry }, clock: () -> number) -> { Timing }
  ```
- `Loader.run` calls every `Init` in order, then every `Start` in order, as `module:Init()`. If one throws, it errors with `"<name>.Init failed: <message>"` (or `.Start`). `Start` must not yield; services spawn their own threads.
- The server bootstrap requires every ModuleScript child of `script.Parent.Services`, sorted by `Name`, and calls `Loader.run(entries, os.clock)`. Then it prints exactly `[Boot] server ready: <n> services in <ms> ms`, with `<ms>` rounded to a whole number. The client bootstrap does the same with `script.Parent.Controllers` and prints `[Boot] client ready: <n> controllers in <ms> ms`. (Task 7 adds `Net.serverInit()` / `Net.clientInit()` before `Loader.run`.)

- [ ] **Step 1: Write the failing tests.**

```lua
-- "calls every Init before any Start, in order":  A and B log calls; deepEq(log, {"A.Init","B.Init","A.Start","B.Start"})
-- "skips a missing Init or Start":                A has only Start, B only Init; deepEq(log, {"B.Init","A.Start"})
-- "names the module when Init throws":            B.Init errors "nope"; expect.errors(run, "B.Init failed: nope")
-- "names the module when Start throws":           A.Start errors "bad"; expect.errors(run, "A.Start failed: bad")
-- "returns one timing per module":                the clock returns 0, 0.5, 1.0, ... on each call;
--                                                 timings[1] = {name="A", initSeconds=0.5, startSeconds=0.5}
```

- [ ] **Step 2: Run the tests.** Expected: FAIL.
- [ ] **Step 3: Implement `Loader.run`.** It reads `clock()` once before and once after each call.
- [ ] **Step 4: Run the tests.** Expected: `0 failed`.
- [ ] **Step 5: Write both bootstrap scripts.**
- [ ] **Step 6: Check in Studio (Mode A).**
  1. Run `rojo serve`, connect the Rojo plugin, and press Play.
  2. Expected Output: `[Boot] server ready: 0 services in <ms> ms` and `[Boot] client ready: 0 controllers in <ms> ms`, with no errors.
  3. Also run this in the server command bar: `require(game.ReplicatedStorage.Shared.Util.Loader)`. It should return without error, which confirms Rojo's mapping.
- [ ] **Step 7: Commit:** `Add lifecycle loader and bootstrap scripts`.

---

### Task 7: Net wrapper, remote registry and a Ping round trip

**Files:**
- Create: `src/shared/Net/Remotes.luau`, `src/shared/Net/Net.luau`
- Create: `src/server/Services/PingService.luau`, `src/client/Controllers/PingController.luau`
- Modify: `src/server/Main.server.luau` (call `Net.serverInit()` before `Loader.run`), `src/client/Main.client.luau` (call `Net.clientInit()` before `Loader.run`)
- Test: `tests/unit/Remotes.spec.luau`

**Interfaces:**
- Consumes: `Schema.validate` (Task 3), `RateLimiter` (Task 4), `Signal` (Task 5).
- Produces:
  ```lua
  -- Remotes.luau
  export type RemoteDef = { dir: "c2s" | "s2c", reliable: boolean, args: { Schema.Rule }?, ratePerSec: number?, burst: number? }
  -- returns { [name: string]: RemoteDef } with exactly these entries:
  --   Ping         = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 32 } }, ratePerSec = 2, burst = 4 }
  --   Pong         = { dir = "s2c", reliable = true }
  --   DebugAddCash = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 }

  -- Net.luau
  Net.serverInit() -> ()       -- creates ReplicatedStorage.Remotes with one RemoteEvent (reliable) or UnreliableRemoteEvent per def
  Net.clientInit() -> ()       -- waits up to 10 s for ReplicatedStorage.Remotes, otherwise errors "[Net] Remotes folder missing"
  Net.onServerEvent(name: string, handler: (player: Player, ...any) -> ()) -> ()   -- c2s only; one handler per remote
  Net.fireClient(name: string, player: Player, ...any) -> ()                        -- s2c only
  Net.fireAllClients(name: string, ...any) -> ()                                     -- s2c only
  Net.fireServer(name: string, ...any) -> ()                                          -- c2s only (client)
  Net.onClientEvent(name: string, handler: (...any) -> ()) -> ()                     -- s2c only (client)
  Net.rejected: Signal   -- fires (player: Player, name: string, reason: string)
  ```
- Using an unknown name, the wrong direction, or a second handler errors with `"[Net] <reason>: <name>"`.
- Before calling the handler, the server checks the rate limit (key `tostring(player.UserId)`, reason `"rate limit"`), then `Schema.validate(def.args, args, select("#", ...))`.
- A rejection fires `Net.rejected` and logs `warn("[Net] rejected <name> from <player.Name>: <reason>")`. Limiter keys are forgotten on `Players.PlayerRemoving`.

- [ ] **Step 1: Write the failing registry tests** (Remotes is pure data, so Lune can load it):

```lua
-- "every c2s remote declares args and a rate limit":  for each c2s def: type(def.args) == "table", def.ratePerSec > 0, def.burst >= 1
-- "s2c remotes declare no args or rate limit":        for each s2c def: def.args == nil and def.ratePerSec == nil
-- "Ping takes one string of at most 32 chars":        deepEq(Remotes.Ping.args, {{ type = "string", maxLen = 32 }})
```

- [ ] **Step 2: Run the tests.** Expected: FAIL.
- [ ] **Step 3: Write `Remotes.luau`** with exactly the three entries above.
- [ ] **Step 4: Run the tests.** Expected: `0 failed`.
- [ ] **Step 5: Implement `Net.luau`, then `PingService` and `PingController`.**
  - `PingService` replies to `Ping(text)` with `Pong(text)` to that player.
  - `PingController.Start` connects `Pong` to print `[Ping] server replied: <text>`, then fires `Ping("hello")`.
- [ ] **Step 6: Check in Studio (Mode A), all three:**
  1. Press Play. Expected client Output: `[Ping] server replied: hello`.
  2. In the client command bar, run `game.ReplicatedStorage.Remotes.Ping:FireServer(12345)`. Expected server Output: `[Net] rejected Ping from <you>: arg 1: expected string, got number`.
  3. In the client command bar, run `for i = 1, 10 do game.ReplicatedStorage.Remotes.Ping:FireServer("x") end`. Expected: 4 replies, then 6 lines of `[Net] rejected Ping from <you>: rate limit`.
- [ ] **Step 7: Commit:** `Add Net wrapper, remote registry and Ping round trip`.

---

### Task 8: Save-data logic (types, defaults, migrations, receipts, money checks)

**Files:**
- Create: `src/shared/Types.luau` (the `SaveData` and `OwnedCar` types, verbatim from GAME_PROMPT section 6.6)
- Create: `src/shared/Config/Economy.luau`, `src/shared/Config/Data.luau`
- Create: `src/shared/Logic/DefaultData.luau`, `src/shared/Logic/Migrations.luau`, `src/shared/Logic/MigrationSteps.luau`, `src/shared/Logic/Receipts.luau`, `src/shared/Logic/Money.luau`
- Test: `tests/unit/DefaultData.spec.luau`, `Migrations.spec.luau`, `Receipts.spec.luau`, `Money.spec.luau`

**Interfaces:**
- Produces (config):
  ```lua
  -- Config/Economy.luau
  return { startingCash = 2500, startingGarageSlots = 4, starterCarModelId = "KaitoMino", starterWeapon = "P9", debugGrant = 100, maxGrant = 10000000 }
  -- Config/Data.luau
  return { schemaVersion = 1, receiptHistory = 50, storeName = "PlayerData" }
  ```
- Produces (logic):
  ```lua
  DefaultData.template() -> Types.SaveData                  -- a fresh table each call; ownedCars = {}, createdAt = 0
  DefaultData.initNew(data: Types.SaveData, now: number, starterCarGuid: string) -> boolean
      -- only when data.createdAt == 0: sets createdAt = now and adds the starter car; returns whether it did
  Migrations.migrate(data: { [string]: any }, steps: { [number]: (data: { [string]: any }) -> () }, target: number) -> (boolean, string?)
      -- runs steps[v] for each version v below target, setting data.version = v + 1 after each; mutates in place
  MigrationSteps -- returns {} for schema version 1
  Receipts.has(list: { string }, id: string) -> boolean
  Receipts.add(list: { string }, id: string, max: number) -> ()   -- no duplicates; drops the oldest past max
  Money.isValidAmount(amount: any, max: number) -> boolean        -- a finite integer, > 0, <= max
  ```
- The template's values come from section 7.8 and config:
  - `version = 1`, `cash = 2500`, `xp = 0`, `rank = 1`
  - `garageSlots = 4`, `ownedWeapons = { P9 = true }`, `bagTier = 1`, `cosmetics = {}`
  - `settings = { steering = "stick", cameraShake = true, musicVolume = 0.5, sfxVolume = 0.8 }`
  - all stats 0, `copBanUntil = 0`, `tutorialDone = false`, `receipts = {}`, `createdAt = 0`
- The starter car is `{ modelId = "KaitoMino", paint = "White", wheels = "Stock", upgrades = { engine = 0, brakes = 0, tires = 0, armor = 0 } }`.

- [ ] **Step 1: Write the failing tests.**

```lua
-- DefaultData
-- "template has the starting values":   cash 2500, rank 1, version 1, garageSlots 4, bagTier 1, ownedWeapons.P9 true, next(ownedCars) == nil, createdAt 0
-- "templates are independent":         t1.ownedWeapons.SMG = true leaves t2.ownedWeapons.SMG nil
-- "initNew adds the starter car once": initNew(t, 1700000000, "guid-1") is true; t.createdAt == 1700000000; t.ownedCars["guid-1"].modelId == "KaitoMino"
-- "initNew leaves existing saves alone": on an initialized save, initNew(t, 5, "guid-2") is false and the save deepEq's a copy taken before
-- Migrations
-- "already current is a no-op":        migrate({version=1}, {}, 1) → true, nil
-- "runs steps in order":               steps {[1]=d.a=1, [2]=d.b=d.a+1}; migrate({version=1}, steps, 3) → true; version 3, b 2
-- "missing step fails":                migrate({version=1}, {}, 2) → false, "no migration from version 1"
-- "newer save is refused untouched":   d={version=3,cash=9}; migrate(d, {}, 2) → false, "save version 3 is newer than code version 2"; deepEq(d, {version=3,cash=9})
-- "missing version fails":             migrate({}, {}, 1) → false, "save has no version"
-- Receipts
-- "empty list has nothing":            has({}, "x") is false
-- "add then has":                      add(l, "p1", 50); has(l, "p1") is true
-- "no duplicates":                     add(l,"p1",50) twice → #l == 1
-- "drops the oldest past max":         add "1".."51" with max 50 → #l == 50, has(l,"1") false, has(l,"51") true
-- Money
-- "valid amounts":                     isValidAmount(100, 1e7) is true
-- "invalid amounts":                   0, -5, 1.5, 0/0, math.huge, "100" and 10000001 (with max 10000000) all return false
```

- [ ] **Step 2: Run the tests.** Expected: FAIL.
- [ ] **Step 3: Implement the modules.** `DefaultData` reads `require("../Config/Economy")`. Types come from `require("../Types")`.
- [ ] **Step 4: Run the tests.** Expected: `0 failed`.
- [ ] **Step 5: Commit:** `Add save-data defaults, migrations, receipts and money checks`.

ProcessReceipt wiring comes in Phase 6, with the first product. `Receipts` is the tested logic it will use.

---

### Task 9: DataService, EconomyService and the Studio debug panel

**Files:**
- Create: `src/server/Services/DataService.luau`, `src/server/Services/EconomyService.luau`, `src/server/Services/DebugService.luau`
- Create: `src/client/Controllers/DebugController.luau`
- Modify: `docs/STATE.md`

**Interfaces:**
- Consumes:
  - `Net` and `Remotes.DebugAddCash` (Task 7)
  - `DefaultData`, `Migrations`, `MigrationSteps`, `Money`, `Config.Data` and `Config.Economy` (Task 8)
  - `Signal` (Task 5)
- Produces:
  ```lua
  DataService:GetData(player: Player) -> Types.SaveData?        -- nil until loaded
  DataService.Loaded: Signal                                      -- fires (player: Player, data: Types.SaveData)
  DataService:_endSessionForTest(player: Player) -> ()           -- errors unless RunService:IsStudio()
  EconomyService:Grant(player: Player, amount: number, reason: string) -> boolean
      -- false if Money.isValidAmount(amount, Economy.maxGrant) fails or there's no loaded data;
      -- otherwise adds to data.cash, sets player attribute "Cash", prints "[Economy] +$<amount> to <name> (<reason>)"
  ```
- **Banked cash reaches clients only as the `Cash` player attribute,** which the server sets on load and after every change.
- **How DataService loads a player:**
  1. Start a ProfileStore session keyed by `tostring(player.UserId)`, cancelled once the player has left.
  2. Run `Migrations.migrate`. If it fails, kick the player with `This server is out of date. Please rejoin.` and end the session.
  3. Add the player's UserId to the profile, reconcile it against the template, and run `DefaultData.initNew(data, os.time(), HttpService:GenerateGUID(false))`.
  4. If the session ends while the player is still in the game, kick them with `Your save was opened somewhere else. Please rejoin.`
  5. If the player left during the load, end the session without firing `Loaded`.
  6. If no session could start, kick with `We couldn't load your save. Please rejoin.`
  7. On success, print `[Data] loaded <name> v<version> cash=<cash>`.

  The session ends on `PlayerRemoving`.
- **Debug tools:** `DebugService` connects `DebugAddCash` to `EconomyService:Grant(player, Economy.debugGrant, "debug")`, but only when `RunService:IsStudio()`. `DebugController` builds a `ScreenGui` named `DebugPanel`, also only when `RunService:IsStudio()`. It holds a `TextLabel` reading `Cash: $<Cash>` that follows the attribute, and a `TextButton` reading `+$100` that fires `DebugAddCash`.

- [ ] **Step 1: Read ProfileStore's current documentation** (its README or doc site, linked from its Wally page and the loleris ProfileStore DevForum thread). List the exact function names you'll use for: creating the store, starting a session with a cancel condition, adding a user ID, reconciling, the session-end event, and ending a session. Put that list at the top of `DataService.luau` as a comment. Use only those names.
- [ ] **Step 2: Implement `EconomyService`, then `DataService`.**
- [ ] **Step 3: Implement `DebugService` and `DebugController`.**
- [ ] **Step 4: Run the Lune suite, StyLua and Selene.** Expected: all pass. (No new pure logic in this task.)
- [ ] **Step 5: Persistence check in Studio.**
  1. Press Play. The panel shows `Cash: $2500`, and the Output shows `[Data] loaded <you> v1 cash=2500`.
  2. Click `+$100`. The panel shows `Cash: $2600`.
  3. Stop, then press Play again. The panel shows `Cash: $2600`.
- [ ] **Step 6: Client tampering check.** In the client command bar, run `game.Players.LocalPlayer:SetAttribute("Cash", 999999)`. Then click `+$100`. The panel must show `$2700`, because the server ignores the client's copy.
- [ ] **Step 7: Leave-during-load check.**
  1. In Studio's Test tab, start a local server with 2 clients.
  2. Close client 2 within 1 second of its window opening.
  3. Expected server Output: no errors and no `[Data] loaded` line for that player. Client 1 keeps playing normally.
  4. Repeat once more. The same result both times means the check passes.
- [ ] **Step 8: Session-stolen check.** During Play, run `require(game.ServerScriptService.Server.Services.DataService):_endSessionForTest(game.Players:GetPlayers()[1])` in the server command bar. Expected: you're kicked with `Your save was opened somewhere else. Please rejoin.`
- [ ] **Step 9: Live-server check (you).**
  1. Publish, then join **Verano Bay (Dev)** from the Roblox app, not Studio. No debug panel appears.
  2. Press F9, open the console's client command line if it's available, and run `game.ReplicatedStorage.Remotes.DebugAddCash:FireServer()`. Cash doesn't change.

  If the console won't let you run code, note that in `STATE.md`. Step 3's `IsStudio` guard is then the safeguard, and the check is deferred to the Phase 3 evil-client test.
- [ ] **Step 10: Commit:** `Add DataService, EconomyService and Studio debug panel`.

---

### Task 10: Server Authority spike (throwaway code, measured decision)

**Files:**
- Create: `spikes/server-authority/spike.project.json`, `spikes/server-authority/src/**` (the layout is up to you; this code is deleted after Phase 1)
- Modify: `docs/DECISIONS.md`

**Interfaces:** none. Nothing outside `spikes/` may require this code.

- [ ] **Step 1: Read the Server Authority docs:** create.roblox.com/docs/projects/server-authority and its techniques page. Write into a `DECISIONS.md` draft entry the exact names of the authority-mode property and its values, the simulation-binding function and its parameters, and how player input reaches the server simulation. Use only those.
- [ ] **Step 2: Build the spike car.**
  - **Body:** one invisible chassis part, 16 × 5 × 7.5 studs, at the default plastic density (0.7).
  - **Wheels:** four raycast wheels. Rest length 2.5, wheel radius 1.5.
  - **Suspension:** a spring-damper along the hit normal, `F = k·x + c·(dx/dt)`, applied with `ApplyImpulseAtPosition`. Tune `k` and `c` until the car settles within 1 s of being dropped from 3 studs, with at most 2 visible bounces.
  - **Tires:** sideways grip pushes against sideways velocity at each wheel, capped at load × 1.2.
  - **Driving:** throttle pushes forward at the rear wheels. Steering turns the front wheels up to 30°.
  - **Controls:** WASD only.
- [ ] **Step 3: Write both modes in the same place, chosen by reading the authority-mode property at runtime.**
  - **Server Authority:** the step function runs in the documented simulation binding.
  - **Classic:** the driver's client runs it in `RunService.PreSimulation`, and the server calls `SetNetworkOwner(driver)` when the player sits down.

  Every player who joins is seated in their own car. A server script also spawns 20 server-driven cars in a grid, at constant throttle 0.6 and steer 0.5, so they drive circles.
- [ ] **Step 4: Add the measurements.**
  - A client logger counts **snaps**: frames where the car moves more than `speed × dt + 4` studs. It prints `[Spike] snaps=<n> maxJump=<studs>` every 2 minutes.
  - A server logger prints `[Spike] server median Hz=<n>` from 60 s of `Heartbeat` frame times.
- [ ] **Step 5: Run each mode.**
  1. Studio Test tab: local server with 3 clients. Set incoming replication lag to 0.15 s in Studio's network settings.
  2. Drive client 1 hard (slaloms and handbrake-free cornering) for 2 minutes. Clients 2 and 3 stay parked.
  3. Then drive client 1 head-on into client 2's car at about 60 studs/s.
  4. Record:
     - feel (1–5, your call)
     - client 1's snaps per 2 minutes
     - client 2's `maxJump` during the hit
     - the server's median Hz
- [ ] **Step 6: Decide by the rule in GAME_PROMPT section 6.5.** Pick Server Authority if feel ≥ 4, snaps ≤ 2 per 2 minutes, and `maxJump` ≤ 4 studs. Otherwise pick classic. Write the final `DECISIONS.md` entry with both modes' numbers in a table, plus the choice.
- [ ] **Step 7: Commit:** `Server Authority spike and decision`.

---

### Task 11: Phase 0 sign-off

**Files:**
- Create: `docs/playtests/2026-MM-DD-phase-0.md` (the date of the check)
- Modify: `docs/STATE.md`

- [ ] **Step 1: Run the Phase 0 acceptance list from GAME_PROMPT section 10.**
  1. CI is green on `main`.
  2. Task 9's persistence check passes again on a fresh Play.
  3. Task 7's malformed `Ping` is rejected and logged.
  4. The spike decision and numbers are in `DECISIONS.md`.

  Record pass or fail for each, with what the Output showed, in the playtest file.
- [ ] **Step 2: Update `docs/STATE.md`:** Phase 0 is done, the next step is "write the Phase 1 plan", and list any open bugs and every `ASSUMPTION:` made during Phase 0.
- [ ] **Step 3: Commit and push:** `Phase 0 sign-off`.
