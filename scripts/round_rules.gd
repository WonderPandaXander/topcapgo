class_name RoundRules
extends RefCounted
## Zero-based player indices. active and killer stay fixed throughout a shot.
const PLAYERS := 4
var active := 0
var killer := -1
var bonus := false
var alive: Array[bool] = [true, true, true, true]
var shots: Array[int] = [0, 0, 0, 0]
## Penalty shots so far (included in shots): out of bounds on your own shot on a journey course.
var penalties: Array[int] = [0, 0, 0, 0]


func winner() -> int:
	return alive.find(true) if alive.count(true) == 1 else -1


func finish_shot(scored: bool, contacts: Array[int], penalty: int = 0) -> Array[int]:
	var eliminated: Array[int] = []
	if winner() >= 0:
		return eliminated
	shots[active] += 1 + penalty
	penalties[active] += penalty
	bonus = false
	# contacts: caps that touched the Killer this shot, whoever was shooting.
	if killer >= 0:
		for other in contacts:
			if other != killer and alive[other]:
				alive[other] = false
				eliminated.append(other)
	if active != killer and alive[active] and scored:
		killer = active
		bonus = true
		return eliminated

	if winner() < 0:
		active = (active + 1) % PLAYERS
		while not alive[active]:
			active = (active + 1) % PLAYERS
	return eliminated
