extends RefCounted

# Second floor: price, height, the upper slab with its stairwell and the
# stairs that connect it to the ground floor. The stairs are a 2 × 5 piece
# (1 × 2,5 m) the player places on the ground floor; their low end faces the
# model's local +z and their high end opens onto the upper floor.

const Art = preload("res://scripts/art.gd")
const Floors = preload("res://scripts/floors.gd")
const Room = preload("res://scripts/room.gd")
const PRICE = 2000
const HEIGHT = 3.1
const STAIRS = "stairs"
const STEPS = 14
const STAIR_WIDTH = 1.0
const STAIR_RUN = 2.5
const WOOD = Color("c9a274")
const RISER = Color("f2e4c9")
const RAIL = Color("35665e")
# Walking height of the floors (feet on the boards).
const WALK_Y = 0.06
const RISE = HEIGHT/STEPS
const RUN = STAIR_RUN/STEPS

# Steps climbed by someone standing at `s` treads from the low end: they
# step up during the first half of each tread and stand on it the rest.
static func stair_height(s: float) -> float:
	var along = clampf(s,0.0,float(STEPS))
	var k = floorf(along)
	return minf(float(STEPS),k+smoothstep(0.0,1.0,minf(1.0,(along-k)*2.0)))

# Matte wooden stairs: treads, cream risers, two stringers and a handrail.
static func stairs(parent: Node3D, pos: Vector3) -> Node3D:
	var root = Node3D.new()
	root.name = "Stairs"
	parent.add_child(root)
	root.position = pos
	var flight = Node3D.new()
	flight.position.y = WALK_Y
	root.add_child(flight)
	var rise = RISE
	var run = RUN
	var tread = Art.Acabados.madera(Color(1.22,1.23,1.27))
	var riser = Art.material(RISER)
	for i in range(STEPS):
		var z = STAIR_RUN*0.5-(i+0.5)*run
		Art.box(flight,Vector3(0,(i+1)*rise-0.03,z),Vector3(STAIR_WIDTH-0.12,0.06,run+0.02),tread,0.012)
		Art.box(flight,Vector3(0,(i+0.5)*rise,z+run*0.5-0.01),Vector3(STAIR_WIDTH-0.16,rise,0.02),riser,0.004)
	var slope = atan2(HEIGHT,STAIR_RUN)
	var length = sqrt(HEIGHT*HEIGHT+STAIR_RUN*STAIR_RUN)
	for side in [-1.0,1.0]:
		var x = side*(STAIR_WIDTH*0.5-0.04)
		var stringer = Art.box(flight,Vector3(x,HEIGHT*0.5-0.06,0),Vector3(0.07,0.26,length),Art.Acabados.madera(Color("e6d7c9")),0.015)
		stringer.rotation.x = slope
		var rail = Art.box(flight,Vector3(x,HEIGHT*0.5+0.84,0),Vector3(0.05,0.05,length),Art.Acabados.metal(RAIL),0.012)
		rail.rotation.x = slope
		for end in [[STAIR_RUN*0.5-0.08,0.0],[-STAIR_RUN*0.5+0.08,HEIGHT]]:
			Art.box(flight,Vector3(x,float(end[1])+0.45,float(end[0])),Vector3(0.05,0.9,0.05),Art.Acabados.metal(RAIL),0.012)
	return root

# Rect2 pieces of `full` around `hole` (both on the x/z plane).
static func around(full: Rect2, hole: Rect2) -> Array:
	var cut = full.intersection(hole)
	if cut.size.x<=0.0 or cut.size.y<=0.0: return [full]
	var pieces = []
	if cut.position.x>full.position.x: pieces.append(Rect2(full.position.x,full.position.y,cut.position.x-full.position.x,full.size.y))
	if cut.end.x<full.end.x: pieces.append(Rect2(cut.end.x,full.position.y,full.end.x-cut.end.x,full.size.y))
	if cut.position.y>full.position.y: pieces.append(Rect2(cut.position.x,full.position.y,cut.size.x,cut.position.y-full.position.y))
	if cut.end.y<full.end.y: pieces.append(Rect2(cut.position.x,cut.end.y,cut.size.x,full.end.y-cut.end.y))
	return pieces

static func build(parent: Node3D, width: int, wood: Material, plaster: Material, grid: Node3D, hole: Rect2 = Rect2(), exit_side: Vector2 = Vector2.ZERO, fondo := 0.0) -> Node3D:
	var deck = Node3D.new()
	parent.add_child(deck)
	deck.position.y = HEIGHT
	var extra = (width-16)*0.5
	var rim = Art.Acabados.madera(Color.WHITE)
	# Una cenefa cubre la separación entre losa y muro sin invadir el hueco de escalera.
	var banda = Art.Acabados.madera(Color("417673"),true)
	var altura = HEIGHT-Room.WALL_HEIGHT-0.18
	var medio = -0.185-altura/2
	for lado in [-1,1]:
		Art.box(deck,Vector3(extra/2,medio,-fondo/2+lado*(3.08+fondo/2)),Vector3(8.32+extra,altura,0.16),banda,0.006)
		Art.box(deck,Vector3(extra/2+lado*(4.08+extra/2),medio,-fondo/2),Vector3(0.16,altura,6.0+fondo),banda,0.006)
	for piece in around(Rect2(-4.08,-3.075-fondo,8.16+extra,6.15+fondo),hole):
		Art.box(deck,Vector3(piece.get_center().x,-0.08,piece.get_center().y),Vector3(piece.size.x,0.22,piece.size.y),rim,0.02)
	for piece in around(Rect2(-4,-3-fondo,8+extra,6+fondo),hole):
		Floors.plane(deck,piece,Floors.FLOOR_Y,wood)
	Room.interior_walls(deck,plaster,extra,false,fondo)
	if hole.size.x>0: _stairwell_rail(deck,hole,exit_side)
	if grid!=null: deck.add_child(grid.duplicate())
	return deck

# A railing on the three open sides of the stairwell; the side where the
# stairs arrive (`exit_side`, a unit x/z direction) stays open.
static func _stairwell_rail(deck: Node3D, hole: Rect2, exit_side: Vector2):
	var mat = Art.Acabados.metal(RAIL)
	var sides = [[Vector2(-1,0),Vector2(hole.position.x,hole.get_center().y),hole.size.y],[Vector2(1,0),Vector2(hole.end.x,hole.get_center().y),hole.size.y],[Vector2(0,-1),Vector2(hole.get_center().x,hole.position.y),hole.size.x],[Vector2(0,1),Vector2(hole.get_center().x,hole.end.y),hole.size.x]]
	for side in sides:
		if side[0]==exit_side: continue
		var along_x = side[0].x==0
		var center: Vector2 = side[1]
		var length = float(side[2])
		var size = Vector3(length,0.05,0.05) if along_x else Vector3(0.05,0.05,length)
		Art.box(deck,Vector3(center.x,0.95,center.y),size,mat,0.012)
		Art.box(deck,Vector3(center.x,0.5,center.y),size*Vector3(1,0.6,1),mat,0.01)
		for t in [-0.5,0.0,0.5]:
			var post = Vector2(center.x+(length*t if along_x else 0.0),center.y+(0.0 if along_x else length*t))
			Art.box(deck,Vector3(post.x,0.48,post.y),Vector3(0.05,0.95,0.05),mat,0.012)
