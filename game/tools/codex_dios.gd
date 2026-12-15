extends SceneTree

var g
var ruta = "user://panel_test_%d.json"%Time.get_ticks_usec()

func _initialize():
	call_deferred("grabar")

func foto(id):
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../docs/screens/codex-dios-"+id+".png"))

func grabar():
	g = load("res://main.tscn").instantiate()
	g.save_path = ruta
	root.add_child(g)
	g.set_process(false)
	g.ui.inicio.campo.text = "GymDream"
	g.ui.inicio.confirmar()
	g.skip_tutorial()
	g._update_sky()
	var p = g.ui.pruebas
	await foto("invitado")
	g.laboratorio.acceso = preload("res://tests/codex_dios.gd").PermisoPrueba.new()
	p.actualizar()
	await foto("acceso")
	p.abrir()
	p.actuar("sumar",50000)
	await foto("partida")
	p.cambiar(1)
	p.actuar("clientes",5)
	await foto("clientes")
	p.cambiar(2)
	for modo in ["bike","press","dumbbells","escalera","rower","wave"]:
		p.animaciones.select(p.Visor.opciones().find(modo))
		p.reproducir()
		p.visor.paso(2.6 if modo!="wave" else 0.25)
		await foto(modo)
	p.cambiar(3)
	await foto("gimnasio")
	p.cambiar(4)
	await foto("pruebas")
	g.queue_free()
	for archivo in [ruta,ruta+".opiniones"]:
		if FileAccess.file_exists(archivo): DirAccess.remove_absolute(ProjectSettings.globalize_path(archivo))
	quit()
