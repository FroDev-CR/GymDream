extends RefCounted

const Art = preload("res://scripts/art.gd")
const MUROS = ["partition","glass_wall"]
const TIPOS = ["bathroom","partition","glass_wall","door"]

static func crear(padre: Node3D, pos: Vector3, tipo: String) -> Node3D:
	var pieza = Node3D.new()
	padre.add_child(pieza)
	pieza.position = pos
	if tipo=="bathroom": _cabina(pieza)
	elif tipo=="door": _corredera(pieza)
	elif tipo in MUROS: _panel(pieza,tipo=="glass_wall")
	return pieza

# La puerta mira al +Z local igual que la escalera. El acceso queda una
# casilla más allá del borde, con independencia de la planta y el giro.
static func puerta(centro: Vector2i, giro: int) -> Vector2i:
	return centro+2*[Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT][posmod(giro,4)]

static func _cabina(n: Node3D):
	var yeso = Art.Acabados.superficie(Art.Acabados.ESTUCO,Color("f7ecdb"),Vector3.ONE)
	var roble = Art.Acabados.madera(Color("dbad80"),true)
	var verde = Art.Acabados.metal(Color("30786f"))
	var oscuro = Art.material(Color("254440"))
	var claro = Art.material(Color("fff1cd"))
	Art.box(n,Vector3(0,1.03,-0.035),Vector3(1.46,2.06,1.37),yeso,0.028)
	Art.box(n,Vector3(0,0.12,-0.035),Vector3(1.48,0.2,1.39),verde,0.015)
	Art.box(n,Vector3(0,2.075,-0.02),Vector3(1.49,0.09,1.43),roble,0.018)
	Art.box(n,Vector3(0,0.99,0.665),Vector3(1.0,1.98,0.07),oscuro,0.01)
	Art.box(n,Vector3(0,0.98,0.704),Vector3(0.93,1.91,0.035),verde,0.012)
	for i in 5:
		Art.box(n,Vector3(0,0.21+0.052*i,0.725),Vector3(0.59,0.029,0.015),oscuro,0.005)
	Art.box(n,Vector3(0.31,0.9,0.735),Vector3(0.18,0.037,0.026),claro,0.008)
	Art.box(n,Vector3(0,1.49,0.73),Vector3(0.52,0.31,0.025),oscuro,0.02)
	var wc = Label3D.new()
	wc.text = "WC"
	wc.font = preload("res://assets/fonts/Fredoka.ttf")
	wc.pixel_size = 0.003
	wc.font_size = 82
	wc.outline_size = 0
	wc.position = Vector3(0,1.49,0.747)
	wc.modulate = Color("fff4d6")
	n.add_child(wc)
	for lado in [-1,1]:
		for i in 6:
			Art.box(n,Vector3(lado*0.735,0.54,-0.55+0.2*i),Vector3(0.02,0.72,0.19),roble,0.006)
		Art.box(n,Vector3(lado*0.735,0.94,-0.03),Vector3(0.025,0.07,1.38),verde,0.006)

# Dos toques. El eje dominante define el giro y el segundo toque fija
# el largo. Un segundo toque en la misma casilla crea un módulo suelto.
static func tramo(origen: Vector2i, fin: Vector2i) -> Array[Vector2i]:
	var delta = fin-origen
	var paso = Vector2i(signi(delta.x),0) if absi(delta.x)>=absi(delta.y) else Vector2i(0,signi(delta.y))
	var celdas: Array[Vector2i] = []
	for i in maxi(absi(delta.x),absi(delta.y))+1: celdas.append(origen+paso*i)
	return celdas

# Normales planas y veta en coordenadas del mundo. Así la textura no
# empieza otra vez en el canto de cada panel ni se estira en la esquina.
static var cajas := {}
static var acabados := {}

static func _caja(m: MeshInstance3D, medida: Vector3):
	if not cajas.has(medida):
		var caja = BoxMesh.new()
		caja.size = medida
		cajas[medida] = caja
	m.mesh = cajas[medida]
	var material = m.material_override
	if material.uv1_triplanar and not material.uv1_world_triplanar:
		if not acabados.has(material):
			var copia = material.duplicate()
			copia.uv1_world_triplanar = true
			acabados[material] = copia
		m.material_override = acabados[material]

static func _panel(n: Node3D, ventana: bool):
	n.set_meta("ventana",ventana)
	var yeso = Art.Acabados.superficie(Art.Acabados.ESTUCO,Color("efe2c8"),Vector3.ONE/1.9)
	var veta = Art.Acabados.madera(Color("809f93"),true)
	var madera = Art.Acabados.madera(Color("dcb07c"))
	var zocalo = Art.material(Color("415f59"))
	Art.box(n,Vector3(0,0.31,0),Vector3(0.5,0.62,0.14),veta,0)
	Art.box(n,Vector3(0,0.052,0),Vector3(0.5,0.10,0.167),zocalo,0)
	Art.box(n,Vector3(0,0.63,0),Vector3(0.5,0.045,0.17),madera,0.002)
	Art.box(n,Vector3(0,2.25,0),Vector3(0.5,0.24,0.131),yeso,0)
	Art.box(n,Vector3(0,2.39,0),Vector3(0.5,0.05,0.16),madera,0.002)
	if ventana:
		var cristal = Art.material(Color("7dc3ca"))
		cristal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cristal.albedo_color.a = 0.35
		Art.box(n,Vector3(0,1.39,0),Vector3(0.48,1.47,0.018),cristal,0)
		for lado in [-1,1]:
			Art.box(n,Vector3(lado*0.239,1.39,0),Vector3(0.022,1.49,0.113),zocalo,0)
		for y in [0.68,1.83,2.11]:
			Art.box(n,Vector3(0,y,0),Vector3(0.5,0.044,0.115),zocalo,0)
	else:
		Art.box(n,Vector3(0,1.39,0),Vector3(0.5,1.49,0.131),yeso,0)

	for m in n.get_children():
		m.set_meta("medida",m.get_aabb().size)
		m.set_meta("centro",m.position)

# Cada capa dobla con su propio grosor. En una L se recorta la punta libre
# de la casilla central. En una T o una cruz el paño sigue de lado a lado.
static func unir(nodos: Dictionary, piezas: Array):
	var mapa = {}
	var laterales = {}
	for p in piezas:
		if p.kind=="door":
			var eje = Vector3i.RIGHT if p.turns%2==0 else Vector3i(0,1,0)
			for lado in [-1,1]: laterales[Vector3i(p.x,p.y,int(p.get("level",0)))+eje*lado] = p
		if p.kind in MUROS:
			mapa[Vector3i(p.x,p.y,int(p.get("level",0)))] = p
	for punto in mapa:
		var pieza = mapa[punto]
		var nodo = nodos.get(int(pieza.uid))
		if not is_instance_valid(nodo): continue
		var normal = [Vector3i(0,1,0),Vector3i.RIGHT,Vector3i(0,-1,0),Vector3i.LEFT][posmod(int(pieza.turns),4)]
		var eje = Vector3i(normal.y,-normal.x,0)
		var juntas = []
		for lado in [-1,1]:
			var clave = punto+normal*lado
			var vecina = mapa.get(clave,laterales.get(clave,{}))
			if not vecina.is_empty() and int(vecina.turns)%2!=int(pieza.turns)%2: juntas.append(lado)
		var izq = not juntas.is_empty() and not mapa.has(punto-eje) and not laterales.has(punto-eje)
		var der = not juntas.is_empty() and not mapa.has(punto+eje) and not laterales.has(punto+eje)
		if izq and der:
			izq = false
			der = false
		var firma = str([juntas,izq,der,nodo.get_meta("piel_actual","")])
		if nodo.get_meta("encuentro","")==firma: continue
		nodo.set_meta("encuentro",firma)
		_ajustar_union(nodo,juntas,izq,der)

static func _ajustar_union(n: Node3D, juntas: Array, izq: bool, der: bool):
	for lado in [-1,1]:
		var nombre = "UnionIzquierda" if lado<0 else "UnionDerecha"
		var viejo = n.get_node_or_null(nombre)
		if viejo: viejo.free()
		if lado in juntas:
			var raiz = Node3D.new()
			raiz.name = nombre
			n.add_child(raiz)
	for m in n.get_children():
		if not m.has_meta("medida"): continue
		var dim: Vector3 = m.get_meta("medida")
		var centro: Vector3 = m.get_meta("centro")
		var marco = n.get_meta("ventana") and centro.y>0.65 and centro.y<2.13
		var mitad = 0.058 if marco else dim.z*0.5
		var recorte = (0.25-mitad) if izq or der else 0.0
		m.position = centro
		if dim.x<0.1:
			if (centro.x<0 and izq) or (centro.x>0 and der): m.position.x -= signf(centro.x)*recorte
			continue
		m.position.x += (recorte if izq else -recorte)*0.5
		_caja(m,Vector3(dim.x-recorte,dim.y,dim.z))
		if marco: continue
		for lado in juntas:
			var raiz = n.get_node("UnionIzquierda" if lado<0 else "UnionDerecha")
			var pos = Vector3(0,centro.y,lado*(0.25+mitad)*0.5)
			var pieza = Art.box(raiz,pos,Vector3(dim.z,dim.y,0.25-mitad),m.material_override,0)
			_caja(pieza,Vector3(dim.z,dim.y,0.25-mitad))
			pieza.set_meta("fijo",true)
	for lado in juntas:
		if n.get_meta("ventana"):
			var raiz = n.get_node("UnionIzquierda" if lado<0 else "UnionDerecha")
			Art.box(raiz,Vector3(0,1.39,lado*0.154),Vector3(0.115,1.49,0.192),Art.material(Color("415f59")),0)

# Un módulo de paso en el centro y dos laterales reservados para las hojas.
static func accesos(celda: Vector2i, giro: int) -> Array[Vector2i]:
	var normal = Vector2i.DOWN if giro%2==0 else Vector2i.RIGHT
	return [celda-normal,celda+normal]

static func _corredera(n: Node3D):
	var roble = Art.Acabados.madera(Color("dcb07c"))
	var metal = Art.Acabados.metal(Color("335b56"))
	var yeso = Art.Acabados.superficie(Art.Acabados.ESTUCO,Color("efe2c8"),Vector3.ONE/1.9)
	var vidrio = Art.material(Color("8cd3cb"))
	vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidrio.albedo_color.a = 0.40
	_caja(Art.box(n,Vector3(0,2.25,0),Vector3(1.5,0.24,0.131),yeso,0),Vector3(1.5,0.24,0.131))
	_caja(Art.box(n,Vector3(0,2.39,0),Vector3(1.5,0.05,0.16),roble,0),Vector3(1.5,0.05,0.16))
	Art.box(n,Vector3(0,2.1,0),Vector3(1.5,0.11,0.18),metal,0.008)
	for lado in [-1,1]:
		Art.box(n,Vector3(0.72*lado,1.025,0),Vector3(0.06,2.05,0.15),roble,0.004)
		Art.box(n,Vector3(0.525*lado,1.025,-0.045),Vector3(0.33,2.05,0.025),vidrio,0)
		Art.box(n,Vector3(0.366*lado,1.025,-0.045),Vector3(0.037,2.05,0.055),metal,0.003)
		var hoja = Node3D.new()
		hoja.name = "Izquierda" if lado<0 else "Derecha"
		n.add_child(hoja)
		var x = lado*0.18
		Art.box(hoja,Vector3(x,1.025,0.02),Vector3(0.36,2.04,0.022),vidrio,0)
		Art.box(hoja,Vector3(0.014*lado,1.025,0.02),Vector3(0.028,2.04,0.06),metal,0.002)
		for y in [0.08,1.15,1.24]:
			Art.box(hoja,Vector3(x,y,0.02),Vector3(0.36,0.042,0.04),roble,0)
		Art.box(n,Vector3(0,2.10,lado*0.091),Vector3(0.14,0.033,0.008),Art.material(Color("83e4ba")),0)

static func abrir(n: Node3D, cerca: bool, dt: float):
	var izq = n.get_node("Izquierda")
	var desplazamiento = move_toward(-izq.position.x,0.35 if cerca else 0.0,dt*2.2)
	izq.position.x = -desplazamiento
	n.get_node("Derecha").position.x = desplazamiento
