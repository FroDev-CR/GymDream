extends SceneTree

# Captures of client routines: a queue at the treadmill with a complaint,
# a client at the mirror, another stretching, and what a queued client
# says. Needs a window:
#   godot --path game --resolution 1280x800 --script res://tools/npc_views.gd -- <out_dir> [prefix]
const SAVE = "user://npc-views.json"
const FRAME = 1.0/30.0

var dir = ""
var prefix = "npc"

func _initialize():
	call_deferred("run")

func _shot(name: String):
	for i in range(4): await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(dir.path_join(prefix+"-"+name+".png"))

func _visit(game, id: String, routine: Array):
	var c = game._client(id)
	game._begin_client(c,{"id":id,"at":0.0,"machine":str(routine[0]),"amenity":"drink","routine":routine.size()})
	c.routine = routine
	c.preference = str(routine[0])
	return c

func _run_frames(game, seconds: float, patient: Array):
	for i in range(int(seconds/FRAME)):
		for c in game.clients: game._update_client(c,FRAME)
		for c in patient: c.annoyance = minf(float(c.annoyance),0.6)

func _focus(game, node: Node3D, size: float = 3.2):
	game.camera.position = game.view_home+node.global_position+Vector3(0,1.0,0)
	game.camera.size = size

# Close-ups of the new life: posing at the mirror, a phone break in the
# queue and an annoyed client with hands on hips.
func _close_ups(game):
	var camila = game._client("camila")
	for i in range(int(20.0/FRAME)):
		for c in game.clients: game._update_client(c,FRAME)
		if camila.stage=="activity" and camila.preference=="mirror" and camila.node.gesture=="flex" and camila.node.gesture_weight()>0.99: break
	_focus(game,camila.node,2.6)
	await _shot("espejo")
	var diego = game._client("diego")
	diego.stage = "offsite"
	diego.node.visible = true
	diego.node.position = Vector3(1.5,0.06,1.2)
	diego.node.rotation.y = PI*0.25
	diego.node.play_gesture("phone")
	for i in range(int(1.2/FRAME)): diego.node.animate(FRAME,"idle")
	_focus(game,diego.node,2.2)
	await _shot("celular")
	diego.node.play_gesture("hands_on_hips")
	for i in range(int(1.2/FRAME)): diego.node.animate(FRAME,"idle")
	await _shot("manos-en-cintura")
	game.reset_view()

# Every client in a row, each in their personality's outfit.
func _lineup(game):
	game.reset_demo()
	game.skip_tutorial()
	var x = -1.6
	for c in game.clients:
		c.stage = "offsite"
		c.node.visible = true
		c.node.position = Vector3(x,0.06,1.6)
		c.node.rotation.y = PI*0.25
		x += 0.45
		c.node.gesture = ""
		c.node.animate(0.3,"idle")
	game.camera.position = game.view_home+Vector3(1.4,0.9,1.6)
	game.camera.size = 5.2
	await _shot("atuendos")
	for c in game.clients: c.node.visible = false
	game.reset_view()

# The fame row and the marketing panel with a campaign and music running.
func _marketing(game):
	game.reset_demo()
	game.skip_tutorial()
	game.coins = 600
	game.sim.fame = 23.0
	game.sim.fame_trend = 0.9
	game.start_campaign("social")
	game.start_campaign("music")
	game.ui.toast_panel.hide()
	game.ui.business.marketing.toggle()
	game.ui.refresh()
	await _shot("marketing")
	game.ui.business.marketing.list.scroll_vertical = 400
	await _shot("influencers")
	game.ui.business.marketing.close()

# Passers-by on the sidewalk with music outside: one stops to look.
func _street(game):
	game.reset_demo()
	game.skip_tutorial()
	game.coins = 600
	game.start_campaign("music")
	game.ui.toast_panel.hide()
	game._update_street(0.01)
	var street = game.street
	for i in range(3):
		var walker = street.spawn()
		walker.look = i==0
		for j in range(int((2.5+i*1.6)/FRAME)): street._walk(walker,FRAME)
	game.camera.position = game.view_home+Vector3(0.6,0.4,3.6)
	game.camera.size = 4.4
	await _shot("vereda")
	game.reset_view()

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
	game.sim.day_schedule = []
	game.day_clock = 40.0
	var runner = _visit(game,"sofia",["treadmill","stretch","water"])
	_run_frames(game,1.0,[])
	var queued = [_visit(game,"diego",["treadmill","water","stretch"]),_visit(game,"lucia",["treadmill","stretch","water"])]
	var vain = _visit(game,"camila",["mirror","treadmill","stretch"])
	_run_frames(game,9.0,queued)
	await _shot("fila")
	game.inspect_person(str(queued[0].id))
	await _shot("dialogo")
	game.close_inspection()
	await _close_ups(game)
	await _lineup(game)
	await _marketing(game)
	await _street(game)
	game.queue_free()
	quit(0)
