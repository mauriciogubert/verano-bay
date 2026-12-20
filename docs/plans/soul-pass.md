# Soul pass: living animation, NPC animation, city art, badge scrub

Started 2026-12-20, taking over from `docs/HANDOFF.md`. This file is the source of truth for the pass; update the status table as items land.

## What was wrong (verified in a Studio playtest, 2026-12-20)

- **NPCs are frozen.** Pedestrians, clerks, officers and drivers carry the stock `Animate` LocalScript, which never runs on a non-player model, and `AnimController` only animates players. They slide around in one stance.
- **The player moves stiffly.** One 5-key walk/run cycle; no directional footwork (the shoulder camera keeps the body facing the camera, so strafing and backing up played the forward run), no lean, no head motion, no idle life, one fixed landing dip.
- **Grass grows through the roads.** `Terrain.Decoration` is on and Grass terrain lies under every pavement part, so blades poke through asphalt and sidewalks everywhere.
- **Brand names and badges survive in the skins.** The importer only renames the top model. Children are still named after real cars and guns, and the police car keeps emblem decals.
- **`Workspace.Staging` is in the live world.** Its source models hold 88 Sounds and old asset ids that fail to load, which is the wall of "Requester does not have permission" errors at boot.
- **The city is plain.** Towers are glass boxes with blue edges; no lit windows or searchlight at night; low-rises and sidewalks are bare.

## Decisions

1. **Animation stays R6, code-authored keyframes, no uploaded assets.** Roblox's video-to-animation tool was not used: it outputs R15 and would upload other people's clips. Moves are written from what they are (a slide, a dive), not traced.
2. **Player:** 8-phase gait cycles, direction clips (WalkBack, StrafeLeft/Right), AirUp/AirDown, and an additive life layer (turn lean, head lead, acceleration lean, skid stop, breathing and winded breathing, idle weight shift and look-around, impact-scaled landing, jump stretch, armed sway). Owner files: `Anim/Clips`, `Anim/Sampler` (adds only), `AnimController`, Anim specs.
3. **NPCs:** the server tags rigs `AnimNpc` and sets `NpcAnim` (`""`, `flee`, `cower`, `handsUp`, `drive`, `sit`, `slump`) and `NpcSeed`. A new client `NpcAnimController` plays `Anim/NpcClips` by writing `Motor6D.Transform`; idle/walk/run are inferred from velocity. `handsUp` and `cower` moved from server C0 poses to client clips; `sit` and `slump` stay C0 with small additive client motion.
4. **City:** `DressCity` gains podiums, crown tiers, night-window clusters (`NightWindow`), two searchlights (`Searchlight`), balconies, pilasters, chimneys, domed corner towers, street furniture, cafe sets and dressed warehouses. `NightController` gains a graded night with smooth dusk/dawn, window lighting, beams and a `Lighting` attribute `DebugClock` for testing.
5. **Grass:** terrain under and around pavement is switched from Grass to Ground (no blades); parks and the island margin keep grass. Done by `BuildIsland.paveUnder()`.
6. **Badges:** the importer strips every Decal and Texture, renames every descendant to a neutral name, drops the `SourceAsset` attribute, and removes emblem parts by name. Staging keys are renamed to neutral ones. Baked mesh textures are checked by eye per model.
7. **Staging** lives in `ServerStorage.Staging`; `ImportSkins` reads it from there.

## Status

| Item | State |
|---|---|
| Player animation life | building |
| NPC animation | building |
| City art + night | building |
| Grass fix | pending |
| Badge scrub + Staging move | pending |
| Sync repo to Studio, hash check | pending |
| Studio tests + playtest check | pending |
