extends RefCounted

# Small gestures that make standing clients look alive (docs/plan-v2.md,
# 3.7): which one to play, for how long, and the pose of each. Poses are
# targets for the arms and bends of the spine and head, in the client's own
# space from the hips (+z forward, +x the client's left). Visitor blends
# them in and out over the idle clip.

const Mood = preload("res://scripts/mood.gd")

# Seconds each gesture lasts.
const LENGTH = {"look_around":3.2,"phone":4.5,"stretch_arms":2.6,"check_watch":2.2,"hands_on_hips":4.0,"talk":3.5,"flex":2.2,"twist":2.2,"wave":1.6,"interact":1.3,"mop":3600.0,"wipe":3600.0,"sick":3.6}
# Gestures that play one of the model's own clips instead of a pose.
const CLIPS = {"wave":"CharacterArmature|Wave","interact":"CharacterArmature|Interact"}
const IDLE = ["look_around","phone","stretch_arms","check_watch"]
# Seconds between gestures: 4 to 9, sooner when annoyed.
const MIN_GAP = 4.0
const GAP_SPREAD = 5.0
const BAD_MOOD = 40.0
const HAPPY_MOOD = 55.0

static func is_clip(name: String) -> bool:
	return CLIPS.has(name)

static func length_of(name: String) -> float:
	return float(LENGTH.get(name,2.5))

# What a client standing still does next. `roll` is 0..1.
static func pick(roll: float, annoyance: float, mood: float, chatty_near: bool) -> String:
	if annoyance>=Mood.COMPLAIN_AT: return "hands_on_hips" if roll<0.55 else "check_watch"
	if chatty_near: return "talk"
	if mood<BAD_MOOD: return "check_watch" if roll<0.5 else "look_around"
	return IDLE[mini(int(roll*IDLE.size()),IDLE.size()-1)]

static func gap(roll: float, annoyance: float) -> float:
	var base = MIN_GAP+roll*GAP_SPREAD
	return base*0.6 if annoyance>=Mood.COMPLAIN_AT else base

# Clients in a good mood greet at reception.
static func greets(mood: float) -> bool:
	return mood>=HAPPY_MOOD

# Pose of a gesture at time `t`: {"arms":{side:target},"bends":{bone:angle},
# "turns":{bone:angle},"poles":{side:pole}}. Empty for clip gestures.
static func pose(name: String, t: float) -> Dictionary:
	match name:
		"look_around": return {"turns":{"Neck":sin(t*1.9)*0.55,"Torso":sin(t*1.9)*0.12}}
		"phone": return {"arms":{"R":Vector3(-0.06,0.36,0.27),"L":Vector3(0.03,0.34,0.25)},"bends":{"Head":0.32}}
		"stretch_arms": return {"arms":{"L":Vector3(0.16,0.98,0.02),"R":Vector3(-0.16,0.98,0.02)},"bends":{"Torso":-0.08}}
		"check_watch": return {"arms":{"L":Vector3(0.0,0.42,0.26)},"bends":{"Head":0.28}}
		"hands_on_hips": return {"arms":{"L":Vector3(0.19,0.22,0.04),"R":Vector3(-0.19,0.22,0.04)},"poles":{"L":Vector3(1,-0.2,-0.3),"R":Vector3(-1,-0.2,-0.3)},"turns":{"Neck":sin(t*0.8)*0.25}}
		"talk": return {"arms":{"R":Vector3(-0.17,0.3+sin(t*5.0)*0.04,0.26)},"bends":{"Head":sin(t*3.0)*0.08}}
		"flex": return {"arms":{"L":Vector3(0.33,0.66,0.02),"R":Vector3(-0.33,0.66,0.02)},"poles":{"L":Vector3(1,-0.4,0),"R":Vector3(-1,-0.4,0)}}
		"twist": return {"arms":{"L":Vector3(0.17,0.04,0.12),"R":Vector3(-0.17,0.04,0.12)},"turns":{"Torso":sin(t*2.6)*0.38}}
		# Limpieza (las manos las pone trapeador.gd) y mareo (gym_care.gd).
		"mop": return {"bends":{"Torso":0.3,"Head":0.12},"turns":{"Torso":sin(t*2.6)*0.12-0.28,"Head":0.16}}
		"wipe": return {"bends":{"Torso":0.32,"Head":0.1}}
		"sick": return {"arms":{"L":Vector3(0.12,0.02,0.3),"R":Vector3(-0.1,0.16,0.24)},"bends":{"Torso":0.72+sin(t*5.0)*0.07,"Head":0.26}}
	return {}
