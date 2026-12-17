extends "res://scripts/gym_care.gd"

# Construction mode: cosmetics, floor painting, selection, placement,
# selling and repairs.

# Selección de obra. Las puertas ocupan tres posiciones, también en el mapa de conexiones.
const Estaciones = preload("res://scripts/estaciones.gd")
var conjunto := {}
var desplazando := false

var muro_base := ""
var perimetro_entero := false
var punto_muro := Vector3.ZERO

func elegir_pared(lado: String,punto: Vector3):
	if not build_mode or not Room.NORMALES.has(lado): return
	select_item(-1)
	muro_base = lado
	punto_muro = punto
	gym_audio.cue("tomar")
	ui.refresh()

func alternar_conjunto():
	if muro_base!="":
		perimetro_entero = not perimetro_entero
		ui.refresh()
		return
	if not conjunto.is_empty():
		conjunto.clear()
	else:
		var primero = _item_by_id(selected_item_id)
		if primero.get("kind","") not in ["partition","glass_wall","door"]: return
		var mapa = {}
		for p in decorations:
			if int(p.get("level",0))!=active_floor or p.kind not in ["partition","glass_wall","door"]: continue
			for c in _item_cells(p): mapa[c] = p
		var pendientes = [primero]
		conjunto[primero.uid] = primero
		while not pendientes.is_empty():
			var p = pendientes.pop_back()
			for c in _item_cells(p):
				for dir in DIRECTIONS:
					var q = mapa.get(c+dir)
					if q==null or conjunto.has(q.uid): continue
					if p.turns%2==q.turns%2 and (p.turns%2==0)==(dir.x==0): continue
					conjunto[q.uid] = q
					pendientes.append(q)
	_refresh_selection_tiles()
	ui.refresh()

func valor_conjunto():
	var total = 0
	for p in conjunto.values(): total += sell_value(p)
	return total

func _ghost_position() -> Vector3:
	if desplazando: return _point(ghost_cell)+floor_offset(active_floor)
	return super._ghost_position()

func _desplazar(celda: Vector2i):
	var base = conjunto[moving_item_id]
	var delta = celda-Vector2i(base.x,base.y)
	var huella: Array[Vector2i] = []
	var pasos = {}
	for p in conjunto.values():
		for c in _item_cells(p): huella.append(c+delta)
		if p.kind=="door": pasos[Vector2i(p.x,p.y)+delta] = p.turns
	return _validar_huella(huella,"conjunto",0,-1,"",celda,pasos)

func _colgados():
	var colgados = []
	for p in decorations:
		if p.get("fila",-1)<0 or int(p.get("level",0))!=active_floor: continue
		for c in conjunto.values():
			if c.kind!="partition" or c.turns%2==p.turns%2: continue
			if (c.y if p.turns%2 else c.x)!=p.fila: continue
			var centro = _point(Vector2i(c.x,c.y))
			if absf((centro.x if p.turns%2 else centro.z)-p.a)<Murales.MITAD[p.kind].x+0.25:
				colgados.append(p)
				break
	return colgados

func _soltar_conjunto(celda: Vector2i):
	if not _desplazar(celda): return
	var base = conjunto[moving_item_id]
	var delta = celda-Vector2i(base.x,base.y)
	for p in _colgados():
		p.a += (delta.x if p.turns%2 else delta.y)*0.5
		p.fila += delta.y if p.turns%2 else delta.x
		Murales.normalizar(self,p)
		Murales.orientar(self,decor_nodes[p.uid],p)
	for p in conjunto.values():
		p.x += delta.x
		p.y += delta.y
		decor_nodes[p.uid].position = _item_position(p)
	_cancel_placement()
	_rebuild_obstacles()
	gym_audio.cue("madera")
	_save()
	ui.refresh()

func _quitar_conjunto(guardar: bool):
	for p in conjunto.values():
		if guardar: _guardar_lote(p.kind,"",1,100.0,"Del gimnasio",cosmetics.acabado(str(p.uid)))
		else: coins += sell_value(p)
		cosmetics.estilos.erase(str(p.uid))
		decorations.erase(p)
		decor_nodes[p.uid].hide()
		decor_nodes[p.uid].queue_free()
		decor_nodes.erase(p.uid)
	conjunto.clear()
	selected_item_id = -1
	_rebuild_obstacles()
	_refresh_selection_tiles()
	_save()
	gym_audio.cue("guardar" if guardar else "coin")
	ui.refresh()

var trasladando_inicial := ""

func repuesto() -> Dictionary:
	var id = "reloj" if reloj.elegido else selected_fixture
	if not REPUESTOS.has(id) or retirados.has(id): return {}
	var tipo = REPUESTOS[id]
	return {"kind":tipo,"price":Content.price(tipo)}

func _disponible(id: String) -> bool:
	if id in ["club_mirror","water"]:
		var tarea = "mirror" if id=="club_mirror" else id
		if clients.any(func(c): return c.stage in ["approaching","activity"] and c.preference==tarea):
			ui.toast("Esperá a que termine la actividad.")
			return false
	if id=="treadmill" and (_treadmill_in_use() or not machine_queues.get(id,[]).is_empty()):
		ui.toast("Esperá a que se libere la caminadora.")
		return false
	return not retirados.has(id)

func _retirar(id: String):
	retirados[id] = true
	cosmetics.estilos.erase(id)
	if id=="reloj":
		reloj.elegido = false
		reloj.aplicar()
	elif id=="letrero": orientar_corte()
	else: fixture_nodes[id].hide()
	if id=="reception": receptionist.hide()
	selected_fixture = ""

func _baja_inicial(guardar: bool):
	var p = repuesto()
	var id = "reloj" if reloj.elegido else selected_fixture
	if p.is_empty() or not _disponible(id): return
	if guardar: _guardar_lote(p.kind,"",1,estado_cinta if id=="treadmill" else 100,"Del gimnasio",cosmetics.acabado(id))
	else: coins += sell_value(p)
	_retirar(id)
	_rebuild_obstacles()
	_refresh_selection_tiles()
	_save()
	gym_audio.cue("guardar" if guardar else "coin")
	ui.refresh()

func _crear_basico(padre, tipo, pos):
	var n = Node3D.new()
	padre.add_child(n)
	n.position = pos
	match tipo:
		"rack": Art.weight_rack(n,Vector3.DOWN*0.06)
		"bench": Art.bench(n,Vector3.UP*0.04,upholstery,bench_frame)
		"water": Art.water_cooler(n,Vector3.DOWN*0.06)
	return n

var estilo_nuevo := ""
var inicio_muro := Vector2i(-1,-1)
var celdas_muro: Array[Vector2i] = []

func _muro_en(celda: Vector2i) -> bool:
	for p in decorations:
		if p.kind in Arquitectura.MUROS and int(p.get("level",0))==active_floor and Vector2i(p.x,p.y)==celda:
			return true
	return false

# Un panel aislado sigue el eje hacia el vecino. Si hay dos ejes posibles,
# priorizar la continuidad de la pared, sin pisar el giro elegido a mano.
var giro_manual := Vector2i(-1,-1)
var union_previa := false

func _orientar_panel(celda: Vector2i):
	if selected_decor not in Arquitectura.MUROS or not astar.is_in_boundsv(celda): return
	if giro_manual==celda: return
	giro_manual = Vector2i(-1,-1)
	var pesos = [0,0]
	for p in decorations:
		if p.kind not in Arquitectura.MUROS or int(p.get("level",0))!=active_floor or p.uid==moving_item_id: continue
		var delta = Vector2i(p.x,p.y)-celda
		if delta.length_squared()!=1: continue
		var eje = 0 if delta.y==0 else 1
		pesos[eje] += 2 if int(p.turns)%2==eje else 1
	if pesos[0]!=pesos[1]: placement_turns = 0 if pesos[0]>pesos[1] else 1
	ghost.rotation.y = placement_turns*PI/2

# Los paneles de prueba sólo viven en el dibujo. No alteran las celdas
# ocupadas, las piezas de la partida, la navegación ni el precio.
func _previsualizar_union(huella: Array):
	var piezas = decorations.filter(func(p): return int(p.get("level",0))==active_floor and p.uid!=moving_item_id and (p.kind in Arquitectura.MUROS or p.kind=="door"))
	var nodos = decor_nodes.duplicate()
	for i in huella.size():
		var celda = huella[i]
		var panel = ghost
		if i!=huella.size()-1:
			panel = Arquitectura.crear(footprint_preview,_point(celda)+floor_offset(active_floor),selected_decor)
			panel.rotation.y = placement_turns*PI/2
			cosmetics.Pieles.aplicar(panel,estilo_nuevo)
		var id = -1-i
		nodos[id] = panel
		piezas.append({"kind":selected_decor,"uid":id,"level":active_floor,"x":celda.x,"y":celda.y,"turns":placement_turns})
	Arquitectura.unir(nodos,piezas)
	union_previa = true

func _restaurar_union():
	if not union_previa: return
	union_previa = false
	Arquitectura.unir(decor_nodes,decorations)
	if is_instance_valid(ghost) and ghost.has_meta("encuentro"):
		ghost.remove_meta("encuentro")
		Arquitectura._ajustar_union(ghost,[],false,false)

var puertas: Array[Node3D] = []
var gestos
var ocultos: Array[Node3D] = []

func _build_world():
	super._build_world()
	gestos = preload("res://scripts/gestos_obra.gd").new()
	gestos.g = self
	add_child(gestos)

func _actualizar_puertas(dt: float):
	for puerta in puertas:
		if not puerta.visible: continue
		var cerca = entrenador.activo and entrenador.guia_3d.position.distance_squared_to(puerta.position)<1.0
		if not tecnico.actor.is_empty() and tecnico.actor.node.position.distance_squared_to(puerta.position)<1.0: cerca = true
		for c in clients:
			if c.stage!="offsite" and c.node.position.distance_squared_to(puerta.position)<1.0:
				cerca = true
				break
		if not cerca:
			for personal in limpiadores.values():
				if personal.c.node.position.distance_squared_to(puerta.position)<1.0:
					cerca = true
					break
		Arquitectura.abrir(puerta,cerca,dt)

# Identificar el plano que sostiene cada espejo. La cámara del reflejo
# omite únicamente esos paneles, nunca la escena visible para el jugador.
func _reflejos_interiores():
	var planos = {}
	for p in decorations:
		if p.kind!="wall_mirror" or p.get("fila",-1)<0 or not decor_nodes.has(p.uid): continue
		var clave = Vector3i(p.turns%2,p.fila,int(p.get("level",0)))
		if not planos.has(clave): planos[clave] = 1 << (15+planos.size()%5)
		decor_nodes[p.uid].get_child(0).soporte = planos[clave]
	for p in decorations:
		if p.kind!="partition" or not decor_nodes.has(p.uid): continue
		var clave = Vector3i(1-p.turns%2,p.y if p.turns%2==0 else p.x,int(p.get("level",0)))
		var capa = planos.get(clave,1)
		var raiz = decor_nodes[p.uid]
		if capa==1 and not raiz.has_meta("reflejo"): continue
		raiz.set_meta("reflejo",capa)
		for m in raiz.find_children("*","MeshInstance3D",true,false): m.layers = capa

# Es válido cerrar una sala antes de abrir la puerta. Hasta entonces
# sus equipos dejan de ofrecerse. La geometría se calcula sólo al editar.
func _actualizar_accesos():
	sin_paso.clear()
	if not decorations.any(func(p): return p.kind in Arquitectura.MUROS): return
	for nivel in range(1+int(has_stairs())):
		var grid = navigation(nivel)
		var ocupadas = {}
		for x in grid_size().x:
			for y in grid_size().y:
				if grid.is_point_solid(Vector2i(x,y)): ocupadas[Vector2i(x,y)] = true
		var libres = _reachable_cells(nivel,ocupadas,_stairs_geometry() if has_stairs() else {})
		if nivel==0 and not retirados.has("treadmill") and not _has_reachable_access(_fixture_cells("treadmill"),ocupadas,libres):
			sin_paso["treadmill"] = true
		for p in decorations:
			if int(p.get("level",0))!=nivel: continue
			if p.kind=="bathroom":
				if not libres.has(Arquitectura.puerta(Vector2i(p.x,p.y),p.turns)): sin_paso[p.uid] = true
			elif p.kind in SELLABLE_KINDS or p.kind in ["treadmill","water","mirror","wall_mirror","desk"]:
				if not _has_reachable_access(_item_cells(p),ocupadas,libres): sin_paso[p.uid] = true

func _rebuild_obstacles():
	_revisar_soportes()
	super._rebuild_obstacles()
	_actualizar_accesos()
	_ubicar_personal()
	Arquitectura.unir(decor_nodes,decorations)
	_reflejos_interiores()
	puertas.clear()
	for p in decorations:
		if p.kind=="door" and decor_nodes.has(p.uid): puertas.append(decor_nodes[p.uid])

func trazando() -> bool:
	return not desplazando and selected_decor in Arquitectura.MUROS and moving_item_id<0 and inventory_index<0

func coste_muro() -> int:
	return maxi(1,celdas_muro.size())*Content.price(selected_decor)

func _plano_muro(fin: Vector2i):
	celdas_muro.clear()
	ghost_valid = false
	ghost.visible = astar.is_in_boundsv(fin)
	if not ghost.visible: return
	celdas_muro = Arquitectura.tramo(inicio_muro,fin)
	if celdas_muro.size()==1:
		_orientar_panel(fin)
	else:
		giro_manual = Vector2i(-1,-1)
		placement_turns = 0 if celdas_muro[-1].y==inicio_muro.y else 1
	# Al unir dos extremos, la casilla común ya está pagada. Los cruces
	# intermedios y las superposiciones siguen sujetos a la validación.
	if _muro_en(inicio_muro): celdas_muro.pop_front()
	if not celdas_muro.is_empty() and _muro_en(celdas_muro[-1]): celdas_muro.pop_back()
	if celdas_muro.is_empty():
		ghost.hide()
		return
	ghost.rotation.y = placement_turns*PI/2
	ghost.position = _point(celdas_muro[-1])+floor_offset(active_floor)
	ghost_valid = coins>=coste_muro() and _validar_huella(celdas_muro,selected_decor,placement_turns,-1,"")

func _trazar_muro(fin: Vector2i):
	ghost_cell = fin
	if inicio_muro.x<0:
		if (not _muro_en(fin) and not _placement_allowed(fin)) or coins<Content.price(selected_decor):
			gym_audio.cue("bloqueado")
			ui.toast("No alcanza el saldo." if coins<Content.price(selected_decor) else "Elegí una casilla libre.")
			return
		gym_audio.cue("tomar")
		inicio_muro = fin
		_plano_muro(fin)
		ui.toast("Tocá el final. Podés ajustarlo antes de construir.")
	else:
		_plano_muro(fin)
		if ghost_valid:
			var total = coste_muro()
			coins -= total
			var paneles = []
			for celda in celdas_muro:
				var pieza = {"uid":next_item_id,"x":celda.x,"y":celda.y,"kind":selected_decor,"turns":placement_turns,"price":Content.price(selected_decor)}
				if active_floor==1: pieza.level = 1
				cosmetics.elegir(str(next_item_id),estilo_nuevo)
				next_item_id += 1
				decorations.append(pieza)
				_spawn_decoration(pieza)
				paneles.append(decor_nodes[pieza.uid])
			_rebuild_obstacles()
			ObraFx.montar(paneles,gym_audio)
			_save()
			ui.toast("Sala cerrada · Colocá una puerta para habilitar los equipos." if not sin_paso.is_empty() else "Tramo listo · %d monedas"%total)
			inicio_muro = Vector2i(-1,-1)
			giro_manual = Vector2i(-1,-1)
			celdas_muro.clear()
			ghost_valid = false
			ghost.hide()
			if coins<Content.price(selected_decor): _cancel_placement()
		else:
			gym_audio.cue("bloqueado")
			ui.toast("Te faltan %d monedas."%(coste_muro()-coins) if coins<coste_muro() else "Tramo bloqueado. Revisá el paso y las puertas.")
	_refresh_footprint_preview()
	ui.refresh()


func clave_pieza() -> String:
	if trasladando_inicial!="" or not build_mode or reloj.elegido or floor_paint>=0: return ""
	if ui.exterior.elegido!="" and ui.exterior.tipo=="": return "paseo:"+ui.exterior.elegido
	if muro_base!="": return "perimetro:%d:%s"%[active_floor,muro_base]
	if selected_decor in Murales.TIPOS or _item_by_id(selected_item_id).get("kind","") in Murales.TIPOS: return ""
	if not selected_decor.is_empty():
		return "nueva" if moving_fixture.is_empty() and moving_item_id<0 and is_instance_valid(ghost) else ""
	if not selected_fixture.is_empty() and fixture_nodes.has(selected_fixture): return selected_fixture
	return str(selected_item_id) if decor_nodes.has(selected_item_id) else ""

func acabado_actual() -> String:
	return estilo_nuevo if clave_pieza()=="nueva" else cosmetics.acabado(clave_pieza())

func aplicar_diseno(id: String) -> bool:
	var clave = clave_pieza()
	if clave=="" or not cosmetics.Pieles.FICHAS.has(id): return false
	if not perimetro_entero and conjunto.is_empty() and acabado_actual()==id: return true
	var compra = id!="" and not cosmetics.disenos.has(id)
	if compra:
		var precio = cosmetics.Pieles.FICHAS[id].precio
		if coins<precio:
			gym_audio.cue("bloqueado")
			return false
		coins -= precio
		cosmetics.disenos[id] = true
	gym_audio.cue("comprar" if compra else "acabado")
	if clave.begins_with("paseo:"):
		cosmetics.elegir(clave,id)
		cosmetics.Pieles.aplicar(nodos_paseo[ui.exterior.elegido],id)
	elif muro_base!="":
		for lado in Room.NORMALES:
			if perimetro_entero or lado==muro_base:
				cosmetics.elegir("perimetro:%d:%s"%[active_floor,lado],id)
		revestir_perimetro(room_shell if active_floor==0 else upper_deck,active_floor)
	elif not conjunto.is_empty():
		for p in conjunto.values():
			cosmetics.elegir(str(p.uid),id)
			cosmetics.Pieles.aplicar(decor_nodes[p.uid],id)
		Arquitectura.unir(decor_nodes,decorations)
	elif clave=="nueva":
		estilo_nuevo = id
		cosmetics.Pieles.aplicar(ghost,id)
		if selected_decor in Arquitectura.MUROS: _refresh_footprint_preview()
	else:
		cosmetics.elegir(clave,id)
		var pieza = fixture_nodes[clave] if fixture_nodes.has(clave) else decor_nodes[selected_item_id]
		cosmetics.Pieles.aplicar(pieza,id)
		if pieza.has_meta("encuentro"): Arquitectura.unir(decor_nodes,decorations)
	_save()
	ui.refresh()
	return true

func diseno_ocupado(id: String) -> bool:
	return id==estilo_nuevo or id in cosmetics.estilos.values() or inventory.any(func(lote): return lote.get("estilo","")==id)

func vender_diseno(id: String) -> bool:
	if not build_mode or not cosmetics.disenos.has(id) or diseno_ocupado(id): return false
	coins += floori(cosmetics.Pieles.FICHAS[id].precio*SELL_REFUND_RATE)
	cosmetics.disenos.erase(id)
	gym_audio.cue("coin")
	_save()
	ui.refresh()
	return true

func set_color(index: int):
	if color_index!=index or cosmetics.equipped.has("upholstery"): gym_audio.cue("acabado")
	color_index = index
	cosmetics.unequip("upholstery")
	_apply_colors()
	_save()
	ui.refresh()
func _apply_colors():
	upholstery.albedo_color = cosmetics.color_for("upholstery",COLORS[color_index])
# Applies every equipped cosmetic; slots without one use the default look.
func _apply_cosmetics():
	_apply_colors()
	_apply_floor()
	_acabado_pared(wall_material,0)
	revestir_perimetro(room_shell,0)
	if is_instance_valid(upper_deck): revestir_perimetro(upper_deck,1)
	if pared_alta: _acabado_pared(pared_alta,1)
	for id in fixture_nodes:
		if is_instance_valid(fixture_nodes[id]): cosmetics.Pieles.aplicar(fixture_nodes[id],cosmetics.acabado(id))
	if is_instance_valid(receptionist): receptionist.set_shirt(cosmetics.color_for("uniform",UNIFORM_COLOR))
	var sign_id = str(cosmetics.equipped.get("sign",""))
	sign_label.modulate = cosmetics.color_for("sign",SIGN_COLOR)
	var glowing = bool(Content.cosmetic(sign_id).get("glow",false))
	sign_label.outline_size = 10 if glowing else 0
	sign_label.outline_modulate = Color(1,0.85,0.9,0.55)
	sincronizar_murales()
func buy_cosmetic(id: String):
	var block = cosmetics.purchase_block(id,sim.level,sim.coins)
	if not block.is_empty():
		gym_audio.cue("bloqueado")
		ui.toast(block)
		return
	sim.coins -= int(Content.cosmetic(id).price)
	gym_audio.cue("comprar")
	cosmetics.add(id)
	cosmetics.equip(id,active_floor)
	_apply_cosmetics()
	_save()
	ui.toast("Compraste "+str(Content.cosmetic(id).name)+". Ya está equipado.")
	ui.refresh()
func equip_cosmetic(id: String):
	if cosmetics.is_equipped(id,active_floor) or not cosmetics.equip(id,active_floor): return
	gym_audio.cue("acabado")
	_apply_cosmetics()
	_save()
	ui.refresh()
func unequip_cosmetic(slot: String):
	if cosmetics.equipped.has(cosmetics.clave(slot,active_floor)): gym_audio.cue("acabado")
	cosmetics.unequip(slot,active_floor)
	_apply_cosmetics()
	_save()
	ui.refresh()
func set_finish(index: int):
	if finish_index!=index: gym_audio.cue("acabado")
	finish_index = index
	_apply_finish()
	_save()
	ui.refresh()
func _apply_finish():
	bench_frame.albedo_color = Color("435650") if finish_index == 0 else Color("c7a170")
	bench_frame.albedo_texture = Art.Acabados.SATINADO if finish_index == 0 else Art.Acabados.FRESNO
	bench_frame.metallic = 0.4 if finish_index == 0 else 0.0
	bench_frame.roughness = 0.48 if finish_index == 0 else 0.86
func set_floor(index: int):
	if index!=(floor_index if active_floor==0 else acabado_alto) or cosmetics.equipped.has(cosmetics.clave("floor",active_floor)): gym_audio.cue("acabado")
	if active_floor==0: floor_index = index
	else: acabado_alto = index
	cosmetics.unequip("floor",active_floor)
	_apply_floor()
	_save()
	ui.refresh()
# The wood takes the floor colour choice or an equipped floor cosmetic; the
# individual rubber tiles keep their own finish.
func _apply_floor():
	_acabar_madera(floor_materials[0],floor_index,0)
	if madera_alta: _acabar_madera(madera_alta,acabado_alto,1)
	for key in floor_tile_nodes.keys():
		if not floor_tiles.has(key):
			floor_tile_nodes[key].queue_free()
			floor_tile_nodes.erase(key)
			floor_tile_materials.erase(key)
	for key in floor_tiles:
		var choice = clampi(int(floor_tiles[key]),0,2)
		if not floor_tile_nodes.has(key):
			var parts = str(key).split(":")
			var level = 1 if parts.size()==3 else 0
			var tile = Floors.painted_cell(floor_tile_root,_point(Vector2i(int(parts[-2]),int(parts[-1]))))
			tile.position.y += floor_offset(level).y
			tile.visible = level==active_floor
			floor_tile_nodes[key] = tile
		if int(floor_tile_materials.get(key,-1))!=choice:
			floor_tile_nodes[key].material_override = _brush_material(choice)
			floor_tile_materials[key] = choice

func _brush_material(choice: int) -> StandardMaterial3D:
	if not brush_materials.has(choice): brush_materials[choice] = Floors.brush_material(choice)
	return brush_materials[choice]
func _update_grid_style():
	if is_instance_valid(floor_grid_material):
		floor_grid_material.albedo_color = Color(0.22,0.34,0.29,0.45 if build_mode else 0.07)
func paint_floor(cell: Vector2i):
	if not selected_floor or floor_paint<0 or not astar.is_in_boundsv(cell): return
	if active_floor==1 and cell in _fixture_cells(Upper.STAIRS): return
	var key = _floor_key(cell)
	if floor_paint==MOVE_TILE:
		if mat_source.x<0:
			if floor_tiles.get(key,-1)!=2:
				gym_audio.cue("bloqueado")
				ui.toast("Tocá primero una loseta de goma.")
				return
			gym_audio.cue("tomar")
			mat_source = cell
			ui.toast("Tocá el destino de la loseta.")
			return
		if mat_source==cell or floor_tiles.get(key,-1)==2: return
		var source_key = _floor_key(mat_source)
		if floor_tiles.has(key): floor_tiles[source_key] = floor_tiles[key]
		else: floor_tiles.erase(source_key)
		floor_tiles[key] = 2
		mat_source = Vector2i(-1,-1)
		_apply_floor()
		_save()
		gym_audio.cue("goma")
		ui.toast("Loseta trasladada.")
		return
	if int(floor_tiles.get(key,-1))==floor_paint: return
	if floor_paint==REMOVE_TILE:
		if not floor_tiles.has(key): return
		floor_tiles.erase(key)
	else:
		if floor_paint==2:
			if coins<MAT_PRICE:
				gym_audio.cue("bloqueado")
				if not ui.toast_panel.visible or ui.toast_label.text!="Faltan monedas para esta loseta.": ui.toast("Faltan monedas para esta loseta.")
				return
			coins -= MAT_PRICE
		floor_tiles[key] = floor_paint
	gym_audio.cue("goma" if floor_paint==2 else "pintar")
	_apply_floor()
	_save()
func choose_floor_brush(index: int):
	if not build_mode or not selected_floor: return
	_cancel_placement()
	floor_paint = index
	mat_source = Vector2i(-1,-1)
	ui.close_drawer()
	ui.toast("Tocá una loseta y luego su destino." if index==MOVE_TILE else "Tocá o arrastrá sobre el piso. Listo termina.")
	ui.refresh()
# Catalog › Pisos: paints or moves individual tiles on the floor in view
# until the player taps Listo.
func start_floor_paint(index: int):
	if not build_mode: toggle_build_mode()
	auto_end_build = false
	select_floor()
	choose_floor_brush(index)
func toggle_build_mode():
	if active_floor==2: return
	if build_mode and not auto_end_build: gym_audio.cue("bajar")
	if build_mode:
		_cancel_placement()
		floor_paint = -1
		selected_item_id = -1
		selected_fixture = ""
		selected_floor = false
		build_mode = false
		auto_end_build = false
		_reroute_clients()
		paused = build_was_paused
	else:
		build_was_paused = paused
		paused = true
		build_mode = true
		close_inspection()
		ui.close_active_panel()
	_update_grid_style()
	_refresh_selection_tiles()
	ui.refresh()
func select_item(id: int):
	if not build_mode: toggle_build_mode()
	_cancel_placement()
	floor_paint = -1
	if id>=0 and selected_item_id!=id: gym_audio.cue("tomar")
	selected_item_id = id
	selected_fixture = ""
	selected_floor = false
	_refresh_selection_tiles()
	ui.refresh()
func select_fixture(id: String):
	if retirados.has(id): return
	if active_floor!=0: switch_floor(0)
	if not build_mode: toggle_build_mode()
	_cancel_placement()
	floor_paint = -1
	selected_item_id = -1
	# El reloj va en la pared: no ocupa casillas como los demás muebles fijos.
	selected_fixture = "" if id=="reloj" else id
	gym_audio.cue("tomar")
	if id=="reloj": reloj.elegir()
	selected_floor = false
	_refresh_selection_tiles()
	ui.refresh()
func select_floor():
	if not build_mode: toggle_build_mode()
	_cancel_placement()
	selected_item_id = -1
	selected_fixture = ""
	selected_floor = true
	floor_paint = -1
	_refresh_selection_tiles()
	ui.refresh()
func move_selected():
	if ui.exterior.elegido!="":
		ui.exterior.elegir(frente[ui.exterior.elegido],ui.exterior.elegido)
		return
	if selected_fixture=="letrero":
		_begin_placement("letrero","",0,-1)
		trasladando_inicial = "letrero"
		orientar_corte()
		ui.refresh()
		return
	if reloj.elegido:
		reloj.empezar(Vector2.ZERO,false)
		ui.refresh()
		return
	var item = _item_by_id(selected_item_id)
	if item.is_empty():
		if selected_fixture.is_empty(): return
		if selected_fixture=="treadmill" and _treadmill_in_use():
			gym_audio.cue("bloqueado")
			ui.toast("Esperá a que termine el cliente que usa la caminadora.")
			return
		if selected_fixture==Upper.STAIRS and _stairs_in_use():
			ui.toast(STAIRS_BUSY)
			return
		_begin_placement(selected_fixture,"",int(_fixture_data(selected_fixture).turns),-1,selected_fixture)
		return
	if _item_in_use(item):
		gym_audio.cue("bloqueado")
		ui.toast("Esperá a que termine el cliente que usa este equipo.")
		return
	_begin_placement(str(item.kind),str(item.get("model","kora")),int(item.get("turns",0)),selected_item_id)
func rotate_selected(direction: int = 1):
	if ui.exterior.tipo!="" or ui.exterior.elegido!="":
		ui.exterior.rotar(direction)
		return
	if selected_fixture=="letrero" or selected_decor in Murales.TIPOS or _item_by_id(selected_item_id).get("kind","") in Murales.TIPOS: return
	if not conjunto.is_empty() or celdas_muro.size()>1 or selected_decor=="door": return
	if not selected_decor.is_empty():
		if selected_decor in Arquitectura.MUROS: giro_manual = ghost_cell
		gym_audio.cue("giro")
		placement_turns = posmod(placement_turns+direction,4)
		ghost.rotation.y = float(placement_turns)*PI/2.0
		ghost.position = _ghost_position()
		if inicio_muro.x>=0: _plano_muro(ghost_cell)
		else: ghost_valid = _placement_allowed(ghost_cell)
		_refresh_footprint_preview()
		ui.refresh()
		return
	var item = _item_by_id(selected_item_id)
	if item.is_empty():
		if selected_fixture.is_empty(): return
		if selected_fixture=="treadmill" and _treadmill_in_use():
			gym_audio.cue("bloqueado")
			ui.toast("Esperá a que el cliente baje de la caminadora.")
			return
		if selected_fixture==Upper.STAIRS and _stairs_in_use():
			ui.toast(STAIRS_BUSY)
			return
		var state = _fixture_data(selected_fixture)
		var turns = posmod(int(state.turns)+direction,4)
		if not _placement_allowed(Vector2i(int(state.x),int(state.y)),selected_fixture,turns,-1,selected_fixture):
			gym_audio.cue("bloqueado")
			ui.toast("No hay espacio suficiente para girar este objeto.")
			return
		gym_audio.cue("giro")
		state.turns = turns
		_apply_fixture_transform(selected_fixture)
		_rebuild_obstacles()
		_refresh_selection_tiles()
		_save()
		ui.refresh()
		return
	if _item_in_use(item):
		gym_audio.cue("bloqueado")
		ui.toast("Esperá a que termine el cliente que usa este equipo.")
		return
	if item.kind=="door":
		ui.toast("Usá Mover y tocá otra pared. La puerta se orienta sola.")
		return
	var turns = posmod(int(item.get("turns",0))+direction,4)
	if not _placement_allowed(Vector2i(int(item.x),int(item.y)),str(item.kind),turns,selected_item_id):
		gym_audio.cue("bloqueado")
		ui.toast("No hay espacio suficiente para girar este objeto.")
		return
	gym_audio.cue("giro")
	item.turns = turns
	decor_nodes[selected_item_id].position = _item_position(item)
	decor_nodes[selected_item_id].rotation.y = float(turns)*PI/2.0
	_rebuild_obstacles()
	_refresh_selection_tiles()
	_save()
	ui.refresh()
func choose_decor(kind: String, model_id: String = "kora"):
	if not sim.is_unlocked(kind,model_id):
		gym_audio.cue("bloqueado")
		ui.toast("Se desbloquea en el nivel "+str(Content.unlock_level(kind,model_id))+" del gimnasio.")
		return
	if not build_mode:
		toggle_build_mode()
		auto_end_build = true
	gym_audio.cue("tomar")
	_begin_placement(kind,model_id,0,-1)
	if kind=="bike": tutorial_event("bike_chosen")
func _begin_placement(kind: String, model_id: String, turns: int, move_id: int, fixture_id: String = ""):
	var grupo = conjunto if conjunto.has(move_id) else {}
	_cancel_placement()
	conjunto = grupo
	desplazando = not grupo.is_empty()
	floor_paint = -1
	selected_decor = kind
	selected_floor = false
	selected_model = model_id
	placement_turns = turns
	moving_item_id = move_id
	moving_fixture = fixture_id
	if move_id>=0 and decor_nodes.has(move_id): decor_nodes[move_id].visible = false
	if desplazando:
		ghost = Node3D.new()
		add_child(ghost)
		var origen = decor_nodes[move_id].position
		for p in _colgados():
			var soporte = crear_mural(ghost,p.kind)
			soporte.transform = decor_nodes[p.uid].transform
			soporte.position -= origen
			decor_nodes[p.uid].hide()
		for id in conjunto:
			var copia = decor_nodes[id].duplicate()
			ghost.add_child(copia)
			copia.show()
			copia.position -= origen
			decor_nodes[id].hide()
		placement_turns = 0
	elif not fixture_id.is_empty():
		if fixture_nodes.has(fixture_id): fixture_nodes[fixture_id].visible = false
		if fixture_id=="club_mirror": ghost = _standing_mirror(self,Vector3.ZERO,false)
		elif fixture_id==Upper.STAIRS: ghost = Upper.stairs(self,Vector3.ZERO)
		else:
			ghost = fixture_nodes[fixture_id].duplicate()
			add_child(ghost)
	elif kind in ["bench","rack","water"]: ghost = _crear_basico(self,kind,Vector3.ZERO)
	elif kind=="treadmill": ghost = Art.treadmill(self,Vector3.ZERO)
	elif kind in Arquitectura.TIPOS: ghost = Arquitectura.crear(self,Vector3.ZERO,kind)
	elif kind=="desk": ghost = Art.desk(self,Vector3.ZERO)
	elif kind in Murales.TIPOS: ghost = crear_mural(self,kind)
	elif kind=="mirror": ghost = _standing_mirror(self,Vector3.ZERO,false)
	elif kind=="plant": ghost = Art.plant(self,Vector3.ZERO)
	elif kind=="bike": ghost = Art.bike(self,Vector3.ZERO,Content.BIKES.find(Content.bike(model_id)))
	elif kind in Content.FUERZA: ghost = Estaciones.crear(self,Vector3.ZERO,kind)
	elif kind=="rower": ghost = Art.rower(self,Vector3.ZERO)
	elif kind=="dumbbells": ghost = StrengthArt.dumbbell_station(self,Vector3.ZERO)
	elif kind=="press": ghost = StrengthArt.bench_press(self,Vector3.ZERO)
	elif kind=="drink" or kind=="snack": ghost = Art.vending(self,Vector3.ZERO,kind)
	else: ghost = Art.stool(self,Vector3.ZERO)
	if fixture_id=="" and not desplazando: Estaciones.marcar(ghost,kind,model_id)
	if move_id>=0 and not desplazando: cosmetics.Pieles.aplicar(ghost,cosmetics.acabado(str(move_id)))
	elif not fixture_id.is_empty(): cosmetics.Pieles.aplicar(ghost,cosmetics.acabado(fixture_id))
	if fixture_id.is_empty(): ghost.scale = Content.FURNITURE[kind].scale
	if fixture_id==Upper.STAIRS and not fixture_state.has(fixture_id):
		var spot = _find_stairs_spot()
		ghost_cell = Vector2i(int(spot.get("x",-1)),int(spot.get("y",-1)))
		placement_turns = int(spot.get("turns",turns))
	else: ghost_cell = Vector2i(int(_fixture_data(fixture_id).x),int(_fixture_data(fixture_id).y)) if not fixture_id.is_empty() else (Vector2i(int(_item_by_id(move_id).x),int(_item_by_id(move_id).y)) if move_id>=0 else Vector2i(-1,-1))
	ghost.rotation.y = float(placement_turns)*PI/2.0
	ui.close_drawer()
	if move_id<0 and fixture_id.is_empty() and (not gestos.activo() or kind in Murales.TIPOS):
		for y in range(astar.region.size.y):
			for x in range(astar.region.size.x):
				if _placement_allowed(Vector2i(x,y)):
					ghost_cell = Vector2i(x,y)
					break
			if ghost_cell.x>=0: break
		if ghost_cell.x<0 and kind in Murales.TIPOS:
			placement_turns = 3
			for x in grid_size().x:
				if _placement_allowed(Vector2i(x,0)):
					ghost_cell = Vector2i(x,0)
					break
			ghost.rotation.y = float(placement_turns)*PI/2
	ghost_valid = _placement_allowed(ghost_cell)
	ghost.position = _ghost_position()
	ghost.visible = astar.is_in_boundsv(ghost_cell) and not gestos.activo()
	_refresh_selection_tiles()
	_refresh_footprint_preview()
	if gestos.activo():
		ui.toast("Tocá una pared a la altura deseada." if kind in Murales.TIPOS else "Tocá una pared de tres paneles o más." if kind=="door" else "Tocá para marcar. Arrastrá para mover la cámara.")
	else: ui.toast("Ubicá el objeto en el piso. Su huella en rojo indica que no cabe.")
	ui.refresh()
func _mostrar_paneles():
	for m in ocultos:
		if is_instance_valid(m): m.show()
	ocultos.clear()

func _refresh_footprint_preview():
	_mostrar_paneles()
	_restaurar_union()
	if not desplazando and selected_decor=="door" and ghost.visible and ghost_valid:
		for p in _paneles_puerta(ghost_cell):
			for m in decor_nodes[p.uid].get_children():
				if m.visible:
					m.hide()
					ocultos.append(m)
	for tile in footprint_preview.get_children(): tile.queue_free()
	if selected_decor.is_empty() or selected_decor in Murales.TIPOS: return
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.27,0.72,0.55,0.62) if ghost_valid else Color(0.88,0.35,0.25,0.62)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if gestos.activo() and not ghost.visible:
		if inicio_muro.x>=0:
			mat.albedo_color = Color(0.94,0.69,0.24,0.8)
			Art.box(footprint_preview,_point(inicio_muro)+floor_offset(active_floor)+Vector3.UP*0.05,Vector3(0.48,0.01,0.48),mat,0.002)
		return
	var huella = celdas_muro if inicio_muro.x>=0 else Content.footprint(selected_decor,ghost_cell,placement_turns)
	if desplazando:
		huella = []
		var origen = conjunto[moving_item_id]
		for p in conjunto.values():
			for c in _item_cells(p): huella.append(c+ghost_cell-Vector2i(origen.x,origen.y))
	var encaje = not desplazando and selected_decor in Arquitectura.MUROS and ghost_valid and ghost.visible
	if encaje: _previsualizar_union(huella)
	for cell in huella:
		if not astar.is_in_boundsv(cell): continue
		var position = _point(cell)
		position.y = 0.104+floor_offset(active_floor).y
		Art.box(footprint_preview,position,Vector3(0.46,0.009,0.46),mat,0.003)
		if not encaje and inicio_muro.x>=0 and cell!=huella[-1]:
			var panel = Art.box(footprint_preview,position+Vector3.UP*0.5,Vector3(0.49,1.0,0.12),mat,0)
			panel.rotation.y = placement_turns*PI/2
func _refresh_selection_tiles():
	for tile in selection_tiles.get_children(): tile.queue_free()
	if not build_mode or not selected_decor.is_empty(): return
	var cells: Array[Vector2i] = []
	if not conjunto.is_empty():
		for p in conjunto.values(): cells.append_array(_item_cells(p))
	elif selected_fixture=="letrero": return
	elif not selected_fixture.is_empty():
		cells = _fixture_cells(selected_fixture)
	else:
		var item = _item_by_id(selected_item_id)
		if item.is_empty() or item.has("fila"): return
		cells = _item_cells(item)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.31,0.68,0.55,0.38)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for cell in cells:
		if not astar.is_in_boundsv(cell): continue
		var position = _point(cell)
		position.y = 0.094+floor_offset(active_floor).y
		Art.box(selection_tiles,position,Vector3(0.47,0.008,0.47),mat,0.003)
# Floating "cancel" while placing: drops the ghost, keeps the original piece.
func cancel_placement():
	if not selected_decor.is_empty(): gym_audio.cue("guardar")
	_cancel_placement()
	if auto_end_build: toggle_build_mode()
	ui.refresh()
func _cancel_placement():
	if is_instance_valid(ui): ui.exterior.limpiar()
	muro_base = ""
	perimetro_entero = false
	var colgado = selected_decor in Murales.TIPOS or desplazando
	borrador_mural = {}
	trasladando_inicial = ""
	if desplazando:
		for p in conjunto.values(): decor_nodes[p.uid].show()
	conjunto = {}
	desplazando = false
	_restaurar_union()
	giro_manual = Vector2i(-1,-1)
	_mostrar_paneles()
	if gestos: gestos.reiniciar()
	inicio_muro = Vector2i(-1,-1)
	celdas_muro.clear()
	estilo_nuevo = ""
	inventory_index = -1
	dragging_object = false
	grab_offset = Vector2i.ZERO
	if moving_item_id>=0 and decor_nodes.has(moving_item_id):
		decor_nodes[moving_item_id].visible = int(_item_by_id(moving_item_id).get("level",0))==active_floor
	if not moving_fixture.is_empty() and fixture_nodes.has(moving_fixture): fixture_nodes[moving_fixture].visible = true
	if is_instance_valid(ghost): ghost.queue_free()
	ghost = null
	selected_decor = ""
	selected_model = "kora"
	moving_item_id = -1
	moving_fixture = ""
	placement_turns = 0
	reloj.cancelar()
	reloj.elegido = false
	if colgado: orientar_corte()
	if is_instance_valid(footprint_preview):
		for tile in footprint_preview.get_children(): tile.queue_free()
	if is_instance_valid(selection_tiles): _refresh_selection_tiles()
func _placement_allowed(cell: Vector2i, kind: String = "", turns: int = -1, ignore_id: int = -2, ignore_fixture: String = "") -> bool:
	if active_floor==2: return false
	if desplazando and kind.is_empty(): return _desplazar(cell)
	if kind.is_empty(): kind = selected_decor
	if turns<0: turns = placement_turns
	if ignore_id==-2: ignore_id = moving_item_id
	if ignore_fixture.is_empty(): ignore_fixture = moving_fixture
	if kind=="door" and _paneles_puerta(cell,turns).size()!=3: return false
	if kind==Upper.STAIRS: return _stairs_allowed({"x":cell.x,"y":cell.y,"turns":turns})
	if not Content.FURNITURE.has(kind) and not Content.FIXTURES.has(kind): return false
	if kind in Murales.TIPOS:
		if not astar.is_in_boundsv(cell): return false
		var p = borrador_mural if not borrador_mural.is_empty() and selected_decor==kind and cell==ghost_cell else _anclaje(kind,cell,turns)
		return Murales.libre(self,p,ignore_id,trasladando_inicial)
	return _validar_huella(Content.footprint(kind,cell,turns),kind,turns,ignore_id,ignore_fixture,cell)

# Validar el trazo completo en un recorrido antes de cobrar o crear piezas.
func _validar_huella(candidate_cells: Array[Vector2i],kind: String,turns: int,ignore_id: int,ignore_fixture: String,cell := Vector2i.ZERO, pasos := {}) -> bool:
	var occupied = {}
	for id in Content.FIXTURES:
		if active_floor!=0 or id==ignore_fixture: continue
		for used in _fixture_cells(id): occupied[used] = true
	for item in decorations:
		if kind=="conjunto" and conjunto.has(item.uid): continue
		if int(item.get("level",0))!=active_floor or int(item.get("uid",-1))==ignore_id: continue
		if item.has("fila"): continue
		if item.kind=="door": pasos[Vector2i(item.x,item.y)] = item.turns
		if kind=="door" and _sustituible(item,candidate_cells,turns): continue
		for used in _item_cells(item): occupied[used] = true
	var landing: Array[Vector2i] = []
	if has_stairs():
		var geometry = _stairs_geometry()
		for used in geometry.cells: occupied[used] = true
		landing = geometry.bottom if active_floor==0 else geometry.top
	for used in candidate_cells:
		if not astar.is_in_boundsv(used) or _base_blocked(used) or occupied.has(used) or used in landing: return false
		if active_floor==0 and _construction_reserved(used): return false
		occupied[used] = true
	if kind=="door": pasos[cell] = turns
	for centro in pasos:
		for lado in Arquitectura.accesos(centro,pasos[centro]):
			if _base_blocked(lado) or occupied.has(lado): return false
	for centro in pasos: occupied.erase(centro)
	var reachable = _reachable_from_entrance(occupied)
	for centro in pasos:
		if kind=="door" and centro==cell and not reachable.has(centro): return false
	if active_floor==0 and not landing.is_empty() and not landing.any(func(cell): return reachable.has(cell)): return false
	var reception_cells = candidate_cells if kind=="reception" else _fixture_cells("reception")
	if active_floor==0 and not retirados.has("reception") and not _has_reachable_access(reception_cells,occupied,reachable): return false
	var treadmill_cells = candidate_cells if ignore_fixture=="treadmill" else _fixture_cells("treadmill")
	var division = kind in Arquitectura.MUROS or kind=="conjunto"
	if active_floor==0 and not retirados.has("treadmill") and not _has_reachable_access(treadmill_cells,occupied,reachable):
		if ignore_fixture=="treadmill" or _treadmill_in_use() or not machine_queues.get("treadmill",[]).is_empty(): return false
		if not division and not sin_paso.has("treadmill"): return false
	if kind=="bathroom" and not reachable.has(Arquitectura.puerta(cell,turns)): return false
	if (kind in SELLABLE_KINDS or kind=="treadmill") and not _has_reachable_access(candidate_cells,occupied,reachable): return false
	if not tecnico.actor.is_empty():
		var lugar = tecnico.actor.node.position
		if floor_of(lugar)==active_floor and not _on_stairs(lugar) and not reachable.has(_cell(lugar)): return false
	for personal in limpiadores.values():
		var pos = personal.c.node.position
		if floor_of(pos)==active_floor and not _on_stairs(pos) and not reachable.has(_cell(pos)): return false
	for c in clients:
		if c.stage=="offsite" or floor_of(c.node.position)!=active_floor or _on_stairs(c.node.position): continue
		var current = _celda_cliente(c)
		if current in candidate_cells: return false
		if c.stage in ON_FOOT_STAGES and not reachable.has(current): return false
		if c.stage=="approaching" and c.preference in ["mirror","stretch","water"] and not reachable.has(_cell(c.activity_spot)) and floor_of(c.activity_spot)==active_floor: return false
	for item in decorations:
		if int(item.get("level",0))!=active_floor or int(item.get("uid",-1))==ignore_id: continue
		if item.kind=="bathroom":
			var acceso = Arquitectura.puerta(Vector2i(item.x,item.y),item.turns)
			if occupied.has(acceso) or (not reachable.has(acceso) and not division and not sin_paso.has(item.uid)): return false
		if not (item.kind in SELLABLE_KINDS or item.kind=="treadmill"): continue
		if _has_reachable_access(_item_cells(item),occupied,reachable): continue
		if _item_in_use(item) or not machine_queues.get(_machine_key(item),[]).is_empty(): return false
		if not division and not sin_paso.has(item.uid): return false
	return true
func _floor_position(screen: Vector2) -> Vector3:
	var plane = Plane(Vector3.UP,0.07+floor_offset(active_floor).y)
	var hit = plane.intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))
	return hit if hit != null else Vector3(100,0,100)
func _update_ghost(cell: Vector2i):
	if selected_decor in Murales.TIPOS:
		var mejor = {}
		for cara in [0,1,2,3]:
			if not reloj.a_la_vista(Murales.LADOS[cara]): continue
			var p = _anclaje(selected_decor,cell,cara)
			if Murales.soporte(self,p):
				mejor = p
				if Murales.libre(self,p,moving_item_id,trasladando_inicial): break
		_mostrar_mural(mejor)
		return
	if cell==ghost_cell and ghost.visible: return
	if not desplazando and selected_decor=="door" and astar.is_in_boundsv(cell):
		cell = _anclar_puerta(cell)
		if cell==ghost_cell and ghost.visible: return
	ghost_cell = cell
	if inicio_muro.x>=0:
		_plano_muro(cell)
		_refresh_footprint_preview()
		ui.refresh()
		return
	if not desplazando: _orientar_panel(cell)
	ghost_valid = _placement_allowed(cell)
	ghost.position = _ghost_position()
	ghost.visible = astar.is_in_boundsv(cell) and (desplazando or selected_decor!="door" or _paneles_puerta(cell).size()==3)
	_refresh_footprint_preview()
	ui.refresh()
func _start_object_drag():
	if drag_target.has("paseo"):
		ui.exterior.iniciar_arrastre(drag_target.paseo,drag_start)
		return
	# Una pared se mueve desde su botón. Apoyarse en ella para recorrer
	# el cuarto no debe arrancar un panel ni abrir un hueco por accidente.
	if drag_target.has("item") and _item_by_id(drag_target.item).get("kind","") in ["partition","glass_wall","door"]:
		drag_target = {}
		dragging_view = true
		call("_pan_pixels",get_viewport().get_mouse_position()-drag_last)
		drag_last = get_viewport().get_mouse_position()
		return
	if drag_target.get("fixture","")=="reloj":
		select_fixture("reloj")
		reloj.empezar(drag_start,true)
		ui.refresh()
		return
	if drag_target.has("item"): select_item(int(drag_target.item))
	else: select_fixture(str(drag_target.fixture))
	move_selected()
	if selected_decor in Murales.TIPOS:
		pointer_down = false
		drag_target = {}
		dragging_object = true
		return
	if selected_decor.is_empty():
		pointer_down = false
		return
	# Keep the grabbed point under the pointer, even on long machines.
	grab_offset = ghost_cell - _cell(_floor_position(drag_start))
	dragging_object = true
func _finish_object_drag(screen: Vector2, drop: bool):
	if ui.exterior.tipo!="":
		dragging_object = false
		pointer_down = false
		drag_target = {}
		if drop: ui.exterior.apuntar(screen)
		if drop and ui.exterior.valido: ui.exterior.confirmar()
		else:
			if drop: gym_audio.cue("bloqueado")
			cancel_placement()
		return
	if selected_decor in Murales.TIPOS:
		dragging_object = false
		pointer_down = false
		if drop: apuntar_mural(screen)
		if drop and ghost_valid: _place(ghost_cell)
		else: cancel_placement()
		return
	var cell = _cell(_floor_position(screen)) + grab_offset
	dragging_object = false
	pointer_down = false
	if drop and _placement_allowed(cell): _place(cell)
	else:
		_cancel_placement()
		if drop: gym_audio.cue("bloqueado")
		ui.toast("Objeto en su lugar original.")
		ui.refresh()
# Si se toca el extremo de una pared, desplazar el centro una casilla
# hacia adentro. Nunca saltar al otro lado de un hueco ni a otra planta.
func _anclar_puerta(celda: Vector2i) -> Vector2i:
	for p in decorations:
		if p.kind not in Arquitectura.MUROS or int(p.get("level",0))!=active_floor or Vector2i(p.x,p.y)!=celda: continue
		placement_turns = int(p.turns)
		ghost.rotation.y = placement_turns*PI/2
		var eje = Vector2i.RIGHT if placement_turns%2==0 else Vector2i.DOWN
		for centro in [celda,celda-eje,celda+eje]:
			if _paneles_puerta(centro).size()==3 and _placement_allowed(centro): return centro
		break
	return celda

func _sustituible(item: Dictionary, celdas: Array, giro: int) -> bool:
	return item.kind in Arquitectura.MUROS and int(item.turns)%2==giro%2 and Vector2i(item.x,item.y) in celdas

func _paneles_puerta(cell: Vector2i, giro := -1) -> Array:
	var direccion = placement_turns if giro<0 else giro
	var celdas = Content.footprint("door",cell,direccion)
	return decorations.filter(func(p): return int(p.get("level",0))==active_floor and _sustituible(p,celdas,direccion))

# Sólo al confirmar y una vez validado el coste. Conservar los acabados.
func _abrir_hueco(cell: Vector2i):
	for p in _paneles_puerta(cell):
		_guardar_lote(p.kind,"",1,100.0,"Del gimnasio",cosmetics.acabado(str(p.uid)))
		cosmetics.estilos.erase(str(p.uid))
		decorations.erase(p)
		decor_nodes[p.uid].hide()
		decor_nodes[p.uid].queue_free()
		decor_nodes.erase(p.uid)

func _place(cell: Vector2i):
	if desplazando:
		_soltar_conjunto(cell)
		return
	if trazando():
		_trazar_muro(cell)
		return
	if not _placement_allowed(cell):
		gym_audio.cue("bloqueado")
		ui.toast("Elegí una pared con tres paneles seguidos y paso libre." if selected_decor=="door" else "No cabe ahí o dejaría un equipo sin acceso.")
		return
	if selected_decor in Murales.TIPOS and (borrador_mural.is_empty() or cell!=ghost_cell):
		borrador_mural = _anclaje(selected_decor,cell,placement_turns)
	if not moving_fixture.is_empty():
		var placed_fixture = moving_fixture
		var first_stairs = placed_fixture==Upper.STAIRS and not fixture_state.has(Upper.STAIRS)
		if first_stairs: fixture_state[Upper.STAIRS] = {}
		var state = _fixture_data(placed_fixture)
		state.x = cell.x
		state.y = cell.y
		state.turns = placement_turns
		_cancel_placement()
		if first_stairs: _spawn_stairs()
		else: _apply_fixture_transform(placed_fixture)
		_rebuild_obstacles()
		_save()
		ui.toast("Escaleras colocadas: los clientes ya pueden subir al segundo piso." if first_stairs else "Objeto movido.")
		if first_stairs:
			ObraFx.ritmo(gym_audio,4)
			ui.build_cards.celebrate("storey")
		else: gym_audio.cue(gym_audio.apoyo(placed_fixture))
		ui.refresh()
		return
	if moving_item_id>=0:
		if selected_decor=="door": _abrir_hueco(cell)
		var moved = _item_by_id(moving_item_id)
		moved.x = cell.x
		moved.y = cell.y
		moved.turns = placement_turns
		moved.level = active_floor
		if selected_decor in Murales.TIPOS: moved.merge(borrador_mural,true)
		decor_nodes[moving_item_id].position = _item_position(moved)
		decor_nodes[moving_item_id].rotation.y = float(placement_turns)*PI/2.0
		if moved.has("fila"):
			Murales.orientar(self,decor_nodes[moving_item_id],moved)
			if moved.kind=="wall_mirror": decor_nodes[moving_item_id].get_child(0).soporte = 0
		_cancel_placement()
		_rebuild_obstacles()
		_save()
		gym_audio.cue(gym_audio.apoyo(moved.kind))
		ui.toast("Objeto movido.")
		ui.refresh()
		return
	var price = Content.price(selected_decor,selected_model)
	if trasladando_inicial=="" and inventory_index<0 and coins < price:
		gym_audio.cue("bloqueado")
		ui.toast("Te faltan "+str(price-coins)+" monedas. Las cuotas y las ventas te ayudan a ahorrar.")
		return
	if selected_decor=="door": _abrir_hueco(cell)
	var item = {"uid":next_item_id,"kind":selected_decor,"x":cell.x,"y":cell.y,"turns":placement_turns,"price":price}
	if selected_decor in Murales.TIPOS: item.merge(borrador_mural,true)
	if active_floor==1: item.level = 1
	next_item_id += 1
	if selected_decor in Content.MACHINE_KINDS: item.condition = 100.0
	if selected_decor=="bike" or Content.gama(selected_decor,selected_model)>0: item.model = selected_model
	decorations.append(item)
	if trasladando_inicial!="":
		if trasladando_inicial=="treadmill": item.condition = estado_cinta
		_retirar(trasladando_inicial)
	elif inventory_index>=0:
		var lote = inventory[inventory_index]
		if item.has("condition"): item.condition = lote.condition
		lote.count -= 1
		if lote.count==0: inventory.remove_at(inventory_index)
	else:
		coins -= price
	cosmetics.elegir(str(item.uid),estilo_nuevo)
	_spawn_decoration(item)
	if item.kind in Arquitectura.TIPOS: ObraFx.montar([decor_nodes[int(item.uid)]],gym_audio)
	else:
		Fx.pop_in(decor_nodes[int(item.uid)])
		gym_audio.cue(gym_audio.apoyo(item.kind))
	_rebuild_obstacles()
	_cancel_placement()
	if auto_end_build: toggle_build_mode()
	_save()
	ui.toast(Content.nombre_equipo(item.kind,item.get("model",""))+" ya está disponible." if item.kind in Content.FUERZA or Content.gama(item.kind,item.get("model",""))>0 else placed_message(item))
	if item.kind=="bike": tutorial_event("bike_placed")
	ui.refresh()
func _spawn_decoration(item: Dictionary):
	var pos = _item_position(item)
	var node: Node3D
	if item.kind in ["rack","bench","water"]: node = _crear_basico(decor_root,item.kind,pos)
	elif item.kind=="treadmill": node = Art.treadmill(decor_root,pos)
	elif item.kind in Arquitectura.TIPOS: node = Arquitectura.crear(decor_root,pos,item.kind)
	elif item.kind=="desk": node = Art.desk(decor_root,pos)
	elif item.kind in Murales.TIPOS: node = crear_mural(decor_root,item.kind,true)
	elif item.kind=="mirror": node = _standing_mirror(decor_root,pos,true)
	elif item.kind == "plant": node = Art.plant(decor_root,pos)
	elif item.kind == "bike":
		if bike_position==Vector3.ZERO: bike_position = pos
		node = Art.bike(decor_root,pos,Content.BIKES.find(Content.bike(str(item.get("model","kora")))))
	elif item.kind in Content.FUERZA: node = Estaciones.crear(decor_root,pos,item.kind)
	elif item.kind == "rower": node = Art.rower(decor_root,pos)
	elif item.kind == "dumbbells": node = StrengthArt.dumbbell_station(decor_root,pos)
	elif item.kind == "press": node = StrengthArt.bench_press(decor_root,pos)
	elif item.kind in ["drink","snack"]: node = Art.vending(decor_root,pos,item.kind)
	else: node = Art.stool(decor_root,pos)
	Estaciones.marcar(node,item.kind,item.get("model",""))
	node.rotation.y = float(item.get("turns",0))*PI/2.0
	# Imported vending machines are sized in Art; the catalog squash is for
	# the old box shapes only.
	if not item.kind in ["drink","snack"]: node.scale = Content.FURNITURE[str(item.kind)].scale
	node.visible = int(item.get("level",0))==active_floor
	decor_nodes[int(item.uid)] = node
	if item.has("fila"): Murales.orientar(self,node,item)
	cosmetics.Pieles.aplicar(node,cosmetics.acabado(str(item.uid)))
func _item_at(screen: Vector2) -> int:
	return int(_build_object_at(screen).get("item",-1))
func _fixture_at(screen: Vector2) -> String:
	return str(_build_object_at(screen).get("fixture",""))
func _build_object_at(screen: Vector2) -> Dictionary:
	var ray_origin = camera.project_ray_origin(screen)
	var ray_direction = camera.project_ray_normal(screen)
	var floor_hit = _floor_position(screen)
	var max_distance = ray_origin.distance_to(floor_hit) if floor_hit.x<50.0 else INF
	var closest = max_distance
	var result = {}
	for id in fixture_nodes:
		var distance = _mesh_hit_distance(fixture_nodes[id],ray_origin,ray_direction)
		if distance<closest:
			closest = distance
			result = {"fixture":id}
	for id in decor_nodes:
		var distance = _mesh_hit_distance(decor_nodes[id],ray_origin,ray_direction)
		if distance<closest:
			closest = distance
			result = {"item":id}
	if build_mode and active_floor==0 and sign_label.visible and _mesh_hit_distance(world.get_node("PlacaClub"),ray_origin,ray_direction)<closest:
		return {"fixture":"letrero"}
	if build_mode and active_floor==0 and _mesh_hit_distance(wall_clock.get_parent(),ray_origin,ray_direction)<closest:
		return {"fixture":"reloj"}
	if build_mode and result.is_empty() and floor_paint<0:
		var planta = room_shell if active_floor==0 else upper_deck
		for lado in Room.NORMALES:
			for altura in ["Alta","Baja"]:
				var cara = planta.get_node("Perimetro/"+lado+altura)
				if not cara.visible: continue
				var distancia = _mesh_hit_distance(cara,ray_origin,ray_direction)
				if distancia<closest:
					closest = distancia
					result = {"muro":lado,"punto":ray_origin+ray_direction*distancia}
	if build_mode and active_floor==0 and floor_paint<0:
		if result.is_empty(): closest = INF
		for id in nodos_paseo:
			var distancia = _mesh_hit_distance(nodos_paseo[id],ray_origin,ray_direction)
			if distancia<closest:
				closest = distancia
				result = {"paseo":id}
	if result.is_empty():
		var cell = _cell(floor_hit)
		for id in fixture_nodes:
			if active_floor==0 and cell in _fixture_cells(id): return {"fixture":id}
		for item in decorations:
			if not item.has("fila") and active_floor==int(item.get("level",0)) and cell in _item_cells(item): return {"item":int(item.uid)}
	return result
func _mesh_hit_distance(root_node: Node3D, ray_origin: Vector3, ray_direction: Vector3) -> float:
	if not root_node.visible: return INF
	var closest = INF
	var mallas = root_node.find_children("*","MeshInstance3D",true,false)
	if root_node is MeshInstance3D: mallas.append(root_node)
	for mesh_node in mallas:
		var mesh: MeshInstance3D = mesh_node
		var inverse = mesh.global_transform.affine_inverse()
		var local_origin = inverse*ray_origin
		var local_direction = inverse.basis*ray_direction
		var hit = mesh.get_aabb().intersects_ray(local_origin,local_direction)
		if hit!=null:
			closest = minf(closest,ray_origin.distance_to(mesh.global_transform*hit))
	return closest
func undo_decoration():
	var index = -1
	for i in range(decorations.size()-1,-1,-1):
		if int(decorations[i].get("level",0))==active_floor and decorations[i].kind in ["plant","stool","desk","mirror","wall_mirror"]:
			index = i
			break
	if index<0:
		ui.toast("Todavía no colocaste decoraciones.")
		return
	var item = decorations[index]
	cosmetics.estilos.erase(str(item.uid))
	decorations.remove_at(index)
	coins += int(item.price)
	if decor_nodes.has(int(item.uid)):
		decor_nodes[int(item.uid)].queue_free()
		decor_nodes.erase(int(item.uid))
	_rebuild_obstacles()
	_save()
	gym_audio.cue("guardar")
	ui.toast("Última decoración retirada. Monedas devueltas.")
	ui.refresh()
func can_sell(item: Dictionary) -> bool:
	return item.has("uid") and Content.FURNITURE.has(item.get("kind",""))
func sell_value(item: Dictionary) -> int:
	return floori(float(item.get("price",0))*SELL_REFUND_RATE)
func sell_selected():
	if ui.exterior.elegido!="":
		ui.exterior.retirar(false)
		return
	if build_mode and selected_decor=="" and not repuesto().is_empty():
		_baja_inicial(false)
		return
	if not conjunto.is_empty() and not desplazando:
		_quitar_conjunto(false)
		return
	var item = _item_by_id(selected_item_id)
	if not build_mode or not selected_decor.is_empty() or not can_sell(item): return
	if _item_in_use(item):
		gym_audio.cue("bloqueado")
		ui.toast("Esperá a que termine el cliente que usa este equipo.")
		return
	var refund = sell_value(item)
	var uid = int(item.uid)
	decorations.erase(item)
	cosmetics.estilos.erase(str(uid))
	coins += refund
	if decor_nodes.has(uid):
		decor_nodes[uid].queue_free()
		decor_nodes.erase(uid)
	selected_item_id = -1
	_rebuild_obstacles()
	_refresh_selection_tiles()
	_save()
	gym_audio.cue("coin")
	ui.toast("Equipo vendido  ·  +"+str(refund)+" monedas")
	ui.refresh()
# Repairs every placed machine; the cost scales with wear and purchase price.
func repair_machines():
	var cost = coste_reparacion(-1)
	for item in decorations:
		if item.kind in Content.MACHINE_KINDS: cost += coste_pieza(item)
	if cost==0:
		ui.toast("Las máquinas están en buen estado.")
		return
	if coins<cost:
		gym_audio.cue("bloqueado")
		ui.toast("Necesitás "+str(cost)+" monedas para repararlas.")
		return
	coins -= cost
	estado_cinta = 100.0
	for item in decorations:
		if item.kind in Content.MACHINE_KINDS: item.condition = 100.0
	_save()
	gym_audio.cue("reparar")
	ui.toast("Máquinas reparadas por "+str(cost)+" monedas.")
	ui.refresh()

func _store_item(kind: String, model_id: String, count: int, source: String) -> bool:
	return _guardar_lote(kind,model_id,count,100.0,source)

func _guardar_lote(kind: String, model_id: String, count: int, estado: float, origen: String, estilo := "") -> bool:
	if count<=0: return false
	if not Content.FURNITURE.has(kind) and not (kind.begins_with("exterior:") and Frente.PIEZAS.has(kind.trim_prefix("exterior:"))): return false
	if kind=="bike" and not Content.BIKES.any(func(b): return b.id==model_id): return false
	if not cosmetics.disenos.has(estilo): estilo = ""
	var modelo = model_id if kind=="bike" or Content.gama(kind,model_id)>0 else ""
	for lote in inventory:
		if lote.kind==kind and lote.model==modelo and lote.condition==estado and lote.source==origen and lote.get("estilo","")==estilo:
			lote.count += count
			return true
	inventory.append({"kind":kind,"model":modelo,"count":count,"condition":estado,"source":origen,"estilo":estilo})
	return true

func guardar_seleccion():
	if ui.exterior.elegido!="":
		ui.exterior.retirar(true)
		return
	if build_mode and selected_decor=="" and not repuesto().is_empty():
		_baja_inicial(true)
		return
	if not conjunto.is_empty() and not desplazando:
		_quitar_conjunto(true)
		return
	var item = _item_by_id(selected_item_id)
	if not build_mode or not selected_decor.is_empty() or item.is_empty(): return
	if _item_in_use(item):
		gym_audio.cue("bloqueado")
		ui.toast("Esperá a que termine el cliente.")
		return
	_guardar_lote(item.kind,str(item.get("model","")),1,float(item.get("condition",100)),"Del gimnasio",cosmetics.acabado(str(item.uid)))
	cosmetics.estilos.erase(str(item.uid))
	decorations.erase(item)
	var node = decor_nodes[selected_item_id]
	node.hide()
	node.queue_free()
	decor_nodes.erase(selected_item_id)
	selected_item_id = -1
	_rebuild_obstacles()
	_refresh_selection_tiles()
	_save()
	gym_audio.cue("guardar")
	ui.toast("Mueble guardado en el inventario.")
	ui.refresh()

func iniciar_desde_inventario(indice: int):
	if indice<0 or indice>=inventory.size(): return
	var lote = inventory[indice]
	if lote.kind.begins_with("exterior:"):
		ui.exterior.elegir(lote.kind.trim_prefix("exterior:"),"",indice)
		return
	if not build_mode:
		toggle_build_mode()
		auto_end_build = true
	_begin_placement(lote.kind,lote.model,0,-1)
	inventory_index = indice
	estilo_nuevo = lote.get("estilo","")
	cosmetics.Pieles.aplicar(ghost,estilo_nuevo)

func cargar_inventario(datos):
	inventory.clear()
	if not datos is Array: return
	for lote in datos:
		if not lote is Dictionary: continue
		_guardar_lote(str(lote.get("kind","")),str(lote.get("model","")),int(lote.get("count",0)),clampf(float(lote.get("condition",100)),0,100),str(lote.get("source","")),str(lote.get("estilo","")))

func trasladar_seleccion():
	if not has_stairs() or not conjunto.is_empty(): return
	if not repuesto().is_empty():
		var origen = "reloj" if reloj.elegido else selected_fixture
		if not _disponible(origen): return
		switch_floor(1)
		_begin_placement(REPUESTOS[origen],"",0 if origen in Murales.TIPOS else int(_fixture_data(origen).turns),-1)
		trasladando_inicial = origen
		estilo_nuevo = cosmetics.acabado(origen)
		cosmetics.Pieles.aplicar(ghost,estilo_nuevo)
		ui.refresh()
		return
	var item = _item_by_id(selected_item_id)
	if not has_stairs() or item.is_empty() or _item_in_use(item): return
	var destino = 1-active_floor
	var id = selected_item_id
	switch_floor(destino)
	_begin_placement(item.kind,str(item.get("model","")),int(item.turns),id)
	ui.toast("Tocá una casilla libre para trasladar el mueble.")

func _acabar_madera(wood: StandardMaterial3D,indice: int,planta: int):
	var premium = Content.cosmetic(str(cosmetics.equipped.get(cosmetics.clave("floor",planta),"")))
	wood.albedo_texture = load(Floors.FLOORS+Floors.WOOD+"_Color.jpg")
	wood.normal_enabled = true
	wood.uv1_scale = Vector3.ONE/Floors.WOOD_TILE
	wood.albedo_color = Floors.WALNUT if indice==1 else Floors.OAK
	if not premium.is_empty():
		wood.albedo_color = Color(premium.color).lightened(0.25)
		if premium.id=="piso_bambu":
			wood.albedo_texture = Art.Acabados.FRESNO
			wood.normal_enabled = false
			wood.uv1_scale = Vector3(0.5,0.25,0.5)
		elif not bool(premium.get("grain",true)):
			var marmol = premium.id=="piso_marmol"
			wood.albedo_texture = Art.Acabados.MARMOL if marmol else Art.Acabados.LAJA
			wood.uv1_scale = Vector3.ONE/(4.0 if marmol else 3.0)
			wood.albedo_color = Color(premium.color)
			wood.normal_enabled = false

func _machine_stats(item: Dictionary) -> Dictionary:
	if not item.has("kind"): return Content.TREADMILL
	return super._machine_stats(item)


func comprar_exterior(tipo: String,lugar: int) -> bool:
	if not Frente.PIEZAS.has(tipo) or lugar<0 or lugar>=5 or frente.has(str(lugar)): return false
	var sitio = Frente.original(lugar,(grid_size().x-16)*2)
	if not Frente.cabe(self,tipo,Frente.centro(sitio),0): return false
	var precio = Frente.PIEZAS[tipo].precio
	if coins<precio:
		gym_audio.cue("bloqueado")
		return false
	coins -= precio
	frente[str(lugar)] = tipo
	pos_paseo[str(lugar)] = sitio
	gym_audio.cue("madera")
	actualizar_frente()
	_save()
	ui.refresh()
	return true

func retirar_exterior(lugar: int):
	var clave = str(lugar)
	if not frente.has(clave): return
	coins += floori(Frente.PIEZAS[frente[clave]].precio*0.5)
	frente.erase(clave)
	pos_paseo.erase(clave)
	cosmetics.estilos.erase("paseo:"+clave)
	gym_audio.cue("coin")
	actualizar_frente()
	_save()
	ui.refresh()

func exterior_items() -> Array:
	var lista = []
	for id in frente:
		if Frente.INICIALES.has(id): continue
		var tipo = frente[id]
		lista.append({"kind":tipo,"street_appeal":Frente.PIEZAS[tipo].atractivo,"music":tipo=="speaker"})
	return lista

# Las citas de clientes todavía adentro siguen en el calendario. Los que
# ya llegaron a la puerta tienen su propia fila, en orden de llegada.
var admision = preload("res://scripts/admision.gd").new()

func _reiniciar_obras():
	admision.reiniciar()
	super._reiniciar_obras()

func _refresh_storey_visibility():
	super._refresh_storey_visibility()
	_ubicar_personal()
	admision.mostrar(self)

func capacidad() -> Dictionary:
	var habilitados = decorations if sin_paso.is_empty() else decorations.filter(func(p): return not sin_paso.has(p.uid))
	var datos = admision.calcular(habilitados,grid_size(),expansion_stage+etapas_fondo,has_stairs(),_hay_cinta())
	if laboratorio.aforo_extra>0 and laboratorio.permite(): datos.aforo = maxi(datos.aforo,laboratorio.aforo_extra)
	return datos

func aforo() -> int:
	return capacidad().aforo

func membership_offer() -> Dictionary:
	var oferta = super.membership_offer()
	if not _hay_cinta() or not sin_paso.is_empty():
		var tipos = {"treadmill":true} if _hay_cinta() else {}
		var servicios = {}
		var calidad = 65.0 if _hay_cinta() else 0.0
		var cantidad = int(_hay_cinta())
		for p in decorations:
			if sin_paso.has(p.uid): continue
			if p.kind in ["drink","snack"]: servicios[p.kind] = true
			if p.kind in Content.MACHINE_KINDS and p.get("condition",100)>20:
				cantidad += 1
				tipos[p.kind] = true
				calidad += _machine_stats(p).quality
		oferta.services = servicios.size()
		oferta.machine_kinds = tipos.size()
		oferta.avg_quality = calidad/maxi(1,cantidad)
	# El mapa y el parqueo determinan el tránsito. El club capta una parte.
	oferta.transito = oferta.foot_traffic
	oferta.base_club = map_traits().foot_traffic*0.5
	oferta.capacidad = capacidad()
	oferta.foot_traffic = oferta.transito*oferta.capacidad.alcance/100.0
	return oferta

func _advance_calendar(dt: float):
	sim.offer = membership_offer()
	var cierre = sim.day_clock+dt>=sim.DAY_LENGTH
	if cierre: admision.cerrar(self)
	var resultado = sim.advance_calendar(dt,func(id): return not admision.en_fila(id) and _client(id).get("stage","")=="offsite")
	if cierre and sim.next_appointment==0:
		admision.programar(sim)
	var entradas = admision.hoy.entradas
	var cambio = admision.recibir(self,resultado.start)
	if active_floor==0 and admision.hoy.entradas>entradas: gym_audio.cue("entrada")
	var fin_clase = salon.avanzar(self)
	if resultado.changed or cambio or fin_clase: _save()

# Durante el tramo de la vereda al umbral todavía no hay una celda del
# local. Recalcular desde la entrada y conservar ese tramo al construir.
func _route_client(c: Dictionary, target: Vector3) -> bool:
	if c.stage!="arriving" or c.node.position.z<3.0: return super._route_client(c,target)
	var inicio = c.node.position
	c.node.position = _point(_cell(ENTRANCE))
	var ok = super._route_client(c,target)
	c.node.position = inicio
	c.route_start = inicio
	if ok and inicio.z>3.37: c.route.push_front(Vector3(0.4,-0.08,3.37))
	if ok and inicio.z>3.7 and inicio.x<0.2: c.route.push_front(Vector3(0.4,-0.12,3.76))
	return ok

const Planes = preload("res://scripts/planes_socios.gd")

func _prepare_routine(c: Dictionary, appointment: Dictionary):
	super._prepare_routine(c,appointment)
	c.pedido_guia = false
	c.sin_ayuda = false
	c.paso_guia = c.step
	if c.get("amenity","")=="snack" and not sim.is_unlocked("snack"): c.amenity = "drink"
	c.ultimo_equipo = ""
	c.objetivo = ""
	c.falta = ""
	c.abandonos_fila = 0
	c.salas = []
	c.adaptacion = sim.level<=2 and sim.week_number==1
	if c.routine.is_empty(): return
	var pedido = appointment.get("machine","")
	if c.id in Planes.PLANES:
		var reserva = pedido in Content.FUERZA or (c.routine.size()==1 and pedido in Content.MACHINE_KINDS)
		c.objetivo = pedido if reserva else Planes.objetivo(c.id,sim.today(),sim.level,_hay_cinta())
		if c.objetivo!="": c.falta = Planes.falta(self,c.objetivo)
	# Una reserva explícita tiene prioridad. Una máquina ocupada conserva su fila.
	if pedido in Content.FUERZA and c.falta=="" and not _machines_of(pedido).is_empty():
		c.routine[0] = pedido
		return
	if c.objetivo!="" and c.falta=="" and c.objetivo in c.routine: return
	var hueco = -1
	for i in range(c.routine.size()-1,0,-1):
		if not Routine.is_activity(c.routine[i]):
			hueco = i
			break
	if hueco<0: hueco = 0
	if c.objetivo!="" and c.falta=="":
		c.routine[hueco] = c.objetivo
		return
	# Si falta el equipo se conserva el reclamo y se intenta una alternativa.
	var mejor = -INF
	var elegida = ""
	for k in Content.FUERZA:
		var rotacion = float(absi(hash("%s/%d/%s"%[c.id,sim.today(),k]))%1000)/1000.0
		var afinidad = 18.0 if k in Planes.PLANES.get(c.id,[]) else 0.0
		for op in _machine_options(c,k):
			var valor = op.value + rotacion*12.0 + afinidad + (6.0 if op.available else 0.0)
			if valor>mejor:
				mejor = valor
				elegida = k
	if elegida!="": c.routine[hueco] = elegida

# Una máquina también puede averiarse o retirarse entre dos series.
func _skip_step(c: Dictionary,gave_up: bool):
	if c.has("salas") and c.id in Planes.PLANES:
		if gave_up:
			c.abandonos_fila += 1
		elif c.preference in Content.MACHINE_KINDS and c.falta=="":
			var motivo = Planes.falta(self,c.preference)
			if motivo!="":
				c.objetivo = c.preference
				c.falta = motivo
	super._skip_step(c,gave_up)

func _machine_workout(c: Dictionary) -> Vector3:
	if c.preference not in Content.FUERZA: return super._machine_workout(c)
	return _item_position(c.machine_item)+_turned_offset(Estaciones.puesto(c.preference),int(c.machine_item.turns))

func _training_yaw(c: Dictionary) -> float:
	if c.preference not in Content.FUERZA: return super._training_yaw(c)
	return Estaciones.frente(c.preference)+int(c.machine_item.turns)*PI/2

func _get_on(c: Dictionary,dt: float,sense: float) -> bool:
	if c.preference not in Content.FUERZA: return super._get_on(c,dt,sense)
	if c.get("way",[]).is_empty(): _plan_way(c,sense,false)
	var tramo = Subida.tramo(c.way,c.along,sense)
	var objetivo = tramo.fin if sense>0 else tramo.inicio
	var previo = c.along
	c.along = move_toward(c.along,objetivo,dt*Subida.VELOCIDAD)
	var avance = inverse_lerp(tramo.inicio,tramo.fin,c.along)
	var v = c.node
	var punto = c.way[tramo.indice-1].lerp(c.way[tramo.indice],avance)
	if not Transito.libre(self,v,v.position,punto):
		Transito.coordinar(self,c,punto)
		c.along = previo
		return false
	v.position = punto
	var hacia = atan2(tramo.rumbo.x,tramo.rumbo.z)
	if sense>0 and tramo.indice==c.way.size()-1 and avance>0.55: hacia = _training_yaw(c)
	v.rotation.y = lerp_angle(v.rotation.y,hacia,minf(1,dt*12))
	v.animate(dt,"walk")
	return c.along<=0.0001 if sense<0 else (tramo.indice==c.way.size()-1 and avance>=0.999 and absf(angle_difference(v.rotation.y,hacia))<0.13)

func _strength_frame(c: Dictionary):
	if c.preference not in Content.FUERZA:
		super._strength_frame(c)
		return
	var maquina = decor_nodes.get(c.machine_item.uid)
	if not is_instance_valid(maquina): return
	c.node.animate(0.0,"dumbbells")
	c.node.rotation.y = _training_yaw(c)
	var duracion = _training_time(c)
	Estaciones.animar(maquina,c.preference,minf(c.time,duracion),duracion,c.node)

func _step_stats(c: Dictionary) -> Dictionary:
	var datos = super._step_stats(c)
	if c.has("salas") and c.id in Planes.PLANES: c.salas.append(Planes.sala(self,c))
	if c.preference in Content.FUERZA or Content.gama(c.preference,c.machine_item.get("model",""))>0:
		c.ultimo_equipo = Content.nombre_equipo(c.preference,c.machine_item.get("model",""))
	return datos

func _routine_reason(c: Dictionary,trained: bool,result: Dictionary) -> String:
	if trained and c.get("ultimo_equipo","")!="" and c.skipped_steps==0 and c.waited<=8.0:
		if result.condition<45.0: return "Hace falta mantenimiento en %s."%c.ultimo_equipo
		if result.quality>=80 and result.comfort>=72: return "¡Qué cómodo entrenar en %s!"%c.ultimo_equipo
		if result.score>=68: return "Pude completar la rutina con %s."%c.ultimo_equipo
	return super._routine_reason(c,trained,result)

func _update_client(c: Dictionary, dt: float):
	if c.stage=="offsite" and not c.node.visible: return
	if c.stage=="offsite" and admision.en_fila(c.id):
		admision.avanzar(c,dt)
	else:
		var antes = c.stage
		if antes in ["mounting","dismounting"] and c.has("esperar") and Transito.turno(self,c,dt): return
		# El cliente sigue ejercitándose mientras espera la ayuda. No se libera
		# su equipo hasta terminar la serie o vencer el pedido.
		if antes=="training" and c.get("paso_guia",-1)!=c.step:
			if int(c.index)%3==0: c.pedido_guia = false
			c.paso_guia = c.step
		if antes=="training" and (tecnico.pedido==c.id or (entrenador.activo and entrenador.pedido==c.id and entrenador.pendiente>0)):
			c.time = minf(c.time,_training_time(c)-dt-0.01)
		super._update_client(c,dt)
		if antes=="amenity_walk" and c.stage=="amenity_use" and c.node.visible:
			gym_audio.cue("bebida" if c.amenity=="drink" else "snack")

func _start_clients():
	super._start_clients()
	admision.mostrar(self)

# Conservar la nota de cada visita junto al texto, incluso al repetir cliente.
func record_comment(id: String, line: String):
	var visita = sim.last_visit
	if visita.get("id","")==id and visita.get("review","")==line:
		line = "%d/100 · %s"%[visita.score,line]
	super.record_comment(id,line)

func _visit_reason(c: Dictionary, trained: bool, result: Dictionary) -> String:
	var texto = _evaluar_visita(c,trained,result)
	if c.get("sin_ayuda",false):
		result.score = maxi(0,int(result.score)-9)
		return "Pedí ayuda con la técnica y nadie llegó."
	return texto

func _evaluar_visita(c: Dictionary, trained: bool, result: Dictionary) -> String:
	var anterior = _opinion_servicios(c,trained,result)
	if c.get("id","") not in Planes.PLANES or not c.has("salas") or c.get("enfermo",false): return anterior
	var balance = Planes.evaluar(c,sim.limpieza.nivel())
	if not trained: balance.puntos = mini(0,balance.puntos)
	result.score = clampi(int(result.score)+balance.puntos,0,100)
	if c.falta!="":
		if c.abandonos_fila>0 and 2*c.skipped_steps>=c.routine.size():
			return "Hubo filas y faltó la "+Content.machine_name(c.objetivo)+"." if c.falta=="ausente" else "Hubo filas. "+balance.texto
		return balance.texto
	if not trained or c.skipped_steps>0 or c.waited>8 or result.condition<45: return anterior
	if balance.texto!="" and balance.puntos<0: return balance.texto
	if sim.offer.get("machine_kinds",1)<=2 and result.score<75 and (sim.today()+int(c.index))%3==2:
		return "Me gustaría combinar el cardio con ejercicios de fuerza." if _hay_cinta() and _machine_exists("bike") else "Me vendría bien más variedad de máquinas."
	if balance.texto!="" and result.score>=70 and sim.limpieza.nivel()>=90 and c.amenity_used and (sim.today()+int(c.index))%3==1:
		return balance.texto
	return anterior

func _opinion_servicios(c: Dictionary, trained: bool, result: Dictionary) -> String:
	if not trained or c.get("enfermo",false) or c.waited>8.0 or result.condition<45.0 or (sim.today()+int(c.index))%3!=0:
		return super._visit_reason(c,trained,result)
	var cabinas = 0
	for pieza in decorations:
		if pieza.kind=="bathroom" and not sin_paso.has(pieza.get("uid",-1)) and (int(pieza.get("level",0))==0 or has_stairs()): cabinas += 1
	var ajuste = 4
	var comentario = "Se agradece tener un baño limpio después de entrenar."
	if cabinas==0:
		ajuste = -3
		comentario = "Me hizo falta un baño en el gimnasio."
	elif sim.limpieza.nivel()<70:
		ajuste = -4
		comentario = "Al baño le hace falta una buena limpieza."
	elif visitas_presentes()>6*cabinas:
		ajuste = -1
		comentario = "Para tanta gente vendría bien otro baño."
	elif sim.limpieza.nivel()<sim.Limpieza.LIMPIO:
		return super._visit_reason(c,trained,result)
	result.score = clampi(int(result.score)+ajuste,0,100)
	return comentario

# Adaptar las referencias de la partida original cuando una pieza de serie
# se retira. La elección y el entrenamiento siguen usando el motor de visitas.
func _hay_cinta() -> bool:
	return estado_cinta>20 and not retirados.has("treadmill") and not sin_paso.has("treadmill")

func _amenity_item(kind: String) -> Dictionary:
	for p in decorations:
		if p.kind==kind and not sin_paso.has(p.uid): return p
	return {}

func _machines_of(kind: String) -> Array:
	var disponibles = super._machines_of(kind)
	return disponibles.filter(func(m): return _hay_cinta() if m.key=="treadmill" else not sin_paso.has(m.item.uid))

func _machine_exists(kind: String) -> bool:
	if kind in Content.MACHINE_KINDS and (not sin_paso.is_empty() or not _hay_cinta()): return not _machines_of(kind).is_empty()
	return super._machine_exists(kind)

func _reserve_machine(c: Dictionary) -> bool:
	if sin_paso.is_empty() and _hay_cinta(): return super._reserve_machine(c)
	var mejor = {}
	var valor = -INF
	for m in _machines_of(c.preference):
		if machine_users.get(m.key,"")!="": continue
		var puntos = m.stats.comfort*c.profile.comfort+m.stats.quality*c.profile.quality+m.condition*0.1
		if puntos>valor:
			mejor = m
			valor = puntos
	if mejor.is_empty(): return false
	c.machine_key = mejor.key
	c.machine_item = mejor.item
	machine_users[mejor.key] = c.id
	return true

func _item_in_use(item: Dictionary) -> bool:
	if item.kind in Content.MACHINE_KINDS and not machine_queues.get(_machine_key(item),[]).is_empty(): return true
	if item.kind in ["water","mirror","wall_mirror"]:
		for c in clients:
			if c.stage in ["approaching","activity"] and c.activity_face.distance_to(_item_position(item))<0.1: return true
	return super._item_in_use(item)

func _mirrors() -> Array:
	return super._mirrors().filter(func(p): return not sin_paso.has(p.get("uid",-1)) and (p.kind!="club_mirror" or not retirados.has("club_mirror")))

func _routine_options() -> Dictionary:
	var opciones = super._routine_options()
	opciones.treadmill = _machine_exists("treadmill")
	opciones.water = not retirados.has("water") or decorations.any(func(p): return p.kind=="water" and not sin_paso.has(p.uid))
	return opciones

func _activity_place(c: Dictionary, kind: String) -> Dictionary:
	if kind!="water": return super._activity_place(c,kind)
	var opciones = decorations.filter(func(p): return p.kind=="water")
	if not retirados.has("water"): opciones.append(_fixture_item("water"))
	var mejor = {"spot":FAR,"face":FAR}
	var cerca = INF
	for p in opciones:
		var acceso = _access_point(p,c.node.position)
		if acceso==FAR or acceso.distance_to(c.node.position)>=cerca: continue
		cerca = acceso.distance_to(c.node.position)
		mejor = {"spot":_free_spot_near(c,acceso,true),"face":_item_position(p)}
	return mejor

func _arrival_point(c: Dictionary) -> Vector3:
	if not retirados.has("reception"): return super._arrival_point(c)
	var mesa = _mostrador()
	if not mesa.is_empty():
		var acceso = _access_point(mesa,c.node.position)
		if acceso!=FAR: return acceso
	return _point(_cell(ENTRANCE)+Vector2i.UP)

func _mostrador() -> Dictionary:
	for p in decorations:
		if p.kind=="desk" and not sin_paso.has(p.uid) and (int(p.get("level",0))==0 or has_stairs()): return p
	return {}

func _ubicar_personal():
	if not retirados.has("reception") or not is_instance_valid(receptionist): return
	var mesa = _mostrador()
	receptionist.visible = not mesa.is_empty() and int(mesa.get("level",0))==active_floor and receptionist_stats().id!=""
	if not mesa.is_empty():
		receptionist.position = _item_position(mesa)+_turned_offset(RECEPTIONIST_OFFSET,int(mesa.turns))-Vector3.UP*0.06
		receptionist.rotation.y = mesa.turns*PI/2

func mostrar_recepcionista():
	super.mostrar_recepcionista()
	_ubicar_personal()

var borrador_mural := {}

func _anclaje(tipo,cell,giro):
	var limite = grid_size()-Vector2i.ONE
	var borde = [cell.x==0,cell.y==limite.y,cell.x==limite.x,cell.y==0]
	var fila = -1 if borde[giro] else (cell.y if giro%2 else cell.x)
	return Murales.montaje(self,tipo,cell,giro,active_floor,fila)

func apuntar_mural(pos):
	_mostrar_mural(Murales.apuntar(self,pos,selected_decor))

func _mostrar_mural(p):
	borrador_mural = p
	ghost_valid = false
	ghost.hide()
	if not p.is_empty():
		placement_turns = p.turns
		ghost_cell = Vector2i(p.x,p.y)
		ghost_valid = Murales.libre(self,p,moving_item_id,trasladando_inicial)
		Murales.orientar(self,ghost,p)
		ghost.visible = true
		var tinte = StandardMaterial3D.new()
		tinte.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tinte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tinte.albedo_color = Color(0.22,0.75,0.62,0.16) if ghost_valid else Color(0.95,0.25,0.22,0.60)
		for m in ghost.find_children("*","MeshInstance3D",true,false): m.material_overlay = tinte
	ui.refresh()

func _revisar_soportes():
	# Si se quita el soporte, conservar el artículo y su acabado.
	var retiradas = []
	for p in decorations:
		if p.get("fila",-1)>=0 and not Murales.soporte(self,p): retiradas.append(p)
	for p in retiradas:
		_guardar_lote(p.kind,"",1,100.0,"Del gimnasio",cosmetics.acabado(str(p.uid)))
		cosmetics.estilos.erase(str(p.uid))
		decorations.erase(p)
		decor_nodes[p.uid].hide()
		decor_nodes[p.uid].queue_free()
		decor_nodes.erase(p.uid)
	if not retiradas.is_empty() and is_instance_valid(ui): ui.toast("Objetos sin soporte guardados en el inventario.")

func instalar_reloj(p):
	_retirar("reloj")
	p.uid = next_item_id
	next_item_id += 1
	p.price = Content.price("reloj")
	decorations.append(p)
	_spawn_decoration(p)
	gym_audio.cue("madera")
	_save()

# La caminadora original no tiene uid. El resto se resuelve al confirmar,
# para no reparar otra máquina después de vender o mover una pieza.
func pieza_taller(id: int) -> Dictionary:
	if id==-1:
		if retirados.has("treadmill"): return {}
		return {"uid":-1,"kind":"treadmill","condition":estado_cinta,"level":0}
	var p = _item_by_id(id)
	return p if p.get("kind","") in Content.MACHINE_KINDS else {}

func coste_pieza(p: Dictionary) -> int:
	if p.is_empty() or p.get("condition",100)>=99: return 0
	return ceili((100.0-p.condition)*Content.base_taller(p.kind,p.get("model","kora"))*REPAIR_RATE)

func coste_reparacion(id: int) -> int:
	return coste_pieza(pieza_taller(id))

func reparar_individual(id: int, jugando: bool) -> bool:
	var p = pieza_taller(id)
	if p.is_empty() or p.get("condition",100)>20 or int(p.get("level",0))!=active_floor: return false
	var precio = 0 if jugando else coste_pieza(p)
	if coins<precio: return false
	coins -= precio
	if id==-1: estado_cinta = 100.0
	else: p.condition = 100.0
	_save()
	gym_audio.cue("reparar")
	ui.refresh()
	return true
