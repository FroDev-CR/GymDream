extends SceneTree

# Capturas de la tercera ronda: pantalla, avatar y ventanas, inicio de una
# partida, marketing y limpieza. Necesita ventana:
#   godot --path game --resolution 1280x800 --script res://tools/ronda3_vistas.gd -- <carpeta>
const SAVE = "user://ronda3-vistas.json"
const FRAME = 1.0/30.0
const Suciedad = preload("res://scripts/suciedad.gd")

var dir = ""
var game

func _initialize():
	call_deferred("run")

func _shot(name: String):
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(dir.path_join("ronda3-"+name+".png"))

func _cerca(punto: Vector3, size: float):
	game.camera.position = game.view_home+punto
	game.camera.size = size

func run():
	dir = OS.get_cmdline_user_args()[0]
	for path in [SAVE,SAVE+".opiniones"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game = load("res://main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	current_scene = game
	game.speed = 0.0
	await create_timer(0.5).timeout
	await _shot("inicio")
	game.ui.inicio.campo.text = "Fuerza Tica"
	game.ui.inicio._elegir_empleado("nico")
	await _shot("inicio-elegido")
	game.ui.inicio.confirmar()
	await _shot("principal")
	game.skip_tutorial()
	game.ui.toast_panel.hide()
	game.record_comment("mateo","Quería entrenar en la bicicleta pero esperé demasiado y me tuve que ir sin terminar mi rutina de hoy.")
	game.record_comment("sofia","Todo brilla. Da gusto entrenar en un lugar tan limpio.")
	game.ui.open_history()
	await _shot("opiniones")
	game.ui.business.toggle()
	game.ui.business._select(9)
	await _shot("calendario")
	game.ui.jugador.alternar()
	await _shot("menu")
	game.ui.jugador._abrir("perfil")
	await _shot("perfil")
	game.contratar_limpieza("alma")
	game.ui.jugador._abrir("gestion")
	await _shot("gestion")
	game.ui.open_settings()
	await _shot("ajustes")
	game.ui.open_category("marketing")
	await _shot("marketing")
	game.ui.open_category("staff")
	await _shot("personal")
	game.ui.secciones.staff.lista.get_parent().scroll_vertical = 400
	await _shot("personal-limpieza")
	game.ui.close_drawer()
	game.ui.toast_panel.hide()
	for tipo in ["charco","charco","pared","pared","maquina","charco"]: game.ensuciar(tipo)
	game.suciedad.sincronizar()
	game.ui.refresh()
	await create_timer(0.8).timeout
	await _shot("sucio")
	_cerca(Vector3(0.5,0.4,-0.5),5.5)
	await _shot("sucio-cerca")
	var c = game._client("diego")
	game._begin_client(c,{"id":"diego","at":0.0,"machine":"treadmill","amenity":"drink","routine":2})
	c.node.position = Vector3(1.25,0.06,1.25)
	c.node.rotation.y = PI*0.3
	game.marear(c)
	for i in int(1.5/FRAME): game._update_client(c,FRAME)
	_cerca(Vector3(1.3,0.5,1.3),2.6)
	await create_timer(0.35).timeout
	await _shot("mareo")
	game.ui.clear_speech()
	for i in int(2.6/FRAME): game._update_client(c,FRAME)
	game.actualizar_limpieza(FRAME)
	var alma = game.limpiadores.alma
	for i in int(60.0/FRAME):
		game.actualizar_limpieza(FRAME)
		if alma.fase=="limpiar" and alma.tiempo>1.2: break
	game.ui.clear_speech()
	_cerca(alma.c.node.position+Vector3.UP*0.6,2.6)
	await _shot("trapeando")
	for i in int(300.0/FRAME):
		game.actualizar_limpieza(FRAME)
		if alma.fase=="limpiar" and alma.c.node.gesture=="wipe" and alma.tiempo>1.0: break
	_cerca(alma.c.node.position+Vector3.UP*0.6,2.6)
	await _shot("trapo")
	print("limpieza ",game.sim.limpieza.nivel()," manchas ",game.sim.limpieza.manchas.size()," fase ",alma.fase)
	game.reset_view()
	game.toggle_build_mode()
	await _shot("construir")
	for id in ["machines","decorations","floor","upholstery","exterior","expansiones","marketing","staff"]:
		game.ui.open_category(id)
		await _shot("catalogo-"+id)
	game.ui.close_drawer()
	if "solo-catalogo" in OS.get_cmdline_user_args():
		quit()
		return
	game.coins = 5000
	game.comprar_parqueo()
	await create_timer(4.5).timeout
	game.toggle_build_mode()
	game.ui.toast_panel.hide()
	game.camera.size = 18
	await _shot("parqueo")
	game.nombre_pendiente = true
	game.elegir_mapa("parque")
	await _shot("parque")
	game.girar_vista(1,false)
	await _shot("parque-girado")
	game.elegir_mapa("monte")
	await _shot("monte-girado")
	game.girar_vista(-1,false)
	await _shot("monte")
	game.reset_view()
	await _shot("monte-normal")
	game.nombre_pendiente = false
	for path in [SAVE,SAVE+".opiniones"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit()
