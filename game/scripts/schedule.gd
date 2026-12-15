extends RefCounted

# Builds each day's appointments from the base week, the gym's reputation,
# client loyalty and the clients unlocked so far. Every random choice comes
# from a RandomNumberGenerator seeded with the saved game seed plus the day,
# so a server can rebuild the exact same schedule.

const Content = preload("res://scripts/content.gd")
const Personalities = preload("res://scripts/personalities.gd")
const Mood = preload("res://scripts/mood.gd")
const MarketingContent = preload("res://scripts/marketing_content.gd")
const LOW_LOYALTY = 25
const HIGH_LOYALTY = 75
const SKIP_CHANCE = 0.4

# Deterministic value in [0,1) for a named decision.
static func roll(seed: int, key: String) -> float:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(seed)+"|"+key)
	return rng.randf()

static func loyalty_of(progress: Dictionary, id: String) -> int:
	return int(progress.get(id,{}).get("loyalty",50))

# Day of the week a loyal client adds an extra visit.
static func bonus_day(seed: int, week_number: int, id: String) -> int:
	return mini(6,int(roll(seed,"bonus:%d:%s" % [week_number,id])*7.0))

static func build(seed: int, week_number: int, week_day: int, reputation: float, level: int, progress: Dictionary) -> Array:
	var key = "%d:%d" % [week_number,week_day]
	var count = Content.appointments_for(reputation)
	var schedule: Array = []
	var booked = {}
	var base: Array = Content.WEEK[week_day]
	for i in range(mini(count,base.size())):
		var entry: Dictionary = base[i].duplicate()
		booked[entry.id] = true
		if loyalty_of(progress,entry.id)<LOW_LOYALTY and roll(seed,"skip:"+key+":"+entry.id)<SKIP_CHANCE:
			entry.skipped = true
		schedule.append(entry)
	var extras: Array = []
	for profile in Content.people_for_level(level):
		var id = str(profile.id)
		if booked.has(id) or loyalty_of(progress,id)<HIGH_LOYALTY: continue
		if bonus_day(seed,week_number,id)!=week_day: continue
		extras.append(_extra_entry(seed,key,id,"loyal"))
		booked[id] = true
	var wanted = maxi(0,count-base.size())
	var attempt = 0
	while wanted>0 and attempt<12:
		var pool: Array = []
		for profile in Content.people_for_level(level):
			if not booked.has(str(profile.id)): pool.append(str(profile.id))
		if pool.is_empty(): break
		var id = pool[mini(pool.size()-1,int(roll(seed,"extra:%s:%d" % [key,attempt])*pool.size()))]
		extras.append(_extra_entry(seed,key,id,"new"))
		booked[id] = true
		wanted -= 1
		attempt += 1
	for i in range(mini(extras.size(),Content.EXTRA_SLOTS.size())):
		extras[i].at = Content.EXTRA_SLOTS[i]
		schedule.append(extras[i])
	schedule.sort_custom(func(a,b): return float(a.at)<float(b.at))
	return schedule

static func _extra_entry(seed: int, key: String, id: String, reason: String) -> Dictionary:
	var machine = "bike" if roll(seed,"machine:"+key+":"+id)<0.6 else "treadmill"
	var amenity = "drink" if roll(seed,"amenity:"+key+":"+id)<0.5 else "snack"
	return {"id":id,"at":0.0,"machine":machine,"amenity":amenity,"extra":reason}

# --- Members' week (docs/plan-v2.md, 3.6 and 4.3) ---

# Day pass visitors per day: fame and level bring them.
static func prospects_for(fame: float, level: int) -> int:
	return maxi(0,floori(0.3+fame/18.0+0.25*float(level)))

# Weekdays a member trains: always the same ones for fixed personalities,
# a fresh pick every week for the rest.
static func training_days(seed: int, week_number: int, id: String, personality: Dictionary) -> Array:
	var key = "days:%s" % id if personality.get("fixed",false) else "days:%d:%s" % [week_number,id]
	var order: Array = range(7)
	var rolls = {}
	for day in order: rolls[day] = roll(seed,key+":"+str(day))
	order.sort_custom(func(a,b): return rolls[a]<rolls[b])
	var days = order.slice(0,clampi(int(personality.get("days",3)),1,7))
	days.sort()
	return days

# Today's appointments from the members' weekly patterns and moods, plus
# day pass visitors. `roster` is Members.roster (active and former).
# `draw` = {"traffic":foot traffic 0..2,"prospects":extra visitors from
# campaigns,"traits":personality traits those extra visitors lean to}.
static func build_members(seed: int, week_number: int, week_day: int, level: int, fame: float, progress: Dictionary, roster: Dictionary, draw: Dictionary = {}) -> Array:
	var key = "%d:%d" % [week_number,week_day]
	var schedule: Array = []
	var ids: Array = roster.keys()
	ids.sort()
	for id in ids:
		var record: Dictionary = roster[id]
		if not record.get("active",false): continue
		var personality = Personalities.get_personality(str(record.personality))
		var mood = float(progress.get(id,{}).get("mood",Content.person(id).mood))
		var reason = ""
		if week_day in training_days(seed,week_number,id,personality):
			if roll(seed,"go:"+key+":"+id)<Mood.attend_chance(mood): reason = "member"
		elif loyalty_of(progress,id)>=HIGH_LOYALTY and bonus_day(seed,week_number,id)==week_day:
			reason = "loyal"
		if reason.is_empty(): continue
		schedule.append(_member_entry(seed,key,id,personality,mood,reason))
	var pool: Array = []
	for profile in Content.people_for_level(level):
		if not roster.has(str(profile.id)) or (not roster[profile.id].get("active",false) and profile.id in draw.get("retornos",[])):
			pool.append(str(profile.id))
	var regular = roundi(prospects_for(fame,level)*clampf(float(draw.get("traffic",1.0)),0.0,2.0))
	regular = maxi(regular,int(draw.get("apertura",0)))
	if not draw.get("retornos",[]).is_empty() and schedule.is_empty(): regular = maxi(1,regular)
	var extra = maxi(0,int(draw.get("prospects",0)))
	for i in range(mini(regular+extra,pool.size())):
		var choices: Array = pool
		if i>=regular: choices = _leaning(pool,draw.get("traits",[]))
		elif draw.get("apertura",0)>0:
			var nuevos = pool.filter(func(id): return not progress.has(id))
			if not nuevos.is_empty(): choices = nuevos
		var index = mini(choices.size()-1,int(roll(seed,"prospect:%s:%d" % [key,i])*choices.size()))
		var id = str(choices[index])
		pool.erase(id)
		var personality = Personalities.get_personality(Personalities.of_profile(Content.person(id)))
		schedule.append(_member_entry(seed,key,id,personality,float(Content.person(id).mood),"new"))
	schedule.sort_custom(func(a,b): return float(a.at)<float(b.at))
	for i in range(1,schedule.size()):
		if float(schedule[i].at)<=float(schedule[i-1].at): schedule[i].at = float(schedule[i-1].at)+0.5
	return schedule

# Prospects whose personality is strong in any of `traits`; the whole pool
# when nobody is.
static func _leaning(pool: Array, traits: Array) -> Array:
	if traits.is_empty(): return pool
	var result: Array = []
	for id in pool:
		var personality = Personalities.get_personality(Personalities.of_profile(Content.person(str(id))))
		for name in traits:
			if float(personality.get(name,0.0))>=MarketingContent.PROSPECT_TRAIT_MIN:
				result.append(id)
				break
	return result if not result.is_empty() else pool

static func _member_entry(seed: int, key: String, id: String, personality: Dictionary, mood: float, reason: String) -> Dictionary:
	var slot: Array = Personalities.SLOTS.get(str(personality.get("slot","midday")),Personalities.SLOTS.midday)
	var at = lerpf(float(slot[0]),float(slot[1]),roll(seed,"at:"+key+":"+id))
	var machine = "treadmill"
	for kind in personality.get("exercises",[]):
		if str(kind) in ["treadmill","bike","rower","dumbbells","press"]:
			machine = str(kind)
			break
	var amenity = "drink" if roll(seed,"amenity:"+key+":"+id)<0.5 else "snack"
	var entry = {"id":id,"at":snappedf(at,0.1),"machine":machine,"amenity":amenity,"routine":Mood.routine_length(int(personality.get("routine",3)),mood)}
	if reason!="member": entry.extra = reason
	return entry

