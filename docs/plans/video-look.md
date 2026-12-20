# Video look: movement, combat and camera

Started 2026-12-20. The owner's order of work: (1) animation, combat and parkour feel to match the three reference clips, for the player (armed or not) and every NPC; (2) car and gun models rebuilt in Blender at about 7,000 triangles, cars split into crumple sections; (3) city restyled from the city clip, island made larger and natural, no grid; (4) debugging; (5) grass through the roads last.

The clips were studied frame by frame at 10 frames a second (nine analysts, 86 contact sheets). What follows is what they show. Legs are cropped out of almost every frame, so leg numbers come from the few full-body views of enemies.

## What the clips show

### Camera
- Close over the right shoulder. The character sits in the lower-left of the screen, cut off at the waist, 25 to 45 percent of the screen height. The reticle is right of the character, near the screen centre.
- Wide field of view, about 85 to 95 degrees. It widens in a sprint and narrows 15 to 20 percent when aiming.
- The camera trails the body by 0.1 to 0.2 s, so the character slides across the frame in turns.
- Dutch roll all the time: 5 to 15 degrees in turns, strafes and sprints, up to 20 to 25 in drops and hard turns, level again in 0.3 to 0.5 s.
- It pushes in about 1.5x while firing, drops to hip height in a crouch or slide, and pulls back in climbs and drops.
- A 1 to 2 degree kick per shot.
- Heavy bloom, hazy low-contrast light, depth-of-field blur at the top and edges, motion blur in turns and a little in a hard sprint. (Speed lines were built first and removed on 2026-12-20 at the user's request.)

### Body
- A committed, gun-ready posture at all times, moving or not, and the user wants it with or without a gun.
- Torso hunched forward 10 to 25 degrees standing and walking, 20 to 30 running, 45 to 70 in a crouch, slide or drop. The lean arrives in 0.1 to 0.2 s.
- Torso turned 20 to 45 degrees toward the aim; the head turns to the target ahead of the body.
- Pistol: one hand. Aimed, the right arm is straight out at 85 to 90 degrees and tracks the aim with a 0.1 to 0.2 s lag (physical aim). Moving and not aiming, it drops to a low ready at 45 to 65 degrees. Sprinting, it comes up beside the head at 100 to 130 degrees, muzzle up. The left arm hangs or trails at 10 to 30 degrees.
- Long gun: carried across the chest, muzzle up and left, never raised to the eye while running; two hands when aimed. While the sidearm is out the long gun is slung diagonally on the back.
- Recoil: a 5 to 12 degree flick of the gun arm, back in about 0.1 s.
- Crouch: down in 0.2 s, up in 0.3 s. Leaning round a corner rolls the torso about 10 degrees.
- Climb: the gun arm goes straight up (about 170 degrees) for 0.3 s at the top of a wall; the drop after it pitches the torso 50 to 60 degrees and the player can fire in the air.
- Moves chain with no pause, each phase 0.3 to 0.5 s, speed carried through.
- Enemies run hunched 15 to 25 degrees, 3 to 4 steps a second; a walk or jog is about 2 steps a second.
- Lean and stride, from a second frame study on 2026-12-20 (the first sheets cut the legs off; the new ones, `g_v*.jpg`, show the whole game picture):
  - The whole body tips toward where it is going and pivots at the feet like a plank: 15 to 25 degrees in a run (up to about 35), 5 to 15 walking, sideways when strafing, close to upright standing and shooting.
  - The run is a wide stiff-legged scissor: the back leg kicks up to about level behind the body, the front leg reaches about 35 degrees ahead, a step every 0.2 s or so.
  - Arms do not pump. The gun hand is held up (forward at shoulder height walking, by the head sprinting); the other arm hangs loose and swings.
  - Only a two-handed long gun holds both arms. The user pointed this out: both arms held is the heavy-weapon look, and the player carries a pistol for now.

### Feedback
- Reticle: a thin hollow white ring, no dot, not attached to the gun. It grows when moving, tightens after a shot, turns dark red over an enemy.
- Muzzle: a big soft white bloom for one frame, a thin white tracer for one or two frames, a small smoke puff.
- Hit: a small red x marker, floating damage numbers that rise and fade in 0.5 s, the target flashes and leans back about 15 degrees.
- Kill or hit: a green wash at the top edge of the screen for 0.2 to 0.5 s; a pink-red tint when you are hit; kill text at the bottom.
- Gore: red cubes bursting, flat red square puddles that stay, splatter on walls. Enemies ragdoll limp within 0.2 to 0.4 s; hats and guns fly off.

## City clip (for step 3)
- A dense Mediterranean harbour town seen from the air: terracotta tile roofs, white, cream and pastel walls with regular small windows, a marina full of white yachts along a turquoise waterfront, a tree-lined boulevard beside it.
- Streets are not a uniform grid: blocks vary in size and angle, there are plazas, wide stone stairways between levels, balustrades, flower boxes, awnings and palms.
- A grand white hotel or casino front with tall arched doors, flags and a red carpet.
- Interiors shown: a large pale garage showroom and a watch display case.

## Controls added 2026-12-20

- Q (or R3, or the DIVE touch button): on the ground a forward dive-roll, back on the feet in half a second with the speed carried; in the air a head-first dive (the body goes horizontal, both arms reach forward, shooting stays possible). A dive lands in a roll while a movement key is held, otherwise prone.
- C (or LeftCtrl, B, the CROUCH touch button): crouch from a walk or standstill, stand up from a crouch, slide from a sprint, end a slide in a crouch.
- Slide then jump is still a dive.

## Status

| Item | State |
|---|---|
| Frame study | done |
| Code map (camera, movement, effects) | done |
| Build (camera feel, stance, crouch, feedback, NPC gaits) | done, 253 Studio tests pass |
| Camera framing against the clips | done in a playtest: close over the right shoulder, character lower-left, cut at the chest |
| Q dive / roll, C crouch / slide | done, checked in a playtest (state log and screenshots) |
| Still poses on test dummies | done: rifle idle, walk, sprint, crouch, rifle and pistol firing, unarmed idle, roll, vault, mantle. No broken limbs. |
| Mantle and vault arms | fixed in the debug sweep: the clip's arms now win over the stance (they were being overwritten) |
| Travel lean, new walk and run, pistol-style arms (2026-12-20) | done: `shared/Anim/Lean.luau`, new `Clips.Walk` / `Clips.Run` with a leg kick, left arm free with a pistol or empty hands, NPC run gaits the same; checked on dummy film strips and in a live playtest (sprint leans 33 degrees, walk 18, strafe 20 sideways, backing up leans back) |
| Not yet checked by eye in motion | ground roll mid-spin, mantle with the new arm blend, hit feedback on a live target |
