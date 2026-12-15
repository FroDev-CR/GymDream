extends RefCounted

# Club members: who joined when, who left, and each member's personality
# (docs/plan-v2.md, 3.6 and 4). Pure rules: no scene nodes.
#
# roster: id -> {"personality","joined_day","active","left_day","promo"}
# Mood and loyalty stay in Simulation.customer_progress, as before.

const Schedule = preload("res://scripts/schedule.gd")
const Billing = preload("res://scripts/billing.gd")

var roster: Dictionary = {}

func is_member(id: String) -> bool:
	return bool(roster.get(id,{}).get("active",false))

func member(id: String) -> Dictionary:
	return roster.get(id,{})

func join(id: String, personality: String, day: int, promo: bool = false):
	roster[id] = {"personality":personality,"joined_day":day,"active":true,"left_day":-1,"promo":promo}

func leave(id: String, day: int):
	if not roster.has(id): return
	roster[id].active = false
	roster[id].left_day = day

func active() -> Dictionary:
	var result = {}
	for id in roster:
		if roster[id].active: result[id] = roster[id]
	return result

func active_count() -> int:
	return active().size()

# Active members charged on `day` (their joining day or a monthly renewal).
func due_on(day: int) -> Array:
	var result: Array = []
	for id in roster:
		var entry: Dictionary = roster[id]
		if entry.active and Billing.is_due(int(entry.joined_day),day): result.append(id)
	result.sort()
	return result

# Para escenarios de prueba con una plantilla ya consolidada.
func seed_members(seed: int, profiles: Array, today: int, personality_of: Callable):
	for profile in profiles:
		var id = str(profile.id)
		if roster.has(id): continue
		var back = 1+int(Schedule.roll(seed,"joined:"+id)*float(Billing.MONTH_DAYS-1))
		join(id,str(personality_of.call(profile)),today-back)

func to_dict() -> Dictionary:
	return {"roster":roster}

func from_dict(data) -> void:
	roster = {}
	if not data is Dictionary or not data.get("roster",{}) is Dictionary: return
	var saved: Dictionary = data.roster
	for id in saved:
		var entry = saved[id]
		if not entry is Dictionary: continue
		roster[str(id)] = {"personality":str(entry.get("personality","constante")),"joined_day":int(entry.get("joined_day",0)),"active":bool(entry.get("active",false)),"left_day":int(entry.get("left_day",-1)),"promo":bool(entry.get("promo",false))}
