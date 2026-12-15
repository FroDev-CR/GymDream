extends Control

# El plano dorado representa sólo el terreno de la próxima compra.
const UITheme = preload("res://scripts/ui_theme.gd")
const SLIDE = 36.0

var ui
var game
var cards: Dictionary = {}
var expansion_buy: Button
var storey_buy: Button
var shown = false

func build(owner_ui, parent: Control):
	ui = owner_ui
	game = owner_ui.game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(549,468)
	position = Vector2(16,96)
	parent.add_child(self)
	expansion_buy = _card("expansion",0,"Ampliar a lo ancho",_draw_plan.bind(false))
	var fondo = _card("fondo",1,"Ampliar al fondo",_draw_plan.bind(true))
	fondo.pressed.connect(func(): game.expand_gym(true))
	storey_buy = _card("storey",2,"Segundo piso",_draw_storey)
	expansion_buy.pressed.connect(func(): game.expand_gym())
	# Once bought, the same card places the stairs that came with it.
	storey_buy.pressed.connect(_storey_pressed)
	visible = false

func _storey_pressed():
	if game.has_stairs():
		if game.salon.comprado: game.switch_floor(2)
		else: game.comprar_salon()
	elif game.has_upper_floor: game.place_stairs()
	else: game.build_upper_floor()

func _card(id: String, column: int, title: String, painter: Callable) -> Button:
	var card = preload("res://scripts/tarjetas.gd").crear(ui,self,{"titulo":title,"dibujo":func(lienzo): lienzo.name = "Plano"; lienzo.draw.connect(func(): painter.call(lienzo))})
	card.position = Vector2(column*187,0)
	var parts = card.get_meta("partes")
	cards[id] = {"card":card,"art":card.get_node("Plano"),"chip":parts.chip,"state":parts.etiqueta,"detail":parts.detalle,"buy":parts.boton}
	parts.chip.show()
	return parts.boton

# Slides the two cards up, one after the other.
func open():
	if shown: return
	shown = true
	visible = true
	for id in cards:
		var card: Control = cards[id].card
		var delay = 0.07 if id=="storey" else 0.0
		card.modulate.a = 0.0
		var destino = 0.0
		card.position.y = destino+SLIDE
		var tween = card.create_tween().set_parallel(true)
		tween.tween_property(card,"position:y",destino,0.28).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(card,"modulate:a",1.0,0.2).set_delay(delay)

func close():
	shown = false
	visible = false

# A short bounce and a warm flash on the card that was just bought.
func celebrate(id: String):
	if not cards.has(id): return
	var card: Control = cards[id].card
	card.scale = Vector2.ONE
	card.modulate = Color(1.18,1.1,0.86)
	var tween = card.create_tween()
	tween.tween_property(card,"scale",Vector2.ONE*1.06,0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(card,"scale",Vector2.ONE,0.32).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(card,"modulate",Color.WHITE,0.4)
	cards[id].art.queue_redraw()

func refresh():
	if not is_instance_valid(expansion_buy): return
	var grid = game.grid_size()
	for id in ["expansion","fondo"]:
		var etapa = game.etapas_fondo if id=="fondo" else game.expansion_stage
		var maximo = game.COSTES_OBRA.size()
		if etapa==maximo:
			_show(id,"Comprado","%d × %d casillas por planta" % [grid.x,grid.y],"Completo",true,true)
			continue
		var precio = game.COSTES_OBRA[etapa]
		var nuevo = grid+game.COLUMNS_PER_EXPANSION*(Vector2i.DOWN if id=="fondo" else Vector2i.RIGHT)
		var detalle = "+%d casillas  ·  %d × %d\nEtapa %d de %d" % [nuevo.x*nuevo.y-grid.x*grid.y,nuevo.x,nuevo.y,etapa+1,maximo]
		_show(id,"Disponible" if game.coins>=precio else "Bloqueado",detalle,_price_text(precio),game.coins<precio,game.coins>=precio)
	var storey_price = int(game.Upper.PRICE)
	cards.storey.card.get_meta("partes").titulo.text = "Salón · Piso 3" if game.has_stairs() else "Segundo piso"
	if game.has_upper_floor and not game.has_stairs():
		_show("storey","Falta escalera","Colocá las escaleras en la planta baja: ahí estará la entrada","Colocar escaleras",false,true)
	elif game.has_upper_floor:
		var precio = game.salon.PRECIO
		var habilitado = game.sim.level>=game.Content.NIVEL_SALON
		if game.salon.comprado:
			_show("storey","Comprado","Una clase diaria de zumba o pilates","Ir al salón",false,true)
		else:
			var listo = habilitado and game.coins>=precio
			_show("storey","Nivel %d"%game.Content.NIVEL_SALON if not habilitado else ("Disponible" if listo else "Falta saldo"),"Zumba y pilates con entradas por clase",_price_text(precio),not listo,listo)
	else:
		_show("storey","Disponible" if game.coins>=storey_price else "Bloqueado","Una planta completa del mismo ancho que el local",_price_text(storey_price),game.coins<storey_price,game.coins>=storey_price)

func _price_text(price: int) -> String:
	return "Comprar · %d" % price if game.coins>=price else "Faltan %d" % (price-game.coins)

func _show(id: String, state: String, detail: String, action: String, disabled: bool, open_state: bool):
	var entry = cards[id]
	entry.state.text = state
	entry.chip.add_theme_stylebox_override("panel",ui.style(UITheme.ACCENT if open_state and state!="Comprado" else (UITheme.GOLD.darkened(0.25) if state=="Comprado" else UITheme.MUTED),8))
	entry.detail.text = detail
	entry.detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.buy.text = action
	entry.chip.size.x = 14+entry.state.get_theme_font("font").get_string_size(state,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
	entry.buy.disabled = disabled
	if entry.get("drawn","")!=state+detail:
		entry.drawn = state+detail
		entry.art.queue_redraw()

func _draw_plan(art: Control, fondo: bool):
	# Misma maqueta en ambas fichas, vista desde la entrada.
	art.draw_rect(Rect2(Vector2.ZERO,art.size),Color("e2ecef"))
	var origen = Vector2(74,24) if fondo else Vector2(70,17)
	var etapa = game.etapas_fondo if fondo else game.expansion_stage
	var inicio = Vector3(0,0,-2.8) if fondo else Vector3(8,0,0)
	var a = Vector3(8 if fondo else 3.4,0,0)
	var b = Vector3(0,0,2.8 if fondo else 6)
	art.draw_colored_polygon(_face(origen,Vector3(-0.8,0,-0.8),Vector3(9.6,0,0),Vector3(0,0,7.6)),Color("afcba9"))
	if etapa<game.COSTES_OBRA.size():
		art.draw_colored_polygon(_face(origen,inicio,a,b),UITheme.GOLD)
		for lado in [a,b]:
			art.draw_line(_iso(origen,inicio+a+b-lado),_iso(origen,inicio+a+b),Color("be7930"),1.6,true)
	_block(art,origen,Vector3.ZERO,Color("f5e8cf"),Color("e5ccaa"),Color("f2e4c9"),true)
	if etapa>=game.COSTES_OBRA.size(): return
	var centro = _iso(origen,Vector3(4,0,0) if fondo else Vector3(8,0,3))
	var dir = Vector2(1,-0.5 if fondo else 0.5).normalized()
	var normal = dir.orthogonal()
	var punta = centro+dir*21
	var cola = centro-dir*12
	for borde in [true,false]:
		var color = UITheme.ON_ACCENT if borde else UITheme.ACCENT
		var fin = punta+dir*(2.0 if borde else 0.0)
		var ancho = 9.0 if borde else 6.5
		var base = punta-dir*(12 if borde else 11)
		art.draw_line(cola-dir*(1 if borde else 0),base+dir*3,color,8 if borde else 5,true)
		art.draw_colored_polygon(PackedVector2Array([fin,base+normal*ancho,base-normal*ancho]),color)

# Small isometric club: the ground floor with its door and windows, the
# upper floor (a dashed outline until it is bought) and the stairs inside.
const ISO_X = Vector2(1,0.5)
const ISO_Z = Vector2(-1,0.5)
const ISO_SCALE = 7.0
const STOREY = 2.6

func _draw_storey(art: Control):
	art.draw_rect(Rect2(Vector2.ZERO,art.size),Color("e2ecef"))
	var origin = Vector2(art.size.x*0.5+8,art.size.y-58)
	var built = game.has_upper_floor
	if game.has_stairs(): origin.y += 7
	art.draw_colored_polygon(_face(origin,Vector3(-1,0,-1),Vector3(10,0,0),Vector3(0,0,8)),Color("b9d4a3"))
	_block(art,origin,Vector3.ZERO,Color("e9d5b6"),Color("d1b994"),Color("f2e4c9"),true)
	# Stairs climbing inside the cutaway, as on the ground floor.
	for i in range(6):
		var step = Vector3(5.6-i*0.5,0.3+i*0.42,1.0)
		art.draw_colored_polygon(_face(origin,step,Vector3(0.5,0,0),Vector3(0,0,1.6)),Color("a8825d"))
	if built:
		_block(art,origin,Vector3(0,STOREY,0),Color("e9d5b6"),Color("d1b994"),Color("f2e4c9"),false)
		if game.has_stairs():
			_block(art,origin,Vector3(0,2*STOREY,0),Color("5ba59b"),Color("397677"),Color("f6bc5e"),false)
	else:
		var top = Vector3(0,STOREY*2,0)
		for edge in [[Vector3.ZERO,Vector3(8,0,0)],[Vector3(8,0,0),Vector3(8,0,6)],[Vector3(8,0,6),Vector3(0,0,6)],[Vector3(0,0,6),Vector3.ZERO]]:
			art.draw_dashed_line(_iso(origin,top+edge[0]),_iso(origin,top+edge[1]),UITheme.GOLD,2.0,6.0)
		for corner in [Vector3(8,0,0),Vector3(8,0,6),Vector3(0,0,6)]:
			art.draw_dashed_line(_iso(origin,corner+Vector3(0,STOREY,0)),_iso(origin,corner+top),UITheme.GOLD,2.0,6.0)

func _iso(origin: Vector2, p: Vector3) -> Vector2:
	return origin+(ISO_X*p.x+ISO_Z*p.z)*ISO_SCALE+Vector2.UP*p.y*ISO_SCALE

func _face(origin: Vector2, corner: Vector3, a: Vector3, b: Vector3) -> PackedVector2Array:
	return PackedVector2Array([_iso(origin,corner),_iso(origin,corner+a),_iso(origin,corner+a+b),_iso(origin,corner+b)])

# One storey: an open cutaway on the ground floor, a closed box above it.
func _block(art: Control, origin: Vector2, base: Vector3, wall: Color, shade: Color, top: Color, open_top: bool):
	var h = Vector3(0,STOREY,0)
	art.draw_colored_polygon(_face(origin,base,Vector3(8,0,0),h),shade)
	art.draw_colored_polygon(_face(origin,base,Vector3(0,0,6),h),wall)
	if open_top:
		art.draw_colored_polygon(_face(origin,base,Vector3(8,0,0),Vector3(0,0,6)),Color("c99f74"))
		art.draw_colored_polygon(_face(origin,base+Vector3(0,0,6),Vector3(8,0,0),Vector3(0,0.9,0)),Color("efe0c2"))
		art.draw_colored_polygon(_face(origin,base+Vector3(8,0,0),Vector3(0,0,6),Vector3(0,0.9,0)),Color("dcc59e"))
		art.draw_colored_polygon(_face(origin,base+Vector3(3.4,0,6),Vector3(1.2,0,0),Vector3(0,0.9,0)),Color("6d5a48"))
	else:
		art.draw_colored_polygon(_face(origin,base+h,Vector3(8,0,0),Vector3(0,0,6)),top)
		art.draw_colored_polygon(_face(origin,base+Vector3(8,0,0),Vector3(0,0,6),h),shade.darkened(0.06))
		art.draw_colored_polygon(_face(origin,base+Vector3(0,0,6),Vector3(8,0,0),h),wall.lightened(0.05))
		for i in range(3):
			art.draw_colored_polygon(_face(origin,base+Vector3(1.2+i*2.4,0.9,6),Vector3(1.4,0,0),Vector3(0,1.0,0)),Color("819f97"))
