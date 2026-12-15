extends RefCounted

# Roble strength equipment: catalog data, unlocks, fans, full visits, wear,
# saving and the contact rules of the poses (hands on the weights, back on
# the bench, feet on the floor, nothing floating). Run from smoke.gd, which
# owns check() and advance().

const Content = preload("res://scripts/content.gd")
const Strength = preload("res://scripts/strength_art.gd")
const Moves = preload("res://scripts/strength_moves.gd")
const STEP = 1.0/60.0
# Hands may miss a target by this much (the IK clamps unreachable targets).
# The weight sits in the fist, a palm (4.5 cm) past the wrist target.
const REACH = 0.06
# The bones resting on the pad sit within this band above it.
const BACK = Vector2(0.06,0.18)

func run(t, scene, game, path: String):
	_check_content(t)
	game.reset_demo()
	_check_unlocks(t,game)
	var station = _buy(t,game,"dumbbells",2)
	var press = _buy(t,game,"press",3)
	_check_fans(t,game)
	if station.is_empty() or press.is_empty(): return
	_check_visit(t,game,"camila","dumbbells",station)
	_check_visit(t,game,"elias","press",press)
	_check_dumbbell_pose(t,game,station)
	_check_bench_pose(t,game,press)
	_check_routes(t,game)
	_check_save(t,scene,game,path,station,press)
	game.reset_demo()

func _check_content(t):
	t.check(Content.tile_size("dumbbells",0)==Vector2i(4,3) and Content.tile_size("press",0)==Vector2i(4,3),"Dumbbell station and bench press take 4 × 3 cells (2 × 1,5 m)")
	t.check(Content.price("dumbbells")==378 and Content.price("press")==513,"Dumbbells cost 378 and the bench press 513")
	t.check(Content.unlock_level("dumbbells")==2 and Content.unlock_level("press")==3 and "Estación de mancuernas" in Content.unlocks_at(2) and "Press de banca" in Content.unlocks_at(3),"Dumbbells unlock at level 2 and the bench press at level 3")
	t.check("dumbbells" in Content.MACHINE_KINDS and "press" in Content.MACHINE_KINDS and Content.machine_name("press")=="banca de press","Both are machines with a name for reviews")
	var brands = preload("res://scripts/brands.gd")
	t.check(brands.brand_for("dumbbells")=="roble" and brands.brand_for("press")=="roble","Both carry the Roble brand")

func _check_unlocks(t, game):
	game.coins = 3000
	game.sim.level = 1
	game.choose_decor("dumbbells")
	var locked_station = game.selected_decor.is_empty()
	game.sim.level = 2
	game.choose_decor("press")
	t.check(locked_station and game.selected_decor.is_empty(),"Strength equipment stays locked below its level")
	game._cancel_placement()
	if game.build_mode: game.toggle_build_mode()

func _buy(t, game, kind: String, level: int) -> Dictionary:
	var coins_before = game.coins
	game.sim.level = maxi(game.sim.level,level)
	game.choose_decor(kind)
	var cell = Vector2i(-1,-1)
	for y in range(12):
		for x in range(16):
			if cell.x<0 and game._placement_allowed(Vector2i(x,y)): cell = Vector2i(x,y)
	t.check(game.selected_decor==kind and cell.x>=0,"A "+kind+" can be placed once unlocked")
	if cell.x<0: return {}
	game._place(cell)
	if game.build_mode: game.toggle_build_mode()
	var item = game.decorations[-1] if not game.decorations.is_empty() else {}
	t.check(not item.is_empty() and item.kind==kind and float(item.condition)==100.0 and game.coins==coins_before-Content.price(kind) and game.decor_nodes.has(int(item.uid)),"Buying a "+kind+" charges its price and installs it in full condition")
	return item

func _check_fans(t, game):
	var none = {"rower":false,"dumbbells":false,"press":false}
	t.check(game.sim.preferred_machine("camila","bike",none)=="bike" and game.sim.preferred_machine("elias","treadmill",none)=="treadmill","Without strength equipment its fans keep their scheduled machine")
	var ready = game.usable_equipment()
	t.check(ready.dumbbells and ready.press,"Installed strength equipment is usable")
	t.check(game.sim.preferred_machine("camila","bike",ready)=="dumbbells" and game.sim.preferred_machine("elias","treadmill",ready)=="press" and game.sim.preferred_machine("lucia","bike",ready)=="bike" and game.sim.preferred_machine("mateo","bike",{"rower":true,"press":true})=="rower","Fans pick their equipment; other clients and rower fans keep theirs")

# One full visit: reserve, walk, train with the right pose, pay and wear.
func _check_visit(t, game, id: String, kind: String, item: Dictionary):
	# Only this visit: no member from today's agenda competes for the machine.
	game.sim.day_schedule = []
	game.sim.next_appointment = 0
	var c = game._client(id)
	game._begin_client(c,{"id":id,"at":0.0,"machine":"bike","amenity":"drink"})
	t.check(c.preference==kind,id+" switches to the "+kind)
	var action = game.training_action(kind)
	var trained = false
	var visits = game.visits
	for i in range(60*60):
		game._process(STEP)
		if c.stage=="training" and str(c.machine_key)==kind+":"+str(item.uid) and c.node.activity==action: trained = true
		if c.stage=="leaving": break
	t.check(trained,id+" reserves the "+kind+", walks to it and trains ("+action+")")
	t.check(game.visits>visits and float(item.condition)<100.0 and not "bicicleta" in game.rating,"A "+kind+" visit pays, wears the equipment and reviews it")
	c.machine_item = item
	c.waited = 1.0
	c.amenity_used = true
	var result = game.sim.score_visit(c,true)
	var stats = Content.machine_stats(kind)
	t.check(int(result.comfort)==int(stats.comfort) and int(result.quality)==int(stats.quality),"Satisfaction uses the "+kind+" comfort and quality")
	for i in range(60*30):
		if c.stage=="offsite": break
		game._process(STEP)

# Steps a routine frame by frame with a client placed on the equipment.
func _routine(game, id: String, kind: String, item: Dictionary, probe: Callable):
	var c = game._client(id)
	c.preference = kind
	c.machine_item = item
	c.machine_key = kind+":"+str(item.uid)
	c.pair = 0
	c.node.visible = true
	c.node.position = game._machine_workout(c)
	c.stage = "training"
	var length = game._training_time(c)
	var machine: Node3D = game.decor_nodes[int(item.uid)]
	# Placement pops the model in with a scale tween that needs frames to finish.
	machine.scale = Vector3.ONE
	for i in range(int(length/STEP)+1):
		c.time = i*STEP
		c.node.animate(STEP,game.training_action(kind))
		game._strength_frame(c)
		probe.call(c.node,c.time,length,machine)
	c.stage = "offsite"
	c.time = 0.0
	c.node.visible = false
	Moves.carry(machine,null,kind,false)

func _bone(v, name: String) -> Vector3:
	return v.skeleton.global_transform*v._pose_global(v.skeleton.find_bone(name)).origin

func _foot_lift(v, side: String) -> float:
	return absf(_bone(v,"Foot."+side).y-v.global_position.y-v.foot_height())

func _check_dumbbell_pose(t, game, station: Dictionary):
	var worst = {"reach":0.0,"carry":0.0,"rest":0.0,"floor":0.0,"grab":0.0}
	_routine(game,"camila","dumbbells",station,func(v,time,length,machine):
		var holding = Moves.holds("dumbbells",time,length)
		var training = time>Moves.REACH_TIME+Moves.LIFT_TIME and time<length-Moves.REACH_TIME-Moves.LIFT_TIME
		var grabbing = absf(time-Moves.REACH_TIME)<STEP*0.6 or absf(time-(length-Moves.REACH_TIME))<STEP*0.6
		for i in 2:
			var side = ["L","R"][i]
			var bell: Node3D = machine.get_node("Mancuernas/Par0_"+side)
			var slot: Vector3 = machine.global_transform*Strength.pair_slot(0,1 if i==0 else -1)
			if holding: worst.carry = maxf(worst.carry,bell.global_position.distance_to(v.fist(side)))
			else: worst.rest = maxf(worst.rest,bell.global_position.distance_to(slot))
			if grabbing: worst.grab = maxf(worst.grab,v.fist(side).distance_to(slot))
			worst.floor = maxf(worst.floor,_foot_lift(v,side))
			if training:
				var target = v.global_transform*Moves.hand_target(v,side,Moves._dumbbell_hands(time,length).hands[i])
				worst.reach = maxf(worst.reach,v.fist(side).distance_to(target)))
	t.check(worst.grab<0.07,"Hands close on the dumbbells in the rack when taking and returning them (%.3f m)" % worst.grab)
	t.check(worst.carry<0.001 and worst.rest<0.001,"Dumbbells are in the hands or in their slots, never floating")
	t.check(worst.reach<REACH,"Curls and presses reach their targets (%.3f m)" % worst.reach)
	t.check(worst.floor<0.08,"Feet stay on the floor while squatting and lifting (%.3f m)" % worst.floor)

func _check_bench_pose(t, game, press: Dictionary):
	var worst = {"low":9.0,"high":-9.0,"bar":0.0,"rest":0.0,"floor":0.0,"path":0.0,"grab":0.0}
	_routine(game,"elias","press",press,func(v,time,length,machine):
		var bar: Node3D = machine.get_node("Barra")
		var holding = Moves.holds("press",time,length)
		var rest: Vector3 = machine.global_transform*Strength.BAR_REST
		if time>Moves.LIE_TIME and time<length-Moves.LIE_TIME:
			for bone in ["Hips","Chest"]:
				var lift = _bone(v,bone).y-(machine.global_position.y+Strength.PAD_TOP)
				worst.low = minf(worst.low,lift)
				worst.high = maxf(worst.high,lift)
			for side in ["L","R"]: worst.floor = maxf(worst.floor,_foot_lift(v,side))
		if not holding:
			worst.rest = maxf(worst.rest,bar.global_position.distance_to(rest))
			return
		var axis = (machine.global_transform.basis*Vector3.RIGHT).normalized()
		for side in ["L","R"]:
			var off = v.fist(side)-bar.global_position
			worst.bar = maxf(worst.bar,(off-axis*off.dot(axis)).length())
		worst.path = maxf(worst.path,bar.global_position.distance_to(v.global_transform*Moves._bar(time,length)))
		if absf(time-(Moves.LIE_TIME+Moves.GRIP_TIME))<STEP*0.6: worst.grab = bar.global_position.distance_to(rest))
	t.check(worst.low>BACK.x and worst.high<BACK.y,"The client lies with the back on the pad (%.3f–%.3f m above it)" % [worst.low,worst.high])
	t.check(worst.bar<0.05,"Both hands stay on the bar (%.3f m)" % worst.bar)
	t.check(worst.path<0.06 and worst.grab<0.06,"The bar follows the hands along the press and leaves the hooks without a jump (%.3f / %.3f m)" % [worst.path,worst.grab])
	t.check(worst.rest<0.001,"The bar rests on the hooks before and after the set")
	t.check(worst.floor<0.08,"Feet stay on the floor beside the bench (%.3f m)" % worst.floor)

# Clients walk around both footprints and never through them.
func _check_routes(t, game):
	t.footprint_intrusions.clear()
	for id in ["camila","elias","sofia","joaquin"]:
		var c = game._client(id)
		if c.stage=="offsite": game._begin_client(c,{"id":id,"at":0.0,"machine":"bike","amenity":"snack"})
	t.advance(game,40.0,{})
	t.check(t.footprint_intrusions.is_empty(),"Routes to the strength equipment stay off every footprint "+str(t.footprint_intrusions.slice(0,3)))

func _check_save(t, scene, game, path: String, station: Dictionary, press: Dictionary):
	station.condition = 61.0
	game.repair_machines()
	t.check(float(station.condition)==100.0,"Repairing restores the dumbbell station")
	press.condition = 15.0
	t.check(not game._machine_exists("press") and game.sim.preferred_machine("elias","treadmill",game.usable_equipment())=="treadmill","A worn-out bench press sends its fans back to their machine")
	press.condition = 57.0
	game._save()
	var reloaded = scene.instantiate()
	reloaded.save_path = path
	reloaded._load_save()
	var kinds = {}
	for item in reloaded.decorations: kinds[str(item.kind)] = float(item.get("condition",0))
	reloaded.free()
	t.check(kinds.get("dumbbells",0.0)==100.0 and kinds.get("press",0.0)==57.0,"Both survive saving with their condition")
	t.check(game.can_sell(press) and game.sell_value(press)==256 and game.sell_value(station)==189,"Both sell back for half their price")
