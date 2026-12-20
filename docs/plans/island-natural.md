# Natural island, coast roads, harbour old town

Built 2026-12-20. Replaces the flat rectangular island of `island-city-art.md` (its art pass, DressCity, stays).

## What the player gets

- An island about 14,000 by 10,000 studs (the old one was 7,800 by 3,100): an irregular coast with bays,
  headlands, beaches, cliffs and five islets; rolling ground, hills and a 320-stud mountain ridge in the north.
- The three street-grid districts stand where they stood, on flat ground. Harborside is on a harbour bay with
  open water along its west and south quays.
- Three winding roads outside the grid (about 26,000 studs of road): North Shore (Eastside round the northern
  hills to Harborside), East Loop (round the eastern lobe) and South Coast (old town to Harborside). They rise and
  fall with the land and have guard rails where the ground drops away.
- A harbour old town south of Eastside: quay, marina with yachts, pastel houses with tiled roofs, three terraces
  joined by stairways with white balustrades, a hotel, a bell tower.
- Palms near the shore, broadleaf trees on the low ground, pines on the hills, boulders on the heights.

## Decisions

- **The street grid stays a grid.** Traffic (`TrafficService` spawns on axis-aligned edges), the road and walk
  graphs, the sites and the minimap all read `City.network()`. Bending those streets means rewriting all of them.
  The natural feel comes from the land, the coast roads and the old town instead.
- **Traffic does not drive the coast roads.** They are player roads. Adding them to the road graph is a later job.
- **One plan, many tools.** `Config/Island` is pure maths on (x, z): coast, heights, pads, roads. Every tool reads
  it, so terrain, roads, trees and the minimap agree. Change the plan, rerun the tools.
- **Terrain materials.** LeafyGrass on and within 170 studs of a pad (Grass grows blades that stand up through
  road parts), Grass elsewhere, Sand on beaches and the sea floor, Rock on steep slopes and peaks, Ground under the
  coast roads. The surface material goes 24 studs deep: with less, the rock underneath shows through as grey
  patches.
- **Smooth terrain sits half a voxel high.** A column filled to height h draws its surface at h + 2, so the
  writer fills to h - 2. Plan heights are then true heights.

## Tools (run in this order from the Edit command bar, then save the place)

Run the tools from a fresh clone when a module changed in this Studio session: `require` caches the old source.

| Tool | Makes | Time |
|---|---|---|
| `BuildIsland.build()` | ocean, then the island as terrain, 256-stud chunks | about 2 minutes |
| `BuildCoastRoads.build()` | `Workspace.Map.CoastRoads`: asphalt, centre dashes, guard rails | seconds |
| `BuildOldTown.build()` | `Workspace.Map.OldTown` (`Blocks` = solid building shells, `Art` = the rest) | seconds |
| `BuildNature.build()` | `Workspace.Map.Nature`: trees and boulders, one model per 512-stud cell | seconds |

Each tool removes its own earlier output first, and gives the same result every run.

## Checks

- Text map of the plan (land, pads, roads) before any terrain was written.
- Road gradients: steepest 0.11 (11 studs up per 100 along).
- Terrain against roads: 4,968 probes across the three roads, none with terrain above the road surface.
- Screenshots: island from above, Harborside quays, hills, road junctions, the old town (quay, marina, stairways,
  hotel, plaza), the Downtown skyline at night.
- Playtest: 22 services and 22 controllers boot with no errors; standing on a coast road reports Asphalt underfoot;
  the minimap shows the coast roads.
- Studio unit tests: 251 pass, 7 of them new (`Island` spec: pads flat, sea at the quays, road ends level with the
  streets, gradients, road beds).

## Numbers

- Terrain: 1,894 chunks written, 1,642 skipped as open sea.
- Coast roads: 1,658 segments, 3,507 parts.
- Old town: 6,531 parts, 75 houses, 33 night lamps, 24 boats and a yacht.
- Nature: 3,586 trees, 65 boulders, 13,054 parts.

## Not done

- Traffic and pedestrians do not use the coast roads or the old town.
- The old town has no shops, robberies or spawn points yet; it is scenery you can walk and drive through.
- The South Coast road ends at the old town’s west paving, not on a marked street.
