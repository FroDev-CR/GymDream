extends RefCounted

func run(t,g):
	g.reset_demo()
	_junto_a_cinta(t,g)
	var mapa = g.navigation(0)
	var original = []
	for y in 12:
		for x in 16:
			var celda = Vector2i(x,y)
			if mapa.is_point_solid(celda): original.append(celda)
	for tipo in ["frente","pasillo","esquina"]:
		mapa.fill_solid_region(mapa.region,true)
		var tramo = Rect2i(2,6,11,1) if tipo=="pasillo" else Rect2i(2,4,11,5)
		mapa.fill_solid_region(tramo,false)
		if tipo=="pasillo": mapa.set_point_solid(Vector2i(9,5),false)
		if tipo=="esquina": mapa.fill_solid_region(Rect2i(5,4,5,2),true)
		for fps in [15,60]:
			for invertir in [false,true]:
				_intercambio(t,g,tipo,fps,invertir)
	mapa.fill_solid_region(mapa.region,false)
	for celda in original: mapa.set_point_solid(celda,true)
	g.reset_demo()

func _intercambio(t,g,tipo,fps,invertir):
	var a = g._client("sofia")
	var b = g._client("diego")
	var p = g._point(Vector2i(3,6))
	var q = g._point(Vector2i(11,6))
	a.node.position = p
	b.node.position = q
	a.node.rotation.y = PI/2
	b.node.rotation.y = -PI/2
	var orden = [b,a] if invertir else [a,b]
	for c in orden:
		c.stage = "approaching"
		c.machine_key = "test"
		c.speed = 1
		g._route_client(c,q if c.id==a.id else p)
	var minimo = INF
	var legal = true
	var dt = 1.0/fps
	for frame in 13*fps:
		for c in orden:
			g._walk_route(c,dt)
			minimo = minf(minimo,a.node.position.distance_to(b.node.position))
			if not g.Transito.piso_libre(g,c.node.position,0.001): legal = false
		if a.route_index>=a.route.size() and b.route_index>=b.route.size(): break
	var llegaron = a.node.position.distance_to(q)<0.07 and b.node.position.distance_to(p)<0.07
	if not llegaron: print("Atasco ",tipo," ",a.node.position," ",b.node.position," min ",minimo)
	t.check(llegaron and legal and minimo>=g.Transito.SEPARACION-0.001,"Cruce sin bloqueo ni solapamiento · %s · %d FPS · %s primero"%[tipo,fps,orden[0].id])
	for c in orden: c.stage = "offsite"

func _junto_a_cinta(t,g):
	var a = g._client("sofia")
	var b = g._client("diego")
	for c in [a,b]:
		c.stage = "approaching"
		c.speed = 1
		c.machine_key = "test"
	var ini = Vector3(-2.75,0.06,0.75)
	var fin = Vector3(0.25,0.06,0.75)
	a.node.position = ini
	b.node.position = fin
	g._route_client(a,fin)
	g._route_client(b,ini)
	var minimo = INF
	var cedio = false
	for frame in 540:
		for c in [a,b]:
			g._walk_route(c,1.0/60)
			cedio = cedio or c.has("ceder")
			minimo = minf(minimo,a.node.position.distance_to(b.node.position))
	t.check(cedio and minimo>=g.Transito.SEPARACION-0.001 and a.node.position.distance_to(fin)<0.07 and b.node.position.distance_to(ini)<0.07,"Los dos pasan frente a la caminadora y llegan a los extremos opuestos")
	for c in [a,b]: c.stage = "offsite"
