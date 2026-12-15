extends SceneTree

# Demostración con la mezcla real de efectos, sin cambiar preferencias ni partida.
func _initialize():
	call_deferred("grabar")

func grabar():
	var g = load("res://main.tscn").instantiate()
	var archivo = "user://sonidos_club_%s.json"%Time.get_ticks_usec()
	g.save_path = archivo
	root.add_child(g)
	g.set_process(false)
	g.ui.inicio.campo.text = "GymDream"
	g.ui.inicio.confirmar()
	g.skip_tutorial()
	g.coins = 4500
	g.sim.level = 5
	g.toggle_build_mode()
	g.ui.close_drawer()
	g._update_sky()
	g.gym_audio.unlocked = true
	await create_timer(0.4).timeout
	g.expand_gym()
	await create_timer(1.05).timeout
	g.camera.position = g.view_home+Vector3(4.36,0.5,-0.55)
	g.camera.size = 5.6
	g.choose_decor("bike","kora")
	g._update_ghost(Vector2i(16,5))
	await create_timer(0.55).timeout
	g._place(g.ghost_cell)
	await create_timer(0.74).timeout
	g.select_item(g.decorations.back().uid)
	g.ui.piece_controls.follow()
	await create_timer(0.48).timeout
	var tienda = g.ui.piece_controls.tienda
	g.ui.piece_controls.acabados.pressed.emit()
	await create_timer(0.56).timeout
	for id in ["laguna","miel","brasa"]:
		tienda.opciones[id].b.pressed.emit()
		await create_timer(0.47).timeout
	tienda.aplicar.pressed.emit()
	await create_timer(0.8).timeout
	g.ui.piece_controls.rotate_button.pressed.emit()
	await create_timer(0.64).timeout
	g.aplicar_diseno("")
	await create_timer(0.62).timeout
	g.aplicar_diseno("brasa")
	await create_timer(0.62).timeout
	g.select_floor()
	g.choose_floor_brush(2)
	for x in range(15,19):
		g.paint_floor(Vector2i(x,7))
		await create_timer(0.135).timeout
	await create_timer(0.45).timeout
	g.choose_decor("partition")
	g._place(Vector2i(13,0))
	for i in 6:
		g._update_ghost(Vector2i(13,i))
		await create_timer(0.065).timeout
	await create_timer(0.33).timeout
	g._place(Vector2i(13,5))
	assert(not g.ghost_valid)
	await create_timer(0.58).timeout
	g.cancel_placement()
	g.choose_decor("partition")
	g._place(Vector2i(19,0))
	g._update_ghost(Vector2i(19,5))
	assert(g.ghost_valid)
	await create_timer(0.5).timeout
	g._place(Vector2i(19,5))
	await create_timer(0.92).timeout
	g.cancel_placement()
	await create_timer(0.5).timeout
	g.queue_free()
	for ruta in [archivo,archivo+".opiniones"]:
		if FileAccess.file_exists(ruta): DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
	quit()
