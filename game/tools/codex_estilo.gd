extends "res://tools/codex_obras.gd"

func capturar():
	etapa = "estilo"
	abrir()
	var g = gym
	g.ui.inicio.campo.text = "GymDream"
	g.ui.inicio.confirmar()
	g.skip_tutorial()
	g.sim.level = 5
	g.sim.day_clock = 36
	g.wall_clock.text = g.Content.clock(g.sim.day_clock)
	g.ui.refresh()
	g.ui.toast_panel.hide()
	var e = g.entrenador
	var pruebas = preload("res://tests/accion.gd").new()
	pruebas._pulsar(e.acceso,e)
	var editor = e.editor
	await foto("crear")
	pruebas._pulsar(editor.tonos.camisa[2],e)
	pruebas._pulsar(editor.tonos.pelo[3],e)
	pruebas._pulsar(editor.tonos.pantalon[2],e)
	pruebas._pulsar(editor.confirmar,e)
	var c = g._client("sofia")
	g._begin_client(c,{"id":"sofia","machine":"treadmill","amenity":"drink"})
	c.preference = "treadmill"
	c.machine_key = "treadmill"
	c.stage = "training"
	c.node.position = g._machine_workout(c)
	c.node.rotation.y = g._training_yaw(c)
	g.machine_users.treadmill = c.id
	g._update_client(c,0.12)
	e.guia_3d.position = Vector3(0.25,0.06,0.25)
	e.azimut = 0.14
	e.revisar = 0
	e.actualizar(0.02)
	await foto("uniforme")
	pruebas._pulsar(e.vestir,e)
	for i in 3: pruebas._pulsar(editor.siguiente,e)
	await foto("editar")
	pruebas._pulsar(editor.confirmar,e)
	await foto("cambio")
	pruebas._pulsar(e.ir,e)
	for i in 250:
		e.actualizar(0.05)
		if not e.en_ruta: break
	await foto("cliente")
	pruebas._pulsar(e.ayuda,e)
	await foto("ayudar")
	pruebas.resolver(g.ui.taller.reto)
	await foto("resultado")
	e.salir()
	g.queue_free()
	await process_frame
	await process_frame
	quit()
