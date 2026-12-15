extends RefCounted

# One outfit per personality (docs/plan-v2.md, 3.8): a model style for men,
# shirt, pants and shoes in the approved matte palette. Colors only: the
# Quaternius meshes stay as they are. The 14 named clients keep their own
# shirt and pants and take the style and shoes of their personality;
# generated people (prospects, passers-by) wear the whole outfit.

const CREAM = "f2e6cf"
const WOOD = "a0714f"
const GRAPHITE = "3a3d44"
const TEAL = "388c86"
const CORAL = "d78067"
const SAGE = "8fa98a"
const LAVENDER = "7184b1"
const MUSTARD = "d4a24c"
const WHITE = "f2efe6"

# style: one of Visitor.MALE_MODELS (women use the one female model).
const ALL = {
	"constante":{"style":"casual","shirt":TEAL,"pants":GRAPHITE,"shoes":WHITE},
	"competitivo":{"style":"punk","shirt":CORAL,"pants":GRAPHITE,"shoes":GRAPHITE},
	"impaciente":{"style":"beach","shirt":MUSTARD,"pants":"4e596d","shoes":WHITE},
	"metodico":{"style":"hoodie","shirt":SAGE,"pants":"4e596d","shoes":GRAPHITE},
	"sociable":{"style":"beach","shirt":LAVENDER,"pants":CREAM,"shoes":WHITE},
	"exigente":{"style":"hoodie","shirt":GRAPHITE,"pants":"5a4636","shoes":GRAPHITE},
	"principiante":{"style":"casual","shirt":CREAM,"pants":LAVENDER,"shoes":WHITE},
	"practico":{"style":"hoodie","shirt":WOOD,"pants":GRAPHITE,"shoes":"e7e2d6"},
	"perseverante":{"style":"casual","shirt":"4f7a74","pants":GRAPHITE,"shoes":"e7e2d6"},
	"curiosa":{"style":"beach","shirt":"c9a1c4","pants":SAGE,"shoes":WHITE},
	"madrugadora":{"style":"casual","shirt":"e9c46a","pants":"62618a","shoes":WHITE},
	"cardio":{"style":"punk","shirt":TEAL,"pants":CORAL,"shoes":WHITE},
	"atleta":{"style":"punk","shirt":GRAPHITE,"pants":TEAL,"shoes":CORAL},
	"veterano":{"style":"hoodie","shirt":"7a8b6f","pants":"5a4636","shoes":GRAPHITE},
	"coqueta":{"style":"beach","shirt":CORAL,"pants":LAVENDER,"shoes":WHITE}
}

static func for_personality(id: String) -> Dictionary:
	return ALL.get(id,ALL.constante)

static func ids() -> Array:
	return ALL.keys()
