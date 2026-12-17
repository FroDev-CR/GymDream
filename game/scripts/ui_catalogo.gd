extends "res://scripts/ui_base.gd"

# Catálogo, inventario y acciones de construcción.

const Brands = preload("res://scripts/brands.gd")
const Art = preload("res://scripts/art.gd")
const StrengthArt = preload("res://scripts/strength_art.gd")
const ShopUI = preload("res://scripts/shop_ui.gd")
const Floors = preload("res://scripts/floors.gd")
const BuildCards = preload("res://scripts/build_cards.gd")
const SeccionTarjetas = preload("res://scripts/seccion_tarjetas.gd")
var swatches: Array = []
var finish_buttons: Array = []
var floor_buttons: Array = []
var exterior = preload("res://scripts/exterior_shop.gd").new()
var exterior_tab: Button
var catalog_panel: Control
var catalog_subtitle: Label
var deposit_tab: Button
var deposito = preload("res://scripts/inventory_panel.gd").new()
var catalog_tab: Button
# Equipment first, then the style categories that replace the old shop.
const CATEGORIES = ["machines","decorations","services","interior","exterior","expansiones"]
# Lo que va dentro de Interior, con pestañas más pequeñas.
const SUBINTERIOR = ["floor","upholstery","wall","sign","uniform"]
const COLUMNAS_PESTANAS = 4
var cupos: Button
var registro = preload("res://scripts/panel_aforo.gd").new()
var shopping: Control
var interior_tabs: Control
var subinterior := "floor"
const CATEGORY_NAMES = {"interior":"Interior","exterior":"Exterior","expansiones":"Construcción","machines":"Máquinas","decorations":"Decoración","services":"Servicios","floor":"Pisos","upholstery":"Tapicería","wall":"Paredes","uniform":"Uniforme","sign":"Letreros"}
var category_tabs: Dictionary = {}
var category = "machines"
var shop = ShopUI.new()
var shop_panel: Control
# Catalog "Colocar" buttons, refreshed to show level locks.
var catalog_buttons: Array = []
var machine_scroll: ScrollContainer
var machine_list: Control
var families: OptionButton
var machines_panel: Control
var decorations_panel: Control
var services_panel: Control
var repair_button: Button
var drawer_heading: Label
var drawer: Panel
var floor_brush_buttons: Array = []
var build_cards: Control
# Shortcuts the tests and tutorial use to reach the dock.
var expansion_buy: Button
var storey_buy: Button
# Secciones que aporta la lógica (Marketing, Personal): id -> SeccionTarjetas.
var secciones: Dictionary = {}

# Secciones de otras partes del juego dentro del catálogo. Cada una es
# {"id","nombre","fichas":Callable}; `fichas` devuelve las fichas que
# describe tarjetas.gd. Las registra ui.gd antes de construir el catálogo.
var secciones_registradas: Array = []

func registrar_seccion(id: String, nombre: String, fichas: Callable):
	secciones_registradas.append({"id":id,"nombre":nombre,"fichas":fichas})

func _construir_secciones():
	for datos in secciones_registradas:
		var i = CATEGORIES.size()+secciones_registradas.find(datos)
		var id = str(datos.id)
		category_tabs[id] = button(catalog_panel,str(datos.nombre),_lugar_pestana(i),Vector2(136,38),func(): _category(id))
		secciones[id] = SeccionTarjetas.new(self,_product_group(),datos.fichas)

# Parte del catálogo en cada actualización de la interfaz (la llama ui.gd).
func refrescar_catalogo():
	if is_instance_valid(cupos):
		var dentro = game.visitas_presentes()
		var capacidad = game.capacidad()
		var maximo = capacidad.aforo
		var cola = game.admision.fila.size()
		cupos.visible = not drawer.visible and not game.nombre_pendiente
		cupos.text = "Aforo  %d / %d" % [dentro,maximo]
		if cola>0: cupos.text += "   ·   %d en espera"%cola
		else: cupos.text += "   ·   Alcance %d %%" % capacidad.alcance
		cupos.tooltip_text = "Ver la fila, las visitas y el aporte de cada mejora."
		registro.actualizar()
	if exterior.is_visible_in_tree(): exterior.actualizar()
	_refresh_build_cards()
	for i in range(floor_brush_buttons.size()):
		var brush_on = game.floor_paint==i
		_restyle(floor_brush_buttons[i],brush_on,func(): return style(UITheme.SELECTED if brush_on else UITheme.CHIP,10,UITheme.SELECTED_BORDER if brush_on else Color.TRANSPARENT,1))
	_refresh_catalog_locks()
	var machine_count = 0
	var total_condition = 0.0
	for item in game.decorations:
		if item.kind in Content.MACHINE_KINDS:
			machine_count += 1
			total_condition += float(item.get("condition",100))
	repair_button.text = "Reparar máquinas" if machine_count==0 else "Reparar · estado "+str(roundi(total_condition/machine_count))+"%"
	for i in range(swatches.size()):
		var swatch_on = i==game.color_index
		var outlined = swatch_on and not game.cosmetics.equipped.has("upholstery")
		var color: Color = game.COLORS[i]
		_restyle(swatches[i],[swatch_on,outlined],func(): return style(color.lightened(0.6),10,color if outlined else Color.TRANSPARENT,2 if swatch_on else 0))
	for i in range(2):
		var finish_on = i==game.finish_index
		var floor_on = i==(game.floor_index if game.active_floor==0 else game.acabado_alto)
		_restyle(finish_buttons[i],finish_on,func(): return style(UITheme.SELECTED if finish_on else UITheme.CHIP,10,UITheme.SELECTED_BORDER if finish_on else Color.TRANSPARENT,1))
		_restyle(floor_buttons[i],floor_on,func(): return style(UITheme.SELECTED if floor_on else UITheme.CHIP,10,UITheme.SELECTED_BORDER if floor_on else Color.TRANSPARENT,1))
	if secciones.has(category) and drawer.is_visible_in_tree(): secciones[category].actualizar()
	shop.refresh()

func _construir_catalogo():
	drawer = panel(root,Vector2.ZERO,Vector2(600,642))
	var p = drawer
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	drawer_heading = club_sign(p,"Catálogo del club",Vector2(590,54),"cart")
	set_icon(button(p,"",Vector2(545,12),Vector2(41,37),close_drawer),"cross",16)
	catalog_tab = button(p,"Catálogo",Vector2(16,70),Vector2(136,42),func(): _tab("catalog"))
	deposit_tab = button(p,"Inventario",Vector2(160,70),Vector2(136,42),func(): _tab("inventory"))
	exterior_tab = button(p,"Exterior",Vector2(304,70),Vector2(136,42),abrir_exterior)
	catalog_tab.hide()
	deposit_tab.hide()
	exterior_tab.hide()
	exterior.construir(self,p)
	deposito.construir(self,p)
	catalog_panel = Control.new()
	catalog_panel.position = Vector2(0,70)
	catalog_panel.size = Vector2(600,564)
	catalog_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(catalog_panel)
	for i in CATEGORIES.size():
		var id = CATEGORIES[i]
		category_tabs[id] = button(catalog_panel,CATEGORY_NAMES[id],_lugar_pestana(i),Vector2(136,38),func(): _category(id))
	machines_panel = _product_group()
	families = OptionButton.new()
	families.alignment = HORIZONTAL_ALIGNMENT_CENTER
	families.position = Vector2(18,4)
	families.size = Vector2(223,34)
	for family in ["Todas las máquinas","Caminadoras","Bicicletas","Remo","Fuerza","Poleas y pecho","Peso muerto","Piernas","Bancas"]:
		families.add_item(family)
	families.add_theme_color_override("font_color",ink)
	families.add_theme_stylebox_override("normal",UITheme.button_style(UITheme.CHIP))
	families.add_theme_stylebox_override("hover",UITheme.button_style(UITheme.CHIP_HOVER))
	families.add_theme_color_override("font_hover_color",ink)
	families.item_selected.connect(_filter_machines)
	machines_panel.add_child(families)
	catalog_subtitle = label(machines_panel,"C confort   R rutina   F fiabilidad",Vector2(250,11),13,muted,314)
	machine_scroll = ScrollContainer.new()
	machine_scroll.position = Vector2(16,46)
	machine_scroll.size = Vector2(572,354)
	machine_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	machines_panel.add_child(machine_scroll)
	machine_list = Control.new()
	machine_list.custom_minimum_size.x = 551
	machine_scroll.add_child(machine_list)
	_product_card(machine_list,"treadmill",Content.TREADMILL.name,"C %d   R %d   F %d" % [Content.TREADMILL.comfort,Content.TREADMILL.quality,Content.TREADMILL.reliability],1,Color("ddb06e"))
	_product_card(machine_list,"bike","Bicicleta","",2,Color("81b9a5"),"kora")
	_product_card(machine_list,"rower",Content.ROWER.name,"C %d   R %d   F %d" % [Content.ROWER.comfort,Content.ROWER.quality,Content.ROWER.reliability],3,Color("d19e8b"))
	for kind in ["dumbbells","press"]:
		var stats = Content.machine_stats(kind)
		_product_card(machine_list,kind,stats.name,"C %d   R %d   F %d" % [stats.comfort,stats.quality,stats.reliability],4,Color("c9a97c"))
	_product_card(machine_list,"rack","Estante de pesas","Pesas libres",4,Color("ddb06e"))
	_product_card(machine_list,"bench","Banca plana","Banca sin barra",4,Color("d7b68c"))
	for k in Content.FUERZA:
		var datos = Content.FUERZA[k]
		_product_card(machine_list,k,datos.name,"",datos.familia,Color("91b9a9"))
	_filter_machines(0)
	decorations_panel = _product_group()
	_product_card(decorations_panel,"plant","Planta de interior","Decoración",0,Color("a9bc7e")).position = Vector2(18,12)
	_product_card(decorations_panel,"stool","Banco de madera","Asiento",0,Color("d6a16b")).position = Vector2(206,12)
	_product_card(decorations_panel,"mirror","Espejo de pie","Reflejo en vivo",0,Color("89b3a7")).position = Vector2(394,12)
	_product_card(decorations_panel,"desk","Escritorio","Mobiliario auxiliar",0,Color("cfab76")).position = Vector2(18,220)
	_product_card(decorations_panel,"wall_mirror","Espejo de pared","Para pared · calidad 6",0,Color("a4beb0")).position = Vector2(206,220)
	_product_card(decorations_panel,"letrero","Letrero del club","Nombre del gimnasio",0,Color("dab580")).position = Vector2(394,220)
	set_icon(button(decorations_panel,"Deshacer",Vector2(394,422),Vector2(175,37),game.undo_decoration),"return",16)
	services_panel = _product_group()
	_product_card(services_panel,"drink","Bebidas","Hidratación",0,Color("7bbeb7")).position = Vector2(18,12)
	_product_card(services_panel,"snack","Snacks","Después de entrenar",0,Color("dfad89")).position = Vector2(206,12)
	_product_card(services_panel,"bathroom","Baño individual","Limpio suma 4 puntos",0,Color("69ada2")).position = Vector2(394,12)
	_product_card(services_panel,"water","Agua","Dispensador",0,Color("9bc8c8")).position = Vector2(18,220)
	_product_card(services_panel,"reloj","Reloj de pared","Hora del gimnasio",0,Color("82afa4")).position = Vector2(206,220)
	repair_button = set_icon(button(catalog_panel,"Reparar máquinas",Vector2(17,509),Vector2(255,42),game.repair_machines),"gear",16)
	shop_panel = shop.build(self,catalog_panel,Vector2(0,92))
	# Free base finishes sit alongside purchasable cosmetics in the same store.
	for i in game.COLOR_NAMES.size():
		var index = i
		swatches.append(_acabado(shop.base_finishes,i,game.COLOR_NAMES[i],game.COLORS[i],func(): game.set_color(index),"upholstery"))
	for i in range(2):
		var index = i
		finish_buttons.append(_acabado(shop.base_finishes,game.COLOR_NAMES.size()+i,["Metal mate","Madera"][i],Color("b5a58b"),func(): game.set_finish(index)))
		floor_buttons.append(_acabado(shop.base_floors,i,["Roble claro","Nogal cálido"][i],Color("c9af83"),func(): game.set_floor(index)))
	var brushes = ["Roble","Nogal","Goma · %d" % game.MAT_PRICE,"Quitar","Mover"]
	for i in brushes.size():
		var index = i
		var b = _acabado(shop.tile_tools,i,brushes[i],Color("91b59f"),func():
			close_drawer()
			game.start_floor_paint(index))
		b.add_theme_font_size_override("font_size",13)
		floor_brush_buttons.append(b)
	interior_tabs = Control.new()
	interior_tabs.position = Vector2(16,162)
	p.add_child(interior_tabs)
	for id in SUBINTERIOR:
		var indice = interior_tabs.get_child_count()
		category_tabs[id] = button(interior_tabs,"Uniformes" if id=="uniform" else CATEGORY_NAMES[id],Vector2(1+indice*113,0),Vector2(107,28),func(): _category(id))
		category_tabs[id].add_theme_font_size_override("font_size",13)
	_construir_secciones()
	_category("machines")
	drawer.visible = false

func _lugar_pestana(i: int) -> Vector2:
	return Vector2(17+(i%COLUMNAS_PESTANAS)*142,floori(i/float(COLUMNAS_PESTANAS))*44)

func _product_group() -> Control:
	var group = Control.new()
	group.position = Vector2(0,92)
	group.size = Vector2(596,358)
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	catalog_panel.add_child(group)
	return group

func _product_card(parent: Control,kind: String,title: String,detail: String,family: int,color: Color,model := "") -> Panel:
	var footprint = Content.tile_size(kind,0)
	var elegido = model if model!="" else "kora"
	var card = preload("res://scripts/tarjetas.gd").crear(self,parent,{"titulo":title,"detalle":detail,"color":color,"etiqueta":"%d × %d"%[footprint.x,footprint.y],"boton":"Editar","accion":func():
		game.choose_decor(kind,elegido),"dibujo":func(lienzo):
		if kind=="bike": lienzo.name = "ModeloBici"
		_preview(lienzo,Vector2.ZERO,lienzo.size,"bike:"+model if kind=="bike" else kind)})
	card.set_meta("family",family)
	_brand_logo(card,"roble" if kind in Content.FUERZA else Brands.brand_for(kind,model))
	if kind in Content.MACHINE_KINDS:
		var partes = card.get_meta("partes")
		partes.detalle.position.y = 110
		partes.detalle.size.y = 18
		var bici = kind=="bike"
		var opciones = ["Inicio","Plus","Pro","Élite"] if bici else Content.GAMAS
		var ancho = 162.0/opciones.size()
		var ficha = {"button":partes.boton,"kind":kind,"model":model,"card":card,"grados":[],"compras":[partes.boton]}
		catalog_buttons.append(ficha)
		for i in opciones.size():
			var b = button(card,opciones[i],Vector2(8+i*ancho,128),Vector2(ancho-3,27),_cambiar_gama.bind(ficha,i))
			b.tooltip_text = Content.BIKES[i].name if bici else "Calidad "+opciones[i]
			ficha.grados.append(b)
			if bici and i>0:
				ficha.compras.append(_catalog_button(card,kind,Content.BIKES[i].id,partes.boton.position,partes.boton.size))
		_cambiar_gama(ficha,0)
		return card
	catalog_buttons.append({"button":card.get_meta("partes").boton,"kind":kind,"model":elegido})
	return card

# The maker's badge in the card's top right corner, for branded equipment.
func _brand_logo(card: Control, brand_id: String):
	var texture = Brands.logo(brand_id) if not brand_id.is_empty() else null
	if texture==null: return
	var logo = TextureRect.new()
	logo.name = "Marca"
	logo.texture = texture
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.position = Vector2(83,7)
	logo.size = Vector2(84,21)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.tooltip_text = str(Brands.info(brand_id).get("line",""))
	card.add_child(logo)

func _catalog_button(parent: Control, kind: String, model_id: String, pos: Vector2, size_v: Vector2) -> Button:
	var model = model_id if not model_id.is_empty() else "kora"
	var b = button(parent,"",pos,size_v,func(): game.choose_decor(kind,model),true)
	gold_action(b)
	catalog_buttons.append({"button":b,"kind":kind,"model":model})
	return b

func _cambiar_gama(ficha,indice):
	var bici = ficha.kind=="bike"
	var partes = ficha.card.get_meta("partes")
	if bici:
		var modelo = Content.BIKES[indice]
		for i in ficha.compras.size(): ficha.compras[i].visible = i==indice
		partes.boton = ficha.compras[indice]
		if ficha.card.get_meta("bici","kora")!=modelo.id:
			var lienzo = ficha.card.get_node("ModeloBici")
			for hijo in lienzo.get_children(): hijo.free()
			_preview(lienzo,Vector2.ZERO,lienzo.size,"bike:"+modelo.id)
			ficha.card.set_meta("bici",modelo.id)
			var logo = ficha.card.get_node("Marca")
			logo.texture = Brands.logo(modelo.id)
			logo.tooltip_text = modelo.name
	else:
		ficha.model = Content.MODELOS[indice]
	var datos = Content.BIKES[indice] if bici else Content.machine_stats(ficha.kind,ficha.model)
	partes.detalle.text = "C %d    R %d    F %d"%[datos.comfort,datos.quality,datos.reliability]
	for i in ficha.grados.size():
		var b = ficha.grados[i]
		select_tab(b,i==indice)
		b.add_theme_font_size_override("font_size",11 if bici else 12)
		if bici:
			for estado in ["normal","pressed","hover","focus","disabled"]:
				var estilo = b.get_theme_stylebox(estado).duplicate()
				estilo.content_margin_left = 2
				estilo.content_margin_right = 2
				b.add_theme_stylebox_override(estado,estilo)
	ficha.card.set_meta("accion",func(): game.choose_decor(ficha.kind,ficha.model))
	_estado_gama(ficha)

func _estado_gama(entry):
	var nivel = Content.unlock_level(entry.kind,entry.model)
	var unlocked = game.sim.level>=nivel
	entry.button.disabled = not unlocked
	entry.button.text = "Colocar · "+str(Content.price(entry.kind,entry.model)) if unlocked else "Nivel "+str(nivel)

# Changing the model already updates its individual card in _cambiar_gama.
var catalog_level := -1
func _refresh_catalog_locks():
	if catalog_level==game.sim.level: return
	catalog_level = game.sim.level
	for entry in catalog_buttons:
		_estado_gama(entry)

# Catalog previews never move: once one has been drawn a few times while
# visible, its picture is kept and its viewport stops rendering, so an open
# catalog does not redraw every model each frame (Claude, rendimiento).
const PREVIEW_FRAMES = 3
func _freeze_after_drawn(container: Control, viewport: SubViewport):
	var state = {"frames":0}
	state.watch = func():
		if not is_instance_valid(viewport) or not is_instance_valid(container):
			RenderingServer.frame_post_draw.disconnect(state.watch)
			return
		if not container.is_visible_in_tree(): return
		state.frames += 1
		if state.frames<PREVIEW_FRAMES: return
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		RenderingServer.frame_post_draw.disconnect(state.watch)
	var on_visibility = func():
		if state.frames>=PREVIEW_FRAMES: return
		var watching = RenderingServer.frame_post_draw.is_connected(state.watch)
		if container.is_visible_in_tree():
			if not watching: RenderingServer.frame_post_draw.connect(state.watch)
		elif watching: RenderingServer.frame_post_draw.disconnect(state.watch)
	container.visibility_changed.connect(on_visibility)
	on_visibility.call()
	container.tree_exiting.connect(func():
		container.visibility_changed.disconnect(on_visibility)
		if RenderingServer.frame_post_draw.is_connected(state.watch):
			RenderingServer.frame_post_draw.disconnect(state.watch)
		state.erase("watch"),CONNECT_ONE_SHOT)

func _preview(parent: Control, pos: Vector2, size_v: Vector2, kind: String, piel := ""):
	var container = SubViewportContainer.new()
	container.position = pos
	container.size = size_v
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(container)
	var viewport = SubViewport.new()
	viewport.size = Vector2i(size_v)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(viewport)
	_freeze_after_drawn(container,viewport)
	var scene = Node3D.new()
	viewport.add_child(scene)
	kind = {"plant_left":"plant","plant_right":"plant","reception":"desk","club_mirror":"mirror"}.get(kind,kind)
	if kind in ["letrero","reloj"]: game.crear_mural(scene,kind)
	elif kind=="water": Art.water_cooler(scene,Vector3.ZERO)
	elif kind=="stairs": game.Upper.stairs(scene,Vector3.ZERO)
	elif kind == "bench": Art.bench(scene,Vector3.ZERO,game.upholstery,game.bench_frame)
	elif kind == "treadmill": Art.treadmill(scene,Vector3.ZERO)
	elif kind in Content.FUERZA: game.Estaciones.crear(scene,Vector3.ZERO,kind)
	elif kind == "rower": Art.rower(scene,Vector3.ZERO)
	elif kind == "dumbbells": StrengthArt.dumbbell_station(scene,Vector3.ZERO)
	elif kind == "press": StrengthArt.bench_press(scene,Vector3.ZERO)
	elif kind.begins_with("bike:"): Art.bike(scene,Vector3.ZERO,Content.BIKES.find(Content.bike(kind.get_slice(":",1))))
	elif kind in ["drink","snack"]: Art.vending(scene,Vector3.ZERO,kind)
	elif kind=="desk": Art.desk(scene,Vector3.ZERO)
	elif kind in game.Arquitectura.MUROS:
		for i in 4: game.Arquitectura.crear(scene,Vector3(i*0.5,0,0),kind)
	elif kind in game.Arquitectura.TIPOS: game.Arquitectura.crear(scene,Vector3.ZERO,kind)
	elif kind=="wall_mirror": preload("res://scripts/wall_mirror.gd").mounted(scene,Vector3.ZERO,null)
	elif kind=="mirror": preload("res://scripts/wall_mirror.gd").standing(scene,Vector3.ZERO,null)
	elif kind.begins_with("exterior:"): exterior.crear(scene,kind.get_slice(":",1))
	elif kind=="parqueo":
		var modelo = preload("res://scripts/parqueo.gd").new()
		scene.add_child(modelo)
		modelo.montar(4,false)
		modelo.position = Vector3.ZERO
		modelo.actualizar()
	elif kind == "rack": Art.weight_rack(scene,Vector3.ZERO)
	elif kind == "plant": Art.plant(scene,Vector3.ZERO)
	else: Art.stool(scene,Vector3.ZERO)
	if piel!="": game.cosmetics.Pieles.aplicar(scene,piel)
	var cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(3,2.7,4)
	scene.add_child(cam)
	cam.look_at(Vector3(0,0.4,0))
	# Frame every mesh corner in camera space, including model-specific offsets.
	var framed: AABB
	var first = true
	for mesh in scene.find_children("*","MeshInstance3D",true,false):
		var local = mesh.get_aabb()
		for corner in range(8):
			var point = cam.to_local(mesh.to_global(local.get_endpoint(corner)))
			if first:
				framed = AABB(point,Vector3.ZERO)
				first = false
			else: framed = framed.expand(point)
	if not first:
		var center = framed.get_center()
		cam.translate_object_local(Vector3(center.x,center.y,0))
		cam.size = maxf(framed.size.y,framed.size.x*size_v.y/size_v.x)*1.12
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48,-30,0)
	light.light_energy = 1.5
	scene.add_child(light)
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff0db")
	env.environment.ambient_light_energy = 0.7
	scene.add_child(env)

# Construction cards sit at the bottom while nothing is being placed or painted.
func _refresh_build_cards():
	shopping.visible = game.build_mode
	build_cards.visible = drawer.visible and catalog_panel.visible and category=="expansiones"
	build_cards.refresh()
	if build_cards.visible: _estado_parqueo()

func close_drawer():
	drawer.visible = false

# Opens the catalog on one category, including the style slots.
func open_category(kind: String):
	open_drawer(true)
	_category(kind)

func abrir_exterior():
	open_category("exterior")

func _tab(mode: String):
	exterior.visible = mode=="exterior"
	if exterior.visible: exterior.actualizar()
	interior_tabs.visible = mode=="catalog" and category in SUBINTERIOR
	drawer_heading.text = {"exterior":"Exterior del club","inventory":"Inventario del club","catalog":"Catálogo del club"}[mode]
	deposito.visible = mode=="inventory"
	if deposito.visible:
		game.gym_audio.cue("guardar")
		deposito.actualizar()
	catalog_panel.visible = mode=="catalog"
	for pair in [[catalog_tab,"catalog"],[deposit_tab,"inventory"],[exterior_tab,"exterior"]]:
		select_tab(pair[0],pair[1]==mode)
	shop.refresh()

func _filter_machines(index: int):
	families.select(index)
	var count_visible = 0
	for card in machine_list.get_children():
		card.visible = index==0 or card.get_meta("family")==index
		if card.visible:
			card.position = Vector2((count_visible%3)*187,floori(count_visible/3.0)*214)
			count_visible += 1
	machine_list.custom_minimum_size.y = ceili(count_visible/3.0)*214-10
	machine_list.size.y = machine_list.custom_minimum_size.y
	machine_scroll.scroll_vertical = 0

func _category(kind: String):
	if kind=="interior": kind = subinterior
	if drawer.visible and category!=kind: game.gym_audio.cue("pagina")
	var es_interior = kind in SUBINTERIOR
	if es_interior: subinterior = kind
	interior_tabs.visible = es_interior
	exterior.visible = kind=="exterior"
	if exterior.visible: exterior.actualizar()
	if is_instance_valid(build_cards):
		build_cards.visible = kind=="expansiones"
		if build_cards.visible: _estado_parqueo()
	category = kind
	machines_panel.visible = kind=="machines"
	decorations_panel.visible = kind=="decorations"
	services_panel.visible = kind=="services"
	repair_button.visible = kind=="machines"
	shop_panel.visible = kind in Content.COSMETIC_SLOTS
	shop.ubicar(130)
	if shop_panel.visible: shop.select_slot(kind)
	catalog_subtitle.text = "C confort · R rutina · F fiabilidad"
	for id in secciones: secciones[id].grupo.visible = id==kind
	if secciones.has(kind): secciones[kind].actualizar()
	for id in category_tabs:
		select_tab(category_tabs[id],id==kind or (es_interior and id=="interior"))

var opciones_mapa: OptionButton
var fila_mapa: HBoxContainer
var acciones_nombre: Array[Button] = []

# Abre el catálogo del club. Las llamadas viejas con `false` abrían Ajustes,
# que ahora tiene su propia ventana (open_settings, en ui.gd).
func open_drawer(_catalog: bool = true):
	if exterior.tipo!="" or exterior.elegido!="": exterior.limpiar()
	if not drawer.visible: game.gym_audio.cue("pagina")
	cerrar_ventanas()
	drawer.visible = true
	_tab("catalog")
	_category(category)
	refresh()

# Accesos a la tienda y tarjetas de obra que se ven sobre el gimnasio.
var pruebas
func _construir_obra():
	pruebas = preload("res://scripts/panel_pruebas.gd").new()
	add_child(pruebas)
	pruebas.preparar(self)
	cupos = button(root,"Aforo",Vector2(20,100),Vector2(222,35),func(): registro.abrir(self))
	cupos.add_theme_font_size_override("font_size",14)
	shopping = panel(root,Vector2.ZERO,Vector2(292,68))
	shopping.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT,Control.PRESET_MODE_KEEP_SIZE)
	shopping.position -= Vector2(24,24)
	set_icon(button(shopping,"Catálogo",Vector2(138,8),Vector2(146,52),func(): open_drawer(true),true),"cart",16)
	button(shopping,"Inventario",Vector2(8,8),Vector2(122,52),func():
		open_drawer(true)
		_tab("inventory"))
	build_cards = BuildCards.new()
	build_cards.build(self,catalog_panel)
	_product_card(build_cards,"partition","Pared interior","Marcá los extremos y confirmá el tramo.",0,Color("ddb882")).position = Vector2(0,214)
	_product_card(build_cards,"glass_wall","Ventanal","Vidrio por casilla. Se une a las paredes.",0,Color("9dc9c0")).position = Vector2(187,214)
	_product_card(build_cards,"door","Puerta automática","Tocá una pared de 3 paneles o más.",0,Color("99bcac")).position = Vector2(374,214)
	expansion_buy = build_cards.expansion_buy
	storey_buy = build_cards.storey_buy
	var franja = panel(build_cards,Vector2(0,428),Vector2(549,40),UITheme.CARD)
	_preview(franja,Vector2(6,1),Vector2(72,38),"parqueo")
	label(franja,"Parqueo",Vector2(86,9),16,ink)
	estado_parqueo = label(franja,"",Vector2(165,11),13,muted)
	boton_parqueo = button(franja,"",Vector2(381,2),Vector2(159,36),_comprar_parqueo,true)
	gold_action(boton_parqueo)
	_estado_parqueo()

var estado_parqueo: Label
var boton_parqueo: Button

func _estado_parqueo():
	var precio = game.precio_parqueo()
	estado_parqueo.text = "%d / 8  ·  %s" % [game.puestos,["+16 % de tránsito","+30 % de tránsito total","+30 % de tránsito"][int(game.puestos/4)]]
	boton_parqueo.text = "Completo" if game.puestos==8 else "Construir · %d" % precio
	boton_parqueo.disabled = game.puestos==8 or game.coins<precio

func _comprar_parqueo():
	if not game.build_mode: game.toggle_build_mode()
	if game.comprar_parqueo():
		close_drawer()
		if game.active_floor!=0: game.switch_floor(0)
		game.camera.position = game.view_home+Vector3(-5.6,0,0)
		game.camera.size = 10.8
		toast("Parqueo · %d puestos · +%d %% de tránsito" % [game.puestos,16 if game.puestos==4 else 30])

func _acabado(padre,i,titulo,color,accion,muestra := "floor") -> Button:
	var card = preload("res://scripts/tarjetas.gd").crear(self,padre,{"titulo":titulo,"dibujo":func(l): ClubArt.place(l,Vector2.ZERO,l.size,ClubArt.Face.SAMPLE,Color("d9b077") if muestra=="upholstery" else color,muestra+"|"+color.to_html(false)),"boton":"Elegir","accion":accion})
	card.position = Vector2((i%3)*187,26+floori(i/3.0)*214)
	return card.get_meta("partes").boton
