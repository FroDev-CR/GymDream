extends SceneTree

# Plays the game like a new player and records what happens: screenshots at
# the key moments of the first day and pacing figures for the first week (time
# to the first visit, empty-gym share, coins, goals, notices). Needs a window:
#   godot --path game --resolution 1280x800 --script res://tools/tour.gd -- <out_dir> [prefix]
const SAVE = "user://tour-save.json"
const STEP = 1.0/60.0
const Content = preload("res://scripts/content.gd")

var dir = ""
var prefix = "recorrido"
var notices: Array = []
var log_lines = PackedStringArray()

func _initialize():
	call_deferred("run")

func _shot(name: String):
	for i in range(4): await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(dir.path_join(prefix+"-"+name+".png"))

func _note(line: String):
	log_lines.append(line)
	print("TOUR ",line)

func _clock(game) -> String:
	var minutes = int(game.sim.day_clock*10.0)+6*60
	return "%s %02d:%02d" % [Content.DAYS[game.sim.week_day],minutes/60,minutes%60]

# Advances the game at its current speed until `until` holds or `limit` game
# seconds pass. Watches toasts so every notice is logged.
func _play(game, limit: float, until: Callable = func(): return false) -> float:
	var spent = 0.0
	while spent<limit:
		game._process(STEP)
		spent += STEP*game.speed
		var text = game.ui.toast_label.text
		if game.ui.toast_panel.visible and (notices.is_empty() or notices[-1].text!=text):
			notices.append({"text":text,"at":_clock(game)})
			_note("aviso "+_clock(game)+": "+text)
		if until.call(): break
	return spent

func _inside(game) -> int:
	var count = 0
	for c in game.clients:
		if c.stage!="offsite": count += 1
	return count

func run():
	var args = OS.get_cmdline_user_args()
	dir = args[0] if args.size()>0 else ProjectSettings.globalize_path("user://")
	prefix = args[1] if args.size()>1 else prefix
	var game = load("res://main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await process_frame
	game.reset_demo()
	game.sim.seed = 4242
	game.sim.build_day_schedule()
	game.set_process(false)
	await _first_day(game)
	_first_week(game)
	await _advanced(game)
	var file = FileAccess.open(dir.path_join(prefix+"-registro.txt"),FileAccess.WRITE)
	file.store_string("\n".join(log_lines))
	file.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit()

func _first_day(game):
	await _shot("01-inicio")
	game.ui.open_drawer(true)
	await _shot("02-catalogo")
	game.choose_decor("bike","kora")
	game._update_ghost(Vector2i(8,5))
	await _shot("03-colocar")
	game._place(Vector2i(8,5))
	if game.build_mode: game.toggle_build_mode()
	game.ui.close_drawer()
	await _shot("04-colocada")
	game.speed = 2.0
	var waited = _play(game,900.0,func(): return _inside(game)>0)
	_note("primer cliente llega tras %.0f s reales a 2× (%s)" % [waited/2.0,_clock(game)])
	_play(game,300.0,func(): return game.clients.any(func(c): return c.stage=="training"))
	await _shot("05-entrenando")
	var visits = game.sim.visits
	_play(game,300.0,func(): return game.sim.visits>visits)
	for i in range(20): game._process(STEP)
	await _shot("06-cobro")
	game.ui.open_history()
	game.tutorial_event("review_read")
	await _shot("07-opiniones")
	game.ui.open_history()
	game.toggle_build_mode()
	game.ui.refresh()
	await _shot("08-construir")
	game.toggle_build_mode()
	var empty = 0.0
	var total = 0.0
	var day = game.sim.week_day
	while game.sim.week_day==day:
		var gone = _play(game,10.0)
		total += gone
		if _inside(game)==0: empty += gone
	_note("día 1: %d visitas, %d monedas, gimnasio vacío %.0f%% del tiempo, %.0f s reales a 2×" % [game.sim.visits,game.coins,100.0*empty/maxf(1.0,total),total/2.0])
	await _shot("09-fin-dia")

# A player who keeps one bike and buys a drink machine and a second bike as
# soon as the coins allow, then lets the week run.
func _first_week(game):
	var bought = {}
	var empty = 0.0
	var total = 0.0
	while game.sim.week_number==1:
		if not bought.has("drink") and game.coins>=Content.price("drink")+20:
			bought.drink = _buy(game,"drink","kora")
		elif bought.has("drink") and not bought.has("bike2") and game.coins>=Content.price("bike","kora")+20:
			bought.bike2 = _buy(game,"bike","kora")
		var gone = _play(game,10.0)
		total += gone
		if _inside(game)==0: empty += gone
	var week = game.sim.week_history.get("1",{})
	_note("semana 1: %s · nivel %d · monedas %d · reputación %.0f · vacío %.0f%%" % [str(week),game.sim.level,game.coins,game.sim.reputation,100.0*empty/maxf(1.0,total)])
	_note("compras: "+str(bought))

func _buy(game, kind: String, model: String) -> String:
	game.choose_decor(kind,model)
	for y in range(12):
		for x in range(16):
			if game._placement_allowed(Vector2i(x,y)):
				game._place(Vector2i(x,y))
				if game.build_mode: game.toggle_build_mode()
				return _clock(game)
	game._cancel_placement()
	return "sin lugar"

func _advanced(game):
	game.reset_demo()
	game.set_process(false)
	game.sim.seed = 4242
	game.sim.level = 5
	game.sim.reputation = 80.0
	game.sim.week_number = 4
	game.coins = 9000
	for step in [["bike","aster"],["bike","vertice"],["bike","nexo"],["rower","kora"],["dumbbells","kora"],["press","kora"],["drink","kora"],["snack","kora"],["plant","kora"]]: _buy(game,step[0],step[1])
	game.sim.build_day_schedule()
	game.speed = 2.0
	_play(game,240.0)
	await _shot("10-avanzado")
	var visits = game.sim.visits
	var empty = 0.0
	var total = 0.0
	var day = game.sim.week_day
	while game.sim.week_day==day:
		var gone = _play(game,10.0)
		total += gone
		if _inside(game)==0: empty += gone
	_note("día avanzado: %d visitas, vacío %.0f%%, monedas %d, reputación %.0f" % [game.sim.visits-visits,100.0*empty/maxf(1.0,total),game.coins,game.sim.reputation])
