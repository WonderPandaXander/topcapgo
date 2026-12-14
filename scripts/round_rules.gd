class_name RoundRules
extends RefCounted
## Zero-based player indices. active and killer stay fixed throughout a shot.
const PLAYERS := 4
var settings: MatchRules
var active := 0
## Setting a Killer starts their clock.
var killer := -1:
	set(value):
		killer = value
		killer_time = (settings.killer_seconds if settings != null else 30.0) if value >= 0 else 0.0
var bonus := false
## Why the bonus shot was given: the shooter just took the title (true) or just made a kill (false).
var bonus_for_title := false
var alive: Array[bool] = [true, true, true, true]
var shots: Array[int] = [0, 0, 0, 0]
## Penalty shots so far (included in shots): out of bounds on your own shot on a journey course.
var penalties: Array[int] = [0, 0, 0, 0]
## Seconds the Killer has left. Only ticks during the Killer's own turns.
var killer_time := 0.0


func _init(rules: MatchRules = null) -> void:
	settings = rules if rules != null else MatchRules.new()


func winner() -> int:
	return alive.find(true) if alive.count(true) == 1 else -1


## Runs the Killer's clock while it's their turn. Returns true when the time has just run out.
func tick_killer(delta: float) -> bool:
	if killer < 0 or active != killer or winner() >= 0:
		return false
	killer_time = maxf(killer_time - delta, 0.0)
	return killer_time <= 0.0


## True while the Killer's halo should be hidden (blinking when the time is nearly up).
func killer_blink_off(clock: float) -> bool:
	if killer < 0 or killer_time > settings.killer_warning_seconds:
		return false
	return int(clock * settings.killer_blink_rate * 2.0) % 2 == 1


## The Killer's time ran out: they're a runner again. If it was their turn, play moves on.
func expire_killer() -> int:
	var old := killer
	killer = -1
	bonus = false
	if old >= 0 and active == old:
		_advance()
	return old


## knocked_in: other caps that dropped into the hole on this shot (in the order they went in). The first one still
## alive takes the Killer title from whoever had it: pushing someone in is the shooter's blunder (creator,
## 14 December 2026). No bonus shot for them; their clock starts on their own turns.
var knocked_in_killer := -1


func finish_shot(scored: bool, contacts: Array[int], penalty: int = 0, knocked_in: Array[int] = []) -> Array[int]:
	var eliminated: Array[int] = []
	if winner() >= 0:
		return eliminated
	shots[active] += 1 + penalty
	penalties[active] += penalty
	bonus = false
	bonus_for_title = false
	knocked_in_killer = -1
	# contacts: caps that touched the Killer this shot, whoever was shooting.
	if killer >= 0:
		for other in contacts:
			if other != killer and alive[other]:
				alive[other] = false
				eliminated.append(other)
		killer_time += settings.kill_bonus_seconds * eliminated.size()
	if active != killer and alive[active] and scored:
		killer = active
		bonus = true
		bonus_for_title = true
		return eliminated
	if not scored or active == killer:
		for other in knocked_in:
			if other != active and other != killer and alive[other]:
				killer = other
				knocked_in_killer = other
				if winner() < 0:
					_advance()
				return eliminated
	if active == killer and not eliminated.is_empty() and settings.extra_shot_after_kill and winner() < 0:
		bonus = true
		return eliminated
	if winner() < 0:
		_advance()
	return eliminated


func _advance() -> void:
	active = (active + 1) % PLAYERS
	while not alive[active]:
		active = (active + 1) % PLAYERS
