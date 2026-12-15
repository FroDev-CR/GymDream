extends SceneTree

const Content = preload("res://scripts/content.gd")
const Fit = preload("res://tests/fit.gd")
const Room = preload("res://scripts/room.gd")
const Accounts = preload("res://tests/accounts.gd")
const BrandChecks = preload("res://tests/brands.gd")
const StrengthChecks = preload("res://tests/strength.gd")
const DetailChecks = preload("res://tests/detail.gd")
const PolishChecks = preload("res://tests/polish.gd")
const BusinessChecks = preload("res://tests/business.gd")
const NpcChecks = preload("res://tests/npc.gd")
const FameChecks = preload("res://tests/fame.gd")
const InfluencerChecks = preload("res://tests/influencers.gd")
const PerfChecks = preload("res://tests/perf.gd")
const LimpiezaChecks = preload("res://tests/limpieza.gd")
const PosturasChecks = preload("res://tests/posturas.gd")
const InterfazChecks = preload("res://tests/interfaz.gd")
const Schedule = preload("res://scripts/schedule.gd")
var failures = 0

func _initialize():
	call_deferred("run")

func check(condition: bool, message: String):
	if condition: print("PASS: "+message)
	else:
		push_error("FAIL: "+message)
		failures += 1

# Stages where a client is on foot and must stay off every footprint.
const ON_FOOT = ["arriving","checkin","waiting","approaching","activity","amenity_walk","amenity_use","leaving"]
var footprint_intrusions: Array = []

func _blocked_cells(game) -> Dictionary:
	var cells = {}
	for id in Content.FIXTURES:
		for cell in game._fixture_cells(id): cells[cell] = id
	for item in game.decorations:
		for cell in game._item_cells(item): cells[cell] = str(item.kind)
	return cells

func advance(game, seconds: float, observations: Dictionary):
	var blocked = _blocked_cells(game)
	for i in range(int(seconds*60)):
		game._process(1.0/60.0)
		if "no pude entrenar" in game.rating: observations["missed"] = true
		for c in game.clients:
			if c.preference=="bike" and c.stage=="training": observations["bike"] = true
			if c.amenity_used: observations["amenity"] = true
			if not c.stage in ON_FOOT: continue
			var here = game._cell(c.node.position)
			if blocked.has(here): footprint_intrusions.append(str(c.id)+" "+str(c.stage)+" pisa "+str(blocked[here]))
			for point in c.route:
				if blocked.has(game._cell(point)): footprint_intrusions.append(str(c.id)+" ruta por "+str(blocked[game._cell(point)]))

# With nobody in the club the clock hurries to the next appointment; with a
# client inside, or while editing, it keeps the normal pace. Speed cycles 1-2-3×.
func check_idle_rush(game):
	var start = game.day_clock
	game._process(0.1)
	var empty_step = game.day_clock-start
	var visitor = game.clients[0]
	visitor.stage = "leaving"
	start = game.day_clock
	game._process(0.1)
	var busy_step = game.day_clock-start
	visitor.stage = "offsite"
	visitor.node.visible = false
	check(is_equal_approx(empty_step,0.01*game.IDLE_RUSH) and is_equal_approx(busy_step,0.01),"An empty club's clock runs %d× faster; with a client inside it keeps the normal pace" % int(game.IDLE_RUSH))
	var speeds = []
	for i in range(3):
		game.toggle_speed()
		speeds.append(game.speed)
	check(speeds==[2.0,3.0,1.0],"The speed button cycles 2×, 3× and back to 1×")
	game.day_clock = 11.0

func _remove_save(path: String):
	if FileAccess.file_exists(path+".opiniones"): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".opiniones"))
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func run():
	var scene = load("res://main.tscn")
	var game = scene.instantiate()
	game.save_path = "user://smoke-save-%d.json" % Time.get_ticks_usec()
	var save_path: String = game.save_path
	root.add_child(game)
	game.set_process(false)
	check_idle_rush(game)
	# The legacy timing checks below assume the clock never hurries.
	game.idle_rush = 1.0
	var clock_before = game.day_clock
	game._process(0.1)
	check(is_equal_approx(game.day_clock-clock_before,0.01),"Normal clock advances one displayed minute per real second")
	game.day_clock = clock_before
	# Replay the legacy high-traffic scenario to stress queues and collisions.
	game.calendar_rate = 1.0
	# Fixed seed so the generated daily schedules repeat between runs.
	game.sim.seed = 4242
	use_legacy_schedule(game)
	check(game.clients.size()==Content.PEOPLE.size() and game.week_day==0 and game.day_clock==11.0,"Ten distinct visitors start on Monday")
	var ids = {}
	for profile in Content.PEOPLE: ids[profile.id] = true
	check(ids.size()==Content.PEOPLE.size() and Content.people_for_level(1).size()==10 and Content.WEEK.size()==7 and Content.WEEK[0].size()==4,"Seven-day schedule covers ten named profiles")
	check(Content.BIKES.size()==4 and Content.BIKES[0].price<Content.BIKES[3].price and Content.BIKES[0].comfort<Content.BIKES[3].comfort,"Bike tiers increase in price and comfort")
	var modular = true
	for kind in Content.FURNITURE:
		var cells: Vector2i = Content.tile_size(kind,0)
		var bounds: Vector2 = Content.dimensions(kind,0)
		if bounds.x>float(cells.x)*0.5 or bounds.y>float(cells.y)*0.5: modular = false
	check(modular and Content.FURNITURE.stool.size==Vector2i.ONE and Content.FIXTURES.size()==8 and game.fixture_nodes.size()==Content.FIXTURES.size(),"Purchased and starting floor objects declare whole-tile sizes")
	var fixtures_clear = true
	for id in Content.FIXTURES:
		var state = game._fixture_data(id)
		if not game._placement_allowed(Vector2i(int(state.x),int(state.y)),id,int(state.turns),-1,id): fixtures_clear = false
	check(fixtures_clear,"Every starting floor object has a legal initial footprint")
	check(game._placement_allowed(Vector2i(7,9),"plant") and game._placement_allowed(Vector2i(15,11),"plant"),"Free aisle edges and the far floor corner accept one-cell furniture")
	game.select_floor()
	game.choose_floor_brush(0)
	game.paint_floor(Vector2i(7,3))
	check(game.floor_tiles.get("7:3",-1)==0,"Oak can cover a rubber cell with the default wood style active")
	game.toggle_build_mode()
	test_construction_drag(game)
	var seen = {}
	advance(game,50.0,seen)
	check(game.visits>=1 and seen.get("missed",false),"Appointments create a visit and a missing-bike complaint")
	check(game.reviews_count>=2 and not game.last_visit.is_empty(),"Visits produce scored reviews")
	var before = game.elapsed
	game.paused = true
	advance(game,1.0,{})
	check(game.elapsed==before,"Pause freezes the calendar and visitors")
	game.paused = false
	game.coins = 2000
	# Placement checks below use every catalog item, so skip the level locks.
	game.sim.level = 5
	game.choose_decor("bike","kora")
	check(game._placement_allowed(Vector2i(10,9)),"First bike has a clear placement slot")
	game._place(Vector2i(10,9))
	game.choose_decor("drink")
	check(game._placement_allowed(Vector2i(14,8)),"Drink machine has a clear service slot")
	game._place(Vector2i(14,8))
	game.choose_decor("snack")
	check(game._placement_allowed(Vector2i(14,10)),"Snack machine has a clear service slot")
	game._place(Vector2i(14,10))
	check(game.decorations.size()==3 and game.coins==1648,"Purchases charge their listed prices")
	# El instante de salida depende de quién cedió el paso. Aislar la ocupación.
	var peaton = game.clients.filter(func(c): return c.stage=="offsite")[0]
	var antes_de_salir = peaton.node.position
	var paso_libre = game._placement_allowed(Vector2i(5,10),"plant")
	peaton.stage = "leaving"
	peaton.node.position = game._point(Vector2i(5,10))
	check(paso_libre and not game._placement_allowed(Vector2i(5,10),"plant"),"A client walking out still occupies their grid cell")
	peaton.stage = "offsite"
	peaton.node.position = antes_de_salir
	check(game._placement_allowed(Vector2i(6,10),"bike"),"Bikes can use other free grid areas beyond the original preset zone")
	check(not game._placement_allowed(Vector2i(8,10),"plant"),"Construction keeps the entrance aisle free")
	game.choose_decor("plant")
	check(game._placement_allowed(Vector2i(4,10)),"Furniture footprint fits a free floor position")
	game._place(Vector2i(4,10))
	var plant_id = int(game.decorations[3].uid)
	game.toggle_build_mode()
	game.select_item(plant_id)
	game.rotate_selected()
	check(int(game.decorations[3].turns)==1,"Selected furniture rotates in quarter turns")
	game.rotate_selected(-1)
	check(int(game.decorations[3].turns)==0,"Selected furniture rotates back to the left")
	game.move_selected()
	check(game._placement_allowed(Vector2i(6,10)),"Moving an item ignores its old footprint but respects neighbours")
	game._place(Vector2i(6,10))
	check(int(game.decorations[3].x)==6 and game.decor_nodes[plant_id].visible,"Moving updates the saved item and visible scene node")
	game.choose_floor_brush(2)
	check(game.floor_paint<0,"Object selection cannot activate floor editing")
	game.select_floor()
	check(game.selected_floor and game.selected_item_id<0 and game.selected_fixture.is_empty() and not game.ui.move_button.is_visible_in_tree() and game.ui.shop.tile_tools.is_ancestor_of(game.ui.floor_brush_buttons[0]),"Floor tools live in the catalog and floor selection hides object actions")
	game.choose_floor_brush(2)
	game.paint_floor(Vector2i(4,4))
	check(int(game.floor_tiles.get("4:4",-1))==2,"Floor tiles can be painted independently")
	game.select_fixture("treadmill")
	check(game.selected_fixture=="treadmill" and game.selected_item_id==-1 and game.floor_paint<0 and game.ui.move_button.is_visible_in_tree() and not "build_panel" in game.ui,"Tapping starting equipment selects only that object")
	var desk_touch = game.camera.unproject_position(Vector3(-2.9,1.12,1.75))
	check(game._build_object_at(desk_touch).get("fixture","")=="reception","Object picking follows visible furniture rather than the floor underneath")
	var empty_touch = game.camera.unproject_position(game._point(Vector2i(7,7)))
	check(game._build_object_at(empty_touch).is_empty(),"Bare floor does not select a nearby object")
	game.select_fixture("rack")
	var rack_home = game._fixture_data("rack").duplicate()
	var rack_target = Vector2i(-1,-1)
	for y in range(12):
		for x in range(16):
			var cell = Vector2i(x,y)
			if cell!=Vector2i(int(rack_home.x),int(rack_home.y)) and game._placement_allowed(cell,"rack",0,-1,"rack"):
				rack_target = cell
				break
		if rack_target.x>=0: break
	check(rack_target.x>=0,"Starting fixtures have legal alternative grid positions")
	if rack_target.x>=0:
		game.move_selected()
		game._place(rack_target)
		check(int(game._fixture_data("rack").x)==rack_target.x and game.fixture_nodes.rack.visible,"Moving an initial machine updates the scene")
		game.select_fixture("rack")
		var old_turn = int(game._fixture_data("rack").turns)
		game.rotate_selected()
		check(int(game._fixture_data("rack").turns)!=old_turn or not game._placement_allowed(rack_target,"rack",1,-1,"rack"),"Initial machine rotation obeys grid clearance")
	game.toggle_build_mode()
	game.undo_decoration()
	check(game.decorations.size()==3 and game.coins==1648-game.MAT_PRICE,"Undo returns the edited decoration and its price")
	seen = {}
	advance(game,190.0,seen)
	check(seen.get("bike",false),"A scheduled visitor trains on the purchased bike")
	check(seen.get("amenity",false),"Scheduled routine uses a drink or snack machine")
	check(game.week_day>=2,"Calendar advances into later weekdays")
	check(float(game.decorations[0].condition)<100.0,"Bike condition wears with use")
	# Con separación física un visitante puede estar cruzando la futura huella.
	for intento in 32:
		if game._placement_allowed(Vector2i(5,10),"bike",0): break
		advance(game,0.5,seen)
	game.choose_decor("bike","aster")
	check(not game._placement_allowed(Vector2i(10,9)),"New furniture cannot overlap an existing machine")
	check(game._placement_allowed(Vector2i(5,10)),"Premium bike can coexist with the first bike and services while keeping access clear")
	game._place(Vector2i(5,10))
	check(game.decorations.size()>3 and game.decorations[3].model=="aster" and game.decorations[3].price==918,"Premium bike keeps its own model and price")
	var coins_before_repair = game.coins
	game.repair_machines()
	check(float(game.decorations[0].condition)==100.0 and game.coins<coins_before_repair,"Repair restores condition and charges coins")
	advance(game,480.0,{})
	check(game.customer_progress.size()>=10 and game.week_number>=2,"All ten NPCs complete a scheduled visit across a full week")
	check(footprint_intrusions.is_empty(),"No client route or walking position falls inside a footprint "+str(footprint_intrusions.slice(0,3)))
	check(_fixtures_fit_footprints(game),"Starting fixtures are drawn inside their footprints")
	game._save()
	var restored = scene.instantiate()
	restored.save_path = game.save_path
	restored._load_save()
	check(restored.decorations.size()==4 and restored.week_day==game.week_day and restored.customer_progress.size()>0,"Machines, schedule and visitor mood reload")
	check(int(restored.floor_tiles.get("4:4",-1))==2 and int(restored.decorations[0].uid)>0,"Painted floor and stable item identifiers reload")
	check(restored._fixture_data("rack")==game._fixture_data("rack"),"Moved starting objects reload in their saved positions")
	restored.free()
	var legacy_file = FileAccess.open(game.save_path,FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify({"version":3,"coins":250,"decorations":[{"kind":"bike","model":"kora","x":10,"y":9,"condition":78.0}]}))
	legacy_file.close()
	var legacy = scene.instantiate()
	legacy.save_path = game.save_path
	legacy._load_save()
	check(legacy.decorations.size()==1 and int(legacy.decorations[0].uid)>0 and int(legacy.decorations[0].turns)==0,"Older saves gain item IDs and default orientation without losing purchases")
	legacy.free()
	game.reset_demo()
	check(game.decorations.is_empty() and game.coins==2000 and game.visits==0 and game.week_day==0 and game.customer_progress.is_empty() and game._fixture_data("rack")==rack_home,"Reset clears purchases, restores the room and resets visitor state")
	check_models_fit(game)
	check_room_style(game)
	check_characters(game)
	check_character_scale(game)
	check_front_access(game)
	check_save_footprints(scene,save_path)
	check_bike_complaints(game)
	check_pending_appointments(game)
	check_single_price_source(game)
	check_selling(game)
	check_gym_levels(scene,game,save_path)
	check_daily_schedule(game)
	check_weekly_goals(scene,game,save_path)
	check_later_weeks()
	check_tutorial(scene,game,save_path)
	check_cosmetics(scene,game,save_path)
	check_rower(scene,game,save_path)
	StrengthChecks.new().run(self,scene,game,save_path)
	DetailChecks.new().run(self,game)
	PolishChecks.new().run(self,game)
	BusinessChecks.new().run(self,game)
	NpcChecks.new().run(self,game)
	preload("res://tests/cruces.gd").new().run(self,game)
	FameChecks.new().run(self,game)
	InfluencerChecks.new().run(self,game)
	PerfChecks.new().run(self,game)
	LimpiezaChecks.new().run(self,game)
	PosturasChecks.new().run(self)
	InterfazChecks.new().run(self,game)
	preload("res://tests/codex_ronda3.gd").new().run(self,game) # Codex: tercera ronda.
	preload("res://tests/reloj.gd").new().run(self,game)
	preload("res://tests/subirse.gd").new().run(self,game)
	preload("res://tests/codex_contenido.gd").new().run(self,game) # Codex: contratos de contenido.
	check_expansion(scene,game)
	check_local_design(scene,game)
	check_upper_storey(scene,game)
	check_happiness_meter(game)
	check_view_controls(game)
	check_build_cards(game)
	BrandChecks.new().run(self,game)
	Accounts.new().run(self)
	game.free()
	_remove_save(save_path)
	print("SMOKE_RESULT: "+str(failures)+" failures")
	quit(0 if failures==0 else 1)

# Every rendered object, in every orientation, stays inside its footprint and
# imported machines keep real-world proportions.
func pointer(game, point: Vector2, pressed: bool):
	var event = InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	game._unhandled_input(event)

func test_construction_drag(game):
	game.toggle_build_mode()
	var home = game._fixture_data("bench").duplicate()
	var origin = Vector2i(home.x,home.y)
	var start = game.camera.unproject_position(game._fixture_position("bench")+Vector3.UP*0.42)
	var goal = Vector2i(13,7)
	var finish = start + game.camera.unproject_position(game._point(goal)) - game.camera.unproject_position(game._point(origin))
	var motion = InputEventMouseMotion.new()
	pointer(game,start,true)
	motion.position = finish
	game._unhandled_input(motion)
	check(game.dragging_object and game.ghost_cell==goal and game.ghost_valid,"Dragging the bench keeps its grab offset and snaps to the target cell")
	pointer(game,finish,false)
	check(int(game._fixture_data("bench").x)==goal.x and int(game._fixture_data("bench").y)==goal.y,"Releasing a drag moves the starting fixture")
	start = game.camera.unproject_position(game._fixture_position("bench")+Vector3.UP*0.42)
	var blocked = Vector2i(8,10)
	finish = start + game.camera.unproject_position(game._point(blocked)) - game.camera.unproject_position(game._point(goal))
	pointer(game,start,true)
	motion.position = finish
	game._unhandled_input(motion)
	check(game.dragging_object and not game.ghost_valid,"An occupied doorway gives invalid drag feedback")
	pointer(game,finish,false)
	check(game.selected_decor.is_empty() and game.fixture_nodes.bench.visible and int(game._fixture_data("bench").x)==goal.x,"Dropping on the doorway restores the bench")
	game.select_fixture("bench")
	game.move_selected()
	game._place(origin)
	game.toggle_build_mode()

func check_models_fit(game):
	var outside = []
	for entry in Fit.measure(game):
		if float(entry.overflow)>Fit.TOLERANCE: outside.append(str(entry.name))
	check(outside.is_empty(),"Every model fits its footprint in all four turns "+str(outside))
	var sizes = {}
	for entry in Fit.measure(game): sizes[str(entry.name)] = entry.size
	var bike: Vector3 = sizes["bike/kora giro 0"]
	var rower: Vector3 = sizes["rower/remo giro 0"]
	var treadmill = Fit.world_aabb(game.fixture_nodes.treadmill).size
	check(bike.y>1.0 and bike.y<1.3 and bike.z<treadmill.z and rower.y<bike.y and treadmill.y>bike.y,"Bike, rower and treadmill keep real-world proportions")

# Thin 3D walls and no outlines: no 2D wall cards or inverted-hull edges.
func check_room_style(game):
	var outlined = 0
	for node in game.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = node
		for material in [mesh.material_override]+range(mesh.get_surface_override_material_count()).map(func(i): return mesh.get_surface_override_material(i)):
			if material is StandardMaterial3D and (material.grow or material.next_pass!=null): outlined += 1
	check(game.world.find_children("*","Sprite3D",true,false).is_empty() and outlined==0,"The room has no 2D wall cards and no outlines")
	var lights = game.find_children("*","Light3D",true,false).filter(func(l): return l.get_viewport()==game.get_viewport())
	check(lights.size()==2 and game.sun in lights and game.sun is DirectionalLight3D and game.sun.shadow_enabled and game.sun.shadow_blur>=2.0 and game.clima.lampara in lights and not game.clima.lampara.shadow_enabled,"Solo el sol proyecta sombras suaves y la luz interior acompaña el anochecer")
	var floors_ok = game.floor_materials.size()==2
	for mat in game.floor_materials:
		if mat.roughness<0.9 or mat.metallic!=0.0 or mat.albedo_texture==null: floors_ok = false
	check(floors_ok and "WoodFloor" in game.floor_materials[0].albedo_texture.resource_path and "Rubber" in game.floor_materials[1].albedo_texture.resource_path,"Wood and rubber floors are matte (roughness 0.9-1, metallic 0)")
	check(Room.WALL_THICKNESS<=0.16 and Room.WALL_THICKNESS>=0.12,"Interior walls are about 15 cm thick")

# Every client is a dressed Kenney character in their own colors, with a clip
# for each action the game asks for.
func check_characters(game):
	var dressed = 0
	var animated = 0
	for profile in Content.PEOPLE:
		var person = game.customer_nodes[profile.id]
		if person.body==null or not "quaternius" in person.body.scene_file_path: continue
		if person.outfit_materials.is_empty(): continue
		var shirt: Color = person.outfit_materials[0].albedo_color
		var skin = Color(profile.skin)
		if shirt.is_equal_approx(person.shirt_against(Color(profile.shirt),skin)) and Vector3(shirt.r-skin.r,shirt.g-skin.g,shirt.b-skin.b).length()>=0.2: dressed += 1
		var clips = 0
		for action in ["idle","walk","run","bike","row"]:
			if person.animation_player.has_animation(person.clip_for(action)): clips += 1
		if clips==5: animated += 1
	check(dressed==Content.PEOPLE.size(),"Every client is a Quaternius character in their own shirt color, clearly apart from their skin")
	check(animated==Content.PEOPLE.size(),"Every client has idle, walk, run, bike and row animations")
	var person = game.customer_nodes[Content.PEOPLE[0].id]
	person.animate(0.1,"bike")
	var hip = _bone_local(person,"Hips")
	var knee = _bone_local(person,"LowerLeg.L")
	check(knee.z-hip.z>0.2,"Riders sit with their thighs forward on the bike")
	person.animate(0.1,"idle")

# People are adult-sized next to the furniture: 1.55-1.85 m, the desk top
# (about 1.05 m) reaches their waist, and a rider's hips rest on the seat.
func check_character_scale(game):
	var desk_top = 0.0
	for part in game.fixture_nodes["reception"].find_children("*","MeshInstance3D",true,false):
		if part is MeshInstance3D and part.get_aabb().size.x>1.5: desk_top = maxf(desk_top,(part.global_transform*part.get_aabb()).end.y)
	var heights = game.customer_nodes.values().map(func(p): return p.standing_height())
	check(heights.min()>=1.55 and heights.max()<=1.85,"Clients stand 1.55-1.85 m tall")
	check(desk_top>=0.95 and desk_top<=1.15 and heights.min()/desk_top>1.4,"The desk top (about 1.05 m) reaches a client's waist")
	var item = {"uid":-950,"kind":"bike","model":"kora","x":9,"y":6,"turns":0}
	game._spawn_decoration(item)
	var seat_top = Fit.world_aabb(game.decor_nodes[-950].get_child(1)).end.y
	var person = game.customer_nodes[Content.PEOPLE[0].id]
	var c = {"preference":"bike","machine_item":item,"node":person}
	person.position = game._machine_workout(c)
	person.rotation.y = PI
	person.animate(0.5,"bike")
	var hip = person.skeleton.global_transform*person._pose_global(person.skeleton.find_bone("Hips")).origin
	check(hip.y>seat_top and hip.y<seat_top+0.2,"A rider's hips rest on the bike seat (hip %.2f m, seat %.2f m)" % [hip.y,seat_top])
	var feet = [person.skeleton.global_transform*person._pose_global(person.skeleton.find_bone("Foot.L")).origin,person.skeleton.global_transform*person._pose_global(person.skeleton.find_bone("Foot.R")).origin]
	check(feet.all(func(f): return f.y>0.15 and f.y<seat_top-0.2),"A rider's feet are up on the pedals, not on the floor")
	person.animate(0.1,"idle")
	game.decor_nodes[-950].queue_free()
	game.decor_nodes.erase(-950)

# A bone's position in the person's own space (facing +z).
func _bone_local(person, bone: String) -> Vector3:
	var index = person.skeleton.find_bone(bone)
	return person.global_transform.affine_inverse()*(person.skeleton.global_transform*person._pose_global(index).origin)

# Clients step on from the user side (local +z) when that side is free.
func check_front_access(game):
	game.coins = 5000
	game.sim.level = 5
	var placed = []
	for turns in range(4):
		var item = {"uid":-800-turns,"kind":"bike","model":"kora","x":5+turns*3,"y":5,"turns":turns}
		var cells = game._item_cells(item)
		var expected = game._front_direction(turns)
		var access = game._cell(game._access_point(item,Vector3(0.25,0,2.25)))
		var on_front = false
		for cell in cells:
			if cell+expected==access: on_front = true
		placed.append(on_front)
	check(placed==[true,true,true,true],"Machines are entered from their user side in every orientation")
	var drink = {"uid":-810,"kind":"drink","x":6,"y":6,"turns":0}
	var drink_access = game._cell(game._access_point(drink,Vector3(0.25,0,2.25)))
	check(drink_access.x==7 and drink_access.y in [5,6],"Vending machines are used from their glass front")

func _fixtures_fit_footprints(game) -> bool:
	for entry in Fit.measure_fixtures(game):
		if float(entry.overflow)>Fit.TOLERANCE and not str(entry.name).begins_with("plant"):
			push_error(str(entry.name)+" sobresale "+str(entry.overflow))
			return false
	return true

# a) Loading validates every cell of a saved footprint, not just its anchor.
func check_save_footprints(scene, path: String):
	var probe = scene.instantiate()
	var reception: Vector2i = probe._fixture_home_anchor("reception")
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":5,"coins":250,"decorations":[
		{"uid":1,"kind":"bike","model":"kora","x":10,"y":9},
		{"uid":2,"kind":"bike","model":"kora","x":11,"y":9},
		{"uid":3,"kind":"bike","model":"kora","x":15,"y":9},
		{"uid":4,"kind":"drink","x":14,"y":0},
		{"uid":5,"kind":"plant","x":reception.x,"y":reception.y},
		{"uid":6,"kind":"drink","x":14,"y":8,"price":1}]}))
	file.close()
	probe.save_path = path
	probe._load_save()
	var kept = []
	for item in probe.decorations: kept.append(int(item.uid))
	check(kept==[1,6] and int(probe.decorations[1].price)==Content.price("drink"),"Loading takes prices from Content and drops saved items whose footprint leaves the grid or overlaps items and fixtures")
	probe.free()

# b) "Fuera de servicio" only when no bike was usable and one is broken.
func check_bike_complaints(game):
	game.decorations = [{"uid":901,"kind":"bike","model":"kora","x":10,"y":9,"turns":0,"price":120,"condition":10.0},{"uid":902,"kind":"bike","model":"kora","x":5,"y":10,"turns":0,"price":120,"condition":90.0}]
	var c = game._client("mateo")
	c.preference = "bike"
	c.amenity = "snack"
	game._complete_visit(c,false)
	check("no pude entrenar" in game.rating and not "fuera de servicio" in game.rating,"A busy healthy bike yields a waiting complaint, not an out-of-service one")
	game.decorations.remove_at(1)
	game._complete_visit(c,false)
	check("fuera de servicio" in game.rating,"Only broken bikes yield the out-of-service complaint")
	game.ui.open_history()
	check(game.comments.size()>=2 and game.ui.history.visible and game.ui.history_list.get_child_count()==game.comments.size(),"Opinions retain successive comments in the history panel")
	var log_reload = load("res://main.tscn").instantiate()
	log_reload.save_path = game.save_path
	log_reload._load_save()
	check(log_reload.comments==game.comments,"The comment history survives reloading")
	log_reload.free()
	game.decorations.clear()
	game.reset_demo()

# The legacy scenarios replay the fixed weekly agenda (every profile, one
# visit each), independent of membership and personality schedules.
func use_legacy_schedule(game,generated := true):
	var sim = game.sim
	if generated: sim.day_schedule = Schedule.build(sim.seed,sim.week_number,sim.week_day,sim.reputation,sim.level,sim.customer_progress)
	else: sim.day_schedule = Content.WEEK[sim.week_day].duplicate(true)
	sim.skip_past_appointments()

# c) A due appointment waits for its client instead of being lost.
func check_pending_appointments(game):
	var sofia = game._client("sofia")
	sofia.stage = "amenity_use"
	game.day_clock = 11.9
	use_legacy_schedule(game,false)
	game._advance_calendar(0.2)
	check(game.pending_appointments.size()==1 and sofia.stage=="amenity_use","Appointment for a client still in the gym is queued")
	sofia.stage = "offsite"
	game._advance_calendar(0.01)
	check(game.pending_appointments.is_empty() and sofia.stage=="arriving","Queued appointment starts once the client is offsite the same day")
	var diego = game._client("diego")
	diego.stage = "training"
	game.day_clock = 69.9
	game._advance_calendar(0.2)
	game._save()
	var reloaded = load("res://main.tscn").instantiate()
	reloaded.save_path = game.save_path
	reloaded._load_save()
	check(reloaded.pending_appointments.size()==1 and reloaded.pending_appointments[0].id=="diego","Queued appointments survive saving and loading")
	reloaded.free()
	diego.stage = "offsite"
	sofia.stage = "amenity_use"
	game.pending_appointments = [Content.WEEK[0][0]]
	game.day_clock = 95.95
	game._advance_calendar(0.1)
	check(game.pending_appointments.is_empty() and sofia.stage=="amenity_use","Changing day discards stale pending appointments")
	game.reset_demo()

# d) One price source for catalog, purchase and loading.
func check_single_price_source(game):
	var listed = true
	for kind in ["drink","snack","plant","stool"]:
		if Content.price(kind)!=roundi(Content.FURNITURE[kind].price*(1.35 if kind in Content.MACHINE_KINDS else 1.0)): listed = false
	check(listed and Content.price("drink")==100 and Content.price("snack")==90 and Content.price("plant")==35 and Content.price("stool")==25 and Content.price("bike","aster")==918,"Content holds every purchase price")
	game.coins = 500
	game.sim.level = 2
	game.choose_decor("snack")
	game._place(Vector2i(14,10))
	check(game.coins==500-Content.price("snack") and int(game.decorations[0].price)==Content.price("snack"),"Purchases charge the price listed in Content")
	game.reset_demo()

# e) Selling a bike or service in build mode refunds half, never while in use.
func check_selling(game):
	game.coins = 1000
	game.sim.level = 2
	game.choose_decor("bike","nexo")
	game._place(Vector2i(10,9))
	var bike = game.decorations[0]
	var uid = int(bike.uid)
	var coins_after_buy = game.coins
	game.toggle_build_mode()
	game.select_item(uid)
	check(game.ui.sell_button.is_visible_in_tree() and game.can_sell(bike) and not game.can_sell({"kind":"plant"}),"Sell button appears for a selected bike and not for decoration")
	game.machine_users["bike:"+str(uid)] = "mateo"
	game.sell_selected()
	check(game.decorations.size()==1 and game.coins==coins_after_buy,"A bike in use cannot be sold")
	game.machine_users["bike:"+str(uid)] = ""
	game.sell_selected()
	check(game.decorations.is_empty() and game.coins==coins_after_buy+Content.price("bike","nexo")/2 and not game.decor_nodes.has(uid),"Selling refunds half the price and removes the bike")
	game.toggle_build_mode()
	game.reset_demo()

# Gym level grows with visits and reputation, unlocks catalog items, never drops.
func check_gym_levels(scene, game, path: String):
	check(game.sim.level==1 and not game.sim.is_unlocked("bike","aster") and game.sim.is_unlocked("bike","kora"),"A new gym starts at level 1 with only basic items")
	game.choose_decor("snack")
	check(game.selected_decor.is_empty(),"Locked catalog items cannot be placed")
	game.ui.refresh()
	var aster_button = {}
	for entry in game.ui.catalog_buttons:
		if entry.model=="aster": aster_button = entry
	check(aster_button.button.disabled and aster_button.button.text=="Nivel 4","Catalog shows the level that unlocks a locked item")
	game.sim.visits = 15
	game.sim.reputation = 52.0
	check(game.sim.update_level()==2 and game.sim.is_unlocked("snack") and "Snacks" in Content.unlocks_at(2),"Reaching the visit and reputation goals raises the gym level")
	game.sim.reputation = 10.0
	check(game.sim.update_level()==0 and game.sim.level==2,"Gym level never drops when reputation falls")
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":5,"visits":50,"reputation":60.0}))
	file.close()
	var legacy = scene.instantiate()
	legacy.save_path = path
	legacy._load_save()
	check(legacy.sim.level==3,"Older saves receive the level their visits and reputation earn")
	legacy.free()
	game.reset_demo()

# Reputation sets the daily count, loyalty adds or skips visits, levels add clients.
func check_daily_schedule(game):
	var Schedule = load("res://scripts/schedule.gd")
	check(Content.appointments_for(30.0)==3 and Content.appointments_for(50.0)==4 and Content.appointments_for(65.0)==5 and Content.appointments_for(75.0)==6 and Content.appointments_for(85.0)==7,"Reputation tiers set 3 to 7 appointments per day")
	var busy = Schedule.build(7,1,0,85.0,1,{})
	var unique = {}
	var sorted = true
	for i in range(busy.size()):
		unique[busy[i].id] = true
		if i>0 and float(busy[i].at)<float(busy[i-1].at): sorted = false
	check(busy.size()==7 and unique.size()==7 and sorted,"An excellent reputation fills seven distinct, ordered appointments")
	check(Schedule.build(7,1,0,85.0,1,{})==busy and Schedule.build(7,1,0,30.0,1,{}).size()==3,"Schedules are reproducible from the saved seed and shrink with low reputation")
	var only_base = true
	for entry in busy:
		if int(Content.person(entry.id).get("unlock",1))>1: only_base = false
	var newcomers = false
	for day in range(7):
		for entry in Schedule.build(11,2,day,85.0,5,{}):
			if int(Content.person(entry.id).get("unlock",1))>1: newcomers = true
	check(only_base and newcomers,"New clients join the schedule only after their gym level")
	var unhappy = {}
	for entry in Content.WEEK[0]: unhappy[entry.id] = {"loyalty":10}
	var skipped = 0
	for seed in range(60):
		for entry in Schedule.build(seed,1,0,50.0,1,unhappy):
			if entry.get("skipped",false): skipped += 1
	check(skipped>40 and skipped<200,"Clients with low loyalty sometimes miss appointments")
	var loyal_found = false
	for seed in range(40):
		var day = Schedule.bonus_day(seed,1,"camila")
		var in_base = false
		for entry in Content.WEEK[day]:
			if entry.id=="camila": in_base = true
		if in_base: continue
		for entry in Schedule.build(seed,1,day,50.0,1,{"camila":{"loyalty":90}}):
			if entry.id=="camila" and entry.get("extra","")=="loyal": loyal_found = true
		break
	check(loyal_found,"A loyal client adds one extra weekly visit")
	game.sim.day_schedule = [{"id":"sofia","at":12.0,"machine":"bike","amenity":"drink","skipped":true}]
	game.sim.next_appointment = 0
	game.sim.day_clock = 11.9
	var started = game.sim.advance_calendar(0.2,func(_id): return true)
	check(started.start.is_empty() and game.sim.next_appointment==1,"Skipped appointments never start a visit")
	game.reset_demo()

# Three weekly goals with coin rewards, and a weekly score saved per week.
func check_weekly_goals(scene, game, path: String):
	var Goals = load("res://scripts/goals.gd")
	var sim = game.sim
	var ids = {}
	for goal in sim.goals: ids[goal.id] = true
	check(sim.goals.size()==3 and ids.size()==3 and sim.goals[0].id=="visits" and int(sim.goals[0].target)==22 and Goals.pick(5,3,2)==Goals.pick(5,3,2),"Each week starts with three distinct, reproducible goals")
	check(Goals.weekly_score({"visits":8,"reviews":10,"score_total":640,"happy":0,"walkouts":0,"amenities":0})==512,"Weekly score is average satisfaction times completed visits")
	var reward = int(Goals.BASE_REWARD)
	sim.goals = [{"id":"visits","target":12,"progress":0,"done":false,"failed":false,"reward":reward},{"id":"no_walkout","target":0,"progress":0,"done":false,"failed":false,"reward":reward},{"id":"amenity","target":1,"progress":0,"done":false,"failed":false,"reward":reward}]
	sim.week_stats.visits = 11
	sim.members.join("sofia",sim.Personalities.of_profile(Content.person("sofia")),sim.today())
	var c = game._client("sofia")
	c.preference = "treadmill"
	var coins_before = sim.coins
	var pay = sim.record_visit(c,true,{"score":70,"wait":80.0,"comfort":68.0,"quality":65.0,"condition":85.0,"amenity":30.0},"Bien.")
	var events = sim.pop_events()
	check(sim.goals[0].done and sim.coins==coins_before+pay+reward and events.size()==1 and events[0].type=="goal","Completing a goal pays its reward and raises a notice")
	sim.amenity_sale("drink")
	check(sim.goals[2].done,"Amenity sales count toward their goal")
	sim.record_visit(c,false,{"score":20,"wait":0.0,"comfort":0.0,"quality":0.0,"condition":0.0,"amenity":30.0},"Me fui.")
	check(sim.goals[1].failed and not sim.goals[1].done,"A client leaving untrained fails the no-walkout goal")
	sim.goals[1] = {"id":"no_walkout","target":0,"progress":0,"done":false,"failed":false,"reward":reward}
	sim.week_stats = {"visits":4,"reviews":4,"score_total":280,"happy":0,"walkouts":0,"amenities":0}
	sim.pop_events()
	var week = sim.week_number
	sim.week_day = 6
	sim.day_clock = 95.99
	sim.advance_calendar(0.05,func(_id): return true)
	# Monthly fees due on the new day raise their own notices; only goals and
	# the week summary matter here.
	var closing = sim.pop_events().filter(func(e): return e.type in ["goal","week"])
	var summary = sim.week_history.get(str(week),{})
	check(sim.week_number==week+1 and int(summary.get("score",-1))==280 and int(summary.get("goals_done",0))==3 and closing.size()==2 and closing[1].type=="week","Closing a week settles goals and saves its score")
	check(int(sim.week_stats.visits)==0 and sim.goals.size()==3 and not sim.goals[0].done,"A new week starts with fresh goals and stats")
	game._save()
	var reloaded = scene.instantiate()
	reloaded.save_path = path
	reloaded._load_save()
	check(reloaded.sim.goals==sim.goals and reloaded.sim.week_history==sim.week_history and reloaded.sim.seed==sim.seed,"Goals, weekly scores and the seed survive saving")
	reloaded.free()
	check(not "goals_panel" in game.ui and not "calendar_panel" in game.ui and not "goals_button" in game.ui,"The HUD has no goals or calendar panels; goals keep running in the simulation")
	sim.goals[0].target = int(sim.week_stats.visits)+1
	sim.record_visit(c,true,{"score":70,"wait":80.0,"comfort":68.0,"quality":65.0,"condition":85.0,"amenity":30.0},"Bien.")
	game.ui.toast("")
	game._announce_events()
	var notices = [game.ui.toast_label.text]+game.ui.notice_queue
	check(notices.any(func(text): return str(text).begins_with("Meta cumplida: Completá")),"Completing a goal shows a brief notice instead of a goals panel")
	game.ui.notice_queue.clear()
	game.reset_demo()

func check_later_weeks():
	var Goals = load("res://scripts/goals.gd")
	var Simulation = load("res://scripts/simulation.gd")
	var sim = Simulation.new()
	var client = {"profile":Content.PEOPLE[0],"waited":1.0,"preference":"bike","machine_item":{"model":"kora","condition":100.0},"mood":72,"amenity_used":true}
	var first = int(sim.score_visit(client,true).score)
	sim.week_number = 5
	var late = int(sim.score_visit(client,true).score)
	client.machine_item = {"model":"aster","condition":100.0}
	var upgraded = int(sim.score_visit(client,true).score)
	check(first>late and upgraded>late and sim.expectation_pressure()>0.0,"Later weeks reward an upgraded machine when clients become more demanding")
	check(int(Goals.pick(5,5,2)[0].target)>int(Goals.pick(5,1,2)[0].target) and int(Goals.pick(5,5,2)[0].reward)>int(Goals.pick(5,1,2)[0].reward),"Later weekly contracts raise targets and coin rewards")
	var all_slots_have_five = true
	for slot in Content.COSMETIC_SLOTS:
		if Content.cosmetics_in(slot).size()!=5: all_slots_have_five = false
	check(all_slots_have_five,"Style shop has five choices in every category")

# Five-step first-game tutorial, skippable and saved once completed.
func check_tutorial(scene, game, path: String):
	var Tutorial = load("res://scripts/tutorial.gd")
	game.ui.refresh()
	check(game.tutorial.step==0 and not game.tutorial.done and game.ui.tutorial_card.visible and "1/5" in game.ui.tutorial_title.text,"A new game opens the tutorial on its first step")
	game.coins = 500
	game.choose_decor("bike","kora")
	check(game.tutorial.step==1,"Choosing the first bike advances the tutorial")
	game._place(Vector2i(10,9))
	check(game.tutorial.step==2,"Placing the bike advances the tutorial")
	var c = game._client("sofia")
	c.preference = "treadmill"
	c.amenity = "drink"
	c.waited = 0.0
	game._complete_visit(c,true)
	game.ui.refresh()
	check(game.tutorial.step==3 and game.ui.tutorial_ok.visible,"A finished visit leads to reading its review")
	game.tutorial_event("review_read")
	check(game.tutorial.step==4,"Acknowledging the review moves to the goal step")
	game.sim.week_stats.visits = int(game.sim.goals[0].target)-1
	game.sim.record_visit(c,true,{"score":70,"wait":80.0,"comfort":68.0,"quality":65.0,"condition":85.0,"amenity":30.0},"Bien.")
	game._announce_events()
	game.ui.refresh()
	check(game.tutorial.done and not game.ui.tutorial_card.visible,"Completing a goal finishes the tutorial")
	var reloaded = scene.instantiate()
	reloaded.save_path = path
	reloaded._load_save()
	check(reloaded.tutorial.done,"A completed tutorial stays completed after loading")
	reloaded.free()
	game.reset_demo()
	check(game.tutorial.step==0 and not game.tutorial.done,"Resetting the demo restarts the tutorial")
	game.skip_tutorial()
	game.ui.refresh()
	check(game.tutorial.done and not game.ui.tutorial_card.visible,"The tutorial can be skipped")
	var veteran = Tutorial.new()
	veteran.from_dict(null,true)
	var returning = Tutorial.new()
	check(veteran.done and returning.catch_up(true,false) and returning.step==2,"Older saves skip the tutorial and owned bikes skip the buying steps")
	game.reset_demo()

# Cosmetic shop: coins only, level locks, buy once, equip freely, no effect on scores.
func check_cosmetics(scene, game, path: String):
	var valid = Content.COSMETICS.size()>=12
	for item in Content.COSMETICS:
		if not item.slot in Content.COSMETIC_SLOTS or item.currency!="coins" or int(item.price)<150 or int(item.price)>1215: valid = false
	check(valid,"The shop lists at least 12 coin-priced cosmetics across the five slots")
	game.coins = 100
	game.buy_cosmetic("pared_salvia")
	check(not game.cosmetics.owns("pared_salvia") and game.coins==100,"Cosmetics cannot be bought without enough coins")
	game.coins = 5000
	game.buy_cosmetic("cartel_neon")
	check(not game.cosmetics.owns("cartel_neon") and game.coins==5000,"Level-locked cosmetics cannot be bought early")
	var c = game._client("sofia")
	c.preference = "treadmill"
	c.waited = 2.0
	c.amenity_used = true
	var before = game.sim.score_visit(c,true)
	var reputation = game.sim.reputation
	var weekly = game.sim.weekly_score()
	game.buy_cosmetic("pared_salvia")
	check(game.cosmetics.is_equipped("pared_salvia") and game.coins==4662 and game.wall_material.albedo_color==Color("cfdcc4"),"Buying a cosmetic charges its price once and equips it")
	game.sim.level = 5
	game.coins = 30000
	for item in Content.COSMETICS:
		if not game.cosmetics.owns(item.id): game.buy_cosmetic(item.id)
	check(game.sim.score_visit(c,true)==before and game.sim.reputation==reputation and game.sim.weekly_score()==weekly and not game.sim.to_dict().has("cosmetics"),"Cosmetics never change satisfaction, reputation or the weekly score")
	var coins_now = game.coins
	game.buy_cosmetic("pared_salvia")
	game.equip_cosmetic("pared_salvia")
	check(game.coins==coins_now and game.cosmetics.is_equipped("pared_salvia"),"Owned cosmetics re-equip for free and are never charged twice")
	game.unequip_cosmetic("wall")
	check(game.wall_material.albedo_color==game.WALL_COLOR and game.cosmetics.owns("pared_salvia"),"Unequipping restores the default look and keeps the item")
	game.equip_cosmetic("uniforme_dorado")
	check(game.receptionist.shirt_color==Color("c9a24a"),"Vale's uniform changes with the equipped outfit")
	game._save()
	var reloaded = scene.instantiate()
	reloaded.save_path = path
	reloaded._load_save()
	check(reloaded.cosmetics.owned.size()==Content.COSMETICS.size() and reloaded.cosmetics.is_equipped("uniforme_dorado") and not reloaded.cosmetics.equipped.has("wall"),"Owned and equipped cosmetics survive saving")
	reloaded.free()
	game.reset_demo()
	check(game.cosmetics.owned.is_empty() and game.wall_material.albedo_color==game.WALL_COLOR,"Resetting the demo clears cosmetics")
	game.coins = 400
	var labels = []
	for b in game.ui.root.find_children("*","Button",true,false): labels.append(b.text)
	var slots_in_catalog = true
	for slot in Content.COSMETIC_SLOTS:
		if not game.ui.category_tabs.has(slot) or not game.ui.drawer.is_ancestor_of(game.ui.category_tabs[slot]): slots_in_catalog = false
	check(slots_in_catalog and not "Tienda" in labels and game.ui.catalog_panel.is_ancestor_of(game.ui.shop_panel),"Every style slot is a catalog category and there is no shop button")
	game.ui.open_category("wall")
	var card = game.ui.shop.cards[0]
	check(game.ui.shop_panel.visible and not game.ui.machines_panel.visible and card.id=="pared_salvia" and card.action.text=="Comprar · 338" and game.ui.shop.cards[2].action.text=="Nivel 3","The walls category shows each cosmetic's price or unlock level")
	game.ui.shop._act(0)
	check(game.cosmetics.is_equipped("pared_salvia") and card.action.text=="Quitar" and game.coins==62,"Buying from the shop card equips the cosmetic")
	game.ui.shop.turn_page(1)
	check(game.ui.shop.page==1 and game.ui.shop.cards[0].id=="pared_marfil" and game.ui.shop.cards[0].action.disabled,"Style pagination reveals later level-locked styles")
	game.ui.open_category("upholstery")
	check(game.ui.shop.base_finishes.visible and game.ui.finish_buttons[1].is_visible_in_tree(),"Upholstery shows the included finishes beside its cosmetics")
	game.ui.finish_buttons[1].pressed.emit()
	check(game.finish_index==1,"Finishes change from the catalog")
	game.ui.open_category("floor")
	check(game.ui.shop.tile_tools.is_visible_in_tree() and game.ui.floor_buttons[0].is_visible_in_tree() and game.ui.shop.cards[0].id.begins_with("piso_"),"The floors category groups floor styles, base floors and tile tools")
	game.ui.floor_brush_buttons[2].pressed.emit()
	check(not game.ui.drawer.visible and game.build_mode and game.selected_floor and game.floor_paint==2,"Picking rubber tiles in the catalog starts painting the floor")
	game.paint_floor(Vector2i(3,3))
	check(int(game.floor_tiles.get("3:3",-1))==2 and game.coins==62-game.MAT_PRICE,"Catalog tile tools paint and charge per tile")
	game.toggle_build_mode()
	game.ui.close_drawer()
	game.reset_demo()

func _first_free_cell(game) -> Vector2i:
	for y in range(12):
		for x in range(16):
			if game._placement_allowed(Vector2i(x,y)): return Vector2i(x,y)
	return Vector2i(-1,-1)

# The rower unlocks at level 5, works like any placed machine and pulls fans.
func check_rower(scene, game, path: String):
	check(Content.tile_size("rower",0)==Vector2i(2,4) and Content.unlock_level("rower")==5 and Content.price("rower")==702 and "Remo" in Content.unlocks_at(5),"The rower has a 2 × 4 footprint, a price and unlocks at level 5")
	game.coins = 2000
	game.sim.level = 4
	game.choose_decor("rower")
	check(game.selected_decor.is_empty(),"The rower stays locked before level 5")
	check(game.sim.preferred_machine("mateo","bike",false)=="bike" and game.sim.preferred_machine("sofia","treadmill",true)=="treadmill","Without a usable rower fans keep their machine; other clients never switch")
	game.sim.level = 5
	game.choose_decor("rower")
	var cell = _first_free_cell(game)
	check(game.selected_decor=="rower" and cell.x>=0,"A rower can be placed once unlocked")
	game._place(cell)
	if game.build_mode: game.toggle_build_mode()
	var rower = game.decorations[0] if not game.decorations.is_empty() else {}
	check(not rower.is_empty() and rower.kind=="rower" and float(rower.condition)==100.0 and game.coins==1298 and game.decor_nodes.has(int(rower.uid)),"Buying the rower charges 702 and installs it in full condition")
	check(game.sim.preferred_machine("mateo","bike",game._machine_exists("rower"))=="rower","Rower fans pick the rower when one is usable")
	var c = game._client("mateo")
	game._begin_client(c,{"id":"mateo","at":0.0,"machine":"bike","amenity":"drink"})
	check(c.preference=="rower","A fan's visit switches to the installed rower")
	var rowed = false
	var visits = game.visits
	for i in range(60*60):
		game._process(1.0/60.0)
		if c.stage=="training" and str(c.machine_key).begins_with("rower:") and c.node.activity=="row": rowed = true
		if c.stage=="leaving": break
	check(rowed,"The client reserves the rower, walks to it and rows")
	check(game.visits>visits and float(rower.condition)<100.0 and not "bicicleta" in game.rating,"A rower visit pays, wears the machine and reviews the rower")
	c.machine_item = rower
	c.waited = 1.0
	c.amenity_used = true
	var result = game.sim.score_visit(c,true)
	check(int(result.comfort)==70 and int(result.quality)==88,"Satisfaction uses the rower's comfort and quality")
	rower.condition = 10.0
	check(not game._machine_exists("rower") and game.sim.preferred_machine("mateo","bike",game._machine_exists("rower"))=="bike","A broken rower sends fans back to their usual machine")
	var coins_before = game.coins
	game.repair_machines()
	check(float(rower.condition)==100.0 and game.coins<coins_before,"Repairing restores the rower and charges coins")
	rower.condition = 64.0
	game._save()
	var reloaded = scene.instantiate()
	reloaded.save_path = path
	reloaded._load_save()
	var saved = reloaded.decorations[0] if not reloaded.decorations.is_empty() else {}
	check(not saved.is_empty() and saved.kind=="rower" and float(saved.condition)==64.0,"The rower and its condition survive saving")
	reloaded.free()
	check(game.can_sell(rower) and game.sell_value(rower)==351,"The rower sells back for half its price")
	game.reset_demo()

func check_expansion(scene,game):
	game.reset_demo()
	game.toggle_build_mode()
	game.ui.refresh()
	check(not game.ui.build_cards.visible and game.ui.shopping.is_visible_in_tree() and not game.ui.expansion_buy.is_visible_in_tree() and not game.ui.storey_buy.is_visible_in_tree(),"Construir muestra los accesos y reserva las obras para Expansiones")
	game.coins = 250
	game.expand_gym()
	check(game.grid_size()==Vector2i(16,12) and game.coins==250,"Expanding requires enough coins")
	game.coins = 2000
	game.expand_gym()
	check(game.grid_size()==Vector2i(20,12) and game.astar.region.size==game.grid_size() and game.coins==1550,"First expansion adds four usable columns and charges once")
	var edge = Vector2i(19,11)
	game.select_floor()
	game.choose_floor_brush(1)
	game.paint_floor(edge)
	game.choose_decor("bike","kora")
	var anchor = Vector2i(18,7)
	check(game._placement_allowed(anchor),"A bike fits entirely in the new wing")
	game._place(anchor)
	check(game.astar.is_point_solid(anchor) and not game._placement_allowed(anchor,"plant"),"The new wing blocks occupied cells")
	var entry = Vector2i(8,10)
	var approach = game._access_point(game.decorations.back(),game._point(entry))
	check(not game.astar.get_id_path(entry,game._cell(approach)).is_empty(),"Customers can reach the bike across the former outside wall")
	game.select_floor()
	game.expand_gym()
	game.expand_gym()
	check(game.grid_size()==Vector2i(24,12) and game.coins==538,"A second expansion reaches the limit and cannot double charge")
	var restored = scene.instantiate()
	restored.save_path = game.save_path
	root.add_child(restored)
	check(restored.astar.region.size==Vector2i(24,12) and restored.floor_tiles.get("19:11",-1)==1 and restored.decorations.size()==1 and restored.astar.is_point_solid(anchor),"Reload restores the expanded floors, bike and navigation")
	restored.free()
	game.reset_demo()
	check(game.grid_size()==Vector2i(16,12) and not game.astar.is_in_boundsv(edge) and game.floor_tiles.is_empty(),"Reset restores the original room and clears its extensions")

func check_local_design(scene,game):
	game.reset_demo()
	game.coins = 250
	game.ui.build_button.pressed.emit()
	game.ui.open_category("expansiones")
	check(game.ui.build_cards.visible and game.ui.expansion_buy.disabled and "Faltan" in game.ui.expansion_buy.text and game.ui.build_cards.cards.expansion.state.text=="Bloqueado","The land card shows the unpaid price and a locked state")
	game.select_floor()
	var tile = Vector2i(8,10)
	game.choose_floor_brush(2)
	game.paint_floor(tile)
	game.paint_floor(tile)
	check(game.coins==250-game.MAT_PRICE and game.floor_tiles.get("8:10")==2 and not game.astar.is_point_solid(tile),"One rubber tile charges once and leaves the entrance walkable")
	game.choose_floor_brush(game.MOVE_TILE)
	game.paint_floor(tile)
	game.paint_floor(Vector2i(7,10))
	check(game.floor_tiles.get("7:10")==2 and not game.floor_tiles.has("8:10") and game.coins==245,"Moving a purchased mat preserves its value and clears its previous tile")
	game.choose_floor_brush(game.REMOVE_TILE)
	game.paint_floor(Vector2i(7,10))
	check(not game.floor_tiles.has("7:10"),"Removing a tile restores its underlying floor")
	game.coins = 1
	game.choose_floor_brush(2)
	game.paint_floor(tile)
	check(game.coins==1 and not game.floor_tiles.has("8:10"),"Insufficient funds leave the floor untouched")
	game.coins = 1000
	var all_ids = []
	for kind in ["desk","mirror","mirror"]:
		game.choose_decor(kind)
		game._place(game.ghost_cell)
		all_ids.append(game.decorations.back().uid)
	check(game.coins==660 and game.decorations.size()==3,"The catalog charges once for an extra desk and two independent mirrors")
	var initial = game._fixture_data("club_mirror").duplicate()
	game.select_fixture("club_mirror")
	game.move_selected()
	for y in game.grid_size().y:
		var candidate = Vector2i(13,y)
		if game._placement_allowed(candidate):
			game._place(candidate)
			break
	check(game._fixture_data("club_mirror")!=initial,"The original mirror can move independently of the purchased mirrors")
	var restored = scene.instantiate()
	restored.save_path = game.save_path
	root.add_child(restored)
	check(restored.decorations==game.decorations and restored._fixture_data("club_mirror")==game._fixture_data("club_mirror") and restored.coins==660,"Extra desks, mirror positions and their payment survive reloading")
	restored.free()
	game.select_item(all_ids[1])
	game.sell_selected()
	check(game.decorations.size()==2 and game.coins==705,"Selling one mirror leaves the other mirrors in place")
	game.reset_demo()

func check_upper_storey(scene,game):
	game.reset_demo()
	game.coins = 250
	game.toggle_build_mode()
	game.ui.refresh()
	check(game.ui.storey_buy.disabled and not game.has_upper_floor,"Second-storey purchase is visible but unavailable with insufficient funds")
	game.build_upper_floor()
	check(not game.has_upper_floor and game.coins==250,"Failed construction preserves the balance and building")
	game.coins = 3500
	var same = Vector2i(10,9)
	game.choose_decor("plant")
	game._place(same)
	game.select_floor()
	game.choose_floor_brush(1)
	game.paint_floor(same)
	game.ui.refresh()
	game.ui.storey_buy.pressed.emit()
	game.build_upper_floor()
	check(game.has_upper_floor and game.active_floor==0 and game.coins==1465 and not game.has_stairs() and game.selected_decor=="stairs" and is_instance_valid(game.ghost),"Purchase builds once, charges once and hands over stairs to place on the ground floor")
	check(game._stairs_geometry().is_empty() and not game.fixture_nodes.has("stairs") and game.ui.piece_controls.title.text.begins_with("Escaleras"),"The stairs are a piece to place, not yet part of the club")
	game.cancel_placement()
	game.ui.refresh()
	var cards = game.ui.build_cards
	check(not game.has_stairs() and cards.cards.storey.state.text=="Falta escalera" and not game.ui.storey_buy.disabled and game.ui.storey_buy.text=="Colocar escaleras","Until they are placed the second-floor card asks for the stairs")
	game.switch_floor(1)
	game.choose_decor("bike","kora")
	check(not game._placement_allowed(same),"Without stairs nothing on the upper floor can be reached, so machines cannot go there")
	game.cancel_placement()
	game.switch_floor(0)
	game.ui.storey_buy.pressed.emit()
	var home = game._fixture_home_anchor("stairs")
	var reception = game._fixture_data("reception")
	check(game.selected_decor=="stairs" and game._placement_allowed(home,"stairs",0) and not game._placement_allowed(Vector2i(int(reception.x),int(reception.y)),"stairs",0) and not game._placement_allowed(same,"stairs",0),"Stairs fit on free floor but not over the desk or other pieces")
	game.placement_turns = 0
	game._place(home)
	var geometry = game._stairs_geometry()
	var solid = true
	for cell in geometry.cells: solid = solid and game.astar.is_point_solid(cell) and game.upper_grid.is_point_solid(cell)
	check(game.has_stairs() and game.fixture_nodes.has("stairs") and geometry.cells.size()==10 and solid and game.selected_decor.is_empty(),"Placed 2 × 5 stairs block their cells downstairs and open a stairwell upstairs")
	check(not game._placement_allowed(geometry.bottom[0],"stool") and game.navigation(0).get_id_path(game._cell(game.ENTRANCE),geometry.bottom[0]).size()>0,"The foot of the stairs stays free and reachable from the entrance")
	game.switch_floor(1)
	check(game.fixture_nodes.stairs.visible and not game._placement_allowed(geometry.top[0],"stool") and not game._placement_allowed(geometry.cells[0],"stool"),"Upstairs the stairwell and its top landing stay free")
	game.choose_decor("bike","kora")
	check(game._placement_allowed(same),"A footprint can overlap an item on the other storey")
	game._place(same)
	var bike = game.decorations.back()
	check(bike.get("level",-1)==1 and game.navigation(1).is_point_solid(same) and not game._placement_allowed(same,"stool"),"Upper floor blocks overlaps")
	game.select_floor()
	game.choose_floor_brush(2)
	game.paint_floor(same)
	check(game.floor_tiles.get("10:9")==1 and game.floor_tiles.get("1:10:9")==2,"Independent floor finishes coexist at the same grid coordinates")
	check(game.ui.storey_bar.visible and game.ui.storey_up.disabled and not game.ui.storey_down.disabled and game.ui.storey_label.text=="P2","Upstairs only the down arrow is enabled")
	game.ui.storey_down.pressed.emit()
	check(game.ui.storey_up.disabled==false and game.ui.storey_down.disabled and game.ui.storey_label.text=="PB" and game.ui.storey_up.icon.resource_path.ends_with("arrowUp.png"),"Downstairs only the up arrow is enabled and both are icons")
	check(game.active_floor==0 and not game.decor_nodes[bike.uid].visible and game.fixture_nodes.treadmill.visible and game.fixture_nodes.stairs.visible,"Floor switch restores ground-floor furniture and hides the upper bike")
	game.expand_gym()
	check(game.upper_grid.region.size==Vector2i(20,12) and game.astar.region.size==game.upper_grid.region.size and game.has_stairs(),"Horizontal extension adds usable space to both floors")
	game.select_fixture("stairs")
	var turns = int(game.fixture_state.stairs.turns)
	game.rotate_selected(1)
	if int(game.fixture_state.stairs.turns)==turns: game.rotate_selected(-1)
	var turned = game._stairs_geometry()
	check(int(game.fixture_state.stairs.turns)!=turns and turned.front!=geometry.front and game._stairs_allowed(game.fixture_state.stairs),"Stairs turn 90° only where both floors still fit them")
	game.select_item(-1)
	game.toggle_build_mode()
	var c = game._client("mateo")
	game._begin_client(c,{"machine":"bike","amenity":"drink"})
	var upstairs = false
	var rode = false
	var climbs = {}
	var blocked_while_up = false
	var off_flight = false
	for tick in 3200:
		game._update_client(c,0.05)
		var level = game.floor_of(c.node.position)
		if level==1: upstairs = true
		if c.node.activity=="climb": climbs[level] = true
		var height = c.node.position.y-game.Upper.WALK_Y
		if height>0.05 and height<game.Upper.HEIGHT-0.05 and not game._on_stairs(c.node.position): off_flight = true
		if c.stage=="training" and level==1:
			rode = true
			game.selected_fixture = "stairs"
			game.move_selected()
			blocked_while_up = game._stairs_in_use() and game.selected_decor.is_empty()
			game.selected_fixture = ""
		if c.stage=="offsite": break
	check(upstairs and rode and c.stage=="offsite" and game.visits==1,"A visitor climbs the stairs to the upper bike, trains, comes back down and completes the visit")
	check(climbs.has(0) and climbs.has(1) and not off_flight,"Going up and down uses a step-by-step climb and stays on the flight")
	check(blocked_while_up,"Stairs cannot be moved while someone is upstairs")
	var reloaded = scene.instantiate()
	reloaded.save_path = game.save_path
	root.add_child(reloaded)
	check(reloaded.has_upper_floor and reloaded.active_floor==0 and reloaded.decorations.size()==2 and reloaded.decorations[1].get("level",-1)==1 and reloaded.floor_tiles==game.floor_tiles and reloaded.coins==game.coins,"Two-storey furniture, finishes, width and balance reload independently")
	check(reloaded.fixture_state.get("stairs")==game.fixture_state.stairs and reloaded.fixture_nodes.has("stairs"),"The stairs keep their position and turn after reloading")
	reloaded.switch_floor(1)
	check(reloaded.decor_nodes[bike.uid].visible and not reloaded.fixture_nodes.treadmill.visible,"Reloaded upper floor can be visited and edited")
	reloaded.free()
	check_legacy_stairs(scene,game.save_path)
	var cleared = scene.instantiate()
	cleared.save_path = game.save_path
	root.add_child(cleared)
	cleared.reset_demo()
	cleared.ui.refresh()
	check(cleared.ui.storey_bar.visible and cleared.ui.storey_up.disabled and cleared.ui.storey_down.disabled,"Without a second floor the cross still turns the view but cannot change floors")
	check(not cleared.has_upper_floor and not is_instance_valid(cleared.upper_deck) and cleared.active_floor==0 and cleared.floor_tiles.is_empty() and not cleared.fixture_nodes.has("stairs") and not cleared.fixture_state.has("stairs"),"Reset removes the upper floor and its stairs")
	cleared.free()

# A version 8 save had a lift and no stairs: opening it places them.
func check_legacy_stairs(scene, path: String):
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	data.version = 8
	data.fixtures.erase("stairs")
	var legacy_path = path.get_basename()+"-legacy.json"
	var file = FileAccess.open(legacy_path,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	var legacy = scene.instantiate()
	legacy.save_path = legacy_path
	root.add_child(legacy)
	var geometry = legacy._stairs_geometry()
	check(legacy.has_stairs() and legacy.fixture_nodes.has("stairs") and legacy._stairs_allowed(legacy.fixture_state.stairs) and legacy.decorations.size()==2,"An older two-storey save gets its stairs placed automatically and keeps its furniture")
	check(legacy.navigation(1).get_id_path(geometry.top[0],Vector2i(int(legacy.decorations[1].x)+1,int(legacy.decorations[1].y))).size()>0 or legacy._access_point(legacy.decorations[1],geometry.high).x<50.0,"From the top of the stairs the upper machines can be reached")
	legacy.free()
	_remove_save(legacy_path)

# The meter under the coins averages each client's latest satisfaction.
func check_happiness_meter(game):
	game.reset_demo()
	game.ui.refresh()
	var start = game.client_happiness()
	var Meter = load("res://scripts/happiness_meter.gd")
	check(not start.from_visits and int(start.value)>=60 and game.ui.happiness.value==int(start.value),"Before any visit the meter shows the clients' starting mood")
	game.customer_progress = {"sofia":{"mood":40,"loyalty":50,"last_score":90},"mateo":{"mood":40,"loyalty":50,"last_score":30}}
	game.ui.refresh()
	check(game.client_happiness()=={"value":60,"from_visits":true} and game.ui.happiness.value==60 and game.ui.happiness.title.text=="Clientes tranquilos","The meter averages the latest visit scores")
	check(Meter.tone(85)!=Meter.tone(55) and Meter.tone(55)!=Meter.tone(20),"Happy, calm and upset clients use different colors")
	var meter_box = game.ui.happiness.get_parent().get_global_rect()
	var coins_box = game.ui.coins_label.get_parent().get_global_rect()
	var history_box = game.ui.history_button.get_global_rect()
	check(meter_box.position.y>=coins_box.end.y and history_box.position.y>=meter_box.end.y and absf(history_box.end.x-coins_box.end.x)<1.0,"Opinions sit under the meter, which sits under the coins")
	game.ui.history_button.pressed.emit()
	check(game.ui.history.visible,"The Opinions button opens the history")
	game.ui.history_button.pressed.emit()
	game.reset_demo()

# Zoom and pan stay on wheel, pinch and drag; the HUD has no zoom buttons.
func check_view_controls(game):
	var icons = []
	for b in game.ui.root.find_children("*","Button",true,false):
		if b.icon!=null: icons.append(b.icon.resource_path.get_file())
	check(not "zoomIn.png" in icons and not "zoomOut.png" in icons and not "home.png" in icons,"The corner zoom and home buttons are gone")
	var before = game.camera.size
	var wheel = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = Vector2(400,300)
	game._unhandled_input(wheel)
	check(game.camera.size<before,"The mouse wheel still zooms the camera")
	game.reset_view()

# Build mode: two construction cards, floating controls beside the piece.
func check_build_cards(game):
	game.reset_demo()
	game.coins = 1000
	game.ui.build_button.pressed.emit()
	game.ui.open_category("expansiones")
	var cards = game.ui.build_cards
	check(game.build_mode and cards.visible and cards.cards.expansion.state.text=="Disponible" and cards.cards.storey.state.text=="Bloqueado" and not game.ui.piece_controls.visible,"Build mode shows the land and second-floor cards with their state")
	game.ui.expansion_buy.pressed.emit()
	game.ui.close_drawer()
	game.ui.refresh()
	check(game.grid_size().x==20 and game.coins==550 and cards.cards.expansion.card.modulate!=Color.WHITE,"Buying land from its card expands the gym and plays the purchase animation")
	game.select_fixture("bench")
	var controls = game.ui.piece_controls
	controls.follow()
	var anchor = game.camera.unproject_position(game._fixture_position("bench"))
	var box = controls.get_global_rect()
	check(controls.visible and game.ui.rotate_button.is_visible_in_tree() and game.ui.sell_button.is_visible_in_tree() and absf(box.get_center().x-anchor.x)<box.size.x and box.end.y<=anchor.y+1.0,"Selecting a piece floats small controls just above it")
	var turns = int(game._fixture_data("bench").turns)
	game.ui.rotate_button.pressed.emit()
	if int(game._fixture_data("bench").turns)==turns: game.ui.rotate_left_button.pressed.emit()
	check(int(game._fixture_data("bench").turns)!=turns,"The floating turn buttons rotate the selected piece")
	game.ui.move_button.pressed.emit()
	game.ui.refresh()
	check(not game.selected_decor.is_empty() and not cards.visible and controls.cancel_button.is_visible_in_tree(),"Moving hides the cards and offers a cancel button beside the piece")
	controls.cancel_button.pressed.emit()
	check(game.selected_decor.is_empty() and game.fixture_nodes.bench.visible and game.build_mode and game.ui.shopping.visible,"Cancelar devuelve el control a construcción")
	game.ui.build_button.pressed.emit()
	check(not cards.visible and not controls.visible,"Leaving build mode hides the cards and the controls")
	game.reset_demo()
