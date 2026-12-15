extends RefCounted

const Estilo = preload("res://scripts/estilo_entrenador.gd")
const SUELDO = 18
var contratado := false
var actor := {}
var pedido := ""
var demora := 0.0
var consulta := 0.0
var completadas := 0
var dia := -1

func persona():
	return Estilo.crear(Estilo.validar({"modelo":"casual","camisa":"eda736","piel":"aa6947","pelo":"302722"}))

func cargar(datos):
	if not actor.is_empty():
		actor.node.hide()
		actor.node.queue_free()
		actor.clear()
	contratado = datos.get("contratado",false)==true
	dia = int(datos.get("dia",-1))
	completadas = clampi(int(datos.get("completadas",0)),0,4)
	pedido = ""
	demora = 0

func guardar():
	return {"contratado":contratado,"dia":dia,"completadas":completadas}

func alternar(g):
	g.liquidar_sueldos()
	if not pedido.is_empty(): g._client(pedido).pedido_guia = false
	var datos = guardar()
	datos.contratado = not contratado
	cargar(datos)
	g._save()
	g.ui.refresh()
	g.ui.toast("Leo se suma al equipo · %d al día"%SUELDO if contratado else "Leo terminó su turno")

func situar(g):
	if actor.is_empty(): return
	var v = actor.node
	v.visible = g.floor_of(v.position)==g.active_floor or (g.active_floor!=2 and g._on_stairs(v.position))

func replantear(g):
	if actor.is_empty(): return
	var v = actor.node
	if not g._on_stairs(v.position) and not g.Transito.piso_libre(g,v.position):
		v.position = g.Transito.entrada(g,v,g._point(g._cell(g.ENTRANCE)))
	if pedido!="" and not dirigir(g,g._client(pedido)): pedido = ""

func dirigir(g,c):
	var pieza = g._treadmill_item() if c.machine_key=="treadmill" else c.machine_item
	if pieza.is_empty(): return false
	var destino = g._access_point(pieza,actor.node.position)
	if destino.x>90 or not g._route_client(actor,destino): return false
	pedido = c.id
	c.pedido_guia = true
	consulta = 0
	demora = 24
	return true

func actualizar(g,dt):
	if not contratado: return
	if dia!=g.sim.today():
		dia = g.sim.today()
		completadas = 0
	if actor.is_empty():
		var v = persona()
		g.add_child(v)
		v.position = g.Transito.entrada(g,v,g._point(g._cell(g.ENTRANCE))+Vector3(-1,0,-1))
		actor = {"node":v,"stage":"instructor","speed":1.45,"route":[],"route_index":0}
		situar(g)
	var e = g.entrenador
	var nodo = actor.node
	demora -= dt
	if pedido=="":
		if g.Transito.turno(g,actor,dt): return
		nodo.animate(dt,"idle")
		if demora>0: return
		demora = 0.35
		# Damos prioridad al jugador. Una consulta que nadie recoge se deriva.
		if e.activo and e.pedido!="" and e.pendiente<17 and not e.en_ruta:
			if dirigir(g,g._client(e.pedido)):
				e.pedido = ""
				return
		for c in g.clients:
			if not e.disponible(g,c) or (e.activo and e.pedido=="" and c.time<1.7): continue
			if dirigir(g,c): return
		return
	var cliente = g._client(pedido)
	if cliente.stage!="training" or demora<=0:
		if cliente.stage=="training": cliente.pedido_guia = false
		pedido = ""
		demora = 1
		return
	if not g._walk_route(actor,dt): return
	if consulta==0: nodo.play_gesture("talk")
	g._face(nodo,cliente.node.position,dt)
	nodo.animate(dt,"idle")
	consulta += dt
	if consulta<2.2: return
	cliente.mood_today = minf(100,cliente.mood_today+10)
	if completadas<4:
		completadas += 1
		g.sim.fame = minf(100,g.sim.fame+1)
	if nodo.visible: g.ui.visitor_says(pedido,"¡Gracias por corregirme, Leo!")
	pedido = ""
	demora = 2.0
	g._save()
