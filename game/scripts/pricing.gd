extends RefCounted

# How clients judge the monthly fee against what the club offers
# (docs/plan-v2.md, 4.2). Pure formulas.
#
# offer = {"machine_kinds":int, "avg_quality":0..100, "services":int,
#          "fame":0..100, "reputation":0..100}

const BASE_REFERENCE = 90.0
const PER_MACHINE_KIND = 19.0
const PER_QUALITY_POINT = 1.15
const PER_SERVICE = 10.0
const PER_FAME_POINT = 0.8
const PER_REPUTATION_POINT = 0.5
const JOIN_SCORE_CENTER = 62.0
const JOIN_SCORE_SPREAD = 9.5
const JOIN_PAIN_WEIGHT = 3.0
const LEAVE_MOOD = 30.0
const MAX_LEAVE_CHANCE = 0.9
const RAISE_MOOD_LOSS = 25.0

# What people think the club is worth per month.
static func reference_price(offer: Dictionary) -> float:
	return BASE_REFERENCE \
		+PER_MACHINE_KIND*float(offer.get("machine_kinds",0)) \
		+PER_QUALITY_POINT*maxf(0.0,float(offer.get("avg_quality",50.0))-50.0) \
		+PER_SERVICE*float(offer.get("services",0)) \
		+PER_FAME_POINT*float(offer.get("fame",0.0)) \
		+PER_REPUTATION_POINT*maxf(0.0,float(offer.get("reputation",50.0))-50.0)

# Highest fee a person accepts without complaint; price-sensitive people
# accept less.
static func tolerance(reference: float, price_sensitivity: float) -> float:
	return reference*maxf(0.90,1.25-0.5*clampf(price_sensitivity,0.0,1.0))

# 0 while the fee is within tolerance; 0.2 means 20 % over it.
static func pain(fee: float, tolerance_value: float) -> float:
	return maxf(0.0,fee/maxf(1.0,tolerance_value)-1.0)

static func sigmoid(x: float) -> float:
	return 1.0/(1.0+exp(-x))

# Chance that a visitor signs up after a trial visit scored `score`.
static func join_chance(score: float, pain_value: float, promo_multiplier: float = 1.0, sales: float = 50.0) -> float:
	var base = sigmoid((score-JOIN_SCORE_CENTER)/JOIN_SCORE_SPREAD-JOIN_PAIN_WEIGHT*pain_value)
	return clampf(base*promo_multiplier*(1.0+(sales-50.0)/250.0),0.0,1.0)

# Chance that a member cancels on their charge day.
static func leave_chance(mood: float, pain_value: float) -> float:
	if mood<LEAVE_MOOD: return 1.0
	return clampf(pain_value*0.85+maxf(0.0,(50.0-mood)/100.0),0.0,MAX_LEAVE_CHANCE)

# Mood change of a member when the fee goes from `old_fee` to `new_fee`.
static func fee_change_mood(old_pain: float,new_pain: float) -> float:
	# Cobrar por encima de la tolerancia cuesta ánimo. Volver al precio justo
	# solo recupera esa diferencia. Los pasos de 10 suman igual que un salto.
	return roundf(RAISE_MOOD_LOSS*minf(old_pain,1.0))-roundf(RAISE_MOOD_LOSS*minf(new_pain,1.0))
