extends "res://scripts/gym_world.gd"

# Second storey and stairs: geometry, placement checks and reachability.

var madera_alta: StandardMaterial3D
var pared_alta: StandardMaterial3D
var acabado_alto := 0

func build_upper_floor():
	if not build_mode or has_upper_floor or coins<Upper.PRICE: return
	has_upper_floor = true
	coins -= Upper.PRICE
	ObraFx.ritmo(gym_audio,4)
	_rebuild_shell()
	_setup_grid()
	_rebuild_obstacles()
	_apply_floor()
	_save()
	ui.build_cards.celebrate("storey")
	place_stairs()
	ui.toast("Segundo piso listo. Colocá las escaleras en la planta baja: ahí estará la entrada.")
# The stairs come with the second floor: until they are placed, nobody can
# go up. Placing them reuses the fixture placement on the ground floor.
func place_stairs():
	if not has_upper_floor: return
	if active_floor!=0: switch_floor(0)
	if not build_mode: toggle_build_mode()
	_begin_placement(Upper.STAIRS,"",int(fixture_state.get(Upper.STAIRS,{}).get("turns",0)),-1,Upper.STAIRS)
func has_stairs() -> bool:
	return has_upper_floor and fixture_state.has(Upper.STAIRS)
# Cells, landings and walking edges of the stairs (placed, or a candidate
# state). The low end faces the model's +z after turning.
func _stairs_geometry(state: Dictionary = {}) -> Dictionary:
	if state.is_empty(): state = fixture_state.get(Upper.STAIRS,{})
	if state.is_empty(): return {}
	var turns = int(state.turns)
	var cells = Content.footprint(Upper.STAIRS,Vector2i(int(state.x),int(state.y)),turns)
	var center = _footprint_center(Upper.STAIRS,Vector2i(int(state.x),int(state.y)),turns)
	var front = Vector3.BACK.rotated(Vector3.UP,float(turns)*PI/2.0).round()
	var step = Vector2i(roundi(front.x),roundi(front.z))
	var bottom: Array[Vector2i] = []
	var top: Array[Vector2i] = []
	var low = cells[0]
	var high = cells[0]
	for cell in cells:
		if not cell+step in cells: bottom.append(cell+step)
		if not cell-step in cells: top.append(cell-step)
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
	var corner = _point(low)-Vector3(0.25,0,0.25)
	var walk = Vector3(center.x,Upper.WALK_Y,center.z)
	return {"cells":cells,"bottom":bottom,"top":top,"front":front,
		"low":walk+front*Upper.STAIR_RUN*0.5,"high":walk-front*Upper.STAIR_RUN*0.5+Vector3.UP*Upper.HEIGHT,
		"hole":Rect2(corner.x,corner.z,(high.x-low.x+1)*0.5,(high.y-low.y+1)*0.5),"exit":Vector2(-front.x,-front.z)}
# Where a floor connects to the stairs: the bottom landing on the ground
# floor, the top landing upstairs. Without stairs, the entrance or nothing.
func _landing(level: int) -> Vector2i:
	if not has_stairs(): return _cell(ENTRANCE) if level==0 else Vector2i(-1,-1)
	var cells: Array[Vector2i] = _stairs_geometry().bottom if level==0 else _stairs_geometry().top
	for cell in cells:
		if navigation(level).is_in_boundsv(cell) and not navigation(level).is_point_solid(cell): return cell
	return cells[0]
func _on_stairs(position: Vector3) -> bool:
	if not has_stairs(): return false
	return _stairs_geometry().hole.grow(0.02).has_point(Vector2(position.x,position.z))
func _stairs_in_use() -> bool:
	for c in clients:
		if c.stage=="offsite": continue
		if floor_of(c.node.position)==1 or _on_stairs(c.node.position): return true
		for point in c.route.slice(int(c.route_index)):
			if point.y>1.0: return true
	return false
func _spawn_stairs():
	if fixture_nodes.has(Upper.STAIRS) or not has_stairs(): return
	var node = Upper.stairs(world,Vector3.ZERO)
	node.name = Upper.STAIRS
	fixture_nodes[Upper.STAIRS] = node
	_apply_fixture_transform(Upper.STAIRS)
# Upper floor tiles under the stairwell are lifted; rubber ones are refunded.
func _clear_stairwell_tiles():
	if not has_stairs(): return
	for cell in _stairs_geometry().cells:
		var key = "1:"+str(cell.x)+":"+str(cell.y)
		if int(floor_tiles.get(key,-1))==2: coins += MAT_PRICE
		floor_tiles.erase(key)
func _rebuild_upper_deck():
	if is_instance_valid(upper_deck):
		remove_child(upper_deck)
		upper_deck.queue_free()
		upper_deck = null
	if not has_upper_floor or not is_instance_valid(floor_grid_root): return
	var geometry = _stairs_geometry() if has_stairs() else {}
	madera_alta = floor_materials[0].duplicate()
	pared_alta = wall_material.duplicate()
	_acabado_pared(pared_alta,1)
	upper_deck = Upper.build(self,grid_size().x,madera_alta,pared_alta,floor_grid_root,geometry.get("hole",Rect2()),geometry.get("exit",Vector2.ZERO),metros_fondo())
	revestir_perimetro(upper_deck,1)
	upper_deck.visible = active_floor==1
	orientar_corte()
# Saves from before the stairs (or with stairs that no longer fit) get them
# placed automatically; a fresh purchase waits for the player.
func _ensure_stairs():
	if not has_upper_floor:
		fixture_state.erase(Upper.STAIRS)
		return
	if fixture_state.has(Upper.STAIRS) and not _stairs_allowed(fixture_state[Upper.STAIRS]):
		fixture_state.erase(Upper.STAIRS)
		stairs_need_spot = true
	if not fixture_state.has(Upper.STAIRS) and stairs_need_spot:
		var spot = _find_stairs_spot()
		if not spot.is_empty(): fixture_state[Upper.STAIRS] = spot
	stairs_need_spot = false
	if has_stairs():
		_spawn_stairs()
		_rebuild_obstacles()
# First valid stairs position, starting at the home spot by the right wall.
func _find_stairs_spot() -> Dictionary:
	var home = _fixture_home_anchor(Upper.STAIRS)
	var cells: Array[Vector2i] = []
	for x in grid_size().x:
		for y in grid_size().y: cells.append(Vector2i(x,y))
	cells.sort_custom(func(a,b): return a.distance_squared_to(home)<b.distance_squared_to(home))
	for cell in cells:
		for turns in 4:
			var state = {"x":cell.x,"y":cell.y,"turns":turns}
			if _stairs_allowed(state): return state
	return {}
func comprar_salon():
	if not build_mode or not has_stairs() or salon.comprado or sim.level<Content.NIVEL_SALON or coins<salon.PRECIO: return
	coins -= salon.PRECIO
	salon.comprado = true
	ObraFx.ritmo(gym_audio,4)
	_save()
	switch_floor(2)

func switch_floor(level: int):
	if level==active_floor or level<0 or level>2: return
	if level==1 and not has_upper_floor: return
	if level==2 and (not salon.comprado or not has_stairs()): return
	var anterior = active_floor
	if level==2:
		ui.close_drawer()
		if build_mode: toggle_build_mode()
		ui.cerrar_ventanas()
	if anterior==2: salon.ocultar()
	close_inspection()
	_cancel_placement()
	selected_floor = false
	selected_item_id = -1
	selected_fixture = ""
	floor_paint = -1
	mat_source = Vector2i(-1,-1)
	pointer_down = false
	paint_stroke = false
	drag_target = {}
	camera.position += floor_offset(level-active_floor)
	active_floor = level
	if level==2:
		salon.mostrar(self)
		reset_view()
		camera.size = minf(_default_camera_size(),9.7+(salon.columnas(self)-3)*1.1+(salon.filas(self)-2)*1.4+maxi(0,expansion_stage-1)*0.48)
	elif anterior==2: reset_view()
	gym_audio.cue("subir" if level>anterior else "bajar")
	_refresh_storey_visibility()
	ui.refresh()
func _refresh_storey_visibility():
	if is_instance_valid(upper_deck): upper_deck.visible = active_floor>=1
	# The cutaway hides the lower interiors; the garden stays visible beneath
	# the balcony and the stairs show on both floors.
	for id in fixture_nodes: fixture_nodes[id].visible = (active_floor==0 or (active_floor==1 and id==Upper.STAIRS)) and id!=moving_fixture and not retirados.has(id)
	for item in decorations:
		var id = int(item.uid)
		if decor_nodes.has(id): decor_nodes[id].visible = int(item.get("level",0))==active_floor
	for tile in floor_tile_nodes.values(): tile.visible = floor_of(tile.position)==active_floor
	receptionist.visible = not retirados.has("reception") and active_floor==0 and not str(receptionist_stats().id).is_empty()
	sign_label.visible = active_floor==0
	wall_clock.visible = active_floor==0
	orientar_corte()
	for c in clients: c.node.visible = active_floor!=2 and c.stage!="offsite" and (floor_of(c.node.position)==active_floor or _on_stairs(c.node.position))
func _celda_cliente(c: Dictionary) -> Vector2i:
	if c.stage=="arriving" and c.node.position.z>=3.0: return _cell(ENTRANCE)
	return _cell(c.node.position)

# The stairs need their foot reachable from the entrance, both landings free
# and every service still reachable on each floor; nothing may stand where
# the flight or the stairwell goes.
const Arquitectura = preload("res://scripts/arquitectura.gd")
func _stairs_allowed(state: Dictionary) -> bool:
	if not has_upper_floor: return false
	var geometry = _stairs_geometry(state)
	var floors = [{},{}]
	for id in Content.FIXTURES:
		for used in _fixture_cells(id): floors[0][used] = true
	for item in decorations:
		if item.has("fila"): continue
		for used in _item_cells(item): floors[int(item.get("level",0))][used] = true
	for used in geometry.cells:
		if _base_blocked(used) or _construction_reserved(used) or floors[0].has(used) or floors[1].has(used): return false
	for used in geometry.bottom:
		if _base_blocked(used) or floors[0].has(used): return false
	for used in geometry.top:
		if _base_blocked(used) or floors[1].has(used): return false
	for level in 2:
		for used in geometry.cells: floors[level][used] = true
	for item in decorations:
		if item.kind!="door": continue
		var planta = floors[int(item.get("level",0))]
		var centro = Vector2i(item.x,item.y)
		planta.erase(centro)
		for lado in Arquitectura.accesos(centro,item.turns):
			if planta.has(lado): return false
	var reachable = [_reachable_cells(0,floors[0],geometry),_reachable_cells(1,floors[1],geometry)]
	if not geometry.bottom.any(func(cell): return reachable[0].has(cell)): return false
	for id in ["reception","treadmill"]:
		if retirados.has(id) or sin_paso.has(id): continue
		if not _has_reachable_access(_fixture_cells(id),floors[0],reachable[0]): return false
	for item in decorations:
		var level = int(item.get("level",0))
		if sin_paso.has(item.uid): continue
		if item.kind=="bathroom" and not reachable[level].has(Arquitectura.puerta(Vector2i(item.x,item.y),item.turns)): return false
		if (item.kind in SELLABLE_KINDS or item.kind=="treadmill") and not _has_reachable_access(_item_cells(item),floors[level],reachable[level]): return false
	for c in clients:
		if c.stage=="offsite" or floor_of(c.node.position)!=0: continue
		var current = _celda_cliente(c)
		if current in geometry.cells: return false
		if c.stage in ON_FOOT_STAGES and not reachable[0].has(current): return false
	return true
func _reachable_from_entrance(occupied: Dictionary) -> Dictionary:
	return _reachable_cells(active_floor,occupied,_stairs_geometry() if has_stairs() else {})
# Cells reachable on a floor from where people come in: the street door
# downstairs, the top of the stairs upstairs (none without stairs).
func _reachable_cells(level: int, occupied: Dictionary, geometry: Dictionary) -> Dictionary:
	var starts: Array[Vector2i] = [_cell(ENTRANCE)]
	if level==1:
		starts = []
		for cell in geometry.get("top",[]):
			if astar.is_in_boundsv(cell) and not occupied.has(cell): starts.append(cell)
	var seen = {}
	for start in starts: seen[start] = true
	var queue: Array[Vector2i] = starts.duplicate()
	var cursor = 0
	while cursor<queue.size():
		var current = queue[cursor]
		cursor += 1
		for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next = current+direction
			if seen.has(next) or not astar.is_in_boundsv(next) or _base_blocked(next) or occupied.has(next): continue
			seen[next] = true
			queue.append(next)
	return seen
func _has_reachable_access(cells: Array[Vector2i], occupied: Dictionary, reachable: Dictionary) -> bool:
	for cell in cells:
		for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next = cell+direction
			if not occupied.has(next) and reachable.has(next): return true
	return false

func _acabado_pared(mat: StandardMaterial3D, planta: int):
	var id = cosmetics.equipped.get(cosmetics.clave("wall",planta),"")
	mat.albedo_color = cosmetics.color_for("wall",WALL_COLOR,planta)
	mat.albedo_texture = {"pared_marfil":Art.Acabados.MARMOL,"pared_terracota":Art.Acabados.LAJA,"pared_salvia":Art.Acabados.FRESNO,"pared_polvo":Art.Acabados.SARGA,"pared_oliva":Art.Acabados.ESTUCO}.get(id,Art.Acabados.ESTUCO)
	mat.uv1_scale = Vector3.ONE/(3.0 if id=="pared_marfil" else 1.9)
