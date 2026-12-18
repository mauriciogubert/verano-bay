# Server Authority spike (throwaway)

Measures whether Roblox's Server Authority model feels good enough for Verano Bay's cars, or whether to use classic client-owned physics. **Delete this folder after Phase 1.** Nothing outside `spikes/` may require it.

## What's here

- `spike.project.json`: a standalone place with a 2048-stud baseplate and a spawn.
- `src/shared`:
  - `Config`: car tuning.
  - `CarPhysics`: a raycast car with spring-damper suspension, capped tire grip, rear-wheel drive and 30° steering.
  - `Registry`: tracks cars and inputs outside the simulation.
  - `Simulation`: the `BindToSimulation` function, run on server and client.
- `src/server/Main.server.luau`:
  - reads `Workspace.AuthorityMode`
  - seats each player in their own red car (WASD)
  - spawns 20 blue server-driven cars driving circles (throttle 0.6, steer 0.5)
  - prints `[Spike] server median Hz=<n>` every 60 s
- `src/client/Main.client.luau`:
  - shows speed, snaps and maxJump on screen
  - prints `[Spike] snaps=<n> maxJump=<studs>` every 2 minutes (press **P** to print early)
- `tools/dropsim.luau`: the suspension drop test used to pick `springK`/`damperC`. Run it with `lune run spikes/server-authority/tools/dropsim.luau`.

## Run protocol (one sitting, about 20 minutes)

1. From the repo root, build the place:

   ```bash
   rojo build spikes/server-authority/spike.project.json -o spike.rbxl
   ```

   Then open `spike.rbxl` in Studio.
2. **Server Authority run.** Select Workspace and set `AuthorityMode` to **Server**. That turns on the five related settings. The Output prints `[Spike] mode=ServerAuthority`.
3. Open Studio's network settings and set **incoming replication lag** to **0.15 s**.
4. Test tab: start a **local server with 3 clients**.
5. On client 1, drive hard for 2 minutes: slaloms and fast cornering, no handbrake. Clients 2 and 3 stay parked. Note client 1's `snaps` line.
6. On client 1, drive head-on into client 2's car at about 60 studs/s (watch the speed readout). Right after the hit, press **P** on client 1 and on client 2. Note both `maxJump` values and record the larger one; spec 6.5 says neither car may jump more than 4 studs.
7. Note the server's `median Hz` line and your feel score (1–5).
8. **Classic run.** Stop. Set `AuthorityMode` to **Automatic**, leaving the other five settings as they are so authority is the only thing that changes. Repeat steps 3–7. The Output prints `[Spike] mode=Classic`.
9. Put both rows in the table in `docs/DECISIONS.md` and apply the rule.

## Definitions

- **Snap:** a rendered frame where your car moves more than `speed × dt + 4` studs.
- **maxJump:** the largest movement in one frame beyond what the car's speed explains (`moved − speed × dt`), over the window.

## Tuning notes

- Suspension: `springK = 20000`, `damperC = 1500`. The drop sim says this settles in 0.72 s from a 3-stud drop, with one bounce and 1.03 studs of static sag. If the real car bounces more than twice, raise `damperC` in steps of 200.
- Top speed is about 100 studs/s.
