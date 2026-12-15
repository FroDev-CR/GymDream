extends SceneTree

# Close-ups of clients on the Roble strength equipment at key moments of each
# routine, from the game's camera and from the side. Needs a window:
#   godot --path game --resolution 1200x800 --script res://tools/strength_views.gd -- <out_dir> [prefix]
const SAVE = "user://strength-views.json"
const Moves = preload("res://scripts/strength_moves.gd")
const STEP = 1.0/60.0
# Moment (seconds into the 12 s routine) and name of each frame.
const DUMBBELL_MOMENTS = [[1.4,"mancuernas-tomar"],[3.2,"mancuernas-curl"],[8.2,"mancuernas-press"]]
const PRESS_MOMENTS = [[1.6,"press-tomar"],[3.9,"press-pecho"],[5.3,"press-arriba"]]
const VIEWS = {"":Vector3(11,9.43,11),"-lado":Vector3(-11,5.5,9)}

func _initialize():
	call_deferred("run")

func _shot(dir: String, name: String):
	for i in range(3): await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir.path_join(name+".png"))

func _place(game, kind: String) -> Dictionary:
	game.choose_decor(kind)
	for y in range(12):
		for x in range(16):
			if game._placement_allowed(Vector2i(x,y)):
				game._place(Vector2i(x,y))
				if game.build_mode: game.toggle_build_mode()
				var item = game.decorations[-1]
				game.decor_nodes[int(item.uid)].scale = Vector3.ONE
				return item
	game._cancel_placement()
	return {}

func run():
	var args = OS.get_cmdline_user_args()
	var dir = args[0] if args.size()>0 else ProjectSettings.globalize_path("user://")
	var prefix = args[1] if args.size()>1 else "fuerza"
	var game = load("res://main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await process_frame
	game.reset_demo()
	game.set_process(false)
	game.sim.level = 5
	game.coins = 5000
	var station = _place(game,"dumbbells")
	var press = _place(game,"press")
	for c in game.clients:
		c.stage = "offsite"
		c.node.visible = false
	game.ui.visible = false
	await _routine_shots(game,dir,prefix,"camila","dumbbells",station,DUMBBELL_MOMENTS)
	await _routine_shots(game,dir,prefix,"elias","press",press,PRESS_MOMENTS)
	game.ui.visible = true
	game.reset_view()
	game.ui.open_drawer(true)
	game.ui.families.select(4)
	game.ui._filter_machines(4)
	await _shot(dir,prefix+"-catalogo")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit()

func _routine_shots(game, dir: String, prefix: String, id: String, kind: String, item: Dictionary, moments: Array):
	var c = game._client(id)
	c.preference = kind
	c.machine_item = item
	c.pair = 0
	c.stage = "training"
	c.node.visible = true
	c.node.position = game._machine_workout(c)
	for moment in moments:
		c.time = float(moment[0])
		var center = game._item_position(item)+Vector3(0,0.55,0)
		for view in VIEWS:
			game.camera.size = 3.0
			game.camera.position = center+VIEWS[view]
			game.camera.look_at(center)
			c.node.animate(0.0,game.training_action(kind))
			game._strength_frame(c)
			await _shot(dir,prefix+"-"+str(moment[1])+view)
	c.stage = "offsite"
	c.node.visible = false
	Moves.carry(game.decor_nodes[int(item.uid)],null,kind,false)
