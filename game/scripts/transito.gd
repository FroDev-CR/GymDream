extends RefCounted

const SEPARACION = 0.36

static func piso_libre(g, p: Vector3, radio := 0.15) -> bool:
	var nav = g.navigation(g.floor_of(p))
	for x in [-radio,radio]:
		for z in [-radio,radio]:
			var celda = g._cell(p+Vector3(x,0,z))
			if not nav.is_in_boundsv(celda) or nav.is_point_solid(celda): return false
	return true

# La línea de visión incluye el ancho del cuerpo, también junto a las esquinas.
static func recto(g, a: Vector3, b: Vector3) -> bool:
	if absf(a.y-b.y)>0.15: return false
	var n = maxi(1,ceili(a.distance_to(b)/0.08))
	for i in n+1:
		if not piso_libre(g,a.lerp(b,float(i)/n),0.165): return false
	return true

static func acortar(g, inicio: Vector3, puntos: Array) -> Array:
	var ruta = []
	var i = 0
	while i<puntos.size():
		var j = puntos.size()-1
		while j>i and not recto(g,inicio,puntos[j]): j -= 1
		inicio = puntos[j]
		ruta.append(inicio)
		i = j+1
	return ruta

static func choca(a: Vector3, b: Vector3, otra: Vector3) -> bool:
	if absf(a.y-otra.y)>0.7: return false
	var delta = Vector2(b.x-a.x,b.z-a.z)
	var base = Vector2(otra.x-a.x,otra.z-a.z)
	if base.dot(delta)<=0.0 and not delta.is_zero_approx(): return false
	var t = clampf(base.dot(delta)/maxf(0.000001,delta.length_squared()),0,1)
	return (base-t*delta).length_squared()<SEPARACION*SEPARACION

static func libre(g, yo, a: Vector3, b: Vector3) -> bool:
	for c in g.clients:
		if c.stage!="offsite" and yo!=c.node and choca(a,b,c.node.position): return false
	if g.entrenador.activo and yo!=g.entrenador.guia_3d and choca(a,b,g.entrenador.guia_3d.position): return false
	if not g.tecnico.actor.is_empty() and g.tecnico.actor.node!=yo and choca(a,b,g.tecnico.actor.node.position): return false
	for otro in g.limpiadores.values():
		if yo!=otro.c.node and choca(a,b,otro.c.node.position): return false
	return true

static func entrada(g, yo, p: Vector3) -> Vector3:
	if libre(g,yo,p,p) and piso_libre(g,p): return p
	for r in range(1,7):
		for x in range(-r,r+1):
			for z in range(-r,r+1):
				if maxi(absi(x),absi(z))!=r: continue
				var q = p+Vector3(x,0,z)*0.5
				if piso_libre(g,q) and libre(g,yo,q,q) and recto(g,p,q): return q
	return p

# Un cruce tiene un solo caminante con prioridad. El otro recula hasta
# un apartadero fuera del recorrido, incluso si queda varias casillas atrás.
static func cancelar(c):
	if c.has("ceder"): c.ceder.cancelado = true
	if c.has("esperar"): c.esperar.cancelado = true
	c.erase("ceder")
	c.erase("esperar")
	c.bloqueo = 0.0
	c.vigilar = c.node.position

static func _recorrido(g,c):
	var camino = {g._cell(c.node.position):true}
	var p = c.node.position
	var nivel = g.floor_of(p)
	var puntos = c.route.slice(c.route_index)
	if c.stage in ["mounting","dismounting"]:
		puntos = c.get("way",[]).duplicate()
		if c.stage=="dismounting": puntos.reverse()
	for q in puntos:
		if g.floor_of(q)!=nivel: break
		var n = maxi(1,ceili(p.distance_to(q)/0.2))
		for i in n: camino[g._cell(p.lerp(q,float(i+1)/n))] = true
		p = q
	return camino

static func _refugio(g, c, otro) -> Array:
	var a = c.node.position
	var nivel = g.floor_of(a)
	var mapa = g.navigation(nivel)
	var inicio = g._cell(a)
	if not mapa.is_in_boundsv(inicio) or mapa.is_point_solid(inicio): return []
	var evitar = _recorrido(g,otro)
	var cola = [inicio]
	var padres = {inicio:inicio}
	var offset = g.floor_offset(nivel)
	var i = 0
	while i<cola.size() and i<60:
		var celda = cola[i]
		i += 1
		var origen = a if celda==inicio else g._point(celda)+offset
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var siguiente = celda+d
			if padres.has(siguiente) or not mapa.is_in_boundsv(siguiente) or mapa.is_point_solid(siguiente): continue
			var q = g._point(siguiente)+offset
			if not libre(g,c.node,origen,q) or g._on_stairs(q): continue
			padres[siguiente] = celda
			if evitar.has(siguiente):
				cola.append(siguiente)
				continue
			var pasos = []
			while siguiente!=inicio:
				pasos.push_front(g._point(siguiente)+offset)
				siguiente = padres[siguiente]
			return pasos
	return []

static func _apartar(g, c, otro) -> bool:
	var pasos = _refugio(g,c,otro)
	if pasos.is_empty(): return false
	# Compartir solo el turno, sin referencias circulares entre personajes.
	var turno = {"duracion":0.0,"listo":false,"cancelado":false,"tiempo":0.0,"pasos":pasos,"otro":otro.node}
	c.ceder = turno
	otro.esperar = turno
	return true

static func coordinar(g,c,b):
	if c.has("ceder") or c.has("esperar") or g._on_stairs(c.node.position): return false
	var a = c.node.position
	var actores = g.clients.duplicate()
	if not g.tecnico.actor.is_empty(): actores.append(g.tecnico.actor)
	if g.entrenador.activo and g.entrenador.en_ruta: actores.append(g.entrenador.actor)
	for l in g.limpiadores.values(): actores.append(l.c)
	for otro in actores:
		if otro.node==c.node or otro.stage=="offsite" or otro.has("ceder") or otro.has("esperar"): continue
		if not choca(a,b,otro.node.position) or g._on_stairs(otro.node.position): continue
		if otro.stage in ["mounting","dismounting"]:
			if c.stage in ["mounting","dismounting"]: continue
			return _apartar(g,c,otro)
		if otro.route_index>=otro.route.size():
			if (otro.stage=="instructor" and g.tecnico.pedido=="") or (otro.stage=="waiting" and otro.get("queue_key","")!=""):
				return _apartar(g,otro,c)
			continue
		if c.stage in ["mounting","dismounting"]: return _apartar(g,otro,c)
		var rumbo = otro.node.position.direction_to(otro.route[otro.route_index])
		if rumbo.dot(a.direction_to(b))>0.45: continue
		var primero = c.node.get_instance_id()<otro.node.get_instance_id()
		if _apartar(g,otro if primero else c,c if primero else otro): return true
		return _apartar(g,c if primero else otro,otro if primero else c)
	return false

static func turno(g,c,dt) -> bool:
	var v = c.node
	if c.has("esperar"):
		var t = c.esperar
		t.tiempo += dt
		if t.tiempo>=5: t.cancelado = true
		if not t.listo and not t.cancelado:
			v.animate(dt,"idle")
			return true
		c.erase("esperar")
		c.bloqueo = 0.0
	if not c.has("ceder"): return false
	var t = c.ceder
	t.duracion += dt
	if t.cancelado or t.duracion>10.0 or not is_instance_valid(t.otro):
		c.erase("ceder")
		if c.route_index<c.route.size(): g._route_client(c,c.route.back())
		return false
	if not t.pasos.is_empty():
		var punto = t.pasos[0]
		var siguiente = v.position.move_toward(punto,dt*1.28)
		if libre(g,v,v.position,siguiente) and piso_libre(g,siguiente,0.01):
			var d = punto-v.position
			v.rotation.y = lerp_angle(v.rotation.y,atan2(d.x,d.z),minf(1,dt*12))
			v.position = siguiente
			v.animate(dt,"walk",v.stride_rate(1.28))
			if siguiente.distance_to(punto)<0.015: t.pasos.pop_front()
		else: v.animate(dt,"idle")
		return true
	if not t.listo:
		t.listo = true
		t.espera = 0.0
		t.distancia = v.position.distance_to(t.otro.position)
	t.espera += dt
	var distancia = v.position.distance_to(t.otro.position)
	t.distancia = minf(t.distancia,distancia)
	if t.espera<4.5 and distancia<t.distancia+0.45:
		v.animate(dt,"idle")
		return true
	c.erase("ceder")
	if c.route_index<c.route.size(): g._route_client(c,c.route.back())
	elif c.stage=="waiting": c.spot_cell = g._cell(v.position)
	return false

static func paso(g,c, destino: Vector3, metros: float) -> Vector3:
	var a: Vector3 = c.node.position
	if metros<=0: return a
	var b = a.move_toward(destino,metros)
	var nav = g.navigation(g.floor_of(a))
	var celda = g._cell(b)
	var seguro = not nav.is_in_boundsv(celda) or not nav.is_point_solid(celda) or g._on_stairs(b)
	if seguro and libre(g,c.node,a,b):
		c.desvio = 0
		return b
	# Pasar por la derecha. Conservar el lado hasta dejar atrás al otro.
	var rumbo = a.direction_to(destino)
	var giro = int(c.get("desvio",0))
	var cerca = a.distance_to(destino)<0.50
	if cerca and c.route_index+1<c.route.size():
		var prox = c.route[c.route_index+1]
		if recto(g,a,prox):
			c.route_index += 1
			return a
	if cerca and c.route_index+1==c.route.size() and c.stage=="approaching" and c.get("machine_key","")=="":
		c.route_index += 1
		return a
	if cerca and c.route_index+1==c.route.size() and c.stage in ["arriving","leaving","amenity_walk","instructor","entrenador"]:
		c.route_index += 1
		return a
	if seguro and coordinar(g,c,b): return a
	for ang in [0.60,1.10,1.57,2.10]:
		for lado in ([giro,-giro] if giro else [1,-1]):
			var q = a+rumbo.rotated(Vector3.UP,lado*ang)*minf(metros,0.15)
			if piso_libre(g,q,0.055) and libre(g,c.node,a,q):
				c.desvio = lado
				return q
	return a

# Recalcular con obstáculos temporales si el desvío local no alcanza.
static func despejar(g,c):
	var origen = c.node.position
	var nivel = g.floor_of(origen)
	if g._on_stairs(origen) or c.route.is_empty(): return
	var mapa = g.navigation(nivel)
	var desde = g._cell(origen)
	if not mapa.is_in_boundsv(desde): return
	var destino = c.route.back()
	var bloqueadas = []
	for vecino in g.clients:
		if vecino.stage=="offsite" or vecino.node==c.node or g.floor_of(vecino.node.position)!=nivel: continue
		var celda = g._cell(vecino.node.position)
		if desde==celda or not mapa.is_in_boundsv(celda) or mapa.is_point_solid(celda): continue
		bloqueadas.append(celda)
		mapa.set_point_solid(celda,true)
	var copia = c.route
	var i = c.route_index
	var inicio = c.route_start
	var ok = g._route_client(c,destino)
	for celda in bloqueadas: mapa.set_point_solid(celda,false)
	if ok: return
	c.route = copia
	c.route_index = i
	c.route_start = inicio
	if c.stage in ["waiting","arriving","leaving","amenity_walk"] and origen.distance_to(destino)<0.85:
		c.route_index = c.route.size()
