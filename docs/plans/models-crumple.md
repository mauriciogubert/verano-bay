# Models: sectioned cars that crumple, and guns

Started 2026-12-20. Owner's instruction: rebuild cars (and guns) through Blender at about 7,000 triangles, cars split into crumple sections. The owner chose the hosted Blender route (no install).

## Route (decided)
- Hosted Blender scene: project "Vehicle and weapon sectioning", id `00b147e4-0761-48bf-8593-bc6fd9f32a96`. Free to build. Python (`bpy` 5.2) through the scene tools; no network inside it; models enter only from its curated catalogue.
- Catalogue vehicles that fit our classes (ids in the catalogue search "veh"):
  - compact: Rideshare Compact 01 `b6c43b44-6ff5-4f0d-ab88-d28e28302dd5`
  - hatch/sedan: Sedan 01 `a5d0fde4-3d2b-4180-91fe-cba5366aa1a9`, Family Sedan `c7370b3e-785c-4f58-bd23-2f471664dc80`, Pastel Sedan `0b4cf721-644a-4eed-8ae2-2e6742c1b695`, Car Sedan 01 `646ee81d-d37f-4137-9484-71a72125715e`
  - muscle/sport: Convertible Cruiser `093adb9a-2fe7-476d-ae8e-b79c6fa681ad`, White Sports Convertible `8534526a-b172-4ef8-8692-3b0348747f0b`
  - patrol: Police Cruiser `6bb33f3e-ab52-42fb-8161-468b4e18315f`
  - pickup: Family Pickup `3dbfa6a3-7cf6-47c7-8799-f36be352941f`, Pickup Truck `0b473345-3291-4504-8722-010381ad3640`
  - SUV: SUV Black Car 01 `f24d9a4b-80a6-4120-a5c9-72242963b795`, Suv Minivan `285f5576-9066-4afa-bbe6-d28800352642`
  - still graybox in game: City Bus 01 `7761f6fe-7d27-4bda-9674-a73b74f3513b`, Box Truck 01 `73263647-1ec1-45ac-9e22-39cbc1e75c07`, Surveillance Van `8cea630e-a409-48fd-860c-6ed9f9373a68`
  - extras: Taxi 01 `79dcdacb-d86c-4ff1-9613-9fa977773681`, Motor Yacht Vessel `152a85dd-c68f-47c6-84d4-039028cd8765` (marina)
- The catalogue has no guns: guns are modelled from simple shapes in the same scene, or the current gun skins stay.

## Pipeline (per car)
1. Import the catalogue model, inspect size, triangle count, materials, any brand marks (remove them).
2. Decimate to about 7,000 triangles for the whole car.
3. Split into sections by position: front bumper, hood, front fenders (L/R), doors (L/R), roof and pillars, rear fenders (L/R), trunk, rear bumper, glass, wheels (4), underbody. Name each mesh by section.
4. Export one GLB per car; upload as one Model asset each (permanent assets on the owner's account; needs the asset upload permission in Studio); insert, verify scale, colours and orientation; store under `ReplicatedStorage.Assets.Vehicles`.
5. In game: a crumple system that reads impact point, direction and speed and dents, shifts, hangs or drops the nearest sections.

## Findings, 2026-12-20 (these change the route)
- The hosted Blender catalogue cars are toy grade: Rideshare Compact 01 is 1,170 triangles, one untextured material, 1.1 m wide. Hosted Blender cannot take outside files, so no real-car model can enter it. "Find real car models and decimate them" needs a Blender that can import files (a local install, or the paid rented one) plus downloads, and both need the owner's go-ahead.
- Uploading anything from disk into Roblox needs an approved upload folder in Studio's Assistant settings; none is approved (`upload_directories` is empty). The `asset:write` permission itself is on.
- The current real-car skins cannot be split by Studio: `segment_mesh` needs a single MeshPart and refuses these meshes ("You do not have permission to export"), because other creators own them. Each skin is 7 to 114 parts, but the biggest parts are full-length shells split by material, not by body region.
- Studio's `generate_mesh` works and returns named sections (one test: a hatchback with front bumper, hood, left doors, right doors, roof and cabin, trunk, rear bumper, wheels; it publishes an asset on the owner's account, id 90076957639654). The result is stubby and toy-like, kept at `ServerStorage.Staging.GenHatch1`. Not good enough to replace the real-car skins.

## Decision
- Build the crumple system now so it works on every car tonight, with or without sectioned meshes:
  - parts carrying a `Section` attribute crumple per section (for sectioned models when they arrive);
  - the current skins get zones derived from part positions: small parts near the hit are bent, shifted, hung or dropped; the full-length shells are crushed along the hit axis (shortened from the hit end), which reads as a crumpled nose, tail or flank.
- Sectioned real-car meshes from Blender stay staged until the owner approves an upload folder and a way to bring real models into Blender.

## Status
| Item | State |
|---|---|
| Route and catalogue | done |
| Code map of vehicles, skins and damage | running |
| Blender work | pending |
| Upload and import | pending (check upload permission first) |
| Crumple system | pending |

## Built 2026-12-20

- src/shared/Vehicles/Crumple.luau (pure zone maths), src/client/Controllers/CrumpleController.luau, Skins.attach now uses Welds named SkinWeld, VehicleService works out the hit direction at the peak of the impact and stores the Crumple attribute ("front,rear,left,right,top", each 0 to 1), bullets dent where they hit.
- Checked in a playtest by setting Crumple = "0.9,0,0.5,0,0" on a pickup: the nose crushed, the bumper hung, panels and a door came off. A real crash has not been driven yet.
- Badges: ImportSkins.DEBADGE drops the mesh parts that are only a mark (hatch lettering, tailgate oval and strip) and puts plain plates over marks modelled into bigger meshes (grille lettering, grille and hatch ovals, a grille emblem, a hatch emblem). Each plate names its host part; CrumpleController moves the plate with the host and the host never falls off, so a wreck does not show the mark. Applied to the six skins in the place with ImportSkins.debadgeAll() and checked by eye, also on a crashed car.
- A real crash was driven: traffic cars sent into a wall at 25 to 47 studs/s got front dents of 0.32 to 0.69 and collision damage.
- Still open: real-car meshes cut into named sections (needs an approved upload folder and a way to bring models into Blender).
