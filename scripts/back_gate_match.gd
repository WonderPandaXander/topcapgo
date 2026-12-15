extends Node3D
## Four players sharing a device. RoundRules owns scoring and turn order.
## Plays on a Yard (Back Gate Bend) or a Course (a journey course: out-of-bounds penalty shots, hazards,
## route-based camera, distance to the hole).
enum Phase { AIM, MAP, MOVING, RESULT, HANDOFF, WON }
## The cut fruit inside each player's cap.
const PLAYER_FRUITS: Array[FruitTextures.Fruit] = [FruitTextures.Fruit.LEMON, FruitTextures.Fruit.KIWI,
		FruitTextures.Fruit.WATERMELON, FruitTextures.Fruit.ORANGE]

@export var cap_types: Array[CapType]
@export var match_rules: MatchRules = preload("res://config/match_rules.tres")
@export var result_seconds := 0.52
@export var event_seconds := 1.35
@export var handoff_seconds := 0.65
@export var launch_distance := 1.05

@onready var yard: Yard = $Yard
@onready var caps: Array[CapPhysics] = [$Cap, $Cap2, $Cap3, $Cap4]
@onready var camera: CameraController = $Camera
@onready var overview: Camera3D = $Overview
@onready var flick: FlickInput = $FlickInput
@onready var hud: MatchHud = $Interface/Hud

var rules := RoundRules.new(preload("res://config/match_rules.tres"))
var phase := Phase.AIM
var _contacts: Array[int] = []
var _captured: Array[int] = []
var _eliminated: Array[int] = []
var _quiet_time := 0.0
var _shot_time := 0.0
var _remaining := 0.0
var _shot_starts: Array[Vector3] = []
var _places: Array[String] = ["", "", "", ""]
var course: Course
## The Killer's clock hit zero during their shot; it's settled when the shot ends (a kill can still add time).
var _killer_out_of_time := false
var _opener := 0
var feedback := preload("res://scripts/market_feedback.gd").new()
var _waiting: Array[bool] = [false, false, false, false]


func _ready() -> void:
	course = yard as Course
	add_child(feedback)
	if course != null and course.shared_tee:
		course.checkpoint_reached.connect(func(cap: CapPhysics) -> void:
			if phase == Phase.MOVING and cap == caps[rules.active]:
				feedback.play("flag")
				hud.checkpoint_flash(cap.global_position)
		)
	for i in caps.size():
		var cap := caps[i]
		cap.contact_monitor = true
		cap.max_contacts_reported = 16
		cap.body_entered.connect(_contact.bind(i))
		cap.shot_started.connect(_shot_started)
	hud.swap_pressed.connect(_swap)
	hud.map_pressed.connect(_toggle_map)
	hud.rematch_pressed.connect(new_round)
	hud.meter.charge_started.connect(flick.begin_charge)
	hud.meter.charge_changed.connect(flick.set_charge)
	hud.meter.charge_released.connect(_release)
	flick.aim_changed.connect(hud.show_charge)
	get_viewport().size_changed.connect(_resize_map)
	_resize_map()
	new_round()


func _resize_map() -> void:
	var view := get_viewport().get_visible_rect().size
	if course != null:
		var c := course.to_global(Vector3(course.bounds.get_center().x, 0.0, course.bounds.get_center().y))
		overview.position = Vector3(c.x, 60.0, c.z)
		overview.far = 200.0
		overview.size = maxf(course.bounds.size.y * 1.05, course.bounds.size.x * 1.02 * view.y / view.x)
		return
	overview.size = maxf(yard.size.y * 1.5, yard.size.x * 1.25 * view.y / view.x)


func new_round() -> void:
	flick.cancel()
	if course != null and course.shared_tee and rules.winner() >= 0:
		_opener = (_opener + 1) % caps.size()
	rules = RoundRules.new(match_rules)
	rules.active = _opener
	_killer_out_of_time = false
	_eliminated.clear()
	for i in caps.size():
		var cap := caps[i]
		cap.freeze = false
		cap.collision_layer = 2
		cap.collision_mask = 3
		cap.visible = true
		cap.reset_to(yard.starts[i].global_position)
		_set_type(i, cap_types[0])
		if course != null:
			course.forget(cap)
			course.set_checkpoint(cap, cap.global_position)
		_waiting[i] = course != null and course.shared_tee
		if _waiting[i]:
			cap.freeze = true
			cap.collision_layer = 0
			cap.collision_mask = 0
	_launch_next()
	_places = ["", "", "", ""]
	hud.bind(rules, caps, yard.hole, course)
	_focus_player()
	_begin_aim()


## Waiting fruit stays on the rack until its owner's first turn. Never move a rival
## to clear the dot. An occupied dot uses the closest free position on the stoep.
func _launch_next() -> void:
	var i := rules.active
	if not _waiting[i]: return
	_waiting[i] = false
	var cap := caps[i]
	var point: Vector3 = course.get_node("Launch").global_position
	for other in caps.size():
		if other == i or _waiting[other] or not rules.alive[other]: continue
		var d := caps[other].global_position - point
		if Vector2(d.x,d.z).length() < cap.radius + caps[other].radius + yard.edge_padding:
			point = course.nearest_legal_edge_point(point, cap.radius, cap.height, [cap.get_rid()])
			break
	cap.freeze = false
	cap.collision_layer = 2
	cap.collision_mask = 3
	cap.reset_to(point)
	course.set_checkpoint(cap, point)

func _set_type(index: int, kind: CapType) -> void:
	caps[index].cap_type = kind
	var visual := caps[index].get_node("Visual") as CapVisual
	visual.set_colors(MatchHud.PLAYER_COLORS[index])
	visual.set_fruit(PLAYER_FRUITS[index])


func _swap() -> void:
	if phase != Phase.AIM or flick.aiming:
		return
	var next := (cap_types.find(caps[rules.active].cap_type) + 1) % cap_types.size()
	_set_type(rules.active, cap_types[next])
	hud.update_turn()


func _toggle_map() -> void:
	if phase == Phase.MAP:
		_begin_aim()
	elif phase == Phase.AIM and not flick.aiming:
		phase = Phase.MAP
		_lock()
		overview.make_current()
		hud.set_controls(true, true)


func _release(power: float) -> void:
	if phase == Phase.AIM and power > 0:
		flick.release_charge()
	else:
		flick.cancel()


func _lock() -> void:
	flick.cancel()
	flick.visible = false
	flick.set_process(false)
	camera.allow_gestures(false)
	hud.set_controls(false)


func _begin_aim() -> void:
	phase = Phase.AIM
	camera.make_current()
	camera.allow_gestures(true)
	flick.visible = true
	flick.set_process(true)
	hud.fade(0)
	hud.announce("")
	hud.set_controls(true)


func _focus_player() -> void:
	var current := caps[rules.active]
	flick.select_player(current)
	camera.follow_player(current, _target(current.global_position))
	hud.update_turn()


func _target(pos: Vector3) -> Vector3:
	if rules.active == rules.killer:
		if course != null and course.paths != null:
			var targets: Array[Vector3] = []
			for i in caps.size():
				if rules.alive[i] and i != rules.active and not _waiting[i]:
					targets.append(caps[i].global_position)
			if not targets.is_empty():
				return course.paths.chase(pos, targets)
		var nearest := INF
		var target := Vector3.ZERO
		for i in caps.size():
			if not rules.alive[i] or i == rules.active:
				continue
			var distance := pos.distance_squared_to(caps[i].global_position)
			if distance < nearest:
				nearest = distance
				target = caps[i].global_position
		return target
	# Start with a view down the next stretch of the route. The player can orbit freely.
	if course != null:
		return course.look_target(pos)
	if pos.x < $Yard/Gap.position.x - 0.6:
		return $Yard/Gap.global_position
	if pos.x < $Yard/Bend.position.x - 0.5 and pos.z > 0.8:
		return $Yard/Outer.global_position if pos.z > 4 else $Yard/Bend.global_position
	if pos.x < $Yard/WestEntry.position.x - 0.4:
		return $Yard/WestEntry.global_position
	if pos.z > $Yard/SideEntry.position.z + 0.4:
		return $Yard/SideEntry.global_position
	return yard.hole.global_position


func _shot_started() -> void:
	phase = Phase.MOVING
	feedback.play("flick", 0.84 + 0.04*caps[rules.active].last_impulse)
	_contacts.clear()
	_captured.clear()
	_quiet_time = 0
	_shot_time = 0
	_shot_starts.clear()
	for cap in caps:
		_shot_starts.append(cap.global_position)
	_lock()


## Any touch between the Killer and another cap, on any player's shot, kills the other cap.
func _contact(body: Node, index: int) -> void:
	if phase == Phase.MOVING and (body is Mover or body is Block or body is CapPhysics or body is Rock):
		feedback.play("bump", 0.85 if body is Mover else 1.12)
	if phase != Phase.MOVING or rules.killer < 0 or _killer_out_of_time or not body is CapPhysics:
		return
	var other := caps.find(body)
	if other < 0:
		return
	var victim := -1
	if index == rules.killer:
		victim = other
	elif other == rules.killer:
		victim = index
	if victim >= 0 and not _contacts.has(victim):
		_contacts.append(victim)


func _physics_process(delta: float) -> void:
	if phase in [Phase.AIM, Phase.MAP] and course != null:
		_recover_knocked_caps()
	if phase in [Phase.AIM, Phase.MAP, Phase.MOVING] and not _killer_out_of_time and rules.tick_killer(delta):
		if phase == Phase.MOVING:
			_killer_out_of_time = true
		else:
			_lock()
			camera.make_current()
			_expire_killer([])
			hud.update_turn()
			phase = Phase.RESULT
			_remaining = event_seconds
	match phase:
		Phase.MOVING:
			_track_motion(delta)
		Phase.RESULT:
			_remaining -= delta
			for i in _eliminated:
				caps[i].visible = int(_remaining * 10) % 2 == 0
			hud.fade(clampf(1.0 - _remaining / 0.16, 0, 1))
			if _remaining <= 0:
				_handoff()
		Phase.HANDOFF:
			_remaining -= delta
			hud.fade(clampf(1.0 - (handoff_seconds - _remaining) / 0.18, 0, 1))
			if _remaining <= 0:
				_begin_aim()


## Between shots, moving obstacles can knock a resting cap off the course (a hammer). Once it has landed below,
## put it back on the edge where it left, with no penalty.
func _recover_knocked_caps() -> void:
	for i in caps.size():
		var cap := caps[i]
		if not rules.alive[i] or not yard.has_fallen(cap) or cap.linear_velocity.length() > 0.3:
			continue
		course.place_back_if_out(cap)
		if i == rules.active:
			flick.select_player(cap)
			hud.announce("P%d was knocked off, back on" % (i + 1))


func _track_motion(delta: float) -> void:
	_shot_time += delta
	var quiet := true
	for i in caps.size():
		if not rules.alive[i]:
			continue
		var cap := caps[i]
		if yard.hole.is_captured(cap) and not _captured.has(i):
			_captured.append(i)
		if course != null and not _waiting[i]:
			course.track(cap)
		if yard.has_fallen(cap):
			continue
		var velocity := cap.linear_velocity
		if Vector2(velocity.x, velocity.z).length() >= cap.settle_speed or absf(velocity.y) >= cap.settle_fall_speed:
			quiet = false
	_quiet_time = _quiet_time + delta if quiet else 0.0
	var shooter := caps[rules.active]
	if shooter.is_shooting:
		return
	if _quiet_time >= shooter.settle_time or _shot_time > shooter.max_settle_time:
		_resolve()


func _resolve() -> void:
	phase = Phase.RESULT
	var shooter := rules.active
	# Out of bounds on your own shot costs a penalty shot (journey courses only).
	var penalty := 0
	var shooter_cap := caps[shooter]
	if course != null and not _captured.has(shooter) and not _contacts.has(shooter):
		if yard.is_out(shooter_cap):
			penalty = course.out_of_bounds_penalty
		elif course.hazard_at(shooter_cap.global_position) != null:
			penalty = course.hazard_at(shooter_cap.global_position).penalty
	var knocked_in: Array[int] = []
	for i in _captured:
		if i != shooter:
			knocked_in.append(i)
	_eliminated = rules.finish_shot(_captured.has(shooter), _contacts, penalty, knocked_in)
	var events: Array[String] = []
	for i in _eliminated:
		var victim := caps[i]
		victim.freeze = true
		victim.collision_layer = 0
		victim.collision_mask = 0
		events.append("P%d out" % (i + 1))
	if not _eliminated.is_empty() and rules.killer >= 0:
		events.append("Killer +%ds" % roundi(match_rules.kill_bonus_seconds * _eliminated.size()))
	# Reserve the first clear launch position for the scoring player.
	var titled := rules.bonus and rules.bonus_for_title
	if titled or rules.knocked_in_killer >= 0:
		feedback.play("title")
	elif not _eliminated.is_empty():
		feedback.play("tag")
	elif penalty > 0:
		feedback.play("fall")
	if titled:
		events.append("P%d becomes Killer" % (shooter + 1))
		_exit_hole(shooter)
	elif rules.bonus:
		events.append("extra shot")
	if _killer_out_of_time or rules.killer >= 0 and rules.killer_time <= 0.0:
		_expire_killer(events)
	_killer_out_of_time = false
	for i in caps.size():
		if not rules.alive[i] or (titled and i == shooter):
			continue
		var cap := caps[i]
		cap.linear_velocity = Vector3.ZERO
		cap.angular_velocity = Vector3.ZERO
		if _captured.has(i) or yard.hole.below_capture_depth(cap) and yard.hole.overlaps_opening(cap):
			_exit_hole(i)
			if i == rules.knocked_in_killer:
				events.append("P%d knocked in: P%d is the Killer!" % [i + 1, i + 1])
			else:
				events.append("P%d exits" % (i + 1))
		elif course != null and _shot_starts.size() == caps.size() and course.hazard_at(cap.global_position) != null:
			var hazard := course.hazard_at(cap.global_position)
			cap.reset_to(_shot_starts[i] - Vector3(0.0, cap.rest_height(), 0.0))
			if i == shooter and penalty > 0:
				events.append("P%d fell in %s  +%d shot" % [i + 1, hazard.hazard_name, penalty])
			else:
				events.append("P%d in %s, back" % [i + 1, hazard.hazard_name])
		elif i == shooter and penalty > 0 and yard.is_out(cap) and course.checkpoints.size() > 0:
			# Fell off on your own shot: back to the last checkpoint you reached (the tee if none), plus the penalty.
			if not course.return_to_checkpoint(cap):
				_send_to_tee(i)
			events.append("P%d fell off: back to the checkpoint  +%d shot" % [i + 1, penalty])
		elif yard.place_back_if_out(cap):
			if i == shooter and penalty > 0:
				events.append("P%d out  +%d shot" % [i + 1, penalty])
			else:
				events.append("P%d to edge" % (i + 1))
	hud.update_turn()
	hud.announce("  ·  ".join(events))
	_remaining = result_seconds if events.is_empty() else event_seconds


## The Killer's time is up: they become a runner again (back on the tee if the rules say so).
func _expire_killer(events: Array[String]) -> void:
	if rules.killer < 0 or rules.killer_time > 0.0:
		return
	var old := rules.expire_killer()
	events.append("P%d's Killer time is up" % (old + 1))
	if match_rules.expired_killer_to_tee:
		_send_to_tee(old)
	hud.announce("  ·  ".join(events))


func _send_to_tee(index: int) -> void:
	var cap := caps[index]
	cap.linear_velocity = Vector3.ZERO
	cap.angular_velocity = Vector3.ZERO
	if course != null and course.shared_tee:
		var mark: Vector3 = course.get_node("Launch").global_position
		var launch := course.nearest_legal_edge_point(mark, cap.radius, cap.height, [cap.get_rid()])
		course.forget(cap)
		cap.reset_to(launch)
		course.set_checkpoint(cap, launch)
		return
	var order: Array[int] = [index]
	for i in yard.starts.size():
		if i != index:
			order.append(i)
	for s in order:
		var spot := yard.starts[s].global_position
		var free := true
		for i in caps.size():
			if i == index or not rules.alive[i]:
				continue
			var d := caps[i].global_position - spot
			if Vector2(d.x, d.z).length() < caps[i].radius + cap.radius + yard.edge_padding:
				free = false
				break
		if free:
			cap.reset_to(spot)
			if course != null:
				course.forget(cap)
				course.set_checkpoint(cap, spot)
			return
	cap.reset_to(yard.starts[index].global_position)
	if course != null:
		course.forget(cap)
		course.set_checkpoint(cap, cap.global_position)


func _exit_hole(index: int) -> void:
	# All eight positions sit inside the clear centre of the gate court.
	for step in 8:
		var offset := Vector3.LEFT.rotated(Vector3.UP, step * TAU / 8.0)
		var spot := yard.hole.global_position + offset * launch_distance
		var free := true
		for i in caps.size():
			if i == index or not rules.alive[i]:
				continue
			var delta := caps[i].global_position - spot
			if Vector2(delta.x, delta.z).length() < caps[i].radius + caps[index].radius + yard.edge_padding:
				free = false
				break
		if free:
			caps[index].reset_to(spot)
			if course != null:
				course.set_checkpoint(caps[index], spot)
			return


func _handoff() -> void:
	for i in _eliminated:
		caps[i].visible = false
	_eliminated.clear()
	_launch_next()
	_focus_player()
	if rules.winner() >= 0:
		phase = Phase.WON
		hud.fade(0)
		hud.announce("Player %d wins!" % (rules.winner() + 1))
		hud.set_controls(false)
		return
	phase = Phase.HANDOFF
	_remaining = handoff_seconds
	var action := "bonus shot" if rules.bonus else "your turn"
	var text := "Player %d   /   %s" % [rules.active + 1, action]
	if course != null:
		var place := course.place_at(caps[rules.active].global_position)
		if not place.is_empty() and place != _places[rules.active]:
			_places[rules.active] = place
			if rules.shots[rules.active] > 0:
				text += "\n" + place
	hud.announce(text)
