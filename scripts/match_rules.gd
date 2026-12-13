class_name MatchRules
extends Resource
## Tunable match rules (confirmed by the creator 13 December 2026, see docs/GAME_RULES.md).

## Seconds a new Killer gets. The clock only runs during the Killer's own turns.
@export var killer_seconds: float = 30.0
## Seconds added for every cap the Killer eliminates.
@export var kill_bonus_seconds: float = 20.0
## The Killer's halo blinks when this many seconds or fewer are left.
@export var killer_warning_seconds: float = 5.0
## Blinks per second while the Killer's time is nearly up.
@export var killer_blink_rate: float = 4.0
## A Killer who kills on their own shot gets one more shot straight away.
@export var extra_shot_after_kill: bool = true
## When the Killer's time runs out their cap goes back to the tee (otherwise it stays where it is).
@export var expired_killer_to_tee: bool = true
