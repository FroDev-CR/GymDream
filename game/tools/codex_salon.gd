extends "res://tools/codex_obras.gd"

func capturar():
	etapa = "salon"
	abrir()
	var g = gym
	g.ui.inicio.campo.text = "GymDream"
	g.ui.inicio.confirmar()
	g.skip_tutorial()
	g.coins = 8000
	g.sim.level = 15
	g.sim.reputation = 90
	g.sim.fame = 60
	g.sim.day_clock = 30
	g.paused = false
	g.toggle_build_mode()
	g.build_upper_floor()
	g._place(g.ghost_cell)
	g.ui.open_category("expansiones")
	g.ui.toast_panel.hide()
	g.ui.refresh()
	await create_timer(0.62).timeout
	await foto("compra")
	g.ui.storey_buy.pressed.emit()
	g.ui.toast_panel.hide()
	await foto("inicio")
	for i in 2:
		g.ui.opciones[i].pressed.emit()
		g.sim.day_clock += 2.7
		g.ui.refresh()
		for j in 50: g.salon.animar(0.03)
		g.camera.size = 8.6
		await foto(g.salon.clase)
		g.camera.size = 5.8
		await foto(g.salon.clase+"-cerca")
		g.sim.day_clock += 4
		g.salon.avanzar(g)
		g.ui.toast_panel.hide()
		g.ui.refresh()
		if i==0: await foto("cierre")
		g.sim.week_day += 1
		g.ui.refresh()
	g.zoom(10)
	await foto("edificio")
	g.switch_floor(0)
	g.coins = 40000
	g.toggle_build_mode()
	for i in 6:
		g.expand_gym()
		g.expand_gym(true)
	g.switch_floor(2)
	g.ui.toast_panel.hide()
	g.salon.iniciar(g,"Zumba")
	for i in 16: g.salon.animar(0.03)
	g.reset_view()
	await create_timer(1.3).timeout
	await foto("ampliado")
	g.queue_free()
	await process_frame
	await process_frame
	quit()
