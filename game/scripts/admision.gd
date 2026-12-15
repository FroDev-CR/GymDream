extends RefCounted

const Content = preload("res://scripts/content.gd")
const MAX_VISIBLE = 4
var fila: Array = []
var hoy := {}
var ayer := {}
var fraccion := 0.5

func _init():
	reiniciar()

func reiniciar():
	fila.clear()
	hoy = _vacio()
	ayer = {}
	fraccion = 0.5

func _vacio() -> Dictionary:
	return {"entradas":0,"extra":0,"esperaron":0,"minutos":0.0,"sin_cupo":0,"pico":0}

static func calcular(piezas: Array, tamano: Vector2i, ampliaciones: int, arriba: bool, inicial := true) -> Dictionary:
	var maquinas := int(inicial)
	for pieza in piezas:
		if pieza.kind not in Content.MACHINE_KINDS or float(pieza.get("condition",100))<=20: continue
		if int(pieza.get("level",0))==1 and not arriba: continue
		maquinas += 1
	var area := tamano.x*tamano.y*0.25*(2 if arriba else 1)
	var recepcion := clampi(ceili(maquinas/3.0),1,3)
	var aforo := mini(floori(area/6.0),maquinas+recepcion)
	var equipos := clampi((maquinas-1)*3,0,30)
	var terreno := 6*mini(2,ampliaciones)+2*maxi(0,ampliaciones-2)
	var planta := 8 if arriba else 0
	return {"maquinas":maquinas,"area":area,"aforo":aforo,"equipos":equipos,"terreno":terreno,"planta":planta,"alcance":mini(100,50+equipos+terreno+planta)}

# El resto viaja al siguiente día, sin alterar los cupos de socios ni campañas.
func repartir(base: int, transito: float) -> float:
	if base<=0: return transito
	var total := base*clampf(transito,0.0,2.0)+fraccion
	var enteros := floori(total+0.0000001)
	fraccion = maxf(0.0,total-enteros)
	return float(enteros)/base

# Al abrir el día ya se conocen la fama, las renovaciones y las campañas.
# Si no quedan prospectos desbloqueados, las mejoras pueden atraer a un
# socio en su día libre. Una sola visita adicional, sin repetir ni facturar.
func programar(sim):
	var disponibles = not sim.visitor_draw(sim.today()).retornos.is_empty()
	for perfil in Content.people_for_level(sim.level):
		if not sim.members.roster.has(perfil.id):
			disponibles = true
			break
	var transito = sim.offer.foot_traffic
	if disponibles:
		var base = sim.Schedule.prospects_for(sim.fame,sim.level)
		var ajustado = repartir(base,transito)
		if roundi(base*transito)!=roundi(base*ajustado):
			sim.offer.foot_traffic = ajustado
			sim.build_day_schedule()
			sim.offer.foot_traffic = transito
		return
	var mejora = maxf(0,transito-sim.offer.base_club)
	if repartir(1,minf(mejora,1.0))<1.0: return
	var libres = sim.members.active().keys()
	for cita in sim.day_schedule: libres.erase(cita.id)
	for id in libres.duplicate():
		if sim.mood_of(id)<40: libres.erase(id)
	if libres.is_empty(): return
	libres.sort()
	var clave = "%d:%d" % [sim.week_number,sim.week_day]
	var indice = int(sim.Schedule.roll(sim.seed,"club:"+clave)*libres.size())
	var id = libres[mini(indice,libres.size()-1)]
	var turno = sim.Schedule._member_entry(sim.seed,clave,id,sim.personality_of(id),sim.mood_of(id),"club")
	sim.day_schedule.append(turno)
	sim.day_schedule.sort_custom(func(a,b): return a.at<b.at)
	for i in range(1,sim.day_schedule.size()):
		if sim.day_schedule[i].at<=sim.day_schedule[i-1].at: sim.day_schedule[i].at = sim.day_schedule[i-1].at+0.5

func en_fila(id: String) -> bool:
	for turno in fila:
		if turno.id==id: return true
	return false

func cerrar(g):
	for turno in fila: g._client(turno.id).node.hide()
	hoy.sin_cupo = fila.size()
	ayer = hoy
	hoy = _vacio()
	fila.clear()

func recibir(g, citas: Array) -> bool:
	if citas.is_empty() and fila.is_empty(): return false
	var libres: int = g.sim.offer.capacidad.aforo-g.visitas_presentes()
	var cambio := not citas.is_empty()
	for cita in citas: fila.append(cita)
	while libres>0 and not fila.is_empty():
		var turno = fila.pop_front()
		var c = g._client(turno.id)
		var estaba_fuera = c.node.visible and c.stage=="offsite"
		var inicio = c.node.position
		g._begin_client(c,turno)
		hoy.entradas += 1
		if turno.get("extra","")=="club": hoy.extra += 1
		if turno.has("puerta"):
			var minutos = maxf(0,g.sim.day_clock-turno.puerta)*10.0
			hoy.esperaron += 1
			hoy.minutos += minutos
			# Cuatro minutos de fila equivalen a uno esperando una máquina.
			# Limitar el efecto para no agotar toda la paciencia en la puerta.
			c.waited = minf(minutos*0.25,c.profile.patience*0.5)
			if estaba_fuera:
				c.route.push_front(Vector3(0.4,-0.08,3.37))
				c.route.push_front(Vector3(0.4,-0.12,3.76))
				c.node.position = inicio
				c.route_start = inicio
				c.node.rotation.y = PI
		c.erase("puesto_fila")
		libres -= 1
		cambio = true
	if cambio:
		for i in fila.size():
			if not fila[i].has("puerta"):
				fila[i] = fila[i].duplicate()
				fila[i].puerta = g.sim.day_clock
		hoy.pico = maxi(hoy.pico,fila.size())
		mostrar(g)
	return cambio

# Los primeros esperan en la entrada. Siguen fuera de la simulación interior.
func mostrar(g):
	for i in mini(MAX_VISIBLE,fila.size()):
		var c = g._client(fila[i].id)
		if c.is_empty() or c.stage!="offsite": continue
		var animar = c.node.visible and c.has("puesto_fila")
		c.node.visible = g.active_floor==0
		var x := 0.42-i*0.75
		c.puesto_fila = Vector3(x,-0.12 if x>=-0.77 else -0.31,3.77)
		if not animar: c.node.position = c.puesto_fila
		c.node.rotation.y = PI if i==0 and not animar else 1.8
		c.node.animate(0.0,"idle")

func avanzar(c,dt: float):
	var nodo = c.node
	var distancia = nodo.position.distance_to(c.puesto_fila)
	if distancia>0.01:
		nodo.position = nodo.position.move_toward(c.puesto_fila,dt*1.25)
		nodo.rotation.y = PI*0.5
		nodo.animate(dt,"walk",nodo.stride_rate(1.25))
	else:
		nodo.rotation.y = lerp_angle(nodo.rotation.y,PI if fila[0].id==c.id else 1.8,minf(1.0,dt*8))
		nodo.animate(dt,"idle")

func guardar() -> Dictionary:
	var turnos = []
	for cita in fila: turnos.append({"id":cita.id,"at":cita.at,"puerta":cita.puerta})
	return {"fila":turnos,"hoy":hoy,"ayer":ayer,"fraccion":fraccion}

func _limpiar(datos) -> Dictionary:
	var limpio = _vacio()
	if datos is Dictionary:
		for k in limpio:
			var valor = datos.get(k,0)
			if valor is int or valor is float:
				limpio[k] = clampf(valor,0,100000) if k=="minutos" else clampi(int(valor),0,1000)
	return limpio

func leer(sim, datos):
	reiniciar()
	if not datos is Dictionary: return
	hoy = _limpiar(datos.get("hoy",{}))
	if datos.has("ayer") and datos.ayer is Dictionary and not datos.ayer.is_empty(): ayer = _limpiar(datos.ayer)
	var resto = datos.get("fraccion",0.5)
	if resto is float or resto is int: fraccion = clampf(resto,0,0.99999999)
	if not datos.get("fila") is Array: return
	for turno in datos.fila:
		if not turno is Dictionary or en_fila(str(turno.get("id",""))): continue
		var at = turno.get("at")
		var puerta = turno.get("puerta")
		if not (at is float or at is int) or not (puerta is float or puerta is int): continue
		for cita in sim.day_schedule:
			if cita.id!=turno.get("id") or not is_equal_approx(cita.at,at) or cita.at>sim.day_clock: continue
			if cita.get("skipped",false) or sim.pending_appointments.has(cita): break
			var copia = cita.duplicate()
			copia.puerta = clampf(puerta,cita.at,sim.day_clock)
			fila.append(copia)
			break
