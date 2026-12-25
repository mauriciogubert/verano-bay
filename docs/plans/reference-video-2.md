# Reference video 2: movement, animation and guns (2026-12-20)

Source: a 452 s recording of another Roblox game (its 16-stage tutorial, then a match), studied frame by
frame at 0.1 s. Notes per time range: scratchpad `analysis/r5_*.md` (not in the repo). This file is the
contract the implementation follows. Genre and mechanics only: no names, maps or art from that game.

Angles: arms and legs 0 = hanging, 90 = straight forward, 180 = straight up, negative = behind.
Torso pitch + = forward. "s" = seconds. Ref px = pixels of a 480-wide frame (scale by viewport width / 480).

## 0. Shared contract (all workstreams)

- **Weapon classes** live in `Config/Weapons.luau` (`def.class`, done): `pistol` (P9, STUN), `revolver`
  (RV6, new), `rifle` (MX, K7), `sniper` (SR1, new), `shotgun` (R12), `grenade` (FRAG, new).
  `Weapons.longClasses` = rifle, sniper, shotgun. Nobody keeps a private id-to-class table any more:
  read `Config.list[id].class`. Unknown id = unarmed.
- **Crosshair numbers** per weapon: `def.cross` (rest, move, aim, perShot, max, recover, hideStill), in ref px.
- **Sniper scope steps**: `def.scope = { 25, 9 }` (field of view per step). K7 is no longer scoped.
- **Grenade numbers**: `def.grenade` (speed, radius, fuse, maxFlight).
- **New movement states** (append to `Movement.names`, in this order after the existing eight):
  `WallRun`, `Sidestep`. The ledge grab reuses `Vault` with `VaultKind = "mantle"` (the remote and
  server already carry it). Names stay letters only, at most 8 characters.
- **Attributes**
  - Player: `LocalMove`, `LocalVaultKind` (existing). New: `LocalWallSide` (-1 wall on the left, 1 on the
    right, 0 none), `LocalStepSide` (-1 left, 1 right), `ShoulderSide` (1 right shoulder, -1 left),
    `LocalThrowAt` (os.clock() of a grenade release), `LocalPumpAt` (unused by anyone but the animator,
    os.clock() when a shotgun pump starts; WeaponController sets it 0.15 s after each shotgun shot).
  - Character (replicated by the server): `MoveState`, `VaultKind` (existing). New: `ThrowAt`
    (workspace:GetServerTimeNow() of a grenade release, set by the server on a valid throw).
  - Other characters infer wall side and step side themselves (ray to each side / velocity sign).
- **Body facing** (WeaponController owns `AutoRotate` and root yaw, as today):
  - aiming, firing (within 0.4 s of a shot) or holding a grenade, or state Sidestep: face the camera yaw.
  - moving (horizontal speed >= 1) otherwise: face the travel direction, unless travel is more than 110
    degrees from the camera's forward, in which case face the camera (back-pedal).
  - standing still: face the camera yaw.
  - turn with time constant 0.07 s, max lag 40 degrees from the target as today (`bodyYawMaxLag`).
  - Slide, Dive, Prone, Vault, WallRun: MovementController owns the body (`BODY_OWNED`).
- **Keys** (Input Action System, as today): Sprint LeftShift (hold); Jump Space; Crouch / slide C;
  Roll / dive **F** (was Q; ButtonR3 stays); shoulder swap **Q pressed twice within 0.35 s**
  (gamepad: DPadRight once); sidestep **A or D pressed twice within 0.3 s**; aim right mouse; fire left
  mouse; reload R; sniper scope zoom step: mouse wheel up / down while scoped.

## 1. Animation (AnimController, Clips, Stance, NpcClips)

**Idle, unarmed.** Torso and neck exactly upright (root pitch 0, neck 0; today's hunch is wrong). Arms
hang at 0, roll 3 (barely off the body). Breathing loop 2.0 s: arms +-2 deg, root bob 0.05 stud.
Unarmed arms are NEVER overridden by a stance: the clip's arms show (today the right hand is raised).

**Walk** (all directions; the body turns to face travel, back-pedal uses WalkBack). Cycle 1.05 s at walk
speed 16, so `stride = 17`. Arms swing +32 / -32 in opposition, no spread (armRoll 0). Legs +-28. Root
pitch 0, no twist (yawAmp 2), roll 2, bob 0.05 down / 0.05 up, neck 0. Start reaches full swing in 0.3 s;
stop back to hanging in 0.3 s. Travel lean at walk speed must stay under 5 deg total.

**Run (sprint).** Cycle 0.52 s at sprint speed 25, so `stride = 13`. Arms pump hard: forward +100 (hand at
head height), back -75, spread roll 15. Legs forward +45, back -60 with the push-off kick -65 (rear leg
near flat). Torso lean total about 18 (clip root pitch 12 plus travel lean), twist yawAmp 15, roll 7, bob
0.12. Neck 0 (head looks forward, so the neck counters the lean). Blend in 0.15 s, out 0.25 s.
WalkBack: same as walk at cycle 1.0 s, arms +-30. Strafe clips stay for armed back-pedal only.

**Jump and fall (AirUp / AirDown, sprint jump the same).** Takeoff 0-0.2 s: right arm +140 forward-up,
roll 30; left arm -30. Apex 0.25-0.45 s: both arms out sideways in a T: pitch 15, roll 85. Descent: arms
down to roll 25. Torso upright (0-5). Legs straight and together, one leg 15 back at takeoff. Landing:
arms to hanging in 0.2 s, no dip. Stepping off a ledge (falling with no jump): T arms (pitch 10, roll 80).

**Crouch.** Root pitch 40 forward, root down so the head drops one head height (about 1.3 studs), arms hang
world-vertical (arm pitch +40 relative to the torso), legs folded forward under the body, body yaw +20 to
the right of the camera. Enter in 0.08 s (a near cut), leave in 0.25 s. Crouch-walk: same upper body,
legs short steps, cycle 0.9 s, arms swing +-6.

**Roll (F on the ground while moving), 0.5 s.** Forward somersault, root pitch 0 -> 360 at constant rate,
body sinks 1.5 studs at mid-roll. Entry 0-0.1 s: torso 15 forward then both arms straight out sideways
(roll 80, pitch 20). Inverted (0.2-0.3 s): legs straight and together, arms in beside the head (pitch 170).
Exit 0.4-0.5 s: low crouch (root down 0.8, pitch 30), arms 30 forward; rise to standing over 0.2 s more.

**Slide (C while sprinting), about 1.0 s.** On the BACK, feet first: torso tilted 80 back (TILT.Slide
handled by MovementController's physical tilt; the clip supplies the rest), legs straight and together
forward, right arm across the chest (pitch 70, roll -60), left arm out by the head (pitch 150, roll 40).
Enter in 0.15 s. Exit: snaps straight back to the run in 0.08 s.

**Dive (F in the air).** Takeoff 0-0.2 s: torso 30 forward, right arm +140, left out to the side. Flight:
whole body a horizontal plank face down (MovementController's tilt), head in line, legs straight back and
together, arms wide: a 1.2 s loop between straight out to the sides (pitch 90 relative to body down,
i.e. roll 90) and swept forward (pitch 130, roll 70). Armed with a long gun: both arms straight ahead
(pitch 170) with the gun along the body. Landing without F held: lies flat (Prone) then gets up on its
own after 0.8 s (see movement). Landing with F held: Roll (somersault above).

**Ledge grab (Vault, VaultKind "mantle"), total 0.9 s.** 0-0.15 s hang: both arms straight up (pitch 175,
roll 5), body straight against the wall, legs hanging. 0.15-0.35 s pull: right arm 90 (forearm on the
top), left arm 120, root pitch 0 -> 70, rising. 0.35-0.6 s over the top: root pitch 70 -> 35, arms 30 down,
legs tucked (pitch 70). 0.6-0.9 s: crouch (root pitch 35, down 0.8) to standing.

**Wall run.** Whole body rolled 35 deg with the feet toward the wall and the head away
(root roll = -35 * wallSide; wallSide 1 = wall on the right). Torso pitch 10 forward. Legs alternate,
step 0.25 s (cycle 0.5 s), legs +-40. Outside arm (away from the wall) hangs world-vertical: relative
to the rolled body that is roll 35 outward, pitch 10, swing +-10. Wall-side arm pitch 30, roll 10.
Enter in 0.2 s; leave into the run or fall pose in 0.15 s.

**Sidestep, 0.3 s.** 0-0.1 s: two-hand holds break: gun arm drops to pitch 15, off arm drops and spreads
roll 30. 0.1-0.2 s: root roll 30 into the travel side (sign = step side), root down 0.6, trailing arm out
opposite (roll 60), trailing leg out 25. 0.2-0.3 s: back to the hold. Body keeps facing the camera.

**Holds by class (upper body; legs always come from the base clip).**
- `pistol` (P9): "held in the middle". Right arm straight forward, pitch 90 + aim pitch, adducted 10
  inward, steady (no swing). Left arm free: plays the clip's arm. Sprint: right arm forward but pumping
  between 70 and 95 with the stride. Draw: 0.15 s muzzle-up flick (pitch 150) then level.
  Fire: no visible arm kick beyond today's recoil add.
- `revolver` (RV6): barrel up beside the head. Right arm pitch 145, roll 9 out; the gun points up the arm
  (grip rotated so the barrel continues the arm line). Idle loop 2.4 s: rises over 0.9 s, falls over
  1.5 s, +-5 deg, muzzle wobble 10 deg. Walk / run: arm stays up, run drops it to 130 and rocks +-5 per
  step. Left arm free (clip arm), spread 15. Draw 0.4 s: arm sweeps 30 -> 90 -> 150 with a small
  overshoot. Aim or fire: arm drops to 90 level in 0.1 s, returns up over 0.3 s after the shot / aim end.
- `rifle` (MX, K7): low-ready muzzle DOWN in front: right arm pitch 60, roll 30 out; gun pitched 65 below
  horizontal (grip rotation); left arm does NOT hold the gun: it hangs (pitch 0, roll 8) and swings with
  the stride when walking (+-30). Sprint: gun high across the chest muzzle up-forward: right arm 75,
  roll -15 (inward); left arm pumps -35..+20. Aim and hip fire: shouldered, both arms forward (right 88,
  roll -10; left 85, roll -25), gun horizontal along the line of sight; hip fire snaps up within 0.1 s and
  drops back 0.25 s after the last shot. Jump: high port, gun raised to head height (right arm 110).
- `sniper` (SR1): carried across the chest, both forearms together on the right: right arm 70, roll -10;
  left arm 75, roll -35 (reaching across); muzzle 12 above horizontal. Aim: shouldered like the rifle.
- `shotgun` (R12): high-ready, both forearms raised in front of the chest, barrel 55 above horizontal
  (right arm 100, roll -15; left arm 95, roll -30). Aim and fire: forward hold, right 90, left 88 roll -30.
  After each shot: pump 0.5 s (gun rotated across the body then back), then high-ready again.
- `grenade` (FRAG): right arm up-forward pitch 130 holding the grenade, rock steady (no swing); left arm
  is the clip arm. Torso pitches forward with the look pitch (up to 40). Throw (underarm windmill), 1.15 s
  from `LocalThrowAt` / `ThrowAt`: 0-0.1 s arm tilts out to roll 60; 0.1-0.25 s arm out sideways
  horizontal (pitch 10, roll 90); 0.25-0.5 s arm down and back (pitch -45), held; 0.5-0.7 s swings
  through down-forward to horizontal forward (release at 0.65 s); 0.7-0.95 s follow-through up to 135,
  left arm back -40, torso twists 15; 0.95-1.15 s back to the hold.

**NPCs.** Walks: arms +-30, no spread, no forward lean, cycle near 1.05 s. Runs: the sprint above
(arms +100 / -75, spread 15, lean about 18, cycle about 0.55 s). Armed NPCs: pistol class hold (arm
forward), not the old raised hand.

## 2. Movement (Logic/Movement, Config/Movement, MovementController, MovementService)

- Dive and roll move from Q to **F**. Q is freed for the shoulder swap.
- **Roll**: F on the ground while moving (unchanged otherwise, 0.5 s). Ground F while standing still: no-op.
- **Dive**: F in the air (as today). **Dive roll**: if F is still held when the dive lands, Roll; if not,
  Prone, and that Prone stands up by itself 0.8 s after landing (a "diveLand" prone). Add a held flag
  `diveHeld` to `Input`.
- **Normal jumps clear low cover**: no automatic vault on a ground jump any more (the reference jumps the
  waist-high sandbags with a plain jump). Remove the ground scan trigger.
- **Ledge grab**: while airborne (any state), a SECOND jump press scans the wall ahead (MoveDirection, or
  look direction when not moving): a near-vertical wall within 3 studs whose top is between 1 stud below
  and 3.5 studs above the head, with headroom on top. Success: Vault with VaultKind "mantle" for 0.9 s,
  the body moved up and over along the plan (hang 0.15 s against the wall, then up and onto the top).
  The jump debounce (0.2 s) must not eat the second press: the second press needs only 0.15 s after
  takeoff.
- **Wall run** (new state `WallRun`): airborne after a jump while Sprint is held and moving forward,
  with a near-vertical wall (|normal.Y| < 0.3) within 2.5 studs to the left or right whose normal is
  within 35 deg of perpendicular to the travel direction. Runs along the wall tangent at sprint speed
  (25) with zero vertical speed for up to 1.7 s. Ends when: time is up, the side ray misses (wall
  ends), forward is released, grounded, or Jump is pressed (jump off: 18 up and 14 away from the wall,
  then airborne). Then normal falling; landing goes to Sprint if still held. Cooldown 0.4 s before the
  next wall run. Physics: PlatformStand rig with a full 3D LinearVelocity (not the Plane mode, which
  lets gravity act) and AlignOrientation facing along the wall. Set `LocalWallSide`.
- **Sidestep** (new state `Sidestep`): A or D pressed twice within 0.3 s, grounded, in Walk, Sprint or
  Crouch, not in a cooldown: dash 5 studs sideways relative to the camera right vector in 0.3 s
  (speed about 17, easing out), body keeps facing the camera, cooldown 0.7 s. Set `LocalStepSide`.
- **Slide**: duration 1.0 s (was 0.85) with most of the deceleration in the first 0.4 s; it must pass under
  a wall gap 3 studs high: lower the collision (HipHeight or a smaller collider) while sliding and do
  not stand up while something is overhead (ray up 3.5 studs from the root): keep sliding at end speed
  until clear, up to 1.5 s, then Crouch.
- Crouch enter as fast as the animation (no change needed in logic).
- Server: `Movement.names` gains `WallRun`, `Sidestep` (both <= 8 letters); nothing else changes.

## 3. Camera feel (Config/Camera, Logic/CameraFeel, CameraFeelController)

- No horizon roll in any state: every roll number 0 (keep the code path, set the config to 0).
- No blur: `blurSprint` 0, `blurPerYawRate` 0. Depth of field stays.
- Field of view: base 70 (the reference looks near 70). Sprint does NOT widen it (`sprintFov` = base).
  Aiming narrows it by 12% (`aimFovScale` 0.88). Sniper scope uses the weapon's `scope` steps.
- Distance: normal 3.6. Sprint pulls the camera back to 1.4x (5.0) in 0.15 s, back in over 0.35 s
  (separate in/out time constants). Aiming pushes it in to 1.9 (the character doubles in size), in 0.25 s,
  out 0.3 s. Hip fire does NOT push in (remove the fire zoom). Dive 6.0, wall run 3.0, ledge climb 4.5.
  Crouch: camera drops with the body (already via `lowOffsetY`), distance 3.6. Slide: low (`lowOffsetY`
  Slide = -1.6), distance 3.6.
- Recoil kick: rifle about 1.3 deg per shot that recovers; sniper hip about 7 deg back in 0.4 s (already
  `recoilDeg` based; keep `kickPerRecoilDeg` 1.0, `kickMax` 8).
- Camera lag on turns stays (the reference crosshair drifts up to 40 ref px in fast turns).
- New states default sensibly (WallRun, Sidestep).

## 4. Guns, client (WeaponController, Logic/Aim)

- **Crosshair**: thin white ring, 1.5 px stroke, broken into 4 arcs (4 gaps of 18 deg), no dot, ALWAYS
  at the screen centre (not the barrel projection). Hidden unarmed and with a grenade. Diameter in ref
  px (scale viewport width / 480): base = lerp(rest, move, clamp(speed / 16, 0, 1)), or `aim` while
  aiming (aim-in eases over 0.3 s); plus bloom; sniper with `hideStill` shows nothing below speed 1
  unless bloomed. Bloom: + `perShot` per shot, capped at `max` minus base, decays linearly to 0 over
  `recover` s after the last shot. Sidestep adds 20. Colour white at 0.85 opacity; red tint over a
  humanoid (keep).
- **Accuracy follows the ring**: each bullet direction gets a random offset inside the ring's radius
  converted to degrees (radius px / pixels per degree, pixels per degree = viewport.Y / FieldOfView).
  Pellet weapons keep their pellet cone on top.
- **Aim**: right click; camera push-in and FOV belong to the camera feel. Shoulder offset as today.
- **Hit marker**: small X (12 ref px) at the ring for 0.15 s, white, yellow on a hit, red on a
  headshot / kill (today: one colour).
- **Scope (sniper)**: replaces the K7 rule. Overlay: black mask, clear circle 0.93 of the viewport height,
  3 px dark rim, 1 px black hairlines across, thick 3 px posts from the rim to 0.35 of the radius on the
  left, right and bottom (none on top), small ticks, a 2 px red centre dot. Scope-in: 0.2 s fade in with
  the image blurred (Blur 12 -> 0 over 0.35 s) while the FOV eases to the step; wheel steps between
  `scope` steps (blur pulse on each step). Bars and ammo hidden while scoped. Scope-out 0.3 s.
- **Shoulder swap**: Q twice within 0.35 s flips `ShoulderSide`; the X offset eases to the mirrored side
  (time constant 0.12 s). Bound in an always-on InputContext (not the Weapon one).
- **Body facing**: the rule in section 0.
- **Ammo HUD**: bottom right: big thin number (current magazine, about 36 px tall at 1080p) with the
  weapon name and reserve in small text to its right; the name is enough, no silhouette image.
- **Grenade tool**: the Weapon context's fire / aim / reload do nothing for class "grenade" (the grenade
  controller owns it). No crosshair.
- **Shotgun**: set `LocalPumpAt` 0.15 s after each shot.
- **Sniper**: `rpm` 40 bolt; ammo 1 per magazine as configured.

## 5. Guns, server and grenade (WeaponService, Remotes, GrenadeController, Fx)

- **Slung long guns**: each owned long gun (class in `longClasses`) that is not in the hands shows on the
  character's back: diagonal, 45 deg, muzzle up past the LEFT shoulder (about half a head above it),
  stock down by the RIGHT hip, flat against the back, 0.15 stud off it. Only the first such gun in
  `Config.order` order if several (the reference shows one). Server-built visual clone of the weapon
  skin (or the graybox handle), welded to the Torso, every part `CanCollide/CanQuery/CanTouch = false`,
  `Massless = true`. Equipping it hides the back copy; unequipping shows it again.
- **Grenade**: a Tool like the others (WeaponId "FRAG", `Mag` 1, `Total` = grenades owned). Aim with the
  look; one LEFT CLICK throws. Client (new GrenadeController):
  - while FRAG is equipped: draw the aim arc every frame: 11 white dots (5 px near the hand down to 2 px,
    0.6 opacity) along the ballistic path from the right hand with speed `grenade.speed` along the camera
    look direction raised by 8 deg, gravity `workspace.Gravity`, until it hits; plus a flat yellow glowing
    disc (2 studs wide) on the landing point.
  - throw on left click if `Mag` > 0 and not within `reloadSeconds` of the last throw: set
    `LocalThrowAt`, wait 0.65 s (the animation's release), then send remote `ThrowGrenade(origin,
    velocity)` and draw a local projectile copy.
  - remote `GrenadeFx(userId, origin, velocity, blastPos, blastDelay)` from the server: other clients draw
    the same flight and the explosion.
- **Server**: `ThrowGrenade` (c2s, reliable, rate 2/s burst 3): checks the FRAG tool is equipped, alive,
  not downed/jailed/passive/seated, `Mag` >= 1, interval >= reloadSeconds, origin within 6 studs of the
  head, speed <= grenade.speed * 1.05. Spends one, sets the character attribute `ThrowAt`, simulates the
  ballistic path by stepped raycasts (1/60 s steps, excluding the thrower) up to `maxFlight`, explodes
  `fuse` s after the first hit: damage `damage` to every humanoid within `radius` with line of sight from
  the blast (full inside half the radius, falling to 25% at the edge), through the same damage path as
  bullets (`applyHit`-like: players with armor and heat rules, officers, pedestrians, clerks, cars take
  vehicle damage). Broadcast `GrenadeFx` to players within 350 studs. The magazine refills from `Total`
  after `reloadSeconds`.
- **Explosion FX** (shared Fx module): orange sparks 0.1 s, then an orange-yellow fireball (about 5 studs)
  for 0.25 s that fades, a light flash, and a short camera shake for the local player within 30 studs.
- Remotes go in `Net/Remotes.luau` following the existing schema rules (c2s have args and rate, s2c none).
