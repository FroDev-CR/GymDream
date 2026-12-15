extends RefCounted

# The club's running marketing actions (docs/plan-v2.md, 5.2): which are on,
# until when, and what they add up to today. Pure rules: the simulation
# charges the coins and closes the days.

const MarketingContent = preload("res://scripts/marketing_content.gd")
const NO_END = -1

# id -> {"started":day,"until":first day it is no longer active, or NO_END}
var active: Dictionary = {}

func is_active(id: String, day: int) -> bool:
	if not active.has(id): return false
	var until = int(active[id].until)
	return until==NO_END or day<until

func days_left(id: String, day: int) -> int:
	if not is_active(id,day): return 0
	var until = int(active[id].until)
	return NO_END if until==NO_END else until-day

# Whether the action can start (or renew) today. Returns "" when it can,
# otherwise the reason for the player.
func blocker(id: String, day: int, coins: int, fame: float, level: int) -> String:
	var entry = MarketingContent.action(id)
	if entry.is_empty(): return "no existe"
	if entry.get("hidden",false): return "no disponible"
	var needs: Dictionary = entry.get("requires",{})
	if level<int(needs.get("level",1)): return "desde el nivel %d" % int(needs.get("level",1))
	if fame<float(needs.get("fame",0)): return "necesita %d de fama" % int(needs.get("fame",0))
	if is_active(id,day) and str(entry.cost_period)!="monthly": return "ya está en marcha"
	if coins<int(entry.get("cost",0)): return "te faltan monedas"
	return ""

# Starts the action today, or renews a monthly one for another period from
# its current end. Returns the coins to charge.
func start(id: String, day: int) -> int:
	var entry = MarketingContent.action(id)
	var days = int(entry.get("days",0))
	var from = day
	if is_active(id,day) and int(active[id].until)!=NO_END: from = int(active[id].until)
	active[id] = {"started":int(active.get(id,{}).get("started",day)) if is_active(id,day) else day,"until":from+days if days>0 else NO_END}
	return int(entry.get("cost",0))

func stop(id: String):
	active.erase(id)

# Drops what ended before `day`; returns their ids.
func expire(day: int) -> Array:
	var ended: Array = []
	for id in active.keys():
		if not is_active(id,day): ended.append(id)
	for id in ended: active.erase(id)
	ended.sort()
	return ended

# Coins owed this morning by actions paid daily.
func daily_cost(day: int) -> Dictionary:
	var result = {}
	for id in active.keys():
		var entry = MarketingContent.action(id)
		if is_active(id,day) and str(entry.get("cost_period",""))=="daily": result[id] = int(entry.get("cost",0))
	return result

func _sum(day: int, field: String) -> float:
	var total = 0.0
	for id in active.keys():
		if is_active(id,day): total += float(MarketingContent.action(id).get(field,0.0))
	return total

func fame_per_day(day: int) -> float:
	return _sum(day,"fame_per_day")

func street_appeal(day: int) -> float:
	return _sum(day,"street_appeal")

func prospects_per_day(day: int) -> int:
	return roundi(_sum(day,"prospects_per_day"))

# Personality traits the extra prospects lean toward.
func prospect_traits(day: int) -> Array:
	var traits: Array = []
	for id in active.keys():
		if not is_active(id,day): continue
		for name in MarketingContent.action(id).get("prospect_traits",[]):
			if not traits.has(name): traits.append(name)
	return traits

func join_multiplier(day: int) -> float:
	var result = 1.0
	for id in active.keys():
		if is_active(id,day): result = maxf(result,float(MarketingContent.action(id).get("join_multiplier",1.0)))
	return result

# Share of the fee charged on a member's first month.
func first_charge(day: int) -> float:
	var result = 1.0
	for id in active.keys():
		if is_active(id,day): result = minf(result,float(MarketingContent.action(id).get("first_charge",1.0)))
	return result

func music(day: int) -> bool:
	for id in active.keys():
		if is_active(id,day) and bool(MarketingContent.action(id).get("music",false)): return true
	return false

func to_dict() -> Dictionary:
	return {"active":active.duplicate(true)}

func from_dict(data):
	active = {}
	if not data is Dictionary: return
	var saved = data.get("active",{})
	if not saved is Dictionary: return
	var known = MarketingContent.ids()
	for id in saved:
		var record = saved[id]
		if not known.has(str(id)) or not record is Dictionary: continue
		var until = int(record.get("until",NO_END))
		active[str(id)] = {"started":maxi(0,int(record.get("started",0))),"until":until if until>=0 else NO_END}
