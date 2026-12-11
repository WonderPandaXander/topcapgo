# M3 — First journey course: "Back Yard to School Gate" (greybox)

> **Status: spec only, waiting for the creator's sign-off (rewritten 2026-12-11).** Replaces the 2026-12-09 greybox
> plan and follows the creator's verdict on Back Gate Bend ("the same rectangle, overcrowded with obstacles").
> Design and reasons: `docs/COURSE_DESIGN.md`. Map: `docs/course_maps/back_yard_to_school_gate.svg`.
> The milestone ends when the creator plays it on their iPhone and says it feels like a journey, is challenging, and
> the camera works.

**Goal:** one long course that travels through five places to a hole you can see from the start, played with the
existing four-player match. Grey shapes on purpose (with simple colour per surface); the art comes in M4.

**Not in M3:** AI, final art, sound, haptics, more courses, menus.

## The course: `scenes/courses/back_yard_to_school_gate.tscn`
Starting numbers; the harness and playtests tune them. 1 unit ≈ 10 cm.

| Place | Shape | Ground | Features |
|---|---|---|---|
| Tee: back step | 8 × 6 slab | smooth concrete | 4 start spots side by side |
| 1 · The yard | ~30 long, 10–14 wide | smooth concrete | a tap stand and a washing-line pole; exits through a gate gap 3 cap-widths (1.5 units) wide |
| 2 · The alley | 40 long, 4.5 wide, flat | polished tiles (cap friction 0.12, slides far) | walls on one side, an open gutter (out of bounds) on the other, a wall at a sharp 90° bend at the end |
| 3 · The dirt road | ~25 long, 12 wide | dirt (rough), a sand patch | a drain crossing the road (hazard), a plank bridge 2 units wide over it at one side |
| 4 · The school fence | fence across the road's end | dirt then schoolyard concrete | a gate gap 1.5 wide (built instead of the ramp: slopes failed, see below) |
| Green: under the tree | about 15 × 10 | smooth concrete | the M2 hole on a slight mound, a low ring wall with a narrow near opening and a wide far one, a tall flag |

- Route 130 units; **par 15** (the par bot takes 21 shots).
- Out of bounds is everything off the strip, including the house the route bends round.
- At most 4 obstacle pieces per place.

## New pieces (`scripts/`)
- `course.gd`: builds one seamless floor collision mesh from the pieces (slopes and bends included, with the hole cut
  into the green), the out-of-bounds outline, the gravel apron and simple visuals. Shares out-of-bounds placement
  with `yard.gd` (nearest edge of the piece the cap left).
- `course_piece.gd`: a strip of ground: length, start/end width, turn angle, rise, surface, place name.
- `hazard.gd` + `config/hazards/drain.tres`: a cap that settles inside goes back to its shot's start
  (only if the creator confirms the rule; until then it's out of bounds).
- `hole_flag.gd`: tall flag visible from the tee.
- `waypoint.gd`: marks the route for the camera, the par bot and later the AI.
- `config/courses/back_yard_to_school_gate.tres`: par, camera ceiling per place, penalty settings.
- The four-player match (`back_gate_match`) loads a course scene instead of the Back Gate Bend yard. Back Gate Bend
  stays as a small practice yard.

## Camera and HUD
- Turn start: behind the active cap, looking along the route to the next waypoint.
- Zoom ceiling per place; **Map** button for the whole-course view with every cap; flag always visible; off-screen
  arrow to the hole with distance.
- Between turns: glide if the next cap is within ~15 units, quick fade cut otherwise.
- HUD: each player's shots against par, distance to the hole, a place-name banner on entering each place.

## As built (11 December 2026)
The whole course is flat. `tests/slope_probe.tscn` showed the tilt-locked cap can't climb any uphill grade
reliably (GodotPhysics and Jolt, smooth curves, rounded collider); downhill was fine but an uphill ramp was
unplayable. So the alley is fast polished tiles instead of a downhill, and the ramp is the school fence with a
narrow gate. The floor collision is four box slabs around the hole (a triangle grid snagged caps); the triangle
grid is drawn only. Surfaces change friction and damping through zones, not separate floor bodies.

## Physics risk to check first
The cap's tilt is locked so it slides flat. Before building the whole course, a test slope (3° and 6°) and a ramp
join must show: caps don't tilt past the M1 limit, don't creep at rest, don't snag at the join, and a soft shot
up the ramp rolls back. If slopes fail, the alley becomes flat with a fast surface and the ramp becomes steps
the cap must be flicked up with enough power over a low kerb, and the creator is told.

## Harness additions (`tests/shot_harness.tscn`)
12. **Slopes:** settle, no tilt, no creep, no snag at joins; soft ramp shot rolls back.
13. **No shortcut:** sweeps from points along each place; no shot ends more than one place further on.
14. **Routes:** the drain shortcut and the bridge both lead on; both green openings lead to the hole.
15. **Hazard:** a cap that stops in the drain is handled as decided; a fast crossing is not.
16. **Par bot:** aims at waypoints with a small power sweep; its shot count is printed and must be at least par.
17. **Out of bounds on bends and slopes** places the cap on the right piece's edge.
18. **Obstacle budget:** warn if any place has more than 4 obstacle pieces.

## Device checks
Build to the iPhone 15 Pro. Record fps on the tee, in the alley and on the green (target 60). Not done until the
creator has played a four-player match on it and their notes are in `docs/PLAYTEST_LOG.md`.

## Questions for the creator
- Does this route feel like the journey you pictured? Any places to add or swap?
- Out of bounds: nearest edge **plus one penalty shot** (changes rule 8)?
- Drain: back to where the shot started, shot counts?
