extends RefCounted

# Second detail pass on every machine: contact shadows, rubber feet, console
# buttons, and bike pedals that turn with the rider's feet. Higher bike tiers
# must carry visibly more parts. Run from smoke.gd, which owns check().

const Art = preload("res://scripts/art.gd")
const Strength = preload("res://scripts/strength_art.gd")
const MachineDetail = preload("res://scripts/machine_detail.gd")
# Ankle bone to pedal centre while pedalling, in metres.
const PEDAL_CONTACT = 0.06

func run(t, game):
	_check_parts(t,game)
	_check_tiers(t,game)
	_check_pedalling(t,game)

func _builders() -> Dictionary:
	return {
		"treadmill":func(at): return Art.treadmill(at,Vector3.ZERO),
		"bike":func(at): return Art.bike(at,Vector3.ZERO,0),
		"rower":func(at): return Art.rower(at,Vector3.ZERO),
		"bench":func(at): return Art.bench(at,Vector3.ZERO,Art.matte(StandardMaterial3D.new()),Art.material(Color("4a4e57"))),
		"drink":func(at): return Art.vending(at,Vector3.ZERO,"drink"),
		"dumbbells":func(at): return Strength.dumbbell_station(at,Vector3.ZERO),
		"press":func(at): return Strength.bench_press(at,Vector3.ZERO)
	}

func _check_parts(t, game):
	var missing = []
	var builders = _builders()
	for kind in builders:
		var node: Node3D = builders[kind].call(game)
		if node.find_child("Sombra",true,false)==null: missing.append(kind+" sin sombra")
		node.free()
	t.check(missing.is_empty(),"Every machine casts a soft contact shadow "+str(missing))

func _count(node: Node, pattern: String) -> int:
	return node.find_children(pattern,"",true,false).size()

func _keys(node: Node) -> int:
	var keys = node.find_child("Teclado",true,false)
	return 0 if keys==null else keys.get_child_count()

func _check_tiers(t, game):
	var bikes = []
	for variant in range(4): bikes.append(Art.bike(game,Vector3.ZERO,variant))
	var cranks = bikes.all(func(b): return b.get_node_or_null("Bielas/BielaIzq/Pedal")!=null and b.get_node_or_null("Bielas/BielaDer/Pedal")!=null)
	t.check(cranks,"Every bike has two crank arms with pedals")
	t.check(_count(bikes[0],"Correa")==0 and _count(bikes[1],"Correa")==2 and _count(bikes[3],"Correa")==2,"Toe straps start at Nexo; the Kora keeps plain pedals")
	t.check(_keys(bikes[0])<_keys(bikes[1]) and _keys(bikes[1])<_keys(bikes[2]) and _keys(bikes[2])<_keys(bikes[3]),"Each bike tier has more console buttons than the one below")
	t.check(bikes[3].get_child_count()>bikes[0].get_child_count()+4,"An Aster carries clearly more parts than a Kora")
	var left: Vector3 = MachineDetail.pedal_point(bikes[0],true)
	var right: Vector3 = MachineDetail.pedal_point(bikes[0],false)
	MachineDetail.crank_angle(bikes[0],PI/2)
	var turned: Vector3 = MachineDetail.pedal_point(bikes[0],true)
	t.check(absf((left+right).y*0.5-MachineDetail.CRANK.y)<0.01 and left.x<0 and right.x>0 and turned.distance_to(left)>0.2,"Pedals sit opposite each other around the crank and turn with it")
	for bike in bikes: bike.free()

# A client pedals a placed bike: both feet stay on their pedals all along.
func _check_pedalling(t, game):
	game.reset_demo()
	game.coins = 2000
	game.choose_decor("bike","kora")
	var placed = false
	for y in range(12):
		for x in range(16):
			if not placed and game._placement_allowed(Vector2i(x,y)):
				game._place(Vector2i(x,y))
				placed = true
	if game.build_mode: game.toggle_build_mode()
	var bike: Dictionary = {}
	for item in game.decorations:
		if item.kind=="bike" and bike.is_empty(): bike = item
	if bike.is_empty():
		t.check(false,"A bike can be placed to pedal")
		return
	# Only this visit: no member from today's agenda competes for the bike.
	game.sim.day_schedule = []
	game.sim.next_appointment = 0
	var c = game.clients[0]
	game._begin_client(c,{"id":c.id,"at":0.0,"machine":"bike","amenity":"drink"})
	var node: Node3D = game.decor_nodes[int(bike.uid)]
	node.scale = Vector3.ONE
	var worst = 0.0
	var frames = 0
	for i in range(60*60):
		game._process(1.0/60.0)
		if c.stage=="training" and c.time>0.0 and c.node.activity=="bike" and c.machine_item==bike:
			frames += 1
			for side in [["L",true],["R",false]]: worst = maxf(worst,c.node.ball(side[0]).distance_to(MachineDetail.pedal_point(node,side[1])))
		if c.stage=="leaving": break
	t.check(frames>30 and worst<PEDAL_CONTACT,"While pedalling each foot stays on its pedal (worst %.3f m over %d frames)" % [worst,frames])
	game.reset_demo()
