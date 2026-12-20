# Combat and movement rework (between Phase 4 and Phase 5)

The user asked for the gun and movement feel of three reference clips: an over-the-shoulder
shooter where the crosshair floats to wherever the barrel really points ("physical aim"),
with sprint, slide, dive to prone, roll on landing and vault/mantle, light blood and
ragdolls. This plan builds that on the existing game. It is genre mechanics only: no names,
art, UI layouts or assets from the clips.

## Decisions (2026-12-19)

- **Blood: light.** Small blocky red hit particles and a small ground splat that fades in a
  few seconds. No pools, no gore. Roblox rates light blood as Moderate, so the label target
  stays. GAME_PROMPT section 3 is updated to match. A Config flag turns it off.
- **Camera: over the shoulder whenever a gun is out.** The character faces the camera yaw,
  the mouse is locked, and the crosshair is drawn where the barrel points. Right mouse / L2
  tightens the shot (FOV 50); the K7 rifle gets a scope (FOV 18) instead. Unarmed and driving
  keep today's camera.
- **Moves: sprint, slide, dive to prone, roll on landing, vault and mantle.**
- **Built on the classic Humanoid, not the Character Controller Library.** Roblox recommends
  CCL for new games, but it is a Studio beta the user must switch on, and the game's cars
  (VehicleSeat occupants), the downed ragdoll, pedestrians and police all rely on Humanoid.
  Revisit when CCL leaves beta. Recorded in DECISIONS.md.
- **Body orientation is physical, limb poses are procedural.** Slide, dive and prone tilt the
  whole character assembly with an `AlignOrientation` (PlatformStand on), so the root CFrame
  that replicates puts the hitboxes in the same place on every machine and the server's
  re-cast hits what shooters see. Arms, legs, neck and the roll spin are `Transform` offsets
  applied every frame on each client (`joint.Transform = offset * joint.Transform` in
  `RunService.PreSimulation`). Never write `C0`/`C1`. Joints are found by name and may be
  `Motor6D` (R6) or `AnimationConstraint` (R15); both have `Transform`.
- **No animation assets exist yet**, so every pose is procedural.
- `StarterPlayer.EnableMouseLockOption = false` in the place so Shift is free for sprint
  (set by the main session through Studio, not Rojo).

## Interfaces between the three work groups (fixed: build against exactly these)

Remotes (added to `src/shared/Net/Remotes.luau` by group A):

| Name | Dir | Reliable | Args / payload | Rate |
|---|---|---|---|---|
| `MoveState` | c2s | yes | `{ type = "string", maxLen = 8 }` one of `Walk Sprint Slide Dive Prone Roll Vault` | 8/s, burst 12 |
| `AimPitch` | c2s | no | `{ type = "number", min = -1.6, max = 1.6 }` radians | 12/s, burst 16 |
| `ShotFx` | s2c | no | `(shooterUserId: number, origin: Vector3, hits: { { pos: Vector3, kind: string } })`, kind `"flesh" | "world" | "none"` (stun-gun hits on a humanoid count as `"world"`: no blood) | n/a |
| `DownedFeed` | s2c | yes | `(victimName: string)` sent to the attacker when their hit downs a player | n/a |

Attributes:

| Attribute | On | Set by | Meaning |
|---|---|---|---|
| `MoveState` (string) | character | server (MovementService, from the remote) | replicated state for other clients' poses |
| `AimPitch` (number) | character | server (MovementService, from the remote, rounded to 0.01) | replicated aim pitch for other clients' poses |
| `LocalMove` (string) | LocalPlayer | MovementController, client only | the local state, read instantly by WeaponController and PoseController |
| `LocalAimPitch` (number) | LocalPlayer | WeaponController, client only | the local barrel pitch for the local pose |
| `Aiming` (boolean) | LocalPlayer | WeaponController, client only | right mouse / L2 held; blocks sprint |
| `LocalShotAt` (number, os.clock) | LocalPlayer | WeaponController, client only | the local player's last shot, keeps a sprinting gun raised |
| `FxShotAt` (number, os.clock) | other characters | EffectsController, client only, on each ShotFx | the same for other players |
| `WeaponId` (string) | the equipped Tool | already set by WeaponService:buildTool (group B verifies the name) | which weapon class to pose |

Shared client effects (group C, `src/shared/Fx/`): `Fx/Tracer.draw(from, to)`, `Fx/Muzzle.flash(attachment: Attachment?, at: Vector3)`,
`Fx/Blood.burst(position, normal)`. WeaponController (group B) calls them for the local
player's own shots; EffectsController (group C) calls them for everyone else's `ShotFx`.

## Group A: movement

Files: new `src/shared/Config/Movement.luau`, new `src/shared/Logic/Movement.luau`, new
`src/client/Controllers/MovementController.luau`, new `src/server/Services/MovementService.luau`,
`src/shared/Net/Remotes.luau`, new `tests/studio/Movement_spec.luau`, new
`tests/unit/Movement.spec.luau`, `tests/studio/Run.luau` and `tests/unit/run.luau` (add both
`Movement` and `Aim` to the spec lists; group B writes the Aim specs).

Config/Movement (starting numbers): walk 16, sprint 25, aimWalk 11; slide minEntrySpeed 18,
boost 1.25, duration 0.85 s, endSpeed 10, cooldown 0.5 s; dive forward 36, up 18, minAirTime
0.25 s; prone crawl 4.5, standUp 0.45 s; roll duration 0.5 s, speed 22, fallSpeedForRoll 55;
vault maxHeight 4.5, mantle maxHeight 7, reach 3.2, maxDepth 3, vaultTime 0.35 s, mantleTime 0.5 s.

Logic/Movement: a pure state machine with no Roblox calls, so Lune can test it.
`Movement.step(state, input, sensors, dt) -> (newState, events)`; states as above; inputs
`{ sprint, crouchPressed, jumpPressed, moving, aiming }`; sensors `{ grounded, speed,
fallSpeed, vault: "none" | "vault" | "mantle", blocked }` (blocked = downed, jailed, stunned,
seated or dead). Rules: Sprint needs sprint held, moving, grounded, not aiming. Crouch while
Sprint at speed >= minEntrySpeed and off cooldown -> Slide; crouch while Walk -> Prone; jump
during Slide -> Dive; Dive lands after minAirTime -> Roll if sprint held and moving, else
Prone; Prone + crouch or jump -> Walk after standUp; jump while grounded and vault sensor not
"none" -> Vault; landing with fallSpeed >= fallSpeedForRoll while moving -> Roll; Slide, Roll
and Vault end on their timers; blocked -> Walk at once from any state. Specs cover every
transition and the blocked override.

MovementController (client): owns its own InputContext (copy PhoneController's pattern;
Priority 500, Sink false). Sprint: LeftShift, ButtonL3. Crouch: C, LeftControl, ButtonB
(ignore ButtonB while `GuiService.SelectedObject ~= nil`). Jump through
`UserInputService.JumpRequest` (covers the touch jump button). Touch: SPRINT (toggle) and
CROUCH buttons inside the safe area, above the jump button, only when PreferredInput is
Touch. Sensors from the Humanoid and raycasts (vault: forward ray from the root at reach;
top found by a downward ray; clearance check above). Physics per state on the
HumanoidRootPart, all created on enter and destroyed on exit: Slide / Dive / Prone set
`PlatformStand = true` and add an `AlignOrientation` (OneAttachment) to tilt the body (slide:
pitched back about 70 degrees facing the slide direction; dive: pitched forward about 80
degrees; prone: face down, yaw following the camera) plus a `LinearVelocity` in Plane mode
for horizontal speed (slide decays from entry*boost to endSpeed; prone crawls from move
input); Dive starts with an impulse. Roll keeps the Humanoid upright with a short forward
`LinearVelocity`; the spin is visual (PoseController). Vault / mantle move the root along an
arc over vaultTime / mantleTime with PlatformStand on and the Torso and Head non-colliding,
then restore. Sprint sets WalkSpeed; Aiming sets aimWalk. Exiting any tilted state turns
PlatformStand off and puts the Humanoid in GettingUp. Abort to Walk and clean up when the
LocalPlayer's `Downed` attribute turns true, the Humanoid dies or sits (`Humanoid.SeatPart ~= nil`),
the LocalPlayer's `Jailed` attribute is true, or the player is stunned (LocalPlayer attribute
`StunnedUntil` is a number greater than `Workspace:GetServerTimeNow()`). WeaponService stuns by
setting WalkSpeed and JumpHeight to 0, so **never write WalkSpeed while stunned, downed or seated**;
only write it on a state change while unblocked, and write walk (16) when a stun ends. Sets `LocalMove` on the LocalPlayer and fires `MoveState` on every change.
Never touches PlatformStand while Downed (HealthService's ragdoll owns it then).

MovementService (server): validates `MoveState` against the allowed list, sets the
character's `MoveState` attribute; `AimPitch` -> character `AimPitch` attribute rounded to
0.01, ignoring a dead or missing character. Clears both on CharacterAdded. Per-player state
cleared on PlayerRemoving.

## Group B: physical aim, camera and poses

Files: new `src/shared/Logic/Aim.luau`, `src/shared/Config/Weapons.luau` (add `recoilDeg` per
weapon: P9 1.2, MX 0.7, R12 3.5, K7 0.9, STUN 1.0; and aim constants), 
`src/client/Controllers/WeaponController.luau`, new `src/client/Controllers/PoseController.luau`,
new `tests/studio/Aim_spec.luau`, new `tests/unit/Aim.spec.luau`.

Logic/Aim (pure): critically damped spring for a direction (stiffness 22, damping ratio 0.8,
step function taking dt), sway offset from speed (amplitude in degrees: 0.6 walking, 1.6
sprinting, 0.2 prone, 0 still) as a function of time, recoil kick (pitch up by recoilDeg, yaw
random within +-30 percent from a supplied Random-like source) that decays. Specs: spring
converges, sway stays within its amplitude, recoil decays to zero.

WeaponController: with a gun equipped and not seated: `Humanoid.CameraOffset` = (1.6, 0.6, 0),
MouseBehavior LockCenter, `CameraMaxZoomDistance` clamped to 10 (restore the previous value
on unequip), `AutoRotate = false` and the root's yaw set to the camera yaw each frame unless
`LocalMove` is Slide, Dive, Prone or Vault (MovementController's AlignOrientation owns the
body then). The aim target is the camera ray's hit point (touch assist applied there); the
barrel direction springs toward it, plus sway and recoil. Shots fire from the Tool's muzzle
attachment along the barrel direction; send `FireWeapon(id, muzzlePos, barrelDir)` (the server
already accepts an origin within 6 studs of the head with no wall between). The crosshair is
a small circle drawn at the screen projection of the barrel ray's hit point, hidden when
behind the camera; its size grows with sway. Right mouse / L2: FOV 50 and a tighter offset;
K7: a scope overlay (black frame with a clear circle and thin cross lines) and FOV 18. Sets
`Aiming` and `LocalAimPitch` on the LocalPlayer; fires `AimPitch` at most 10 times a second
when it changed by more than 0.02. Calls `Fx/Tracer.draw`, `Fx/Muzzle.flash` and, for a
local hit on a humanoid, `Fx/Blood.burst` (replace the current local tracer / muzzle code).
Sprinting lowers the gun (pose only); firing is allowed in every state.

PoseController (client): every PreSimulation, for each character within 150 studs of the
camera (and skipping when `Animator.EvaluationThrottled` is true where the property exists),
apply `Transform` offsets from: armed weapon class (one-handed P9 and STUN: right arm raised
to the aim; two-handed MX, R12, K7: both arms toward a point ahead), aim pitch (the local
player's `LocalAimPitch`, others' `AimPitch`), neck pitch at half the aim pitch, and the move
state (local `LocalMove`, others' `MoveState`): Sprint leans 10 degrees and lowers the gun
unless fired in the last 0.4 s; Slide raises both legs forward; Dive and Prone keep arms
forward; Roll spins the RootJoint 360 degrees forward over 0.5 s from the moment the state
began. Characters without the joints are skipped. Characters whose player has `Downed == true` (player attribute) are skipped (the
ragdoll owns them; HealthService disables the Motor6Ds then).

## Group C: hit effects, blood and the downed feed

Files: new `src/shared/Config/Fx.luau` (`blood = true`, `maxSplats = 40`, `maxCubes = 120`,
`fxRadius = 350`), new `src/shared/Fx/Blood.luau`, `src/shared/Fx/Tracer.luau`,
`src/shared/Fx/Muzzle.luau`, new `src/client/Controllers/EffectsController.luau`,
`src/server/Services/WeaponService.luau`, `src/server/Services/HealthService.luau`.

Fx modules (client-side visuals, kept in one Workspace folder, no-collide with characters):
Tracer: a thin neon line part from `from` to `to`, fading over 0.08 s. Muzzle: a short
PointLight and flash part at the attachment (or position) for 0.05 s. Blood (only when
`Config.Fx.blood`): 6 to 10 small dark-red cubes (0.25 to 0.45 studs) thrown along the normal
with spread, gravity on, fading over 1.2 s; plus one flat splat on the ground under the hit
(a raycast down up to 8 studs), 1.2 to 2 studs wide, fading over 6 s; FIFO caps from Config.
Cubes collide with the world only (a collision group registered once at load, not with
characters).

WeaponService: after a shot validates, build the per-pellet hit list from the server's own
re-cast (`flesh` when it hit a humanoid model, `world` for any other hit, `none` for a miss at
full range) and fire `ShotFx` to every other player within `fxRadius` of the origin (not the
shooter, who draws locally). Payload must stay under 1,000 bytes.

HealthService: when a player is downed by another player's hit, fire `DownedFeed` to the
attacker with the victim's DisplayName.

EffectsController: on `ShotFx`, draw a tracer per hit, a muzzle flash at the shooter's
equipped Tool muzzle when that character is present, and blood at `flesh` hits. On
`DownedFeed`, show "DOWNED <name>" in red, centered low on screen (inside safe insets), 2.5 s,
newest on top, at most 3 lines.

## Acceptance

- [ ] Studio unit tests pass, including the new Movement and Aim specs; CI (Lune, StyLua,
  Selene, Rojo build) green.
- [ ] Playtest, keyboard and mouse: gun out gives the shoulder camera and floating crosshair;
  shots land where the crosshair is; sprint, slide, dive to prone, crawl, stand, roll on
  landing, vault a low wall and mantle a ledge all work and recover to walking.
- [ ] Another client sees the poses (checked by reading the replicated attributes, since one
  MCP client cannot drive two players).
- [ ] Getting downed mid-slide or prone hands over cleanly to the ragdoll; driving still works.
- [ ] Hits show light blood that fades; DOWNED feed appears for the attacker.
