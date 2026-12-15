extends "res://tools/codex_obras.gd"

func capturar():
	etapa = "cruces"
	abrir()
	var g = gym
	g.ui.inicio.campo.text = "GymDream"
	g.ui.inicio.confirmar()
	g.skip_tutorial()
	g.ui.root.hide()
	g.sim.day_clock = 35
	g.clima.forzado = "seco"
	g._update_sky()
	var foco = Vector3(-1.25,0.8,0.75)
	g.camera.position = g.view_home+foco
	g.camera.look_at(foco)
	g.camera.size = 3.65
	var a = g._client("sofia")
	var b = g._client("diego")
	for c in [a,b]:
		c.stage = "approaching"
		c.speed = 1
		c.machine_key = "test"
		c.node.show()
	a.node.position = Vector3(-2.75,0.06,0.75)
	b.node.position = Vector3(0.25,0.06,0.75)
	g._route_client(a,b.node.position)
	g._route_client(b,a.node.position)
	var fase = 0
	for frame in 540:
		for c in [a,b]: g._walk_route(c,1.0/60)
		if fase==0 and a.node.position.distance_to(b.node.position)<1.2:
			await foto("antes")
			fase += 1
		if fase==1 and absf(a.node.position.x-b.node.position.x)<0.02:
			await foto("ceder")
			fase += 1
		if fase==2 and a.node.position.x-b.node.position.x>1.65:
			await foto("despues")
			fase += 1
			break
	print("Capturas ",fase)
	g.queue_free()
	await process_frame
	await process_frame
	quit()
