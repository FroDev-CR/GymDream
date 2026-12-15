extends SceneTree

class League:
	var closeRequested := false
	var practiceRequested := false
	var shown := 0
	var wins := 0
	func ready(): pass
	func open(): shown += 1
	func repaired(): wins += 1

var failures := 0

func check(ok, label):
	if not ok:
		failures += 1
		push_error(label)
	else:
		print("PASS: ",label)

func _initialize():
	call_deferred("run")

func run():
	var league = League.new()
	var game = load("res://main.tscn").instantiate()
	game.save_path = "user://test-league-%d.json" % Time.get_ticks_usec()
	game.league = league
	root.add_child(game)
	game.set_process(false)
	game.nombre_pendiente = false
	game.skip_tutorial()
	game.paused = false
	game.estado_cinta = 52
	var coins = game.coins
	game._tick_league()
	check(game.ui.root.visible and game.league_button.visible, "Full game HUD with league")
	game.league_button.pressed.emit()
	check(league.shown == 1 and game.paused, "Competition pauses career")
	league.practiceRequested = true
	game._tick_league()
	var workshop = game.ui.taller.reto
	workshop.cerrar()
	check(league.wins == 0 and league.shown == 2, "Cancel returns to passport")
	league.practiceRequested = true
	game._tick_league()
	preload("res://tests/accion.gd").new().resolver(workshop)
	check(league.wins == 1 and league.shown == 3 and game.paused, "Manual repair reports once")
	check(game.coins == coins and game.estado_cinta == 52, "Practice preserves balance and wear")
	league.closeRequested = true
	game._tick_league()
	check(not game.paused and not game.league_open, "Resume simulation")
	game._save()
	var copy = load("res://main.tscn").instantiate()
	copy.save_path = game.save_path
	copy._load_save()
	check(copy.estado_cinta == 52 and copy.coins == coins, "League game still saves and reloads")
	copy.free()
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../docs/screens/league-hud.png"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	game.queue_free()
	await process_frame
	var demo = load("res://main.tscn").instantiate()
	demo.league = League.new()
	demo.league_trial = true
	root.add_child(demo)
	demo.set_process(false)
	check(demo.league.shown==1 and demo.league_open and demo.paused, "Direct league opens without setup")
	check(demo.save_path!=demo.SAVE_PATH and not demo.cloud.enabled and not demo.ui.root.visible, "Direct league isolates career")
	demo.queue_free()
	await process_frame
	quit(failures)
