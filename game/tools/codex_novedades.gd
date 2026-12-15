extends "res://tools/codex_obras.gd"

func capturar():
	etapa = "novedades"
	abrir()
	var g = gym
	g.ui.inicio.campo.text = "GymDream"
	g.ui.inicio.confirmar()
	g.skip_tutorial()
	g.ui.toast_panel.hide()
	for datos in [["tarde",69,"seco"],["noche",92,"seco"],["lluvia",38,"lluvia"],["nieve",65,"nieve"]]:
		g.sim.day_clock = datos[1]
		g.clima.forzado = datos[2]
		g._update_sky()
		g.wall_clock.text = g.Content.clock(g.sim.day_clock)
		g.ui.refresh()
		await foto(datos[0])
	g.clima.forzado = "seco"
	g.sim.day_clock = 25
	g._update_sky()
	g.ui.open_category("staff")
	var lista = g.ui.secciones.staff.lista
	await process_frame
	lista.get_parent().scroll_vertical = 1500
	await foto("staff")
	g.ui.close_drawer()
	for tipo in ["bike","treadmill","extension","press","rower","dumbbells","polea"]:
		g.inventory.append({"kind":tipo,"model":"kora","count":2,"condition":87,"source":"Inventario"})
	g.ui.open_drawer()
	g.ui._tab("inventory")
	await foto("inventario")
	g.ui.close_drawer()
	if g.build_mode: g.toggle_build_mode()
	g.estado_cinta = 10
	var r = g.ui.taller.reto
	r.opciones(-1)
	await foto("taller")
	r.cerrar()
	for id in r.RETOS:
		r.iniciar(id,r.cerrar)
		await foto("reto-"+id)
		r.cerrar()
	g.queue_free()
	await process_frame
	quit()
