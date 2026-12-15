extends SceneTree

var gym
var etapa: String
var partida = "user://club-%s.json" % Time.get_ticks_usec()

func _initialize():
	call_deferred("capturar")

func foto(nombre: String):
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var ruta = "res://../docs/screens/codex-obras-%s-%s.png" % [nombre,etapa]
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
	gym.coins = 18000
	if etapa=="video":
		await video()
		return
	gym.toggle_build_mode()
	if etapa.begins_with("paseo"):
		await paseo()
		quit()
		return
	gym.ui.open_category("expansiones")
	await create_timer(0.5).timeout
	if not etapa.begins_with("edicion") and etapa not in ["servicios","ritmo","encaje-antes"]: await foto("plano")
	gym.ui.close_drawer()
	gym.expand_gym()
	gym.expand_gym()
	if etapa!="antes":
		for i in 3: gym.expand_gym(true)
	gym.camera.size = 12
	if etapa in ["antes","despues"]: await foto("terreno")
	if etapa=="servicios":
		gym.ui.open_category("services")
		await foto("servicios")
		gym.choose_decor("bathroom")
		gym._place(Vector2i(18,2))
		gym.camera.position = gym.view_home+Vector3(5.5,0.64,-7.0)
		gym.camera.size = 5
		await create_timer(0.65).timeout
		await foto("wc")
	if etapa in ["encaje-antes","encaje"]:
		await encaje()
	if etapa.begins_with("edicion"):
		await edicion()
	if etapa=="construccion":
		await construccion()
	if etapa in ["muros","ritmo"]:
		gym.camera.position = gym.view_home+Vector3(5,0.5,-6.0)
		gym.camera.size = 7
		gym.choose_decor("bathroom")
		gym._place(Vector2i(18,2))
		gym.choose_decor("partition")
		gym._place(Vector2i(14,0))
		gym._update_ghost(Vector2i(14,7))
		if etapa=="muros": await foto("trazo")
		else: await create_timer(0.9).timeout
		gym._place(Vector2i(14,7))
		if etapa=="ritmo":
			await create_timer(0.205).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../docs/screens/codex-obras-montaje.png"))
			await create_timer(0.65).timeout
			for pieza in gym.decor_nodes.values(): assert(is_equal_approx(pieza.scale.y,1.0))
		gym.cancel_placement()
		gym.choose_decor("glass_wall")
		gym._place(Vector2i(15,7))
		gym._place(Vector2i(17,7))
		gym.cancel_placement()
		gym.choose_decor("partition")
		gym._place(Vector2i(20,7))
		gym._place(Vector2i(23,7))
		gym.cancel_placement()
		gym.toggle_build_mode()
		await create_timer(2.7).timeout
		if etapa=="muros":
			await foto("cuarto")
			gym.girar_vista(1,false)
			await foto("giro")
	gym.queue_free()
	for archivo in [partida,partida+".opiniones"]:
		if FileAccess.file_exists(archivo): DirAccess.remove_absolute(ProjectSettings.globalize_path(archivo))
	quit()

# Grabar sólo la demostración, en una partida temporal, sin escribir ajustes.
func video():
	gym.toggle_build_mode()
	gym.expand_gym()
	gym.expand_gym(true)
	gym.expand_gym(true)
	gym.ui.close_drawer()
	gym.camera.position = gym.view_home+Vector3(4.55,0.6,-4.1)
	gym.camera.size = 6.6
	await create_timer(1.1).timeout
	gym.gym_audio.unlocked = true
	gym.choose_decor("bathroom")
	gym._update_ghost(Vector2i(18,2))
	await create_timer(0.65).timeout
	gym._place(Vector2i(18,2))
	await create_timer(1.0).timeout
	for par in [["partition",Vector2i(14,0),Vector2i(14,7)],["glass_wall",Vector2i(15,7),Vector2i(17,7)]]:
		gym.choose_decor(par[0])
		gym._place(par[1])
		for celda in gym.Arquitectura.tramo(par[1],par[2]):
			gym._update_ghost(celda)
			await create_timer(0.07).timeout
		await create_timer(0.28).timeout
		gym._place(par[2])
		gym.cancel_placement()
		await create_timer(0.95).timeout
	gym.toggle_build_mode()
	await create_timer(0.55).timeout
	gym.girar_vista(1)
	await create_timer(1.0).timeout
	gym.queue_free()
	for archivo in [partida,partida+".opiniones"]:
		if FileAccess.file_exists(archivo): DirAccess.remove_absolute(ProjectSettings.globalize_path(archivo))
	quit()

func construccion():
	gym.camera.position = gym.view_home+Vector3(5,0.5,-6.0)
	gym.camera.size = 7
	gym.choose_decor("partition")
	gym._place(Vector2i(14,1))
	gym._place(Vector2i(14,8))
	gym._place(Vector2i(14,8))
	gym.gestos.destino = Vector2i(22,8)
	gym.gestos.fijado = true
	gym._update_ghost(gym.gestos.destino)
	await create_timer(1.0).timeout
	await foto("linea")
	gym.gestos.confirmar()
	gym._place(Vector2i(22,8))
	gym._place(Vector2i(22,1))
	gym._place(Vector2i(14,1))
	gym._place(Vector2i(22,1))
	gym.cancel_placement()
	await create_timer(0.85).timeout
	gym.choose_decor("door")
	var pos = gym.camera.unproject_position(gym._point(Vector2i(18,8))+Vector3.UP)
	gym.gestos.pulsar(0,pos,true)
	gym.gestos.pulsar(0,pos,false)
	await foto("hueco")
	gym.gestos.confirmar()
	gym.toggle_build_mode()
	gym.camera.position = gym.view_home+gym._point(Vector2i(17,8))+Vector3.UP*0.95
	gym.camera.size = 4.7
	await create_timer(4.2).timeout
	await foto("puerta")
	var c = gym.clients[0]
	c.stage = "leaving"
	c.node.position = gym._point(Vector2i(18,7))
	c.node.visible = true
	gym._route_client(c,gym._point(Vector2i(18,10)))
	for i in 150:
		gym._walk_route(c,0.02)
		gym._actualizar_puertas(0.02)
		if c.node.position.z>gym._point(Vector2i(18,8)).z+0.13: break
	await foto("paso")
	gym.camera.position = gym.view_home+gym._point(Vector2i(22,8))+Vector3.UP*1.14
	gym.camera.size = 3.2
	await foto("esquina")

func encaje():
	gym.camera.position = gym.view_home+gym._point(Vector2i(17,7))+Vector3.UP
	gym.camera.size = 4.4
	gym.choose_decor("partition")
	gym._place(Vector2i(13,8))
	gym._place(Vector2i(18,8))
	await create_timer(0.9).timeout
	var extremo = Vector2i(18,7)
	gym._update_ghost(extremo)
	gym._place(extremo)
	gym.gestos.fijado = true
	gym.gestos.destino = extremo
	gym.ui.refresh()
	gym.ui.toast_panel.hide()
	await foto("apoyo")
	if etapa=="encaje":
		gym.gestos.destino = Vector2i(18,3)
		gym._update_ghost(gym.gestos.destino)
		await foto("angulo")
		gym.gestos.confirmar()
		gym.cancel_placement()
		await create_timer(1.0).timeout
		gym.choose_decor("door")
		var cara = gym.camera.unproject_position(gym._point(Vector2i(16,8))+Vector3.UP)
		gym.gestos.pulsar(0,cara,true)
		gym.gestos.pulsar(0,cara,false)
		gym.ui.toast_panel.hide()
		await foto("sobre-pared")
		gym.gestos.confirmar()
		gym.toggle_build_mode()
		await create_timer(4.3).timeout
		await foto("terminado")

func edicion():
	var g = gym
	g.camera.size = 5
	g.camera.position = g.view_home+g._point(Vector2i(4,11))
	await create_timer(0.8).timeout
	await foto("repisa")
	g.camera.position = g.view_home+g._point(Vector2i(12,6))+Vector3.UP
	g.choose_decor("partition")
	for par in [[7,10],[13,18]]:
		g._place(Vector2i(par[0],6))
		g._place(Vector2i(par[1],6))
	g.cancel_placement()
	await create_timer(0.8).timeout
	g.select_item(g.decorations[1].uid)
	g.ui.toast_panel.hide()
	await foto("pared")
	if etapa=="edicion":
		g.choose_decor("partition")
		g._place(Vector2i(10,6))
		g._place(Vector2i(13,6))
		g.cancel_placement()
		await create_timer(0.85).timeout
		g.select_item(g.decorations[4].uid)
		g.alternar_conjunto()
		g.aplicar_diseno("laguna")
		g.ui.toast_panel.hide()
		await foto("grupo")
		g.select_item(-1)
		for entrada in [["wall_mirror",9,1.24],["reloj",12,1.74],["letrero",16,1.6]]:
			g.choose_decor(entrada[0])
			var sitio = g._point(Vector2i(entrada[1],6))+Vector3.UP*entrada[2]
			g.apuntar_mural(g.camera.unproject_position(sitio))
			g._place(g.ghost_cell)
			g.cancel_placement()
		g.camera.size = 4
		g.camera.position = g.view_home+g._point(Vector2i(12,6))+Vector3.UP*0.73
		await create_timer(3.3).timeout
		g.ui.toast_panel.hide()
		await foto("murales")
		g.build_upper_floor()
		g._place(g.ghost_cell)
		g.switch_floor(1)
		g.camera.position = g.view_home+g.floor_offset(1)+Vector3(0,0.8,-8)
		await create_timer(1.0).timeout
		await foto("arriba")
		g.switch_floor(0)
		g.camera.size = 5
	g.select_fixture("rack")
	g.camera.position = g.view_home+g._fixture_position("rack")+Vector3.UP*0.4
	g.ui.toast_panel.hide()
	await foto("pesas")
	g.select_item(-1)
	g.ui.open_category("decorations")
	await foto("muebles")
	g.ui.close_drawer()

	if etapa=="edicion":
		g.ui.open_category("services")
		await foto("servicios")
		g.ui.close_drawer()

func paseo():
	var g = gym
	g.comprar_parqueo()
	g.comprar_parqueo()
	await create_timer(4.0).timeout
	g.aparcamiento.actualizar(5)
	g.camera.size = 7
	if etapa=="paseo":
		g.camera.position = g.view_home+Vector3(-10.9,0.1,-8)
		g.camera.size = 8.8
		await foto("autos")
		g.camera.position = g.view_home+Vector3(-9.6,0.2,-3)
		g.camera.size = 15
	else: g.camera.position = g.view_home+Vector3(-8,-0.30,0.42)
	await foto("cochera")
	g.camera.size = 9.2 if etapa=="paseo" else 6.9
	g.camera.position = g.view_home+Vector3(0.0,0,5.1)
	await foto("vereda")
	if etapa=="paseo":
		g.ui.exterior.seleccionar("5")
		g.aplicar_diseno("brasa")
		g.ui.toast_panel.hide()
		await foto("banco")
		g.move_selected()
		g.ui.exterior.apuntar(g.camera.unproject_position(Vector3(-3,-0.274,6)))
		g.rotate_selected()
		await foto("reubicar")
		g.ui.exterior.confirmar()
		g.ui.open_category("exterior")
		await create_timer(0.43).timeout
		await foto("tienda")
		g.ui.close_drawer()
	g.camera.position = g.view_home+Vector3(0.0,0,0.0)
	if etapa=="paseo": g.elegir_pared("Norte",Vector3(2,1.6,-3))
	if etapa=="paseo": g.aplicar_diseno("noche")
	await foto("yeso")
	g.select_item(-1)
	g.expand_gym()
	g.choose_decor("partition")
	g._place(Vector2i(11,6))
	g._place(Vector2i(19,6))
	g.cancel_placement()
	g.choose_decor("door")
	g._place(Vector2i(15,6))
	g.cancel_placement()
	await create_timer(1.1).timeout
	var l = g.Limpiador.new(g,"nelly")
	g.limpiadores["nelly"] = l
	l.c.node.position = g._point(Vector2i(15,7))
	for i in 20: g._actualizar_puertas(0.02)
	g.camera.size = 4
	g.camera.position = g.view_home+g._point(Vector2i(15,6))+Vector3.UP*0.62
	g.ui.toast_panel.hide()
	await foto("limpieza")
