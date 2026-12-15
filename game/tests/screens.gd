extends SceneTree

# Captures the same five views for visual before/after comparisons.
# Run without --headless:
#   godot --path game --resolution 1440x900 --script res://tests/screens.gd -- <out_dir> <prefix>

const SAVE = "user://screens-save.json"

func _initialize():
	call_deferred("run")

func _shot(dir: String, name: String):
	for i in range(3): await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir.path_join(name+".png"))

func _place(game, kind: String, model: String = "kora"):
	game.choose_decor(kind,model)
	for y in range(12):
		for x in range(16):
			if game._placement_allowed(Vector2i(x,y)):
				game._place(Vector2i(x,y))
				if game.build_mode: game.toggle_build_mode()
				return
	game._cancel_placement()

func _run_seconds(game, seconds: float):
	for i in range(int(seconds*60)): game._process(1.0/60.0)

func run():
	var args = OS.get_cmdline_user_args()
	var dir = args[0] if args.size()>0 else ProjectSettings.globalize_path("user://")
	var prefix = args[1] if args.size()>1 else "shot"
	var game = load("res://main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await process_frame
	game.reset_demo()
	game.sim.seed = 4242
	game.sim.level = 5
	game.coins = 5000
	for step in [["bike","kora"],["drink","kora"],["bike","vertice"],["rower","kora"]]: _place(game,step[0],step[1])
	game.coins = 1200
	_run_seconds(game,26.0)
	await _shot(dir,prefix+"-general")
	game.toggle_build_mode()
	game.ui.refresh()
	for i in range(30): await process_frame
	await _shot(dir,prefix+"-construir-tarjetas")
	if not game.decorations.is_empty(): game.select_item(int(game.decorations[0].uid))
	game.ui.refresh()
	await _shot(dir,prefix+"-construir")
	game.toggle_build_mode()
	game.ui.open_drawer(true)
	await _shot(dir,prefix+"-catalogo")
	game.ui.open_category("wall")
	await _shot(dir,prefix+"-paredes")
	game.ui.open_category("floor")
	await _shot(dir,prefix+"-pisos")
	game.ui.close_drawer()
	var focus = {}
	for c in game.clients:
		if c.stage=="training": focus = c
	if not focus.is_empty(): game.inspect_person(str(focus.id))
	for i in range(40):
		game._process(1.0/60.0)
		await process_frame
	await _shot(dir,prefix+"-cliente")
	game.close_inspection()
	await _machines_closeup(game,dir,prefix)
	await _storey_shots(game,dir,prefix)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit()

# Seats one client on each machine and frames them closely, to check that
# machines face the right way and riders sit on them.
func _machines_closeup(game, dir: String, prefix: String):
	var targets = [{"kind":"treadmill","item":{}}]
	for item in game.decorations:
		if item.kind in ["bike","rower"]: targets.append({"kind":item.kind,"item":item})
	var center = Vector3.ZERO
	for i in range(mini(targets.size(),game.clients.size())):
		var c = game.clients[i]
		c.preference = targets[i].kind
		c.machine_item = targets[i].item
		c.stage = "training"
		c.time = 0.0
		c.node.visible = true
		c.node.position = game._machine_workout(c)
		var turns = int(game._fixture_data("treadmill").turns) if c.preference=="treadmill" else int(c.machine_item.get("turns",0))
		c.node.rotation.y = PI+float(turns)*PI/2.0
		center += c.node.position
	for c in game.clients.slice(targets.size()):
		c.stage = "offsite"
		c.node.visible = false
	center /= float(targets.size())
	game.camera.size = 5.2
	game.camera.position = game.view_home+center-Vector3(0,0.45,0)
	for i in range(20):
		for c in game.clients: if c.stage=="training": c.node.animate(1.0/60.0,{"treadmill":"run","rower":"row"}.get(c.preference,"bike"))
		await process_frame
	await _shot(dir,prefix+"-maquinas")
	if OS.has_environment("RIDER_SHOTS"): await _rider_shots(game,dir,prefix)

# Second floor: placing the stairs, both floors, and a client on the flight.
func _storey_shots(game, dir: String, prefix: String):
	game._start_clients()
	game.reset_view()
	game.coins = 5000
	game.toggle_build_mode()
	game.build_upper_floor()
	await _shot(dir,prefix+"-escaleras-colocar")
	game._place(game.ghost_cell)
	game.toggle_build_mode()
	game.switch_floor(1)
	game.choose_decor("bike","aster")
	for y in range(12):
		for x in range(16):
			if game.selected_decor.is_empty(): break
			if game._placement_allowed(Vector2i(x,y)): game._place(Vector2i(x,y))
	game._cancel_placement()
	if game.build_mode: game.toggle_build_mode()
	await _shot(dir,prefix+"-segundo-piso")
	game.switch_floor(0)
	var c = game._client("sofia")
	game._begin_client(c,{"machine":"bike","amenity":"drink"})
	for tick in 6000:
		game._update_client(c,1.0/60.0)
		if c.node.position.y>1.0 and c.node.activity=="climb": break
	await _shot(dir,prefix+"-escaleras")
	game.camera.size = 4.0
	game.camera.position = game.view_home+c.node.position+Vector3(0,0.75,0)
	for i in range(12):
		game._update_client(c,1.0/60.0)
		await process_frame
	await _shot(dir,prefix+"-subiendo")

# Debug aid: one tight frame per rider, from the usual camera angle.
func _rider_shots(game, dir: String, prefix: String):
	game.camera.size = 3.2
	game.ui.visible = false
	game.camera.position = game.view_home+game.receptionist.position+Vector3(0,0.85,0)
	await _shot(dir,prefix+"-reception")
	for c in game.clients:
		if c.stage!="training": continue
		game.camera.position = game.view_home+c.node.position+Vector3(0,0.85,0)
		for i in range(6):
			c.node.animate(1.0/60.0,{"treadmill":"run","rower":"row"}.get(c.preference,"bike"))
			await process_frame
		await _shot(dir,prefix+"-"+str(c.preference)+"-"+str(c.profile.id))
