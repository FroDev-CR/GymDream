extends RefCounted

# Sólo opera sobre el juego que posee el panel. No acepta identificadores de
# cuenta, rutas, expresiones ni instrucciones suministradas desde la interfaz.
const Content = preload("res://scripts/content.gd")
const Acceso = preload("res://scripts/acceso_pruebas.gd")
var acceso = Acceso.new()
var g
var alta_demanda := false
var sin_limite := false
var ultimo := 0
var aforo_extra := 0
var extensiones := {}

func _init(juego):
	g = juego
	registrar("Completar tutorial",g.skip_tutorial)
	registrar("Centrar la cámara",g.reset_view)
	registrar("Ver la fila y el aforo",_ver_aforo)
	registrar("Girar la vista",g.girar_vista.bind(1))
	registrar("Abrir catálogo de construcción",_ver_obras)
	registrar("Probar puerta automática",_puerta)
	registrar("Averiar equipos de esta planta",_averias)
	registrar("Entrenador personal",_entrenar)
	for estado in ["lluvia","nieve","seco",""]:
		registrar("Clima · "+(estado if estado!="" else "automático"),_clima.bind(estado))

func _clima(estado):
	g.clima.forzado = estado
	g._update_sky()

func _entrenar():
	if g.build_mode: g.toggle_build_mode()
	g.sim.level = maxi(g.Content.NIVEL_ENTRENADOR,g.sim.level)
	g.entrenador.entrar()

func _averias():
	if g.active_floor==2: return
	if g.active_floor==0 and not g.retirados.has("treadmill"): g.estado_cinta = 15
	for p in g.decorations:
		if p.kind in Content.MACHINE_KINDS and int(p.get("level",0))==g.active_floor: p.condition = 15.0
	if g.build_mode: g.toggle_build_mode()
	g.ui.close_drawer()
	g.ui.cerrar_ventanas()
	g.ui.taller.actualizar()

func _puerta():
	g.ui.cerrar_ventanas()
	g.choose_decor("door")

func _ver_aforo():
	g.ui.registro.abrir(g.ui)

func _ver_obras():
	g.ui.cerrar_ventanas()
	g.ui.open_category("expansiones")

func registrar(nombre: String, accion: Callable):
	if nombre!="" and accion.is_valid(): extensiones[nombre] = accion

func permite() -> bool:
	return acceso.vigente() and not g.restarting and not g.nombre_pendiente and not g.start_screen_open()

func actualizar():
	if not acceso.actualizar() or not permite():
		alta_demanda = false
		sin_limite = false
		aforo_extra = 0
		return false
	if alta_demanda and not g.paused and not g.build_mode and Time.get_ticks_msec()>=ultimo:
		ultimo = Time.get_ticks_msec()+1500
		enviar(3)
	return true

func enviar(cantidad: int, elegido := "") -> int:
	if not permite() or g.build_mode: return 0
	var turnos = []
	for c in g.clients:
		if turnos.size()>=cantidad: break
		if elegido!="" and c.id!=elegido: continue
		if c.stage!="offsite" or g.admision.en_fila(c.id): continue
		if g.pending_appointments.any(func(a): return a.id==c.id): continue
		var cita = g.sim.Schedule._member_entry(g.sim.seed,"prueba",c.id,g.sim.personality_of(c.id),g.sim.mood_of(c.id),"prueba")
		cita.at = g.day_clock
		turnos.append(cita)
	if turnos.is_empty(): return 0
	g.sim.offer = g.membership_offer()
	g.admision.recibir(g,turnos)
	g._save()
	return turnos.size()

func ejecutar(accion: String, valor = 0) -> String:
	if not permite(): return "Acceso inactivo"
	var mensaje = "Cambio aplicado a tu partida"
	match accion:
		"sumar": g.coins = clampi(g.coins+int(valor),0,9999999)
		"saldo": g.coins = clampi(int(valor),0,9999999)
		"nivel": g.sim.level = clampi(int(valor),g.sim.earned_level(),Content.MAX_LEVEL)
		"fama": g.sim.fame = clampf(float(valor),0,100)
		"reputacion": g.reputation = clampf(float(valor),0,100)
		"animo":
			for c in g.clients:
				c.mood = clampi(int(valor),0,100)
				c.mood_today = c.mood
				g.sim._set_mood(c.id,c.mood)
		"clientes","persona":
			if g.build_mode: return "Salí de Construir para llamar a los clientes"
			var cantidad = enviar(int(valor)) if accion=="clientes" else enviar(1,str(valor))
			mensaje = "%d visitas nuevas · %d en fila"%[cantidad,g.admision.fila.size()] if cantidad>0 else "Ya están dentro o esperando"
		"demanda":
			alta_demanda = not alta_demanda
			return "Llegadas continuas activas" if alta_demanda else "Llegadas continuas detenidas"
		"aforo":
			sin_limite = not sin_limite
			aforo_extra = g.clients.size() if sin_limite else 0
			return "Sin límite de aforo en esta sesión" if sin_limite else "Se respeta el aforo normal"
		"fila":
			alta_demanda = false
			for cita in g.admision.fila:
				var c = g._client(cita.id)
				if c.stage=="offsite":
					c.node.hide()
					c.erase("puesto_fila")
			g.admision.fila.clear()
			mensaje = "Fila exterior vacía"
		"estado":
			var n = 0
			for pieza in g.decorations:
				if pieza.kind not in Content.MACHINE_KINDS or g._item_in_use(pieza): continue
				pieza.condition = clampf(float(valor),0,100)
				n += 1
			mensaje = "%d equipos comprados y libres actualizados"%n
		"mancha":
			if not g.ensuciar(str(valor)): return "No hay lugar disponible"
			g.suciedad.sincronizar()
		"limpiar":
			g.sim.limpieza.manchas.clear()
			if g.suciedad!=null: g.suciedad.sincronizar()
		"estilos":
			for id in g.cosmetics.Pieles.FICHAS:
				if id!="": g.cosmetics.disenos[id] = true
			for ficha in Content.COSMETICS:
				if ficha.currency=="coins": g.cosmetics.add(ficha.id)
			mensaje = "Acabados y estilos de monedas desbloqueados"
		"inventario":
			for id in Content.FURNITURE:
				if id=="bike":
					for modelo in Content.BIKES: g._store_item(id,modelo.id,1,"Modo Dios")
				else: g._store_item(id,"",1,"Modo Dios")
			mensaje = "Una unidad de cada artículo en Inventario"
		"tiempo":
			if g.build_mode: return "Salí de Construir para cambiar la hora"
			g._advance_calendar(minf(g.sim.DAY_LENGTH-g.day_clock,float(valor)/10.0))
			g._update_sky()
			g.wall_clock.text = Content.clock(g.day_clock)
		"dia":
			if g.build_mode: return "Salí de Construir para avanzar el día"
			g._advance_calendar(g.sim.DAY_LENGTH-g.day_clock+0.00001)
			g._update_sky()
			g.wall_clock.text = Content.clock(g.day_clock)
		"velocidad":
			if g.build_mode: return "Salí de Construir para cambiar la velocidad"
			g.paused = valor==0
			if not g.paused: g.speed = clampf(float(valor),0.25,8.0)
			return "Pausa" if g.paused else "Velocidad ×%s"%str(g.speed)
		"guardar":
			g._save()
			g.cloud.flush()
			return "Guardado solicitado · revisá la sincronización en Ajustes"
		"extra":
			if not extensiones.has(valor): return "Acción no disponible"
			extensiones[valor].call()
		_: return "Acción no disponible"
	g._save()
	return mensaje
