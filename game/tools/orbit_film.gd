extends SceneTree

# Silent, deterministic demonstration of the workshop. The on-chain receipt
# shown later belongs to the separately verified browser run.
class Preview:
	var startRequested := false
	var wins := 0
	func ready(): pass
	func completed(): wins += 1
	func closed(): pass

func _initialize():
	call_deferred("film")

func film():
	var game = load("res://main.tscn").instantiate()
	game.orbit = Preview.new()
	root.add_child(game)
	game.set_process(false)
	game.gym_audio.muted = true
	var workshop = game.ui.taller.reto
	var out = ProjectSettings.globalize_path("res://../tmp/film")
	DirAccess.make_dir_recursive_absolute(out)
	for i in 336:
		if i == 80: game.orbit.startRequested = true
		if i == 132:
			for child in workshop.zona.get_children():
				if child is Button and child != workshop.cobro:
					child.pressed.emit()
					break
			workshop.tablero.set_process(false)
		if i>=132 and workshop.visible:
			var belt = workshop.tablero
			if i>=162:
				belt.pulsar(Vector2(belt.fase,90))
			belt._process(1.0/24)
		game._process(1.0/16)
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(out.path_join("%04d.jpg" % i),0.95)!=OK:
			quit(1)
			return
	var won = game.orbit.wins == 1
	game.queue_free()
	await process_frame
	quit(0 if won else 1)
