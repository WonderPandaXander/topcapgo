# TOPCAPGO milestones

Build one excellent yard that feels great to play before anything else.
Each milestone ends with the creator playing it **on his iPhone**. The milestone isn't finished until he has.

| # | Milestone | Ends when |
|---|-----------|-----------|
| **M1** | **Physics sandbox:** one cap, concrete, wall, angled ortho camera, pull-back flick, light/heavy, harness | Harness passes + flick feels right on iPhone |
| M2 | **Concrete Alley yard + hole** | Hole takes several shots; near-misses don't count |
| M3a | **Full rules, pass-and-play** (4 human players on one phone) | All rule acceptance tests pass |
| M3b | **AI opponents** (3 simple AIs) | AI obeys turns, aims imperfectly, never cheats physics |
| M4 | **Feel and presentation** | Halos, elimination effects, sound, banners, camera easing |
| M5 | **TestFlight** | Stable build shared with testers |

## M2 — Concrete Alley + hole
- One courtyard: 4 visible start zones, the hole behind staggered obstacles, walls to hide behind, bank-shot angles,
  **at least two routes** to the hole. No straight one-shot line from any start.
- Surfaces: smooth concrete, rough concrete and an optional sand patch, each with its own PhysicsMaterial / damping zone.
- **Hole:** a real opening in the floor collision with a rim and a shallow pit, not a decal. A cap is *in* when
  its whole footprint is inside the opening (XZ) **and** it's below the capture depth **and** it's slower than
  `capture_speed`. All three thresholds live in config.
- **Out of bounds:** remove the perimeter walls at the yard edge. A cap that leaves is placed at the nearest legal
  edge point (cap radius padding) once it settles. No invisible bounce. The shot still counts.
- Light/heavy swap in place (already in M1).
- Harness additions: hole-capture tests (dead-centre, near-miss on the lip, fast pass-over), out-of-bounds placement,
  and "no one-shot hole from any start": run a sweep of angles × powers from each start and capture count must be 0.
- Debug readout: hole attempts per run.

## M3a — Rules, pass-and-play
Implement `docs/GAME_RULES.md` rules 1–8 for 4 human players. Turn state machine in plain GDScript, separate from
the scenes, with unit tests. Pauses between phases so the turn order is always readable.

**Rule tests (must pass, automated where possible):**
1. P3 reaches the hole on a normal turn → P3 becomes Killer at the launch spot, gets **exactly one** bonus shot → P4 plays next.
   P3 doesn't get another free turn.
2. P3 is Killer, then P1 reaches the hole → P1 red halo, P3 blue. Eliminated players stay out.
3. Killer hits P2 → short freeze + elimination announcement → P2 skipped from then on. The match ends only with one survivor.
4. Cap on the lip, not fully inside → not Killer.
5. Cap leaves the yard → placed at the nearest edge, no rebound, correct next player.
6. Switching cap type before a turn doesn't change position, alive status or turn order.

Use a test framework at this point (GUT or GdUnit4; pick one and record why).

## M3b — AI
Three AIs: follow turns, pick reachable waypoints or targets, aim with random error and limited power,
use the same impulse API as the player. Debug toggle: pause AI and switch to pass-and-play.

## M4 — Feel
Red Killer halo, blue runner halo, halo flicker on elimination, turn banners (`P3 TURN`, `P3 IS THE KILLER`,
`P2 ELIMINATED`), camera easing, impact sounds, haptics, a small aim assist **only if** playtests show it's needed (and measured).

## M5 — TestFlight
Performance check on device (target 60 fps), app icon, launch screen, TestFlight build.
