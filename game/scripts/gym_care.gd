extends "res://scripts/gym_clients.gd"

# Personal y limpieza del club (docs/plan-v2.md, 5.4): quién trabaja, sueldos,
# manchas, mareos y equipo de limpieza.

const Recepcion = preload("res://scripts/receptionists.gd")
const Suciedad = preload("res://scripts/suciedad.gd")
const Limpiador = preload("res://scripts/limpiador.gd")
# Ánimo que pierde quien se marea y quien lo ve de cerca.
const ANIMO_MAREO = 10.0
const ANIMO_TESTIGO = 5.0
const DISTANCIA_TESTIGO = 3.0
const SEGUNDOS_MAREO = 3.6
# Comodidad que pierde una máquina sucia.
const COMODIDAD_SUCIA = 20.0
const AVISO_LIMPIEZA = 70
var suciedad: Suciedad
# id del servicio -> Limpiador que está en el club.
var limpiadores: Dictionary = {}
var dia_avisado := -1
var plantilla: Array = ["vale"]
var de_turno := "vale"
var ultimo_dia_sueldo := 0
var sueldo_pendiente := 0

func receptionist_stats() -> Dictionary:
	var p = Recepcion.EQUIPO.get(de_turno,{})
	return {"id":de_turno,"speed":int(p.get("speed",0)),"charm":int(p.get("charm",0)),"sales":int(p.get("sales",0))}

func elegir_recepcionista(id: String):
	if not Recepcion.EQUIPO.has(id): return
	if id not in plantilla: plantilla.append(id)
	de_turno = id
	_actualizar_recepcion()

func despedir_recepcionista(id: String):
	if id not in plantilla: return
	plantilla.erase(id)
	if de_turno==id: de_turno = "" if plantilla.is_empty() else str(plantilla[0])
	_actualizar_recepcion()

func _actualizar_recepcion():
	mostrar_recepcionista()
	_refresh_storey_visibility()
	ui.hide_dialogue()
	_save()
	ui.refresh()

func sueldo_diario() -> int:
	var total = tecnico.SUELDO if tecnico.contratado else 0
	for id in plantilla: total += int(Recepcion.EQUIPO[id].sueldo)
	return total

func dia_sueldo() -> int:
	return (week_number-1)*7+week_day

func liquidar_sueldos():
	var hoy = dia_sueldo()
	if hoy>ultimo_dia_sueldo:
		sueldo_pendiente += (hoy-ultimo_dia_sueldo)*sueldo_diario()
		ultimo_dia_sueldo = hoy
	var pago = mini(maxi(coins,0),sueldo_pendiente)
	coins -= pago
	sueldo_pendiente -= pago

func cargar_personal(datos):
	tecnico.cargar(datos.instructor if datos.get("instructor") is Dictionary else {})
	plantilla = []
	var lista = datos.get("staff",["vale"])
	if not lista is Array: lista = ["vale"]
	for id in lista:
		if Recepcion.EQUIPO.has(id) and id not in plantilla: plantilla.append(id)
	de_turno = str(datos.get("on_duty","vale"))
	if not de_turno in plantilla: de_turno = "" if plantilla.is_empty() else str(plantilla[0])
	ultimo_dia_sueldo = clampi(int(datos.get("payroll_day",dia_sueldo())),0,dia_sueldo())
	sueldo_pendiente = maxi(0,int(datos.get("payroll_due",0)))


# El calendario guarda al cambiar de día. Incluir la nómina en esa misma
# escritura evita restaurar un saldo anterior al cierre del turno.
func _save():
	liquidar_sueldos()
	super._save()

# --- Nueva partida y gastos ---

# Cierra las preguntas del comienzo: nombre, lugar y la primera persona de
# recepción. El nombre ya no cambia después.
func abrir_gimnasio(nombre: String, mapa: String, empleado: String):
	elegir_mapa(mapa)
	plantilla = [empleado if Recepcion.EQUIPO.has(empleado) else "vale"]
	de_turno = str(plantilla[0])
	ultimo_dia_sueldo = dia_sueldo()
	mostrar_recepcionista()
	_refresh_storey_visibility()
	nombrar_club(nombre)
	ui.refresh()

# Lo que se va cada mes: [{"nombre","monto"}].
func gastos_mensuales() -> Array:
	var gastos = []
	if tecnico.contratado: gastos.append({"nombre":"Entrenador · Leo","monto":tecnico.SUELDO*sim.Billing.MONTH_DAYS})
	for id in plantilla: gastos.append({"nombre":"Recepción · "+str(Recepcion.EQUIPO[id].nombre),"monto":Recepcion.sueldo_mensual(id)})
	var limpieza = sim.limpieza
	if not limpieza.mensual.is_empty(): gastos.append({"nombre":"Limpieza · "+str(sim.Limpieza.servicio(str(limpieza.mensual.id)).nombre),"monto":limpieza.gasto_mensual()})
	for entry in MarketingContent.ACTIONS:
		if not sim.marketing.is_active(str(entry.id),sim.today()): continue
		match str(entry.cost_period):
			"daily": gastos.append({"nombre":str(entry.name),"monto":int(entry.cost)*sim.Billing.MONTH_DAYS})
			"monthly": gastos.append({"nombre":str(entry.name),"monto":int(entry.cost)})
	return gastos

# --- Limpieza ---

func contratar_limpieza(id: String) -> Dictionary:
	var result = sim.contratar_limpieza(id)
	if not result.ok: ui.notify(str(sim.Limpieza.servicio(id).get("nombre",id))+": "+str(result.reason)+".")
	_announce_events()
	_save()
	ui.refresh()
	return result

# Deja o vuelve a dejar que el servicio mensual se renueve solo.
func renovar_limpieza(si: bool):
	if sim.limpieza.mensual.is_empty(): return
	sim.limpieza.mensual.renovar = si
	ui.notify("El servicio de limpieza se renueva cada mes." if si else "El servicio de limpieza termina al completar el mes.")
	_save()
	ui.refresh()

func actualizar_limpieza(dt: float):
	if suciedad==null: suciedad = Suciedad.new(self)
	sim.vencer_limpieza()
	var ahora = sim.ahora()
	var cambio = sim.limpieza.secar(ahora)
	var dentro = clients.filter(func(c): return c.stage!="offsite").size()
	var tipo = sim.limpieza.toca_mancha(sim.seed,ahora,dentro,true)
	if not tipo.is_empty(): cambio = ensuciar(tipo) or cambio
	_mover_limpiadores(dt)
	suciedad.sincronizar()
	if not cambio: return
	_avisar_suciedad()
	_save()

func ensuciar(tipo: String) -> bool:
	if suciedad==null: suciedad = Suciedad.new(self)
	var lugar = suciedad.lugar(tipo,sim.limpieza.siguiente_uid)
	if lugar.is_empty(): return false
	sim.limpieza.agregar(tipo,sim.ahora(),lugar)
	return true

# Una vez por día, si el club está sucio y nadie lo limpia.
func _avisar_suciedad():
	if sim.limpieza.nivel()>=AVISO_LIMPIEZA or not sim.limpieza.activos().is_empty() or dia_avisado==sim.today(): return
	dia_avisado = sim.today()
	ui.notify("El club se está ensuciando y los clientes lo notan. Contratá limpieza en Gestionar gym o en el Catálogo, sección Personal.")

func _mover_limpiadores(dt: float):
	var activos = sim.limpieza.activos()
	for id in activos:
		if not limpiadores.has(id): limpiadores[id] = Limpiador.new(self,id)
	for id in limpiadores.keys():
		if not id in activos: limpiadores[id].despedir()
		if not limpiadores[id].actualizar(dt):
			limpiadores[id].retirar()
			limpiadores.erase(id)

func mancha_tomada(uid: int, menos) -> bool:
	return limpiadores.values().any(func(otro): return otro!=menos and otro.uid==uid)

func mancha_tomada_tipo(tipo: String, menos) -> bool:
	return limpiadores.values().any(func(otro): return otro!=menos and sim.limpieza.mancha(otro.uid).get("tipo","")==tipo)

func mancha_limpia(uid: int):
	sim.limpieza.quitar(uid)
	suciedad.sincronizar()
	_save()

# Al reiniciar la partida no queda nadie trabajando ni manchas a la vista.
func vaciar_limpieza():
	for limpiador in limpiadores.values(): limpiador.retirar()
	limpiadores.clear()
	dia_avisado = -1
	if suciedad!=null: suciedad.sincronizar()

func _reroute_clients():
	super._reroute_clients()
	tecnico.replantear(self)
	for limpiador in limpiadores.values(): limpiador.replantear()

func _refresh_storey_visibility():
	super._refresh_storey_visibility()
	tecnico.situar(self)
	for limpiador in limpiadores.values():
		var node: Node3D = limpiador.c.node
		node.visible = floor_of(node.position)==active_floor or (active_floor!=2 and _on_stairs(node.position))

func orientar_corte():
	super.orientar_corte()
	if suciedad!=null: suciedad.orientar()

# --- Mareos ---

# Entre ejercicio y ejercicio, muy de vez en cuando, alguien se pasa de
# esfuerzo.
func _step_done(c: Dictionary):
	if not Routine.is_activity(str(c.preference)) and sim.limpieza.toca_vomito(sim.seed,sim.ahora(),str(c.id)):
		c.done_steps += 1
		marear(c)
	else: super._step_done(c)

func marear(c: Dictionary):
	# Queda anotado ya: nadie más se marea en varios días.
	sim.limpieza.ultimo_vomito = sim.ahora()
	c.mancho = false
	_set_phase(c,"mareo")
	c.node.play_gesture("sick",SEGUNDOS_MAREO)
	if c.node.visible: ui.visitor_says(str(c.id),"Uy… no me siento nada bien.")

func _update_client(c: Dictionary, dt: float):
	if c.stage!="mareo":
		super._update_client(c,dt)
		return
	c.time += dt
	c.node.animate(dt,"idle")
	if not c.mancho and c.time>0.9:
		c.mancho = true
		_vomitar(c)
	if c.time<SEGUNDOS_MAREO: return
	c.enfermo = true
	c.mood_today = maxf(0.0,float(c.mood_today)-ANIMO_MAREO)
	_complete_visit(c,true)

func _vomitar(c: Dictionary):
	if suciedad==null: suciedad = Suciedad.new(self)
	if c.node.visible: Suciedad.chorro(c.node)
	var nivel = floor_of(c.node.position)
	var grid = navigation(nivel)
	var punto: Vector3 = c.node.position+Vector3(sin(c.node.rotation.y),0,cos(c.node.rotation.y))*0.55
	var celda = _cell(punto)
	if not grid.is_in_boundsv(celda) or grid.is_point_solid(celda): punto = c.node.position
	sim.limpieza.agregar("vomito",sim.ahora(),{"x":punto.x,"y":Suciedad.PISO,"z":punto.z,"nivel":nivel})
	suciedad.sincronizar()
	for otro in clients:
		if otro.id==c.id or otro.stage=="offsite" or floor_of(otro.node.position)!=nivel: continue
		if otro.node.position.distance_to(c.node.position)<DISTANCIA_TESTIGO: otro.mood_today = maxf(0.0,float(otro.mood_today)-ANIMO_TESTIGO)

func _begin_client(c: Dictionary, appointment: Dictionary):
	c.enfermo = false
	super._begin_client(c,appointment)

# Una máquina sucia es menos cómoda.
func _step_stats(c: Dictionary) -> Dictionary:
	var stats = super._step_stats(c)
	if suciedad!=null and suciedad.sucia(Suciedad.CAMINADORA if _on_fixture_treadmill(c) else int(c.machine_item.get("uid",-2))): stats.comfort = maxf(0.0,float(stats.comfort)-COMODIDAD_SUCIA)
	return stats

# --- Opiniones sobre la limpieza ---

const QUEJAS = {
	"charco":["Casi me resbalo con un charco. ¿Nadie limpia?","Había agua en el piso y nadie la secaba."],
	"pared":["Las paredes están manchadas, da mala impresión.","Le falta una buena limpieza a esas paredes."],
	"maquina":["Las máquinas estaban pegajosas. Pasen un trapo.","Me tocó una máquina sucia. Qué asco."],
	"vomito":["Alguien vomitó y ahí quedó. No se puede entrenar así.","Había vómito en el piso. Horrible."]
}
const ELOGIOS = ["Todo brilla. Da gusto entrenar en un lugar tan limpio.","Qué limpio está el club, felicitaciones al equipo."]

func _visit_reason(c: Dictionary, trained: bool, result: Dictionary) -> String:
	if c.get("enfermo",false): return "Me pasé de esfuerzo y terminé vomitando. ¡Qué vergüenza!"
	var opinion = _opinion_limpieza(c,trained,int(result.score))
	return opinion if not opinion.is_empty() else super._visit_reason(c,trained,result)

# Cuanto más sucio, más gente lo menciona; impecable, alguno lo celebra.
func _opinion_limpieza(c: Dictionary, trained: bool, score: int) -> String:
	if not trained: return ""
	var limpieza = sim.limpieza
	var nivel = limpieza.nivel()
	var dado = Schedule.roll(sim.seed,"opina:%d:%s" % [sim.today(),c.id])
	if nivel>=sim.Limpieza.RELUCIENTE and not limpieza.mensual.is_empty() and score>=70 and dado<0.25: return ELOGIOS[floori(dado*8.0)%ELOGIOS.size()]
	if nivel>=80 or dado*100.0>=float(100-nivel)*1.4: return ""
	var peor = limpieza.manchas.reduce(func(a,b): return b if sim.Limpieza.PESO[b.tipo]>sim.Limpieza.PESO[a.tipo] else a)
	return QUEJAS[str(peor.tipo)][floori(dado*10.0)%2]
