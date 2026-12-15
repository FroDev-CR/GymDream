extends SceneTree

var gym
var etapa: String
var partida = "user://club-%s.json" % Time.get_ticks_usec()

func _initialize():
	call_deferred("capturar")

func foto(nombre: String):
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var ruta = "res://../docs/screens/codex-club-%s-%s.png" % [nombre,etapa]
	var error = root.get_texture().get_image().save_png(ProjectSettings.globalize_path(ruta))
	if error!=OK: push_error(ruta)

func abrir():
	gym = load("res://main.tscn").instantiate()
	gym.save_path = partida
	root.add_child(gym)
	gym.set_process(false)

func capturar():
	etapa = OS.get_cmdline_user_args()[0]
	abrir()
	gym.ui.inicio.campo.text = "GymDream"
	gym.ui.inicio.confirmar()
	gym.skip_tutorial()
	gym.coins = 4500
	gym.toggle_build_mode()
	gym.comprar_parqueo()
	gym.ui.close_drawer()
	await create_timer(4.0).timeout
	gym._update_sky()
	if etapa!="antes": gym.aparcamiento.actualizar(3)
	await foto("compra")
	gym.camera.position = gym.view_home+Vector3(-6.4,0,0)
	gym.camera.size = 7
	await foto("exterior")
	print("PUESTOS compra ",gym.puestos," en disco ",JSON.parse_string(FileAccess.get_file_as_string(partida)).parqueo)
	var anterior = gym
	root.remove_child(anterior)
	abrir()
	print("PUESTOS recarga ",gym.puestos," visible ",is_instance_valid(gym.aparcamiento))
	gym.camera.position = gym.view_home+Vector3(-6.4,0,0)
	gym.camera.size = 7
	await foto("recarga")
	gym.sim.day_schedule = gym.Content.WEEK[0].duplicate(true)
	gym.sim.next_appointment = 0
	gym.sim.day_clock = 0.0
	gym._advance_calendar(71.0)
	gym._update_sky()
	gym.ui.refresh()
	await foto("aforo")
	gym.ui.cupos.pressed.emit()
	await foto("estadisticas")
	gym.ui.registro._ver_entrada()
	await foto("fila")
	gym._save()
	var copia = gym
	root.remove_child(copia)
	abrir()
	print("FILA tras recarga ",gym.admision.fila.size())
	gym._advance_calendar(0.1)
	print("DENTRO tras recarga ",gym.visitas_presentes())
	copia.queue_free()
	anterior.queue_free()
	gym.queue_free()
	for archivo in [partida,partida+".opiniones"]:
		if FileAccess.file_exists(archivo): DirAccess.remove_absolute(ProjectSettings.globalize_path(archivo))
	quit()
