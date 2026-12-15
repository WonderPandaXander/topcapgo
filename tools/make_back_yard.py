import math, sys
out = []
res = [
 ('script','res://scripts/course.gd','course'),
 ('script','res://scripts/course_piece.gd','piece'),
 ('script','res://scripts/block.gd','block'),
 ('script','res://scripts/start_zone.gd','start'),
 ('script','res://scripts/hole.gd','hole'),
 ('script','res://scripts/hazard.gd','hazard'),
 ('script','res://scripts/surface_zone.gd','zone'),
 ('script','res://scripts/prop.gd','prop'),
 ('script','res://scripts/mover.gd','mover'),
 ('script','res://scripts/rock.gd','rock'),
 ('script','res://scripts/checkpoint.gd','checkpoint'),
 ('script','res://scripts/hole_config.gd','holecfgscript'),
 ('res','res://config/surfaces/stoep_red.tres','stoep'),
 ('res','res://config/surfaces/cracked_stoep.tres','cracked'),
 ('res','res://config/surfaces/wall_top.tres','walltop'),
 ('res','res://config/surfaces/smooth_concrete.tres','concrete'),
 ('res','res://config/surfaces/lime.tres','lime'),
 ('res','res://config/surfaces/mango.tres','mango'),
 ('res','res://config/surfaces/puddle.tres','puddle'),
 ('res','res://config/surfaces/grass.tres','grass'),
]
out.append(f'[gd_scene load_steps={len(res)+2} format=3]\n')
for kind,path,id in res:
    t = 'Script' if kind=='script' else 'Resource'
    out.append(f'[ext_resource type="{t}" path="{path}" id="{id}"]')
# Irregular chipped lip, as in pass 2.
out.append('''
[sub_resource type="Resource" id="holecfg"]
script = ExtResource("holecfgscript")
radius = 0.45
pit_depth = 0.16
lip_bevel = 0.04
lip_bevel_width = 0.04
segments = 48
shape = PackedVector2Array(0.399, -0.017, 0.35, 0.171, 0.283, 0.32, 0.147, 0.329, 0.003, 0.436, -0.16, 0.358, -0.389, 0.294, -0.391, 0.121, -0.489, -0.12, -0.287, -0.217, -0.154, -0.354, -0.008, -0.418, 0.12, -0.516, 0.308, -0.376, 0.401, -0.217)
wall_bounce = 0.3
seam_drop = 0.0015
rim_width = 0.05
capture_depth = 0.06
capture_speed = 0.5
footprint_tolerance = 0.012
pit_color = Color(0.07, 0.06, 0.05, 1)
rim_color = Color(0.96, 0.86, 0.35, 1)
''')
out.append('''[node name="BackYard" type="Node3D"]
script = ExtResource("course")
course_name = "Market Day"
shared_tee = true
block_side_color = Color(0.34, 0.16, 0.18, 1)
edge_line_color = Color(1, 0.87, 0.61, 1)
par = 7
apron_width = 4.0
out_margin = 0.2
raised = true
drop_height = 4.0
ground_below = ExtResource("grass")
surface = ExtResource("stoep")
wall_color = Color(0.86, 0.8, 0.7, 1)
backdrop_color = Color(1, 1, 1, 1)
''')
def node(name, script, pos, props, rot_y=None, parent='.', ntype='Node3D'):
    s = f'[node name="{name}" type="{ntype}" parent="{parent}"]\n'
    if rot_y is None:
        s += f'position = Vector3({pos[0]}, {pos[1]}, {pos[2]})\n'
    else:
        c, sn = math.cos(math.radians(rot_y)), math.sin(math.radians(rot_y))
        s += f'transform = Transform3D({c:.6f}, 0, {-sn:.6f}, 0, 1, 0, {sn:.6f}, 0, {c:.6f}, {pos[0]}, {pos[1]}, {pos[2]})\n'
    if script:
        s += f'script = ExtResource("{script}")\n'
    for k,v in props.items():
        s += f'{k} = {v}\n'
    out.append(s)
def piece(name, x0, x1, z0, z1, surf, place='', friction=None):
    p = {'size': f'Vector2({x1-x0}, {z1-z0})', 'surface': f'ExtResource("{surf}")'}
    if place: p['place_name'] = f'"{place}"'
    if friction is not None: p['friction'] = friction
    node(name, 'piece', ((x0+x1)/2, 0, (z0+z1)/2), p)
# Market Day. Outer edges sit on the same 0.5 grid as the collision slabs.
piece('Tee', -7, 1, -3.5, 3.5, 'stoep', 'The back step')
piece('Wall', 1, 30, -0.5, 0.5, 'walltop', 'The wall (short way)')
piece('Green', 30, 42, -5, 6, 'stoep', 'Mango shade')
piece('GateStep', -5.5, 0.5, 3.5, 7, 'stoep', 'Market gate')
piece('Yard', -6, 14, 7, 15, 'stoep', 'The market')
piece('SidePath', 14, 35, 10, 14, 'concrete', 'The arcade')
piece('Corner', 35, 42, 6, 14, 'stoep', 'The turn')
# An exposed one-flick traverse; the aprons let you turn or let a hammer pass.
piece('LimeLanding', 8, 10, -1.5, 1.5, 'walltop', 'Lime crossing')
piece('LimeWalk', 8.5, 9.5, 1.5, 7, 'lime', 'Lime crossing')
# Wider but staggered. A crate blocks the diagonal. Either side of it is playable.
piece('MangoLanding', 25, 28, -1.5, 2, 'walltop', 'Mango bend')
piece('MangoNorth', 25.5, 27.5, 2, 4, 'mango', 'Mango bend')
piece('MangoCourt', 24.5, 31, 4, 7.5, 'stoep', 'The fruit stall')
piece('MangoSouth', 28, 30, 7.5, 10, 'mango', 'Mango bend')
# Small cutbacks and a place to set up the shot at the hole.
piece('WallPocket', 14, 16, -2, -0.5, 'walltop', 'Halfway')
piece('Courtyard', 30, 33, 6, 7.5, 'stoep', 'Mango shade')
node('Hole', 'hole', (37.5, 0, -1.5), {'config': 'SubResource("holecfg")'})
node('Launch', None, (-2.5,0,0), {}, ntype='Marker3D')
for i,z in enumerate([-1.95, -0.65, 0.65, 1.95]):
    node(f'Start{i+1}', 'start', (-5.5, 0, z), {'number': i+1}, ntype='Marker3D')
def block(name, pos, size, rot=None, color='Color(0.86, 0.8, 0.7, 1)', branch=False):
    p = {'size': f'Vector3({size[0]}, {size[1]}, {size[2]})', 'color': color}
    if branch:
        p['branch_look'] = 'true'
    node(name, 'block', pos, p, rot, ntype='StaticBody3D')
def mover(name, kind, pos, props, rot=None):
    p = {'kind': kind}; p.update(props)
    node(name, 'mover', pos, p, rot, ntype='AnimatableBody3D')
# 1. The yard gate (long way): a wall with a doorway and a sliding door you time.
block('GateWallWest', (-4.525, 0, 5.5), (1.95, 0.45, 0.25))
block('GateWallEast', (-0.475, 0, 5.5), (1.95, 0.45, 0.25))
mover('GateDoor', 0, (-2.5, 0, 5.78), {'period': 3.6, 'door_size': 'Vector3(1.8, 0.4, 0.2)', 'travel': 2.0,
      'hold_open': 0.32, 'hold_shut': 0.28})
# 2. The yard: posts that pop out of the ground, a rock to hide behind (or hop), cracked stoep.
posts = [(3.5, 8.6, 0.0), (3.5, 11.2, 0.33), (3.5, 13.8, 0.66), (6.0, 9.9, 0.5), (6.0, 12.5, 0.83), (6.0, 14.0, 0.2)]
for i,(x,z,o) in enumerate(posts):
    mover(f'Post{i+1}', 1, (x, 0, z), {'period': 3.0, 'offset': o, 'hold_up': 0.35, 'hold_down': 0.35})
node('YardRock', 'rock', (10.5, 0, 10.0), {'size': 'Vector3(1.4, 0.45, 1.05)', 'seed_value': 3}, ntype='StaticBody3D')
node('YardRock2', 'rock', (-0.5, 0, 13.5), {'size': 'Vector3(1.2, 0.4, 0.9)', 'seed_value': 8}, ntype='StaticBody3D')
def zone(name, pos, size, surf):
    node(name, 'zone', pos, {'surface': f'ExtResource("{surf}")', 'size': f'Vector2({size[0]}, {size[1]})'}, ntype='Area3D')
zone('YardCracks', (-4.5, 0, 12.0), (4.0, 3.0), 'cracked')
zone('YardCracks2', (11.0, 0, 14.0), (5.0, 2.0), 'cracked')
# 3. The side path: a second sliding door, open-sided fruit crates.
block('PathGateNorth', (19.0, 0, 10.6), (0.25, 0.45, 1.2))
block('PathGateSouth', (19.0, 0, 13.4), (0.25, 0.45, 1.2))
mover('PathDoor', 0, (19.28, 0, 12.0), {'period': 2.8, 'offset': 0.5, 'door_size': 'Vector3(1.7, 0.4, 0.2)', 'travel': 1.9,
      'hold_open': 0.3, 'hold_shut': 0.3}, rot=90)
zone('CornerCracks', (39.0, 0, 9.0), (4.0, 3.0), 'cracked')
# 4. The wall (short way): thin, no barriers, four swinging hammers.
hammer_colors = [('Color(0.95, 0.75, 0.2, 1)', 'Color(0.85, 0.2, 0.25, 1)'), ('Color(0.3, 0.75, 0.9, 1)', 'Color(0.98, 0.95, 0.85, 1)')]
for k,(x,period,off) in enumerate([(5.5, 2.6, 0.0), (11.5, 3.1, 0.4), (17.5, 2.8, 0.75), (23.5, 3.4, 0.2)]):
    col, stripe = hammer_colors[k % 2]
    mover(f'Hammer{k+1}', 2, (x, 0, 0.0), {'period': period, 'offset': off, 'pivot_height': 3.4, 'swing_degrees': 62.0,
          'color': col, 'stripe_color': stripe})
# 5. The green under the tree: odd hole, one rock, a puddle after the lip.
node('Puddle', 'hazard', (40.3, 0, -1.2), {'size': 'Vector2(2.4, 4.4)', 'surface': 'ExtResource("puddle")',
     'hazard_name': '"the puddle"', 'penalty': 1, 'grate': 'false'})
node('GreenRock', 'rock', (34.6, 0, 1.6), {'size': 'Vector3(1.3, 0.45, 1.0)', 'seed_value': 5}, ntype='StaticBody3D')
# Checkpoints: fall off on your own shot and you go back to the last one you passed, plus a shot.
for name,(x,z),(w,d) in [('CheckWall', (15.0, 0.0), (1.2, 1.6)), ('CheckYardGate', (-2.5, 8.2), (6.0, 2.4)),
        ('CheckYardExit', (12.5, 11.0), (2.0, 8.0)), ('CheckSidePath', (21.0, 12.0), (2.0, 4.0)),
        ('CheckCorner', (39.0, 11.0), (6.0, 6.0)), ('CheckGreen', (32.0, 1.5), (4.0, 9.0)), ('CheckGreenNorth', (39.0, 4.0), (6.0, 4.0))]:
    node(name, 'checkpoint', (x, 0, z), {'size': f'Vector2({w}, {d})'}, ntype='Marker3D')
# All solid cover is freestanding. The offset stall links back to the green.
for i,(x,z,w,d) in enumerate([(27.75,5.65,1.25,1.15),(7.5,8.35,1.3,0.9),
        (16.0,10.95,1.6,0.8),(23.4,13.0,1.6,0.9),(32.8,12.9,1.3,1.0),
        (32.5,3.2,1.1,1.8),(37.6,7.7,1.6,1.0),(34,-3.15,1.65,1)]):
    block(f'Crate{i}', (x,0,z), (w,0.53,d), color='Color(0.54, 0.23, 0.1, 1)')
for name,x,z,w,d in [('Lime',9,0,1.7,2.5),('Market',9,8,1.6,2),('Mango',26.5,0,2.5,2.5),
                      ('Stall',26,5.5,2,3),('Arcade',29,11.5,2,3)]:
    node('Check'+name,'checkpoint',(x,0,z),{'size':f'Vector2({w}, {d})'}, ntype='Marker3D')
# Scenery (no collision): the tree on the ground below, the house behind the tee.
# Routes: the long way round (main) and the short way along the wall. Each ends at the hole.
out.append('[node name="Route" type="Node3D" parent="."]\n')
for i,(x,z) in enumerate([(-2.5,0),(-2.5,5.5),(-2.5,9.5),(8,12),(16,12),(39,12),(39,6)]):
    node(f'W{i:02d}', None, (x,0,z), {}, parent='Route', ntype='Marker3D')
out.append('[node name="RouteShort" type="Node3D" parent="."]\n')
for i,(x,z) in enumerate([(-2.5,0),(1,0),(30,0),(34,-1)]):
    node(f'S{i:02d}', None, (x,0,z), {}, parent='RouteShort', ntype='Marker3D')
for name, path in [('Lime',[(9,8),(9,0),(30,0),(34,-1)]),
        ('Mango',[(29,12),(29,5.25),(31.5,5.25),(35,3.5),(37.5,1)]),
        ('Stall',[(26.5,0),(26.5,4.7),(29,4.7),(31.5,5.25),(35,3.5),(37.5,1)])]:
    out.append(f'[node name="Route{name}" type="Node3D" parent="."]\n')
    for i,(x,z) in enumerate(path):
        node(f'P{i:02d}',None,(x,0,z),{},parent='Route'+name,ntype='Marker3D')
open(sys.argv[1],'w').write('\n'.join(out))
