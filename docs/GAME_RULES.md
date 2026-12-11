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

**Changed by the owner 11 December 2026:** any cap that touches the Killer is eliminated, on anyone's shot: the Killer hits it, it bumps into the Killer, or it is knocked into the Killer. A cap that never touches the Killer survives (Killer hits A, A hits B: B survives). A cap that touches the Killer and drops in the same shot is still out. Only a runner scoring on their own shot earns the title and one immediate bonus. A passive cap knocked in or a returning Killer exits beside the hole without earning a bonus.

## Proposed for courses (2026-12-09): NOT confirmed, ask the creator
The game is moving from one yard to golf-style courses (`docs/COURSE_DESIGN.md`). The confirmed rules above still hold.
These are proposals only. Don't build any of them until the creator says yes.
- **Course:** caps start on a tee and race for one destination hole at the far end of a long course.
- **Hazards (drain, puddle):** a cap that stops in a hazard goes back to where that shot started, and the shot counts.
  Crossing a hazard at speed is fine.
- **Par and shot counters:** each player's shots are counted against the course's par. Virtual only (rule 7).
- **The Killer on a long course:** the Killer starts at the launch spot by the hole and hunts back up the course;
  runners keep racing for the hole to take the Killer role. Match length gets measured in M5 before any rule changes.
