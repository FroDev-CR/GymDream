extends RefCounted

# Strength routines on the Roble equipment, built with the visitor's two-bone
# IK. Every target is in the client's own space (metres, origin on the floor
# under the client, facing +z). The weights never animate on their own: while
# a client holds them they are moved onto the hands after the pose is set.
const Strength = preload("res://scripts/strength_art.gd")

# Dumbbells: the client stands on the mat facing the rack, squats and leans
# to take a pair, trains (hammer curls, then standing shoulder presses) and
# puts the pair back in the same slots.
const REACH_TIME = 1.4
const LIFT_TIME = 0.8
const REP_TIME = 2.0
const SQUAT = 0.4
const PICK_LEAN = 1.2
# Where the fists go, from the shoulder and in arm lengths (1 is a straight
# arm), so every body keeps its elbows beside the ribs.
const HANG = Vector3(0.16,-0.93,0.1)
const CURL_TOP = Vector3(0.08,0.05,0.45)
const PRESS_LOW = Vector3(0.32,0.25,0.12)
const PRESS_HIGH = Vector3(0.2,0.9,0.0)
const STAND_FOOT = Vector3(0.11,0,0.02)
# How closed an empty hand is.
const OPEN_HAND = 0.15
# Seconds from hanging to the shoulders.
const RAISE = 0.8
const PRESS_POLE = Vector3(1,-0.6,-0.2)
# Elbows point down and back, a little outwards.
const SIDE_POLE = Vector3(0.15,-1,-0.5)

# Bench press: the client stands at the foot of the bench facing away from
# the uprights, lies back, takes the bar from the hooks, presses and racks it.
const LIE_TIME = 1.0
const GRIP_TIME = 0.6
const RACK_TIME = 0.8
const PRESS_REP = 2.2
# Hips over the pad (bones sit this far above the surface they rest on) and
# where along the bench they lie.
const BACK_DEPTH = 0.12
const HIPS_Z = 0.2
const BAR_TOP = Vector3(0,0.92,-0.28)
const BAR_CHEST = Vector3(0,0.76,-0.2)
const BENCH_FOOT = Vector3(0.26,0.0,0.52)
const ARMS_DOWN = Vector3(0.24,-0.02,-0.1)
const LIE_KNEE_POLE = Vector3(0,1,0.6)

# Station-space point to the client's own space: the client stands on the
# spot facing the rack (-z), so x and z flip.
static func _from_station(point: Vector3, pair: int) -> Vector3:
	var p = point-Strength.station_spot(pair)
	return Vector3(-p.x,p.y,-p.z)

# Bench-space point to the client's own space: the client faces the foot
# end (+z) from the spot.
static func _from_bench(point: Vector3) -> Vector3:
	return point-Strength.PRESS_SPOT

# Whether the hands hold the weights `t` seconds into a routine of `length`.
static func holds(kind: String, t: float, length: float) -> bool:
	if kind=="dumbbells": return t>=REACH_TIME and t<=length-REACH_TIME
	return t>=LIE_TIME+GRIP_TIME and t<=length-LIE_TIME-GRIP_TIME

# Poses `v` for `t` seconds into a routine of `length`. Returns the
# intended grip points in the client's space (left, right), for checks.
static func pose(v, kind: String, t: float, length: float, pair: int = 0) -> Array:
	if v.skeleton==null: return []
	var fist = 1.0 if holds(kind,t,length) else 0.0
	if kind=="dumbbells": return _dumbbells(v,t,length,pair,fist)
	return _bench(v,t,length,fist)

# Rest positions of a pair in the client's space, slightly above the
# handles so the fist closes around them.
static func pair_grips(pair: int) -> Array:
	return [_from_station(Strength.pair_slot(pair,1),pair)+Vector3(0,0.03,0),_from_station(Strength.pair_slot(pair,-1),pair)+Vector3(0,0.03,0)]

static func _dumbbell_hands(t: float, length: float) -> Dictionary:
	var reps_start = REACH_TIME+LIFT_TIME
	var reps_end = length-REACH_TIME-LIFT_TIME
	var hands = [HANG,HANG*Vector3(-1,1,1)]
	if t<REACH_TIME or t>length-REACH_TIME:
		return {"bend":smoothstep(0.0,1.0,(t if t<REACH_TIME else length-t)/REACH_TIME),"hands":hands,"pole":SIDE_POLE}
	if t<reps_start or t>reps_end:
		return {"bend":1.0-smoothstep(0.0,1.0,((t-REACH_TIME) if t<reps_start else (length-REACH_TIME-t))/LIFT_TIME),"hands":hands,"pole":SIDE_POLE}
	var cantidad = clampi(roundi((length-4.4)/1.58),4,6)
	var intervalo = (reps_end-reps_start)/cantidad
	var halfway = reps_start+floorf(cantidad*0.5)*intervalo
	var wave = 0.5-0.5*cos(TAU*(t-reps_start)/intervalo)
	var pole = SIDE_POLE
	for i in 2:
		var mirror = Vector3(1.0 if i==0 else -1.0,1,1)
		if t<halfway:
			hands[i] = (HANG*mirror).lerp(CURL_TOP*mirror,wave)
			continue
		var into = smoothstep(0.0,1.0,minf(1.0,(t-halfway)/RAISE))
		var out = smoothstep(0.0,1.0,clampf((t-(reps_end-RAISE))/RAISE,0.0,1.0))
		# The weights go round the front of the body on their way up.
		var up = into*(1.0-out)
		# The elbows open out little by little too.
		pole = SIDE_POLE.lerp(PRESS_POLE,up)
		var low = (HANG*mirror).lerp(PRESS_LOW*mirror,up)+Vector3(0,0,sin(up*PI)*0.4)
		hands[i] = low.lerp(PRESS_HIGH*mirror,wave*up)
	return {"bend":0.0,"hands":hands,"pole":pole}

# A planned hand position in the client's space.
static func hand_target(v, side: String, planned: Vector3) -> Vector3:
	return v.shoulder(side)+planned*v.arm_length()

static func _dumbbells(v, t: float, length: float, pair: int, fist: float) -> Array:
	var grips = pair_grips(pair)
	var plan = _dumbbell_hands(t,length)
	var bend: float = plan.bend
	v.crouch(SQUAT*bend)
	v._bend("Torso",PICK_LEAN*bend)
	var hips = v._hips_local()
	for i in 2:
		var side = ["L","R"][i]
		var s = 1.0 if i==0 else -1.0
		v._reach_leg(side,Vector3(s*STAND_FOOT.x,v.foot_height(),STAND_FOOT.z)-hips)
		var pole: Vector3 = plan.pole*Vector3(s,1,1)
		v.clasp(side,hand_target(v,side,plan.hands[i]).lerp(grips[i],bend),Vector3(-s,0,0),maxf(fist,OPEN_HAND),pole)
	return grips

# Bar centre in the client's space: on the hooks, unracked to the top, or
# moving between the top and the chest during the reps.
static func _bar(t: float, length: float) -> Vector3:
	var rest = _from_bench(Strength.BAR_REST)
	var top = _from_bench(BAR_TOP)
	var chest = _from_bench(BAR_CHEST)
	var rack_start = LIE_TIME+GRIP_TIME
	var reps_start = rack_start+RACK_TIME
	var u = minf(t,length-t)
	if u<rack_start: return rest
	if u<reps_start: return rest.lerp(top,smoothstep(0.0,1.0,(u-rack_start)/RACK_TIME))
	var reps = length-2.0*reps_start
	var count = clampi(roundi((length-4.4)/1.58),4,6)
	var cycle = clampf((t-reps_start)*float(count)/reps,0.0,float(count))
	var f = cycle-floorf(cycle)
	var depth = smoothstep(0.0,1.0,f/0.55) if f<0.55 else 1.0-smoothstep(0.0,1.0,(f-0.55)/0.45)
	return top.lerp(chest,depth)

static func _bench(v, t: float, length: float, fist: float) -> Array:
	var lie = smoothstep(0.0,1.0,minf(t,length-t)/LIE_TIME)
	var hips = _from_bench(Vector3(0,Strength.PAD_TOP+BACK_DEPTH,HIPS_Z))
	v.lie(hips,lie)
	var bar = _bar(t,length)
	var grip = smoothstep(0.0,1.0,clampf((minf(t,length-t)-LIE_TIME)/GRIP_TIME,0.0,1.0))
	var grips = [bar+Vector3(Strength.GRIP,0,0),bar-Vector3(Strength.GRIP,0,0)]
	for i in 2:
		var side = ["L","R"][i]
		var s = 1.0 if i==0 else -1.0
		var standing = Vector3(s*STAND_FOOT.x,v.foot_height(),STAND_FOOT.z)
		var lying = _from_bench(Vector3(s*BENCH_FOOT.x,v.foot_height(),BENCH_FOOT.z))
		v.reach_leg_at(side,standing.lerp(lying,lie),LIE_KNEE_POLE)
		if lie<0.999: continue
		var down = hips+Vector3(s*ARMS_DOWN.x,ARMS_DOWN.y,ARMS_DOWN.z)
		v.clasp(side,down.lerp(grips[i],grip),Vector3(0,0.3,1),maxf(fist,OPEN_HAND),Vector3(s,-1,0.2))
	return grips

# Moves the held weights of `machine` onto the client's hands, or back to
# their rest places when nobody holds them.
static func carry(machine: Node3D, v, kind: String, holding: bool, pair: int = 0):
	if machine==null: return
	if kind=="dumbbells":
		var weights = machine.get_node_or_null("Mancuernas")
		if weights==null: return
		for i in Strength.PAIRS.size():
			for side in [1,-1]:
				var bell: Node3D = weights.get_node_or_null("Par%d_%s" % [i,"L" if side>0 else "R"])
				if bell==null: continue
				if holding and i==pair and v!=null:
					var hand = "L" if side>0 else "R"
					bell.global_position = v.fist(hand)
					_align(bell,v.fist_axis(hand))
				else:
					bell.position = Strength.pair_slot(i,side)
					bell.rotation = Vector3.ZERO
		return
	var bar: Node3D = machine.get_node_or_null("Barra")
	if bar==null: return
	if holding and v!=null: bar.global_position = (v.fist("L")+v.fist("R"))*0.5
	else: bar.position = Strength.BAR_REST

# Turns a dumbbell (its handle runs along z) to lie inside the fist, by the
# shortest way.
static func _align(bell: Node3D, axis: Vector3):
	bell.rotation = Vector3.ZERO
	var now = bell.global_basis.z.normalized()
	if now.dot(axis)<0.0: axis = -axis
	bell.global_basis = Basis(Quaternion(now,axis))*bell.global_basis
