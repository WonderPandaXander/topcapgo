# TOPCAPGO — course design (the golf-style vision)

> **Codex · 10 December 2026.** The owner approved Back Gate Bend and four-player local competition ahead of art. The new match is implemented and awaits phone playtesting. The earlier 90-unit single-cap plan below is retained for reference. See PLAYTEST_LOG.md for current results.

> **Status: proposal, waiting for the creator's sign-off (written 2026-12-09).** Nothing here is built yet.
> Where this doc says "proposed", it is a default for the creator to confirm or change, not a confirmed rule.

## Why this changed
After playing M2 on their iPhone the creator said the game plays, but:
- the hole at about 3 shots is not hard enough, it should be harder;
- the arena and obstacles are basic and ugly;
- they never pictured the game set in one place. It should be **like golf: travelling across a much larger course to a
  far-off destination.**

So a match no longer happens in one small yard. It happens on a **course**: the caps start at a **tee**, travel a long
route full of obstacles, and race for the **destination hole** at the far end. The Sqobhingo rules stay: first whole
cap in the hole becomes the Killer, then the Killer hunts, last cap standing wins.

## What carries over unchanged
- The cap physics, light/heavy caps, settling and the harness (M1).
- The pool-style controls: one finger orbits the camera round your cap (that's your aim), up/down tilts, pinch zooms,
  side power meter (drag down, release). Same scheme on every course.
- The hole itself: real opening, bevelled lip, "whole footprint + deep enough + slow enough" capture (M2).
- Surfaces as damping zones, out of bounds with nearest-edge placement, the yard-from-child-nodes way of building
  (`Block`, `SurfaceZone`, `StartZone`, `Hole`). Concrete Alley's hole court becomes the model for a course's
  final **green**.

## The shape of a course
A course is a chain of **segments** laid end to end, like a golf hole, from the tee to the green.

```
 TEE ──▶ segment 1 ──▶ segment 2 (bend) ──▶ segment 3 ──▶ GREEN (hole)
 4 start spots   narrows, gates, hazards, surfaces   walled court, like Concrete Alley
```

- **Tee:** 4 start spots side by side, like Concrete Alley's numbered rings.
- **Fairway segments:** each is a rectangular (or later angled) pad of play area. Typical segment: 10–14 units wide,
  15–30 units long. Segments join at **bends** (45–90°) so there is never one long straight line from tee to hole.
- **Green:** a walled court round the hole with a few entries, like Concrete Alley's pinwheel court, so the last few
  shots are about precision, not power.
- **Out of bounds** is everything outside the union of the segments (the gutter, the road, the grass verge). The rule
  doesn't change: a cap that leaves is placed at the nearest legal edge point once it settles and the shot counts.
  On a long course "nearest edge" is just nearest on the segment the cap left from.

### How long
World scale stays 1 unit ≈ 10 cm. Measured full-power flicks on smooth concrete: **light ≈ 10.9 units, heavy ≈ 4.2**.

| | Concrete Alley (M2) | Proposed greybox course (M3) | Later courses |
|---|---|---|---|
| Route length, tee to hole | ~8 units | **~90 units** (about 9 m) | 60–200 units |
| Play area | 16 × 10 | about 30 × 50 with bends | varies |
| Best case shots (perfect play) | 3 | **8–10** (par) | par 6–15 |
| Typical shots for a decent player | 4–6 | 12–16 | — |

The real cap scale (radius 0.25 = 2.5 cm) means a 90-unit course is a long alley or a backyard, which fits the
childhood setting: across the yard, down the alley, past the drain, to the hole by the gate.

## Difficulty: what makes it harder than M2
Harder should mean **more decisions and more ways to lose shots**, not just more distance. Tools, roughly in the
order we'd add them:

1. **Length and bends.** You can't see or shoot the hole from the tee. A good player plans the route.
2. **Narrow gates.** Gaps 2–3 cap-widths wide between walls or crates. A fast shot that clips the side loses the line.
3. **Surfaces.** Smooth concrete (fast), rough concrete, sand, gravel. Light caps fly on concrete, heavy caps plough
   through sand better. This makes the cap swap (rule 1) a real tactical choice.
4. **Hazards that cost you.** A drain or puddle, crossable at speed but a cap that stops in it is "in the hazard".
   **Proposed:** it goes back to where that shot started and the shot still counts. This is a *new rule* and needs
   the creator's yes before it's built (see GAME_RULES.md, "Proposed for courses").
5. **Risky shortcuts.** A short route along the out-of-bounds edge or through a narrow gate, and a safe longer route
   round. Fits the M2 rule of "at least two routes".
6. **Slopes and ramps** (low kerbs, a plank). New physics: the cap's tilt is locked so it slides flat like a puck,
   and slopes may fight that. The greybox tests one gentle slope; if it misbehaves, slopes wait.
7. **A harder hole.** The hole on a slightly raised green with a lip, or a smaller pit radius; all already in
   `config/hole.tres`. Tuned last, once the course itself feels right.
8. **Later (not in M3):** moving obstacles, wind, night courses.

**Guard rails the harness keeps checking:** no single shot from the tee reaches the green, no shot skips a segment
(the sweep from M2 extended to every segment entry), at least two routes through each segment, and a simple bot
that aims at waypoints needs at least `par` shots.

## The camera over long distances
The controls don't change. What changes is what the camera has to show on a course 5–10 times larger.

- **Your view stays centred on your cap.** Orbit to aim, tilt, pinch to zoom, exactly as now.
- **Zoom-out has a ceiling per course** (`max_distance` per course instead of one global value) high enough to see
  the current segment and the next bend, not the whole course. Rising higher on a phone screen makes the cap a dot.
- **Course overview button.** One tap rises to a fixed top-down map of the whole course: tee, route, hazards, the
  hole, every cap. Tap again (or after 3 s) to come back to your cap. No auto-flyovers mid-match, to keep the
  creator's "no dizziness" rule.
- **Hole marker.** A tall flag at the hole, plus a small arrow on the screen edge pointing to it (with distance in
  units) when it is off screen. Same idea later for the Killer and the other caps.
- **Following a long shot.** The existing shot-follow pans after the cap. For a full-power light shot (~11 units, ~3 s)
  that's fine. It never rotates during the follow.
- **Between turns (from M5, with several players):** the camera glides to the next player's cap if it's close
  (under ~15 units), otherwise a quick fade cut, so long gaps never mean a long sweep. "Camera: Still" toggle as planned.
- **Performance:** a bigger course means more geometry. Keep the far plane and shadow distance tied to zoom, keep
  segments as simple meshes, and check 60 fps on the iPhone 15 Pro from the greybox onwards.

## Turns on a course
The confirmed turn rules don't change (rule 2: fixed circle, one flick per turn, eliminated players skipped).

- **Order:** fixed circle P1 → P2 → P3 → P4, like now. Golf's "farthest from the hole plays first" is an option for
  later, not proposed.
- **Everyone tees off** from their numbered start spot on the tee, then plays from wherever the cap stopped.
- **Shot counter** per player, shown against the course's par. Virtual only (rule 7).
- **Becoming the Killer** works as now: first whole cap in the hole, moved to the launch spot beside the hole, one bonus
  shot, then normal order resumes.
- **Open question: the Killer on a long course.** The Killer starts at the hole, but the other caps may be scattered
  50+ units back up the course. Options, for the creator to pick:
  - (a) **Hunt back up the course** (simplest, most like real Sqobhingo): the Killer flicks back towards the runners,
    runners keep racing for the hole to steal the Killer role. Matches may get long.
  - (b) **Runners keep racing, Killer guards the green:** same as (a) but play naturally bunches at the green.
    No new rule; it's what (a) turns into if courses end in a tight green.
  - (c) A shorter "arena" at the end of each course where the hunt happens. Adds a rule; not proposed.
  Proposed default: **(a)**, and we measure match length in M5. If it's too long, courses get shorter or tighter
  greens, before changing any rule.

## Building courses
- Each course is a scene in `scenes/courses/` made of child nodes, like the yards are now: `CourseSegment`
  (a pad of play area, size, rotation, surface), `Block`, `SurfaceZone`, `Hazard`, `StartZone` (tee spots),
  `Hole`, `HoleFlag`, `Waypoint` (for the bot and later AI). The course builds floor collision, out-of-bounds edges
  and visuals from them at load, so a course is edited by dragging pieces in the Godot editor.
- Floor collision stays seamless (one triangle mesh per course floor, like the M2 hole), because overlapping boxes at
  floor level catch slow caps (M2 lesson).
- Per-course config resource (`config/courses/*.tres`): par, camera zoom ceiling, overview framing, out-of-bounds
  apron width.
- Art comes from code and built-in meshes (CLAUDE.md), styled from the creator's inspiration in the art pass (M4).

## What we need from the creator
1. Sign-off on this direction, or changes.
2. **Inspiration images:** places (alleys, yards, school grounds, markets, township streets, whatever you pictured),
   colours, games whose *look* you like. These shape M4; we copy mood and palette only, never another game's art.
3. Answers to the open questions: drain/hazard rule, Killer on a long course, target match length on a phone.
