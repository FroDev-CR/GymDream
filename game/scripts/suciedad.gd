extends RefCounted

# Las manchas del club en la escena: dónde aparecen, cómo se ven y desde qué
# punto se limpian. Las reglas (cuándo y cuánto pesan) están en limpieza.gd.

const Art = preload("res://scripts/art.gd")
const Room = preload("res://scripts/room.gd")
const Schedule = preload("res://scripts/schedule.gd")
const AGUA = Color(0.47,0.66,0.72,0.72)
const VOMITO = Color("a9ad52")
const MUGRE = Color(0.36,0.28,0.18,0.62)
const PISO = 0.066
# Lo que la caminadora inicial, que no es un objeto comprado, usa de número.
const CAMINADORA = -1

static var mugre_maquina: StandardMaterial3D

var game
var raiz: Node3D
# uid de la mancha -> nodo (las de máquina guardan la máquina manchada).
var nodos: Dictionary = {}

func _init(escena):
	game = escena
	raiz = Node3D.new()
	raiz.name = "Suciedad"
	game.add_child(raiz)

# --- Dónde ---

# Lugar libre para una mancha nueva, o {} si no hay ninguno.
func lugar(tipo: String, semilla: int) -> Dictionary:
	var dado = func(nombre): return Schedule.roll(game.sim.seed,"lugar:%s:%d" % [nombre,semilla])
	match tipo:
		"charco": return _piso(dado)
		"pared": return _pared(dado)
		"maquina": return _maquina(dado)
	return {}

func _piso(dado: Callable) -> Dictionary:
	var nivel = 1 if game.has_stairs() and dado.call("nivel")<0.3 else 0
	var grid: AStarGrid2D = game.navigation(nivel)
	var entrada = game._cell(game.ENTRANCE) if nivel==0 else game._landing(1)
	for intento in 12:
		var celda = Vector2i(floori(dado.call("x%d" % intento)*game.grid_size().x),floori(dado.call("y%d" % intento)*game.grid_size().y))
		if grid.is_point_solid(celda) or game._construction_reserved(celda) or _ocupada(celda,nivel): continue
		if celda!=entrada and grid.get_id_path(entrada,celda).is_empty(): continue
		var punto = game._point(celda)
		return {"x":punto.x,"y":PISO,"z":punto.z,"nivel":nivel}
	return {}

func _ocupada(celda: Vector2i, nivel: int) -> bool:
	return game.sim.limpieza.manchas.any(func(m): return m.tipo in ["charco","vomito"] and int(m.nivel)==nivel and game._cell(Vector3(m.x,0,m.z))==celda)

# Rozaduras a la altura de las rodillas, bajo letreros, reloj y ventana.
func _pared(dado: Callable) -> Dictionary:
	var alto = lerpf(0.34,0.72,dado.call("alto"))
	var largo = (game.grid_size().x-game.BASE_GRID.x)*0.5
	if dado.call("lado")<0.6: return {"x":lerpf(-0.6,3.6+largo,dado.call("a")),"y":alto,"z":Room.BACK_FACE+0.012,"nivel":0,"lado":"Norte"}
	return {"x":Room.LEFT_FACE+0.012,"y":alto,"z":lerpf(-0.4,2.3,dado.call("a")),"nivel":0,"lado":"Oeste"}

func _maquina(dado: Callable) -> Dictionary:
	var opciones = [CAMINADORA]
	for item in game.decorations:
		if str(item.kind) in game.Content.MACHINE_KINDS: opciones.append(int(item.uid))
	opciones = opciones.filter(func(uid): return not sucia(uid))
	if opciones.is_empty(): return {}
	var uid = int(opciones[mini(opciones.size()-1,floori(dado.call("cual")*opciones.size()))])
	var pos = _posicion_maquina(uid)
	return {"x":pos.x,"y":pos.y,"z":pos.z,"nivel":int(game._item_by_id(uid).get("level",0)),"item":uid}

func sucia(uid: int) -> bool:
	return game.sim.limpieza.manchas.any(func(m): return m.tipo=="maquina" and int(m.item)==uid)

func _objeto(uid: int) -> Dictionary:
	return game._treadmill_item() if uid==CAMINADORA else game._item_by_id(uid)

func _posicion_maquina(uid: int) -> Vector3:
	var item = _objeto(uid)
	return Vector3.ZERO if item.is_empty() else game._item_position(item)

# Desde dónde se limpia y hacia dónde mirar.
func puesto(mancha: Dictionary, c: Dictionary) -> Dictionary:
	var alto = game.floor_offset(int(mancha.nivel))
	var objetivo = Vector3(mancha.x,0.06,mancha.z)+alto
	if mancha.tipo=="maquina":
		var item = _objeto(int(mancha.item))
		return {"punto":game._access_point(item,c.node.position),"mira":game._item_position(item)}
	if mancha.tipo=="pared":
		var frente = Vector3(0,0,0.3) if str(mancha.lado)=="Norte" else Vector3(0.3,0,0)
		return {"punto":game._free_spot_near(c,objetivo+frente,true),"mira":objetivo}
	return {"punto":game._free_spot_near(c,objetivo,false),"mira":objetivo}

# Nadie la está usando, así que se puede limpiar.
func accesible(mancha: Dictionary) -> bool:
	if mancha.tipo!="maquina": return true
	var uid = int(mancha.item)
	return not (game._treadmill_in_use() if uid==CAMINADORA else game._item_in_use(game._item_by_id(uid)))

# --- Cómo se ven ---

# Pone en la escena las manchas que hay y saca las que ya no están.
func sincronizar():
	for mancha in game.sim.limpieza.manchas:
		if mancha.tipo=="maquina" and _objeto(int(mancha.item)).is_empty(): game.sim.limpieza.quitar(int(mancha.uid))
	var vivas = {}
	for mancha in game.sim.limpieza.manchas:
		var uid = int(mancha.uid)
		vivas[uid] = true
		if mancha.tipo=="maquina": _ensuciar_maquina(uid,int(mancha.item))
		elif not nodos.has(uid) or not is_instance_valid(nodos[uid]): nodos[uid] = _crear(mancha)
	for uid in nodos.keys():
		if vivas.has(uid): continue
		_sacar(uid)
	orientar()

func orientar():
	for mancha in game.sim.limpieza.manchas:
		var nodo = nodos.get(int(mancha.uid))
		if mancha.tipo=="maquina" or not is_instance_valid(nodo): continue
		var se_ve = int(mancha.nivel)==game.active_floor
		if mancha.tipo=="pared": se_ve = se_ve and (game.view_home.z>0 if str(mancha.lado)=="Norte" else game.view_home.x>0)
		nodo.visible = se_ve

func _sacar(uid: int):
	var nodo = nodos[uid]
	nodos.erase(uid)
	if not is_instance_valid(nodo): return
	if nodo.get_parent()!=raiz:
		_cubrir(nodo,null)
		return
	var desvanecer = nodo.create_tween()
	desvanecer.tween_property(nodo,"scale",Vector3.ONE*0.01,0.35)
	desvanecer.tween_callback(nodo.queue_free)

func _crear(mancha: Dictionary) -> Node3D:
	var nodo = Node3D.new()
	raiz.add_child(nodo)
	nodo.position = Vector3(mancha.x,mancha.y,mancha.z)+game.floor_offset(int(mancha.nivel))
	var semilla = int(mancha.uid)*7919+floori(float(mancha.x)*100.0)
	match str(mancha.tipo):
		"charco": _parche(nodo,0.3,semilla,AGUA)
		"vomito":
			_parche(nodo,0.27,semilla,VOMITO)
			for i in 5:
				var angulo = i*TAU*0.382+semilla
				Art.sphere(nodo,Vector3(cos(angulo)*0.05*(i+1)*0.7,0.008,sin(angulo)*0.05*(i+1)*0.7),Vector3(0.05,0.026,0.042),Art.material(Color("c9a04f") if i%2==0 else Color("8c9440")))
		"pared":
			_parche(nodo,0.19,semilla,MUGRE)
			_parche(nodo,0.1,semilla+3,MUGRE,Vector3(0.2,0,0.09))
			nodo.rotation = Vector3(PI/2,0,0) if str(mancha.lado)=="Norte" else Vector3(PI/2,PI/2,0)
	nodo.scale = Vector3.ONE*0.2
	nodo.create_tween().tween_property(nodo,"scale",Vector3.ONE,0.5).set_trans(Tween.TRANS_SINE)
	return nodo

# Charco de borde irregular, apenas sobre la superficie.
static func _parche(padre: Node3D, radio: float, semilla: int, color: Color, centro: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var rng = RandomNumberGenerator.new()
	rng.seed = semilla
	var fases = [rng.randf()*TAU,rng.randf()*TAU,rng.randf()*TAU]
	var herramienta = SurfaceTool.new()
	herramienta.begin(Mesh.PRIMITIVE_TRIANGLES)
	herramienta.set_normal(Vector3.UP)
	const LADOS = 36
	var borde = func(i: int) -> Vector3:
		var a = TAU*i/LADOS
		var r = radio*(1.0+0.16*sin(a*2.0+fases[0])+0.11*sin(a*3.0+fases[1])+0.05*sin(a*5.0+fases[2]))
		return Vector3(cos(a)*r,0,sin(a)*r*0.82)
	for i in LADOS:
		for punto in [Vector3.ZERO,borde.call(i),borde.call(i+1)]:
			herramienta.set_normal(Vector3.UP)
			herramienta.add_vertex(punto)
	var parche = MeshInstance3D.new()
	parche.mesh = herramienta.commit()
	var mat = StandardMaterial3D.new()
	Art.matte(mat)
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if color.a<1.0: mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	parche.material_override = mat
	parche.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parche.position = centro
	padre.add_child(parche)
	return parche

# Mugre translúcida sobre toda la máquina.
func _ensuciar_maquina(uid: int, item: int):
	var nodo = game.fixture_nodes.get("treadmill") if item==CAMINADORA else game.decor_nodes.get(item)
	if not is_instance_valid(nodo): return
	if nodos.get(uid)==nodo: return
	nodos[uid] = nodo
	_cubrir(nodo,_material_mugre())

static func _cubrir(nodo: Node3D, material: Material):
	for malla in nodo.find_children("*","MeshInstance3D",true,false): malla.material_overlay = material

static func _material_mugre() -> StandardMaterial3D:
	if mugre_maquina!=null: return mugre_maquina
	var ruido = FastNoiseLite.new()
	ruido.seed = 41
	ruido.frequency = 0.035
	ruido.fractal_octaves = 3
	const LADO = 128
	var imagen = Image.create(LADO,LADO,true,Image.FORMAT_RGBA8)
	for x in LADO:
		for y in LADO:
			var fuerza = smoothstep(-0.12,0.5,ruido.get_noise_2d(x,y))
			imagen.set_pixel(x,y,Color(0.42,0.34,0.22,fuerza*0.6))
	imagen.generate_mipmaps()
	mugre_maquina = StandardMaterial3D.new()
	Art.matte(mugre_maquina)
	mugre_maquina.albedo_texture = ImageTexture.create_from_image(imagen)
	mugre_maquina.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mugre_maquina.uv1_triplanar = true
	mugre_maquina.uv1_world_triplanar = true
	mugre_maquina.uv1_scale = Vector3.ONE*1.1
	return mugre_maquina

# Salpicadura que cae de la boca durante el mareo.
static func chorro(node: Node3D):
	if not node.is_inside_tree(): return
	var gotas = CPUParticles3D.new()
	var forma = SphereMesh.new()
	forma.radius = 0.022
	forma.height = 0.044
	forma.radial_segments = 6
	forma.rings = 3
	forma.material = Art.material(VOMITO)
	gotas.mesh = forma
	gotas.amount = 42
	gotas.lifetime = 0.55
	gotas.local_coords = true
	gotas.direction = Vector3(0,-0.35,1)
	gotas.spread = 9.0
	gotas.initial_velocity_min = 0.45
	gotas.initial_velocity_max = 0.8
	gotas.gravity = Vector3(0,-7.0,0)
	gotas.position = Vector3(0,1.06,0.42)
	node.add_child(gotas)
	var fin = node.create_tween()
	fin.tween_interval(1.5)
	fin.tween_callback(func(): gotas.emitting = false)
	fin.tween_interval(0.8)
	fin.tween_callback(gotas.queue_free)
