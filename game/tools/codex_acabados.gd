extends SceneTree

# Comparación reproducible, con partida temporal y las mismas horas y encuadres.
var gym
var etapa: String

func _initialize():
	call_deferred("capturar")

func foto(nombre: String, foco: Vector3, tamano: float):
	gym.camera.position = gym.view_home+foco
	gym.camera.size = tamano
	gym.ui.toast_panel.hide()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var ruta = "res://../docs/screens/codex-acabados-%s-%s.png" % [nombre,etapa]
	var error = root.get_texture().get_image().save_png(ProjectSettings.globalize_path(ruta))
	if error!=OK:
		push_error(ruta)
		quit(1)

func capturar():
	etapa = OS.get_cmdline_user_args()[0]
	gym = load("res://main.tscn").instantiate()
	gym.save_path = "user://acabados-%d.json" % Time.get_ticks_usec()
	root.add_child(gym)
	gym.set_process(false)
	gym.ui.inicio.confirmar()
	gym.nombre_pendiente = true
	gym.elegir_mapa("ciudad")
	gym.nombrar_club("GymDream")
	gym.skip_tutorial()
	gym.sim.level = 5
	gym.coins = 8000
	gym.day_clock = 48
	gym._update_sky()
	gym.wall_clock.text = gym.Content.clock(gym.day_clock)
	gym.ui.refresh()
	await foto("roble",Vector3(0,0.22,0),9.7)
	gym.buy_cosmetic("piso_marmol")
	gym.buy_cosmetic("pared_salvia")
	gym.toggle_build_mode()
	gym.build_upper_floor()
	gym._place(Vector2i(14,7))
	gym.toggle_build_mode()
	gym.reloj.aplicar()
	for i in range(3):
		gym._spawn_decoration({"kind":"bike","x":6+i*2,"y":3,"turns":0,"uid":101+i,"model":["nexo","vertice","aster"][i]})
		gym._spawn_decoration({"kind":"rower","x":7+i*2,"y":11,"turns":0,"uid":111+i})
	gym._spawn_decoration({"kind":"drink","x":4,"y":10,"turns":0,"uid":121})
	gym._spawn_decoration({"kind":"snack","x":5,"y":10,"turns":0,"uid":122})
	gym.fixture_nodes.bench.hide()
	gym.ui.refresh()
	await foto("sala",Vector3(0,0.42,0),8.4)
	await foto("cardio",Vector3(-0.35,0.25,-1.15),4.7)
	await foto("entrada",Vector3(-2.40,0.44,1.2),4.75)
	await foto("escalera",Vector3(2.2,0.64,0.8),5.8)
	gym.girar_vista(-1,false)
	await foto("servicios",Vector3(-1.45,0.37,1.9),4.8)
	gym.girar_vista(1,false)
	gym.switch_floor(1)
	gym.buy_cosmetic("piso_pizarra")
	gym.buy_cosmetic("pared_polvo")
	await foto("planta",gym.floor_offset(1),8.9)
	gym.switch_floor(0)
	gym.nombre_pendiente = true
	gym.elegir_mapa("parque")
	await foto("parque",Vector3.ZERO,13.7)
	gym.elegir_mapa("monte")
	await foto("monte",Vector3.ZERO,13.7)
	if etapa=="despues":
		gym.elegir_mapa("ciudad")
		gym.reloj.colocar("Norte",0.15,1.87)
		gym.fixture_nodes.bench.hide()
		for x in range(6,12):
			for y in range(4): gym.floor_tiles[gym._floor_key(Vector2i(x,y))] = 2
		gym._apply_floor()
		var equipos = [{"kind":"treadmill"},{"kind":"bike","x":6,"y":3,"uid":101},{"kind":"rower","x":9,"y":11,"uid":112}]
		for i in equipos.size():
			var c = gym.clients[i]
			c.preference = equipos[i].kind
			c.machine_item = equipos[i]
			c.machine_key = "treadmill" if i==0 else gym._machine_key(c.machine_item)
			c.stage = "training"
			c.node.visible = true
			c.node.position = gym._machine_workout(c)
			c.node.rotation.y = PI
			var accion = gym.training_action(c.preference)
			var maquina = gym.decor_nodes.get(c.machine_item.get("uid",-1))
			gym.CardioMoves.empezar(maquina,c.node,accion)
			for paso in 25: c.node.animate(1.0/60.0,accion)
			gym.CardioMoves.mover(maquina,c.node,accion)
		await foto("entrenando",Vector3(0,0.40,0),8.45)
	for ruta in [gym.save_path,gym.save_path+".opiniones"]:
		if FileAccess.file_exists(ruta): DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
	quit()
