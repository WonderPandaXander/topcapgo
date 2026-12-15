# TOPCAPGO · Market Day

**15 December 2026 · Local iOS candidate 0.1 (2) · Four players, one phone**

The first thing to test is whether a runner will give up a clean shot at the hole to get behind a fruit crate. If the next player sees that move, takes a crossing and cuts off the escape, the course is doing its job.

## What was missing

The playable December build already had a fun physical trick. A slow cap could hide behind a rock and a fast one could clear it. But the two ways out of the yard kept rivals apart for much of the race. Once the Killer appeared, the shortest line to another cap could lead across empty space. The four different starting spots also changed the angle to the gate before anyone had made a choice.

I treated the two courses as the wall and market routes in the live Back Yard scene. The older School Gate journey is archived separately. Connecting the two live routes keeps one hole, a short race and a shared area for the hunt. The previous [opening](../tests/results/course-tee.png) and [map](../tests/results/course-map.png) are useful comparisons.

## Play a round

Launch from the citrus stamp. Turn the camera with a drag, pinch to zoom and pull down the left meter. Let go to shoot. Pull back to the top to cancel. Tap **Map** to scout and **Aim** to return. Change cap weight before shooting. Every cap starts light. The hole awards the title. The last surviving cap wins.

| Where | Runner's choice | Killer's answer |
| --- | --- | --- |
| Wall, 40.2 units along the full short route | Aim down a strip two cap diameters wide. Wait for a hammer to pass, or stop on a landing. | Approach along the wall, or intercept at the next crossing. |
| Market, 64.9 units along the full long route | Time the gate and use the rocks and crates to block direct contact. | Aim around a crate, or take a faster shot over a rock. |
| Lime, early crossing | Leave the wall before the second hammer. From the market, skip the remaining posts by going the other way. | Line up on the narrow crossing. A fall sends you back to the last flag with a penalty. |
| Mango, late crossing | Change direction on the stall island, shield behind the crate, then leave towards the arcade or the green. | Go around the crate, approach from the green, or guard the exit to the arcade. |
| Green | Aim gently for the irregular hole to take the title. Avoid stopping in the puddle. | Watch the stall entrance and the outer turn. Anyone touching the Killer during a shot is out. |

A player who sinks their own cap becomes Killer and gets another shot. Pushing a rival in can hand them the title without the bonus. The 30-second clock ticks during the Killer's own turns, including map time. Each tag adds 20 seconds. Tagging on a Killer turn earns another shot. Expiry sends that player back to the tee. See [rule history](GAME_RULES.md) for collisions, priority, falls and water.

## What changed and why

- **Shared launch.** Waiting fruit is visible and cannot be hit. The launch mark is the same for everyone. A blocked mark gives the newcomer the closest free spot. Rematch rotates the opener. Movers continue cycling, so identical starts do not guarantee equal results.
- **Cover with exits.** Eight freestanding crates block direct shots. Three existing rocks allow risky hops. Neither hiding nor crossing grants immunity. Both crossings have space to stop and turn. Five additional checkpoints bring the total to twelve.
- **Direction.** The Killer's initial view searches for a short path to a live opponent using the route points, crate corners and checks for usable ground. If no route is found the view can point straight at a rival. It does not predict timing, water stops, jumps or bounces. Players retain aim and power.
- **Visual identity.** The fruit in each cap now connects to the place. A lemon stamp, produce stalls, trees, slatted crates, striped awnings, citrus target, animated flag and a matching app icon use original geometry and artwork. Red concrete stays playable, dark teal sits below it. Paint shows hammer sweeps, post positions and the two exits. Static detail uses three MultiMesh groups. Actual phone performance still needs measuring.
- **Feedback.** The roster shows number, fruit and shots. Local hints explain each area. The charge meter has ticks, a checkpoint flashes and short synthesized sounds distinguish flick, contact, flag, fall, title and tag. No outside audio, downloads or analytics were added.

## Reference decisions

| Source | What to take into a turn-based game |
| --- | --- |
| [Fall Guys designers on timing and obstacles](https://blog.playstation.com/?p=333768) | The interesting part of a moving gap is the moment another player can spoil your timing. Keep visible danger windows and a place to pause beside each risky route. |
| [Hitman GO and the tabletop look](https://blog.playstation.com/?p=169038) | Give each prop a job that reads from above. The fruit stall tells you where cover is even while nobody moves. |
| [Nintendo on planning a shot in Mario Golf](https://www.nintendo.com/us/whatsnew/planning-your-shot-in-mario-golf-super-rush/) | Use an overhead view to read the route and hazards before committing. Keep TOPCAPGO's short pointer so distance stays a learned skill. |
| [Super Stickman Golf 3 on the App Store](https://apps.apple.com/gb/app/super-stickman-golf-3/id1002132680) | Its separate turn-based and real-time modes suggest a useful test. Can a single shot create an interesting decision for the next player even when nobody races in real time? |
| [Team17 on Golf With Your Friends hotseat play](https://www.team17.com/news/golf-with-your-friends-update-hotseat-mode-power-ups-and-more) | Prioritise the shared screen. Use fruit, player number and a turn callout to make the handover legible. Watch how much time people lose passing the phone. |

## TestFlight decision

**Ready for an on-device rehearsal.** The unsigned build and physics checks passed. The largest open risk is that the wall is so much shorter that everyone picks it. A second risk is that the first player knocked out sits watching for too long. Neither question can be settled by a bot.

1. On a development phone, play in both landscape orientations. Check safe areas, sound and mute, charge cancellation, map toggling, background and resume, and a ten-minute run for heat or stutter. Verify that the Killer timer behaves fairly when passing the phone.
2. Run two uncoached games with four people on one device. Give only the goal. “Get in the hole to become Killer. Last cap left wins.” Let the players discover the controls. Watch the first two shots and where they look after the first tag.
3. If the device pass is clean, check the signing team and available build number, archive, validate and invite a small group via TestFlight. The unsigned project has never been uploaded. Record one row per match below without names.

| Round | First seat | First paths P1–P4 | First title, shots and time | Crossings used | Deliberate escapes or tags | First out to finish | Winner | Rematch requested? |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | | | | | | | | |
| 2 | | | | | | | | |

**Proposed thresholds for the first eight games**, intended to guide the next edit.

- If three of four players cannot shoot unaided by their second turn, simplify the opening hint and meter.
- If one route gets over 75% of opening shots, tune gate downtime or the market surface before adding another obstacle.
- If fewer than half the games use a crossing during the hunt, change the sightline or move a landing. If the title holder keeps winning without a response, measure consecutive bonus shots before changing the clock.
- If the first player out waits more than two minutes in most games, test a shorter endgame. If a handover costs the Killer appreciable time, try tap-to-ready. These are proposals for the next test.
- Ask each person “Which shot would you take differently?” and “Where did you feel safe?” Record voluntary rematches. A player describing a specific rival's move is stronger evidence than a general compliment.

## Reproduce the checks

Godot 4.7.2, Mobile renderer, Godot Physics at 120 Hz. Run in the repository root. F5 plays the game. F6 on `tests/market_preview.tscn` records four views and exits. The hunt and green are staged for inspection.

```bash
export GODOT="$HOME/Downloads/Godot.app/Contents/MacOS/Godot"
"$GODOT" --headless --path . --import
for scene in shot_harness input_smoke back_gate_match course_harness market_routes course_match
do
  "$GODOT" --headless --path . --fixed-fps 60 "res://tests/$scene.tscn" || exit 1
done
```

The course geometry is generated. Edit `tools/make_back_yard.py`, then run `python3 tools/make_back_yard.py scenes/courses/back_yard.tscn`. Keep painted guides in `scripts/market_art.gd` aligned with changes. `scripts/market_paths.gd` handles pursuit, `scripts/back_gate_match.gd` handles turns and `scripts/market_feedback.gd` handles sound.

For a local release check, use the existing project-only export preset. Keep the full resource export. A scene-only trial missed script dependencies despite compiling in Xcode. The pack must boot independently.

```bash
mkdir -p build/market-day-release
touch build/.gdignore
"$GODOT" --headless --path . --export-release iOS build/market-day-release/TOPCAPGO.ipa
pack="$PWD/build/market-day-release/TOPCAPGO.pck"
(cd /tmp && "$GODOT" --headless --main-pack "$pack" --fixed-fps 60 --quit-after 180)
xcodebuild -project build/market-day-release/TOPCAPGO.xcodeproj -scheme TOPCAPGO \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/topcapgo-v1-dd CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
cmp "$pack" /tmp/topcapgo-v1-dd/Build/Products/Release-iphoneos/TOPCAPGO.app/TOPCAPGO.pck
```

The preset creates an Xcode project. The filename argument ending in .ipa does not produce a signed installer. Check the [playtest log](PLAYTEST_LOG.md) for measured results and outstanding checks.
