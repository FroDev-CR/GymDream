extends SceneTree

# Repeatable late-game benchmark. All purchases use catalog placement and prices.
const GameScene = preload("res://main.tscn")
const Goals = preload("res://scripts/goals.gd")
const STEP = 1.0 / 20.0

func _initialize():
	run.call_deferred()

func run():
	var game = GameScene.instantiate()
	game.save_path = "user://balance-%d.json" % Time.get_ticks_usec()
	root.add_child(game)
	game.set_process(false)
	game.reset_demo()
	game.skip_tutorial()
	game.sim.seed = 4242
	game.sim.level = 5
	game.sim.reputation = 90
	game.sim.goals = Goals.pick(4242,1,5)
	game.sim.build_day_schedule()
	game.sim.skip_past_appointments()
	game.coins = 5000
	# Extra catalog kinds can be added from the command line: -- dumbbells press
	var items = [["bike","aster"],["drink","kora"],["snack","kora"],["rower","remo"]]
	for extra in OS.get_cmdline_user_args(): items.append([extra,"kora"])
	for item in items:
		game.choose_decor(item[0],item[1])
		var placed = false
		for y in range(12):
			for x in range(16):
				if game._placement_allowed(Vector2i(x,y)):
					game._place(Vector2i(x,y))
					placed = true
					break
			if placed: break
		if not placed:
			push_error("No se pudo colocar "+str(item))
			quit(1)
			return
		if game.build_mode: game.toggle_build_mode()
	if game.paused:
		push_error("La simulación quedó en pausa")
		quit(1)
		return
	var cost = 0
	while game.sim.week_number <= 4:
		var week = game.sim.week_number
		var day = game.sim.week_day
		game._process(STEP)
		if day != game.sim.week_day:
			if week != game.sim.week_number:
				var summary = game.sim.week_history[str(week)]
				print("BALANCE semana=%d visitas=%d satisfacción=%d reputación=%.1f metas=%d/3 reparación=%d puntaje=%d" % [week,summary.visits,summary.average,game.reputation,summary.goals_done,cost,summary.score])
				cost = 0
			var previous = game.coins
			game.repair_machines()
			cost += previous-game.coins
			await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	quit()
