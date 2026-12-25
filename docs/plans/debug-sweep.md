# Debug sweep (2026-12-20)

Five readers each took one part of the game (movement and animation, camera and weapons, vehicles, NPCs and police, world and HUD) and listed defects. A second reader then tried to refute each one against the code. 21 findings came back: 16 confirmed and fixed, 4 refuted, 1 left alone on purpose.

## Fixed

| Where | What was wrong | Fix |
|---|---|---|
| `Logic/Movement` | A crouch entered with sprint still held lasted one frame, so cancelling a slide into a crouch never worked. | `sprintLatch`: sprint held since before the crouch does not end it; a fresh press does. |
| `Logic/Movement` | Crouch pressed in the air during a sprint-jump started a slide in mid-air. | Sprint to Slide now needs the ground. |
| `MovementController` | The DIVE touch button sat on top of SPRINT (54 of 64 px). | DIVE moved to `(1, -330, 1, -170)`. |
| `AnimController` | The stance overwrote the Vault and Mantle clips' arms, so a mantle never reached for the ledge. | The clip's arms win during a Vault; both arms during a mantle, gun or not. |
| `MovementController`, `MovementService`, `AnimController` | Other players always saw the short vault clip, even for a ledge climb. | The client sends `Mantle`; the server keeps `MoveState = "Vault"` and sets a `VaultKind = "mantle"` attribute. Checked live. |
| `CameraFeelController` | The shot kick was written whole every frame; the default camera keeps its look direction, so the kick piled up. | Only the change in kick since last frame is written. |
| `CameraFeelController` | The field of view stayed zoomed while downed or dead. | It eases back to the base value. |
| `VehicleService` | A dented lot car at full health never reset. | A `Crumple` attribute counts as damaged for the lot-return timer. |
| `VehicleService` | `checkLot` added cars to the table it was looping over. | It loops over a snapshot. |
| `RobberyService` | A scheduled site (jeweller, bank) reopened the moment a late robbery ended. | `finish()` moves `opensAt` past now. |
| `RobberyService` | `StepsLeft` counted steps closed by their group. | It uses `settled()`. |
| `ClerkService` | A clerk could be threatened while the store was cooling down or closed: Heat and a 120 s hold multiplier for nothing. | Threats are ignored in `COOLDOWN` and `CLOSED`. |
| `ClerkService` | A downed clerk whose respawn kept failing retried and warned every second. | The `down` branch honours `nextTryAt`. |
| `TeamService` | Spike deploy took `.Unit` of a zero vector when the officer's root pointed straight up or down. | Falls back to a flat direction. |
| `HealthService` | A failed character build left the player with no character until they rejoined. | Three tries one second apart, then another round every 5 s while the player is in the game. |
| `PedestrianService` | A pedestrian that cowered at a red light walked into traffic when the cower ended. | It goes back to waiting and crosses when the signal allows. |

CI also failed on the previous push: Selene flagged two identical branches in the crouch logic and six `UDim2.new` calls in `FeedbackController`. Both are fixed.

## Left alone

- **Clerk and driver knockdowns add Heat twice** (once at once, once more if a witness still sees the shooter). `docs/plans/npc-carjack-police.md` asks for exactly that, so it stays.

## Refuted

- `WeaponService` lines 226 and 456, `CarjackController` line 85, `MovementService` line 66 (stale state after respawn): the second reader showed each was already handled.

## Checks

- Studio unit tests: 253 passed, 0 failed (two new Movement tests cover the crouch latch and the air slide).
- Playtest: 22 services and 22 controllers boot, no errors in the output. At Heat 3 three units were dispatched and the player was busted on foot within 30 s.
- Poses on a line of test dummies (rifle idle, walk, sprint, crouch, rifle and pistol firing, mantle, roll, unarmed idle, vault): no broken limbs.
- Grass through roads: 1,375 probes under the coast-road slabs found no Grass voxels; street-level screenshots of city streets and coast roads show clean asphalt.

## Not checked

- The fixes for the touch button, the camera kick and the field of view were not exercised by hand: no touch device, and the playtest character was not made to fire or go down for them.
- The mantle arm blend was not watched in motion.
