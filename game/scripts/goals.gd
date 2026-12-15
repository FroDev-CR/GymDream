extends RefCounted

# Weekly goals and the weekly gym score. Pure rules: the simulation owns
# the state and calls these helpers.

const Schedule = preload("res://scripts/schedule.gd")
const ALWAYS = "visits"
const OPTIONAL = ["reputation","no_walkout","happy","amenity"]
const GOALS_PER_WEEK = 3
const HAPPY_SCORE = 80
const BASE_REWARD = 40
const REWARD_PER_LEVEL = 15

static func target_for(id: String, level: int, week_number: int = 1) -> int:
	var weeks = mini(maxi(0,week_number-1),8)
	match id:
		"visits": return mini(48,22+5*(level-1)+2*weeks)
		"reputation": return mini(92,56+4*(level-1)+2*weeks)
		"happy": return mini(40,5+3*level+2*weeks)
		"amenity": return mini(36,6+3*level+2*weeks)
	return 0

# Picks this week's goals: completed visits plus two others chosen from the seed.
static func pick(seed: int, week_number: int, level: int) -> Array:
	var ids = [ALWAYS]
	var pool = OPTIONAL.duplicate()
	while ids.size()<GOALS_PER_WEEK and not pool.is_empty():
		var index = mini(pool.size()-1,int(Schedule.roll(seed,"goal:%d:%d" % [week_number,ids.size()])*pool.size()))
		ids.append(pool[index])
		pool.remove_at(index)
	var result = []
	for id in ids:
		result.append({"id":id,"target":target_for(id,level,week_number),"progress":0,"done":false,"failed":false,"reward":BASE_REWARD+REWARD_PER_LEVEL*(level-1)+mini(40,maxi(0,week_number-1)*5)})
	return result

# Updates progress from the week's stats. Returns goals completed just now.
static func update(goals: Array, stats: Dictionary, reputation: float, week_over: bool) -> Array:
	var completed = []
	for goal in goals:
		if goal.done or goal.failed: continue
		match str(goal.id):
			"visits": goal.progress = int(stats.visits)
			"reputation": goal.progress = roundi(reputation)
			"happy": goal.progress = int(stats.happy)
			"amenity": goal.progress = int(stats.amenities)
			"no_walkout":
				goal.progress = int(stats.walkouts)
				if int(stats.walkouts)>0: goal.failed = true
				elif week_over: goal.done = true
				if goal.done: completed.append(goal)
				continue
		if int(goal.progress)>=int(goal.target):
			goal.done = true
			completed.append(goal)
	return completed

static func describe(goal: Dictionary) -> String:
	match str(goal.id):
		"visits": return "Completá %d visitas" % int(goal.target)
		"reputation": return "Llegá a reputación %d" % int(goal.target)
		"no_walkout": return "Ningún cliente se va sin entrenar"
		"happy": return "%d visitas con %d+ de satisfacción" % [int(goal.target),HAPPY_SCORE]
		"amenity": return "Vendé %d bebidas o snacks" % int(goal.target)
	return ""

static func empty_stats() -> Dictionary:
	return {"visits":0,"reviews":0,"score_total":0,"happy":0,"walkouts":0,"amenities":0}

# Weekly score: average satisfaction of every review times completed visits.
static func weekly_score(stats: Dictionary) -> int:
	if int(stats.reviews)==0: return 0
	return roundi(float(stats.score_total)/float(stats.reviews)*float(stats.visits))
