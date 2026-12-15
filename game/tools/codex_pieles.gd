extends SceneTree

var gym
var ruta = "user://acabados-%s.json" % Time.get_ticks_usec()

func _initialize():
	call_deferred("capturar")

func foto(nombre: String):
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	var archivo = "res://../docs/screens/codex-pieles-%s.png"%nombre
	var error = root.get_texture().get_image().save_png(ProjectSettings.globalize_path(archivo))
	if error!=OK: push_error(archivo)

func capturar():
	gym = load("res://main.tscn").instantiate()
	gym.save_path = ruta
	root.add_child(gym)
	gym.set_process(false)
	gym.ui.inicio.campo.text = "GymDream"
	gym.ui.inicio.confirmar()
	gym.skip_tutorial()
	gym.coins = 4500
	gym.sim.level = 5
	gym.camera.position = gym.view_home+gym._fixture_position("treadmill")+Vector3(0,0.65,0)
	gym.camera.size = 5
	gym._update_sky()
	await foto("antes")
	gym.select_fixture("treadmill")
	gym.ui.close_drawer()
	gym.ui.refresh()
	var control = gym.ui.piece_controls
	await foto("seleccion")
	control.acabados.pressed.emit()
	control.tienda.elegir("brasa")
	await foto("tienda")
	control.tienda.siguiente.pressed.emit()
	control.tienda.opciones["oro"].b.pressed.emit()
	await foto("segunda")
	control.tienda.anterior.pressed.emit()
	control.tienda.opciones["brasa"].b.pressed.emit()
	control.tienda.aplicar.pressed.emit()
	gym.select_fixture("reception")
	gym.aplicar_diseno("noche")
	gym.select_fixture("water")
	gym.aplicar_diseno("laguna")
	gym.toggle_build_mode()
	gym.ui.toast_panel.hide()
	await foto("despues")
	gym.buy_cosmetic("pared_marfil")
	gym.buy_cosmetic("piso_pizarra")
	gym.choose_decor("bike","kora")
	gym.ui.close_drawer()
	gym.ui.refresh()
	await foto("colocar")
	control.acabados.pressed.emit()
	control.tienda.elegir("laguna")
	await foto("bici")
	control.tienda.aplicar.pressed.emit()
	gym._place(gym.ghost_cell)
	gym.camera.position = gym.view_home+Vector3(-1.3,0.6,-0.4)
	gym.camera.size = 7
	gym.ui.toast_panel.hide()
	await foto("sala")
	gym.select_fixture("treadmill")
	gym.aplicar_diseno("")
	control.acabados.pressed.emit()
	control.tienda.elegir("brasa")
	control.tienda.vender.pressed.emit()
	await foto("venta")
	control.tienda.panel.hide()
	await process_frame
	gym.queue_free()
	for archivo in [ruta,ruta+".opiniones"]:
		if FileAccess.file_exists(archivo): DirAccess.remove_absolute(ProjectSettings.globalize_path(archivo))
	quit()
