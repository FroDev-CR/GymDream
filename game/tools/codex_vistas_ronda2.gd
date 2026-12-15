extends SceneTree

func _initialize():
	call_deferred("capturar")

func capturar():
	var juego = load("res://main.tscn").instantiate()
	juego.save_path = "user://vista-ronda2-%d.json" % Time.get_ticks_usec()
	root.add_child(juego)
	juego.set_process(false)
	juego.skip_tutorial()
	juego.camera.size = 9.4
	var argumentos = OS.get_cmdline_user_args()
	for caso in argumentos:
		if caso.begins_with("angulo-") and juego.has_method("girar_vista"):
			var objetivo = int(caso.right(1))
			while juego.view_turns!=objetivo: juego.girar_vista(1,false)
		if caso.begins_with("mapa-") and juego.has_method("elegir_mapa"):
			juego.nombre_pendiente = true
			juego.elegir_mapa(caso.trim_prefix("mapa-"))
			juego.nombrar_club("GymDream")
			juego.camera.size = 12.7
		if caso=="elegir-mapa":
			juego.nombre_pendiente = true
			juego.ui.abrir_nombre()
		juego.ui.toast_panel.hide()
		for i in 5: await process_frame
		RenderingServer.force_draw(false)
		var foto = root.get_texture().get_image()
		if caso=="elegir-mapa":
			var ventana = juego.ui.dialogo_nombre
			var escala = Vector2(foto.get_size())/juego.ui.root.size
			foto = foto.get_region(Rect2i(Vector2(ventana.position)*escala,Vector2(ventana.size)*escala).grow(6))
		var ruta = ProjectSettings.globalize_path("res://../docs/screens/codex-"+caso+".png")
		if foto.save_png(ruta)!=OK:
			quit(1)
			return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(juego.save_path))
	quit()
