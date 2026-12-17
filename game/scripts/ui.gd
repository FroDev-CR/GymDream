extends "res://scripts/ui_catalogo.gd"

# HUD, opiniones, diálogos, tutorial y ventanas de gestión. El catálogo está
# en ui_catalogo.gd y las ayudas comunes en ui_base.gd.

const Goals = preload("res://scripts/goals.gd")
const HappinessMeter = preload("res://scripts/happiness_meter.gd")
const PieceControls = preload("res://scripts/piece_controls.gd")
const WeekPanel = preload("res://scripts/week_panel.gd")
const BusinessHud = preload("res://scripts/business_hud.gd")
const MenuJugador = preload("res://scripts/menu_jugador.gd")
const GestionPanel = preload("res://scripts/gestion_panel.gd")
const AjustesPanel = preload("res://scripts/ajustes_panel.gd")
const InicioGym = preload("res://scripts/inicio_gym.gd")
const FichasGestion = preload("res://scripts/fichas_gestion.gd")
# Lado de la cruz de la vista y de sus botones.
const CRUZ = 170.0
const CRUZ_BOTON = 50.0
var jugador = MenuJugador.new()
var gestion = GestionPanel.new()
var ajustes = AjustesPanel.new()
var inicio = InicioGym.new()
var fichas_gestion
var taller = preload("res://scripts/taller.gd").new()
var opiniones_dia := -1
var coins_label: Label
var happiness: Control
var history_button: Button
var week_button: Button
var week_panel = WeekPanel.new()
# Calendar of the month's fees.
var business = BusinessHud.new()
var pause_button: Button
var speed_button: Button
var toast_remaining = 0.0
# Notices that wait for the current toast instead of replacing it.
var notice_queue: Array = []
var tutorial_card: Panel
var tutorial_title: Label
var tutorial_text: Label
var tutorial_ok: Button
var day_label: Label
var history: Panel
var history_list: VBoxContainer
var speech = {}
var dialogue: Panel
var dialogue_name: Label
var dialogue_line: Label
var build_button: Button
var storey_bar: Panel
var storey_up: Button
var storey_down: Button
var storey_label: Label
var piece_controls: Panel
var move_button: Button
var rotate_left_button: Button
var rotate_button: Button
var sell_button: Button

func _ready():
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.build()
	add_child(root)
	fichas_gestion = FichasGestion.new(game)
	registrar_seccion("marketing","Marketing",fichas_gestion.marketing)
	registrar_seccion("staff","Personal",fichas_gestion.personal)
	_build_header()
	_crear_horario()
	_construir_catalogo()
	_build_bottom()
	_build_editor()
	_construir_obra()
	_build_dialogue()
	_build_history()
	_build_tutorial()
	week_panel.build(self,root)
	business.build(self,root,Rect2(24+(CRUZ-56)*0.5,-24-CRUZ-66,56,56))
	gestion.construir(self)
	ajustes.construir(self)
	jugador.construir(self,root)
	inicio.construir(self,root)
	taller.preparar(self)
	game.entrenador.montar(self)
	if preload("res://scripts/quality.gd").touch_device() and get_viewport() is Window:
		phone = true
		get_window().size_changed.connect(_phone_layout,CONNECT_DEFERRED)
		_phone_layout()
		root.resized.connect(_phone_controls,CONNECT_DEFERRED)
		_phone_controls.call_deferred()
		root.child_entered_tree.connect(_fit_window,CONNECT_DEFERRED)
		drawer.visibility_changed.connect(_phone_drawer)
	refresh()

var phone := false

# With canvas_items + expand the camera keeps the physical aspect ratio.
# Use fewer logical UI units on a phone, independent of its pixel density.
static func phone_canvas(pixels: Vector2i) -> Vector2i:
	if pixels.x < pixels.y: return Vector2i(640,760)
	return Vector2i(960,560)

func _phone_layout():
	var window = get_window()
	var canvas = phone_canvas(window.size)
	if window.content_scale_size!=canvas: window.content_scale_size = canvas

func _fit_window(node):
	if not is_instance_valid(node) or not node is Control: return
	if node.anchor_left!=0.5 or node.anchor_top!=0.5 or node.anchor_right!=0.5 or node.anchor_bottom!=0.5: return
	if node.size.x<1 or node.size.y<1: return
	var room = (root.size-Vector2(20,20))/node.size
	node.pivot_offset = node.size*0.5
	node.scale = Vector2.ONE*minf(1.0,minf(room.x,room.y))

func _phone_drawer():
	pause_button.get_parent().visible = not drawer.visible
	business.button.visible = not drawer.visible
	storey_bar.visible = not drawer.visible
	shopping.visible = game.build_mode and not drawer.visible

func _phone_controls():
	var narrow = root.size.x<960
	var actions = pause_button.get_parent()
	actions.pivot_offset = Vector2(actions.size.x/2,actions.size.y)
	actions.scale = Vector2.ONE*(1.47 if narrow else 1.24)
	var lift = 106 if narrow else 0
	cupos.scale = Vector2.ONE*1.22
	for control in [history_button,week_button,game.entrenador.acceso,game.get("league_button")]:
		if control is Button:
			control.pivot_offset = Vector2(control.size.x,0)
			control.scale = Vector2(1.17,1.14)
	storey_bar.pivot_offset = Vector2(0,CRUZ)
	storey_bar.scale = Vector2.ONE*1.14
	storey_bar.offset_top = -24-CRUZ-lift
	storey_bar.offset_bottom = -24-lift
	business.button.offset_left = 24+(CRUZ*1.14-56)/2
	business.button.offset_right = business.button.offset_left+56
	business.button.offset_top = -24-CRUZ-92-lift
	business.button.offset_bottom = -24-CRUZ-36-lift
	var shop_lift = 92 if not narrow and root.size.x<1130 else lift
	shopping.offset_top = -92-shop_lift
	shopping.offset_bottom = -24-shop_lift
	shopping.pivot_offset = shopping.size
	shopping.scale = Vector2.ONE*(1.2 if narrow else 1.0)
	toast_panel.offset_top = -184-(190 if narrow else 0)
	toast_panel.offset_bottom = toast_panel.offset_top+46
	# Keep all actions accessible when the right column reaches the bottom.
	history.offset_top = minf(296,root.size.y-412)
	history.offset_bottom = history.offset_top+398
	tutorial_card.pivot_offset = Vector2(300,0)
	tutorial_card.scale = Vector2.ONE*(1.0 if narrow else minf(1.0,(root.size.x-540)/600.0))
	tutorial_card.offset_top = 404 if narrow else 16
	tutorial_card.offset_bottom = tutorial_card.offset_top+72
	var shift = 0 if narrow else 48
	tutorial_card.offset_left = -300+shift
	tutorial_card.offset_right = 300+shift
	var coach_info = game.entrenador.estado.get_parent()
	coach_info.offset_top = 84 if narrow else 16
	coach_info.offset_bottom = coach_info.offset_top+70
	for child in root.get_children(): _fit_window(child)
	_fit_window(inicio.ventana)

func _build_header():
	var coin_chip = panel(root,Vector2.ZERO,Vector2(175,59),UITheme.ACCENT)
	coin_chip.anchor_left = 1
	coin_chip.anchor_right = 1
	coin_chip.offset_top = 20
	coin_chip.offset_bottom = 79
	coin_chip.offset_left = -199
	coin_chip.offset_right = -24
	ClubArt.place(coin_chip,Vector2(9,7),Vector2(42,42),ClubArt.Face.COIN,UITheme.GOLD)
	coins_label = parrafo(coin_chip,"",Vector2(50,3),Vector2(118,29),23,UITheme.ON_ACCENT)
	parrafo(coin_chip,"Monedas de prueba",Vector2(50,32),Vector2(118,20),11,Color("d5e9d6"))
	var meter_card = panel(root,Vector2.ZERO,Vector2(175,100),UITheme.SURFACE)
	_pin_right(meter_card,175,86)
	happiness = HappinessMeter.new()
	happiness.size = meter_card.size
	meter_card.add_child(happiness)
	happiness.setup(label(meter_card,"",Vector2(49,6),12,ink,124),label(meter_card,"",Vector2(136,21),16,accent,38))
	happiness.setup_fame(label(meter_card,"",Vector2(3,54),12,ink,82))
	happiness.setup_clean(label(meter_card,"",Vector2(3,76),12,ink,92))
	history_button = set_icon(button(root,"Opiniones",Vector2.ZERO,Vector2(175,42),open_history),"star",15)
	_pin_right(history_button,175,194)
	week_button = set_icon(button(root,"Tu semana",Vector2.ZERO,Vector2(175,42),func(): week_panel.toggle()),"target",15)
	_pin_right(week_button,175,244)

func _build_bottom():
	var actions = panel(root,Vector2.ZERO,Vector2(387,60),accent)
	actions.anchor_top = 1
	actions.anchor_bottom = 1
	actions.offset_top = -84
	actions.offset_bottom = -24
	actions.anchor_left = 0.5
	actions.anchor_right = 0.5
	actions.offset_left = -194
	actions.offset_right = 193
	day_label = parrafo(actions,"",Vector2(6,0),Vector2(137,58),15,UITheme.ON_ACCENT)
	pause_button = set_icon(button(actions,"",Vector2(147,9),Vector2(42,42),game.toggle_pause),"pause",18)
	speed_button = button(actions,"1×",Vector2(193,9),Vector2(48,42),game.toggle_speed)
	build_button = set_icon(button(actions,"Construir",Vector2(249,9),Vector2(123,42),func():
		if game.active_floor==2: game.switch_floor(1)
		else: game.toggle_build_mode(),true),"wrench",16)
	gold_action(build_button)
	toast_panel = panel(root,Vector2(413,-153),Vector2(510,46),accent)
	toast_panel.anchor_top = 1
	toast_panel.anchor_bottom = 1
	toast_panel.anchor_left = 0.5
	toast_panel.anchor_right = 0.5
	toast_panel.offset_left = -255
	toast_panel.offset_right = 255
	toast_panel.offset_top = -184
	toast_panel.offset_bottom = -138
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label = label(toast_panel,"",Vector2(12,12),13,Color("fff4df"),486)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.visible = false

func _build_editor():
	# Cruz de la vista: arriba y abajo cambian de piso, a los lados se gira.
	storey_bar = panel(root,Vector2.ZERO,Vector2.ONE*CRUZ,UITheme.SURFACE)
	storey_bar.anchor_top = 1
	storey_bar.anchor_bottom = 1
	storey_bar.offset_left = 24
	storey_bar.offset_right = 24+CRUZ
	storey_bar.offset_top = -24-CRUZ
	storey_bar.offset_bottom = -24
	storey_bar.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	storey_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var medio = (CRUZ-CRUZ_BOTON)*0.5
	var borde = 9.0
	storey_up = _boton_cruz("arrowUp",Vector2(medio,borde),func(): game.switch_floor(game.active_floor+1))
	storey_down = _boton_cruz("arrowDown",Vector2(medio,CRUZ-CRUZ_BOTON-borde),func(): game.switch_floor(game.active_floor-1))
	_boton_cruz("arrowLeft",Vector2(borde,medio),func(): game.girar_vista(-1)).tooltip_text = "Girar la vista a la izquierda (Q)"
	_boton_cruz("arrowRight",Vector2(CRUZ-CRUZ_BOTON-borde,medio),func(): game.girar_vista(1)).tooltip_text = "Girar la vista a la derecha (E)"
	storey_label = label(storey_bar,"PB",Vector2(medio,CRUZ*0.5-12),16,accent,CRUZ_BOTON)
	storey_label.hide()
	piece_controls = PieceControls.new()
	piece_controls.build(self,root)
	move_button = piece_controls.move_button
	rotate_left_button = piece_controls.rotate_left_button
	rotate_button = piece_controls.rotate_button
	sell_button = piece_controls.sell_button

func _boton_cruz(icono: String, pos: Vector2, accion: Callable) -> Button:
	return set_icon(button(storey_bar,"",pos,Vector2.ONE*CRUZ_BOTON,accion,true),icono,28)

func _build_tutorial():
	tutorial_card = panel(root,Vector2(-300,20),Vector2(600,72),UITheme.SURFACE)
	tutorial_card.anchor_left = 0.5
	tutorial_card.anchor_right = 0.5
	tutorial_card.offset_left = -300
	tutorial_card.offset_right = 300
	var stripe = Panel.new()
	stripe.position = Vector2(0,0)
	stripe.size = Vector2(7,72)
	var stripe_style = StyleBoxFlat.new()
	stripe_style.bg_color = UITheme.CORAL
	stripe_style.corner_radius_top_left = 20
	stripe_style.corner_radius_bottom_left = 20
	stripe.add_theme_stylebox_override("panel",stripe_style)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_card.add_child(stripe)
	tutorial_title = label(tutorial_card,"",Vector2(20,8),14,accent,396)
	tutorial_text = label(tutorial_card,"",Vector2(20,32),12,ink,396)
	tutorial_ok = set_icon(button(tutorial_card,"Entendido",Vector2(420,15),Vector2(96,42),func(): game.tutorial_event("review_read"),true),"checkmark",14)
	button(tutorial_card,"Saltar",Vector2(522,15),Vector2(66,42),func(): game.skip_tutorial())

func _refresh_tutorial():
	var current = game.tutorial.current()
	tutorial_card.visible = not current.is_empty() and not drawer.visible and not game.build_mode and root.find_child("Festejo",false,false)==null
	if current.is_empty(): return
	tutorial_title.text = "Tutorial "+str(game.tutorial.step+1)+"/"+str(game.tutorial.STEPS.size())+" · "+str(current.title)
	tutorial_text.text = str(current.text)
	if current.id=="complete_goal": tutorial_text.text += " "+_next_goal_hint()
	tutorial_ok.visible = current.id=="read_review"

# Goals have no panel: the tutorial names one pending goal so the player
# knows what the weekly notice will reward.
func _next_goal_hint() -> String:
	for goal in game.sim.goals:
		if not goal.done and not goal.failed: return "Ahora: "+Goals.describe(goal)+"."
	return ""

func close_active_panel() -> bool:
	for abierta in ventanas+[jugador.menu,history,week_panel]:
		if not abierta.visible: continue
		abierta.hide()
		return true
	if not drawer.visible: return false
	close_drawer()
	return true

func _build_history():
	history = panel(root,Vector2.ZERO,Vector2(355,398),UITheme.SURFACE)
	_pin_right(history,355,296)
	club_sign(history,"Opiniones de hoy",Vector2(345,42),"star")
	set_icon(button(history,"",Vector2(305,10),Vector2(34,34),history.hide),"cross",14)
	var scroll = ScrollContainer.new()
	scroll.position = Vector2(16,58)
	scroll.size = Vector2(324,324)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	history.add_child(scroll)
	history_list = VBoxContainer.new()
	history_list.custom_minimum_size.x = 298
	history_list.add_theme_constant_override("separation",8)
	scroll.add_child(history_list)
	history.hide()

func open_history():
	if history.visible:
		history.hide()
		return
	close_drawer()
	cerrar_ventanas()
	history.show()
	refresh_history()

func refresh_history():
	for child in history_list.get_children():
		history_list.remove_child(child)
		child.queue_free()
	opiniones_dia = game.sim.today()
	var opiniones: Array = game.opiniones_de_hoy()
	if opiniones.is_empty():
		var empty = Label.new()
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.text = "Hoy todavía nadie opinó. Las opiniones aparecen después de cada visita."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_color_override("font_color",muted)
		history_list.add_child(empty)
	for entry in opiniones: _opinion(entry)

# La tarjeta crece con el texto, así nunca se sale.
func _opinion(entry: Dictionary):
	const ANCHO = 298.0
	var alto = ceilf(alto_texto(str(entry.line),ANCHO-24,14))+6
	var card = panel(history_list,Vector2.ZERO,Vector2(ANCHO,alto+42),UITheme.CARD)
	card.custom_minimum_size = Vector2(ANCHO,alto+42)
	label(card,str(entry.name)+" · "+str(entry.date),Vector2(12,7),12,accent,ANCHO-24)
	parrafo(card,str(entry.line),Vector2(12,28),Vector2(ANCHO-24,alto),14,ink)

func visitor_says(id: String,line: String):
	if speech.has(id): speech[id].card.queue_free()
	var alto = maxf(74,ceilf(alto_texto(line,222,13))+36)
	var card = panel(root,Vector2.ZERO,Vector2(248,alto),UITheme.SURFACE)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tail = Polygon2D.new()
	tail.polygon = PackedVector2Array([Vector2(108,alto-3),Vector2(125,alto+11),Vector2(132,alto-3)])
	tail.color = UITheme.SURFACE
	card.add_child(tail)
	label(card,str(Content.person(id).name),Vector2(13,7),12,accent,222)
	var message = label(card,line,Vector2(13,25),13,ink,222)
	message.set_deferred("size",Vector2(222,alto-31))
	speech[id] = {"card":card,"seconds":6.0}
	_position_speech(id)
	if history.visible: refresh_history()

func _position_speech(id: String):
	var person = game.customer_nodes[id]
	var card = speech[id].card
	card.visible = person.visible and not game.build_mode and game.inspected_person.is_empty() and not history.visible
	if card.visible:
		var head = game.camera.unproject_position(person.global_position+Vector3.UP*1.82)
		card.position = Vector2(clampf(head.x-125,6,root.size.x-254),maxf(6,head.y-card.size.y-11))

func clear_speech():
	for entry in speech.values(): entry.card.queue_free()
	speech.clear()
	history.hide()

func _build_dialogue():
	dialogue = panel(root,Vector2(300,200),Vector2(310,134),UITheme.SURFACE)
	var tail = Polygon2D.new()
	tail.color = UITheme.SURFACE
	tail.polygon = PackedVector2Array([Vector2(143,130),Vector2(155,147),Vector2(167,130)])
	dialogue.add_child(tail)
	dialogue_name = label(dialogue,"Sofía",Vector2(17,12),20,accent,236)
	dialogue_line = label(dialogue,"",Vector2(17,47),17,ink,273)
	set_icon(button(dialogue,"",Vector2(265,9),Vector2(34,34),func(): game.close_inspection()),"cross",14)
	dialogue.visible = false

func show_dialogue(id: String, line: String):
	var profile = Content.person(id)
	dialogue_name.text = str(game.Recepcion.EQUIPO.get(game.de_turno,{}).get("nombre","Recepción"))+" · recepción" if id=="vale" else str(profile.name)+" · "+str(profile.trait)
	ajustar_linea(dialogue_name,236,20)
	dialogue_line.text = "“"+line+"”"
	dialogue.visible = true

func hide_dialogue():
	dialogue.visible = false

func position_dialogue(head: Vector2):
	var extent = root.get_viewport_rect().size
	dialogue.position = Vector2(clampf(head.x-155,10,extent.x-320),clampf(head.y-155,8,extent.y-146))

# Preguntas de un gimnasio nuevo: solo en la partida real, no en pruebas
# ni capturas que arman su propia escena.
func inicio_abierto() -> bool:
	return inicio.visible

func refresh():
	game.entrenador.refrescar()
	_horario()
	var piso = game.active_floor
	storey_up.disabled = not game.has_upper_floor or piso==2 or (piso==1 and not (game.salon.comprado and game.has_stairs()))
	storey_up.tooltip_text = ("Subir al segundo piso" if game.has_upper_floor else "Todavía no tenés segundo piso") if piso==0 else "Salón de eventos · Piso 3"
	storey_down.tooltip_text = "Bajar al segundo piso" if piso==2 else "Bajar a la planta baja"
	storey_down.disabled = piso<=0
	storey_label.text = ["PB","P2","P3"][piso]
	build_button.text = "Piso 2" if piso==2 else ("Listo" if game.build_mode else "Construir")
	build_button.icon = load(ICON_DIR+("arrowDown" if piso==2 else ("checkmark" if game.build_mode else "wrench"))+".png")
	piece_controls.refresh()
	refrescar_catalogo()
	pause_button.disabled = game.build_mode
	coins_label.text = str(game.coins)
	ajustar_linea(coins_label,116,23)
	var mood = game.client_happiness()
	happiness.show_value(int(mood.value),bool(mood.from_visits))
	happiness.show_fame(float(game.sim.fame),float(game.sim.fame_trend))
	happiness.show_clean(game.sim.limpieza.nivel())
	if history.visible and opiniones_dia!=game.sim.today(): refresh_history()
	# The open drawer covers this column; hide it instead of showing a sliver.
	happiness.get_parent().visible = not drawer.visible
	history_button.visible = not drawer.visible
	week_button.visible = not drawer.visible
	week_button.text = "Tu semana · %d/%d" % [week_panel.done_count(),Goals.GOALS_PER_WEEK]
	week_panel.refresh()
	business.refresh()
	if phone: _phone_drawer()
	gestion.actualizar()
	ajustes.actualizar()
	jugador.actualizar()
	day_label.text = "%s %d · %s"%[Content.DAYS[game.week_day],BusinessHud.Billing.day_of_month(game.sim.today()),Content.clock(game.day_clock)]
	ajustar_linea(day_label,135,15)
	# Gold while the empty club's clock hurries to the next appointment.
	var day_color = UITheme.GOLD if game.rushing() and not game.paused else UITheme.ON_ACCENT
	if day_label.get_theme_color("font_color")!=day_color: day_label.add_theme_color_override("font_color",day_color)
	pause_button.icon = load(ICON_DIR+("forward" if game.paused else "pause")+".png")
	pause_button.tooltip_text = "Seguir" if game.paused else "Pausar"
	speed_button.text = str(int(game.speed))+"×"
	speed_button.tooltip_text = "Cambiar velocidad (1×, 2×, 3×)"
	_refresh_tutorial()
	ajustar_textos()

func toast(message: String):
	toast_label.text = message
	var alto = maxf(46,ceilf(alto_texto(message,486,13))+26)
	toast_panel.offset_top = toast_panel.offset_bottom-alto
	toast_label.size = Vector2(486,alto-24)
	if not toast_panel.visible:
		toast_panel.modulate.a = 0.0
		var tween = create_tween()
		tween.tween_property(toast_panel,"modulate:a",1.0,0.18)
	toast_panel.visible = true
	toast_remaining = 4.0

# Shows the message after the current toast, so rewards are not missed.
func notify(message: String):
	if toast_panel.visible: notice_queue.append(message)
	else: toast(message)

func _process(delta):
	# Aquí la escena ya terminó de armarse: se sabe si hay que iniciar sesión.
	if game.nombre_pendiente and get_tree().current_scene==game and not game.start_screen_open(): inicio.abrir()
	for id in speech.keys():
		if not game.paused: speech[id].seconds -= delta
		if speech[id].seconds<=0 or not game.customer_nodes[id].visible:
			speech[id].card.queue_free()
			speech.erase(id)
		else: _position_speech(id)
	piece_controls.follow()
	jugador.avanzar(delta)
	if toast_remaining > 0:
		toast_remaining -= delta
		if toast_remaining <= 0:
			toast_panel.visible = false
			if not notice_queue.is_empty(): toast(notice_queue.pop_front())

# Abre una ventana centrada; siempre hay una sola abierta.
func abrir_ventana(panel_centrado: Panel):
	close_drawer()
	cerrar_ventanas()
	panel_centrado.show()
	refresh()

func open_settings():
	abrir_ventana(ajustes.ventana)

# Closes every HUD window, so only one is open at a time.
func cerrar_ventanas():
	for abierta in ventanas+[jugador.menu,history,week_panel]:
		if abierta!=null: abierta.hide()

var horario: Panel
var resumen: Label
var opciones := []
var avance: ColorRect
var carril: ColorRect

func _crear_horario():
	horario = panel(root,Vector2.ZERO,Vector2(378,124))
	horario.anchor_left = 0.5
	horario.anchor_right = 0.5
	horario.offset_left = -189
	horario.offset_right = 189
	horario.offset_top = 18
	horario.offset_bottom = 142
	parrafo(horario,"Salón de eventos  ·  Piso 3",Vector2(8,8),Vector2(362,26),19,accent)
	resumen = parrafo(horario,"",Vector2(8,35),Vector2(362,25),14,ink)
	for tipo in game.salon.CLASES:
		var opcion = button(horario,tipo,Vector2(14+179*opciones.size(),66),Vector2(171,43),game.salon.iniciar.bind(game,tipo),true)
		if opciones.is_empty(): gold_action(opcion)
		opciones.append(opcion)
	carril = ColorRect.new()
	carril.position = Vector2(24,68)
	carril.size = Vector2(330,5)
	carril.color = Color("dacbad")
	horario.add_child(carril)
	avance = ColorRect.new()
	avance.color = accent
	carril.add_child(avance)

func _horario():
	horario.visible = game.active_floor==2
	if not horario.visible: return
	var salon = game.salon
	var libre = salon.disponible(game)
	for boton in opciones: boton.visible = libre
	carril.visible = salon.en_curso()
	horario.size.y = 124 if libre else (88 if carril.visible else 71)
	if libre:
		resumen.text = "1 clase diaria  ·  60 min  ·  %d entradas de %d monedas"%[salon.demanda(game),salon.ENTRADA]
	elif salon.en_curso():
		avance.size = Vector2(330*clampf(1.0-(salon.fin-game.sim.day_clock)/salon.DURACION,0,1),5)
		resumen.text = "%s  ·  %d asistentes  ·  %s"%[salon.clase,salon.cupos,"En pausa" if game.paused else "Termina a las "+Content.clock(salon.fin)]
	elif salon.dia==game.sim.today():
		resumen.text = "%s  ·  +%d monedas  ·  Nueva clase mañana"%[salon.clase,salon.cupos*salon.ENTRADA]
	else:
		resumen.text = "Último inicio a las 21:00  ·  Volvé mañana"
