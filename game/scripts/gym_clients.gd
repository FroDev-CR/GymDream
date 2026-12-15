extends "res://scripts/gym_progress.gd"

# Clients: calendar, routes, machine reservation, workouts and visits.
# A client with a routine (docs/plan-v2.md, 3) checks in at reception, then
# goes through 3 to 6 steps: machines, chosen and queued for, and
# activities (mirror, stretching, water). Appointments without a routine
# keep the original single-machine visit.

const Routine = preload("res://scripts/routine.gd")
const Mood = preload("res://scripts/mood.gd")
const MachineChoice = preload("res://scripts/machine_choice.gd")
const Schedule = preload("res://scripts/schedule.gd")
const StreetLife = preload("res://scripts/street_life.gd")
const Gestures = preload("res://scripts/gestures.gd")
# Steady walking speed in m/s, before each personality's own pace.
const WALK_SPEED = 1.05
# Vain clients (vanity at least this) glance at a mirror this close, in
# cells, once per visit between steps.
const GLANCE_VANITY = 0.8
const GLANCE_CELLS = 4.0
const GLANCE_TIME = 2.0
# Mirror quality of the club's starting mirror (furniture declares its own).
const CLUB_MIRROR_QUALITY = 4.0
# Two chatty clients this close, in metres, talk while they wait.
const CHAT_DISTANCE = 1.6
const CHATTY = ["Sociable","Curiosa","Coqueta"]
# Seconds at reception, for an average receptionist.
const CHECKIN_TIME = 2.5
# Seconds a client expects each person ahead in a queue to take.
const STEP_ESTIMATE = 10.0
# Stats of the starting treadmill, which has no model.
const TREADMILL_STATS = {"comfort":68.0,"quality":65.0,"condition":85.0}
const NO_CELL = Vector2i(-1,-1)
const FAR = Vector3(100,0,100)
const DIRECTIONS = [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const SPOT_SEARCH_LIMIT = 200

# Client ids waiting for each machine key, first in line first.
var machine_queues: Dictionary = {}
# Passers-by on the sidewalk (street_life.gd), created on first use.
var street: StreetLife

func _update_street(dt: float):
	if street==null: street = StreetLife.new(self,self)
	street.update(dt)

func clear_street():
	if street!=null: street.clear()

func _start_clients():
	clients.clear()
	machine_users = {"treadmill":""}
	machine_queues = {}
	for profile in Content.PEOPLE:
		var progress = customer_progress.get(profile.id,{})
		clients.append({"id":profile.id,"node":customer_nodes[profile.id],"profile":profile,"index":clients.size(),"stage":"offsite","time":0.0,"waited":0.0,"preference":"","amenity":"","amenity_used":false,"route":[],"route_index":0,"route_start":Vector3.ZERO,"machine_key":"","machine_item":{},"mood":int(progress.get("mood",profile.mood)),"mood_today":float(progress.get("mood",profile.mood)),"routine":[],"step":0,"done_steps":0,"skipped_steps":0,"step_stats":[],"mirror_used":false,"annoyance":0.0,"complained":false,"queue_key":"","queue_item":{},"spot_cell":NO_CELL,"activity_spot":FAR,"activity_face":FAR,"speed":1.0,"loyalty":int(progress.get("loyalty",50)),"last_score":int(progress.get("last_score",-1))})
		customer_nodes[profile.id].visible = false
	sim.skip_past_appointments()
	stage = "offsite"
	stage_time = 0.0
	route = []
func _client(id: String) -> Dictionary:
	for c in clients:
		if c.id==id: return c
	return {}
const Transito = preload("res://scripts/transito.gd")

func _begin_client(c: Dictionary, appointment: Dictionary):
	var node: Node3D = c.node
	node.visible = active_floor==0
	node.position = Transito.entrada(self,node,Vector3(0.25 if int(c.index)%2==0 else 0.75,0.06,2.25))
	node.rotation.y = 0.0
	c.stage = "arriving"
	c.time = 0.0
	c.waited = 0.0
	c.preference = sim.preferred_machine(c.id,str(appointment.machine),usable_equipment())
	# Each free-weight client has a usual pair of dumbbells.
	c.pair = StrengthArt.PICKABLE[absi(hash(c.id))%StrengthArt.PICKABLE.size()]
	c.amenity = appointment.amenity
	c.amenity_used = false
	c.machine_key = ""
	c.machine_item = {}
	_prepare_routine(c,appointment)
	_route_client(c,_arrival_point(c))
	client_arrived.emit(str(c.id))
func _arrival_point(c: Dictionary) -> Vector3:
	var reception = {"kind":"reception","x":_fixture_data("reception").x,"y":_fixture_data("reception").y,"turns":_fixture_data("reception").turns}
	return _access_point(reception,c.node.position)
func _advance_calendar(dt: float):
	sim.offer = membership_offer()
	var result = sim.advance_calendar(dt,func(id): return _client(id).get("stage","")=="offsite")
	for entry in result.start: _begin_client(_client(entry.id),entry)
	if result.changed: _save()
func _route_client(c: Dictionary, target: Vector3) -> bool:
	var position: Vector3 = c.node.position
	var start = floor_of(position)
	var end = floor_of(target)
	var to = _cell(target)
	var points: Array = []
	if _on_stairs(position):
		# Already on the flight: finish it toward the floor of the target.
		var geometry = _stairs_geometry()
		points.append(geometry.high if end==1 else geometry.low)
		var onward = _path_on_floor(end,_landing(end),to)
		if onward.is_empty(): return false
		points.append_array(onward)
	elif start==end:
		points = _path_on_floor(start,_cell(position),to)
	else:
		# Walk to the landing, climb or descend the stairs, then walk on.
		if not has_stairs(): return false
		var geometry = _stairs_geometry()
		points = _path_on_floor(start,_cell(position),_landing(start))
		if points.is_empty(): return false
		points.append(geometry.low if start==0 else geometry.high)
		points.append(geometry.high if start==0 else geometry.low)
		var onward = _path_on_floor(end,_landing(end),to)
		if onward.is_empty(): return false
		points.append_array(onward)
	Transito.cancelar(c)
	c.desvio = 0
	if c.stage in ["entrenador","instructor"]: points = Transito.acortar(self,position,points)
	c.route = points
	c.route_index = 0
	c.route_start = position
	return not points.is_empty()
func _path_on_floor(level: int, from: Vector2i, to: Vector2i) -> Array:
	var grid = navigation(level)
	var points = []
	if grid.is_in_boundsv(from) and grid.is_in_boundsv(to):
		for cell in grid.get_id_path(from,to): points.append(_point(cell)+floor_offset(level))
	return points
func _walk_route(c: Dictionary, dt: float) -> bool:
	var node: Node3D = c.node
	if Transito.turno(self,c,dt): return false
	if c.get("vigilar",Vector3.INF).distance_squared_to(node.position)>0.12:
		c.vigilar = node.position
		c.bloqueo = 0.0
	elif c.route_index<c.route.size():
		c.bloqueo = c.get("bloqueo",0.0)+dt
		if c.bloqueo>1.15:
			c.bloqueo = 0
			Transito.despejar(self,c)
	if c.route_index >= c.route.size(): return true
	var target: Vector3 = c.route[c.route_index]
	var start: Vector3 = c.route[c.route_index-1] if c.route_index>0 else c.get("route_start",node.position)
	if absf(target.y-start.y)>1.0 and has_stairs(): _climb(c,start,target,dt)
	else:
		var antes = node.position
		var direction = target-node.position
		if direction.length()<0.06: c.route_index += 1
		else:
			var pace = 1.0
			if Vector2(direction.x,direction.z).length()>0.01:
				var yaw = atan2(direction.x,direction.z)
				node.rotation.y = lerp_angle(node.rotation.y,yaw,minf(1.0,dt*9.0))
				# Turning around comes before walking away, never backwards.
				pace = clampf(cos(node.rotation.y-yaw)*2.0,0.0,1.0)
			node.position = Transito.paso(self,c,target,dt*pace*WALK_SPEED*float(c.get("speed",1.0)))
		if antes.is_equal_approx(node.position): node.animate(dt,"idle")
		else: node.animate(dt,"walk",node.stride_rate(WALK_SPEED*float(c.get("speed",1.0))))
	node.visible = floor_of(node.position)==active_floor or (active_floor!=2 and _on_stairs(node.position))
	return c.route_index>=c.route.size()

# One frame on the stairs: the client moves along the flight and their
# height follows the treads, one step at a time.
func _climb(c: Dictionary, start: Vector3, target: Vector3, dt: float):
	var node: Node3D = c.node
	var geometry = _stairs_geometry()
	var heading = Vector2(target.x-start.x,target.z-start.z)
	if heading.length()>0.01: node.rotation.y = lerp_angle(node.rotation.y,atan2(heading.x,heading.y),minf(1.0,dt*9.0))
	var remaining = Vector2(target.x-node.position.x,target.z-node.position.z)
	var stride = CLIMB_SPEED*dt
	var flat = Vector2(node.position.x,node.position.z)+remaining.limit_length(stride)
	var up = Vector2(-geometry.front.x,-geometry.front.z)
	var treads = clampf((flat-Vector2(geometry.low.x,geometry.low.z)).dot(up)/Upper.RUN,0.0,float(Upper.STEPS))
	var siguiente = Vector3(flat.x,Upper.WALK_Y+Upper.RISE*Upper.stair_height(treads),flat.y)
	if not Transito.libre(self,node,node.position,siguiente):
		var lado = Vector3(-heading.y,0,heading.x).normalized()
		siguiente = node.position.move_toward(siguiente+lado*0.24,stride)
		if not _on_stairs(siguiente) or not Transito.libre(self,node,node.position,siguiente): return
		remaining = Vector2.ONE*100
	node.position = siguiente
	var rising = target.y>start.y
	if remaining.length()<=stride:
		node.position = target
		c.route_index += 1
	node.climb(dt,treads if rising else float(Upper.STEPS)-treads,rising,Upper.RISE,Upper.RUN)
func usable_equipment() -> Dictionary:
	var usable = {}
	for kind in ["rower"]+STRENGTH_KINDS: usable[kind] = _machine_exists(kind)
	return usable
func _machine_exists(kind: String) -> bool:
	if kind=="treadmill": return true
	for item in decorations:
		if item.kind==kind and float(item.get("condition",100))>20.0: return true
	return false
func _reserve_machine(c: Dictionary) -> bool:
	if c.preference=="treadmill" and machine_users.get("treadmill","").is_empty():
		c.machine_key = "treadmill"
		c.machine_item = {}
		machine_users["treadmill"] = c.id
		return true
	var best: Dictionary = {}
	var best_value = -1.0
	for item in decorations:
		if item.kind!=c.preference or float(item.get("condition",100))<=20.0: continue
		if int(item.get("level",0))==1 and not has_stairs(): continue
		var key = _machine_key(item)
		if not str(machine_users.get(key,"")).is_empty(): continue
		var model = _machine_stats(item)
		var value = float(model.comfort)*float(c.profile.comfort)+float(model.quality)*float(c.profile.quality)+float(item.get("condition",100))*0.1
		if value>best_value:
			best = item
			best_value = value
	if best.is_empty(): return false
	c.machine_key = _machine_key(best)
	c.machine_item = best
	machine_users[c.machine_key] = c.id
	return true

# The club's starting treadmill is a fixture, not an item; bought ones are
# items like any other machine.
func _on_fixture_treadmill(c: Dictionary) -> bool:
	return c.preference=="treadmill" and str(c.machine_key) in ["","treadmill"]
# Purchased treadmills stand on the floor; the fixture sits on a 9 cm base.
const TREADMILL_BASE = Vector3(0,0.09,0)
func _machine_approach(c: Dictionary) -> Vector3:
	if _on_fixture_treadmill(c):
		var state = _fixture_data("treadmill")
		return _access_point({"kind":"treadmill","x":state.x,"y":state.y,"turns":state.turns},c.node.position)
	return _access_point(c.machine_item,c.node.position)
func _machine_workout(c: Dictionary) -> Vector3:
	if _on_fixture_treadmill(c): return _fixture_position("treadmill")+_turned_offset(TREADMILL_RUNNER,int(_fixture_data("treadmill").turns))
	if c.preference=="treadmill": return _item_position(c.machine_item)+_turned_offset(TREADMILL_RUNNER,int(c.machine_item.get("turns",0)))-TREADMILL_BASE
	if c.preference in STRENGTH_KINDS:
		var spot = StrengthArt.station_spot(int(c.get("pair",0))) if c.preference=="dumbbells" else StrengthArt.PRESS_SPOT
		return _item_position(c.machine_item)+_turned_offset(spot,int(c.machine_item.get("turns",0)))
	return _item_position(c.machine_item)+_turned_offset(CardioMoves.puesto(c.node,training_action(c.preference)),int(c.machine_item.get("turns",0)))

func _access_point(item: Dictionary, from: Vector3) -> Vector3:
	var cells = _item_cells(item)
	var taken = {}
	for cell in cells: taken[cell] = true
	var front = _front_direction(int(item.get("turns",0)),str(item.get("kind","")))
	var best = Vector2i(-1,-1)
	var best_cost = INF
	var level = int(item.get("level",0))
	var grid = navigation(level)
	var origin = _cell(from) if floor_of(from)==level and not _on_stairs(from) else _landing(level)
	var can_route = grid.is_in_boundsv(origin) and not grid.is_point_solid(origin)
	for cell in cells:
		for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var candidate = cell+direction
			if taken.has(candidate) or not grid.is_in_boundsv(candidate) or grid.is_point_solid(candidate): continue
			var path = grid.get_id_path(origin,candidate) if can_route else []
			if can_route and path.is_empty(): continue
			var cost = float(path.size()) if can_route else from.distance_to(_point(candidate))
			if direction!=front: cost += SIDE_ACCESS_PENALTY
			if cost<best_cost:
				best = candidate
				best_cost = cost
	return _point(best)+floor_offset(level) if best.x>=0 else Vector3(100,0,100)
func _amenity_item(kind: String) -> Dictionary:
	for item in decorations:
		if item.kind==kind: return item
	return {}
func _set_phase(c: Dictionary, new_phase: String):
	c.stage = new_phase
	c.time = 0.0
	c.way = []
# Seconds on the machine: better bikes finish sooner; the rower and the
# strength routines take 12.
func repeticiones(c: Dictionary) -> int:
	return 4+posmod(hash("%s/%s/%d/%d"%[c.get("id",""),c.preference,sim.today(),c.get("step",0)]),3)

func _training_time(c: Dictionary) -> float:
	if c.preference in STRENGTH_KINDS: return 4.4+1.58*repeticiones(c)
	if c.preference=="bike": return (14.0-float(Content.BIKES.find(Content.bike(str(c.machine_item.get("model","kora"))))))*(Routine.MULTI_STEP_TIME if c.get("routine",[]).size()>1 else 1.0)
	var seconds = 12.0 if c.preference=="rower" or c.preference in STRENGTH_KINDS else 14.0
	return seconds*(Routine.MULTI_STEP_TIME if c.get("routine",[]).size()>1 else 1.0)
func _complete_visit(c: Dictionary, trained: bool):
	_leave_queue(c)
	var result = sim.score_visit(c,trained)
	var reason = _visit_reason(c,trained,result)
	rating = str(c.profile.name)+": “"+reason+"”"
	var pay = sim.record_visit(c,trained,result,reason)
	var new_level = sim.update_level()
	record_comment(str(c.id),("Publicación: " if Content.is_guest(str(c.id)) else "")+reason)
	ui.visitor_says(str(c.id),reason)
	if trained and pay>0 and c.node.visible:
		gym_audio.cue("coin")
		Fx.coin_popup(self,c.node.position+Vector3(0,2.0,0),pay)
	if new_level>0: _announce_level(new_level)
	if trained: tutorial_event("visit_done")
	_save()
	_set_phase(c,"leaving")
	_route_client(c,Vector3(0.25 if int(c.index)%2==0 else 0.75,0,2.25))

# The review line of a visit, from what went worst to what went well.
func _visit_reason(c: Dictionary, trained: bool, result: Dictionary) -> String:
	if not c.get("routine",[]).is_empty(): return _routine_reason(c,trained,result)
	var machine_name = Content.machine_name(c.preference)
	var condition = float(result.condition)
	var comfort = float(result.comfort)
	var reason = ""
	if not trained:
		var broken = false
		var usable = false
		if c.preference in Content.MACHINE_KINDS:
			for item in decorations:
				if item.kind!=c.preference: continue
				if float(item.get("condition",100))<=20.0: broken = true
				else: usable = true
		if broken and not usable: reason = "La "+machine_name+" estaba fuera de servicio."
		elif usable or c.preference=="treadmill": reason = "Esperé demasiado y no pude entrenar en la "+machine_name+"."
		else: reason = "Quería "+machine_name+", pero no pude entrenar."
	elif c.waited>8.0:
		reason = "Esperé demasiado para usar la "+machine_name+"."
	elif condition<45.0:
		reason = "La "+machine_name+" ya necesita mantenimiento."
	elif not c.amenity_used:
		reason = "Me faltó "+("una bebida" if c.amenity=="drink" else "un snack")+" después de entrenar."
	elif comfort<55.0:
		reason = "Entrené bien, aunque esta "+machine_name+" es algo incómoda."
	else:
		reason = "Tuve una buena rutina y encontré lo que necesitaba."
	return reason
# La paciencia sigue el mismo ritmo para las visitas de un solo ejercicio.
func queue_patience(c: Dictionary) -> float:
	var weeks = clampi(week_number - 1, 0, Mood.PRESSURE_WEEKS)
	return float(c.profile.patience) * (0.75 + float(c.mood) / 200.0) * (1.0 - weeks * Mood.PRESSURE_PER_WEEK)
func machine_wear(reliability: float) -> float:
	var weeks = clampi(week_number - 1, 0, 4)
	return (1.0 + (100.0 - reliability) * 0.07) * (1.0 + weeks * 0.35)
func _update_client(c: Dictionary, dt: float):
	var node: Node3D = c.node
	if c.stage=="offsite": return
	c.time += dt
	match c.stage:
		"arriving":
			if _walk_route(c,dt):
				_set_phase(c,"waiting" if c.routine.is_empty() else "checkin")
				if not c.routine.is_empty(): _greet(c)
		"checkin":
			_idle_life(c,dt)
			node.animate(dt,"idle")
			_face(node,_fixture_position("reception"),dt)
			if c.time>_checkin_time(): _start_step(c)
		"waiting" when not c.routine.is_empty():
			_queue_frame(c,dt)
		"activity":
			_activity_frame(c,dt)
		"waiting":
			_idle_life(c,dt)
			node.animate(dt,"idle")
			_face(node,_fixture_position("reception"),dt)
			c.waited += dt
			if _reserve_machine(c):
				if _route_client(c,_machine_approach(c)): _set_phase(c,"approaching")
				else:
					machine_users[c.machine_key] = ""
					c.machine_key = ""
					c.machine_item = {}
			elif c.waited > queue_patience(c): _complete_visit(c,false)
		"approaching":
			if _walk_route(c,dt): _set_phase(c,"activity" if Routine.is_activity(c.preference) else "mounting")
		"mounting":
			if _get_on(c,dt,1.0): _set_phase(c,"training")
		"training":
			node.animate(dt,training_action(c.preference))
			if c.preference in STRENGTH_KINDS: _strength_frame(c)
			else: CardioMoves.mover(decor_nodes.get(int(c.machine_item.get("uid",-1))),node,training_action(c.preference))
			if _on_fixture_treadmill(c):
				belt_phase += dt*0.8
				belt_mat.uv1_offset = Vector3(0,belt_phase,0)
			var duration = _training_time(c)
			if c.time>duration:
				if c.preference in Content.MACHINE_KINDS:
					var model = _machine_stats(c.machine_item)
					var desgaste = machine_wear(float(model.reliability))
					if _on_fixture_treadmill(c):
						estado_cinta = maxf(0,estado_cinta-desgaste)
						c.machine_item.condition = estado_cinta
					else:
						c.machine_item.condition = maxf(0.0,float(c.machine_item.get("condition",100))-desgaste)
				if c.preference in STRENGTH_KINDS: StrengthMoves.carry(decor_nodes.get(int(c.machine_item.get("uid",-1))),null,c.preference,false)
				if not c.routine.is_empty(): c.step_stats.append(_step_stats(c))
				_set_phase(c,"dismounting")
		"dismounting":
			if _get_on(c,dt,-1.0):
				machine_users[c.machine_key] = ""
				if c.routine.is_empty(): _go_for_amenity(c)
				else: _step_done(c)
		"amenity_walk":
			if _walk_route(c,dt):
				_set_phase(c,"amenity_use")
				node.play_gesture("interact")
		"amenity_use":
			node.animate(dt,"idle")
			var service_item = _amenity_item(c.amenity)
			if not service_item.is_empty(): _face(node,_item_position(service_item),dt)
			if c.time>2.0:
				c.amenity_used = true
				var payment = sim.amenity_sale(c.amenity)
				if node.visible: Fx.coin_popup(self,node.position+Vector3(0,1.9,0),payment)
				_complete_visit(c,true)
		"leaving":
			if _walk_route(c,dt):
				_set_phase(c,"offsite")
				node.visible = false
				client_left.emit(str(c.id),int(c.last_score))
				if inspected_person==c.id: close_inspection()
# Gets on a machine (sense 1) or off it (-1) along a path that goes around
# it, fixed when the move starts. On a seat, the far leg swings over while the
# walking pose turns into the seated one. True once the way is done.
func _get_on(c: Dictionary, dt: float, sense: float) -> bool:
	var node = c.node
	var action = training_action(c.preference)
	var seated = CardioMoves.sentado(action)
	if c.get("way",[]).is_empty(): _plan_way(c,sense,seated)
	var way: Array = c.way
	var piece = Subida.tramo(way,c.along,sense)
	var last = piece.indice==way.size()-1
	var length = piece.fin-piece.inicio
	var heading: Vector3 = piece.rumbo
	var sitting = last and seated
	var yaw = _training_yaw(c) if sitting else atan2(heading.x,heading.z)
	var done = c.along>=piece.fin-0.0001 if sense>0.0 else c.along<=0.0001
	# Standing machines end with a turn toward the way they are used.
	if last and done and sense>0.0: yaw = _training_yaw(c)
	node.rotation.y = lerp_angle(node.rotation.y,yaw,minf(1.0,dt*10))
	var off_course = absf(angle_difference(node.rotation.y,yaw))
	var swinging = sitting and c.along>piece.inicio+0.0001
	var previo = c.along
	if swinging or off_course<Subida.DESVIO:
		c.along = clampf(c.along+Subida.VELOCIDAD*dt*sense,piece.inicio,piece.fin)
	var amount = clampf((c.along-piece.inicio)/maxf(length,0.001),0.0,1.0)
	if sitting: amount = smoothstep(0.0,1.0,amount)
	var avance = way[piece.indice-1].lerp(way[piece.indice],amount)
	if not Transito.libre(self,node,node.position,avance):
		c.along = previo
		if Transito.coordinar(self,c,avance): return false
		if sense<0 and Transito.piso_libre(self,node.position,0.06) and node.position.distance_to(way[0])<0.44: return true
		return false
	node.position = avance
	if seated: _settle_on(c,action,amount if sitting else 0.0,dt,sense)
	else: node.animate(dt,"walk")
	if sense<0.0: return c.along<=0.0001
	return last and c.along>=piece.fin-0.0001 and off_course<0.1

func _settle_on(c: Dictionary, action: String, amount: float, dt: float, sense: float):
	var machine = decor_nodes.get(int(c.machine_item.get("uid",-1)))
	if amount>0.0 and c.node.activity!=action: CardioMoves.empezar(machine,c.node,action)
	c.node.settle(dt,action,amount,c.far_leg)
	if amount>0.0: CardioMoves.mover(machine,c.node,action,amount)
	elif sense<0.0: CardioMoves.soltar(machine,action)

# People leave by the cell they arrived at, unless something stands there now.
func _plan_way(c: Dictionary, sense: float, seated: bool):
	var fixture = _on_fixture_treadmill(c)
	var seat = _machine_workout(c)
	if sense>0.0: c.access = c.node.position
	elif not c.has("access") or navigation(floor_of(seat)).is_point_solid(_cell(c.access)): c.access = _machine_approach(c)
	var turns = int(_fixture_data("treadmill").turns if fixture else c.machine_item.get("turns",0))
	var center = _fixture_position("treadmill") if fixture else _item_position(c.machine_item)
	var cells = _fixture_cells("treadmill") if fixture else _item_cells(c.machine_item)
	c.way = Subida.camino(self,cells,center,turns,Vector2(Content.tile_size(str(c.preference),0))*0.25,c.access,seat,seated)
	c.along = 0.0 if sense>0.0 else Subida.largo(c.way)
	var from_right = (c.way[-2]-seat).dot(_turned_offset(Vector3.RIGHT,turns))>0.0
	c.far_leg = "L" if from_right else "R"

# Clip or pose a client uses while training on each kind of machine.
static func training_action(kind: String) -> String:
	return {"treadmill":"run","rower":"row","dumbbells":"dumbbells","press":"bench"}.get(kind,"bike")

# Clients face the console (-z of the machine); on the bench press they face
# the foot end before lying back.
func _training_yaw(c: Dictionary) -> float:
	if _on_fixture_treadmill(c): return PI+float(_fixture_data("treadmill").turns)*PI/2.0
	var turns = float(c.machine_item.get("turns",0))*PI/2.0
	return turns if c.preference=="press" else PI+turns
# Strength pose for this frame, then the weights onto the hands.
func _strength_frame(c: Dictionary):
	var length = _training_time(c)
	var t = minf(float(c.time),length)
	var pair = int(c.get("pair",0))
	c.node.rotation.y = _training_yaw(c)
	StrengthMoves.pose(c.node,c.preference,t,length,pair)
	StrengthMoves.carry(decor_nodes.get(int(c.machine_item.get("uid",-1))),c.node,c.preference,StrengthMoves.holds(c.preference,t,length),pair)
func _face(node: Node3D, target: Vector3, dt: float):
	var direction = target-node.position
	if Vector2(direction.x,direction.z).length()<0.05: return
	node.rotation.y = lerp_angle(node.rotation.y,atan2(direction.x,direction.z),minf(1.0,dt*8.0))
func active_client() -> Dictionary:
	for c in clients:
		if c.stage!="offsite": return c
	return {}

func _treadmill_in_use() -> bool:
	if not str(machine_users.get("treadmill","")).is_empty(): return true
	for c in clients:
		if _on_fixture_treadmill(c) and c.stage=="dismounting": return true
	return false
func _item_in_use(item: Dictionary) -> bool:
	if item.kind in Content.MACHINE_KINDS and not str(machine_users.get(_machine_key(item),"")).is_empty(): return true
	for c in clients:
		if c.stage=="dismounting" and c.machine_key==_machine_key(item): return true
	if item.kind in ["drink","snack"]:
		for c in clients:
			if c.amenity==item.kind and c.stage in ["amenity_walk","amenity_use"] and _amenity_item(c.amenity)==item: return true
	return false
func _reroute_clients():
	for c in clients:
		match str(c.stage):
			"arriving": _route_client(c,_arrival_point(c))
			"approaching":
				if Routine.is_activity(c.preference): _route_client(c,c.activity_spot)
				else: _route_client(c,_machine_approach(c))
			"waiting":
				if not str(c.queue_key).is_empty():
					var item = _treadmill_item() if c.queue_key=="treadmill" else c.queue_item
					_route_client(c,_free_spot_near(c,_access_point(item,c.node.position),false,_ring_of(item)))
			"amenity_walk":
				var service = _amenity_item(c.amenity)
				if not service.is_empty(): _route_client(c,_access_point(service,c.node.position))
			"leaving": _route_client(c,Vector3(0.25 if int(c.index)%2==0 else 0.75,0,2.25))

# --- Routines, queues and activities (docs/plan-v2.md, 3.2 to 3.6) ---

# After the last step (or a single-machine visit): a drink or snack if the
# club sells it, then the review.
func _go_for_amenity(c: Dictionary):
	var service = _amenity_item(c.amenity)
	if service.is_empty() or not _route_client(c,_access_point(service,c.node.position)): _complete_visit(c,true)
	else: _set_phase(c,"amenity_walk")

# Today's mood and routine. Appointments without a routine length are
# single-machine visits and leave the routine empty.
func _prepare_routine(c: Dictionary, appointment: Dictionary):
	var personality = sim.personality_of(str(c.id))
	c.speed = 1.0
	c.mood_today = _arrival_mood(c,personality)
	c.routine = []
	c.step = 0
	c.done_steps = 0
	c.skipped_steps = 0
	c.step_stats = []
	c.mirror_used = false
	c.annoyance = 0.0
	c.complained = false
	c.queue_key = ""
	c.queue_item = {}
	c.spot_cell = NO_CELL
	c.glanced = false
	c.glancing = false
	c.mirror_quality = 0.0
	c.gesture_wait = Gestures.MIN_GAP
	if not appointment.has("routine"): return
	c.speed = float(personality.get("speed",1.0))
	var length = clampi(int(appointment.routine),1,6)
	c.routine = Routine.build(sim.seed,sim.today(),str(c.id),personality,length,_routine_options(),str(c.preference))

func _arrival_mood(c: Dictionary, personality: Dictionary) -> float:
	var desk = receptionist_stats()
	var music = music_outside()
	var swing = Schedule.roll(sim.seed,"swing:%d:%s" % [sim.today(),c.id])
	return Mood.arrival_mood(float(c.mood),swing,float(desk.get("charm",50)),music,float(personality.get("music",0.0)),sim.fame)

func _checkin_time() -> float:
	return CHECKIN_TIME*(1.5-float(receptionist_stats().get("speed",50))/100.0)

# What a routine can include today.
func _routine_options() -> Dictionary:
	var options = usable_equipment()
	options["treadmill"] = true
	options["bike"] = _machine_exists("bike")
	options["mirror"] = not _mirrors().is_empty()
	options["water"] = Content.FIXTURES.has("water")
	options["stretch"] = true
	return options

func _start_step(c: Dictionary):
	if int(c.step)>=c.routine.size():
		_go_for_amenity(c)
		return
	if _maybe_glance(c): return
	var kind = str(c.routine[c.step])
	c.preference = kind
	c.annoyance = 0.0
	c.complained = false
	c.machine_key = ""
	c.machine_item = {}
	if Routine.is_activity(kind): _start_activity(c,kind)
	else: _seek_machine(c)

func _step_done(c: Dictionary):
	c.done_steps += 1
	c.step += 1
	_start_step(c)

# A step the client could not do. Giving up after queuing costs mood; once
# half the routine is lost they go home.
func _skip_step(c: Dictionary, gave_up: bool):
	c.skipped_steps += 1
	if gave_up: c.mood_today = maxf(0.0,float(c.mood_today)-Mood.SKIP_MOOD)
	if int(c.skipped_steps)*2>=c.routine.size():
		_complete_visit(c,int(c.done_steps)>0)
		return
	c.step += 1
	_start_step(c)

# --- Machines: choice and queues ---

func _seek_machine(c: Dictionary):
	var choice = MachineChoice.pick(_machine_options(c,str(c.preference)))
	if choice.is_empty():
		_skip_step(c,false)
		return
	if choice.queue: _join_queue(c,choice)
	elif not _claim_and_go(c,choice): _skip_step(c,false)

# Every usable machine of `kind`, valued by this client: its stats and
# condition, how far it is and how long they would wait for it.
func _machine_options(c: Dictionary, kind: String) -> Array:
	var personality = sim.personality_of(str(c.id))
	var options: Array = []
	for machine in _machines_of(kind):
		var key = str(machine.key)
		var queue: Array = machine_queues.get(key,[])
		var ahead = queue.find(c.id)
		if ahead<0: ahead = queue.size()
		var busy = not str(machine_users.get(key,"")).is_empty()
		var wait = _remaining_use(key)+float(ahead)*STEP_ESTIMATE
		var distance = Vector2(_cell(c.node.position)-_cell(machine.position)).length()
		if floor_of(c.node.position)!=floor_of(machine.position): distance += 6.0
		var value = MachineChoice.value(personality,machine.stats,float(machine.condition),distance,wait)
		options.append({"key":key,"item":machine.item,"value":value,"available":not busy and ahead==0})
	return options

func _machines_of(kind: String) -> Array:
	var found: Array = []
	if kind=="treadmill": found.append({"key":"treadmill","item":{},"stats":TREADMILL_STATS,"condition":estado_cinta,"position":_fixture_position("treadmill")})
	for item in decorations:
		if str(item.kind)!=kind or float(item.get("condition",100))<=20.0: continue
		if int(item.get("level",0))==1 and not has_stairs(): continue
		found.append({"key":_machine_key(item),"item":item,"stats":_machine_stats(item),"condition":float(item.get("condition",100)),"position":_item_position(item)})
	return found

# Seconds until the current user frees a machine (0 when free).
func _remaining_use(key: String) -> float:
	var id = str(machine_users.get(key,""))
	if id.is_empty(): return 0.0
	var user = _client(id)
	# Una reserva sin cronómetro sigue ocupando un turno.
	if user.is_empty(): return STEP_ESTIMATE
	if user.stage=="training": return maxf(0.0,_training_time(user)-float(user.time))
	return _training_time(user)

func _claim_and_go(c: Dictionary, choice: Dictionary) -> bool:
	_leave_queue(c)
	c.machine_key = str(choice.key)
	c.machine_item = choice.item
	machine_users[c.machine_key] = c.id
	if _route_client(c,_machine_approach(c)):
		_set_phase(c,"approaching")
		return true
	machine_users[c.machine_key] = ""
	c.machine_key = ""
	c.machine_item = {}
	return false

func _join_queue(c: Dictionary, choice: Dictionary):
	_leave_queue(c)
	var key = str(choice.key)
	var queue: Array = machine_queues.get(key,[])
	queue.append(c.id)
	machine_queues[key] = queue
	c.queue_key = key
	c.queue_item = choice.item
	var item = _treadmill_item() if key=="treadmill" else choice.item
	var evitar = _ring_of(item)
	for otro in clients:
		if otro.stage=="approaching" and otro.machine_key==key:
			for p in otro.route: evitar[_cell(p)] = true
	_route_client(c,_free_spot_near(c,_access_point(item,c.node.position),false,evitar))
	_set_phase(c,"waiting")

func _leave_queue(c: Dictionary):
	var key = str(c.get("queue_key",""))
	if not key.is_empty() and machine_queues.has(key):
		machine_queues[key].erase(c.id)
		if machine_queues[key].is_empty(): machine_queues.erase(key)
	c.queue_key = ""
	c.queue_item = {}
	c.spot_cell = NO_CELL

# One frame in a queue: walk to the spot, then wait facing the machine.
# The client takes a machine of the kind as soon as one is theirs to use;
# annoyance grows with the wait until they complain, then give up.
func _queue_frame(c: Dictionary, dt: float):
	var node: Node3D = c.node
	if not _walk_route(c,dt):
		return
	_idle_life(c,dt)
	node.animate(dt,"idle")
	var target = _fixture_position("treadmill") if c.queue_key=="treadmill" else _item_position(c.queue_item)
	_face(node,target,dt)
	c.waited += dt
	var choice = MachineChoice.pick(_machine_options(c,str(c.preference)))
	if choice.is_empty():
		_leave_queue(c)
		_skip_step(c,false)
		return
	if not choice.queue:
		if not _claim_and_go(c,choice):
			_leave_queue(c)
			_skip_step(c,false)
		return
	if str(choice.key)!=str(c.queue_key):
		_join_queue(c,choice)
		return
	var personality = sim.personality_of(str(c.id))
	c.annoyance += Mood.annoyance_rate(float(personality.get("patience",c.profile.patience)),float(c.mood_today),week_number)*dt
	if c.annoyance>=Mood.GIVE_UP_AT:
		_leave_queue(c)
		_skip_step(c,true)
	elif c.annoyance>=Mood.COMPLAIN_AT and not c.complained:
		c.complained = true
		ui.visitor_says(str(c.id),"Esta fila para la "+Content.machine_name(str(c.preference))+" no avanza…")

# --- Activities: mirror, stretching and water ---

const ACTIVITY_NAMES = {"mirror":"el espejo","stretch":"estirar","water":"un poco de agua"}

func _start_activity(c: Dictionary, kind: String):
	var place = _activity_place(c,kind)
	if place.spot.x>=FAR.x or not _route_client(c,place.spot):
		# A busy mirror is passed over without annoyance.
		if kind=="mirror": _pass_step(c)
		else: _skip_step(c,false)
		return
	c.activity_spot = place.spot
	c.activity_face = place.face
	_set_phase(c,"approaching")

# Where an activity happens and what the client faces: the nearest mirror,
# the water dispenser, or a free cell close by to stretch.
func _activity_place(c: Dictionary, kind: String) -> Dictionary:
	if kind=="mirror":
		var best: Dictionary = {}
		var best_distance = INF
		for mirror in _mirrors():
			if _mirror_busy(c,mirror): continue
			var distance = c.node.position.distance_to(_item_position(mirror))
			if distance<best_distance:
				best = mirror
				best_distance = distance
		if best.is_empty(): return {"spot":FAR,"face":FAR}
		return {"spot":_free_spot_near(c,_access_point(best,c.node.position),true),"face":_item_position(best)}
	if kind=="water":
		var water = _fixture_item("water")
		return {"spot":_free_spot_near(c,_access_point(water,c.node.position),true),"face":_fixture_position("water")}
	var spot = _free_spot_near(c,c.node.position,false)
	return {"spot":spot,"face":spot+Vector3(0,0,-1)}

func _activity_frame(c: Dictionary, dt: float):
	var node: Node3D = c.node
	var kind = str(c.preference)
	var glance = bool(c.get("glancing",false))
	var length = GLANCE_TIME if glance else float(Routine.ACTIVITY_TIME.get(kind,3.0))
	var wanted = _activity_gesture(kind,float(c.time),length)
	if not wanted.is_empty() and node.gesture!=wanted: node.play_gesture(wanted,_activity_gesture_length(kind,length))
	node.animate(dt,"idle")
	_face(node,c.activity_face,dt)
	# Segunda mitad del estiramiento: rotar el torso con los pies en el suelo.
	if kind=="stretch" and c.time>length*0.45:
		var fase = clampf((c.time/length-0.45)/0.55,0,1)
		node._turn("Torso",0.46*sin(TAU*fase)*sin(PI*fase))
	if c.time>length:
		c.spot_cell = NO_CELL
		if kind=="mirror": _mirror_done(c)
		if glance:
			c.glancing = false
			c.preference = str(c.routine[c.step])
			_start_step(c)
		else: _step_done(c)

# Gesture for each moment of an activity: at the mirror a flex, then a
# twist checking the shirt; arms up while stretching; a drink at the water.
func _activity_gesture(kind: String, t: float, length: float) -> String:
	match kind:
		"mirror": return "flex" if t<length*0.5 else "twist"
		"stretch": return "stretch_arms" if t<length*0.45 else ""
		"water": return "interact" if t<Gestures.length_of("interact") else ""
	return ""

func _activity_gesture_length(kind: String, length: float) -> float:
	if kind=="mirror": return length*0.5
	if kind=="stretch": return length*0.45
	return -1.0

# Looking good lifts today's mood by vanity times the mirror's quality.
func _mirror_done(c: Dictionary):
	c.mirror_used = true
	var vanity = float(sim.personality_of(str(c.id)).get("vanity",0.0))
	c.mirror_quality = maxf(float(c.get("mirror_quality",0.0)),_mirror_quality_at(c.activity_face))
	c.mood_today = clampf(float(c.mood_today)+vanity*float(c.mirror_quality),0.0,100.0)

func _mirror_quality_at(face: Vector3) -> float:
	for mirror in _mirrors():
		if _item_position(mirror).distance_to(face)<0.01:
			return float(Content.FURNITURE.get(str(mirror.kind),{}).get("mirror_quality",CLUB_MIRROR_QUALITY))
	return CLUB_MIRROR_QUALITY

# Someone else is at this mirror or on the way to it.
func _mirror_busy(c: Dictionary, mirror: Dictionary) -> bool:
	var face = _item_position(mirror)
	for other in clients:
		if other.id==c.id or other.stage=="offsite": continue
		if str(other.preference)=="mirror" and other.stage in ["approaching","activity"] and other.activity_face.distance_to(face)<0.01: return true
	return false

# A step passed over at no cost (a busy mirror).
func _pass_step(c: Dictionary):
	c.step += 1
	_start_step(c)

# Very vain clients stop at a nearby free mirror once per visit, between
# steps, without it counting as a step.
func _maybe_glance(c: Dictionary) -> bool:
	if c.get("glanced",false) or int(c.step)==0: return false
	if float(sim.personality_of(str(c.id)).get("vanity",0.0))<GLANCE_VANITY: return false
	for mirror in _mirrors():
		if _mirror_busy(c,mirror): continue
		if Vector2(_cell(c.node.position)-_cell(_item_position(mirror))).length()>GLANCE_CELLS: continue
		var spot = _free_spot_near(c,_access_point(mirror,c.node.position),true)
		if spot.x>=FAR.x or not _route_client(c,spot): continue
		c.glanced = true
		c.glancing = true
		c.preference = "mirror"
		c.activity_spot = spot
		c.activity_face = _item_position(mirror)
		_set_phase(c,"approaching")
		return true
	return false

# --- Life while standing: gestures, greetings and chat ---

# Clients in a good mood wave at reception, and the receptionist waves back.
func _greet(c: Dictionary):
	if not Gestures.greets(float(c.mood_today)): return
	c.node.play_gesture("wave")
	if receptionist!=null and receptionist.gesture.is_empty(): receptionist.play_gesture("wave")

# Every few seconds a standing client does something: looks around, checks
# the phone or the watch, stretches; annoyed ones put their hands on their hips; chatty
# ones talk to a chatty neighbour.
func _idle_life(c: Dictionary, dt: float):
	var node: Node3D = c.node
	c.gesture_wait = float(c.get("gesture_wait",Gestures.MIN_GAP))-dt
	var partner = _chat_partner(c)
	if not partner.is_empty(): _face(node,partner.node.position,dt)
	if not node.gesture.is_empty() or float(c.gesture_wait)>0.0: return
	var roll = randf()
	var annoyance = float(c.get("annoyance",0.0))
	node.play_gesture(Gestures.pick(roll,annoyance,float(c.get("mood_today",c.mood)),not partner.is_empty()))
	c.gesture_wait = Gestures.gap(randf(),annoyance)

func _chat_partner(c: Dictionary) -> Dictionary:
	if not str(sim.personality_of(str(c.id)).get("name","")) in CHATTY: return {}
	for other in clients:
		if other.id==c.id or not other.stage in ["checkin","waiting"]: continue
		if other.node.position.distance_to(c.node.position)>CHAT_DISTANCE: continue
		if str(sim.personality_of(str(other.id)).get("name","")) in CHATTY: return other
	return {}

func _mirrors() -> Array:
	var found: Array = []
	if Content.FIXTURES.has("club_mirror") and fixture_state.has("club_mirror"): found.append(_fixture_item("club_mirror"))
	for item in decorations:
		if str(item.kind) in ["mirror","wall_mirror"]: found.append(item)
	return found

# Cells around an item's footprint, where its user stands.
func _ring_of(item: Dictionary) -> Dictionary:
	var footprint = _item_cells(item)
	var ring = {}
	for cell in footprint:
		for direction in DIRECTIONS:
			if not (cell+direction) in footprint: ring[cell+direction] = true
	return ring

func _fixture_item(id: String) -> Dictionary:
	var state = _fixture_data(id)
	return {"kind":id,"x":state.x,"y":state.y,"turns":state.turns}

func _treadmill_item() -> Dictionary:
	return _fixture_item("treadmill")

# The free floor cell nearest to `origin` (itself only when `include_origin`)
# that no other client has claimed; claimed for this client.
# `avoid` cells are crossed but never claimed (the access cells of a machine).
func _free_spot_near(c: Dictionary, origin: Vector3, include_origin: bool, avoid: Dictionary = {}) -> Vector3:
	if origin.x>=FAR.x: return FAR
	var level = floor_of(origin)
	var grid = navigation(level)
	var start = _cell(origin)
	if not grid.is_in_boundsv(start): return origin
	var taken = {}
	for other in clients:
		if other.id!=c.id and other.stage!="offsite" and other.get("spot_cell",NO_CELL)!=NO_CELL: taken[other.spot_cell] = true
	var frontier: Array = [start]
	var seen = {start:true}
	while not frontier.is_empty() and seen.size()<SPOT_SEARCH_LIMIT:
		var cell: Vector2i = frontier.pop_front()
		var usable = not grid.is_point_solid(cell) and not taken.has(cell) and not avoid.has(cell)
		if usable and (include_origin or cell!=start):
			c.spot_cell = cell
			return _point(cell)+floor_offset(level)
		for direction in DIRECTIONS:
			var next = cell+direction
			if seen.has(next) or not grid.is_in_boundsv(next) or grid.is_point_solid(next): continue
			seen[next] = true
			frontier.append(next)
	return origin

# --- Reviews of a routine ---

func _step_stats(c: Dictionary) -> Dictionary:
	if _on_fixture_treadmill(c):
		var muestra = TREADMILL_STATS.duplicate()
		muestra.condition = estado_cinta
		return muestra
	var model = _machine_stats(c.machine_item)
	return {"comfort":float(model.comfort),"quality":float(model.quality),"condition":float(c.machine_item.get("condition",100))}

func _step_name(kind: String) -> String:
	if Routine.is_activity(kind): return str(ACTIVITY_NAMES.get(kind,kind))
	return "la "+Content.machine_name(kind)

func _routine_reason(c: Dictionary, trained: bool, result: Dictionary) -> String:
	var skipped = int(c.skipped_steps)
	if not trained: return "Me fui sin entrenar: no pude hacer mi rutina."
	if skipped*2>=c.routine.size(): return "Me fui a medias: las filas no avanzaban."
	if skipped>0: return "Tuve que saltarme "+("un ejercicio" if skipped==1 else str(skipped)+" ejercicios")+" por las filas."
	if c.waited>8.0: return "Esperé demasiado entre ejercicio y ejercicio."
	if float(result.condition)<45.0: return "Algunas máquinas ya necesitan mantenimiento."
	if not c.amenity_used and Content.unlock_level(c.amenity)<=sim.level: return "Me faltó "+("una bebida" if c.amenity=="drink" else "un snack")+" después de entrenar."
	if float(result.comfort)<55.0: return "Hice toda mi rutina, aunque las máquinas son algo incómodas."
	if c.mirror_used: return "Rutina completa y hasta me vi en el espejo. ¡Muy bien!"
	return "Hice mis %d ejercicios y encontré lo que necesitaba." % c.routine.size()
