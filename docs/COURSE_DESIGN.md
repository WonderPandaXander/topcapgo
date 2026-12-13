# TOPCAPGO — course design (golf-style journeys)

> **Status: the first course is now "The Back Yard" (built 13 December 2026, waiting on the creator's playtest).**
> The section on Back Yard to School Gate is kept below as history. Where this doc says "proposed", it is a default
> for the creator to confirm or change, not a confirmed rule.

## What the creator said about Back Yard to School Gate (13 December 2026)
- Too long: "cut it by half... after they turn, cut it there."
- Blocks that do nothing are boring; every obstacle needs a reason. Wanted moving obstacles suited to turn-based play
  (gates that open and close, posts that rise and sink, swinging hammers), rocks you can hide behind or use as a ramp,
  cracks and twigs that slow you, water.
- Two routes from the start: a short dangerous one (a thin ledge, no barriers, one or two hammers) and a longer, safer
  one that still has obstacles.
- Raised up, so out of bounds is a fall. The hole was too guarded: give it an odd shape instead.
- Maroon cracked yard stoep outdoors (wood indoors later). No houses. It must feel alive.

## The Back Yard (built 13 December 2026)
Spec and numbers: `docs/M3_SPEC.md`. Map: `tests/results/course-map.png`.
- **Short way, the wall:** a 1.2-wide wall top straight to the green, nothing to stop you falling, two hammers on
  swing frames sweeping across it. Time your shot or get knocked off.
- **Long way, the yard:** through a sliding gate, across the yard between pop-up posts and rocks, through a second
  sliding door on the side path, past the puddle, round the corner to the green.
- **The green under the tree:** a trapezium hole with nothing round it, a rock and fallen twigs.
- Rules of thumb kept from below: the ground is the course, you can see the flag, mistakes cost shots. Changed: a
  course is short (about 40 to 65 units), raised, has two routes, and its obstacles move or do something.

## Why it changed again
The creator played Back Gate Bend (Codex build, 24 × 16 yard, four players) on 2026-12-11:
- The shots feel fine (no haptics or sound yet, that's expected).
- **The courses are disappointing: "they don't seem to go anywhere, not challenging or destination, just the same
  rectangle, just overcrowded with obstacles."**

What went wrong, in design terms:
1. **The play area was a rectangle and the "course" was walls inside it.** You can see and reach everything from
   everywhere, so there is no journey. A route drawn with obstacles inside a box still feels like a box.
2. **It was small.** 24 × 16 units is two to three full-power light flicks across. Scripted routes took 4–6 shots.
3. **Obstacles did all the work.** Lots of short walls make a maze, not a place. Each one is small, so none of them
   is memorable, and the screen looks cluttered.
4. **No destination.** The hole was a walled box in one corner, not a place you can see from the start and travel to.

## The new rules of thumb for every course
1. **The ground is the course.** A course is a long, winding **strip of ground** with nothing either side
   (gutter, grass verge, the road). Its edges, bends and width make the challenge, not walls dropped inside a box.
   If you deleted every obstacle, a course should still be a clear route from start to finish.
2. **It travels.** At least 120 units of route (about 12 m at cap scale), through **4–5 different places** in a row.
   You leave each place behind and don't come back to it.
3. **You can see where you're going.** The hole sits at a landmark (under a tall tree, by the school gate) with a
   tall flag that's visible from the tee. The route winds so you can't shoot straight at it.
4. **One big idea per place.** Each stretch has one memorable feature (a narrow alley, a downhill lane, a drain to
   cross, a ramp up). At most 3–4 obstacle pieces per stretch. Fewer, bigger, clearer.
5. **Mistakes cost shots.** Narrow stretches with out of bounds on both sides, hazards that send you back, and a
   protected green. Being careful is slower but safer; taking risks can save 2–3 shots or cost 3.
6. **You always know how far you've come.** Distance to the hole on the HUD, a name banner when you enter each place
   (`THE ALLEY`), and the overview map.

## History: "Back Yard to School Gate" (built 11 December 2026, replaced 13 December 2026)
A childhood walk: from the back step of a house, through the yard, down the alley, across the dirt road, up the
ramp into the school grounds, to the hole under the big tree by the gate. Map: `docs/course_maps/back_yard_to_school_gate.svg`.

| # | Place | Length | Width | The one idea | Main risk |
|---|---|---|---|---|---|
| Tee | **The back step** | — | 8 | 4 start spots on a concrete slab; the flag is visible far away | — |
| 1 | **The yard** | ~30 | 10–14 | Open and easy. Learn distance. Leave through the **yard gate**, 3 cap-widths wide | Clip the gate post, lose a shot |
| 2 | **The alley** | ~40 | 4–5 | Long narrow lane between walls, open gutter all along one side, polished tiles so caps run on (flat: slopes didn't work), a sharp bend at the end | Too much power on the tiles: into the gutter or past the bend |
| 3 | **The dirt road** | ~25 | 12 | Rough dirt and sand slow you down. A **drain** runs along it. Plank bridge the long way, or cut across the drain | Stop in the drain: back to where the shot started |
| 4 | **The school fence** | — | 1.5 gap | The road ends at the school fence; get through the narrow gate (built instead of a ramp) | Hitting the fence leaves you on the road |
| Green | **Under the tree** | ~15 | 10 | Low ring wall round the hole with two openings, hole on a slight mound so slow caps drift off the lip | Lip-outs |

- **Total route about 130 units.** A full-power light flick is about 11 units on smooth concrete and much less on
  dirt, so **par about 14**; a decent player maybe 16–20, a careless one 25+.
- **Two routes** where it matters: the drain shortcut vs. the bridge, and on the green the near opening (narrow) vs.
  the far one (wide).
- Obstacle count for the whole course: about 12 pieces (gate posts, bend wall, bridge, drain edges, ring wall,
  a tap stand, a washing-line pole, a crate or two). Back Gate Bend had 15 walls in a yard a fifth of the size.

### Feel of the journey with four players
- Everyone tees off from the back step and spreads out along the route; at any moment players are in different
  places, which is where the race feeling comes from.
- The first cap into the hole becomes the Killer at the launch spot by the tree and **hunts back up the course**
  towards the others, who are still coming. Runners near the green are in danger; runners far back have time.
  Touch rules for the Killer are being settled separately (the creator wants any contact with the Killer to kill).
- Match length gets measured in playtests; if it drags, the fix is a shorter course, not a rule change.

## Difficulty toolbox (in the order to try them)
1. **Width and edges.** Narrow strips with out of bounds on both sides. Cheapest, clearest, most effective.
2. **Bends.** A sharp bend after a long straight punishes too much power.
3. **Slopes.** Tested in M3: the tilt-locked cap can't climb uphill, so for now use fast surfaces, kerbs and gates
   instead. Revisit only with a different cap collider.
4. **Surfaces.** Concrete fast, dirt slower, sand very slow. Makes light vs heavy a real choice per stretch.
5. **Hazards.** A drain or puddle; stop in it and you go back to where that shot started (proposed rule).
6. **Out of bounds that costs something.** Today a cap that leaves goes to the nearest edge and the shot counts. On
   a narrow course that often loses nothing. **Proposed: out of bounds also adds one penalty shot** (like golf).
   This changes confirmed rule 8, so it needs the creator's yes.
7. **A protected green** (ring wall, mound, lip).
8. Later: moving things (a swinging gate, a rolling ball), wind, night.

## The camera on a long course
Controls stay exactly as they are (orbit to aim, tilt, pinch zoom, side power meter).
- **Start of your turn:** the camera sits behind your cap looking **along the route** (towards the next waypoint), not
  straight at the hole, so you see the next bit of the journey.
- **Zoom-out ceiling per course stretch,** high enough to see the current place and the next bend, not the whole
  course. The cap never turns into a dot.
- **Map button:** a top-down map of the whole course with every cap, the hole and the place names. Tap again to come back.
- **Flag and arrow:** the tall flag at the hole is always visible; an arrow at the screen edge points to it with the
  distance when it's off screen.
- **Between turns:** glide to the next player if close, quick fade cut if far. Never a long sweep, never a spin.

## How courses get built
- A course is a scene in `scenes/courses/` made of **path pieces**: `CoursePiece` (a strip of ground with length,
  width, bend angle, slope, surface), placed end to end, plus a few `Block`, `Hazard`, `Hole`, `HoleFlag`,
  `Waypoint` and `PlaceName` nodes. The course builds one seamless floor collision mesh, the out-of-bounds edges and
  the visuals from them. Designing a new course is mostly choosing and chaining pieces.
- Per-course config (`config/courses/*.tres`): par, place names, camera ceiling per stretch, penalty rules.
- The art pass (M4) dresses the places: the house wall and step, the alley walls, the dirt road, the school fence,
  the tree. Art from code and built-in meshes only, from the creator's inspiration.

## Checks the harness runs on every course
- **No shortcut:** from every point on the route, no single shot ends more than one place further on.
- **Every place is reachable** and both routes of every split lead on.
- **Par bot:** a bot aiming at waypoints with a small power sweep needs at least par shots.
- **No snags:** caps never stop on a seam between pieces, never tilt past the M1 limit on slopes, never creep at rest.
- **Out of bounds on bends** puts the cap on the edge of the piece it left.
- **Obstacle budget:** at most 4 obstacle pieces per stretch (a warning, so courses don't drift back into mazes).

## What carries over from M1–M3
Cap physics, light/heavy, settling, the pool-style controls, the M2 hole and its capture rule, surfaces as damping
zones, out-of-bounds placement, the four-player match, turn order and HUD from Back Gate Bend. Back Gate Bend stays
playable as a small practice yard until the new course replaces it.

## What we need from the creator
1. Does this course sound like the journey you pictured? Change any place, add your own (a market, a football
   pitch, a river bank), or swap the order.
2. Proposed rules: **out of bounds = nearest edge + one penalty shot**; **drain = back to the shot's start**.
3. Inspiration images of real places like these, for the art pass.

## History
- 2026-12-09: first golf-style plan (90-unit greybox course, one cap). Not built as written.
- 2026-12-10: Codex built Back Gate Bend (24 × 16 yard) and four-player local matches instead.
- 2026-12-11: creator found Back Gate Bend "the same rectangle, overcrowded with obstacles". This redesign.
