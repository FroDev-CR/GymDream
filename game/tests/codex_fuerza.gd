extends RefCounted
const C = preload("res://scripts/content.gd")

func run(t,g):
	g.reset_demo()
	g.skip_tutorial()
	g.toggle_build_mode()
	g.coins = 80000
	g.sim.level = 5
	g.expand_gym()
	g.expand_gym()
	g.expand_gym(true)
	var c = g._client("lucia")
	for k in C.MACHINE_KINDS:
		if k=="bike": continue
		var precios = []
		var satisfaccion = []
		var desgaste = []
		for modelo in C.MODELOS:
			var stats = C.machine_stats(k,modelo)
			precios.append(C.price(k,modelo))
			desgaste.append(g.machine_wear(stats.reliability))
			var prueba = {"preference":k,"machine_item":{"model":modelo,"condition":100},"profile":c.profile,"waited":0,"amenity_used":false,"mood":50}
			satisfaccion.append(g.sim.score_visit(prueba,true).score)
		t.check(precios[0]<precios[1] and precios[1]<precios[2] and desgaste[0]>desgaste[1] and desgaste[1]>desgaste[2] and satisfaccion[0]<satisfaccion[1] and satisfaccion[1]<satisfaccion[2],"Gamas de %s · precio %s · satisfacción %s"%[k,precios,satisfaccion])
	var i = 0
	for k in C.FUERZA:
		var entrada = g.ui.catalog_buttons.filter(func(b): return b.kind==k)[0]
		g.ui._cambiar_gama(entrada,2)
		var saldo = g.coins
		entrada.button.pressed.emit()
		var sitio = Vector2i(19,6)
		g._place(sitio)
		t.check(g.decorations.size()==1 and g.coins==saldo-C.price(k,"elite"),"Comprar desde la tarjeta de "+k)
		if g.decorations.is_empty(): return
		var pieza = g.decorations.back()
		var n = g.decor_nodes[pieza.uid]
		n.scale = Vector3.ONE
		g.select_item(pieza.uid)
		for giro in i%4: g.rotate_selected()
		g.aplicar_diseno("laguna")
		t.check(g.capacidad().maquinas==2 and not g._placement_allowed(sitio,"plant") and g.cosmetics.acabado(str(pieza.uid))=="laguna","Colisión, aforo y acabado de "+k)
		if i==0:
			g.guardar_seleccion()
			t.check(g.inventory[0].model=="elite" and g.inventory[0].estilo=="laguna","Conservar gama y acabado en depósito")
			g.iniciar_desde_inventario(0)
			g._place(sitio)
			pieza = g.decorations.back()
			n = g.decor_nodes[pieza.uid]
			n.scale = Vector3.ONE
		g.select_item(-1)
		g._save()
		var copia = load("res://main.tscn").instantiate()
		copia.save_path = g.save_path
		copia._load_save()
		t.check(copia.decorations.size()==1 and copia.decorations[0].get("model","")=="elite" and copia.decorations[0].price==C.price(k,"elite"),"Recarga "+k)
		copia.free()
		# Las citas normales llegan desde la agenda con el cardio de siempre.
		c.preference = "treadmill"
		var incluida = false
		for largo in [3,4,5,6]:
			g._prepare_routine(c,{"routine":largo})
			if k in c.routine: incluida = true
		t.check(incluida,"La agenda normal ofrece "+k)
		var cliente = g._client("lucia" if i%2==0 else "mateo")
		g._begin_client(cliente,{"id":cliente.id,"machine":k,"amenity":"drink","routine":1})
		t.check(cliente.routine==[k],"La visita incluye "+k)
		var cambio = false
		var inicial = Vector3.ZERO
		var entreno = false
		for j in 750:
			g._update_client(cliente,0.1)
			if cliente.stage=="training" and cliente.time>1.5:
				var actual = cliente.node.fist("L")
				if k in ["extension","femoral","prensa"]:
					actual = n.get_node("Carro").position if k=="prensa" else n.get_node("Rodillo").rotation
				if not entreno: inicial = actual
				if actual.distance_to(inicial)>0.09: cambio = true
				entreno = true
			if cliente.stage=="offsite": break
		t.check(entreno and cambio and cliente.stage=="offsite" and pieza.condition<100 and g.machine_users.get(g._machine_key(pieza),"")=="" and cliente.step_stats.size()==1 and cliente.step_stats[0].quality==C.machine_stats(k,"elite").quality,"Visita animada con desgaste y puntuación · %s · %s"%[k,cliente.stage])
		var lejos = n.global_transform.affine_inverse()
		var limites = Vector2(C.tile_size(k,0))*0.25
		var dentro = true
		for m in n.find_children("*","MeshInstance3D",true,false):
			if m.name=="Sombra": continue
			var forma = (lejos*m.global_transform)*m.get_aabb()
			if maxf(absf(forma.position.x),absf(forma.end.x))>limites.x+0.01 or maxf(absf(forma.position.z),absf(forma.end.z))>limites.y+0.01:
				print("LIMITE ", k, " ",m.name," ",forma)
				dentro = false
		t.check(dentro,"La estación completa respeta su huella · "+k)
		pieza.condition = 10
		c.preference = "treadmill"
		g._prepare_routine(c,{"routine":5})
		t.check(k not in c.routine,"La rutina evita equipos averiados · "+k)
		t.check(g._machines_of(k).is_empty() and g.capacidad().maquinas==1,"Al averiarse sale de las opciones · "+k)
		g.repair_machines()
		g.select_item(pieza.uid)
		saldo = g.coins
		g.sell_selected()
		t.check(g.decorations.is_empty() and g.coins==saldo+floori(C.price(k,"elite")*0.5),"Venta según la gama de "+k)
		i += 1
	g.reset_demo()
