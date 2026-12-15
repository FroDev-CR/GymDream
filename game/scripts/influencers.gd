extends RefCounted

# Influencers (docs/plan-v2.md, 5.3). The player books a visit; the
# influencer comes the next day in their personality's slot, does a full
# routine like any client and posts about it. How the visit went decides
# how much fame the post brings (a bad visit costs fame). Static data plus
# pure rules; the simulation keeps the bookings.
#
# requires: fame, level, and for demanding ones the club's machine offer
# (kinds of machines and their average quality).

const COOLDOWN_DAYS = 14
const FACTOR_CENTER = 50.0
const FACTOR_SPREAD = 30.0
const FACTOR_MIN = -0.5
const FACTOR_MAX = 1.2

const ALL = [
	{"id":"luli","name":"Luli Entrena","tier":"Micro","blurb":"Va a cualquier gimnasio y lo cuenta a su comunidad.","cost":200,"fame":8.0,"requires":{"fame":0,"level":1,"machine_kinds":0,"avg_quality":0.0}},
	{"id":"titan","name":"Tomás Titán","tier":"Macro","blurb":"Solo entrena donde hay variedad y máquinas de primera. Si le gusta, llega gente toda la semana.","cost":1500,"fame":22.0,"buzz":"titan_buzz","requires":{"fame":45,"level":3,"machine_kinds":3,"avg_quality":75.0}}
]

static func get_influencer(id: String) -> Dictionary:
	for entry in ALL:
		if entry.id==id: return entry
	return {}

static func ids() -> Array:
	return ALL.map(func(entry): return str(entry.id))

# How well the visit went, from -0.5 (bad, costs fame) to 1.2.
static func factor(score: int) -> float:
	return clampf((float(score)-FACTOR_CENTER)/FACTOR_SPREAD,FACTOR_MIN,FACTOR_MAX)

static func fame_gain(id: String, score: int) -> float:
	return float(get_influencer(id).get("fame",0.0))*factor(score)

# "" when it can be booked, else the reason. `state` = {"booked":{id:day},
# "last":{id:day}}; `offer` = the club offer (machine_kinds, avg_quality).
static func blocker(id: String, day: int, coins: int, fame: float, level: int, offer: Dictionary, state: Dictionary) -> String:
	var entry = get_influencer(id)
	if entry.is_empty(): return "no existe"
	if state.get("booked",{}).has(id): return "ya tiene visita reservada"
	var last = int(state.get("last",{}).get(id,-COOLDOWN_DAYS))
	if day-last<COOLDOWN_DAYS: return "vuelve a aceptar en %d días" % (COOLDOWN_DAYS-(day-last))
	var needs: Dictionary = entry.requires
	if level<int(needs.level): return "desde el nivel %d" % int(needs.level)
	if fame<float(needs.fame): return "necesita %d de fama" % int(needs.fame)
	if int(offer.get("machine_kinds",1))<int(needs.machine_kinds): return "quiere %d tipos de máquina" % int(needs.machine_kinds)
	if float(offer.get("avg_quality",0.0))<float(needs.avg_quality): return "quiere máquinas de calidad %d" % int(needs.avg_quality)
	if coins<int(entry.cost): return "te faltan monedas"
	return ""

static func empty_state() -> Dictionary:
	return {"booked":{},"last":{}}

static func clean_state(saved) -> Dictionary:
	var result = empty_state()
	if not saved is Dictionary: return result
	var known = ids()
	for field in ["booked","last"]:
		var values = saved.get(field,{})
		if not values is Dictionary: continue
		for id in values:
			if known.has(str(id)): result[field][str(id)] = maxi(0,int(values[id]))
	return result
