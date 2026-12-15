extends "res://tools/codex_obras.gd"

func capturar():
	etapa = "accion"
	abrir()
	var g = gym
	g.ui.inicio.campo.text = "GymDream"
	g.ui.inicio.confirmar()
	g.skip_tutorial()
	g.coins = 3000
	g.sim.level = 5
	g.sim.day_clock = 36
	g.toggle_build_mode()
	g.choose_decor("bike","kora")
	g._place(Vector2i(10,9))
	g.toggle_build_mode()
	g.ui.toast_panel.hide()
	g.laboratorio._averias()
	g.ui.refresh()
	g.ui.taller._process(0.2)
	await foto("averias")
	var r = g.ui.taller.reto
	g.ui.taller.marcas[-1].pressed.emit()
	await foto("taller")
	for id in ["treadmill","bike","sumo","prensa","dumbbells"]:
		r.iniciar(id,r._premio)
		if id=="dumbbells": r.tablero.pulsar(r.tablero.puntos[1])
		await foto(id)
	r.cerrar()
	g.repair_machines()
	g.ui.toast_panel.hide()
	await entrenador(g)
	g.queue_free()
	await process_frame
	await process_frame
	quit()

func entrenador(g):
	var e = g.entrenador
	var c = g._client("sofia")
	g._begin_client(c,{"id":"sofia","machine":"treadmill","amenity":"drink"})
	c.preference = "treadmill"
	c.machine_key = "treadmill"
	c.stage = "training"
	c.node.position = g._machine_workout(c)
	c.node.rotation.y = g._training_yaw(c)
	g.machine_users.treadmill = c.id
	g._update_client(c,0.12)
	e.entrar()
	if e.editando(): e.editor.aceptar()
	e.guia_3d.position = Vector3(0.25,0.06,0.25)
	e.azimut = 0.14
	e.actualizar(0.02)
	await foto("entrenador")
	e.cambiar_vista()
	e._enfocar(c.node.position)
	e.actualizar(0.01)
	await foto("primera")
	e.acercarse()
	for i in 220:
		e.actualizar(0.05)
		if not e.en_ruta: break
	await foto("ayuda")
	preload("res://tests/accion.gd").new()._pulsar(e.ayuda,e)
	await foto("entrenar")
	preload("res://tests/accion.gd").new().resolver(g.ui.taller.reto)
	e.actualizar(0.05)
	await foto("fama")
	e.salir()
	g.sim.level = 15
	g.coins = 6500
	g.toggle_build_mode()
	g.build_upper_floor()
	g._place(g.ghost_cell)
	g.comprar_salon()
	g.salon.iniciar(g,"Zumba")
	g.salon.animar(0.35)
	e.entrar()
	e.cambiar_vista()
	e.actualizar(0.04)
	await foto("clase")
	e.salir()
