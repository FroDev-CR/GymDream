extends "res://tools/codex_obras.gd"

func capturar():
	etapa = "apertura"
	abrir()
	var g = gym
	g.ui.inicio.campo.text = "GymDream"
	g.ui.inicio.abrir()
	await foto("inicio")
	g.ui.inicio.confirmar()
	g.skip_tutorial()
	g.sim.seed = 87
	g.sim.build_day_schedule()
	g.sim.skip_past_appointments()
	g.sim.fame_trend = 1
	g.ui.refresh()
	g.ui.toast_panel.hide()
	g.ui.open_settings()
	await foto("ajustes")
	g.ui.abrir_ventana(g.ui.jugador.perfil)
	await foto("perfil")
	g.ui.business.toggle()
	await foto("cobros")
	g.ui.business.close()
	g.sim.week_number = 3
	g.sim.week_day = 2
	g.sim.day_clock = 85
	g.sim.next_appointment = g.sim.day_schedule.size()
	g.sim.visits = 7
	g.sim.reputation = 55
	g.sim.goals = g.sim.Goals.pick(87,3,1)
	g.sim.goals[0].progress = 7
	g.sim.goals[2].progress = 55
	g.ui.week_panel.toggle()
	g.ui.refresh()
	await foto("semana")
	g.ui.week_panel.alternar.pressed.emit()
	await foto("desbloqueos")
	g.ui.week_panel.hide()
	g.ui.abrir_ventana(g.ui.gestion.ventana)
	await foto("gestion")
	g.ui.cerrar_ventanas()
	g._announce_level(2)
	g.ui.refresh()
	await create_timer(0.85).timeout
	await foto("nivel")
	g.record_comment("sofia","64/100 · Separaría las pesas de la zona de cardio.")
	g.ui.open_history()
	await create_timer(3.6).timeout
	await foto("opiniones")
	g.ui.history.hide()
	g.toggle_build_mode()
	g.ui.open_category("machines")
	await foto("catalogo")
	g.ui.close_drawer()
	g.select_fixture("bench")
	g.ui.piece_controls.tienda.abrir(g.ui)
	await foto("acabados")
	g.ui.piece_controls.tienda.panel.hide()
	g.toggle_build_mode()
	g.ui.toast_panel.hide()
	var c = g._client("sofia")
	c.node.position = Vector3(0,0.06,1)
	c.node.visible = true
	c.activity_face = c.node.position+Vector3(1,0,1)
	c.preference = "stretch"
	c.glancing = false
	c.time = 0
	g.camera.position = g.view_home+c.node.position+Vector3.UP*0.94
	g.camera.size = 4.3
	for i in 110:
		c.time += 0.05
		g._activity_frame(c,0.05)
		if i in [29,69]:
			await foto("estirar-%d"%i)
	g.queue_free()
	await process_frame
	await process_frame
	quit()
