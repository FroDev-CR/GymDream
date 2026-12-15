extends RefCounted

# Reads and writes the local save file. Layout (styles, floor, fixtures and
# purchases) is validated here; rule state is delegated to the simulation.

const Content = preload("res://scripts/content.gd")
# 9: the lift became stairs the player places (fixtures.stairs). Older saves
# with a second floor get the stairs placed for them when the game opens.
# 10: memberships, the monthly fee and fame (sim keys members, billing and
# fame). The optional salon field is absent until this release.
const VERSION = 10
const STAIRS = "stairs"

static func encode(game) -> Dictionary:
	var data = {"version":VERSION,"saved_at":int(Time.get_unix_time_from_system()),"upper_floor":game.has_upper_floor,"expansion_stage":game.expansion_stage,"color":game.color_index,"finish":game.finish_index,"floor":game.floor_index,"floor_tiles":game.floor_tiles,"fixtures":game.fixture_state,"next_item_id":game.next_item_id,"rating":game.rating,"decorations":game.decorations,"tutorial":game.tutorial.to_dict(),"cosmetics":game.cosmetics.to_dict()}
	_encode_codex(game,data) # Codex: contenido del club.
	data.merge(game.sim.to_dict())
	return data

static func write(game) -> bool:
	var file = FileAccess.open(game.save_path,FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(encode(game)))
	return true

# The account copy also carries the comment history, which the local save
# keeps in a file of its own.
static func cloud_text(game) -> String:
	var data = encode(game)
	data["opiniones"] = game.comments
	return JSON.stringify(data)

# Turns an account copy into the local files read() and the comment history
# expect. Returns false when the text is not a save.
static func adopt(path: String, text: String) -> bool:
	var data = JSON.parse_string(text)
	if not data is Dictionary: return false
	var history = data.get("opiniones",[])
	data.erase("opiniones")
	var file = FileAccess.open(path,FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(data))
	file.close()
	var logbook = ConfigFile.new()
	logbook.set_value("opiniones","historial",history if history is Array else [])
	logbook.save(path+".opiniones")
	return true

static func read(game) -> bool:
	if not FileAccess.file_exists(game.save_path): return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	if not data is Dictionary: return false
	game.color_index = clampi(int(data.get("color",0)),0,2)
	game.finish_index = clampi(int(data.get("finish",0)),0,1)
	game.floor_index = clampi(int(data.get("floor",0)),0,1)
	_read_codex(game,data,true) # Codex: límites de ambas plantas antes de validar muebles y pisos.
	game.has_upper_floor = data.get("upper_floor",false)==true
	game.stairs_need_spot = game.has_upper_floor and int(data.get("version",0))<9
	_read_floor(game,data.get("floor_tiles",{}))
	_read_fixtures(game,data.get("fixtures",{}))
	game.sim.from_dict(data)
	game.rating = str(data.get("rating","Tus clientes siguen visitando el gimnasio." if game.sim.visits>0 else game.rating))
	_read_decorations(game,data.get("decorations",[]))
	game.tutorial.from_dict(data.get("tutorial",null),game.sim.visits>0)
	game.cosmetics.from_dict(data.get("cosmetics",null))
	game.next_item_id = maxi(game.next_item_id,int(data.get("next_item_id",game.next_item_id)))
	_read_codex(game,data) # Codex: valores de partidas anteriores.
	return true

static func _read_floor(game, saved):
	if not saved is Dictionary: return
	for key in saved:
		var parts = str(key).split(":")
		var prefix = ""
		if parts.size()==3 and parts[0]=="1" and game.has_upper_floor:
			prefix = "1:"
			parts.remove_at(0)
		if parts.size()!=2 or not parts[0].is_valid_int() or not parts[1].is_valid_int(): continue
		var tile = Vector2i(int(parts[0]),int(parts[1]))
		if not game._base_blocked(tile): game.floor_tiles[prefix+str(tile.x)+":"+str(tile.y)] = clampi(int(saved[key]),0,2)

static func _read_fixtures(game, saved):
	if not saved is Dictionary: return
	for id in Content.FIXTURES:
		if not saved.get(id,{}) is Dictionary: continue
		var state = saved.get(id,{})
		if not state.has("x") or not state.has("y"): continue
		var proposed = {"x":int(state.x),"y":int(state.y),"turns":posmod(int(state.get("turns",0)),4)}
		var valid = true
		for cell in game._fixture_cells(id,proposed):
			if game._base_blocked(cell): valid = false
		if valid: game.fixture_state[id] = proposed
	var stairs = saved.get(STAIRS,null)
	if not game.has_upper_floor or not stairs is Dictionary or not stairs.has("x") or not stairs.has("y"): return
	var placed = {"x":int(stairs.x),"y":int(stairs.y),"turns":posmod(int(stairs.get("turns",0)),4)}
	if not game._fixture_cells(STAIRS,placed).any(game._base_blocked): game.fixture_state[STAIRS] = placed
	else: game.stairs_need_spot = true

static func _read_decorations(game, items):
	if not items is Array: return
	var floors = [{},{}]
	var seen_ids = {}
	for id in Content.FIXTURES:
		for used in game._fixture_cells(id): floors[0][used] = true
	# The flight stands downstairs and leaves a stairwell upstairs.
	for used in game._fixture_cells(STAIRS):
		floors[0][used] = true
		floors[1][used] = true
	for item in items:
		if not item is Dictionary: continue
		if not Content.FURNITURE.has(item.get("kind","")): continue
		var level = int(item.get("level",0))
		if level<0 or level>int(game.has_upper_floor): continue
		var occupied: Dictionary = floors[level]
		var x = int(item.get("x",-1))
		var y = int(item.get("y",-1))
		var turns = posmod(int(item.get("turns",0)),4)
		var cells = Content.footprint(str(item.kind),Vector2i(x,y),turns)
		if not _footprint_free(game,cells,occupied): continue
		for used in cells: occupied[used] = true
		var uid = maxi(1,int(item.get("uid",game.next_item_id)))
		if seen_ids.has(uid): uid = game.next_item_id
		seen_ids[uid] = true
		game.next_item_id = maxi(game.next_item_id,uid+1)
		var clean = {"uid":uid,"kind":item.kind,"x":x,"y":y,"turns":turns,"price":Content.price(str(item.kind),str(item.get("model","kora")))}
		if level==1: clean.level = 1
		if item.kind=="bike": clean.model = Content.bike(str(item.get("model","kora"))).id
		if item.kind in Content.MACHINE_KINDS:
			clean.condition = clampf(float(item.get("condition",100.0)),0.0,100.0)
		game.decorations.append(clean)

# A saved footprint is usable only if every cell is inside the grid, on open
# floor, and not already taken by a fixture or an earlier item.
static func _footprint_free(game, cells: Array[Vector2i], occupied: Dictionary) -> bool:
	if cells.is_empty(): return false
	for cell in cells:
		if game._base_blocked(cell) or occupied.has(cell): return false
	return true

# Codex: persistencia de la interfaz y el contenido.
static func _encode_codex(game,data):
	data.murales = game.decorations.filter(func(p): return p.has("fila"))
	data.decorations = game.decorations.filter(func(p): return not p.has("fila"))
	data.retirados = game.retirados.keys()
	data.staff = game.plantilla.duplicate()
	data.on_duty = game.de_turno
	data.payroll_day = game.ultimo_dia_sueldo
	data.payroll_due = game.sueldo_pendiente
	data.exterior = game.frente.duplicate()
	data.paseo = game.pos_paseo.duplicate(true)
	data.gamas = {}
	for pieza in game.decorations:
		if Content.gama(pieza.kind,pieza.get("model",""))>0: data.gamas[str(pieza.uid)] = pieza.model
	data.map_id = game.map_id
	data.reloj = game.reloj.guardar()
	data.admision = game.admision.guardar()
	data.instructor = game.tecnico.guardar()
	data.entrenador = game.entrenador.guardar()
	data.estado_cinta = game.estado_cinta
	data.salon = game.salon.guardar()
	data.etapas_fondo = game.etapas_fondo
	data.parqueo = game.puestos # Codex: capacidad comprada.
	data.view_turns = game.view_turns
	data.gym_name = game.gym_name
	data.name_pending = game.nombre_pendiente
	data.upper_finish = game.acabado_alto
	data.inventory = game.inventory.duplicate(true)

static func _read_codex(game,data,solo_limites := false):
	if solo_limites:
		game.retirados.clear()
		if data.get("retirados") is Array:
			for id in data.retirados:
				if game.REPUESTOS.has(id): game.retirados[id] = true
		game.expansion_stage = clampi(int(data.get("expansion_stage",0)),0,game.COSTES_OBRA.size())
		var fondo = data.get("etapas_fondo",0)
		game.etapas_fondo = clampi(int(fondo),0,game.COSTES_OBRA.size()) if fondo is int or fondo is float else 0
		return
	game.entrenador.leer(game,data.get("entrenador",{}))
	var cinta = data.get("estado_cinta",100)
	game.estado_cinta = clampf(float(cinta),0,100) if cinta is float or cinta is int else 100.0
	game.salon.leer(game,data.get("salon",{}))
	game.cargar_personal(data)
	game.Frente.leer(game,data)
	var gamas = data.get("gamas",{})
	if gamas is Dictionary:
		for pieza in game.decorations:
			var modelo = gamas.get(str(pieza.uid),"")
			if modelo is String and Content.gama(pieza.kind,modelo)>0:
				pieza.model = modelo
				pieza.price = Content.price(pieza.kind,modelo)
	for p in game.decorations:
		if p.kind=="wall_mirror":
			p.merge(game.Murales.montaje(game,p.kind,Vector2i(p.x,p.y),p.turns,int(p.get("level",0))))
	game.reloj.leer(data)
	game.Murales.leer(game,data)
	var capacidad = data.get("parqueo",0)
	# JSON devuelve números de punto flotante. No truncar valores fraccionarios.
	game.puestos = int(capacidad) if (capacidad is int or capacidad is float) and (capacidad==4 or capacidad==8) else 0
	var mapa = str(data.get("map_id","ciudad"))
	game.map_id = mapa if game.Mapas.DATOS.has(mapa) else "ciudad"
	game.view_turns = posmod(int(data.get("view_turns",0)),4)
	game.gym_name = game.nombre_valido(str(data.get("gym_name","GymDream")))
	game.nombre_pendiente = data.get("name_pending",false)==true
	game.acabado_alto = clampi(int(data.get("upper_finish",game.floor_index)),0,1)
	if not data.has("upper_finish") and game.has_upper_floor:
		for slot in ["wall","floor"]:
			if game.cosmetics.equipped.has(slot): game.cosmetics.equip(game.cosmetics.equipped[slot],1)
	game.admision.leer(game.sim,data.get("admision",{}))
	game.cargar_inventario(data.get("inventory",[]))
