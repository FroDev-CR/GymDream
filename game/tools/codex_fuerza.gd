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
	g.toggle_build_mode()
	g.girar_vista(0,false)
	g.expand_gym()
	g.expand_gym(true)
	g.expand_gym(true)
	g.reset_view()
	if etapa=="video":
		await repeticiones()
		quit()
		return
	g.ui.open_category("machines")
	g.ui.toast_panel.hide()
	await create_timer(0.6).timeout
	await foto("maquinas")
	for i in [5,6,7,8]:
		g.ui._filter_machines(i)
		for entry in g.ui.catalog_buttons:
			if entry.kind in ["pectoral","sentadilla","rumano","militar"]: g.ui._cambiar_gama(entry,2)
			if entry.kind in ["polea","sumo","extension","plano"]: g.ui._cambiar_gama(entry,1)
		await create_timer(0.25).timeout
		await foto("categoria"+str(i))
	g.ui.close_drawer()
	g.ui.toast_panel.hide()
	var lista = g.Content.FUERZA.keys()
	var v = g.clients[0].node
	v.visible = true
	for i in lista.size():
		var k = lista[i]
		var puesto = Vector3(3,0.06,-4.5)
		var n = g.Estaciones.crear(g,puesto,k)
		v.position = puesto+g.Estaciones.puesto(k)
		v.rotation.y = g.Estaciones.frente(k)
		g.camera.position = g.view_home+puesto+Vector3.UP*0.48
		g.camera.size = 3.55
		for j in 2:
			v.animate(0.03,"dumbbells")
			g.Estaciones.animar(n,k,1.46+1.12*j,12.0,v)
			await foto(k+str(j))
		n.free()
	v.hide()
	g.camera.size = 10
	g.camera.position = g.view_home+Vector3(0.48,0,-4.85)
	for i in 8:
		var k = ["jalon","pectoral","triceps","sentadilla","peso_muerto","prensa","extension","militar"][i]
		var sitio = Vector3(-2.8+(i%4)*2.28,0.06,-6.0+floori(i/4.0)*2.83)
		var n = g.Estaciones.crear(g,sitio,k)
		var cliente = g.clients[i].node
		cliente.visible = true
		cliente.position = sitio+g.Estaciones.puesto(k)
		cliente.rotation.y = g.Estaciones.frente(k)
		cliente.animate(0.03,"dumbbells")
		g.Estaciones.animar(n,k,1.6+0.27*i,12,cliente)
	await foto("sala")
	g.queue_free()
	await process_frame
	quit()

func repeticiones():
	var g = gym
	g.ui.hide()
	var rotulo = CanvasLayer.new()
	root.add_child(rotulo)
	var tema = preload("res://scripts/ui_theme.gd")
	var fondo = Panel.new()
	rotulo.add_child(fondo)
	fondo.position = Vector2(24,22)
	fondo.size = Vector2(282,68)
	fondo.add_theme_stylebox_override("panel",tema.panel_style(tema.SURFACE,12))
	g.ui.label(fondo,"GYMDREAM   /   FUERZA",Vector2(16,8),14,tema.ACCENT)
	var titulo = g.ui.label(fondo,"",Vector2(16,27),22,tema.INK)
	var puesto = Vector3(2,0.06,-4.65)
	g.camera.size = 3.45
	g.camera.position = g.view_home+puesto+Vector3.UP*0.54
	var lista = g.Content.FUERZA.keys()
	for i in lista.size():
		var k = lista[i]
		var n = g.Estaciones.crear(g,puesto,k)
		var v = g.clients[i%6].node
		v.visible = true
		v.position = puesto+g.Estaciones.puesto(k)
		v.rotation.y = g.Estaciones.frente(k)
		titulo.text = g.Content.FUERZA[k].name
		g.ui.ajustar_linea(titulo,250,22)
		for j in 38:
			v.animate(0.05,"dumbbells")
			g.Estaciones.animar(n,k,1.45+j*2.275/38,12.0,v)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("res://../tmp/fuerza-video/%04d.jpg"%(i*38+j),0.94)
		v.hide()
		n.free()
