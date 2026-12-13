# TOPCAPGO milestones

Make one course feel great to play before anything else.
Each milestone ends with the creator playing it **on their iPhone**. The milestone isn't finished until they have.

> **Revised 2026-12-09** after the creator played M2: the game is now golf-style, travelling across a large course
> to a far-off hole, instead of one fixed yard. See `docs/COURSE_DESIGN.md`. M3 onwards are renumbered.
> **Revised again 2026-12-11:** Codex built Back Gate Bend (a 24 × 16 yard) and four-player local matches. The creator
> found the yard "the same rectangle, overcrowded with obstacles", not a journey. M3 is now a real journey course
> played with that four-player match. **Revised again 2026-12-13:** the creator found Back Yard to School Gate too long
> and its blocks boring. M3 is now "The Back Yard": half the length, raised, two routes, moving obstacles. Built,
> waiting on the creator's iPhone playtest.

| # | Milestone | Ends when |
|---|-----------|-----------|
| M1 | **Physics sandbox:** cap, concrete, wall, pool-style camera and power meter, harness | Done (signed off 2026-12-08) |
| M2 | **Concrete Alley + hole** | Done (creator played it 2026-12-09: "the game plays", wants harder, bigger, golf-like) |
| (M3a) | **Back Gate Bend + four-player match** (Codex) | Built 2026-12-10; creator played it 2026-12-11: shots fine, yard rejected as a course |
| **M3** | **First journey course** "The Back Yard": raised, two routes (the wall with hammers, the yard with gates and pop-up posts), rocks, puddle, odd-shaped hole, par 7, four players | Creator plays it on iPhone and says it feels alive, is challenging, and the camera works |
| M4 | **Art pass** from the creator's inspiration, on the greybox course | Creator says it looks right on iPhone at 60 fps |
| M5 | **Finish the rules** on the course (most built in M3a; penalties, hazards, measured match length) | All rule acceptance tests pass, match length measured |
| M6 | **AI opponents** (3 simple AIs) | AI obeys turns, aims imperfectly, never cheats physics |
| M7 | **Feel and presentation** | Halos, elimination effects, sound, banners, haptics |
| M8 | **More courses + TestFlight** | 2–3 courses, stable build shared with testers |

## M3 — First journey course
Full spec in `docs/M3_SPEC.md`, design in `docs/COURSE_DESIGN.md`. In short:
- A raised course: falling off the edge is a drop, back on the edge plus a penalty shot.
- Two routes from the tee: the short wall with two swinging hammers, or the long way through the yard (sliding
  gates, pop-up posts, rocks, cracks, a branch) and the side path with the puddle. Odd-shaped hole under the tree.
- Long-distance camera: look along the route, Map button, flag. Played with the four-player match and its rules
  (Killer clock, extra shots after the hole and each kill).
- Harness: both routes open, no hole in one, joins don't catch, hole shape, falls and edge placement, moving
  obstacles, rocks, the bot round the course.

## M4 — Art pass
- Starts from the creator's inspiration images. First a short style guide (`docs/ART_STYLE.md`): palette, materials,
  props, lighting, mood. The creator approves it before any art code.
- Art from code and built-in meshes only (procedural textures, CSG, ArrayMesh). Mood and palette may be inspired by
  other work; never copy another game's art, UI or characters.
- Applies to the greybox course without moving its collision, so the M3 harness numbers stay the same.
- Device check: 60 fps on the iPhone 15 Pro.

## M5 — Rules, pass-and-play
Implement `docs/GAME_RULES.md` rules 1–8 for 4 human players on the course. Turn state machine in plain GDScript,
separate from the scenes, with unit tests. Pauses between phases so the turn order is always readable.

**Rule tests (must pass, automated where possible):**
1. P3 reaches the hole on a normal turn → P3 becomes Killer at the launch spot, gets **exactly one** bonus shot → P4 plays next.
   P3 doesn't get another free turn.
2. P3 is Killer, then P1 reaches the hole → P1 red halo, P3 blue. Eliminated players stay out.
3. Killer hits P2 → short freeze + elimination announcement → P2 skipped from then on. The match ends only with one survivor.
4. Cap on the lip, not fully inside → not Killer.
5. Cap leaves the course → placed at the nearest edge, no rebound, correct next player.
6. Switching cap type before a turn doesn't change position, alive status or turn order.
7. (If the creator confirms the hazard rule) a cap that stops in a hazard goes back to its shot's start, shot counts.

Also: per-player shot counters against par, camera hand-over between players (glide if close, fade cut if far),
and a measured match length (turns and minutes) from a few test matches.

Use a test framework at this point (GUT or GdUnit4; pick one and record why).

## M6 — AI
Three AIs: follow turns, pick waypoints along the course or targets, aim with random error and limited power,
use the same impulse API as the player. Debug toggle: pause AI and switch to pass-and-play.

## M7 — Feel
Red Killer halo, blue runner halo, halo flicker on elimination, turn banners (`P3 TURN`, `P3 IS THE KILLER`,
`P2 ELIMINATED`), camera easing, impact sounds, haptics, a small aim assist **only if** playtests show it's needed (and measured).

## M8 — More courses + TestFlight
2–3 courses built from the same pieces, each with its own par and look. Performance check on device (60 fps),
app icon, launch screen, TestFlight build.
