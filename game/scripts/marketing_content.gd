extends RefCounted

# Marketing actions (docs/plan-v2.md, 5.2). Static data: adding an action is
# adding an entry; the marketing panel lists whatever is here.
#
# cost_period: "once" (paid when started), "daily" (paid every morning while
# on) or "monthly" (paid when started and on each renewal).
# days: how long it lasts once started; 0 = until switched off.
# fame_per_day: fame added each closed day while active.
# prospects_per_day: extra day pass visitors; prospect_traits biases who
#   comes (personality traits >= PROSPECT_TRAIT_MIN).
# join_multiplier: visitors are this much likelier to sign up.
# first_charge: share of the fee charged on a member's first month.
# street_appeal: added to the club's street front while active.
# music: plays music outside (arrival mood, passers-by).
# requires: minimum fame and level.
# hidden: started by the game (an influencer's buzz), not listed in the panel.

const PROSPECT_TRAIT_MIN = 0.5

const ACTIONS = [
	{"id":"social","name":"Campaña en redes","blurb":"Una semana de publicaciones. Más fama y llegan curiosos y amantes de la música.","cost":120,"cost_period":"once","days":7,"fame_per_day":1.2,"prospects_per_day":1,"prospect_traits":["music","novelty"],"requires":{"fame":0,"level":1}},
	{"id":"promo","name":"Promo primer mes","blurb":"Durante 14 días el primer mes cuesta la mitad: se anota más gente.","cost":0,"cost_period":"once","days":14,"join_multiplier":1.5,"first_charge":0.5,"requires":{"fame":0,"level":1}},
	{"id":"billboard","name":"Cartel alquilado","blurb":"Un cartel en la avenida por un mes. Suma fama y hace más atractivo el frente.","cost":300,"cost_period":"monthly","days":28,"fame_per_day":0.6,"street_appeal":3.0,"requires":{"fame":15,"level":2}},
	{"id":"titan_buzz","name":"Efecto Tomás Titán","blurb":"Después de su publicación llega gente nueva cada día.","cost":0,"cost_period":"once","days":7,"prospects_per_day":2,"hidden":true,"requires":{"fame":0,"level":1}},
	{"id":"music","name":"Música afuera","blurb":"Parlantes en la vereda: la gente mira y los que aman la música llegan de mejor humor.","cost":15,"cost_period":"daily","days":0,"fame_per_day":0.4,"music":true,"requires":{"fame":0,"level":1}}
]

static func action(id: String) -> Dictionary:
	for entry in ACTIONS:
		if entry.id==id: return entry
	return {}

static func ids() -> Array:
	return ACTIONS.map(func(entry): return str(entry.id))

# Actions the player can start from the panel.
static func listed() -> Array:
	return ACTIONS.filter(func(entry): return not entry.get("hidden",false))

# "120 monedas", "300 por mes", "15 por día" or "Gratis".
static func cost_text(entry: Dictionary) -> String:
	var cost = int(entry.get("cost",0))
	if cost<=0: return "Gratis"
	match str(entry.get("cost_period","once")):
		"daily": return "%d por día" % cost
		"monthly": return "%d por mes" % cost
	return "%d monedas" % cost
