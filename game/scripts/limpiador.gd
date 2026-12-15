extends RefCounted

# Una persona del servicio de limpieza trabajando en el club: entra, va de
# mancha en mancha y, cuando todo está limpio, sigue trapeando por el salón.
# Al vencer su contrato camina a la salida. Usa los caminos de los clientes.

const Visitor = preload("res://scripts/visitor.gd")
const Trapeador = preload("res://scripts/trapeador.gd")
const Limpieza = preload("res://scripts/limpieza.gd")
const Schedule = preload("res://scripts/schedule.gd")
const UNIFORME = Color("6fa8c9")
const ASPECTO = {
	"nelly":{"mujer":true,"piel":"c68863","pelo":"4a3426"},
	"bruno":{"mujer":false,"piel":"8f5f43","pelo":"1f1b1a"},
	"alma":{"mujer":true,"piel":"dda982","pelo":"a8743f"},
	"rapida":{"mujer":false,"piel":"dda982","pelo":"7a4b2c"},
	"profunda":{"mujer":false,"piel":"a8714e","pelo":"2f2622"}
}
const ALTO_PARED = 0.75
const SEGUNDOS_RONDA = 6.0
const INTENTOS = 3

var game
var id = ""
var datos: Dictionary
# Ficha con los campos que usan las rutas de gym_clients.gd.
var c: Dictionary
var fase = "buscar"
var tiempo = 0.0
var uid = -1
var mira = Vector3.ZERO
var pasadas = 0
var fallos = 0
var rondas = 0
var trapeador: Node3D

# El cuerpo de cada persona, también para su retrato en el catálogo.
static func persona(servicio_id: String) -> Node3D:
	var aspecto: Dictionary = ASPECTO.get(servicio_id,ASPECTO.nelly)
	var node = Visitor.new()
	node.apply_look({"model":"woman-a" if aspecto.mujer else "casual","build":1.0,"hair_color":Color(aspecto.pelo),"shoe_color":Color("f2efe6")})
	node.skin_color = Color(aspecto.piel)
	node.shirt_color = UNIFORME
	node.pants_color = Color("4d5f78")
	return node

func _init(escena, servicio_id: String):
	game = escena
	id = servicio_id
	datos = Limpieza.servicio(id)
	var node = persona(id)
	game.add_child(node)
	node.position = game.Transito.entrada(game,node,Vector3(0.5,0.06,2.25))
	c = {"id":"limpieza:"+id,"node":node,"route":[],"route_index":0,"route_start":node.position,"speed":lerpf(0.8,1.2,float(datos.rapidez)/100.0),"spot_cell":game.NO_CELL,"stage":"approaching"}
	_herramientas(node)

func _herramientas(node: Node3D):
	trapeador = Trapeador.new()
	node.add_child(trapeador)

func retirar():
	if is_instance_valid(c.node): c.node.queue_free()

func despedir():
	if fase=="salir": return
	uid = -1
	_ir(Vector3(0.5,0,2.25),"salir")

# La obra cambió los caminos: se vuelve a pensar a dónde ir.
func replantear():
	if fase!="salir": _pasar("buscar")

func _pasar(nueva: String):
	fase = nueva
	tiempo = 0.0

func _ir(punto: Vector3, despues: String) -> bool:
	if punto.x>=game.FAR.x or not game._route_client(c,punto): return false
	fase = despues
	tiempo = 0.0
	return true

# Avanza; devuelve false cuando ya salió del club.
func actualizar(dt: float) -> bool:
	tiempo += dt
	var node: Node3D = c.node
	match fase:
		"buscar": _buscar()
		"ir","ronda_ir":
			if game._walk_route(c,dt): _pasar("limpiar" if fase=="ir" else "ronda")
		"limpiar": _limpiar(dt)
		"ronda":
			_trabajar(dt,"mop")
			if tiempo>SEGUNDOS_RONDA: _pasar("pausa")
		"pausa":
			node.animate(dt,"idle")
			if tiempo>Limpieza.segundos_de_pausa(float(datos.rapidez)) or (tiempo>2.0 and _urgente()): _pasar("buscar")
		"salir":
			if game._walk_route(c,dt): return false
	_sostener(dt)
	return true

# Un vómito no espera a que termine el descanso.
func _urgente() -> bool:
	return game.sim.limpieza.manchas.any(func(m): return m.tipo=="vomito") and not game.mancha_tomada_tipo("vomito",self)

func _buscar():
	uid = -1
	var candidatas = game.sim.limpieza.manchas.filter(func(m): return not game.mancha_tomada(int(m.uid),self) and game.suciedad.accesible(m) and (int(m.nivel)==0 or game.has_stairs()))
	candidatas.sort_custom(func(a,b): return _orden(a)<_orden(b))
	for mancha in candidatas:
		var puesto: Dictionary = game.suciedad.puesto(mancha,c)
		mira = puesto.mira
		if not _ir(puesto.punto,"ir"): continue
		uid = int(mancha.uid)
		fallos = 0
		return
	_ronda()

# Lo más feo primero; a igual peso, lo más cerca.
func _orden(mancha: Dictionary) -> float:
	var punto = Vector3(mancha.x,0,mancha.z)+game.floor_offset(int(mancha.nivel))
	return -float(Limpieza.PESO[mancha.tipo])*2.0+c.node.position.distance_to(punto)

func _ronda():
	rondas += 1
	var origen = game._point(Vector2i(floori(Schedule.roll(game.sim.seed,"rx:%s:%d" % [id,rondas])*game.grid_size().x),floori(Schedule.roll(game.sim.seed,"ry:%s:%d" % [id,rondas])*game.grid_size().y)))
	var punto = game._free_spot_near(c,origen,true)
	mira = punto+Vector3(0.5,0,0.5)
	if _ir(punto,"ronda_ir"):
		fallos = 0
		return
	fallos += 1
	_pasar("pausa")
	# Quedó encerrado por una obra: vuelve a la entrada.
	if fallos<INTENTOS: return
	fallos = 0
	c.node.position = game.Transito.entrada(game,c.node,Vector3(0.5,0.06,2.25))

func _limpiar(dt: float):
	var mancha: Dictionary = game.sim.limpieza.mancha(uid)
	if mancha.is_empty():
		_pasar("pausa")
		return
	game._face(c.node,mira,dt)
	_trabajar(dt,"mop" if mancha.tipo in ["charco","vomito"] else "wipe")
	if tiempo<Limpieza.segundos_por_mancha(float(datos.rapidez)): return
	pasadas += 1
	if game.sim.limpieza.queda_limpia(game.sim.seed,uid,pasadas,float(datos.detalle)): game.mancha_limpia(uid)
	uid = -1
	_pasar("pausa")

func _trabajar(dt: float, gesto: String):
	if c.node.gesture!=gesto: c.node.play_gesture(gesto)
	c.node.animate(dt,"idle")

func _sostener(dt: float):
	var node: Node3D = c.node
	trapeador.visible = node.visible
	if not node.visible or node.skeleton==null: return
	var accion = node.gesture if node.gesture in ["mop","wipe"] else ("walk" if fase in ["ir","ronda_ir","salir"] else "idle")
	trapeador.sostener(node,accion,node.gesture_time,dt)
