# R6 rig calibration (measured 2026-12-19)

The rig came from `Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)` in the Studio place.

**Method.** Edit mode doesn't step Motor6Ds, so each part's frame relative to Part0 was computed exactly as the engine places it: `C0 * Transform * C1:Inverse()`. Each local axis was tested with a +30 degree rotation.

**Frame.** The character frame is −Z forward, +X right, +Y up.

## Joint C0 / C1 (stock R6)

| Joint | Part0 → Part1 | C0 | C1 |
|---|---|---|---|
| Right Shoulder | Torso → Right Arm | (1, 0.5, 0), R = [[0,0,1],[0,1,0],[-1,0,0]] | (-0.5, 0.5, 0), same R |
| Left Shoulder | Torso → Left Arm | (-1, 0.5, 0), R = [[0,0,-1],[0,1,0],[1,0,0]] | (0.5, 0.5, 0), same R |
| Right Hip | Torso → Right Leg | (1, -1, 0), R as Right Shoulder | (0.5, 1, 0) |
| Left Hip | Torso → Left Leg | (-1, -1, 0), R as Left Shoulder | (-0.5, 1, 0) |
| Neck | Torso → Head | (0, 1, 0), R = [[-1,0,0],[0,0,1],[0,1,0]] | (0, -0.5, 0), same R |
| RootJoint | HumanoidRootPart → Torso | (0, 0, 0), R as Neck | (0, 0, 0), same R |

## Anatomical motion → Transform axis (positive anatomical value)

| Joint | pitch (+ = raise forward / lean forward / look up) | roll (+ = out to the side / lean right) | yaw (+ = twist or turn left) |
|---|---|---|---|
| Right Shoulder, Right Hip | +Z | −X | +Y |
| Left Shoulder, Left Hip | −Z | −X | +Y |
| Neck | −X (look up) | −Y (tilt right) | +Z (look left) |
| RootJoint | +X (lean forward) | −Y (lean right) | +Z (turn left) |

Outward roll is −X on both sides: the left shoulder's C0 mirrors the right, so the sign that swings an arm away from the body is the same.

**Limb evidence.**
- Right arm, +30 Z: down = (0, −0.87, −0.50), which is forward.
- Right arm, +30 X: down = (−0.50, −0.87, 0), which is inward.
- Left arm, +30 Z: down = (0, −0.87, +0.50), which is backward.
- Left arm, +30 X: down = (+0.50, −0.87, 0), which is inward.

**Neck evidence.**
- +30 X: look = (0, −0.50, −0.87), which is looking down.
- +30 Z: look = (−0.50, 0, −0.87), which is looking left.
- +30 Y: up = (−0.50, 0.87, 0), which tilts left.

**RootJoint evidence.**
- +30 X: up = (0, 0.87, −0.50), which tilts the top forward.
- +30 Z: look turns left.
- +30 Y: tilts left.

**RootJoint translation.** A `Transform` translation is in the C0 frame. The character's up is joint +Z, forward is joint −Y and right is joint −X. So a root offset `pos` given in the character frame `(right, up, back)` = `(x, y, z)` is `Vector3.new(-x, z, y)` in the joint frame. Check: forward is z = −1, which maps to joint y = −1.

**Composition order.**
- Limbs: `Transform = R_pitch * R_roll * R_yaw`. Each factor is `CFrame.Angles` about its axis with the sign above. Pitch is applied first (outermost), so roll is measured in the raised limb's frame and yaw twists about the limb's own length.
- Neck and root: the same order (pitch, roll, yaw).

**Check.** Right arm pitch 90 gives Transform = `CFrame.Angles(0, 0, math.rad(90))`. That makes down = (0, 0, −1): the arm points straight forward.

## Held tool (RightGrip)

**Not measured.** This section is the engine default as documented, not a Studio measurement. Check it in a playtest before tuning the grip directions.

- Equipping a `Tool` makes a `Weld` named `RightGrip` in the Right Arm. Its Part0 is the Right Arm and its Part1 is the tool's `Handle`.
- Its C0 is `CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-90), 0, 0)`, which is the hand at the bottom of the arm. Its C1 is the tool's `Grip`.
- Our tools set `Grip` to a pure translation (WeaponService `buildTool`). The handle's look vector (−Z), which is the barrel, therefore runs along the arm from shoulder to hand. A gun "continues the arm line".

**How AnimController turns the barrel** (`writeGrip`, after `writePose`):
1. The class gives a barrel direction in torso space: `Stance.GRIP` blended by `Stance.gripDir`.
2. The arm's rotation in the torso is `(Shoulder.C0 * Shoulder.Transform * Shoulder.C1:Inverse()).Rotation`, which uses this frame's Transform.
3. `look = armInTorso:VectorToObjectSpace(dir)`, with torso up carried into the arm's frame the same way.
4. `C0 = C0default:Lerp(CFrame.new(C0default.Position) * CFrame.lookAt(Vector3.zero, look, up), mix)`. The hand stays where it is. Only the gun turns.

**When the grip resets.** The weld's own C0 is saved and put back when the tool changes, when the actor is released, and at `mix` 0. `mix` is 0 while aiming, so an aimed barrel continues the arm, which points at the camera.

**Uncertain.** The grip directions are torso-relative, so the torso twist turns the gun with the body.
