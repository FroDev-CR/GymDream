extends RefCounted

# El entrenador usa el plano actual. La cámara de gestión queda intacta.
const T = preload("res://scripts/ui_theme.gd")
const Estilo = preload("res://scripts/estilo_entrenador.gd")
var estilo := {}
var editor
var vestir: Button
const LIMITE = 4
const RADIO = 0.16
var dia := -1
var atendidos := []
var activo := false
var primera := false
var g
var ui
var acceso: Button
var capa: Control
var salir_boton: Button
var vista: Button
var estado: Label
var guia: Label
var ultima_celda := Vector2i(-1,-1)
var alcance := false
var aviso: Label
var ir: Button
var ayuda: Button
var piso: Button
var reloj: Label
var techo: Node3D
var acceso_salon: Button
var foco: Camera3D
var guia_3d: Node3D
var vista_previa := Vector3.ZERO
var zoom_previo := 0.0
var actor := {}
var origen := 0
var azimut := 0.0
var inclinacion := -0.15
var raton := false
var tacto := -1
var palanca := -1
var mando: Control
var vector := Vector2.ZERO
var paso := 0.0
var pedido := ""
var equipo := ""
var ejercicio := ""
var pendiente := 0.0
var en_ruta := false
var punto_ayuda := Vector3.ZERO
var seleccion := ""
var efimero := 0.0
var anterior := false
var revisar := 0.0

func montar(interfaz):
	ui = interfaz
	g = ui.game
	acceso = ui.set_icon(ui.button(ui.root,"Entrenador",Vector2.ZERO,Vector2(175,42),entrar,true),"medal1",17)
	ui._pin_right(acceso,175,294)
	acceso.tooltip_text = "Entrenador personal · Desde el nivel 1"
	capa = Control.new()
	ui.add_child(capa)
	capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.hide()
	salir_boton = ui.set_icon(ui.button(capa,"Gestión",Vector2(20,18),Vector2(128,44),salir,true),"return",18)
	vista = ui.button(capa,"",Vector2.ZERO,Vector2(150,44),cambiar_vista)
	ui._pin_right(vista,150,18)
	var cabecera = ui.panel(capa,Vector2.ZERO,Vector2(390,70),T.ACCENT)
	cabecera.anchor_left = 0.5
	cabecera.anchor_right = 0.5
	cabecera.offset_left = -195
	cabecera.offset_right = 195
	cabecera.offset_top = 16
	cabecera.offset_bottom = 86
	estado = ui.parrafo(cabecera,"",Vector2(8,6),Vector2(374,30),19,T.ON_ACCENT)
	reloj = ui.parrafo(cabecera,"",Vector2(7,36),Vector2(376,26),14,T.GOLD)
	mando = Control.new()
	capa.add_child(mando)
	mando.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	mando.offset_left = 22
	mando.offset_right = 166
	mando.offset_top = -166
	mando.offset_bottom = -22
	mando.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mando.draw.connect(_dibujar_mando)
	var pie = ui.panel(capa,Vector2.ZERO,Vector2(376,102))
	pie.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	pie.offset_left = -396
	pie.offset_right = -20
	pie.offset_top = -124
	pie.offset_bottom = -22
	guia = ui.parrafo(pie,"",Vector2(7,4),Vector2(362,36),15,T.INK)
	ir = ui.button(pie,"Ir al cliente",Vector2(11,45),Vector2(170,45),acercarse,true)
	ayuda = ui.button(pie,"Ayudar",Vector2(192,45),Vector2(173,45),ayudar)
	ui.gold_action(ayuda)
	piso = ui.button(capa,"",Vector2.ZERO,Vector2(180,44),cambiar_planta,true)
	piso.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	piso.offset_left = -200
	piso.offset_right = -20
	piso.offset_top = -180
	piso.offset_bottom = -136
	acceso_salon = ui.button(capa,"Salón · Piso 3",Vector2.ZERO,Vector2(150,44),_salon,true)
	ui._pin_right(acceso_salon,150,73)
	aviso = ui.parrafo(capa,"",Vector2.ZERO,Vector2(210,40),16,T.INK)
	aviso.add_theme_stylebox_override("normal",ui.style(T.GOLD,12,T.SURFACE,2))
	aviso.hide()
	vestir = ui.button(capa,"Mi estilo",Vector2(20,72),Vector2(128,42),personalizar)
	refrescar()

func personalizar():
	if not is_instance_valid(editor):
		editor = Estilo.new()
		editor.montar(ui)
	editor.abrir()

func editando() -> bool:
	return is_instance_valid(editor) and editor.visible

func renovar():
	var anterior_3d = guia_3d
	guia_3d = Estilo.crear(estilo)
	guia_3d.transform = anterior_3d.transform
	g.add_child(guia_3d)
	actor.node = guia_3d
	anterior_3d.hide()
	anterior_3d.queue_free()
	_camara()
	g.gym_audio.cue("acabado")

func refrescar():
	acceso.visible = not g.build_mode and not ui.drawer.visible and not ui.history.visible and not ui.week_panel.visible and not g.nombre_pendiente and not ui.inicio_abierto() and g.inspected_person.is_empty()
	acceso.disabled = g.sim.level<g.Content.NIVEL_ENTRENADOR
	acceso.text = "Entrenador"

func guardar():
	return {"dia":dia,"atendidos":atendidos.duplicate(),"estilo":estilo.duplicate()}

func leer(game,d):
	dia = game.sim.today()
	atendidos.clear()
	estilo = Estilo.validar(d.get("estilo",{})) if d is Dictionary else {}
	if not d is Dictionary or d.get("dia")!=dia or not d.get("atendidos") is Array: return
	for id in d.atendidos:
		if id is String and not atendidos.has(id) and game.Content.PEOPLE.any(func(p): return p.id==id): atendidos.append(id)
		if atendidos.size()==LIMITE: break

func entrar():
	if activo or g.sim.level<g.Content.NIVEL_ENTRENADOR or g.build_mode or g.start_screen_open() or g.nombre_pendiente or ui.taller.reto.visible: return
	g.close_inspection()
	ui.cerrar_ventanas()
	ui.close_drawer()
	if estilo.is_empty():
		personalizar()
		return
	origen = g.active_floor
	vista_previa = g.camera.position
	zoom_previo = g.camera.size
	anterior = g.paused
	g.paused = false
	g.pointer_down = false
	g.touches.clear()
	activo = true
	ui.root.hide()
	capa.show()
	guia_3d = Estilo.crear(estilo)
	g.add_child(guia_3d)
	actor = {"node":guia_3d,"stage":"entrenador","route":[],"route_index":0,"speed":1.65}
	foco = Camera3D.new()
	g.add_child(foco)
	foco.near = 0.038
	foco.far = 55
	foco.fov = 71
	foco.current = true
	primera = false
	azimut = 0.0
	inclinacion = -0.13
	pedido = ""
	efimero = 0
	revisar = 0
	_posicionar()
	actualizar(0)

func _posicionar():
	if g.active_floor==2: guia_3d.position = g.centro_local()+Vector3(0.82,0.06,g.grid_size().y*0.25-0.42)+g.floor_offset(2)
	else:
		var celda = g._cell(g.ENTRANCE) if g.active_floor==0 else g._landing(1)
		if g.active_floor==0:
			var dentro = celda+Vector2i.UP*2
			if not g.astar.is_point_solid(dentro) and not g.astar.is_point_solid(celda+Vector2i.UP): celda = dentro
		guia_3d.position = g.Transito.entrada(g,guia_3d,g._point(celda)+g.floor_offset(g.active_floor))
	_enfocar(g.centro_local()+g.floor_offset(g.active_floor))
	_cerrar_muros()

func _cubierta():
	if is_instance_valid(techo):
		techo.hide()
		techo.queue_free()
	techo = Node3D.new()
	g.add_child(techo)
	techo.position = g.centro_local()+g.floor_offset(g.active_floor)
	var ancho = g.grid_size().x*0.5
	var fondo = g.grid_size().y*0.5
	var panel = g.Art.material(Color("fff6e3"))
	panel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var marco = g.Art.material(Color("c1c5b8"))
	var placas = g.Art.Acabados.superficie(g.Art.Acabados.ESTUCO,Color("eee4ce"),Vector3.ONE*0.7)
	var losa = g.Art.box(techo,Vector3(0,2.59,0),Vector3(ancho+0.18,0.2,fondo+0.18),placas,0)
	losa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var filas = ceili(fondo/3.2)
	for z in filas:
		var eje = (z+0.5)*fondo/filas-fondo*0.5
		g.Art.box(techo,Vector3(0,2.47,eje),Vector3(ancho,0.045,0.22),marco,0.005).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for x in ceili(ancho/4.0):
			var lado = (x+0.5)*ancho/ceili(ancho/4.0)-ancho*0.5
			g.Art.box(techo,Vector3(lado,2.44,eje),Vector3(2.35,0.02,0.14),panel,0.005).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _cerrar_muros():
	_cubierta()
	g.Room.orientar_muros(g.room_shell,g.view_home,true)
	g.Room.orientar_muros(g.upper_deck,g.view_home,true)
	g.Room.orientar_muros(g.salon.sala,g.view_home,true)
	if g.active_floor==0:
		g.sign_label.visible = not g.retirados.has("letrero")
		var placa = g.world.get_node_or_null("PlacaClub")
		if placa: placa.visible = g.sign_label.visible
	for p in g.decorations:
		if p.has("fila") and g.decor_nodes.has(p.uid):
			g.decor_nodes[p.uid].visible = int(p.get("level",0))==g.active_floor

func salir():
	if editando(): editor.cancelar()
	if not activo: return
	if ui.taller.reto.visible: ui.taller.reto.cerrar()
	if pedido!="": _pendiente()
	activo = false
	_soltar()
	pedido = ""
	en_ruta = false
	g.Transito.cancelar(actor)
	actor.clear()
	techo.hide()
	techo.queue_free()
	guia_3d.hide()
	guia_3d.queue_free()
	foco.current = false
	foco.queue_free()
	g.camera.current = true
	capa.hide()
	g.paused = anterior
	if origen!=g.active_floor: g.switch_floor(origen)
	g._refresh_storey_visibility()
	g.camera.position = vista_previa
	g.camera.size = zoom_previo
	ui.root.show()
	ui.refresh()

func _soltar():
	raton = false
	tacto = -1
	palanca = -1
	vector = Vector2.ZERO
	mando.queue_redraw()

func cambiar_vista():
	primera = not primera
	inclinacion = -0.1 if primera else -0.19
	_camara()

func _enfocar(punto):
	var d = punto-guia_3d.position
	if Vector2(d.x,d.z).length()>0.05:
		azimut = atan2(-d.x,-d.z)
		guia_3d.rotation.y = azimut+PI

func _direccion():
	return Vector3(-sin(azimut),0,-cos(azimut))

func _camara():
	var objetivo = guia_3d.position+Vector3.UP*1.45
	var fondo = -_direccion()
	# Si hay un equipo justo detrás, buscar un encuadre sobre un hombro.
	var margen = 0.0
	var mejor = fondo
	if not primera:
		for giro in [0.0,0.42,-0.42,0.84,-0.84]:
			var eje = fondo.rotated(Vector3.UP,giro)
			var distancia = 0.0
			for j in range(1,24):
				var punto = objetivo+eje*(j*0.1)
				var celda = g._cell(punto)
				if not g.navigation(g.active_floor).is_in_boundsv(celda): break
				if g.active_floor<2 and g.navigation(g.active_floor).is_point_solid(celda) and not (en_ruta and g._on_stairs(punto)): break
				distancia = j*0.1
			if distancia>margen+0.15:
				margen = distancia
				mejor = eje
			if margen>=1.5: break
	var cerca = primera or margen<0.72
	guia_3d.visible = not cerca
	foco.position = objetivo+Vector3.UP*0.135 if cerca else objetivo+mejor*margen+Vector3.UP*minf(0.79,margen*0.42)
	var giro_camara = azimut if cerca else atan2(mejor.x,mejor.z)
	foco.rotation = Vector3(inclinacion if cerca else inclinacion-0.23,giro_camara,0)
	vista.text = "Ver en tercera" if primera else "Ver en primera"

func _libre(pos,radio=RADIO) -> bool:
	var nivel = g.active_floor
	var mapa = g.navigation(nivel)
	for lado in [-1,1]:
		for eje in [-1,1]:
			var q = pos+Vector3(lado*radio,0,eje*radio)
			var c = g._cell(q)
			if not mapa.is_in_boundsv(c): return false
			if nivel<2:
				if mapa.is_point_solid(c): return false
			else:
				var local = q-g.centro_local()-g.floor_offset(2)
				var tarima = g.salon.sala.get_node("Tarima")
				if absf(local.x)<1.88 and absf(q.z-tarima.position.z)<0.88: return false
				for obstaculo in g.salon.obstaculos:
					if obstaculo.has_point(Vector2(q.x,q.z)): return false
				for persona in g.salon.grupo:
					if q.distance_squared_to(persona.position)<0.12: return false
	return true

func caminar(mov: Vector2,dt: float):
	var d = _direccion()
	var v = (d*mov.y+Vector3(-d.z,0,d.x)*mov.x).limit_length()
	var correr = vector.y>=0.9 or (Input.is_key_pressed(KEY_SHIFT) and mov.y>0)
	var avance = v*(4.5 if correr else 2.5)*minf(dt,0.12)
	var subpasos = maxi(1,ceili(avance.length()/0.075))
	var antes = guia_3d.position
	for k in subpasos:
		for eje in [Vector3.RIGHT,Vector3.BACK]:
			var punto = guia_3d.position+eje*avance.dot(eje)/subpasos
			if _libre(punto) and g.Transito.libre(g,guia_3d,guia_3d.position,punto): guia_3d.position = punto
	var cambio = guia_3d.position-antes
	if cambio.length()>0.0001:
		guia_3d.rotation.y = lerp_angle(guia_3d.rotation.y,atan2(cambio.x,cambio.z),minf(1.0,dt*14))
		if correr: guia_3d.animate(dt,"run",1.25)
		else: guia_3d.animate(dt,"walk",guia_3d.stride_rate(cambio.length()/maxf(dt,0.001)))
		paso -= dt
		if paso<=0:
			g.gym_audio.cue("step")
			paso = 0.21 if correr else 0.36
	else: guia_3d.animate(dt,"idle")

func _ruta(hasta: Vector3):
	actor.stage = "entrenador"
	if not g._route_client(actor,hasta): return

	en_ruta = true
	_soltar()

func _salon():
	if en_ruta or g.active_floor!=1 or not g.salon.comprado: return
	if pedido!="": _pendiente()
	g.switch_floor(2)
	pedido = ""
	_posicionar()

func cambiar_planta():
	if en_ruta: return
	if g.active_floor==2:
		g.switch_floor(1)
		_posicionar()
	elif g.has_stairs():
		var nivel = 1-g.active_floor
		_ruta(g._point(g._landing(nivel))+g.floor_offset(nivel))

func _seguir(dt: float):
	var fin = g._walk_route(actor,dt)
	var nivel = g.floor_of(guia_3d.position)
	if nivel!=g.active_floor:
		g.switch_floor(nivel)
		_cerrar_muros()
	techo.visible = not g._on_stairs(guia_3d.position)
	if not fin:
		azimut = lerp_angle(azimut,guia_3d.rotation.y-PI,minf(1.0,dt*6))
		return
	en_ruta = false
	if not pedido.is_empty(): _enfocar(g._client(pedido).node.position)
	else: _enfocar(g.centro_local()+g.floor_offset(nivel))

func _dibujar_mando():
	mando.draw_circle(Vector2(72,72),68,Color("194e48c9"),true,-1,true)
	mando.draw_arc(Vector2(72,72),61,0,TAU,64,T.SURFACE,2,true)
	for y in [0,8]:
		mando.draw_polyline(PackedVector2Array([Vector2(61,y),Vector2(72,y-7),Vector2(83,y)]),T.GOLD if vector.y>=0.9 else T.SURFACE,4,true)
	mando.draw_circle(Vector2(72,72)+Vector2(vector.x,-vector.y)*39,23,T.GOLD,true,-1,true)

func _palanca(pos):
	var v = (pos-mando.get_global_rect().get_center())/50.0
	vector = Vector2(v.x,-v.y).limit_length()
	mando.queue_redraw()

func mirar(delta):
	azimut -= delta.x*0.006
	inclinacion = clampf(inclinacion-delta.y*0.004,-0.8,0.6)

func entrada(e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE: salir()
			KEY_V: cambiar_vista()
			KEY_F: ayudar()
			KEY_G: acercarse()
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if mando.get_global_rect().has_point(e.position): palanca = e.index; _palanca(e.position)
			elif tacto==-1: tacto = e.index
		else:
			if e.index==palanca: palanca = -1; vector = Vector2.ZERO; mando.queue_redraw()
			if e.index==tacto: tacto = -1
	elif e is InputEventScreenDrag:
		if e.index==palanca: _palanca(e.position)
		elif e.index==tacto: mirar(e.relative)
	elif e is InputEventMouse and e.device!=InputEvent.DEVICE_ID_EMULATION:
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			raton = e.pressed
			if raton and mando.get_global_rect().has_point(e.position): palanca = -2; _palanca(e.position)
			if not raton: _soltar()
		elif e is InputEventMouseMotion and raton:
			if palanca==-2: _palanca(e.position)
			else: mirar(e.relative)

func actualizar(dt: float):
	if not activo or ui.taller.reto.visible or editando(): return
	if dia!=g.sim.today():
		dia = g.sim.today()
		atendidos.clear()
		pedido = ""
	efimero -= dt
	if en_ruta: _seguir(dt)
	else:
		var mov = vector+Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_W))-int(Input.is_key_pressed(KEY_S)))
		azimut += (int(Input.is_key_pressed(KEY_LEFT))-int(Input.is_key_pressed(KEY_RIGHT)))*dt*2.25
		caminar(mov,dt)
	_camara()
	_buscar(dt)
	_panel()

func disponible(game,c):
	return c.stage=="training" and not game.Content.is_guest(c.id) and not c.get("pedido_guia",false) and c.time<game._training_time(c)*0.9

func _pendiente():
	var c = g._client(pedido)
	if c.stage!="training": return
	if g.tecnico.contratado:
		c.pedido_guia = false
	elif not c.get("sin_ayuda",false):
		c.sin_ayuda = true
		c.mood_today = maxf(0,c.mood_today-6)
		efimero = 3
		seleccion = c.profile.name+" se quedó esperando ayuda"

func _buscar(dt):
	if pedido!="":
		var c = g._client(pedido)
		pendiente -= dt
		if c.stage=="training" and c.machine_key==equipo and pendiente>0: return
		_pendiente()
		pedido = ""
	revisar -= dt
	if revisar>0 or atendidos.size()>=LIMITE or g.active_floor==2 or efimero>0: return
	revisar = 0.4
	for c in g.clients:
		if not disponible(g,c) or c.id in atendidos: continue
		var sitio = _punto(c)
		if sitio.x>90: continue
		punto_ayuda = sitio
		ultima_celda = Vector2i(-1,-1)
		pedido = c.id
		c.pedido_guia = true
		equipo = c.machine_key
		match c.preference:
			"bike": ejercicio = "pedal"
			"rower","jalon","polea","triceps": ejercicio = "tirar"
			"treadmill": ejercicio = "respirar"
			"press","dumbbells","plano","militar","inclinado": ejercicio = "serie"
			"sentadilla","prensa","extension","femoral": ejercicio = "guiar"
			_: ejercicio = "postura"
		pendiente = 34
		g.gym_audio.cue("chime")
		return

func _punto(c):
	var pieza = g._treadmill_item() if c.machine_key=="treadmill" else c.machine_item
	return g._access_point(pieza,guia_3d.position)

func cerca(c) -> bool:
	if en_ruta or g.active_floor==2 or g.floor_of(c.node.position)!=g.active_floor: return false
	var punto = punto_ayuda
	if guia_3d.position.distance_to(punto)>1.55: return false
	var celda = g._cell(guia_3d.position)
	if ultima_celda!=celda:
		ultima_celda = celda
		var ruta = g._path_on_floor(g.active_floor,celda,g._cell(punto))
		alcance = not ruta.is_empty() and ruta.size()<=4
	return alcance

func acercarse():
	if pedido=="" or en_ruta or g.active_floor==2: return
	var hasta = punto_ayuda
	if hasta.x<90: _ruta(hasta)

func ayudar():
	if pedido=="" or not activo or ui.taller.reto.visible: return
	var c = g._client(pedido)
	if c.stage!="training" or not cerca(c): return
	_soltar()
	ui.taller.reto.iniciar(ejercicio,_terminar)

func _terminar():
	if pedido=="" or not activo or pedido in atendidos or atendidos.size()>=LIMITE: return
	var c = g._client(pedido)
	if c.stage!="training" or c.machine_key!=equipo: return
	atendidos.append(pedido)
	c.mood_today = minf(100.0,c.mood_today+10)
	var antes = g.sim.fame
	g.sim.fame = minf(100.0,antes+1.0)
	g._save()
	ui.taller.reto.cerrar()
	g.gym_audio.cue("fanfare")
	efimero = 4
	seleccion = "%s · %s"%[c.profile.name,"+1 de fama" if antes<=99 else "Fama al máximo"]
	pedido = ""
	_panel()

func _panel():
	aviso.hide()
	piso.visible = g.has_stairs() and not en_ruta
	acceso_salon.visible = g.active_floor==1 and g.salon.comprado and not en_ruta
	piso.text = ["Subir al piso 2","Bajar a recepción","Bajar al piso 2"][g.active_floor]
	reloj.text = "%s   ·   Fama %d   ·   %d/%d ayudas hoy"%[g.Content.clock(g.day_clock),roundi(g.sim.fame),atendidos.size(),LIMITE]
	estado.text = "Entrenador personal  ·  Piso %d"%(g.active_floor+1)
	ir.disabled = pedido=="" or en_ruta
	# No desactivar y reactivar entre pulsar y soltar. Godot cancela el clic.
	if pedido=="":
		ayuda.disabled = true
		ir.text = "Sin consultas"
		ayuda.text = "Ayudar"
		guia.text = "Corré con Shift o la palanca al máximo"
		if en_ruta: guia.text = "En camino…"
		elif efimero>0: guia.text = seleccion
		elif atendidos.size()>=LIMITE: guia.text = "¡Listo por hoy! Mañana habrá más consultas."
		return
	var c = g._client(pedido)
	var nivel = g.floor_of(c.node.position)
	var nombre = c.profile.name
	guia.text = "%s · %s · Piso %d · %d s"%[nombre,g.Content.machine_name(c.preference),nivel+1,ceili(pendiente)]
	var cerca_ahora = cerca(c)
	ir.text = "Ir con "+nombre
	ayuda.disabled = not cerca_ahora
	ayuda.text = "Ayudar" if cerca_ahora else "Acercate"
	if nivel!=g.active_floor: return
	var alto = c.node.position+Vector3.UP*1.95
	if foco.is_position_behind(alto): return
	aviso.position = foco.unproject_position(alto)-Vector2(105,40)
	aviso.visible = aviso.position.y>90 and Rect2(Vector2.ZERO,capa.size).encloses(aviso.get_rect())
	aviso.text = {"postura":"¿Cómo me coloco?","pedal":"¿Voy muy rápido?","tirar":"¿Cuándo tiro?","guiar":"¿Me marcás el ritmo?","respirar":"¿Cómo respiro?","serie":"¿Me armás la serie?"}[ejercicio]
