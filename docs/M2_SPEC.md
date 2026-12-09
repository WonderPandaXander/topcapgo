# M2 — Concrete Alley + hole

> **Status: done. Built 2026-12-08, played by the creator on their iPhone 2026-12-09** ("the game plays"; hole should be
> harder; arena too small and plain). The game then moved to golf-style courses: see `docs/COURSE_DESIGN.md` and `docs/M3_SPEC.md`. Built from the M2 section of `docs/MILESTONES.md`.

**Goal:** one real arena with a hole that takes several shots to reach, where near misses don't count.
Still one cap, no turns (those come in M3). The pool-style camera and side power meter from M1 are unchanged.

## The arena: `scenes/yards/concrete_alley.tscn`
- 16 x 10 units inside a white edge line (about 1.6 m x 1 m). No perimeter walls.
- **Hole court** in the middle: four brick walls in a pinwheel round the hole. Each wall runs past one corner, so the
  four entries face sideways along the walls. There is **no straight line from anywhere outside the court to the hole**
  for a cap-sized object (checked geometrically while designing, then by the physics sweep below).
- **Routes:** four entries (east, south, west, north). Getting in usually takes one shot to line up and one through
  the entry, then a shot at the hole: three shots at best.
- **Cover and bank shots:** two crates and two low walls staggered between the corners and the court, and two angled
  bank walls along the long sides.
- **4 start spots,** painted rings numbered 1-4, near the corners. The HUD's Start button cycles them.
- The layout is plain child nodes (`Block`, `StartZone`, `SurfaceZone`, `Hole`) of the yard, so it can be edited by
  dragging them in the Godot editor. The yard builds collision and visuals from them at load.

## Surfaces: `config/surfaces/`
Each surface is a damping zone (an `Area3D`) that adds its own damping to the cap's while the cap is on it.
The floor itself stays one flat collision surface, so there are no seams for a cap to catch on.

| Surface | Extra linear damp | Extra spin damp | Where |
|---|---|---|---|
| Smooth concrete | 0 (the M1 floor) | 0 | everywhere else |
| Rough concrete | 0.6 | 1.0 | east side patch |
| Sand | 2.2 | 4.0 | patch near start 4 |
| Out-of-bounds gravel | 4.0 | 6.0 | the apron outside the edge line |

Same mid-power shot (harness check 6): light 2.14 / 1.48 / 0.83 units, heavy 0.77 / 0.62 / 0.41 on smooth / rough / sand.

## The hole: `scripts/hole.gd`, `config/hole.tres`
- A real opening in the floor collision: one triangle mesh for the square gap round the hole, with a round opening,
  a 45-degree bevelled lip (0.04 deep, 0.04 wide), straight pit walls and a pit floor 0.16 down (twice a cap's height,
  so a cap in the pit can't slide out). The rim is painted light grey so the edge reads from any camera height.
- **A cap is IN when all three hold** (thresholds in `config/hole.tres`):
  1. its whole footprint is inside the pit radius (0.45), seen from above (`footprint_tolerance` 0.012 for float error),
  2. its centre is more than `capture_depth` (0.06) below the floor,
  3. it is slower than `capture_speed` (0.5 u/s).
  The check runs every physics tick during a shot and again when it settles.
- **What the physics does** (from the harness):
  - A gentle shot that stops on the hole or rolls slowly across it drops in.
  - **Lip:** a resting cap stays out while its centre is at least about 0.35 from the hole's centre (about 0.12 of it
    on flat floor). Closer than about 0.33 it slips in. A cap passing 0.40 off-centre stays out.
  - **Speed:** the light cap at full power (about 9.6 u/s) skims over. Below about 8 u/s a cap crossing the middle
    drops in. The heavy cap's top launch speed is about 6.4 u/s, so a heavy cap that crosses the middle of the hole
    always drops in. See "Open questions".
- After the cap is in: a banner shows "IN THE HOLE in N shots", the power meter locks, Reset starts a new run.

## Out of bounds: `scripts/yard.gd`
- No walls at the edge. Past the edge line the floor carries on as a 4-unit gravel apron that slows the cap down.
- A cap is **out** when its centre is past the edge line (`out_margin` 0), or it fell off the world.
- **Once it settles,** it is placed at the nearest spot on the edge, inset by the cap radius plus `edge_padding` (0.02),
  that isn't inside a block, another cap or the hole. No bounce off an invisible wall. The shot still counts.
- This is the only teleport besides Reset (`CapPhysics.reset_to`).

## HUD and readout
- New **Start N** button. A banner at the bottom for "IN THE HOLE" and "OUT - back to the edge" (cleared when you
  start charging the next shot).
- Debug readout adds the surface under the cap and the run: shots this run, near misses on the lip, outs.

## Physics changes from M1 (and why)
- Caps are on their own physics layer (2); the world is layer 1. Surface zones only look for caps.
- Cap damping mode is now Combine (cap damping + surface zone), with the project's default damping set to 0, so on plain
  floor a cap behaves exactly as in M1.
- `contact_max_allowed_penetration` 0.01 -> 0.001. At 0.01 a resting cap sat 1 cm into the floor and a slow cap caught
  on any collision edge level with the floor, stopping dead at the hole's edge.
- Settling uses the cap's sliding (horizontal) speed. A resting cap keeps a small up/down solver jitter that sometimes
  sat above `settle_speed` and caused 8-second timeouts. `settle_fall_speed` (0.5) stops it counting as settled mid-fall.
- A cap that falls below `fall_limit_y` (-2) ends its shot at once, then the yard puts it back at the edge.
- M1 numbers after these changes: identical except max-power-into-the-wall (light 0.253 -> 0.237, heavy 2.346 -> 2.336).

## Harness additions (`tests/shot_harness.tscn`)
Checks 1-5 are M1's (now also counting every M2 shot for timeouts and tilt). New:
6. Surfaces: the same shot stops at least 10 % shorter on each rougher surface.
7. Hole capture: gentle shots at the centre are IN; lip grazes (0.40 off-centre) and caps resting on the lip
   (0.38 and 0.45 from centre) are NOT.
8. Fast pass-over: the light cap at max power skims over and is NOT captured on the way (heavy row is info).
9. Out of bounds: north edge, corner, falling off the world from the apron, and an edge spot blocked by a block.
   Each is placed at the expected edge spot once settled, and the shot counts.
10. Routes: at least 2 of the 4 court entries let a shot from outside end inside the court (all 4 do).
11. **No one-shot hole:** from all 4 starts, every 2.5 degrees x 10 powers x both caps = 11,520 shots. Captures must be 0.
Results go to `tests/results/m2_harness.csv`.

## Open questions for the creator
- **Heavy cap at full power over the hole:** it drops in, because it can't go fast enough to skim. Is that right, or
  should a hard heavy shot also roll over? (That would need a smaller hole, a deeper bevel or more heavy power.)
- **Lip threshold:** a cap slips in once its centre is about 0.33 from the hole's centre (its middle is over the hole).
  Does that read fairly on the phone?
- **Difficulty:** in the sweep no single shot from a start even gets into the court. Best case is about 3 shots to
  the hole. Too hard, about right, or too easy?
