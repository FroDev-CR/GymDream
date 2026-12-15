extends Panel

# Small floating controls beside the piece selected in build mode: its name,
# quarter turns, move and sell. While a piece is being placed they offer the
# turns and a cancel button, and the name turns into the placement state.

const UITheme = preload("res://scripts/ui_theme.gd")
const Content = preload("res://scripts/content.gd")
const LIFT = 1.55
const MARGIN = 8.0
const ROW_Y = 30.0

var ui
var game
var title: Label
var rotate_left_button: Button
var move_button: Button
var rotate_button: Button
var sell_button: Button
var traslado: Button
var guardar: Button
var cancel_button: Button
var confirmar: Button
var reiniciar: Button
var acabados: Button
var tienda = preload("res://scripts/tienda_pieles.gd").new()

var conectar: Button

func build(owner_ui, parent: Control):
	ui = owner_ui
	game = owner_ui.game
	add_theme_stylebox_override("panel",UITheme.panel_style(UITheme.SURFACE,12))
	parent.add_child(self)
	title = ui.label(self,"",Vector2(10,4),13,ui.ink,250)
	rotate_left_button = ui.set_icon(ui.button(self,"",Vector2(8,ROW_Y),Vector2(40,38),func(): game.rotate_selected(1)),"arrowLeft",15)
	rotate_left_button.tooltip_text = "Girar 90° a la izquierda"
	move_button = ui.button(self,"Mover",Vector2(52,ROW_Y),Vector2(74,38),func(): game.move_selected(),true)
	rotate_button = ui.set_icon(ui.button(self,"",Vector2(130,ROW_Y),Vector2(40,38),func(): game.rotate_selected(-1)),"arrowRight",15)
	rotate_button.tooltip_text = "Girar 90° a la derecha"
	sell_button = ui.set_icon(ui.button(self,"",Vector2(174,ROW_Y),Vector2(92,38),func(): game.sell_selected()),"trashcan",14)
	sell_button.add_theme_font_size_override("font_size",13)
	traslado = ui.button(self,"",Vector2(132,74),Vector2(136,34),game.trasladar_seleccion)
	guardar = ui.button(self,"Guardar",Vector2(8,74),Vector2(120,34),game.guardar_seleccion)
	cancel_button = ui.set_icon(ui.button(self,"",Vector2(52,ROW_Y),Vector2(74,38),func(): game.cancel_placement()),"cross",14)
	cancel_button.tooltip_text = "Cancelar"
	cancel_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	acabados = ui.button(self,"Acabados",Vector2(8,74),Vector2(162,34),func(): tienda.abrir(ui))
	acabados.add_theme_font_size_override("font_size",14)
	confirmar = ui.button(self,"Construir",Vector2(178,ROW_Y),Vector2(130,38),_confirmar,true)
	ui.gold_action(confirmar)
	reiniciar = ui.button(self,"Reiniciar trazo",Vector2(8,74),Vector2(146,36),game.gestos.deshacer)
	conectar = ui.button(self,"Seleccionar pared conectada",Vector2(8,0),Vector2(264,34),game.alternar_conjunto)
	conectar.add_theme_font_size_override("font_size",14)
	visible = false

# World point the controls float over, or null when nothing is selected.
func _confirmar():
	if ui.exterior.tipo!="": ui.exterior.confirmar()
	else: game.gestos.confirmar()

func _anchor():
	if not game.build_mode or game.floor_paint>=0: return null
	if not game.selected_decor.is_empty():
		return game.ghost.global_position if is_instance_valid(game.ghost) else null
	if ui.exterior.tipo!="": return ui.exterior.modelo.global_position
	if ui.exterior.elegido!="": return game.nodos_paseo[ui.exterior.elegido].global_position
	if game.muro_base!="": return game.punto_muro-Vector3.UP*0.35
	if game.reloj.elegido: return game.reloj.soporte().global_position-Vector3.UP*0.75 if game.reloj.soporte().visible else null
	var item = game._item_by_id(game.selected_item_id)
	if not item.is_empty(): return game._item_position(item)
	if game.selected_fixture=="letrero": return game.sign_label.global_position-Vector3.UP*0.75
	if not game.selected_fixture.is_empty(): return game._fixture_position(game.selected_fixture)
	return null

func refresh():
	tienda.comprobar()
	conectar.hide()
	acabados.visible = game.clave_pieza()!=""
	var anchor = _anchor()
	visible = anchor!=null and not ui.drawer.visible and not (is_instance_valid(tienda.panel) and tienda.panel.visible)
	if not visible: return
	if ui.exterior.tipo!="" or ui.exterior.elegido!="":
		_paseo()
		return
	if game.muro_base!="":
		title.text = "Perímetro · 4 lados" if game.perimetro_entero else "Pared "+game.muro_base.to_lower()+" · edificio"
		title.add_theme_color_override("font_color",ui.ink)
		ui.ajustar_linea(title,250,14)
		for b in [rotate_left_button,rotate_button,move_button,cancel_button,confirmar,reiniciar,sell_button,guardar,traslado]: b.hide()
		conectar.show()
		conectar.text = "Sólo esta pared" if game.perimetro_entero else "Todo el perímetro de esta planta"
		conectar.position.y = 31
		acabados.position = Vector2(8,70)
		acabados.size.x = 264
		size = Vector2(280,112)
		return
	confirmar.visible = game.gestos.activo()
	reiniciar.visible = confirmar.visible and game.trazando()
	for boton in [rotate_left_button,rotate_button]: boton.visible = not game.reloj.elegido
	if game.reloj.elegido:
		_refresh_clock()
		return
	var placing = not game.selected_decor.is_empty()
	var item = game._item_by_id(game.selected_item_id)
	var kind = game.selected_decor if placing else (str(item.kind) if not item.is_empty() else game.selected_fixture)
	var turns = game.placement_turns if placing else (int(item.get("turns",0)) if not item.is_empty() else (0 if kind in game.Murales.TIPOS else int(game._fixture_data(kind).turns)))
	var footprint = Content.tile_size(kind,turns)
	var name = str(Content.construction_spec(kind).get("name",kind))
	if kind=="bike": name = str(Content.bike(game.selected_model if placing else str(item.get("model","kora"))).name)
	if kind in Content.MACHINE_KINDS and kind!="bike" and (placing or not item.is_empty()):
		name = Content.nombre_equipo(kind,game.selected_model if placing else item.get("model",""))
	if placing: title.text = name+(" · tocá para soltar" if game.ghost_valid else " · no cabe aquí")
	else: title.text = name+" · %d × %d" % [footprint.x,footprint.y]
	for boton in [rotate_left_button,rotate_button]: boton.disabled = kind in game.Murales.TIPOS or not game.conjunto.is_empty() or kind=="door" or game.celdas_muro.size()>1
	title.add_theme_color_override("font_color",UITheme.CORAL if placing and not game.ghost_valid and not (game.trazando() and game.inicio_muro.x<0) else ui.ink)
	move_button.visible = not placing
	cancel_button.visible = placing
	var inicial = game.repuesto()
	var sellable = not placing and (not inicial.is_empty() or game.can_sell(item))
	sell_button.visible = sellable
	if sellable: sell_button.text = "+"+str(game.sell_value(inicial if not inicial.is_empty() else item))
	guardar.visible = not placing and (not item.is_empty() or not inicial.is_empty())
	traslado.visible = guardar.visible and game.has_stairs()
	traslado.disabled = not item.is_empty() and game._item_in_use(item)
	traslado.text = "Subir al piso 2" if game.active_floor==0 else "Bajar a planta baja"
	if not game.conjunto.is_empty():
		title.text = "Pared conectada · %d piezas"%game.conjunto.size()
		traslado.hide()
		if sellable: sell_button.text = "+"+str(game.valor_conjunto())
	if confirmar.visible:
		var marcado = game.gestos.fijado
		var linea = game.trazando()
		var precio = game.coste_muro() if linea else (0 if game.trasladando_inicial!="" or game.inventory_index>=0 or game.moving_item_id>=0 else Content.price(kind))
		confirmar.disabled = not marcado or not game.ghost_valid or precio>game.coins
		confirmar.text = "Construir" if linea else "Colocar"
		reiniciar.disabled = game.inicio_muro.x<0
		if kind in game.Murales.TIPOS and (not marcado or not game.ghost_valid): title.text = "Tocá una pared a la altura deseada" if not marcado else "Buscá un tramo de pared libre"
		elif game.desplazando: title.text = "Tocá el destino de la pared" if not marcado or game.ghost_valid else "La pared no cabe en ese lugar"
		elif kind=="door" and (not marcado or not game.ghost.visible):
			title.text = "Tocá una pared de 3 paneles o más"
		elif not marcado:
			title.text = "Tocá el inicio" if linea else "Tocá para ubicar la pieza"
			if linea and game.inicio_muro.x>=0: title.text = "Tocá el final del tramo"
			title.text += "  ·  Arrastrá para mover la vista"
		elif precio>game.coins: title.text = "Faltan %d monedas"%(precio-game.coins)
		elif not game.ghost_valid: title.text = "Sin espacio o paso bloqueado · Tocá otro lugar"
		elif linea:
			var cantidad = game.celdas_muro.size()
			title.text = ("1 casilla" if cantidad==1 else "%d casillas"%cantidad)+"  ·  %d monedas  ·  Tocá para ajustar"%precio
		elif kind=="door" and not game._paneles_puerta(game.ghost_cell).is_empty():
			title.text = "Paneles al inventario  ·  %d monedas"%precio
		else: title.text = name+("  ·  %d monedas"%precio if precio>0 else "")
		title.add_theme_color_override("font_color",UITheme.CORAL if marcado and confirmar.disabled else ui.ink)
		title.size.x = 296
		ui.ajustar_linea(title,296,14)
		for b in [rotate_left_button,rotate_button,cancel_button]: b.position.y = ROW_Y
		acabados.position = Vector2(161 if linea else 8,74)
		acabados.size.x = 147 if linea else 300
		size = Vector2(316,118 if linea or acabados.visible else 76)
		return
	acabados.position.x = 8
	var ancho = 280 if traslado.visible or sellable else 178
	title.size.x = ancho-20
	ui.ajustar_linea(title,ancho-20,13)
	var extra = maxi(0,ceili(title.get_minimum_size().y)-22)
	for primera in [move_button,cancel_button,rotate_left_button,rotate_button,sell_button]: primera.position.y = ROW_Y+extra
	for segunda in [guardar,traslado]: segunda.position.y = 74+extra
	var alto = (116 if guardar.visible else 76)+extra
	acabados.position.y = alto-2
	acabados.size.x = ancho-16
	size = Vector2(ancho,alto+(40 if acabados.visible else 0))
	if not placing and kind in ["partition","glass_wall","door"]:
		conectar.text = "Seleccionar pared conectada" if game.conjunto.is_empty() else "Sólo esta pieza"
		conectar.position.y = size.y-3
		conectar.show()
		size.y += 40

# El reloj original conserva el arrastre libre de las partidas anteriores.
func _refresh_clock():
	var placing = game.reloj.moviendo
	title.text = ("Reloj · no cabe aquí" if not game.reloj.valido else "Reloj · tocá la pared") if placing else "Reloj de pared"
	title.add_theme_color_override("font_color",UITheme.CORAL if not game.reloj.valido else ui.ink)
	move_button.visible = not placing
	cancel_button.visible = placing
	sell_button.visible = not placing
	sell_button.text = "+"+str(game.sell_value(game.repuesto()))
	guardar.visible = not placing
	traslado.visible = not placing and game.has_stairs()
	traslado.disabled = false
	traslado.text = "Subir al piso 2"
	guardar.position.y = 74
	traslado.position.y = 74
	sell_button.position.y = ROW_Y
	move_button.position.y = ROW_Y
	cancel_button.position.y = ROW_Y
	title.size.x = 158
	ui.ajustar_linea(title,158,13)
	size = Vector2(178,76) if placing else Vector2(280,116)

func _paseo():
	var e = ui.exterior
	var colocando = e.tipo!=""
	var dato = game.Frente.PIEZAS[e.tipo if colocando else game.frente[e.elegido]]
	var coste = e.precio() if colocando else 0
	title.text = dato.nombre+" · Exterior"
	if colocando:
		title.text = "Tocá el paseo para ubicar" if e.valido else "Sin espacio · Probá otro lugar"
		if coste>game.coins: title.text = "Faltan %d monedas"%(coste-game.coins)
	title.add_theme_color_override("font_color",UITheme.CORAL if colocando and not e.valido else ui.ink)
	title.size.x = 292 if colocando else 258
	ui.ajustar_linea(title,int(title.size.x),14)
	for b in [rotate_left_button,rotate_button,move_button,cancel_button,sell_button]:
		b.position.y = ROW_Y
		b.visible = b in [rotate_left_button,rotate_button] or (b==cancel_button)==colocando
		b.disabled = false
	sell_button.text = "+%d"%floori(dato.precio*game.SELL_REFUND_RATE)
	guardar.visible = not colocando
	guardar.position.y = 74
	traslado.hide()
	reiniciar.hide()
	acabados.position = Vector2(132,74)
	acabados.size.x = 134
	confirmar.visible = colocando
	confirmar.text = "Colocar · %d"%coste if coste>0 else "Colocar"
	confirmar.disabled = not e.valido or coste>game.coins
	size = Vector2(316,76) if colocando else Vector2(278,116)

func follow():
	if not visible: return
	var anchor = _anchor()
	if anchor==null: return
	var extent = ui.root.size
	# Al colocar, el ratón arrastra la pieza. Dejar los controles quietos
	# permite alcanzarlos sin perseguir el panel con el cursor.
	if not game.selected_decor.is_empty() or ui.exterior.tipo!="":
		position = Vector2(extent.x-size.x-24,extent.y-size.y-104)
		return
	var screen = game.camera.unproject_position(anchor+Vector3.UP*LIFT)
	position = Vector2(clampf(screen.x-size.x*0.5,MARGIN,extent.x-size.x-MARGIN),clampf(screen.y-size.y,MARGIN,extent.y-size.y-MARGIN))
