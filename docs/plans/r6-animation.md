# R6 animation: authored keyframe clips and a clip player

The user wants the moves to look like the reference clips: smooth and natural, on R6. Roblox's
animation generator only outputs R15, so the clips are authored as R6 keyframe data in this repo
and played by our own clip player on every client. No animation assets are uploaded. This
replaces `PoseController`'s fixed poses. Genre mechanics only: motion is written from what the
moves are (a slide, a dive), timed against the clips, never traced from them.

## What the clips show (studied frame by frame, 2026-12-19)

- **Camera:** close over the right shoulder. The character fills the lower-left third and the camera sits at about shoulder height, roughly 5 to 6 studs behind. It drops low with the body when sliding or prone.
- **Pistol hold:** aiming has both arms straight out toward the target, with the left hand meeting the right. Sprinting uses a compact low-ready: both arms angled down-forward about 45 degrees, gun at chest height.
- **Long-gun hold (MX, R12, K7):** aiming has the right arm toward the target and the left arm farther forward under the barrel. Sprinting uses high port: the gun runs diagonally across the chest, barrel up and to the left.
- **Run:** a big stride (legs about ±55 degrees), a torso lean of about 12 degrees, a small vertical bob, and a torso twist against the legs. The head stays level.
- **Firing while running:** the torso turns toward the target and the arms aim while the legs keep running.
- **Slide:** feet first, body leaning back. The lead leg is straight along the slide and the other is bent up. The arms keep aiming forward.
- **Dive:** the body is flat, arms straight out ahead with the gun, legs together behind with a small kick.
- **Prone:** face down, arms forward on the gun, head raised to look ahead, legs straight and slightly apart.
- **Roll:** a tucked forward roll that comes up into the run.

## Design (decided)

### Joints and the pose space

- **Joints.** R6 has `RootJoint` (HumanoidRootPart→Torso), `Neck`, `Left Shoulder`, `Right Shoulder`, `Left Hip` and `Right Hip`, all Motor6D. Only `Transform` is written.
- **Pose space.** Clips are written in an anatomical space, not raw joint axes. Every limb has `pitch` (raise forward and up, degrees), `roll` (out to the side, away from the body) and `yaw` (twist). The neck has `pitch` (look up), `yaw` (look left) and `roll`. The root has `pitch` (lean forward), `roll` (lean right), `yaw` (turn left) and `pos` (a Vector3 offset in studs, for the bob and the crouch dip). Zero everywhere is the default standing pose with arms down.
- **Calibration.** A single module, `src/shared/Anim/Rig6.luau`, converts anatomical angles to `Transform` CFrames for each joint. Its axis and sign table comes from an empirical calibration on a real R6 rig in Studio (Step 1 below), never from guesses.

### Clips

`src/shared/Anim/Clips.luau` holds the clips as data. Each clip has:

- `length` (seconds) and `loop` (boolean)
- `keys`: a list of `{ t, ease, pose }` entries
  - `t` is the time in seconds
  - `ease` is one of `"linear"`, `"sine"` (in-out), `"out"` (cubic out) or `"in"` (cubic in), and shapes the segment that starts at this key
  - `pose` is a partial table of joint → `{ pitch, roll, yaw }` plus `root.pos`
- Joints a clip leaves out are not driven by it.
- Locomotion cycles also have `stride`: the studs travelled per cycle. The player advances them by distance, not time, so feet don't slide.

### Clip player

`src/client/Controllers/AnimController.luau` replaces PoseController.

**Which characters.** Every character within 150 studs of the camera, in `RunService.PreSimulation`, skipping any character whose player is Downed.

**Base layer (full body).** One active clip, chosen from the move state (local `LocalMove`, others' `MoveState`), horizontal speed, the air state and armed or not:

| Situation | Clip |
|---|---|
| Walk, speed < 1 | Idle |
| Walk | Walk |
| Sprint | Run |
| Freefall or Jumping | Air |
| Slide | Slide |
| Dive | Dive |
| Prone, speed < 0.5 | Prone |
| Prone, moving | Crawl |
| Roll | Roll |
| Vault | Vault or Mantle |
| Landed hard without rolling | Land (one-shot) |

Changes crossfade over 0.18 s, Roll and Dive over 0.1 s.

**Upper layer (arms, neck, root yaw).**
- **Weight 1.** It runs whenever a gun is out, except while sprinting with no shot in the last 0.4 s. Sprinting with a gun uses the hold clip instead: `PistolSprint` or `RifleSprint`.
- **The aim pose is procedural**, so it tracks the aim exactly:
  - Arms: `pitch = 90 + aimPitchDeg`. Two-handed, the left arm yaws inward (pistol 28, long gun 38) and pitches 6 degrees higher on long guns.
  - Neck: pitch follows half the aim pitch.
  - Root: yaw turns toward the camera yaw when the body can't, capped at ±35 degrees, used while Prone, Slide and Dive.
- **Blending.** It fades in and out over 0.12 s. It replaces the base clip's arm and neck values, and adds its root yaw to the base.

**Additive layer.**
- **Recoil:** arms pitch up by `recoilDeg × 3` and decay with a half-life of 0.06 s.
- **Breathing:** root pitch ±1.2 degrees at 0.3 Hz while Idle.

**Writing the joints.** Each frame, compute the final anatomical pose, convert it through Rig6, and write it to the joints.
- **Blending with the default Animate tracks.** Keep the lastWritten / lastBase detection from PoseController. When our total weight on a joint is below 1, write `base:Lerp(ours, weight)`. At weight 0 (seated, swimming, climbing, unarmed and idle outside our states), restore the base once, so the default Animate script still drives sitting in cars, climbing and swimming.
- **Unarmed.** The base layer still plays Run, Slide, Dive, Prone, Crawl, Roll, Vault, Mantle, Air and Land, with the arms swinging. Walk and Idle also play unarmed, so the whole character moves one way.

**Speed sync.** Walk and Run phase advance by `horizontalSpeed × dt / stride`. Crawl does the same.

### Camera (WeaponController)

- **While armed:**
  - zoom is clamped to 4–6.5 studs
  - `CameraOffset` is (1.9, 0.45, 0)
- **While the move state is Prone, Slide or Dive:**
  - the offset's Y eases to −1.6 (Prone), −1.0 (Slide) or −0.8 (Dive)
  - the easing has a time constant of 0.12 s
- **Unarmed:** the camera is unchanged.

## Clip numbers (starting values, tuned later in playtests against the clips)

All angles are in degrees, in the anatomical space.

- **Idle** (loop, 3.0 s):
  - root pitch 0 → 1.2 → 0
  - legs roll ±4 (feet apart)
  - arms pitch 6, roll 6
  - head neutral
- **Walk** (loop, stride 9):
  - legs pitch ±30, opposite to each other
  - arms ±25 opposite their legs (unarmed)
  - root pitch 3
  - root pos.Y bob 0.06 at twice the step rate
  - root yaw ±4 against the legs
- **Run** (loop, stride 14):
  - legs pitch +55 / −45 (the forward leg reaches farther)
  - root pitch 12
  - root yaw ±6
  - root pos.Y bob 0.12
  - arms ±45 opposite (unarmed)
  - neck pitch −12 (keeps the head level against the lean)
  - keys at 0, 0.25, 0.5 and 0.75 of the cycle, `sine` easing
- **PistolSprint** (upper body, loop with Run):
  - both arms pitch 45
  - left arm yaw 30 inward, right arm yaw −10
  - a small ±3 pitch bob with the step
- **RifleSprint** (upper body):
  - right arm pitch 35, roll −15 (across)
  - left arm pitch 105, yaw 45 inward
  - bob ±3
- **Air** (loop, 0.6 s):
  - legs: one at +30, the other at −15
  - arms (unarmed) pitch 40, roll 25
- **Land** (one-shot, 0.25 s):
  - root pos.Y −0.5 at 0.06 s, back to 0 at 0.25 s
  - legs pitch 25 → 0
  - `out` easing
- **Slide** (loop, 0.4 s; the body is already tilted back about 70 degrees by physics):
  - right leg pitch 15 (along the slide)
  - left leg pitch 70, roll 12 (bent up)
  - neck pitch 55 (looks forward past the feet)
  - unarmed arms: pitch 30, roll 35 (balancing)
  - a ±2 jitter on the legs
- **Dive** (loop, 0.5 s; the body is already pitched forward about 80 degrees):
  - arms pitch 170 (straight ahead of the body)
  - legs pitch −8 with a ±6 scissor kick
  - neck pitch 60 (looks ahead)
- **Prone** (loop, 2.5 s; the body is already face down):
  - arms pitch 160, yaw 20 inward
  - neck pitch 70
  - legs roll ±8, pitch 0
  - breathing root pos.Y ±0.03
- **Crawl** (loop, stride 3):
  - legs alternate roll 8 ↔ 25 and pitch 0 ↔ 20
  - root yaw ±6
  - unarmed arms alternate pitch 140 ↔ 175
- **Roll** (one-shot, 0.5 s):
  - root pitch 0 → 360 forward (`sine`)
  - root pos.Y −1.2 at the middle
  - legs pitch 95 (tuck) from 0.05 s to 0.4 s, then 0
  - arms pitch 70
  - neck pitch −40 (tucked)
- **Vault** (one-shot, 0.35 s, side vault):
  - root roll 0 → 35 → 0
  - root yaw 0 → 25 → 0
  - legs roll 0 → 55 → 0 (swing to the side)
  - left arm pitch 0 → 60 → 0 (hand plant)
  - right arm keeps the upper layer
- **Mantle** (one-shot, 0.5 s):
  - arms pitch 165 → 40 (pull)
  - legs pitch 0 → 80 → 0 (knee up, then step over)
  - root pitch 0 → 20 → 0

## Steps

1. **Calibrate (Studio, Edit mode).**
   - Build an R6 dummy with `Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)` and anchor its root.
   - For each joint and each local axis X, Y and Z, set `Transform = CFrame.Angles` of +30 degrees about that axis. Measure the attached part's world direction: the arm's or leg's −Y axis, the head's LookVector and the torso's LookVector and UpVector. Classify which anatomical motion each axis produces, and its sign.
   - Write the table to `docs/plans/r6-rig-calibration.md` and encode it in Rig6.
   - Destroy the dummy.
2. **Write the modules.**
   - `src/shared/Anim/Rig6.luau`: pure CFrame math, no Instances.
   - `src/shared/Anim/Clips.luau`: data.
   - `src/shared/Anim/Sampler.luau`: pure; samples a clip at time t with easing, and blends poses.
   - `src/client/Controllers/AnimController.luau`.
   - Delete `src/client/Controllers/PoseController.luau`.
   - Update WeaponController's camera.
   - Specs `tests/studio/Anim_spec.luau` and `tests/unit/Anim.spec.luau` cover:
     - sampling at keys and between keys for each easing
     - loop wrap
     - stride-based phase
     - crossfade weights
     - a Rig6 round trip: pitch 90 on the right arm gives a forward-pointing arm, using the calibration table as the expectation
   - Add `Anim` to both run lists.
3. **Review**, then sync to Studio.
4. **Playtest and tune.**
   - Use screenshots of each move from the over-the-shoulder camera and from the side (camera_position set) next to the matching reference frames.
   - Adjust the clip numbers in Clips.luau until each move reads the same.
   - Record the final values here.
