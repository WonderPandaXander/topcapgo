class_name PowerMeter
extends Control
## Side power meter, pool-style. Press anywhere on it, drag down to build power, let go to shoot.
## Drag back to the top (inside the dead zone) and let go to cancel. Works with touch and mouse.

signal charge_started
signal charge_changed(power: float)
signal charge_released(power: float)

## Fraction of the meter's height you drag for full power.
@export_range(0.2, 1.0) var travel_fraction: float = 0.85
@export var track_color: Color = Color(0.1, 0.1, 0.12, 0.55)
@export var low_color: Color = Color(1.0, 0.85, 0.2)
@export var high_color: Color = Color(1.0, 0.25, 0.15)
@export var handle_color: Color = Color(0.95, 0.95, 0.95)

var power: float = 0.0
var charging: bool = false
## When false the meter ignores input (cap still moving).
var enabled: bool = true:
	set(value):
		enabled = value
		if not enabled and charging:
			_cancel()
		queue_redraw()

var _press_y: float = 0.0
var _touch_index: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	# Touch and its emulated mouse both arrive; follow touch when we get it, mouse otherwise.
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and not charging:
			_touch_index = t.index
			_begin(t.position.y)
		elif not t.pressed and charging and t.index == _touch_index:
			_end()
		accept_event()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if charging and d.index == _touch_index:
			_move(d.position.y)
		accept_event()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var b := event as InputEventMouseButton
		if b.pressed and not charging:
			_touch_index = -2
			_begin(b.position.y)
		elif not b.pressed and charging and _touch_index == -2:
			_end()
		accept_event()
	elif event is InputEventMouseMotion and charging and _touch_index == -2:
		_move((event as InputEventMouseMotion).position.y)
		accept_event()


func _begin(local_y: float) -> void:
	if not enabled:
		return
	charging = true
	_press_y = local_y
	power = 0.0
	charge_started.emit()
	charge_changed.emit(power)
	queue_redraw()


func _move(local_y: float) -> void:
	power = clampf((local_y - _press_y) / maxf(size.y * travel_fraction, 1.0), 0.0, 1.0)
	charge_changed.emit(power)
	queue_redraw()


func _end() -> void:
	charging = false
	_touch_index = -1
	var p := power
	power = 0.0
	charge_released.emit(p)
	queue_redraw()


func _cancel() -> void:
	charging = false
	_touch_index = -1
	power = 0.0
	charge_released.emit(0.0)


func _draw() -> void:
	var width := size.x
	var r := width*0.40
	var top := Vector2(width/2,r+4)
	var bottom := Vector2(width/2,size.y-r-4)
	var at := top.lerp(bottom,power)
	draw_line(top,bottom,track_color,2*r,true)
	for point in [top,bottom]:
		draw_circle(point,r,track_color,true,-1,true)
	for i in 13:
		var v := top.lerp(bottom,i/12.0)
		var tick := 17.0 if i%3 == 0 else 9.0
		draw_line(v-Vector2(tick,0),v+Vector2(tick,0),Color(1,1,1,0.42),3,true)
	if power > 0:
		draw_line(top,at,low_color.lerp(high_color,power),2*r-12,true)
		draw_circle(top,r-6,low_color,true,-1,true)
	draw_circle(at+Vector2(0,4),r-3,Color("09212b"),true,-1,true)
	draw_circle(at,r-4,handle_color,true,-1,true)
	for side in [-1,1]:
		draw_line(at+Vector2(12*side,-4),at+Vector2(0,6),track_color,5,true)
