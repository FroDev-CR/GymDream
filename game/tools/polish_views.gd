extends SceneTree

# Captures of the walkthrough polish: Tu semana, a busy club, celebrations
# and the street outside. Needs a window:
#   godot --path game --resolution 1280x800 --script res://tools/polish_views.gd -- <out_dir> [prefix]
const SAVE = "user://polish-views.json"
const STEP = 1.0/60.0

var dir = ""
var prefix = "pulida"

func _initialize():
	call_deferred("run")

func _shot(name: String):
	for i in range(4): await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(dir.path_join(prefix+"-"+name+".png"))

# Runs the game for real frames so tweens and effects play.
func _live(game, seconds: float):
	game.set_process(true)
	var until = Time.get_ticks_msec()+int(seconds*1000.0)
	while Time.get_ticks_msec()<until: await process_frame
	game.set_process(false)

func _fast(game, seconds: float, until: Callable = func(): return false):
	var spent = 0.0
	while spent<seconds and not until.call():
		game._process(STEP)
		spent += STEP

func _buy(game, kind: String, model: String, cell: Vector2i = Vector2i(-1,-1)):
	game.choose_decor(kind,model)
	if cell.x>=0 and game._placement_allowed(cell):
		game._place(cell)
	else:
		for y in range(12):
			for x in range(16):
				if game.selected_decor==kind and game._placement_allowed(Vector2i(x,y)): game._place(Vector2i(x,y))
	if game.build_mode: game.toggle_build_mode()

func run():
	var args = OS.get_cmdline_user_args()
	dir = args[0] if args.size()>0 else ProjectSettings.globalize_path("user://")
	prefix = args[1] if args.size()>1 else prefix
	var game = load("res://main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.reset_demo()
	game.skip_tutorial()
	game.sim.seed = 4242
	game.sim.build_day_schedule()
	game.coins = 900
	_buy(game,"bike","kora",Vector2i(10,9))
	_buy(game,"drink","kora",Vector2i(14,8))
	_fast(game,240.0,func(): return game.clients.any(func(c): return c.stage=="training"))
	game.ui.week_panel.toggle()
	await _shot("tu-semana")
	game.ui.week_panel.hide()
	await _live(game,1.5)
	await _shot("club")
	game._announce_level(2)
	await _live(game,0.7)
	await _shot("nivel")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit()
