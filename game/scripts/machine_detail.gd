extends RefCounted

# Second pass of small parts over each machine built in art.gd: contact
# shadow, rubber feet, transport wheels, bolts, console buttons and cables,
# and pedals with straps on the bikes. Higher tiers carry more of them so a
# Kora and an Aster read apart at a glance. Positions are in each model's own
# space (user side +z, console at -z) and stay inside the measured meshes.
const Art = preload("res://scripts/art.gd")
const Detail = preload("res://scripts/art_detail.gd")
const Brands = preload("res://scripts/brands.gd")

const SAFETY_RED = Color("d9614c")
const STRAP = Color("2f3536")
const CONSOLE_KEYS = ["e7dcc6","9fcfc1","e7dcc6","ec8d72"]

# Crank of the imported bike, where the client's feet circle (cardio_moves.gd
# BIELA).
const CRANK = Vector3(0,0.42,0.16)
const CRANK_ARM = 0.16
const PEDAL_OUT = 0.135
const PEDAL_MODEL_X = 0.178

static func treadmill(machine: Node3D):
	Detail.contact_shadow(machine,Vector2(1.03,1.82),Vector3(0,0,-0.02))
	for side in [-1,1]:
		Detail.wheel(machine,Vector3(side*0.405,0.035,-0.84),0.034,0.026)
		Detail.foot(machine,Vector3(side*0.38,0.012,0.80),Vector3(0.07,0.024,0.06))
		Detail.bolts(machine,[Vector3(side*0.443,0.095,-0.55),Vector3(side*0.443,0.095,0.62)],Vector3.RIGHT*side)
	var keys = _console(machine,Vector3(0,1.305,-0.596),-0.48)
	Detail.button_row(keys,Vector3(-0.15,0,0.008),4,Vector3(0.034,0,0),CONSOLE_KEYS,Vector3(0.024,0.016,0.006))
	Detail.button_row(keys,Vector3(0.082,0,0.008),3,Vector3(0.034,0,0),["e7dcc6"],Vector3(0.024,0.016,0.006))
	# Safety key: a red clip on the console with its cord hanging down.
	Art.cylinder(keys,Vector3(0,0,0.012),0.014,0.012,Art.material(SAFETY_RED)).rotation.x = PI/2
	Detail.cable(machine,[Vector3(0,1.298,-0.58),Vector3(0.004,1.23,-0.556),Vector3(0.02,1.17,-0.55)],0.004)

static func bike(root_node: Node3D, variant: int):
	var accent: Color = Brands.info(["kora","nexo","vertice","aster"][variant]).accent
	Detail.contact_shadow(root_node,Vector2(0.68,1.17))
	for side in [-1,1]:
		Detail.foot(root_node,Vector3(side*0.205,0.01,0.5),Vector3(0.05,0.022,0.09))
		if variant>=1: Detail.wheel(root_node,Vector3(side*0.2,0.03,-0.47),0.03,0.03)
		else: Detail.foot(root_node,Vector3(side*0.205,0.01,-0.44),Vector3(0.05,0.022,0.09))
	_cranks(root_node,variant,accent)
	var count = 2+variant
	var keys = _console(root_node,Vector3(0,0.966,-0.322),-0.995)
	Detail.button_row(keys,Vector3(-0.012*(count-1),-0.06-variant*0.004,0.004),count,Vector3(0.024,0,0),["e7dcc6",accent.to_html(false)],Vector3(0.016,0.012,0.006))
	if variant>=2:
		Detail.cable(root_node,[Vector3(0.03,0.93,-0.31),Vector3(0.045,0.86,-0.285),Vector3(0.05,0.76,-0.26)],0.0045)
		for side in [-1,1]: Detail.bolts(root_node,[Vector3(side*0.086,0.5,-0.14),Vector3(side*0.086,0.36,0.14)],Vector3.RIGHT*side)
	if variant>=3:
		for side in [-1,1]: Art.box(root_node,Vector3(side*0.205,0.024,0.5),Vector3(0.03,0.006,0.05),Art.material(accent),0.002)

static func _console(parent: Node3D, pos: Vector3, tilt: float) -> Node3D:
	var keys = Node3D.new()
	keys.name = "Teclado"
	parent.add_child(keys)
	keys.position = pos
	keys.rotation.x = tilt
	return keys

# Cranks and pedals: Exercise_Bike_Pedal_A is the crank arm, _B the pedal.
# The left arm is on bike -x (the client's left foot). Nexo and up add toe
# straps, Aster in its accent colour.
static func _cranks(root_node: Node3D, variant: int, accent: Color):
	var cranks = Node3D.new()
	cranks.name = "Bielas"
	root_node.add_child(cranks)
	cranks.position = CRANK
	var strap = Art.material(STRAP if variant<3 else accent.darkened(0.25))
	for side in [-1,1]:
		var pivot = Node3D.new()
		pivot.name = "BielaIzq" if side<0 else "BielaDer"
		cranks.add_child(pivot)
		var arm = Art.imported(pivot,Vector3(side*0.015,0,0),"Exercise_Bike_Pedal_A")
		arm.rotation.y = 0.0 if side>0 else PI
		var pedal = Node3D.new()
		pedal.name = "Pedal"
		pivot.add_child(pedal)
		pedal.position = Vector3(0,-CRANK_ARM,0)
		var plate = Art.imported(pedal,Vector3(side*(PEDAL_OUT-PEDAL_MODEL_X),0,0),"Exercise_Bike_Pedal_B")
		plate.rotation.y = 0.0 if side>0 else PI
		if variant>=1:
			var loop = Art.box(pedal,Vector3(side*PEDAL_OUT,0.024,-0.018),Vector3(0.075,0.012,0.04),strap,0.005)
			loop.name = "Correa"
			for end in [-1,1]: Art.box(pedal,Vector3(side*PEDAL_OUT+end*0.034,0.013,-0.018),Vector3(0.008,0.024,0.036),strap,0.003)
	crank_angle(root_node,0.0)

# Turns the cranks to the client's pedalling angle (cardio_moves.gd): the
# left pedal sits at CRANK+(0,cos a,-sin a)*arm, the right one half a turn on.
static func crank_angle(root_node: Node3D, angle: float):
	var cranks = root_node.get_node_or_null("Bielas")
	if cranks==null: return
	for pivot in cranks.get_children():
		var turn = PI-angle if pivot.name=="BielaIzq" else -angle
		pivot.rotation.x = turn
		pivot.get_node("Pedal").rotation.x = -turn

# World position of a pedal's centre.
static func pedal_point(root_node: Node3D, left: bool) -> Vector3:
	var pedal: Node3D = root_node.get_node("Bielas/"+("BielaIzq" if left else "BielaDer")+"/Pedal")
	return pedal.to_global(Vector3((-1.0 if left else 1.0)*PEDAL_OUT,0,0))

static func rower(root_node: Node3D):
	Detail.contact_shadow(root_node,Vector2(0.67,1.6))
	var strap_mat = Art.material(STRAP)
	for side in [-1,1]:
		Detail.wheel(root_node,Vector3(side*0.27,0.035,-0.6),0.034,0.024)
		Detail.foot(root_node,Vector3(side*0.21,0.012,0.87),Vector3(0.05,0.024,0.06))
		# Strap over the instep, open above the plate.
		var strap = Art.box(root_node,Vector3(side*0.12,0.425,-0.30),Vector3(0.115,0.012,0.045),strap_mat,0.005)
		strap.rotation.x = 0.72
		for end in [-1,1]: Art.box(strap,Vector3(end*0.056,-0.045,0),Vector3(0.008,0.09,0.04),strap_mat,0.003)
		Detail.bolts(root_node,[Vector3(side*0.043,0.31,-0.2),Vector3(side*0.043,0.31,0.75)],Vector3.RIGHT*side,0.008)
	var keys = _console(root_node,Vector3(0,0.898,-0.580),-0.28)
	Detail.button_row(keys,Vector3(-0.036,0,0),4,Vector3(0.024,0,0),CONSOLE_KEYS,Vector3(0.016,0.01,0.006))

static func bench(root_node: Node3D, upholstery: Material, frame: Material):
	Detail.contact_shadow(root_node,Vector2(0.66,1.49))
	if upholstery is StandardMaterial3D: Detail.upholster(upholstery)
	for z in [-0.6,0.6]:
		for x in [-0.15,0.29]: Detail.foot(root_node,Vector3(x,0.008,z),Vector3(0.05,0.016,0.07))
	for side in [-1,1]:
		Detail.bolts(root_node,[Vector3(side*0.24,0.19,-0.54),Vector3(side*0.24,0.19,0.54)],Vector3.RIGHT*side,0.009)
		# Piping along the pad's top edges.
		Art.box(root_node,Vector3(side*0.255,0.39,0),Vector3(0.012,0.012,1.34),frame,0.004)

static func weight_rack(stand: Node3D):
	Detail.contact_shadow(stand,Vector2(1.17,0.4))
	for x in [-0.25,0.25]:
		for z in [-0.23,0.23]: Detail.foot(stand,Vector3(x,0.008,z),Vector3(0.06,0.016,0.05))
	Detail.bolts(stand,[Vector3(-0.05,0.25,0.06),Vector3(0.05,0.25,0.06)],Vector3.BACK,0.01)

# The vending model already has its keypad and coin slot; it gets feet and a
# shadow only.
static func vending(root: Node3D):
	Detail.contact_shadow(root,Vector2(0.4,0.8))
	for x in [-0.16,0.16]:
		for z in [-0.4,0.4]: Detail.foot(root,Vector3(x,0.01,z),Vector3(0.06,0.02,0.06))
