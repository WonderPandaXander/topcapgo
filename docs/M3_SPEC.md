# M3 — Greybox test course

> **Codex · 10 December 2026.** The owner approved Back Gate Bend and four-player local competition ahead of art. The new match is implemented and awaits phone playtesting. The earlier 90-unit single-cap plan below is retained for reference. See PLAYTEST_LOG.md for current results.

> **Status: spec only, not started (2026-12-09). Waiting for the creator's sign-off on `docs/COURSE_DESIGN.md`.**
> The milestone ends when the creator plays it on their iPhone and says the length, difficulty and camera are right.

**Goal:** one long golf-style course, tee to far-off hole, that is fun and genuinely hard to get round with one cap.
Grey blocks on purpose. This milestone answers "is the course the right size and difficulty, and can you find
your way round it on a phone?" The art comes in M4.

**Not in M3:** turns, more than one cap on the course, AI, the Killer, halos, menus, more than one course, final art.

## The course: `scenes/courses/greybox_course.tscn`
Numbers are starting points; the harness and the creator's playtest tune them.

```
                                 ┌───────────── GREEN ─────────────┐
                                 │  walled court, 3 entries, hole   │
                                 └──────────────▲──────────────────┘
                                                │ segment 4: 20 long, slope test, sand trap
  ┌──── segment 2: 25 long, two routes ────┐    │
  │ safe wide route   |  narrow gate route ├────┘ bend 90° (segment 3: 15 long, drain across it)
  └───────────▲───────────────────────────┘
              │ bend 45°
  segment 1: 20 long, staggered crates, rough patch
              ▲
        TEE (4 start spots)
```

- **Total route:** about 90 units tee to hole. Segments 10–14 units wide.
- **Tee:** 4 numbered start spots, same `StartZone` as M2.
- **Segment 1 (straight, ~20):** staggered crates so no full-power line goes straight through, a rough patch.
- **Segment 2 (~25, after a 45° bend):** a split. A wide safe route round a long wall, and a narrow gate route
  (gap about 2.5 cap-widths) next to the out-of-bounds edge that saves 1–2 shots.
- **Segment 3 (~15, after a 90° bend):** a **drain** across most of the width with a plank bridge on one side.
  Hazard behaviour per the creator's answer (proposed: stop in it, go back to the shot's start, shot counts).
- **Segment 4 (~20):** one gentle slope (2–4°) to test slopes with the tilt-locked cap, a sand trap guarding the
  direct line to the green.
- **Green:** a walled court like Concrete Alley's, 3 entries, the M2 hole and `config/hole.tres` as they are.
- **Out of bounds:** everything outside the segments' union. Gravel apron outside, nearest-edge placement, shot counts.

## New pieces (`scripts/`)
Kept to what the course needs. Same "child nodes of the course root" approach as M2's yard.
- `course.gd` (replaces `yard.gd` for courses, shares its out-of-bounds logic): builds one seamless floor collision
  mesh for all segments plus the green's hole cut, the out-of-bounds edges and the apron.
- `course_segment.gd`: a pad of play area (size, position, rotation, default surface).
- `hazard.gd` + `config/hazards/drain.tres`: an area; a cap that *settles* inside it is in the hazard. Crossing at
  speed is fine.
- `hole_flag.gd`: tall flag at the hole, visible from anywhere on the course.
- `waypoint.gd`: marks the route, used by the harness bot and later by the AI.
- `config/courses/greybox_course.tres`: par, camera zoom ceiling, overview framing, apron width.
- Concrete Alley and the M1 sandbox stay in the repo for their harness checks.

## Camera (`scripts/camera_controller.gd`)
Controls unchanged. Additions:
- Zoom ceiling and far pitch come from the course config instead of one global value.
- **Overview button** on the HUD: rises to a fixed top-down framing of the whole course, shows every cap and the
  hole; tap again or wait 3 s to return to your cap. Moves are short and never spin.
- **Off-screen hole arrow** at the screen edge with the distance to the hole.
- Far plane and shadow distance follow the zoom level so the bigger course stays at 60 fps.

## HUD
- Shot counter against par: `Shot 7 · Par 9`. At the hole: `IN THE HOLE in 12 (par 9)`.
- Overview button. Start N cycles the 4 tee spots. Reset, cap swap and debug shot as before.
- Debug readout adds the current segment, distance to the hole, hazards this run.

## Harness additions (`tests/shot_harness.tscn`)
M1 and M2 checks stay. New, on the greybox course:
12. **No one-shot green:** sweep angles × powers × both caps from every tee spot. No shot ends on the green or in the hole.
13. **No skipped segment:** from points across each segment's entry, no single shot ends past the next segment's entry.
14. **Routes:** segment 2's narrow gate and safe route both lead on (a shot through each ends in the next segment).
15. **Hazard:** a cap that settles in the drain is sent back to its shot's start; one that crosses it fast is not.
16. **Slope:** caps settle on the slope without tilting past the M1 tilt limit and without creeping. If this fails,
    the slope is removed and the result recorded.
17. **Par bot:** a simple bot aims at the next waypoint with the best of a small power sweep. Its shot count is
    printed and must be at least par (so par isn't trivially beaten by a straight-line bot).
18. **Out of bounds on a bend:** a cap leaving on the outside of a bend is placed on the right segment's edge.

## Device checks
- Build to the iPhone 15 Pro as in M2. Record fps on the tee, mid-course and at the green (target 60).
- Not done until the creator has played it and their notes are in `docs/PLAYTEST_LOG.md`.

## Questions to settle before or during M3
- Hazard rule for the drain (proposed: back to the shot's start, shot counts).
- Par for the greybox course (proposed 9; the bot and playtests decide).
- Whether the heavy cap should be able to skim the hole at full power (open since M2).
