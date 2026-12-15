extends RefCounted
## Aiming aid only. The graph connects visible landing spots across solid ground.
## A gate or hammer can be timed, so those are deliberately not static barriers.
const PAD := 0.27
const STEP := 0.20
var _course: Course
var _nodes: PackedVector2Array
var _graph := AStar2D.new()

func _init(course: Course) -> void:
	_course = course
	for path in course.routes:
		for p: Vector3 in path:
			_add(Vector2(p.x,p.z))
	for crate in course.blocks:
		if not crate.name.begins_with("Crate"):
			continue
		for a in [-1,1]:
			for b in [-1,1]:
				_add(Vector2(crate.position.x + a * (crate.size.x/2 + 0.48),crate.position.z + b * (crate.size.z/2 + 0.48)))
	for i in _nodes.size():
		_graph.add_point(i,_nodes[i])
		for j in i:
			if clear(_nodes[i],_nodes[j]):
				_graph.connect_points(i,j)

func _add(p: Vector2) -> void:
	if not _nodes.has(p) and _course.contains_local(Vector3(p.x,0,p.y), PAD):
		_nodes.append(p)

func clear(a: Vector2, b: Vector2) -> bool:
	for box in _course.blocks:
		var r := Rect2(Vector2(box.position.x,box.position.z),Vector2.ZERO).grow_individual(
				box.size.x/2+PAD,box.size.z/2+PAD,box.size.x/2+PAD,box.size.z/2+PAD)
		var bounds := AABB(Vector3(r.position.x,-1,r.position.y),Vector3(r.size.x,2,r.size.y))
		if bounds.intersects_segment(Vector3(a.x,0,a.y), Vector3(b.x,0,b.y)) != null: return false
	for rock in _course.rocks:
		var c := Vector2(rock.position.x,rock.position.z)
		if Geometry2D.get_closest_point_to_segment(c,a,b).distance_to(c) < rock.size.z/2+PAD:
			return false
	var steps := maxi(1,ceili(a.distance_to(b)/STEP))
	for i in range(1,steps):
		var p := a.lerp(b,float(i)/steps)
		if not _course.contains_local(Vector3(p.x,0,p.y),0.16): return false
	return true

func chase(start: Vector3, targets: Array[Vector3]) -> Vector3:
	var src := Vector2(start.x,start.z)
	var first := _nodes.size()
	var best := INF
	var aim := targets[0]
	_graph.add_point(first,src)
	for i in first:
		if clear(src,_nodes[i]): _graph.connect_points(first,i)
	for target in targets:
		var dst := Vector2(target.x,target.z)
		if src.distance_to(dst) >= best: continue
		if clear(src,dst):
			aim = target
			best = src.distance_to(dst)
			continue
		_graph.add_point(first+1,dst)
		for i in first:
			if clear(dst,_nodes[i]): _graph.connect_points(first+1,i)
		var path := _graph.get_point_path(first,first+1)
		_graph.remove_point(first+1)
		if path.is_empty(): continue
		var cost := 0.0
		for i in range(1,path.size()):
			cost += path[i-1].distance_to(path[i])
		if cost < best:
			best = cost
			for p in path:
				if src.distance_to(p) > 0.15:
					aim = Vector3(p.x,0,p.y)
					break
	_graph.remove_point(first)
	return aim
