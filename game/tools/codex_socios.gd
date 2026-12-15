extends "res://tools/codex_obras.gd"

func capturar():
	etapa = OS.get_cmdline_user_args()[0]
	abrir()
	var g = gym
	g.ui.inicio.campo.text = "GymDream"
	g.ui.inicio.confirmar()
	g.skip_tutorial()
	g.sim.level = 5
	g.coins = 40000
	if etapa.begins_with("cuota"):
		g.sim.level = 1
		g.coins = 2000
		g.ui.refresh()
		if etapa=="cuota-alta": g.set_membership_fee(300)
		g.ui.abrir_ventana(g.ui.gestion.ventana)
		g.ui.gestion.actualizar()
		g.ui.toast_panel.hide()
		await foto("gestion")
		quit()
		return
	if etapa=="socios":
		g.sim.seed = 741
		for id in ["nico","abril","saul","irene","mara","oscar"]:
			var c = g._client(id)
			var turno = g.sim.Schedule._member_entry(g.sim.seed,"prueba",id,g.sim.personality_of(id),c.mood,"prueba")
			g._begin_client(c,turno)
			for i in 1400:
				g._update_client(c,0.1)
				if c.stage=="offsite": break
			print(id," ",c.stage," ",c.routine," ",g.sim.last_visit.review," ",g.sim.last_visit.score)
			g.day_clock += 1
		g.ui.refresh()
		g.ui.open_history()
		await create_timer(2.0).timeout
		g.ui.toast_panel.hide()
		await foto("opiniones")
		quit()
		return
	g.toggle_build_mode()
	g.ui.open_category("machines")
	g.ui.toast_panel.hide()
	await create_timer(0.4).timeout
	if etapa!="antes":
		var ficha = g.ui.catalog_buttons.filter(func(e): return e.kind=="bike")[0]
		g.ui._cambiar_gama(ficha,2)
		await create_timer(0.3).timeout
	if etapa!="niveles": await foto("gamas")
	g.ui.close_drawer()
	g.toggle_build_mode()
	g.laboratorio.acceso = preload("res://tests/codex_dios.gd").PermisoPrueba.new()
	g.ui.pruebas.actualizar()
	g.ui.pruebas.abrir()
	g.ui.pruebas.selector_nivel.item_selected.emit(29)
	await foto("nivel30")
	quit()
