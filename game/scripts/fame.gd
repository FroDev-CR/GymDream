extends RefCounted

# Fame: how many people know the club, 0..100 (docs/plan-v2.md, 5.1).
# Reputation is how good it feels inside; fame is how far the word goes.
# Pure rules, updated once when each day closes.

const START = 10.0
const CEILING_BASE = 35.0
const CEILING_PER_REPUTATION = 0.65
const STREET_WEIGHT = 0.05
const HAPPY_WEIGHT = 0.15
const BAD_WEIGHT = 0.25
const DECAY = 0.03
const OVER_CEILING_PULL = 0.2
# Visits that count as a happy or a bad word of mouth.
const HAPPY_SCORE = 75
const BAD_SCORE = 40

# Fame the club's reputation can hold; above it, fame slides back.
static func ceiling(reputation: float) -> float:
	return CEILING_BASE+CEILING_PER_REPUTATION*clampf(reputation,0.0,100.0)

# What the day added before decay: campaigns, the street front and word of
# mouth. `day` = {"happy":n,"bad":n}.
static func contribution(campaign_fame: float, street_appeal: float, day: Dictionary) -> float:
	return campaign_fame+street_appeal*STREET_WEIGHT+HAPPY_WEIGHT*float(day.get("happy",0))-BAD_WEIGHT*float(day.get("bad",0))

# Fame after closing a day.
static func next_value(fame: float, reputation: float, campaign_fame: float, street_appeal: float, day: Dictionary) -> float:
	var over = maxf(0.0,fame-ceiling(reputation))
	var value = fame+contribution(campaign_fame,street_appeal,day)-DECAY*fame-over*OVER_CEILING_PULL
	return clampf(value,0.0,100.0)

static func empty_day() -> Dictionary:
	return {"happy":0,"bad":0}

# Counts one scored visit into the day's word of mouth.
static func count_visit(day: Dictionary, score: int) -> Dictionary:
	var result = day.duplicate()
	if score>=HAPPY_SCORE: result.happy = int(result.get("happy",0))+1
	elif score<BAD_SCORE: result.bad = int(result.get("bad",0))+1
	return result

static func clean_day(saved) -> Dictionary:
	if not saved is Dictionary: return empty_day()
	return {"happy":maxi(0,int(saved.get("happy",0))),"bad":maxi(0,int(saved.get("bad",0)))}

# Word for the fame bar.
static func describe(value: float) -> String:
	if value>=70.0: return "Famoso en la ciudad"
	if value>=45.0: return "Conocido"
	if value>=20.0: return "Se habla del club"
	return "Poco conocido"
