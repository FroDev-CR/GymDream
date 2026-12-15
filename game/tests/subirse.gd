extends RefCounted

# Subirse y bajarse de las máquinas sin atravesarlas ni caminar de espaldas,
# también con varias pegadas y contra la pared, desde cualquier lado.

const PASO = 1.0/60.0

func run(t, g):
	g.reset_demo()
	var peor = {}
	for caso in _casos(): _caso(t,g,caso,peor)
	t.check(peor.recorridos>=40,"Se recorren todas las llegadas posibles (%d)" % peor.recorridos)
	t.check(peor.atraviesa==0,"Nadie atraviesa la máquina al subirse o bajarse (%d cuadros) %s" % [peor.atraviesa,peor.get("donde","")])
	t.check(peor.espalda==0,"Nadie camina de espaldas al subirse o bajarse (%d cuadros) %s" % [peor.espalda,peor.get("quien","")])
	t.check(peor.salto<0.035,"Nadie salta de un sitio a otro (máximo %.3f m por cuadro) %s" % [peor.salto,peor.get("saltador","")])
	t.check(peor.atascados==0,"Todos terminan de subirse y de bajarse %s" % peor.get("atascado",""))
	g.reset_demo()

# Tres máquinas pegadas; `giro` las pone mirando a cada lado.
func _casos() -> Array:
	var lista = []
	for tipo in ["rower","bike","treadmill","press"]:
		for giro in 4: lista.append([tipo,giro])
	return lista

func _caso(t, g, caso: Array, peor: Dictionary):
	for clave in ["atraviesa","espalda","atascados","recorridos"]: peor[clave] = peor.get(clave,0)
	peor.salto = peor.get("salto",0.0)
	g.decorations.clear()
	for nodo in g.decor_nodes.values(): nodo.free()
	g.decor_nodes.clear()
	var medida = g.Content.tile_size(caso[0],0)
	var lado = Vector2i(roundi(Vector3.RIGHT.rotated(Vector3.UP,caso[1]*PI/2).x),roundi(Vector3.RIGHT.rotated(Vector3.UP,caso[1]*PI/2).z))
	for i in 3:
		var celda = Vector2i(8,6)+lado*medida.x*(i-1)
		var pieza = {"uid":900+i,"kind":caso[0],"x":celda.x,"y":celda.y,"turns":caso[1],"price":1,"condition":100.0}
		if caso[0]=="bike": pieza.model = "kora"
		g.decorations.append(pieza)
		g._spawn_decoration(pieza)
	g._rebuild_obstacles()
	for pieza in g.decorations.duplicate():
		for celda in _alrededor(g,pieza): _recorrer(g,pieza,celda,caso,peor)

func _alrededor(g, pieza) -> Array:
	var propias = g._item_cells(pieza)
	var libres = []
	for celda in propias:
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var otra = celda+d
			if otra in propias or otra in libres or not g.astar.is_in_boundsv(otra) or g.astar.is_point_solid(otra): continue
			libres.append(otra)
	return libres

func _recorrer(g, pieza, celda: Vector2i, caso, peor):
	var c = g.clients[0]
	peor.recorridos += 1
	c.preference = caso[0]
	c.machine_item = pieza
	c.machine_key = g._machine_key(pieza)
	c.routine = []
	c.amenity = "drink"
	c.node.visible = true
	c.node.position = g._point(celda)
	var etiqueta = "%s giro %d desde %s" % [caso[0],caso[1],str(_local(g,pieza,c.node.position).snapped(Vector3.ONE*0.01))]
	for etapa in ["mounting","dismounting"]:
		g._set_phase(c,etapa)
		var cuadros = 0
		while c.stage==etapa and cuadros<900:
			var antes = c.node.position
			g._update_client(c,PASO)
			cuadros += 1
			_medir(g,pieza,c,antes,etapa+" "+etiqueta,peor)
		if cuadros>=900:
			peor.atascados += 1
			peor.atascado = etapa+" "+etiqueta
	g.machine_users[c.machine_key] = ""

func _local(g, pieza, punto: Vector3) -> Vector3:
	return (punto-g._item_position(pieza)).rotated(Vector3.UP,-float(pieza.turns)*PI/2)

func _medir(g, pieza, c, antes: Vector3, etiqueta: String, peor):
	var avance = c.node.position-antes
	avance.y = 0
	if avance.length()>peor.salto:
		peor.salto = avance.length()
		peor.saltador = etiqueta
	var aqui = _local(g,pieza,c.node.position)
	var sitio = _local(g,pieza,g._machine_workout(c))
	var sentandose = g.CardioMoves.sentado(g.training_action(c.preference)) and absf(aqui.z-sitio.z)<0.02
	if avance.length()>0.004 and not sentandose and avance.normalized().dot(c.node.global_basis.z)<0.3:
		peor.espalda += 1
		peor.quien = etiqueta
	# Cuerpo de la máquina: solo se pisa a la altura del puesto, o desde
	# el extremo del usuario en las que se usan de pie.
	var cuerpo = {"rower":Vector2(0.25,0.95),"bike":Vector2(0.25,0.6),"treadmill":Vector2(0.45,1.1),"press":Vector2(0.6,0.6)}[pieza.kind]
	var entrando = absf(aqui.z-sitio.z)<0.05 or (not g.CardioMoves.sentado(g.training_action(c.preference)) and aqui.z>sitio.z-0.02)
	if absf(aqui.x)<cuerpo.x and absf(aqui.z)<cuerpo.y and not entrando:
		peor.atraviesa += 1
		peor.donde = etiqueta
