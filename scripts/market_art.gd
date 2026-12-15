extends Node3D
## Market Day is a tabletop fruit market. Static details are batched by primitive
## and shadow mode, independently of the collision bodies. Dimensions use course units.
const CREAM := Color("fff0be")
const INK := Color("193738")
const GOLD := Color("ffbb31")
const MINT := Color("45dfb2")
const PEEL := Color("fe673a")
const BERRY := Color("b54474")
const WOOD := Color("a84c2e")
const BOARD := Color("ed994b")
const LEAVES := [Color("126456"), Color("278555"), Color("83b842"), Color("408d41")]
const FRUIT := [Color("ffac0d"),Color("c7d839"),Color("fb4b38"),Color("ff7e20")]
var _rng := RandomNumberGenerator.new()
var _batches := {}
var _yard: Course
var _cloth: MeshInstance3D
var _time := 0.0

func build(yard: Course) -> void:
	_yard = yard
	_rng.seed = 2635
	_paint()
	_garden()
	for block in yard.blocks:
		if block.name.begins_with("Crate"):
			block.get_node("Mesh").hide()
			_crate(block.position,block.size,block.name.right(1).to_int() % 4)
		else:
			_box(block.position + Vector3.UP * (block.size.y+0.01),block.size*Vector3(1.04,0.12,1.04),INK)
	_cloth = yard.hole.get_node("Flag")
	_cloth.mesh = _cloth.mesh.duplicate()
	_cloth.mesh.size = Vector3(1.08,0.65,0.045)
	_cloth.position.x = 0.54
	_flush()

func _process(delta: float) -> void:
	_time += delta
	if _cloth:
		_cloth.rotation.y = sin(_time*2.2)*0.32
		_cloth.position.z = -sin(_cloth.rotation.y)*0.54

func _add(kind: String, p: Vector3, size: Vector3, tint: Color, rot := Vector3.ZERO) -> void:
	if not _batches.has(kind): _batches[kind] = []
	_batches[kind].append([Transform3D(Basis.from_euler(rot).scaled_local(size),p),tint])

func _box(p: Vector3, size: Vector3, tint: Color, yaw := 0.0) -> void:
	_add("slat",p,size,tint,Vector3(0,yaw,0))

func _fruit(p: Vector3, d: Vector3, tint: Color) -> void:
	_add("fruit",p,d,tint)

func _paint_bar(x: float,z: float,w: float,d: float,c: Color,rot := 0.0,h := 0.009) -> void:
	_add("paint",Vector3(x,h,z),Vector3(w,0.002,d),c,Vector3(0,rot,0))

func _ring(x: float,z: float,r: float,w: float,c: Color,steps := 32,dash := false) -> void:
	for i in steps:
		if dash and i%2 == 0: continue
		var a := TAU*i/steps
		_paint_bar(x+r*cos(a),z+r*sin(a),w,2.02*r*tan(PI/steps),c,-a,0.012)

func _arrow(x: float,z: float,a: float,c: Color,scale_factor := 1.0) -> void:
	for side in [-1,1]:
		var p := Vector2(0,side*0.17*scale_factor).rotated(a)
		_paint_bar(x+p.x,z+p.y,0.56*scale_factor,0.14*scale_factor,c,-a+side*0.74,0.014)

func _paint() -> void:
	# Each lip has a narrow pale cap and a recessed dark band, like enamel on brick.
	for piece in _yard.pieces:
		var rect := piece.rect()
		for side in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
			var along: Vector2 = side.orthogonal()
			var span := absf(along.dot(rect.size))
			var count := roundi(span/0.5)
			var mid: Vector2 = rect.get_center()+side*rect.size*0.5
			for i in count:
				var p: Vector2 = mid + along * (i*0.5+0.25-span*0.5)
				if _yard.piece_at(p+side*0.05) != null: continue
				var at := Vector3(p.x,-0.095,p.y)
				var angle: float = -side.angle()
				_box(at, Vector3(0.072,0.15,0.496),CREAM.darkened(0.08 if i%2 else 0.0),angle)
				_box(at-Vector3.UP*0.145,Vector3(0.045,0.11,0.505),INK,angle)
				if i%3 == 0:
					_box(at-Vector3.UP*0.4,Vector3(0.035,0.18,0.44),WOOD,angle)
	# The lemon-slice launch stamp and the four bench slots.
	_ring(-2.5,0,1.03,0.09,CREAM,48)
	_ring(-2.5,0,0.85,0.055,GOLD)
	for i in 12:
		var a := TAU*i/12
		_paint_bar(-2.5+cos(a)*0.61,sin(a)*0.61,0.36,0.048,CREAM,-a)
	for i in 4:
		var p := _yard.starts[i].position
		_ring(p.x,p.z,0.54,0.062,MatchHud.PLAYER_COLORS[i])
	for i in 3:
		_arrow(-0.85+0.55*i,0,0,GOLD)
		_arrow(-2.5,1.67+0.55*i,PI/2,MINT)
	for i in range(12):
		_paint_bar(-6.5,-2.75+0.5*i,0.22,0.495,CREAM if i%2 else INK)
	for x in [5.5,11.5,17.5,23.5]:
		for k in range(-2,3):
			_paint_bar(x+0.23*k,0,0.11,0.8,Color("ad4525"),0.38)
	for m in _yard.movers:
		if m.kind == Mover.Kind.POP_POST:
			_ring(m.position.x,m.position.z,0.4,0.08,GOLD,16)
		elif m.kind == Mover.Kind.SLIDE_DOOR:
			_paint_bar(m.position.x,m.position.z,1.98,0.07,INK,m.rotation.y)
	for z in [1.92,2.44,2.96,5.55,6.07,6.59]:
		_arrow(9,z,PI/2 if z < 4 else -PI/2,CREAM,0.8)
	for z in [2.4,3.0,3.6,8.0,8.6,9.2]:
		_arrow(26.5 if z<4 else 29,z,PI/2 if z<4 else -PI/2,INK)
	for i in 21:
		for z in [10.23,13.77]:
			_paint_bar(14.45+i,z,0.62,0.09,CREAM)
	for c in _yard.checkpoints:
		_ring(c.position.x,c.position.z,0.46,0.08,GOLD,16,true)
	for q in _yard.zones:
		if not q.draw_patch: continue
		for i in 16:
			var t := float(i)/16
			_paint_bar(q.position.x+(t-0.5)*(q.size.x-0.4),q.position.z+sin(i*23.1)*q.size.y*0.32,0.19,0.04,BOARD,0.55)
	# A citrus target, with no collision or forced shot line.
	_ring(37.5,-1.5,0.64,0.07,CREAM)
	_ring(37.5,-1.5,0.85,0.075,GOLD,32,true)
	for i in 12:
		var a := TAU*i/12
		_paint_bar(37.5+cos(a)*1.32,-1.5+sin(a)*1.32,0.36,0.085,CREAM,-a)
	for i in 10:
		var x := 39.5 + 0.49*(i%4)
		_paint_bar(x,-3.0+i*0.39,0.5,0.043,Color("a6f8ef"),0.15)

func _crate(p: Vector3, s: Vector3, index: int) -> void:
	_box(p+Vector3.UP*0.23,s*Vector3(0.93,0.8,0.93),WOOD.darkened(0.3))
	for side in [-1,1]:
		for row in range(3):
			var y := 0.09 + row * 0.17
			var c := BOARD if row != 1 else Color("ca6b33")
			_box(p+Vector3(side*(s.x/2-0.035),y,0),Vector3(0.07,0.14,s.z),c)
			_box(p+Vector3(0,y,side*(s.z/2-0.035)),Vector3(s.x,0.14,0.07),c)
		for end in [-1,1]:
			_box(p+Vector3(side*(s.x/2-0.07),0.26,end*(s.z/2-0.07)),Vector3(0.145,0.53,0.145),CREAM)
		_box(p+Vector3(0,0.26,side*(s.z/2+0.008)),Vector3(0.38,0.19,0.022),MINT if index%2 else GOLD)
	var nx := maxi(2,int(s.x/0.27))
	var nz := maxi(2,int(s.z/0.27))
	for i in nx:
		for j in nz:
			var at := p+Vector3((i+0.5-nx*0.5)*(s.x-0.12)/nx,0.49,(j+0.5-nz*0.5)*(s.z-0.12)/nz)
			_fruit(at,Vector3(0.235,0.21,0.235),FRUIT[index].darkened(_rng.randf()*0.18))
			if (i+j)%3 == 0: _fruit(at+Vector3(0.04,0.105,0),Vector3(0.125,0.036,0.055),LEAVES[1])

func _garden() -> void:
	# A terraced garden below the playable deck. Low crowns keep the shot visible.
	for t in [[3.9,4.8,1.6],[13.3,5.0,1.95],[21.4,5.5,2.2],[32.8,-7.4,2.7],
			[43.9,-2.3,2.1],[42.9,11.5,1.55],[1.4,17.5,2.0],[22.8,17.6,2.8],[-8.8,10.5,2.4],[-4.2,-6.7,2.5]]:
		var origin := Vector3(t[0],-4,t[1])
		var r: float = t[2]
		_box(origin+Vector3.UP*r*0.65,Vector3(0.42,1.4*r,0.42),WOOD)
		for j in 10:
			var p := origin+Vector3(cos(j*2.4)*r*0.52,1.36*r+(j%3)*0.29,sin(j*2.4)*r*0.52)
			var c: Color = LEAVES[j%4] if t[0] != 13.3 and t[0] != -4.2 else Color("9465cb").lightened(j%3*0.11)
			_fruit(p,Vector3(1.18,0.98,1.17)*r,c)
			for k in 3:
				var v := p+Vector3(cos(k*2.1+j)*0.39,0.36,sin(k*2.1+j)*0.39)*r
				_fruit(v,Vector3.ONE*0.29,GOLD if j%2 else PEEL)
	for i in 220:
		var p := Vector3(_rng.randf_range(-12,48),-4,_rng.randf_range(-10,20))
		if _yard.piece_at(Vector2(p.x,p.z)) != null: continue
		for k in 6:
			_add("fruit",p+Vector3(cos(k),0.31,sin(k))*0.35,Vector3(0.39,_rng.randf_range(1.0,2.5),0.36),LEAVES[k%4],Vector3(0,-k,-0.95))
		_fruit(p+Vector3.UP*0.62,Vector3.ONE*0.34,PEEL if i%2 else GOLD)
	# Striped produce awnings with contrasting stitched hems, below the flight path.
	for loc in [Vector2(-10,0),Vector2(7,-6),Vector2(22,-6),Vector2(15,18),Vector2(33,18),Vector2(17,5)]:
		var at := Vector3(loc.x,-1.45,loc.y)
		var c := BERRY if loc.x<10 else Color("139e98")
		for side in [-1,1]:
			for end in [-1,1]:
				_box(at+Vector3(side*2.1,-1.1,1.2*end),Vector3(0.13,2.7,0.13),WOOD)
			for j in 9:
				var band := c if j%2==0 else CREAM
				_add("slat",at+Vector3((j-4)*0.55,0.3,0.78*side),Vector3(0.55,0.08,1.72),band,Vector3(side*0.36,0,0))
				_box(at+Vector3((j-4)*0.55,-0.17,1.56*side),Vector3(0.54,0.34,0.08),band)
				_fruit(at+Vector3((j-4)*0.55,-0.34,1.56*side),Vector3(0.54,0.26,0.08),band)

func _flush() -> void:
	for kind in _batches:
		var mesh: Mesh = BoxMesh.new()
		if kind == "fruit":
			var ball := SphereMesh.new()
			ball.radial_segments = 9
			ball.rings = 4
			mesh = ball
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.86
		if kind == "paint": mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = _batches[kind].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,_batches[kind][i][0])
			var tint: Color = _batches[kind][i][1]
			mm.set_instance_color(i,tint.srgb_to_linear())
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		if kind == "paint": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_batches.clear()
