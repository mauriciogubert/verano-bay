# Island, city art pass and real-model guns and cars

> The island terrain described here was replaced on 2026-12-20: see `island-natural.md`. The art pass (DressCity) stands.

Requested 2026-12-20. The user's reference clip has two looks:
- **The skyline at night:** dark glass towers with blue neon edges, lit window grids, roof crowns, beacons, a helipad.
- **The waterfront by day:** a sunny Mediterranean town with cream and pastel stucco, terracotta roofs, awnings, balconies, palms and plazas.

Also: everything sits on an island surrounded by water, and guns and cars use real-world models with changed names.

## What exists (verified 2026-12-20)
- **The map is code-built parts.** `tools/studio/GenerateGraybox.luau` builds it into `Workspace.Map`, about 7.8k parts.
  - Ground: 16 grass tiles covering ±4096, top at y = 0.
  - City extent: x −3748..3594, z −2748..1218.
  - Downtown is a 7×7 grid of towers: plain concrete `Building` parts, 60–400 tall.
  - Eastside (x 2083..3461) and Harborside (x −3748..−2096, docks) are low-rise.
- Line-of-sight code treats anything in a `Blocks` folder (or `Map.Lockup`) as solid.
- **Cars** come from `Vehicles/Graybox.build` (server) and `buildProxy` (client traffic):
  - one invisible root, a `Hull` collider and a visual `Cabin`;
  - wheels are drawn per client by VehicleFxController.
- **Guns:** `WeaponService.buildTool` makes one `Handle` part sized `def.size`, with a `Muzzle` attachment.
- **Lighting:** ClockTime 14.5, with Sky, SunRays, Atmosphere, Bloom and DepthOfField. No day/night cycle.

## Decisions
1. **Island (terrain).** Delete `Map.Ground`.
   - Fill land with terrain Grass, top at y = 0, over the city box plus a 300-stud margin, with an irregular coastline (rounded corners and coves).
   - Sand beaches slope from y = 0 to −14 over about 120 studs.
   - Ocean: terrain Water to ±7000 studs, surface at y = −3, sea floor at −40.
   - Harborside's west edge becomes the waterfront: the docks meet the water.
   - Done by a new studio tool, `tools/studio/BuildIsland.luau`.
2. **City art: `tools/studio/DressCity.luau`.** It runs after GenerateGraybox and is idempotent (art goes in `Art` models inside each block, so `Blocks` stays the LOS set).
   - **Downtown towers:**
     - Dark blue glass core (Glass, reflectance 0.15).
     - Vertical metal fins.
     - Neon edge strips on the 4 vertical edges and a roof crown ring, tagged `NightNeon`.
     - Roof setback and rooftop units; a beacon and helipad on the tallest tower in each block.
   - **Eastside and Harborside low-rises:**
     - Built-in materials (Plaster walls, ClayRoofTiles hip roofs).
     - Window grid with frames and shutters.
     - Striped awnings on the ground floor and balconies.
     - Palette: cream, peach, white, pale yellow and terracotta.
   - **Streets:** palms and street lamps along the sidewalks (lamps tagged `NightLight`, with a PointLight); cobblestone plazas.
   - No external textures, so no asset risk.
3. **Day/night:** a server `DayNightService` runs a 20-minute cycle (night about 6 minutes) through `Lighting.ClockTime`.
   - Client `NightController`: at night, `NightNeon` parts go Neon and bright and `NightLight` lights turn on; by day they dim.
4. **Real models: `ReplicatedStorage.Assets.Cars.<VehicleId>` and `Assets.Guns.<WeaponId>`.** Visual only.
   - Import pipeline: drop scripts, sounds, seats, welds-to-nothing and brand decals/emblems; anchor off, massless, CanCollide/CanQuery/CanTouch off; rename to our id.
   - `Graybox.build`/`buildProxy`: when a skin exists, scale it to the spec length (`Model:ScaleTo`), remove its wheel parts (we draw wheels), weld it to the root, and hide `Cabin`/`Hull` visuals. The `Hull` stays as the collider.
   - `buildTool`: when a gun skin exists, scale its longest axis to `def.size.Z`, weld it to the Handle, and set Handle Transparency 1.
   - Names stay ours (P9 Pistol, KaitoMino…): they are already fictional.
   - **Sourcing:** free Creator Store models. Skip anything described as ripped from another game. Strip real badges and logos.
5. **Order:** island → model pipeline and imports → DressCity → day/night. Then a playtest, a perf check (part count, frame time), sync, push and save.

## Not in scope here
New districts or gameplay sites. Terrain hills inland.
