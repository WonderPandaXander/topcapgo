# TOPCAPGO — confirmed game rules

Based on Sqobhingo. **Don't change these quietly.** If something seems wrong, ask the creator.

## Confirmed
1. Each surviving player has one cap on the board. Before a turn, a player can swap cap type without changing
   the cap's position.
2. Turns go in a fixed circle, skipping eliminated players. A normal turn is one flick.
3. The first surviving player to get the **whole cap** into the hole becomes the **Killer**. Reaching the hole
   should be genuinely hard and usually take several shots.
4. On reaching the hole: the cap moves to a set launch spot beside the hole, its halo turns **red**, it gets
   **one immediate bonus shot**, then normal order resumes
   (e.g. P3 scores → P3 bonus shot → P4's normal turn).
5. If another surviving player reaches the hole, they become the new Killer. The old Killer becomes a
   **blue-halo** runner. There's never more than one Killer.
6. If the Killer's cap and another cap touch at all, on anyone's shot (the Killer hits it, or it bumps into the Killer),
   that cap is eliminated for the rest
   of the round. Its halo flickers and disappears, an elimination message shows, and the game pauses briefly.
   Eliminated caps don't come back when the Killer changes.
7. The last surviving player wins. Scoring is virtual only, with no wagering. Rubber-band colours may later show
   earned reputation or cosmetics.
8. A cap flicked out of the yard (on a course: off the course) is placed at the nearest legal edge. It doesn't bounce off an invisible wall,
   and the shot still counts.
9. Caps differ in mass, friction and control. No pay-to-win. The first build has **light** and **heavy** only.
10. Version 1 is free-for-all. Teammates, magnets, jump shots, an economy and online multiplayer are out of scope.

## Unresolved: keep in config, don't hard-code
- **Hole capture speed:** "fully inside + slow enough" is a prototype rule, not a confirmed traditional one.
  Expose `capture_speed`.
- **Hole rim:** deflection and fall-through behaviour are for prototyping. They must be consistent and easy to read visually.
- **Killer launch spot:** preset, clear, about 2 cap-widths from the hole, no overlaps. Whether the player picks the side is undecided.
- **Stalemate:** for now, only a reset in the debug menu. No shrinking yard or automatic winner without the creator's sign-off.
- **Cap size, masses, surface values, shot power:** provisional until playtested.

## Owner decisions recorded by Codex · 10 December 2026

**Changed by the owner 11 December 2026:** any cap that touches the Killer is eliminated, on anyone's shot: the Killer hits it, it bumps into the Killer, or it is knocked into the Killer. A cap that never touches the Killer survives (Killer hits A, A hits B: B survives). A cap that touches the Killer and drops in the same shot is still out. Only a runner scoring on their own shot earns the title and one immediate bonus. A returning Killer exits beside the hole without earning a bonus. *(Knocked-in caps: changed 14 December 2026, see below.)*

## Courses: confirmed by the creator 11 December 2026
The creator signed off the journey-course redesign (`docs/COURSE_DESIGN.md`) and answered these:
- **Course:** caps start on a tee and race along a long, winding course for one destination hole at the far end.
  Everything off the course's ground is out of bounds.
- **Out of bounds costs a shot.** A cap that leaves the course is placed back at the nearest legal point on the edge
  where it left, and **the player whose own shot sent their own cap out gets one penalty shot** (counted against
  par). This adds to rule 8. A cap knocked out by someone else's shot is placed back without a penalty.
- **Hazards (the drain):** a cap that stops in a hazard goes back to where it was when that shot started, and the
  shot counts. Crossing a hazard at speed is fine. No extra penalty shot.
- **Par and shot counters:** each player's shots (penalties included) are counted against the course's par.
  Virtual only (rule 7).
- **Places vary between courses.** The creator wants to swap places "sometimes": different courses use different
  places (yard, alley, dirt road, market, football pitch, river bank...). The first course is "Back Yard to School Gate".

## Killer clock, extra shots and course changes: from the creator 13 December 2026
- **Extra shots:** getting into the hole gives one extra shot (rule 4). **Each kill on the Killer's own shot gives the
  Killer one more extra shot.**
- **The Killer is only the Killer for 30 seconds.** Each kill adds 20 seconds. When the time is nearly up the red
  halo blinks, and at zero the cap is a normal runner again. Tunable in `config/match_rules.tres`.
  - *Built as (awaiting the creator's answer):* the clock only runs during the Killer's own turns (aiming and
    shooting), and when it runs out the cap goes back to the tee. A kill in the same shot still adds time.
- **Halos:** only the Killer has a halo (red). Runners have none.
- **Aim:** only a short pointer, about 2 cm past the cap. A long laser guide may come later as a perk (e.g. from a gift box).
- **Courses are raised up:** going out of bounds is a drop off the edge. The out-of-bounds rule stays as it is.
- **Water:** a cap that stops in water counts as falling out (own shot: +1 penalty shot) and goes back to where that
  shot started. *(Reading of the creator's words; check in the playtest.)*

## Checkpoints and knocked-in caps: from the creator 14 December 2026
- **Knocked into the hole = Killer.** A cap that another player's shot knocks into the hole becomes the Killer: it's
  the shooter's blunder. The old Killer (if any) is a runner again. The new Killer exits beside the hole, gets no
  bonus shot, and their clock (a full 30 s) runs on their own turns. If the shooter scores on the same shot, the
  shooter takes the title instead. A cap that touched the Killer on that shot is out as usual.
- **Checkpoints.** A course has checkpoints along both routes. A cap that falls off the course on its own shot goes
  back to the last checkpoint it passed (the tee if none), plus the one penalty shot: "they should pay for being
  clumsy". A cap knocked off by someone else or a hammer still goes back on the edge with no penalty. Leaving the
  hole as the Killer, or being sent back to the tee, resets your checkpoint there.

## Still proposed: ask the creator
- **The Killer on a long course:** the Killer starts at the launch spot by the hole and hunts back up the course;
  runners keep racing for the hole to take the Killer role. Measure match length in playtests before any rule change.

## Market Day playtest defaults · 15 December 2026

These are implementation choices for the shared start. The 13 and 14 December decisions above still govern the hunt.

- Everyone starts light. Each player launches from the same stamp on their first turn. Waiting caps sit outside collision on the rack. If a rival occupies the stamp, use the nearest legal clear spot without moving the rival.
- Finishing a match and choosing Rematch moves the opener on by one seat. Restart during a match retains the opener. A fresh app session opens with P1.
- The expired Killer returns to the shared mark or a nearby free spot. A fall before the first flag returns a player to their own launch point. Knocked caps still return near the edge.
- The camera can suggest a route to a runner. It never steers a moving shot. The existing clock runs while the Killer aims, inspects the map or shoots.
