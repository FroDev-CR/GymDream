extends RefCounted

# The 15 client personalities (docs/plan-v2.md, 3.1). Static data only.
#
# Weights: wait, comfort, quality, amenity (they add up to about 1).
# Traits, 0..1: price (price sensitivity), vanity (mirror), music, novelty.
# days: visits per week; fixed: always the same weekdays.
# routine: exercises per visit (3..6). slot: morning, midday or evening.
# exercises: preferred step kinds, in order of preference.
# speed: walking speed multiplier.

const SLOTS = {"morning":[2.0,30.0],"midday":[30.0,60.0],"evening":[60.0,90.0]}

const ALL = {
	"constante":{"name":"Constante","patience":20,"mood":72,"wait":0.23,"comfort":0.27,"quality":0.22,"amenity":0.18,"price":0.4,"vanity":0.3,"music":0.4,"novelty":0.2,"days":4,"fixed":false,"routine":4,"slot":"morning","exercises":["treadmill","bike","dumbbells"],"speed":1.0},
	"competitivo":{"name":"Competitivo","patience":15,"mood":68,"wait":0.19,"comfort":0.13,"quality":0.38,"amenity":0.20,"price":0.3,"vanity":0.5,"music":0.5,"novelty":0.3,"days":5,"fixed":false,"routine":5,"slot":"evening","exercises":["press","rower","bike"],"speed":1.1},
	"impaciente":{"name":"Impaciente","patience":10,"mood":62,"wait":0.39,"comfort":0.19,"quality":0.18,"amenity":0.14,"price":0.5,"vanity":0.2,"music":0.3,"novelty":0.2,"days":3,"fixed":false,"routine":3,"slot":"midday","exercises":["bike","treadmill"],"speed":1.2},
	"metodico":{"name":"Metódico","patience":22,"mood":70,"wait":0.25,"comfort":0.17,"quality":0.31,"amenity":0.17,"price":0.4,"vanity":0.1,"music":0.1,"novelty":0.0,"days":4,"fixed":true,"routine":5,"slot":"morning","exercises":["treadmill","rower","press"],"speed":1.0},
	"sociable":{"name":"Sociable","patience":18,"mood":76,"wait":0.18,"comfort":0.27,"quality":0.15,"amenity":0.30,"price":0.5,"vanity":0.5,"music":0.9,"novelty":0.5,"days":3,"fixed":false,"routine":3,"slot":"evening","exercises":["bike","dumbbells","mirror"],"speed":0.95},
	"exigente":{"name":"Exigente","patience":14,"mood":59,"wait":0.24,"comfort":0.27,"quality":0.32,"amenity":0.17,"price":0.2,"vanity":0.4,"music":0.3,"novelty":0.4,"days":4,"fixed":false,"routine":5,"slot":"evening","exercises":["rower","press","bike"],"speed":1.0},
	"principiante":{"name":"Principiante","patience":24,"mood":67,"wait":0.14,"comfort":0.41,"quality":0.17,"amenity":0.28,"price":0.7,"vanity":0.2,"music":0.5,"novelty":0.6,"days":2,"fixed":false,"routine":3,"slot":"midday","exercises":["treadmill","bike"],"speed":0.9},
	"practico":{"name":"Práctico","patience":19,"mood":64,"wait":0.31,"comfort":0.17,"quality":0.28,"amenity":0.24,"price":0.9,"vanity":0.1,"music":0.2,"novelty":0.1,"days":3,"fixed":false,"routine":4,"slot":"morning","exercises":["dumbbells","treadmill"],"speed":1.05},
	"perseverante":{"name":"Perseverante","patience":26,"mood":74,"wait":0.17,"comfort":0.24,"quality":0.34,"amenity":0.25,"price":0.4,"vanity":0.2,"music":0.3,"novelty":0.2,"days":5,"fixed":false,"routine":6,"slot":"evening","exercises":["rower","press","dumbbells","treadmill"],"speed":1.0},
	"curiosa":{"name":"Curiosa","patience":17,"mood":71,"wait":0.23,"comfort":0.25,"quality":0.20,"amenity":0.32,"price":0.5,"vanity":0.4,"music":0.6,"novelty":1.0,"days":3,"fixed":false,"routine":4,"slot":"midday","exercises":["bike","rower","dumbbells","press","treadmill"],"speed":1.0},
	"madrugadora":{"name":"Madrugadora","patience":21,"mood":70,"wait":0.26,"comfort":0.22,"quality":0.26,"amenity":0.20,"price":0.5,"vanity":0.2,"music":0.2,"novelty":0.2,"days":4,"fixed":false,"routine":4,"slot":"morning","exercises":["treadmill","dumbbells"],"speed":1.05},
	"cardio":{"name":"Fan del cardio","patience":16,"mood":66,"wait":0.22,"comfort":0.16,"quality":0.40,"amenity":0.16,"price":0.4,"vanity":0.2,"music":0.6,"novelty":0.3,"days":5,"fixed":false,"routine":4,"slot":"morning","exercises":["treadmill","bike","rower"],"speed":1.1},
	"atleta":{"name":"Atleta","patience":13,"mood":69,"wait":0.24,"comfort":0.18,"quality":0.42,"amenity":0.12,"price":0.2,"vanity":0.6,"music":0.4,"novelty":0.3,"days":6,"fixed":false,"routine":6,"slot":"evening","exercises":["press","rower","dumbbells","bike"],"speed":1.15},
	"veterano":{"name":"Veterano","patience":28,"mood":73,"wait":0.15,"comfort":0.33,"quality":0.27,"amenity":0.22,"price":0.6,"vanity":0.1,"music":0.1,"novelty":0.0,"days":3,"fixed":true,"routine":4,"slot":"morning","exercises":["press","dumbbells"],"speed":0.85},
	"coqueta":{"name":"Coqueta","patience":16,"mood":70,"wait":0.20,"comfort":0.30,"quality":0.18,"amenity":0.26,"price":0.5,"vanity":1.0,"music":0.7,"novelty":0.5,"days":3,"fixed":false,"routine":3,"slot":"evening","exercises":["mirror","dumbbells","bike"],"speed":1.0}
}

# Personality of each named client, from the trait in Content.PEOPLE.
const BY_TRAIT = {"Constante":"constante","Competitivo":"competitivo","Impaciente":"impaciente","Metódico":"metodico","Sociable":"sociable","Exigente":"exigente","Principiante":"principiante","Práctico":"practico","Perseverante":"perseverante","Curiosa":"curiosa","Madrugadora":"madrugadora","Fan del cardio":"cardio","Atleta":"atleta","Veterano":"veterano","Coqueta":"coqueta"}

static func get_personality(id: String) -> Dictionary:
	return ALL.get(id,ALL.constante)

static func for_trait(trait_name: String) -> String:
	return str(BY_TRAIT.get(trait_name,"constante"))

# Personality of a client profile (Content.PEOPLE entry or generated one).
static func of_profile(profile: Dictionary) -> String:
	if profile.has("personality"): return str(profile.personality)
	return for_trait(str(profile.get("trait","")))

static func ids() -> Array:
	return ALL.keys()
