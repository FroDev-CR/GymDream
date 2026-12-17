extends "res://scripts/gym_state.gd"

# Scene construction: materials, room shell, fixtures, characters and the
# navigation grid of the ground floor.

func _build_materials():
	upholstery = Art.matte(StandardMaterial3D.new())
	upholstery.albedo_color = COLORS[color_index]
	upholstery.roughness = 0.84
	bench_frame = Art.matte(StandardMaterial3D.new())
	bench_frame.uv1_triplanar = true
	bench_frame.uv1_scale = Vector3(1.4,0.62,1.4)

var laboratorio = preload("res://scripts/laboratorio.gd").new(self)

# Los muebles iniciales se conservan hasta su primera baja. Desde entonces
# se comportan como cualquier compra, incluso si vuelven a planta baja.
const Murales = preload("res://scripts/murales.gd")
const REPUESTOS = {"reloj":"reloj","letrero":"letrero","club_mirror":"mirror","bench":"bench","rack":"rack","water":"water","plant_left":"plant","plant_right":"plant","treadmill":"treadmill","reception":"desk"}
var retirados = {}
var sin_paso := {}

func _item_position(item: Dictionary) -> Vector3:
	if item.has("fila"): return Murales.posicion(self,item)
	return super._item_position(item)

func _fixture_cells(id: String, state: Dictionary = {}) -> Array[Vector2i]:
	if retirados.has(id) and state.is_empty(): return []
	return super._fixture_cells(id,state)

var clima

func _build_world():
	cosmetics.partida_reiniciada.connect(_reiniciar_obras)
	world = Node3D.new()
	add_child(world)
	decor_root = Node3D.new()
	add_child(decor_root)
	floor_tile_root = Node3D.new()
	world.add_child(floor_tile_root)
	selection_tiles = Node3D.new()
	add_child(selection_tiles)
	footprint_preview = Node3D.new()
	add_child(footprint_preview)
	sun = Room.lighting(self)
	clima = preload("res://scripts/clima.gd").new()
	clima.montar(self)
	var sky_layer = CanvasLayer.new()
	sky_layer.layer = -10
	add_child(sky_layer)
	backdrop = Backdrop.new()
	sky_layer.add_child(backdrop)
	wall_material = Art.matte(StandardMaterial3D.new())
	wall_material.albedo_color = WALL_COLOR
	wall_material.roughness = 1.0
	wall_material.albedo_texture = Art.Acabados.ESTUCO
	wall_material.uv1_triplanar = true
	wall_material.uv1_world_triplanar = true
	wall_material.texture_filter = Art.Acabados.FILTRO
	wall_material.uv1_scale = Vector3.ONE/1.9
	_rebuild_shell()
	_build_sign()
	_build_reception()
	var first = world.get_child_count()
	Art.plant(world,_fixture_home_center("plant_left")+Vector3(0,0.05,0)).scale = Vector3.ONE*0.72
	_capture_fixture("plant_left",first)
	first = world.get_child_count()
	Art.plant(world,_fixture_home_center("plant_right")+Vector3(0,0.05,0)).scale = Vector3.ONE*0.72
	_capture_fixture("plant_right",first)
	first = world.get_child_count()
	var treadmill_center = _fixture_home_center("treadmill")
	var treadmill = Art.treadmill(world,treadmill_center+Vector3(0,0.09,0))
	belt = treadmill.get_node("Banda")
	belt_mat = belt.material_override
	_capture_fixture("treadmill",first)
	first = world.get_child_count()
	var bench_center = _fixture_home_center("bench")
	Art.bench(world,bench_center+Vector3(0,0.1,0),upholstery,bench_frame)
	_capture_fixture("bench",first)
	first = world.get_child_count()
	Art.weight_rack(world,_fixture_home_center("rack"))
	_capture_fixture("rack",first)
	wall_clock = Room.decor(world)
	wall_clock.text = Content.clock(day_clock)
	reloj.aplicar()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	# El mapa llega a 16 m de encuadre y la cámara está a 18 m del centro.
	# Acotar el plano lejano concentra el atlas de sombras en el diorama.
	camera.far = 55.0
	camera.size = _default_camera_size()
	view_home = BASE_VISTA.rotated(Vector3.UP,view_turns*PI/2)
	camera.position = view_home + centro_local()
	add_child(camera)
	camera.look_at(centro_local()+Vector3.UP*0.45)
	camera.current = true
	orientar_corte()
	_install_club_mirror()
func _install_club_mirror():
	if retirados.has("club_mirror"): return
	# Older saves can have furniture in the original mirror's new footprint.
	if not fixture_state.has("club_mirror"):
		_setup_grid()
		var anchor = _fixture_home_anchor("club_mirror")
		var found = _placement_allowed(anchor,"club_mirror",0,-1,"club_mirror")
		for x in grid_size().x:
			if found: break
			for y in grid_size().y:
				if _placement_allowed(Vector2i(x,y),"club_mirror",0,-1,"club_mirror"):
					anchor = Vector2i(x,y)
					found = true
					break
		if not found: return
		fixture_state["club_mirror"] = {"x":anchor.x,"y":anchor.y,"turns":0}
	var node = _standing_mirror(world,Vector3.ZERO,true)
	fixture_nodes["club_mirror"] = node
	_apply_fixture_transform("club_mirror")
func _standing_mirror(parent: Node3D,pos: Vector3,live: bool) -> Node3D:
	return preload("res://scripts/wall_mirror.gd").standing(parent,pos,camera if live else null)

func _rebuild_shell():
	if is_instance_valid(upper_deck):
		remove_child(upper_deck)
		upper_deck.queue_free()
		upper_deck = null
	if is_instance_valid(room_shell):
		world.remove_child(room_shell)
		room_shell.queue_free()
	room_shell = Node3D.new()
	world.add_child(room_shell)
	var cells = grid_size()
	var extra = (cells.x - BASE_GRID.x)*0.5
	crear_entorno(extra)
	Room.shell(room_shell,wall_material,true,extra,metros_fondo())
	Room.interior_walls(room_shell,wall_material,extra,true,metros_fondo())
	revestir_perimetro(room_shell,0)
	floor_materials = Floors.build(room_shell,extra,metros_fondo())
	floor_grid_root = Node3D.new()
	room_shell.add_child(floor_grid_root)
	floor_grid_material = StandardMaterial3D.new()
	floor_grid_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	floor_grid_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Floors.cuadricula(floor_grid_root,cells,floor_grid_material)
	_rebuild_upper_deck()
	orientar_corte()
	_update_grid_style()

const Retrato = preload("res://scripts/retrato.gd")
const Recepcionistas = preload("res://scripts/receptionists.gd")
const Mapas = preload("res://scripts/mapas.gd")
var map_id := "ciudad"
var entorno: Node3D

func map_traits() -> Dictionary:
	return {"id":map_id,"name":Mapas.DATOS[map_id].nombre,"foot_traffic":Mapas.DATOS[map_id].transito}

func street_paths() -> Array:
	return Mapas.recorridos(map_id,(grid_size().x-BASE_GRID.x)*0.5)

func elegir_mapa(id: String):
	if not nombre_pendiente or not Mapas.DATOS.has(id) or id==map_id: return
	map_id = id
	crear_entorno((grid_size().x-BASE_GRID.x)*0.5)
	_update_sky()

func crear_entorno(extra: float):
	if is_instance_valid(entorno) and entorno.get_parent()==room_shell:
		room_shell.remove_child(entorno)
		entorno.queue_free()
	entorno = Node3D.new()
	room_shell.add_child(entorno)
	Room.outdoors(entorno,extra,map_id,metros_fondo())
	Room.agrupar_exterior(entorno)
	jardin = Node3D.new()
	entorno.add_child(jardin)
	actualizar_frente()
	for mesh in entorno.find_children("*","MeshInstance3D",true,false):
		mesh.layers = preload("res://scripts/wall_mirror.gd").EXCLUDED_LAYER
	backdrop.self_modulate = Color(Mapas.DATOS[map_id].cielo)
	montar_parqueo(false)

const ObraFx = preload("res://scripts/obra_fx.gd")
const COSTES_OBRA = [450,850,1300,1850,2400,3000]
var etapas_fondo := 0

func metros_fondo() -> float:
	return etapas_fondo*COLUMNS_PER_EXPANSION*0.5

func centro_local() -> Vector3:
	return Vector3((grid_size().x-BASE_GRID.x)*0.25,0,-metros_fondo()*0.5)

func grid_size() -> Vector2i:
	return super.grid_size()+Vector2i.DOWN*etapas_fondo*COLUMNS_PER_EXPANSION

func _cell(pos: Vector3) -> Vector2i:
	return super._cell(pos)+Vector2i.DOWN*etapas_fondo*COLUMNS_PER_EXPANSION

func _point(cell: Vector2i) -> Vector3:
	return super._point(cell)-Vector3.BACK*metros_fondo()

func _fixture_home_anchor(id: String) -> Vector2i:
	var spec = Content.construction_spec(id)
	if spec.has("anchor"): return spec.anchor+Vector2i.DOWN*etapas_fondo*COLUMNS_PER_EXPANSION
	return super._fixture_home_anchor(id)

func _construction_reserved(cell: Vector2i) -> bool:
	return super._construction_reserved(cell-Vector2i.DOWN*etapas_fondo*COLUMNS_PER_EXPANSION)

func _default_camera_size() -> float:
	var vista = get_viewport().get_visible_rect().size
	var diagonal = (grid_size().x+grid_size().y)*0.354
	return maxf(super._default_camera_size(),maxf(diagonal*0.56+3.0,(diagonal+2)*vista.y/maxf(1,vista.x)))

# La calle y las posiciones del mundo no se desplazan. Sólo cambia la fila
# de origen de las dos plantas. Los espejos del norte siguen a su pared.
func _crecer_al_fondo():
	etapas_fondo += 1
	for estado in fixture_state.values(): estado.y += COLUMNS_PER_EXPANSION
	for pieza in decorations:
		if pieza.has("fila"):
			if pieza.fila>=0 and pieza.turns%2: pieza.fila += COLUMNS_PER_EXPANSION
			Murales.normalizar(self,pieza)
		else: pieza.y += COLUMNS_PER_EXPANSION
	var nuevas = {}
	for clave in floor_tiles:
		var partes = str(clave).split(":")
		partes[-1] = str(int(partes[-1])+COLUMNS_PER_EXPANSION)
		nuevas[":".join(partes)] = floor_tiles[clave]
	floor_tiles = nuevas
	for nodo in floor_tile_nodes.values(): nodo.queue_free()
	floor_tile_nodes.clear()
	floor_tile_materials.clear()

func expand_gym(hacia_fondo := false):
	var etapa = etapas_fondo if hacia_fondo else expansion_stage
	if not build_mode or etapa>=COSTES_OBRA.size(): return
	var precio = COSTES_OBRA[etapa]
	if coins<precio: return
	_cancel_placement()
	mat_source = Vector2i(-1,-1)
	floor_paint = -1
	var nuevas = COLUMNS_PER_EXPANSION*(grid_size().x if hacia_fondo else grid_size().y)
	coins -= precio
	if hacia_fondo: _crecer_al_fondo()
	else:
		# La banda lateral acompaña a la fachada al ensanchar el club.
		for d in pos_paseo.values():
			if d.z<=12: d.x += 2*COLUMNS_PER_EXPANSION
		expansion_stage += 1
	_rebuild_shell()
	_setup_grid()
	_rebuild_obstacles()
	_apply_floor()
	call("_refresh_selection_tiles")
	reset_view()
	_save()
	ObraFx.terreno(self,hacia_fondo)
	ui.build_cards.celebrate("fondo" if hacia_fondo else "expansion")
	ui.toast("Ganaste %d casillas %s por planta." % [nuevas,"al fondo" if hacia_fondo else "a la derecha"])
	ui.refresh()

func revestir_perimetro(planta,nivel):
	for lado in Room.NORMALES:
		var id = cosmetics.acabado("perimetro:%d:%s"%[nivel,lado])
		for altura in ["Alta","Baja"]:
			var grupo = planta.get_node("Perimetro/"+lado+altura)
			cosmetics.Pieles.aplicar(grupo,id)

const Frente = preload("res://scripts/exterior_shop.gd")
var frente := {}
var pos_paseo := {}
var nodos_paseo := {}
var jardin: Node3D

func actualizar_frente():
	if not is_instance_valid(jardin): return
	for n in nodos_paseo.values():
		if is_instance_valid(n):
			n.hide()
			n.queue_free()
	nodos_paseo.clear()
	for id in frente:
		var d = pos_paseo[id]
		var n = Frente.crear(jardin,frente[id])
		n.position = Frente.mundo(Frente.centro(d))
		n.rotation.y = d.giro*PI/2
		cosmetics.Pieles.aplicar(n,cosmetics.acabado("paseo:"+id))
		for mesh in n.find_children("*","MeshInstance3D",true,false):
			mesh.layers = preload("res://scripts/wall_mirror.gd").EXCLUDED_LAYER
		nodos_paseo[id] = n

func _build_sign():
	var label = Label3D.new()
	label.text = gym_name
	var rotulo = FontVariation.new()
	rotulo.base_font = load("res://assets/fonts/Fredoka.ttf")
	rotulo.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"):610}
	label.font = rotulo
	label.font_size = 96
	label.pixel_size = 0.004
	label.modulate = SIGN_COLOR
	sign_label = label
	label.outline_size = 0
	label.double_sided = false
	label.position = Vector3(-3.98,1.88,0.6)
	label.rotation.y = PI/2
	world.add_child(label)
	actualizar_letrero()

func crear_mural(parent,tipo,real := false):
	if tipo=="wall_mirror":
		var n = preload("res://scripts/wall_mirror.gd").mounted(parent,Vector3.ZERO,camera if real else null)
		n.get_child(0).position = Vector3(0.04,0,0)
		return n
	var raiz = Node3D.new()
	parent.add_child(raiz)
	if tipo=="reloj":
		var texto = Room.pantalla(raiz)
		texto.get_parent().position = Vector3.ZERO
		texto.text = Content.clock(day_clock)
		raiz.set_meta("texto",texto)
	else:
		var placa = world.get_node("PlacaClub").duplicate()
		raiz.add_child(placa)
		placa.position = Vector3.ZERO
		placa.rotation.y = -PI/2
		placa.show()
		var texto = sign_label.duplicate()
		raiz.add_child(texto)
		texto.position = Vector3(0,0,0.025)
		texto.rotation.y = 0
		texto.show()
		raiz.set_meta("texto",texto)
	return raiz

func sincronizar_murales():
	for p in decorations:
		if not decor_nodes.has(p.uid) or p.kind not in ["reloj","letrero"]: continue
		var texto = decor_nodes[p.uid].get_meta("texto")
		if p.kind=="reloj": texto.text = Content.clock(day_clock)
		else:
			texto.text = gym_name
			texto.pixel_size = sign_label.pixel_size
			texto.modulate = sign_label.modulate
			texto.outline_size = sign_label.outline_size
			texto.outline_modulate = sign_label.outline_modulate

func actualizar_letrero():
	if not is_instance_valid(sign_label): return
	sign_label.text = gym_name
	var fuente = sign_label.font
	var ancho = fuente.get_string_size(gym_name,HORIZONTAL_ALIGNMENT_LEFT,-1,sign_label.font_size).x
	sign_label.pixel_size = minf(0.0026,1.43/maxf(ancho,1.0))
	sincronizar_murales()

func nombrar_club(texto: String):
	gym_name = nombre_valido(texto)
	nombre_pendiente = false
	actualizar_letrero()
	_save()

func nombre_valido(texto: String) -> String:
	var limpio = texto.strip_escapes().strip_edges().left(24)
	return "GymDream" if limpio.is_empty() else limpio

func _build_reception():
	var first = world.get_child_count()
	var at = _fixture_home_center("reception")
	Art.desk(world,at)
	_capture_fixture("reception",first)
	first = world.get_child_count()
	Art.water_cooler(world,_fixture_home_center("water"))
	_capture_fixture("water",first)
func _ghost_position() -> Vector3:
	if not moving_fixture.is_empty():
		return _fixture_position(moving_fixture,{"x":ghost_cell.x,"y":ghost_cell.y,"turns":placement_turns})
	return _footprint_center(selected_decor,ghost_cell,placement_turns)+floor_offset(active_floor)
func _capture_fixture(id: String, first: int):
	var parts = world.get_children().slice(first)
	var root_node = Node3D.new()
	root_node.name = id
	world.add_child(root_node)
	root_node.position = _fixture_home_center(id)
	for part in parts:
		part.reparent(root_node,true)
		var sombra = part.get_node_or_null("Sombra")
		if sombra: sombra.position.y = (Floors.FLOOR_Y+0.012-part.position.y)/part.scale.y
	fixture_nodes[id] = root_node
	_apply_fixture_transform(id)
func _apply_fixture_transform(id: String):
	if not fixture_nodes.has(id): return
	var state = _fixture_data(id)
	fixture_nodes[id].visible = not retirados.has(id) and (active_floor==0 or id==Upper.STAIRS)
	fixture_nodes[id].position = _fixture_position(id,state)
	fixture_nodes[id].rotation.y = float(state.turns)*PI/2.0
	if id=="reception" and is_instance_valid(receptionist):
		receptionist.visible = active_floor==0 and not retirados.has(id) and receptionist_stats().id!=""
		receptionist.position = fixture_nodes[id].position+_turned_offset(RECEPTIONIST_OFFSET,int(state.turns))
		receptionist.rotation.y = float(state.turns)*PI/2.0
	if id==Upper.STAIRS:
		_clear_stairwell_tiles()
		_rebuild_upper_deck()
		_apply_floor()
func _build_characters():
	customer_nodes.clear()
	for profile in Content.PEOPLE:
		var person = Visitor.new()
		person.skin_color = Color(profile.skin)
		person.shirt_color = Color(profile.shirt)
		person.pants_color = Color(profile.pants)
		var look = Visitor.look_for(str(profile.id))
		if profile.get("femenino",false): look.model = Visitor.FEMALE_MODELS[0]
		person.apply_look(look)
		add_child(person)
		person.visible = false
		customer_nodes[profile.id] = person
	visitor = customer_nodes["sofia"]
	athlete = customer_nodes["mateo"]
	mostrar_recepcionista()

func mostrar_recepcionista():
	if is_instance_valid(receptionist):
		remove_child(receptionist)
		receptionist.queue_free()
	var id = receptionist_stats().id
	receptionist = Retrato.recepcion(Recepcionistas.EQUIPO.get(id,{}),cosmetics.color_for("uniform",UNIFORM_COLOR))
	receptionist.visible = active_floor==0 and id!=""
	add_child(receptionist)
	_apply_fixture_transform("reception")

func _setup_grid():
	astar.region = Rect2i(Vector2i.ZERO,grid_size())
	astar.cell_size = Vector2(0.5,0.5)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	if has_upper_floor:
		upper_grid.region = astar.region
		upper_grid.cell_size = astar.cell_size
		upper_grid.diagonal_mode = astar.diagonal_mode
		upper_grid.update()
func _rebuild_obstacles():
	for y in range(astar.region.size.y):
		for x in range(astar.region.size.x): astar.set_point_solid(Vector2i(x,y),_base_blocked(Vector2i(x,y)))
	if has_upper_floor: upper_grid.fill_solid_region(upper_grid.region,false)
	for id in Content.FIXTURES:
		for cell in _fixture_cells(id):
			if astar.is_in_boundsv(cell): astar.set_point_solid(cell,true)
	# The stairs fill their cells downstairs; upstairs the same cells are the stairwell.
	for cell in _fixture_cells(Upper.STAIRS):
		for level in 2:
			if navigation(level).is_in_boundsv(cell): navigation(level).set_point_solid(cell,true)
	for item in decorations:
		var grid = navigation(int(item.get("level",0)))
		if item.has("fila"): continue
		for cell in _item_cells(item):
			if item.kind=="door" and cell==Vector2i(item.x,item.y): continue
			if grid.is_in_boundsv(cell): grid.set_point_solid(cell,true)
# Sky gradient and sunlight follow the calendar's time of day.
var last_sky := []
func _update_sky():
	if is_instance_valid(aparcamiento): aparcamiento.actualizar(visitas_presentes())
	var fraction = day_clock/sim.DAY_LENGTH
	# Lighting changes far more slowly than the camera. Still react immediately to
	# a floor switch, a new map, debug weather and construction.
	var key = [int(fraction*1500),sim.today(),clima.forzado,map_id,active_floor,grid_size()]
	if last_sky==key: return
	last_sky = key
	backdrop.set_day(fraction)
	sun.light_color = Backdrop.colors_at(fraction).sun*Color(Mapas.DATOS[map_id].luz)
	clima.actualizar(self,fraction)

const BASE_VISTA = Vector3(11,9.43,11)
var view_turns := 0
var giro_vista: Tween

func girar_vista(pasos: int,animar := true):
	if pasos==0 or (is_instance_valid(start_screen) and start_screen.visible) or dragging_object: return
	close_inspection()
	if animar: gym_audio.cue("giro")
	if giro_vista: giro_vista.kill()
	var inicio = atan2(view_home.x,view_home.z)-PI/4
	view_turns = posmod(view_turns+pasos,4)
	var fin = inicio+angle_difference(inicio,view_turns*PI/2)
	if is_equal_approx(absf(fin-inicio),PI): fin = inicio+signi(pasos)*PI
	if animar:
		giro_vista = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		giro_vista.tween_method(_orientar_vista,inicio,fin,0.25)
	else: _orientar_vista(fin)
	_save()

func _orientar_vista(angulo: float):
	# Mantener el punto encuadrado también durante un giro interrumpido.
	var foco = camera.position-view_home
	view_home = BASE_VISTA.rotated(Vector3.UP,angulo)
	camera.position = foco+view_home
	camera.look_at(foco+Vector3.UP*0.45)
	orientar_corte()

func orientar_corte():
	Room.orientar_muros(room_shell,view_home,active_floor>=1)
	Room.orientar_muros(upper_deck,view_home,active_floor==2)
	if is_instance_valid(salon.sala): Room.orientar_muros(salon.sala,view_home)
	if is_instance_valid(sign_label):
		sign_label.visible = active_floor==0 and view_home.x>0 and not retirados.has("letrero") and get("trasladando_inicial")!="letrero"
		var placa = world.get_node_or_null("PlacaClub")
		if placa: placa.visible = sign_label.visible
	reloj.aplicar()
	for p in decorations:
		if p.has("fila") and decor_nodes.has(p.uid) and p.uid!=moving_item_id and not get("desplazando"):
			Murales.normalizar(self,p)
			Murales.orientar(self,decor_nodes[p.uid],p)

var puestos := 0
var aparcamiento: Node3D

func visitas_presentes() -> int:
	var dentro = 0
	for c in clients:
		if c.stage!="offsite": dentro += 1
	return dentro

func parqueo_puestos() -> int:
	return puestos

func precio_parqueo() -> int:
	return 650 if puestos==0 else 850

func comprar_parqueo() -> bool:
	if not build_mode or puestos>=8 or coins<precio_parqueo(): return false
	coins -= precio_parqueo()
	puestos += 4
	montar_parqueo(true)
	ObraFx.ritmo(gym_audio,4)
	_save()
	ui.refresh()
	return true

func montar_parqueo(animar: bool):
	if is_instance_valid(aparcamiento): aparcamiento.free()
	if puestos==0: return
	aparcamiento = preload("res://scripts/parqueo.gd").new()
	entorno.add_child(aparcamiento)
	aparcamiento.montar(puestos,animar)
	var acceso = Node3D.new()
	aparcamiento.add_child(acceso)
	var fin = puestos*aparcamiento.RITMO*0.5
	var via = Art.Acabados.arido(Color("687378"))
	Art.box(acceso,Vector3(2.42,0.012,fin+1.77),Vector3(2.69,0.074,3.13),via,0.008)
	for i in 8:
		Art.box(acceso,Vector3(1.28+i*0.32,0.054,fin+0.87),Vector3(0.185,0.009,1.22),Art.material(Color("f8efd3")),0.003)
	for i in puestos:
		var z = (i+0.5)*aparcamiento.RITMO-fin
		Room._planter(acceso,Vector3(-4.21,0,z),Vector2(0.74,2.07),i)
		if i%2==1: Room._tree(acceso,Vector3(-4.21,0.12,z),i)
	Room.agrupar_exterior(acceso)
	aparcamiento.actualizar(visitas_presentes())

func _reiniciar_obras():
	retirados.clear()
	if not fixture_nodes.has("club_mirror"): _install_club_mirror()
	laboratorio.alta_demanda = false
	laboratorio.sin_limite = false
	laboratorio.aforo_extra = 0
	if gym_audio.has_meta("ritmo_obra"): gym_audio.get_meta("ritmo_obra").kill()
	reloj.reiniciar()
	puestos = 0
	montar_parqueo(false)

const RelojPared = preload("res://scripts/reloj_pared.gd")
var reloj = RelojPared.new(self)
