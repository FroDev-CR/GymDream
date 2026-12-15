extends SceneTree

# Captures of the business HUD: the Socios button, the fee and the month's
# income calendar. Needs a window:
#   godot --path game --resolution 1280x800 --script res://tools/business_views.gd -- <out_dir> [prefix]
const Members = preload("res://scripts/members.gd")
const Content = preload("res://scripts/content.gd")
const Personalities = preload("res://scripts/personalities.gd")
const SAVE = "user://business-views.json"
const PANEL_CROP = Rect2i(900,230,380,570)

var dir = ""
var prefix = "negocio"

func _initialize():
	call_deferred("run")

func _shot(name: String, crop: Rect2i = Rect2i()):
	for i in range(4): await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_viewport().get_texture().get_image()
	if crop.size.x>0: image = image.get_region(crop)
	image.save_png(dir.path_join(prefix+"-"+name+".png"))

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
	game.sim.members = Members.new()
	game.sim.members.seed_members(4242,Content.people_for_level(1),0,Personalities.of_profile)
	# Three days in: some fees collected, the rest of the month ahead.
	for day in range(1,3):
		game.sim.week_day = day
		game.sim._start_day()
	game.sim.week_day = 2
	game.sim.day_clock = 40.0
	game.sim.build_day_schedule()
	game.sim.pop_events()
	game.ui.refresh()
	await _shot("boton")
	game.ui.business.toggle()
	var calendar: Array = game.sim.month_calendar()
	for i in range(3,calendar.size()):
		if not calendar[i].payers.is_empty():
			game.ui.business._select(i)
			break
	await _shot("panel")
	await _shot("panel-cerca",PANEL_CROP)
	game.set_membership_fee(260)
	game.ui.business.refresh()
	await _shot("cuota-alta-cerca",PANEL_CROP)
	game.queue_free()
	quit(0)
