extends Node3D

# Base layer of the scene script: shared state, constants and small grid
# helpers. main.gd is split into stacked layers so that each part of the
# game lives in its own file:
#   gym_state -> gym_world -> gym_storey -> gym_progress -> gym_clients
#   -> gym_build -> main
# Every layer can use what the layers below it declare. The few calls that
# go upward are declared here as hooks and implemented by the layer named.

const Art = preload("res://scripts/art.gd")
const Upper = preload("res://scripts/upper_storey.gd")
const Room = preload("res://scripts/room.gd")
const Floors = preload("res://scripts/floors.gd")
const Fx = preload("res://scripts/fx.gd")
const Backdrop = preload("res://scripts/backdrop.gd")
const Visitor = preload("res://scripts/visitor.gd")
const UI = preload("res://scripts/ui.gd")
const Content = preload("res://scripts/content.gd")
const Simulation = preload("res://scripts/simulation.gd")
const SaveFile = preload("res://scripts/save.gd")
const Goals = preload("res://scripts/goals.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const Cosmetics = preload("res://scripts/cosmetics.gd")
const Session = preload("res://scripts/session.gd")
const CloudSave = preload("res://scripts/cloud_save.gd")
const StartScreen = preload("res://scripts/start_screen.gd")
const StrengthArt = preload("res://scripts/strength_art.gd")
const StrengthMoves = preload("res://scripts/strength_moves.gd")
const CardioMoves = preload("res://scripts/cardio_moves.gd")
const Subida = preload("res://scripts/subida.gd")
const Celebration = preload("res://scripts/celebration.gd")
# Codex: los equipos nuevos reutilizan reservas, desgaste y acceso de fuerza.
const STRENGTH_KINDS = ["dumbbells","press","jalon","polea","pectoral","triceps","peso_muerto","sumo","rumano","sentadilla","extension","femoral","prensa","inclinado","plano","militar"]
# Client stages spent standing or walking on the floor (not on a machine);
# placement must leave these clients a way out.
const ON_FOOT_STAGES = ["arriving","checkin","waiting","approaching","activity","amenity_walk","amenity_use","mareo","leaving"]
const WALL_COLOR = Color("e9d5b6")
const SIGN_COLOR = Color("496458")
const UNIFORM_COLOR = Color("518f80")
const COLORS = [Color("388c86"),Color("d78067"),Color("7184b1")]
const COLOR_NAMES = ["Salvia", "Terracota", "Lavanda"]
const SAVE_PATH = "user://gym-lab-v1.json"
const REPAIR_RATE = 0.005
const SELL_REFUND_RATE = 0.5
const SELLABLE_KINDS = ["bike","rower","drink","snack"]+STRENGTH_KINDS
var save_path = SAVE_PATH
var comments: Array = []
var cloud = CloudSave.new()
var start_screen = null
var restarting = false
var cloud_day = -1
const COMMENT_LIMIT = 30

# Opinions belong to the day they were said: a new day starts empty.
func record_comment(id: String, line: String):
	var entry = {"name":"Recepción" if id=="vale" else str(Content.person(id).name),"line":line,"date":Content.clock(day_clock),"day":sim.today()}
	comments = opiniones_de_hoy()
	if not comments.is_empty() and comments.front()==entry: return
	comments.push_front(entry)
	if comments.size()>COMMENT_LIMIT: comments.pop_back()
	var logbook = ConfigFile.new()
	logbook.set_value("opiniones","historial",comments)
	logbook.save(save_path+".opiniones")
func opiniones_de_hoy() -> Array:
	return comments.filter(func(entry): return int(entry.get("day",-1))==sim.today())
func _load_comments():
	var logbook = ConfigFile.new()
	if not FileAccess.file_exists(save_path+".opiniones") or logbook.load(save_path+".opiniones")!=OK: return
	var entries = logbook.get_value("opiniones","historial",[])
	if not entries is Array: return
	for e in entries.slice(0,COMMENT_LIMIT):
		if e is Dictionary and e.get("name") is String and e.get("line") is String and e.get("date") is String and int(e.get("day",-1))==sim.today(): comments.append(e)
# Average satisfaction of each client's latest visit; before any visit, the
# starting mood of the clients available at this level. Display only.
func client_happiness() -> Dictionary:
	var total = 0.0
	var count = 0
	for entry in customer_progress.values():
		if int(entry.get("last_score",-1))<0: continue
		total += float(entry.last_score)
		count += 1
	if count>0: return {"value":roundi(total/count),"from_visits":true}
	for profile in Content.people_for_level(sim.level):
		total += float(profile.mood)
		count += 1
	return {"value":roundi(total/maxf(1.0,count)),"from_visits":false}
# Rule state lives in the simulation; these properties keep the scene and UI
# reading it as before.
var gym_audio = preload("res://scripts/gym_audio.gd").new()
var sim = Simulation.new()
var tutorial = Tutorial.new()
var cosmetics = Cosmetics.new()
var wall_material: StandardMaterial3D
var sun: DirectionalLight3D
var backdrop: Control
var wall_clock: Label3D
var sign_label: Label3D
var coins:
	get: return sim.coins
	set(value): sim.coins = value
var visits:
	get: return sim.visits
	set(value): sim.visits = value
var reputation:
	get: return sim.reputation
	set(value): sim.reputation = value
var reviews_count:
	get: return sim.reviews_count
	set(value): sim.reviews_count = value
var customer_progress:
	get: return sim.customer_progress
	set(value): sim.customer_progress = value
var last_visit:
	get: return sim.last_visit
	set(value): sim.last_visit = value
var week_day:
	get: return sim.week_day
	set(value): sim.week_day = value
var week_number:
	get: return sim.week_number
	set(value): sim.week_number = value
var day_clock:
	get: return sim.day_clock
	set(value): sim.day_clock = value
var next_appointment:
	get: return sim.next_appointment
	set(value): sim.next_appointment = value
var pending_appointments:
	get: return sim.pending_appointments
	set(value): sim.pending_appointments = value

var camera: Camera3D
var world: Node3D
var decor_root: Node3D
var visitor: Node3D
var athlete: Node3D
var receptionist: Node3D
var upholstery: StandardMaterial3D
var bench_frame: StandardMaterial3D
var ui: CanvasLayer
var ghost: Node3D
var color_index = 0
var finish_index = 0
var floor_index = 0
var floor_tiles: Dictionary = {}
var floor_paint = -1
var decorations: Array = []
var next_item_id = 1
var decor_nodes: Dictionary = {}
var build_mode = false
var build_was_paused = false
var auto_end_build = false
var selected_item_id = -1
var selected_fixture = ""
var selected_floor = false
var moving_item_id = -1
var moving_fixture = ""
var fixture_state: Dictionary = {}
var fixture_nodes: Dictionary = {}
var placement_turns = 0
var clients: Array = []
var machine_users: Dictionary = {}
var bike_position = Vector3.ZERO
var customer_nodes: Dictionary = {}
var selected_decor = ""
var selected_model = "kora"
var ghost_cell = Vector2i.ZERO
var ghost_valid = false
var paused = false
var speed = 1.0
const SPEEDS = [1.0,2.0,3.0]
# While nobody is in the club the clock runs this many times faster, so the
# hours between appointments do not drag. Rules and schedules are unchanged.
const IDLE_RUSH = 4.0
var idle_rush = IDLE_RUSH
var rush_explained = false
# At normal speed one real second advances one displayed minute.
var calendar_rate = 0.1
var elapsed = 0.0
var stage = "arriving"
var stage_time = 0.0
var route: Array = []
var route_index = 0
var rating = "Todo listo para recibir a tu primer cliente."
var astar = AStarGrid2D.new()
const BASE_GRID = Vector2i(16,12)
const COLUMNS_PER_EXPANSION = 4
const EXPANSION_COST = [450,850]
var expansion_stage = 0
var tecnico = preload("res://scripts/instructor.gd").new()
var entrenador = preload("res://scripts/entrenador.gd").new()
var estado_cinta := 100.0
var salon = preload("res://scripts/salon.gd").new()
var has_upper_floor = false
var active_floor = 0
var upper_grid = AStarGrid2D.new()
var upper_deck: Node3D

func floor_of(position: Vector3) -> int:
	return 1 if has_upper_floor and position.y>Upper.HEIGHT*0.5 else 0
func floor_offset(level: int) -> Vector3:
	return Vector3.UP * (Upper.HEIGHT*level)
func navigation(level: int) -> AStarGrid2D:
	return upper_grid if level==1 else astar
var room_shell: Node3D
var floor_materials: Array = []
# Set by older saves: their upper floor had a lift, so the stairs are placed
# for the player when the game opens.
var stairs_need_spot = false
const ENTRANCE = Vector3(0.25,0,2.25)

func grid_size() -> Vector2i:
	return BASE_GRID + Vector2i(COLUMNS_PER_EXPANSION * expansion_stage,0)
var floor_tile_root: Node3D
var floor_tile_nodes: Dictionary = {}
var floor_tile_materials: Dictionary = {}
var floor_grid_root: Node3D
var floor_grid_material: StandardMaterial3D
var selection_tiles: Node3D
var footprint_preview: Node3D
var wood_texture: ImageTexture
var stone_texture: ImageTexture
var belt: MeshInstance3D
var belt_mat: StandardMaterial3D
var belt_phase = 0.0
var ui_timer = 0.0
var save_notice = ""
var view_home = Vector3(11,9.43,11)
var camera_return_position = Vector3.ZERO
var camera_return_size = 10.0
var inspected_person = ""
var drag_start = Vector2.ZERO
var drag_last = Vector2.ZERO
var dragging_view = false
var pointer_down = false
var paint_stroke = false
var drag_target = {}
var dragging_object = false
var grab_offset = Vector2i.ZERO
var touches: Dictionary = {}
var pinch_distance = 0.0
# Belt surface of the imported treadmill and where a runner's feet land on it.
const TREADMILL_BELT = Vector3(0,0.2,0.02)
const TREADMILL_RUNNER = Vector3(0,0.21,0.14)
# The desk fills the front of its 2 × 1 m footprint; Vale stands behind it,
# inside the footprint, so the public side stays free for arriving clients.
const RECEPTIONIST_OFFSET = Vector3(0,0.05,-0.3)
func _fixture_data(id: String) -> Dictionary:
	if not fixture_state.has(id):
		var anchor = _fixture_home_anchor(id)
		fixture_state[id] = {"x":anchor.x,"y":anchor.y,"turns":0}
	return fixture_state[id]
func _fixture_home_anchor(id: String) -> Vector2i:
	var spec = Content.construction_spec(id)
	return spec.get("anchor",_cell(spec.center))
func _fixture_cells(id: String, state: Dictionary = {}) -> Array[Vector2i]:
	if id in ["club_mirror",Upper.STAIRS] and state.is_empty() and not fixture_state.has(id): return []
	if state.is_empty(): state = _fixture_data(id)
	return Content.footprint(id,Vector2i(int(state.x),int(state.y)),int(state.turns))
# Fixtures are drawn centred on their footprint, so the visible object and
# the cells that block walking always coincide.
func _fixture_position(id: String, state: Dictionary = {}) -> Vector3:
	if state.is_empty(): state = _fixture_data(id)
	var center = _footprint_center(id,Vector2i(int(state.x),int(state.y)),int(state.turns))
	return Vector3(center.x,0,center.z)
func _fixture_home_center(id: String) -> Vector3:
	var center = _footprint_center(id,_fixture_home_anchor(id),0)
	return Vector3(center.x,0,center.z)
func _cell(pos: Vector3) -> Vector2i:
	return Vector2i(roundi((pos.x+3.75)*2),roundi((pos.z+2.75)*2))
func _point(cell: Vector2i) -> Vector3:
	return Vector3(cell.x*0.5-3.75,0.06,cell.y*0.5-2.75)
func _footprint_center(kind: String, anchor: Vector2i, turns: int) -> Vector3:
	var cells = Content.footprint(kind,anchor,turns)
	var low = cells[0]
	var high = cells[0]
	for cell in cells:
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
	return (_point(low)+_point(high))*0.5
func _base_blocked(cell: Vector2i) -> bool:
	return not Rect2i(Vector2i.ZERO,grid_size()).has_point(cell)
func _construction_reserved(cell: Vector2i) -> bool:
	# Keep a short public aisle clear from the entrance into the gym.
	return cell.x in [8,9] and cell.y in [10,11]
func _item_cells(item: Dictionary) -> Array[Vector2i]:
	return Content.footprint(str(item.kind),Vector2i(int(item.x),int(item.y)),int(item.get("turns",0)))
func _item_by_id(id: int) -> Dictionary:
	for item in decorations:
		if int(item.get("uid",-1))==id: return item
	return {}
# Climbing speed along the flight, in metres per second of floor distance.
const CLIMB_SPEED = 0.55
func _item_position(item: Dictionary) -> Vector3:
	return _footprint_center(str(item.kind),Vector2i(int(item.x),int(item.y)),int(item.get("turns",0)))+floor_offset(int(item.get("level",0)))
func _machine_key(item: Dictionary) -> String:
	return str(item.kind)+":"+str(item.uid)
func _machine_stats(item: Dictionary) -> Dictionary:
	return Content.machine_stats(str(item.kind),str(item.get("model","kora")))
func _turned_offset(offset: Vector3, turns: int) -> Vector3:
	return offset.rotated(Vector3.UP,float(turns)*PI/2.0)
# Local side a client uses: +z for machines and the desk, +x for vending
# machines, whose glass front runs along the footprint's long side.
const USER_SIDE = {"drink":Vector3.RIGHT,"snack":Vector3.RIGHT}

# Grid direction of an object's user side after `turns`.
func _front_direction(turns: int, kind: String = "") -> Vector2i:
	var front = USER_SIDE.get(kind,Vector3.BACK).rotated(Vector3.UP,float(turns)*PI/2.0)
	return Vector2i(roundi(front.x),roundi(front.z))
# Cells beside the footprint; ones on the user side win unless none of
# them can be reached.
const SIDE_ACCESS_PENALTY = 500.0
const MAT_PRICE = 5
const REMOVE_TILE = 3
const MOVE_TILE = 4
var mat_source = Vector2i(-1,-1)
var brush_materials: Dictionary = {}
func _floor_key(cell: Vector2i) -> String:
	return ("1:" if active_floor==1 else "")+str(cell.x)+":"+str(cell.y)
const STAIRS_BUSY = "Esperá a que nadie esté arriba ni en las escaleras."
func _default_camera_size() -> float:
	var viewport_size = get_viewport().get_visible_rect().size
	return maxf(11.2,13.0*viewport_size.y/maxf(1.0,viewport_size.x)) + expansion_stage*1.2
func _person_node(id: String) -> Node3D:
	return customer_nodes.get(id,receptionist)
func _save():
	if not SaveFile.write(self) and is_instance_valid(ui): ui.toast("No se pudo guardar en este navegador.")
	if cloud.enabled: cloud.stage(SaveFile.cloud_text(self))

# --- Hooks implemented by upper layers ---

# Implemented in gym_build.gd.
func _apply_floor():
	pass

# Implemented in gym_build.gd.
func _begin_placement(kind: String, model_id: String, turns: int, move_id: int, fixture_id: String = ""):
	pass

# Implemented in gym_build.gd.
func _cancel_placement():
	pass

# Implemented in gym_storey.gd.
func _clear_stairwell_tiles():
	pass

# Implemented in gym_build.gd.
func _placement_allowed(cell: Vector2i, kind: String = "", turns: int = -1, ignore_id: int = -2, ignore_fixture: String = "") -> bool:
	return false

# Implemented in gym_storey.gd.
func _rebuild_upper_deck():
	pass

# Implemented in gym_build.gd.
func _update_grid_style():
	pass

# Implemented in main.gd.
func close_inspection():
	pass

# Implemented in main.gd.
func reset_view():
	pass

# Implemented in gym_build.gd.
func toggle_build_mode():
	pass

# --- Contracts between the game logic and the interface (docs/plan-v2.md) ---

# Emitted by the logic side; the interface listens and never mutates rule
# state directly.
signal client_arrived(id: String)
signal client_left(id: String, score: int)
signal membership_charged(id: String, amount: int)
signal fame_changed(value: float)
signal campaign_changed(id: String, active: bool)
signal reward_granted(reward: Dictionary)

# Single door for every prize (goals, campaigns, influencers, events).
# reward = {"type":"coins","amount":n}
#        | {"type":"item","kind":k,"model":m,"count":n}
#        | {"type":"cosmetic","id":c}
# Coins and cosmetics are applied here; items go to _store_item, which the
# inventory (gym_build.gd) implements.
func grant_reward(reward: Dictionary, source: String = "") -> bool:
	var granted = false
	match str(reward.get("type","")):
		"coins":
			coins += maxi(0,int(reward.get("amount",0)))
			granted = true
		"cosmetic":
			granted = cosmetics.grant(str(reward.get("id",""))) if cosmetics.has_method("grant") else false
		"item":
			granted = _store_item(str(reward.get("kind","")),str(reward.get("model","kora")),maxi(1,int(reward.get("count",1))),source)
	if granted: reward_granted.emit(reward)
	return granted

# Implemented in gym_build.gd by the inventory. Returns true when stored.
func _store_item(_kind: String, _model_id: String, _count: int, _source: String) -> bool:
	return false

# Stats of the receptionist on duty, 0..100 each. Implemented in
# gym_build.gd once receptionists can be hired; Vale is the default.
func receptionist_stats() -> Dictionary:
	return {"id":"vale","speed":50,"charm":50,"sales":50}

# Exterior items that face the street, implemented in gym_build.gd by the
# exterior shop. Each entry: {"kind":k,"street_appeal":0..10,"music":bool}.
func exterior_items() -> Array:
	return []

# The map the club stands on (docs/plan-v2.md, 6.8), implemented in
# gym_world.gd by the maps. "foot_traffic" (0..2, 1 = average street) scales
# how many passers-by and prospects come; "name" is shown to the player.
func map_traits() -> Dictionary:
	return {"id":"ciudad","name":"Ciudad","foot_traffic":1.0}

# Walking lines outside the club for passers-by (docs/plan-v2.md, 6.8),
# implemented in gym_world.gd per map. Each entry is an Array of Vector3
# points at floor height, from one edge of the diorama to the other; one
# point of each line should be the club entrance's sidewalk.
func street_paths() -> Array:
	return [[Vector3(-9,0,4.2),Vector3(0.5,0,4.2),Vector3(12,0,4.2)]]

# Puestos del parqueo construido, 0 sin parqueo (docs/plan-v2.md, 6.9). Lo
# implementa Codex en gym_world.gd; la lógica suma visitantes y satisfacción.
func parqueo_puestos() -> int:
	return 0

# Codex: muebles en depósito y lote elegido durante una colocación.
var inventory: Array = []
var inventory_index := -1

# Codex: identidad del gimnasio.
var gym_name := "GymDream"
var nombre_pendiente := true
