# TOPCAPGO milestones

> **Codex · 10 December 2026.** The owner approved Back Gate Bend and four-player local competition ahead of art. The new match is implemented and awaits phone playtesting. The earlier 90-unit single-cap plan below is retained for reference. See PLAYTEST_LOG.md for current results.

Make one course feel great to play before anything else.
Each milestone ends with the creator playing it **on their iPhone**. The milestone isn't finished until they have.

> **Revised 2026-12-09** after the creator played M2: the game is now golf-style, travelling across a large course
> to a far-off hole, instead of one fixed yard. See `docs/COURSE_DESIGN.md`. M3 onwards are renumbered.
> **The revised plan is waiting for the creator's sign-off. Don't start M3 until the creator gives it.**

| # | Milestone | Ends when |
|---|-----------|-----------|
| M1 | **Physics sandbox:** cap, concrete, wall, pool-style camera and power meter, harness | Done (signed off 2026-12-08) |
| M2 | **Concrete Alley + hole** | Done (creator played it 2026-12-09: "the game plays", wants harder, bigger, golf-like) |
| **M3** | **Greybox test course:** one long course, tee to far-off hole, obstacles, long-distance camera, par | Creator plays it on iPhone and says length, difficulty and camera are right |
| M4 | **Art pass** from the creator's inspiration, on the greybox course | Creator says it looks right on iPhone at 60 fps |
| M5 | **Full rules, pass-and-play** (4 human players on one phone) on the course | All rule acceptance tests pass, match length measured |
| M6 | **AI opponents** (3 simple AIs) | AI obeys turns, aims imperfectly, never cheats physics |
| M7 | **Feel and presentation** | Halos, elimination effects, sound, banners, haptics |
| M8 | **More courses + TestFlight** | 2–3 courses, stable build shared with testers |

## M3 — Greybox test course
Full spec in `docs/M3_SPEC.md`. In short:
- One course about 90 units from tee to hole, 3–4 segments with bends, a walled green round the hole.
- Plain grey blocks on purpose: this milestone tests layout, length, difficulty and camera, not looks.
- Narrow gates, two routes per segment, surfaces (smooth, rough, sand, gravel), one hazard, one gentle slope test.
- Long-distance camera: per-course zoom ceiling, course overview button, hole flag and off-screen arrow.
- Shot counter against par. Still one cap and no turns.
- Harness: no one-shot green, no segment skipped, routes per segment, a waypoint bot needs at least par shots,
  60 fps check on device.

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
