extends RefCounted

func run(t,g):
	g.reset_demo()
	t.check(g.clima.pronostico(308,0.2)=="nieve" and g.clima.pronostico(0,0.2)=="lluvia" and g.clima.pronostico(0,0.7)=="seco","Nieve en diciembre y lluvia limitada a una franja del día")
	g.nombre_pendiente = false
	g.toggle_build_mode()
	g.choose_decor("bike","kora")
	g._place(Vector2i(10,9))
	g.toggle_build_mode()
	var bici = g.decorations.back()
	var taller = g.ui.taller
	var r = taller.reto
	bici.condition = 20
	g.estado_cinta = 20
	taller.actualizar()
	t.check(taller.marcas.size()==2 and not g._machine_exists("treadmill") and g.capacidad().maquinas==0,"Una alerta por avería y ninguna plaza de equipo no utilizable")
	g.coins = 0
	g.paused = false
	r.opciones(bici.uid)
	r._pagar()
	t.check(r.visible and g.paused and r.cobro.disabled and bici.condition==20,"Sin saldo se conserva la opción de jugar")
	r.cerrar()
	t.check(not g.paused and bici.condition==20,"Cancelar no repara ni cambia la pausa")
	g.coins = 450
	r.opciones(-1)
	r.cobro.pressed.emit()
	r._pagar()
	t.check(g.coins==306 and g.estado_cinta==100 and bici.condition==20 and g.capacidad().maquinas==1,"Pagar solo repara la caminadora de serie una vez")
	g.estado_cinta = 12
	g._save()
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.estado_cinta==12 and copia.decorations.back().condition==20,"Se guardan ambas averías")
	copia.free()
	var saldo = g.coins
	for tipo in g.Content.MACHINE_KINDS:
		bici.kind = tipo
		bici.condition = 19
		r.opciones(bici.uid)
		r.iniciar(tipo,r._premio)
		resolver(r)
		t.check(bici.condition==100 and g.coins==saldo and g.estado_cinta==12 and not r.visible,"Reparación gratuita independiente de "+tipo)
		r.cerrar()
	t.check(r.RETOS.size()==25,"Hay 19 reparaciones y seis retos de asistencia")
	for tipo in ["serie","guiar","respirar","tirar","postura","pedal"]:
		r.iniciar(tipo,r.cerrar)
		resolver(r)
		t.check(not r.visible,"Ayuda resuelta con los controles de "+tipo)
		r.cerrar()
	bici.kind = "bike"
	g.repair_machines()
	t.check(g.estado_cinta==100 and g.coins<saldo,"El mantenimiento general incluye la caminadora")
	g.reset_demo()
	_entrenador(t,g)

func resolver(r):
	var b = r.tablero
	for i in b.total:
		if not r.visible: break
		match b.modo:
			"giro","pin","angulo":
				for j in 260:
					if absf(angle_difference(b.fase,b.meta))<0.1: break
					b._process(0.02)
				b.pulsar(b.CENTRO)
			"pernos": b.pulsar(b.puntos[int(b.meta)])
			"ruta","limpiar": b.pulsar(b.puntos[i])
			"montar": b.pulsar(b.dedo); b.soltar(b.puntos[int(b.meta)])
			"pares":
				b.pulsar(b.puntos[b.patron.find(i)])
				b.pulsar(b.puntos[b.patron.rfind(i)])
			"eco": b._process(5); b.pulsar(b.puntos[b.patron[i]])
			"tension","aire":
				b._process(1.2)
				b.pulsar(b.CENTRO)
				for j in 120:
					b._process(0.02)
					if b.carga>=b.meta: break
				b.soltar(b.CENTRO)
			"cinta","equilibrio":
				b.pulsar(b.CENTRO)
				for j in 80:
					b.arrastrar(Vector2(b.fase,91))
					b._process(0.02)
					if b.paso>i: break
			"captura":
				for j in 24:
					b.pulsar(Vector2(b.meta if b.seleccion==1 else (380 if b.meta<210 else 40),145))
					b._process(1.8)
					if b.paso>i: break

func _entrenador(t,g):
	g.nombre_pendiente = false
	g.sim.level = 1
	var e = g.entrenador
	g.ui.refresh()
	t.check(not e.acceso.disabled and e.acceso.visible,"Entrenador habilitado desde el nivel inicial")
	g.coins = 4500
	t.check(g.Upper.PRICE==2000 and g.Content.price("bike","kora")==162 and g.Content.price("treadmill")==486,"Tarifas del piso y del equipo inicial")
	g.toggle_build_mode()
	g.build_upper_floor()
	g._place(g.ghost_cell)
	g.toggle_build_mode()
	g.paused = true
	var camara = g.camera.position
	_pulsar(e.acceso,e)
	t.check(e.editando() and not e.activo and g.paused,"Al entrar por primera vez se elige el personaje")
	var editor = e.editor
	_pulsar(editor.cerrar,e)
	t.check(not e.activo and not e.editando() and e.estilo.is_empty() and g.paused,"Cancelar la primera elección conserva la pausa y la gestión")
	_pulsar(e.acceso,e)
	for modelo in editor.MODELOS:
		t.check(editor.personaje.model==modelo and editor.personaje.skeleton!=null,"Vista previa del modelo "+modelo)
		_pulsar(editor.siguiente,e)
	_pulsar(editor.tonos.camisa[2],e)
	_pulsar(editor.tonos.pelo[3],e)
	_pulsar(editor.confirmar,e)
	t.check(e.guia_3d.model=="woman-a" and e.guia_3d.shirt_color==Color(editor.TONOS.camisa[2]) and e.guia_3d.hair_color==Color(editor.TONOS.pelo[3]),"El entrenador usa el modelo y los tonos elegidos")
	t.check(e.activo and e.foco.current and not g.paused and not g.ui.root.visible,"Entrenador entra al gimnasio en perspectiva")
	e.cambiar_vista()
	t.check(e.primera and not e.guia_3d.visible,"La primera persona oculta el cuerpo")
	e.cambiar_vista()
	t.check(not e._libre(g._fixture_position("treadmill")) and not e._libre(Vector3(20,0,20)),"Colisiones con equipos y perímetro")
	t.check(g.Transito.choca(Vector3.ZERO,Vector3.RIGHT,Vector3.RIGHT*0.5) and not g.Transito.choca(Vector3.ZERO,Vector3.RIGHT,Vector3.UP*3),"No se puede atravesar a otro caminante en la misma planta")
	var inicio = e.guia_3d.position
	e.azimut = 0.0
	e.vector = Vector2.DOWN
	e.caminar(e.vector,0.05)
	t.check(inicio.distance_to(e.guia_3d.position)>0.18,"El extremo superior de la palanca activa la carrera")
	e.vector = Vector2.ZERO
	e.guia_3d.position = inicio
	e.cambiar_planta()
	for i in 500:
		e.actualizar(0.04)
		if not e.en_ruta: break
	t.check(g.active_floor==1 and not e.en_ruta and e._libre(e.guia_3d.position),"El entrenador sube por las escaleras sin quedar en el hueco")
	var c = g._client("sofia")
	g._begin_client(c,{"id":"sofia","machine":"treadmill","amenity":"drink"})
	c.preference = "treadmill"
	c.machine_key = "treadmill"
	c.stage = "training"
	c.node.position = g._machine_workout(c)
	g.machine_users.treadmill = c.id
	e.revisar = 0
	e.actualizar(0.02)
	e.ayudar()
	t.check(e.pedido==c.id and not g.ui.taller.reto.visible,"La petición llega desde otra planta y no se resuelve a distancia")
	e.acercarse()
	for i in 500:
		g._update_client(c,0.04)
		e.actualizar(0.04)
		if not e.en_ruta: break
	t.check(e.cerca(c) and c.stage=="training" and g.active_floor==0,"Se puede acudir al cliente por las escaleras")
	var previo = e.estilo.duplicate()
	var pos = e.guia_3d.position
	_pulsar(e.vestir,e)
	_pulsar(editor.siguiente,e)
	_pulsar(editor.cerrar,e)
	t.check(e.estilo==previo and e.pedido==c.id and not g.paused,"Cancelar Mi estilo mantiene el personaje y el pedido")
	_pulsar(e.vestir,e)
	_pulsar(editor.siguiente,e)
	_pulsar(editor.confirmar,e)
	t.check(e.guia_3d.model=="casual" and e.guia_3d.position==pos and e.actor.node==e.guia_3d and e.pedido==c.id,"Editar el modelo conserva el personaje en su sitio y la consulta")
	var fama = g.sim.fame
	_pulsar(e.ayuda,e)
	t.check(g.ui.taller.reto.visible and g.paused,"Una pulsación mantenida entre cuadros abre el reto Ayudar")
	g.ui.taller.reto.cerrar()
	t.check(fama==g.sim.fame and not g.paused and e.pedido==c.id,"Cancelar la ayuda conserva el turno sin sumar fama")
	_pulsar(e.ayuda,e)
	t.check(g.ui.taller.reto.visible,"Ayudar vuelve a abrir el reto después de cancelar")
	if g.ui.taller.reto.visible: resolver(g.ui.taller.reto)
	t.check(g.sim.fame==fama+1 and c.id in e.atendidos and not g.paused,"Una ayuda da fama una sola vez")
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(c.id in copia.entrenador.atendidos and copia.sim.fame==g.sim.fame,"Las ayudas del día persisten con la fama")
	t.check(copia.entrenador.estilo==e.estilo,"El estilo se conserva al recargar")
	copia.sim.week_day += 1
	copia.entrenador.leer(copia,e.guardar())
	t.check(copia.entrenador.estilo==e.estilo and copia.entrenador.atendidos.is_empty(),"Al cambiar de día se conserva la apariencia y se renuevan las ayudas")
	copia.entrenador.leer(copia,{"estilo":{"modelo":"invalido"}})
	t.check(copia.entrenador.estilo.is_empty(),"No se cargan modelos externos al catálogo")
	copia.free()
	e.salir()
	t.check(g.paused and g.camera.current and g.ui.root.visible and g.camera.position.is_equal_approx(camara),"Volver a gestión restaura vista y pausa")
	e.entrar()
	t.check(e.activo and not e.editando() and e.guia_3d.model=="casual","En la siguiente entrada no vuelve a pedir el personaje")
	e.atendidos.clear()
	e.efimero = 0
	e.revisar = 0
	c.pedido_guia = false
	c.time = 0
	e.actualizar(0.02)
	e.pendiente = 0.01
	e.actualizar(0.02)
	t.check(c.sin_ayuda and e.pedido=="","Una petición ignorada afecta la visita")
	e.salir()
	c.pedido_guia = false
	var sueldo = g.sueldo_diario()
	g.tecnico.alternar(g)
	t.check(g.sueldo_diario()==sueldo+18 and g.gastos_mensuales().any(func(f): return f.nombre=="Entrenador · Leo"),"Personal suma al entrenador a la nómina")
	for i in 500:
		g.tecnico.actualizar(g,0.04)
		g._update_client(c,0.04)
		if g.tecnico.completadas>0: break
	t.check(g.tecnico.completadas==1 and g.tecnico.pedido=="","Leo camina hasta la consulta y la atiende sin intervención")
	var recarga = load("res://main.tscn").instantiate()
	recarga.save_path = g.save_path
	recarga._load_save()
	t.check(recarga.tecnico.contratado and recarga.tecnico.completadas==1,"Se conservan el contrato y las ayudas automáticas")
	recarga.free()
	g.reset_demo()
	t.check(not g.tecnico.contratado,"Una partida nueva no hereda el contrato")
	t.check(e.estilo.is_empty(),"Una partida nueva permite elegir otro personaje")

# El botón se presiona en un cuadro y se suelta varios cuadros después.
func _pulsar(boton: Button,e):
	var viewport = boton.get_viewport()
	var punto = boton.get_global_rect().get_center()
	var mover = InputEventMouseMotion.new()
	mover.position = punto
	viewport.push_input(mover,true)
	for abajo in [true,false]:
		var ev = InputEventMouseButton.new()
		ev.position = punto
		ev.global_position = punto
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if abajo else 0
		ev.pressed = abajo
		viewport.push_input(ev,true)
		if abajo:
			for i in 5: e.actualizar(0.02)
