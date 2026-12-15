extends RefCounted

# Roble strength equipment: a dumbbell station and a bench press. Both follow
# the machine convention (user side +z, the user faces -z) and keep their
# loose weights as named children so clients can carry them.
const Art = preload("res://scripts/art.gd")
const Detail = preload("res://scripts/art_detail.gd")

# Dumbbell station, 2 × 1.5 m: a two-tier horizontal rack at the back and a
# rubber mat in front where the client trains standing.
const RACK_SCALE = 0.8
const RACK_CENTER = Vector3(0,0,-0.36)
# The rack has five handle slots per tier (native model x = ±0.665, ±0.33,
# 0; lower tier 0.58 m high at z 0.2, upper 0.88 m at z -0.2, scaled 0.8).
# Each pair takes two neighbouring slots; heavier pairs sit low and in front.
# `scale` sizes the dumbbell model and `kg` is its nominal weight.
const SLOT_X = [-0.532,-0.264,0.0,0.264,0.532]
const TIERS = [Vector3(0,0.468,-0.2),Vector3(0,0.708,-0.52)]
const PAIRS = [
	{"tier":0,"slots":[0,1],"scale":0.78,"kg":20},
	{"tier":0,"slots":[3,4],"scale":0.72,"kg":15},
	{"tier":1,"slots":[0,1],"scale":0.64,"kg":10},
	{"tier":1,"slots":[3,4],"scale":0.56,"kg":6}
]
const DUMBBELL_MODEL = "Dumbbells_2"
# Where the client stands to train, on the mat, in front of the pair taken.
const STATION_SPOT = Vector3(0,0,0.3)
# Pairs a client can take: the lower tier, within reach from the mat. The
# lighter pairs on the upper tier complete the rack.
const PICKABLE = [0,1]

static func dumbbell_station(parent: Node3D, pos: Vector3) -> Node3D:
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	Detail.contact_shadow(root,Vector2(1.5,0.6),RACK_CENTER)
	var mat = Art.floor_mat(root,Vector2(1.5,0.56),Vector3(0,0,STATION_SPOT.z))
	mat.name = "Tapete"
	var rack = Art.imported(root,RACK_CENTER,"Barbell_Stand_2")
	rack.scale = Vector3.ONE*RACK_SCALE
	for side in [-1,1]:
		Art.badge(root,RACK_CENTER+Vector3(side*0.79,0.09,0.12),0.2,"roble",Vector3.RIGHT*side)
		for z in [-0.28,0.3]: Detail.foot(root,RACK_CENTER+Vector3(side*0.73,0.012,z),Vector3(0.1,0.024,0.1))
	var weights = Node3D.new()
	weights.name = "Mancuernas"
	root.add_child(weights)
	for i in PAIRS.size():
		for side in [-1,1]:
			var bell = dumbbell(weights,pair_slot(i,side),float(PAIRS[i].scale))
			bell.name = "Par%d_%s" % [i,"L" if side>0 else "R"]
	return root

# Rest position of one dumbbell of a pair, in station space. `side` is +1 for
# the one taken with the left hand: the client faces -z, so their left hand
# is on the station's -x side.
static func pair_slot(index: int, side: int) -> Vector3:
	var pair: Dictionary = PAIRS[index]
	var slot = int(pair.slots[0] if side>0 else pair.slots[1])
	return TIERS[int(pair.tier)]+Vector3(SLOT_X[slot],0,0)

static func station_spot(pair: int) -> Vector3:
	var middle = (pair_slot(pair,1)+pair_slot(pair,-1))*0.5
	return Vector3(middle.x,0,STATION_SPOT.z)

static func dumbbell(parent: Node3D, pos: Vector3, size: float) -> Node3D:
	var bell = Art.imported(parent,pos,DUMBBELL_MODEL)
	bell.scale = Vector3.ONE*size
	# Handle front to back: across the rack saddles and in a neutral grip.
	bell.rotation.y = PI/2
	return bell

# Bench press, 2 × 1.5 m: flat bench with uprights at the head end (-z), an
# Olympic bar loaded with plates resting on the upper hooks.
const PRESS_SCALE = 0.9
const PRESS_OFFSET = Vector3(0,0,-0.31)
const PAD_TOP = 0.486
# Pad along z (native -0.29..0.97 m), 0.29 m wide.
const PAD_Z = Vector2(-0.57,0.56)
# Bar centre while racked in the hooks (native y 0.88, z -0.135), and the
# grip half-width.
const BAR_REST = Vector3(0,0.82,-0.43)
const GRIP = 0.36
# Where the client stands before lying down: the foot end of the bench.
const PRESS_SPOT = Vector3(0,0,0.66)

static func bench_press(parent: Node3D, pos: Vector3) -> Node3D:
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	Detail.contact_shadow(root,Vector2(1.1,1.1),Vector3(0,0,-0.02))
	var bench = Art.imported(root,PRESS_OFFSET,"Bench_Press")
	bench.scale = Vector3.ONE*PRESS_SCALE
	for side in [-1,1]:
		Art.badge(root,Vector3(side*0.4,0.42,-0.485),0.18,"roble",Vector3.BACK)
		Detail.foot(root,Vector3(side*0.43,0.012,-0.47),Vector3(0.12,0.024,0.14))
		Detail.bolts(root,[Vector3(side*0.4,0.18,-0.47),Vector3(side*0.4,0.24,-0.47)],Vector3.BACK)
	Detail.foot(root,Vector3(0,0.012,0.53),Vector3(0.14,0.024,0.12))
	var bar = barbell(root)
	bar.name = "Barra"
	bar.position = BAR_REST
	return root

static func barbell(parent: Node3D) -> Node3D:
	var bar = Node3D.new()
	parent.add_child(bar)
	Art.imported(bar,Vector3.ZERO,"Barbell_1")
	for side in [-1,1]:
		var big = Art.imported(bar,Vector3(side*0.6,0,0),"Weight_B")
		big.scale = Vector3.ONE*1.8
		var small = Art.imported(bar,Vector3(side*0.69,0,0),"Weight_A")
		small.scale = Vector3.ONE*1.45
		Art.cylinder(bar,Vector3(side*0.735,0,0),0.03,0.03,Art.material(Color("3e4744"))).rotation.z = PI/2
	return bar
