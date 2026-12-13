# M3 — First journey course: "The Back Yard"

> **Status: built 13 December 2026, waiting on the creator's iPhone playtest.** Third version of M3. The first
> (Back Gate Bend, a yard) was "the same rectangle, overcrowded with obstacles". The second (Back Yard to School Gate,
> 130 units, flat) was "too long", with "boring blocks" and a hole that was "too guarded". This version follows the
> creator's notes of 13 December 2026 (see `docs/GAME_RULES.md` and `docs/COURSE_DESIGN.md`).
> The milestone ends when the creator plays it on their iPhone and says it feels alive, is challenging, and the
> camera works.

**Goal:** a short, raised course with two routes and obstacles that move, played with the four-player match.
Art is still simple shapes from code; the art pass is M4.

## The course: `scenes/courses/back_yard.tscn` (generated, 1 unit ≈ 10 cm)

The whole course stands on blocks 4 units above the ground. Going off the edge is a real drop: the cap falls, then is
put back on the edge where it left, plus one penalty shot (none if a rival or a hammer knocked it off).

| Place | Size | Ground | What's there |
|---|---|---|---|
| Tee: **the back step** | 6 × 8 | maroon stoep | 4 start spots. Two ways out: the wall (east) or the yard gate (south) |
| Short way: **the wall** | 30 × 1.2 | wall top | No barriers. Two swinging hammers on swing frames (periods 2.6 s and 3.1 s) sweep across it |
| Long way: **the yard gate** | 6 × 3 | stoep | A wall with a doorway and a **sliding door** (opens and shuts every 3.6 s) |
| **The yard** | 22 × 10 | stoep | 7 **pop-up posts** in two staggered rows (rise and sink every 3 s), two rocks, cracked stoep, a fallen branch on leaves |
| **The side path** | 22 × 4 | concrete | A second sliding door, **the puddle** (stop in it: back to the shot's start, +1), a branch half across |
| **The corner** | 6 × 8 | stoep | Cracked stoep, then north to the green |
| Green: **under the tree** | 12 × 12 | stoep | The **trapezium hole** with no walls round it, a rock, twigs fallen from the tree |

- Long way 65 units, short way 41. **Par 7.** The bot takes the short way and holes in 6 when no hammer catches it.
- Surfaces: `config/surfaces/stoep_red.tres` (maroon, fast), `cracked_stoep.tres` (slows caps), `leaf_litter.tres`
  (slows), `puddle.tres` (slows a lot; stopping in it is a hazard), `wall_top.tres`, `grass.tres` (the ground below).

## New pieces (`scripts/`)
- `mover.gd` (AnimatableBody3D, pushes caps through real contacts): `SLIDE_DOOR`, `POP_POST`, `HAMMER`. Period,
  offset and holds are exported. `sweeps(point, margin)` tells the course where not to put a cap back.
- `rock.gd`: a lumpy dome (convex collision). A fast cap gets a lift as it reaches the rock and can hop it and land
  behind it; a slow one stops in front (somewhere to hide). Smooth skin, and a cap resting on top is pushed off.
- `block.gd` `branch_look`: a log with twigs and leaves (box collision).
- `hazard.gd` `penalty`: the puddle's +1 shot.
- `hole_config.gd` `shape`: a convex polygon for odd-shaped holes; `hole.gd` builds its collision as convex wedges.
- `course.gd`: `raised` builds the floor only where the course is (box shapes in one body), draws the block sides and
  the ground below. Several routes: children named `Route...`; the camera and the bot use the nearest one.
- `back_gate_match.gd`: a cap knocked off between turns (by a hammer) goes back on with no penalty.
- `logo_art.gd`: the TOP CAP GO logo, drawn in code. `tests/logo_snapshot.tscn` saves `art/topcapgo-logo.png`.

## Checks
- `tests/course_harness.tscn` (`--fixed-fps 60`): C1 no hole in one from anywhere tested (1440 shots), C2 both ways
  open from the tee, C3 joins don't catch, C4 gentle shot through the hole's wide middle drops / graze along the narrow
  end rolls on, C5 off the wall: a real drop, back on the wall next to where it left and clear of the hammers, C6 shut
  door stops a cap / open door lets it through / a rising post pops a cap up / a hammer knocks a resting cap off,
  C7 slow cap stops at a rock, fast caps can land behind it, none stays on top.
- `tests/course_match.tscn`: the real match on this course: tee, camera, map, meter shot, off the wall (+1),
  knocked off by a rival (no penalty), the puddle (back to the start, +1), a hammer knocking a resting cap off between
  turns, and the bot round the course.
- `tests/back_gate_match.tscn` and the solo suites keep passing.

## Device checks
Build to the iPhone 15 Pro and check it runs smoothly with the moving obstacles. Not done until the creator has played
a four-player match on it and their notes are in `docs/PLAYTEST_LOG.md`.

## Questions for the creator
- Does it feel alive now? Too easy or too hard on either route?
- Killer clock: only during the Killer's own turns? Back to the tee when it runs out? (Built that way until answered.)
