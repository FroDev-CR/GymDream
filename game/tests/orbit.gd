extends SceneTree

# Exercise the actual workshop widgets with an in-memory stand-in for the
# browser. Network and contract checks run separately in orbit/.
class Practice:
	var startRequested := false
	var loaded := false
	var awards := 0
	var closes := 0
	func ready(): loaded = true
	func completed(): awards += 1
	func closed(): closes += 1

var failures := 0

func check(ok, label):
	if not ok:
		failures += 1
		push_error(label)
	else:
		print("PASS: ", label)

func _initialize():
	call_deferred("run")

func run():
	var practice = Practice.new()
	var game = load("res://main.tscn").instantiate()
	game.orbit = practice
	root.add_child(game)
	game.set_process(false)
	var workshop = game.ui.taller.reto
	check(game.clients.filter(func(c): return c.stage=="training" and c.node.visible).size()==2, "Two clients demonstrate equipment")
	check(game.decorations.size()==4 and game.estado_cinta==0, "Demo has equipment and one broken treadmill")
	if DisplayServer.get_name()!="headless":
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../docs/screens/guided-gym.png"))
	check(practice.loaded and game.paused and not game.cloud.enabled and game.save_path != game.SAVE_PATH, "Isolated workshop")
	practice.startRequested = true
	game._process(0.01)
	workshop.cerrar()
	check(practice.awards == 0 and practice.closes == 1, "Cancel gives no achievement")
	practice.startRequested = true
	game._process(0.01)
	workshop.cobro.pressed.emit()
	check(practice.awards == 0 and practice.closes == 2 and game.estado_cinta == 100, "Paid repair gives no achievement")
	practice.startRequested = true
	game._process(0.01)
	for child in workshop.zona.get_children():
		if child is Button and child != workshop.cobro:
			child.pressed.emit()
			break
	check(workshop.tipo == "cinta", "Manual option starts the original treadmill game")
	preload("res://tests/accion.gd").new().resolver(workshop)
	check(practice.awards == 1 and practice.closes == 3 and game.estado_cinta == 100, "One manual success, one signal")
	workshop._resultado(3,3,"",true)
	check(practice.awards == 1, "Late callback cannot award twice")
	game.queue_free()
	await process_frame
	quit(failures)
