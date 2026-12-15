extends "res://scripts/gym_build.gd"

const Quality = preload("res://scripts/quality.gd")
# Graphics quality that adapts to the device (quality.gd); made on the
# first frame, when the viewport exists.
var quality: Quality

# Scene entry point: lifecycle, input, camera, inspection, saving and accounts.

func _init():
	add_child(gym_audio)
# The optional local jury page injects this bridge before Godot boots.
const OrbitShowcase = preload("res://scripts/orbit_showcase.gd")
var orbit = null
var league = null
var league_button: Button
var league_pause := false
var league_open := false
var league_trial := false

func _ready():
	if OS.has_feature("web"):
		orbit = JavaScriptBridge.get_interface("GymOrbit")
		league = JavaScriptBridge.get_interface("GymLeague")
		league_trial = league != null and bool(league.trial)
	if orbit != null or league_trial:
		save_path = "user://orbit-sandbox.json"
		nombre_pendiente = false
		tutorial.skip()
		paused = true
		estado_cinta = 0.0
	else:
		_choose_account()
	Frente.serie(self)
	if orbit == null and not league_trial: _load_save()
	_build_materials()
	_build_world()
	_build_characters()
	_setup_grid()
	for item in decorations: _spawn_decoration(item)
	_rebuild_obstacles()
	_ensure_stairs()
	_start_clients()
	_tutorial_catch_up()
	ui = UI.new()
	ui.game = self
	add_child(ui)
	_apply_colors()
	_apply_finish()
	_apply_floor()
	_apply_cosmetics()
	if not save_notice.is_empty(): ui.toast(save_notice)
	if orbit == null:
		if not league_trial: _after_account_load()
		if league != null:
			league_button = ui.set_icon(ui.button(ui.root,"Liga semanal",Vector2.ZERO,Vector2(175,42),_open_league,true),"trophy",16)
			ui._pin_right(league_button,175,344)
			ui.gold_action(league_button)
			ui.taller.reto.manual_repair.connect(func(_id): league.repaired())
			ui.taller.reto.dismissed.connect(_league_return)
			league.ready()
			if league_trial:
				OrbitShowcase.prepare(self)
				ui.root.hide()
				_open_league()
	else:
		OrbitShowcase.prepare(self)
		ui.root.hide()
		ui.taller.reto.manual_repair.connect(_orbit_repaired)
		ui.taller.reto.dismissed.connect(func(): orbit.closed())
		orbit.ready()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.gymReady = true;",true)
func _save():
	if orbit == null and not league_trial: super._save()

func _orbit_repaired(id: int):
	if id == -1 and estado_cinta == 100.0: orbit.completed()

func _open_league():
	if league_open or ui.taller.reto.visible or nombre_pendiente or build_mode or entrenador.activo: return
	league_pause = paused
	paused = true
	league_open = true
	pointer_down = false
	touches.clear()
	league.open()

func _league_return():
	if league_open: league.open()

func _tick_league():
	league_button.visible = not (nombre_pendiente or build_mode or ui.drawer.visible or ui.history.visible or ui.week_panel.visible or ui.taller.reto.visible or ui.ventanas.any(func(p): return p.visible))
	if not league_open: return
	if league.closeRequested:
		league.closeRequested = false
		paused = league_pause
		league_open = false
	elif league.practiceRequested:
		league.practiceRequested = false
		# Replay the real puzzle on a spare belt. Never damage the player's machine.
		ui.taller.reto.iniciar("treadmill",_league_win)

func _league_win():
	league.repaired()
	ui.taller.reto.cerrar()

func _process(delta):
	if league != null: _tick_league()
	if orbit != null or league_trial: OrbitShowcase.animate(self,delta)
	if orbit != null and orbit.startRequested:
		orbit.startRequested = false
		estado_cinta = 0.0
		ui.taller.reto.opciones(-1)

	if quality==null: quality = Quality.new(get_viewport(),DisplayServer.get_name()!="headless")
	if quality.update(delta): ui.notify("Calidad gráfica %s: así el juego va más fluido en este equipo." % str(quality.current().name).to_lower())
	var dt = delta*speed*(idle_rush if rushing() else 1.0) if not paused and not start_screen_open() and not ui.inicio_abierto() else 0.0
	_tick_cloud(delta)
	elapsed += dt
	if orbit == null and not league_trial: receptionist.animate(dt,"idle")
	_update_sky()
	_actualizar_puertas(dt)
	if dt>0:
		if not rush_explained and rushing() and sim.visits>0:
			rush_explained = true
			ui.notify("Sin clientes en el club: el reloj avanza más rápido hasta la próxima visita.")
		_advance_calendar(dt*calendar_rate)
		# Codex: al pasar de día la nómina se liquida una sola vez.
		liquidar_sueldos()
		for c in clients: _update_client(c,dt)
		_update_street(dt)
		actualizar_limpieza(dt)
		tecnico.actualizar(self,dt)
		_announce_events()
	if entrenador.activo: entrenador.actualizar(delta)
	if active_floor==2: salon.animar(dt)
	gym_audio.update_visits(dt,clients)
	var focus = active_client()
	stage = "offsite" if focus.is_empty() else focus.stage
	stage_time = 0.0 if focus.is_empty() else focus.time
	route = [] if focus.is_empty() else focus.route
	route_index = 0 if focus.is_empty() else focus.route_index
	ui_timer += delta
	if ui_timer > 0.2:
		ui_timer = 0
		wall_clock.text = Content.clock(day_clock)
		sincronizar_murales() # Codex: relojes adicionales
		ui.refresh()
	if not inspected_person.is_empty():
		var person = _person_node(inspected_person)
		if is_instance_valid(person):
			var target = view_home + person.global_position-Vector3(0,0.45,0)
			camera.position = camera.position.lerp(target,min(1.0,delta*3.5))
			camera.size = lerpf(camera.size,4.6,min(1.0,delta*3.5))
			ui.position_dialogue(camera.unproject_position(person.global_position+Vector3(0,1.58,0)))
func _input(event):
	if entrenador.activo:
		if ui.taller.reto.visible: return
		if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT and entrenador.raton: entrenador._soltar()
		if event is InputEventScreenTouch and not event.pressed: entrenador.entrada(event)
		return
	# A drag can end over a panel, which would otherwise consume the release.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		var hovered = get_viewport().gui_get_hovered_control()
		if hovered!=null and hovered.mouse_filter!=Control.MOUSE_FILTER_IGNORE:
			if dragging_object: _finish_object_drag(event.position,false)
			if reloj.arrastrando: reloj.cancelar()
			pointer_down = false
			paint_stroke = false
			drag_target = {}
func _unhandled_input(event):
	if league_open and not ui.taller.reto.visible: return
	if orbit != null:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			ui.taller.reto.cerrar()
		return
	if entrenador.editando():
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: entrenador.editor.cancelar()
		return
	if ui.taller.reto.visible:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: ui.taller.reto.cerrar()
		return
	if entrenador.activo:
		entrenador.entrada(event)
		return
	if event is InputEventKey and event.pressed:
		# Codex: Q/E giran la vista incluso mientras se coloca una pieza.
		if event.keycode in [KEY_Q,KEY_E]:
			if not event.echo: girar_vista(-1 if event.keycode==KEY_Q else 1)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			if ui.close_active_panel(): return
			pointer_down = false
			drag_target = {}
			if not inspected_person.is_empty(): close_inspection()
			elif not selected_decor.is_empty() or reloj.moviendo or ui.exterior.tipo!="": _cancel_placement()
			elif floor_paint>=0: floor_paint = -1
			elif build_mode: toggle_build_mode()
			if auto_end_build and selected_decor.is_empty(): toggle_build_mode()
			ui.refresh()
		elif event.keycode == KEY_R and build_mode: rotate_selected(1)
		elif event.keycode == KEY_SPACE: toggle_pause()
	if event is InputEventMouseMotion:
		if dragging_object and ui.exterior.tipo!="": ui.exterior.apuntar(event.position)
		elif reloj.moviendo: reloj.seguir(event.position)
		elif selected_decor in Murales.TIPOS: apuntar_mural(event.position) # Codex: arrastre sobre caras.
		elif not selected_decor.is_empty():
			_update_ghost(_cell(_floor_position(event.position)) + (grab_offset if dragging_object else Vector2i.ZERO))
		elif pointer_down and not drag_target.is_empty() and event.position.distance_to(drag_start)>8:
			_start_object_drag()
			if dragging_object and ui.exterior.tipo!="": ui.exterior.apuntar(event.position)
			elif dragging_object and selected_decor in Murales.TIPOS: apuntar_mural(event.position) # Codex: primer gesto.
			elif dragging_object: _update_ghost(_cell(_floor_position(event.position))+grab_offset)
			if reloj.moviendo: reloj.seguir(event.position)
		elif paint_stroke and pointer_down and _build_object_at(event.position).is_empty(): paint_floor(_cell(_floor_position(event.position)))
		elif pointer_down and inspected_person.is_empty():
			if event.position.distance_to(drag_start)>8: dragging_view = true
			if dragging_view: _pan_pixels(event.position-drag_last)
			drag_last = event.position
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom(-0.65,event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom(0.65,event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				drag_target = {}
				if reloj.moviendo:
					reloj.seguir(event.position)
					reloj.terminar()
				elif not selected_decor.is_empty(): _place(_cell(_floor_position(event.position)))
				elif floor_paint>=0 and _build_object_at(event.position).is_empty():
					pointer_down = true
					paint_stroke = floor_paint!=MOVE_TILE
					pointer_down = paint_stroke
					paint_floor(_cell(_floor_position(event.position)))
				else:
					pointer_down = true
					paint_stroke = false
					dragging_view = false
					drag_target = _build_object_at(event.position) if build_mode else {}
					if drag_target.has("muro") or ui.exterior.tipo!="": drag_target = {}
					drag_start = event.position
					drag_last = event.position
			else:
				if dragging_object: _finish_object_drag(event.position,true)
				elif reloj.arrastrando: reloj.terminar()
				elif pointer_down and not paint_stroke and not dragging_view:
					if build_mode:
						var target = _build_object_at(event.position)
						if ui.exterior.tipo!="": ui.exterior.apuntar(event.position)
						elif target.has("paseo"): ui.exterior.seleccionar(target.paseo)
						elif target.has("item"): select_item(int(target.item))
						elif target.has("fixture"): select_fixture(str(target.fixture))
						elif target.has("muro"): elegir_pared(target.muro,target.punto)
						else: select_item(-1)
					else: _inspect_at(event.position)
				pointer_down = false
				paint_stroke = false
	if event is InputEventScreenTouch:
		if event.pressed: touches[event.index] = event.position
		else: touches.erase(event.index)
		pinch_distance = 0.0
		if touches.size()==2:
			if dragging_object: _finish_object_drag(event.position,false)
			if reloj.moviendo: reloj.cancelar()
			pointer_down = false
			drag_target = {}
			var positions = touches.values()
			pinch_distance = positions[0].distance_to(positions[1])
	if event is InputEventScreenDrag and touches.has(event.index):
		touches[event.index] = event.position
		if touches.size()==2:
			var positions = touches.values()
			var distance = positions[0].distance_to(positions[1])
			if pinch_distance>0: zoom((pinch_distance-distance)*0.012,(positions[0]+positions[1])*0.5)
			pinch_distance = distance
func reset_demo():
	entrenador.salir()
	tecnico.cargar({})
	if clima: clima.forzado = ""
	entrenador.atendidos.clear()
	entrenador.estilo.clear()
	ui.taller.reto.cerrar()
	estado_cinta = 100.0
	if active_floor==2: switch_floor(0)
	salon.leer(self,{})
	# Codex: vuelve al encuadre inicial al reiniciar.
	if giro_vista: giro_vista.kill()
	view_turns = 0
	_orientar_vista(0)
	# Codex: una partida nueva empieza sin muebles guardados.
	gym_name = "GymDream"
	nombre_pendiente = true
	elegir_mapa("ciudad")
	actualizar_letrero()
	plantilla = ["vale"]
	de_turno = "vale"
	mostrar_recepcionista()
	ultimo_dia_sueldo = 0
	sueldo_pendiente = 0
	inventory.clear()
	acabado_alto = 0
	comments.clear()
	if FileAccess.file_exists(save_path+".opiniones"): DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path+".opiniones"))
	ui.clear_speech()
	clear_street()
	close_inspection()
	_cancel_placement()
	for child in decor_root.get_children(): child.queue_free()
	decorations.clear()
	decor_nodes.clear()
	next_item_id = 1
	floor_tiles.clear()
	floor_paint = -1
	build_mode = false
	selected_item_id = -1
	selected_fixture = ""
	selected_floor = false
	if fixture_nodes.has(Upper.STAIRS):
		fixture_nodes[Upper.STAIRS].queue_free()
		fixture_nodes.erase(Upper.STAIRS)
	# Codex: restablecer las dos dimensiones antes de reconstruir.
	if expansion_stage>0 or etapas_fondo>0 or has_upper_floor:
		etapas_fondo = 0
		has_upper_floor = false
		active_floor = 0
		expansion_stage = 0
		_rebuild_shell()
		_setup_grid()
		reset_view()
	fixture_state.clear()
	_fixture_data("club_mirror")
	if not fixture_nodes.has("club_mirror"): _install_club_mirror()
	for id in Content.FIXTURES: _apply_fixture_transform(id)
	bike_position = Vector3.ZERO
	sim.reset()
	vaciar_limpieza()
	tutorial.reset()
	cosmetics.reset()
	Frente.serie(self)
	actualizar_frente()
	color_index = 0
	finish_index = 0
	floor_index = 0
	rating = "Todo listo para recibir a tu primer cliente."
	paused = false
	speed = 1.0
	elapsed = 0.0
	_apply_finish()
	_apply_cosmetics()
	_rebuild_obstacles()
	_start_clients()
	_refresh_storey_visibility()
	_save()
	ui.close_drawer()
	ui.toast("Partida de prueba reiniciada.")
	ui.refresh()
# The clock hurries only while the club is empty and the player is not editing.
func rushing() -> bool:
	if entrenador.activo: return false
	if active_floor==2 or salon.en_curso(): return false
	if build_mode or not selected_decor.is_empty(): return false
	for c in clients:
		if c.stage!="offsite": return false
	return true
func toggle_pause():
	if build_mode: return
	paused = not paused
	ui.refresh()
func toggle_speed():
	speed = SPEEDS[(SPEEDS.find(speed)+1)%SPEEDS.size()]
	ui.refresh()
func zoom(amount: float, screen: Vector2 = Vector2(-1,-1)):
	if not inspected_person.is_empty(): close_inspection()
	var point = screen if screen.x>=0 else get_viewport().get_visible_rect().size*0.5
	var before = _floor_position(point)
	camera.size = clampf(camera.size+amount,4.0,maxf(16.0,_default_camera_size()))
	var after = _floor_position(point)
	camera.position += before-after
	_limit_camera()
func _pan_pixels(delta: Vector2):
	var center = get_viewport().get_visible_rect().size*0.5
	var before = _floor_position(center)
	var after = _floor_position(center+delta)
	camera.position += before-after
	_limit_camera()
func _limit_camera():
	camera.position.x = clampf(camera.position.x,view_home.x-(14.0 if puestos>0 else 7.0),view_home.x+9.0+centro_local().x*2)
	camera.position.z = clampf(camera.position.z,view_home.z-maxf(7.0+metros_fondo(),14.0 if puestos==8 else 7.0),view_home.z+9.0)
func reset_view():
	close_inspection()
	camera.position = view_home+floor_offset(active_floor) + centro_local()
	camera.size = _default_camera_size()
func _inspect_at(screen: Vector2):
	if active_floor==2: return
	var best = ""
	var best_distance = 52.0
	for id in customer_nodes.keys()+["vale"]:
		var person = _person_node(id)
		if not person.visible: continue
		var projected = camera.unproject_position(person.global_position+Vector3(0,1.0,0))
		var distance = projected.distance_to(screen)
		if distance<best_distance:
			best = id
			best_distance = distance
	if best.is_empty():
		close_inspection()
		return
	inspect_person(best)
func inspect_person(id: String):
	if inspected_person.is_empty():
		camera_return_position = camera.position
		camera_return_size = camera.size
	inspected_person = id
	var line = _person_line(id)
	record_comment(id,line)
	ui.show_dialogue(id,line)
func _person_line(id: String) -> String:
	if id!="vale":
		var c = _client(id)
		if c.is_empty(): return ""
		var machine = Content.machine_name(c.preference)
		var today = float(c.get("mood_today",c.mood))
		var mood = "muy buen ánimo" if today>=70.0 else ("ánimo tranquilo" if today>=45.0 else "mal día")
		var routine: Array = c.get("routine",[])
		if not routine.is_empty():
			var line = _routine_line(c,mood)
			if not line.is_empty(): return line
		if c.stage=="waiting": return "Soy "+str(c.profile.trait).to_lower()+". Hoy tengo "+mood+" y espero la "+machine+"."
		if c.stage=="training": return "Estoy siguiendo mi rutina en la "+machine+". Después quiero "+("una bebida" if c.amenity=="drink" else "un snack")+"."
		if c.stage in ["amenity_walk","amenity_use"]: return "Ya entrené. Ahora voy por "+("una bebida" if c.amenity=="drink" else "un snack")+"."
		if c.stage=="leaving": return "Mi visita terminó. Mi satisfacción fue de "+str(c.last_score)+"/100."
		return "Hoy vine por la "+machine+". Soy "+str(c.profile.trait).to_lower()+"."
	return "¡Te doy la bienvenida al gimnasio! Me gusta ver cómo va creciendo."
# What a client with a routine says, by stage; "" falls back to the
# single-visit lines.
func _routine_line(c: Dictionary, mood: String) -> String:
	var routine: Array = c.routine
	var count = "ejercicio %d de %d" % [mini(int(c.step)+1,routine.size()),routine.size()]
	var personality = str(sim.personality_of(str(c.id)).name).to_lower()
	match str(c.stage):
		"arriving","checkin": return "Soy "+personality+" y hoy tengo "+mood+". Traigo una rutina de %d ejercicios." % routine.size()
		"waiting":
			var annoyed = " y ya me estoy impacientando" if float(c.annoyance)>=Mood.COMPLAIN_AT else ""
			return "Hago fila para "+_step_name(str(c.preference))+" ("+count+")"+annoyed+"."
		"approaching","mounting","activity": return "Voy con "+_step_name(str(c.preference))+", "+count+"."
		"training","dismounting": return "Estoy en "+_step_name(str(c.preference))+", "+count+". Hoy tengo "+mood+"."
	return ""
func close_inspection():
	if inspected_person.is_empty(): return
	inspected_person = ""
	ui.hide_dialogue()
	camera.position = camera_return_position
	camera.size = camera_return_size
# With an account the save lives in its own local file and syncs to the
# cloud; the account save picked on the start screen is written there first.
func _choose_account():
	if not Session.cloud(): return
	save_path = Session.cache_path(Session.user_id)
	if not Session.adopt_text.is_empty() and not SaveFile.adopt(save_path,Session.adopt_text):
		save_notice = "No se pudo leer la partida de tu cuenta."
	Session.adopt_text = ""
	cloud = CloudSave.new(Session.transport(),true)
func _after_account_load():
	cloud_day = week_day
	if Session.cloud() and Session.upload_now:
		Session.upload_now = false
		_save()
		cloud.flush()
	if Session.mode=="" and Session.transport().configured():
		start_screen = StartScreen.new()
		start_screen.game = self
		add_child(start_screen)
func start_screen_open() -> bool:
	return start_screen!=null and is_instance_valid(start_screen) and start_screen.visible
func _tick_cloud(delta: float):
	cloud.tick(delta)
	if cloud_day!=week_day:
		cloud_day = week_day
		cloud.flush()
func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and entrenador.activo: entrenador._soltar()
	if what==NOTIFICATION_WM_CLOSE_REQUEST or what==NOTIFICATION_APPLICATION_PAUSED: cloud.flush()
# Reloads the scene so the chosen save (guest or account) starts cleanly.
func restart_for_account():
	restarting = true
	if is_inside_tree() and get_tree().current_scene==self: get_tree().reload_current_scene.call_deferred()
# A guest who wants an account goes back to the start screen.
func open_account():
	Session.reset()
	restart_for_account()
func sign_out_account():
	cloud.flush()
	Session.transport().sign_out()
	Session.reset()
	Session.signing_out = true
	restart_for_account()
func _load_save():
	if not SaveFile.read(self): return
	_load_comments()
	if not OS.is_userfs_persistent(): save_notice = "El guardado puede durar solo esta sesión."
