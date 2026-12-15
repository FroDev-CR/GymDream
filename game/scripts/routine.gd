extends RefCounted

# Today's routine of one client (docs/plan-v2.md, 3.2). Pure and seeded:
# the same seed, day and client always give the same routine.

const Schedule = preload("res://scripts/schedule.gd")

const MACHINES = ["treadmill","bike","rower","dumbbells","press"]
const ACTIVITIES = ["mirror","stretch","water"]
# Seconds of each activity step.
const ACTIVITY_TIME = {"mirror":4.0,"stretch":6.0,"water":2.0}
# Machine steps in a routine of several exercises are shorter, so a visit
# of six does not last six times as long.
const MULTI_STEP_TIME = 0.75
const PREFERRED_WEIGHT = 3.0
const OTHER_MACHINE_WEIGHT = 0.6
const STRETCH_WEIGHT = 0.5
const WATER_WEIGHT = 0.3

static func is_machine(kind: String) -> bool:
	return kind in MACHINES

static func is_activity(kind: String) -> bool:
	return kind in ACTIVITIES

# `options` maps a step kind to whether it can be done today (a usable
# machine of that kind, a mirror, the water dispenser). `first` is the
# scheduled machine, already switched for fans. Returns `length` steps,
# never the same kind twice in a row.
static func build(seed: int, day: int, id: String, personality: Dictionary, length: int, options: Dictionary, first: String) -> Array:
	var steps: Array = [first if options.get(first,false) else _fallback(personality,options)]
	var weights = _weights(personality,options)
	var n = 1
	while steps.size()<length:
		var pool: Array = []
		var total = 0.0
		for kind in weights:
			if kind==steps.back(): continue
			pool.append(kind)
			total += float(weights[kind])
		if pool.is_empty(): break
		var pick = Schedule.roll(seed,"routine:%d:%s:%d" % [day,id,n])*total
		var chosen = str(pool.back())
		for kind in pool:
			pick -= float(weights[kind])
			if pick<=0.0:
				chosen = str(kind)
				break
		steps.append(chosen)
		n += 1
	return steps

# The personality's favourites weigh most, by order; other installed
# machines, stretching and water fill in.
static func _weights(personality: Dictionary, options: Dictionary) -> Dictionary:
	var weights = {}
	var preferred: Array = personality.get("exercises",[])
	for i in range(preferred.size()):
		var kind = str(preferred[i])
		if options.get(kind,false): weights[kind] = PREFERRED_WEIGHT/float(i+1)
	for kind in MACHINES:
		if options.get(kind,false) and not weights.has(kind): weights[kind] = OTHER_MACHINE_WEIGHT
	weights["stretch"] = STRETCH_WEIGHT
	if options.get("water",false) and not weights.has("water"): weights["water"] = WATER_WEIGHT
	return weights

# First available favourite machine, else any machine, else stretching.
static func _fallback(personality: Dictionary, options: Dictionary) -> String:
	for kind in personality.get("exercises",[]):
		if is_machine(str(kind)) and options.get(kind,false): return str(kind)
	for kind in MACHINES:
		if options.get(kind,false): return kind
	return "stretch"
