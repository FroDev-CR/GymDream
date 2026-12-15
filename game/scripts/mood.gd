extends RefCounted

# Mood and annoyance formulas (docs/plan-v2.md, 3.4 and 3.6). Pure.

const NOISE = 6.0
const CHARM_WEIGHT = 0.08
const MUSIC_BONUS = 4.0
const FAME_WEIGHT = 0.04
# Annoyance thresholds while queuing: a complaint, then giving up the step.
const COMPLAIN_AT = 0.5
const GIVE_UP_AT = 1.0
# Mood lost for giving up a step, times the wait weight.
const SKIP_MOOD = 6.0
# La presión de las filas aumenta gradualmente durante seis semanas.
const PRESSURE_WEEKS = 6
const PRESSURE_PER_WEEK = 0.06

# Mood a client brings today: their usual mood, a daily swing, the
# receptionist's charm, music outside and how famous the club is.
static func arrival_mood(mood: float, swing: float, charm: float, music: bool, music_taste: float, fame: float) -> float:
	var value = mood+(swing*2.0-1.0)*NOISE+(charm-50.0)*CHARM_WEIGHT+(fame-50.0)*FAME_WEIGHT
	if music: value += music_taste*MUSIC_BONUS
	return clampf(value,0.0,100.0)

# Annoyance gained per second in a queue: patience and good mood slow it.
static func annoyance_rate(patience: float, mood_today: float, week_number: int) -> float:
	var weeks = clampi(week_number-1,0,PRESSURE_WEEKS)
	var endurance = patience*(0.6+mood_today/125.0)*(1.0-weeks*PRESSURE_PER_WEEK)
	return 1.0/maxf(1.0,endurance)

# Chance that a member goes on one of their training days.
static func attend_chance(mood: float) -> float:
	return 0.92*clampf(0.45+mood/110.0,0.5,1.0)

# Exercises in today's routine: one more in a great mood, one less in a
# bad one.
static func routine_length(base: int, mood: float) -> int:
	var extra = 1 if mood>=80.0 else (-1 if mood<40.0 else 0)
	return clampi(base+extra,3,6)
