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
	if "reloj" in OS.get_cmdline_user_args():
		juego.toggle_build_mode()
		juego.mover_reloj(3)
		juego.camera.size = 8
		juego.camera.position += Vector3(-2.0,0,1.0)
		for i in 6: await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../docs/screens/codex3-reloj.png"))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(juego.save_path))
		quit()
		return
	if "catalogo" in OS.get_cmdline_user_args():
		juego.toggle_build_mode()
		for id in ["machines","decorations","services","floor","upholstery","wall","sign","uniform","exterior","expansiones","staff","marketing"]:
			if id=="marketing" and not juego.ui.secciones.has(id): continue
			juego.ui.open_category(id)
			for i in 5: await process_frame
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../docs/screens/codex3-catalogo-%s.png"%id))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(juego.save_path))
		quit()
		return
	if "parqueo" in OS.get_cmdline_user_args():
		juego.toggle_build_mode()
		juego.coins = 3000
		juego.comprar_parqueo()
		juego.camera.position.x -= 5
		juego.camera.size = 10
		for etapa in ["obra","listo"]:
			await create_timer(1.7 if etapa=="obra" else 2.7).timeout
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../docs/screens/codex3-parqueo-%s.png"%etapa))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(juego.save_path))
		quit()
		return
	for mapa in ["ciudad","parque","monte"]:
		juego.nombre_pendiente = true
		juego.elegir_mapa(mapa)
		juego.camera.size = 16
		for giro in [0,2]:
			juego.girar_vista(giro-juego.view_turns,false)
			for i in 5: await process_frame
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../docs/screens/codex3-%s-%s.png" % [mapa,giro]))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(juego.save_path))
	quit()
