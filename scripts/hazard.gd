class_name Hazard
extends Node3D
## A drain, puddle or similar. A cap that crosses it at speed is fine; a cap that stops in it goes back to where it
## was when that shot started (the shot counts). Flat rectangle on the floor, placed by its centre, size X by Z.
## Water slows a cap down while it crosses (a damping zone), so a slow cap dies in it.

@export var size: Vector2 = Vector2(10.0, 1.5)
@export var surface: SurfaceType = preload("res://config/surfaces/drain_water.tres")
@export var hazard_name: String = "the drain"
@export var grate_color: Color = Color(0.2, 0.22, 0.24)
## Water you "fall into": stopping in it on your own shot also costs this many penalty shots (creator, 2026-12-13).
@export var penalty: int = 0
## Draw drain grate bars across it (off for a puddle).
@export var grate: bool = true


## True if a world point (a cap's centre) is over the hazard.
func covers(world_point: Vector3) -> bool:
	var p := to_local(world_point)
	return absf(p.x) <= size.x * 0.5 and absf(p.z) <= size.y * 0.5


func build(visuals: bool, priority: int) -> void:
	var zone := SurfaceZone.new()
	zone.name = "Water"
	zone.surface = surface
	zone.size = size
	zone.replace_lower = true
	zone.priority = priority
	zone.draw_patch = visuals
	add_child(zone)
	zone.build(visuals)
	if not visuals or not grate:
		return
	# Grate bars across the drain so it reads as a drain, not just a dark patch.
	var mat := StandardMaterial3D.new()
	mat.albedo_color = grate_color
	mat.roughness = 0.6
	mat.metallic = 0.4
	var along_x := size.x >= size.y
	var length := size.x if along_x else size.y
	var across := size.y if along_x else size.x
	var count := int(length / 0.35)
	for i in count:
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.07, 0.012, across) if along_x else Vector3(across, 0.012, 0.07)
		bar.mesh = box
		var t := -length * 0.5 + (float(i) + 0.5) * length / float(count)
		bar.position = Vector3(t, 0.008, 0.0) if along_x else Vector3(0.0, 0.008, t)
		bar.material_override = mat
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bar)
