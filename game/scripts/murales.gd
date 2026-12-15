extends RefCounted

# Un soporte se identifica por planta, cara y fila (-1 para el perímetro).
# El centro y la altura se guardan en metros, sin redondearlos a la rejilla.
const TIPOS = ["wall_mirror","reloj","letrero"]
const LADOS = ["Oeste","Sur","Este","Norte"]
const MITAD = {"wall_mirror":Vector2(0.73,0.76),"reloj":Vector2(0.69,0.37),"letrero":Vector2(0.81,0.21)}
const NORMALES = [Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT,Vector3.BACK]
const Room = preload("res://scripts/room.gd")

static func montaje(g, tipo, celda, giro, piso, fila = -1):
	var p = g._point(celda)
	return {"kind":tipo,"level":piso,"turns":giro,"fila":fila,"x":celda.x,"y":celda.y,
		"a":p.x if giro%2 else p.z,"alto":1.24 if tipo=="wall_mirror" else 1.76}

static func normalizar(g, p):
	var cara = int(p.turns)
	var centro = posicion(g,p)-g.floor_offset(p.get("level",0))
	var c = g._cell(centro)
	p.x = clampi(c.x,0,g.grid_size().x-1)
	p.y = clampi(c.y,0,g.grid_size().y-1)
	if p.fila>=0:
		if cara%2: p.y = p.fila
		else: p.x = p.fila
	return p

static func posicion(g,p) -> Vector3:
	var cara = int(p.turns)
	var base = g.reloj.punto(LADOS[cara],p.a,p.alto)
	if p.fila>=0:
		var centro = g._point(Vector2i(p.fila,p.fila))
		if cara%2: base.z = centro.z
		else: base.x = centro.x
		base += NORMALES[cara]*0.095
	return base+g.floor_offset(int(p.get("level",0)))

static func orientar(g,n,p):
	n.position = posicion(g,p)
	n.rotation.y = (p.turns+(0 if p.kind=="wall_mirror" else 1))*PI/2
	n.visible = int(p.get("level",0))==g.active_floor and (p.fila>=0 or g.reloj.a_la_vista(LADOS[int(p.turns)]))

static func rect(p):
	var mitad = MITAD[p.kind]
	return Rect2(Vector2(p.a,p.alto)-mitad,mitad*2)

static func inicial(g,id):
	var p = montaje(g,id,Vector2i.ZERO,0,0)
	if id=="reloj":
		p.turns = LADOS.find(g.reloj.lado)
		p.a = g.reloj.a
		p.alto = g.reloj.y
	else:
		p.a = 0.6
		p.alto = 1.88
	return normalizar(g,p)

static func solapa(p,q):
	if int(q.get("level",0))!=int(p.get("level",0)) or p.turns!=q.turns or p.fila!=q.fila: return false
	return rect(p).grow(0.015).intersects(rect(q))

static func soporte(g,p):
	var r = rect(p)
	var cara = int(p.turns)
	var nivel = int(p.get("level",0))
	var limite = g.reloj.limites(LADOS[cara])
	if r.position.x<limite.x-0.691 or r.end.x>limite.y+0.691 or r.position.y<0.15 or r.end.y>2.42: return false
	if p.fila<0:
		if cara==3 and r.intersects(Room.WINDOW.grow(0.07)): return false
		if cara==1 and nivel==0 and r.position.x<1.68 and r.end.x> -1.01: return false
		return true
	var primero = g._cell(Vector3.ONE*(r.position.x+0.001))
	var ultimo = g._cell(Vector3.ONE*(r.end.x-0.001))
	var desde = primero.x if cara%2 else primero.y
	var hasta = ultimo.x if cara%2 else ultimo.y
	var faltan = hasta-desde+1
	for m in g.decorations:
		if m.kind!="partition" or int(m.get("level",0))!=nivel or m.turns%2==cara%2: continue
		if (m.y if cara%2 else m.x)!=p.fila: continue
		var a = m.x if cara%2 else m.y
		if a>=desde and a<=hasta: faltan -= 1
	return faltan==0

static func libre(g,p,ignorar = -1,original = ""):
	if p.is_empty() or not soporte(g,p): return false
	for id in ["reloj","letrero"]:
		if id!=original and not g.retirados.has(id) and solapa(p,inicial(g,id)): return false
	for q in g.decorations:
		if q.has("fila") and q.uid!=ignorar and solapa(p,q): return false
	return true

# Elegir la cara que mira a cámara. Los tabiques tienen prioridad sobre el
# perímetro sólo cuando el rayo atraviesa su superficie visible.
static func apuntar(g,pantalla,tipo):
	var origen = g.camera.project_ray_origin(pantalla)-g.floor_offset(g.active_floor)
	var rumbo = g.camera.project_ray_normal(pantalla)
	var distancia = INF
	var mejor = {}
	var planos = {}
	for i in 4:
		if g.reloj.a_la_vista(LADOS[i]): planos[Vector2i(i,-1)] = {}
	for m in g.decorations:
		if m.kind not in ["partition","glass_wall","door"] or int(m.get("level",0))!=g.active_floor: continue
		var cara = (0 if g.view_home.x>0 else 2) if m.turns%2 else (3 if g.view_home.z>0 else 1)
		var clave = Vector2i(cara,m.x if cara%2==0 else m.y)
		if not planos.has(clave): planos[clave] = {}
		for c in g._item_cells(m): planos[clave][c] = true
	for clave in planos:
		var cara = clave.x
		var p = montaje(g,tipo,Vector2i.ZERO,cara,g.active_floor,clave.y)
		var punto = posicion(g,p)-g.floor_offset(g.active_floor)
		var hit = Plane(NORMALES[cara],punto).intersects_ray(origen,rumbo)
		if hit==null or hit.y< -0.18 or hit.y>2.68: continue
		var a = hit.x if cara%2 else hit.z
		var lim = g.reloj.limites(LADOS[cara])
		if a<lim.x-0.71 or a>lim.y+0.71: continue
		var mitad = MITAD[tipo]
		p.a = clampf(a,lim.x-0.69+mitad.x,lim.y+0.69-mitad.x)
		p.alto = clampf(hit.y,0.16+mitad.y,2.41-mitad.y)
		normalizar(g,p)
		if clave.y>=0:
			var c = g._cell(hit)
			if not planos[clave].has(c): continue
			# En el borde ajustar el centro al tramo continuo disponible.
			var eje = Vector2i.RIGHT if cara%2 else Vector2i.DOWN
			var izq = c
			var der = c
			while planos[clave].has(izq-eje): izq -= eje
			while planos[clave].has(der+eje): der += eje
			var bajo = (g._point(izq).x if cara%2 else g._point(izq).z)-0.25+mitad.x
			var alto = (g._point(der).x if cara%2 else g._point(der).z)+0.25-mitad.x
			if bajo<=alto: p.a = clampf(a,bajo,alto)
			normalizar(g,p)
		if origen.distance_to(hit)<distancia:
			distancia = origen.distance_to(hit)
			mejor = p
	return mejor

static func leer(g,data):
	var pendientes = data.get("murales",[])
	if not pendientes is Array: return
	var usados = {}
	for p in g.decorations: usados[p.uid] = true
	for p in pendientes:
		if not p is Dictionary or p.get("kind","") not in TIPOS: continue
		var valido = true
		for k in ["turns","fila","a","alto","uid"]:
			if typeof(p.get(k)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(p[k]): valido = false
		if not valido: continue
		var piso = int(p.get("level",0))
		if piso<0 or piso>int(g.has_upper_floor) or p.turns<0 or p.turns>3 or p.fila< -1 or p.fila>=maxi(g.grid_size().x,g.grid_size().y): continue
		var q = montaje(g,p.kind,Vector2i.ZERO,int(p.turns),piso,int(p.fila))
		q.a = float(p.a)
		q.alto = float(p.alto)
		q.uid = int(p.uid)
		q.price = g.Content.price(p.kind)
		if q.uid<1 or usados.has(q.uid) or not libre(g,q): continue
		usados[q.uid] = true
		g.next_item_id = maxi(g.next_item_id,q.uid+1)
		g.decorations.append(normalizar(g,q))
