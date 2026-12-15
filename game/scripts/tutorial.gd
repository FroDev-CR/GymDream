extends RefCounted

# First-game tutorial: five steps, each finished by one game event.
# Skippable; once finished or skipped it is saved as completed.

const STEPS = [
	{"id":"buy_bike","event":"bike_chosen","title":"Comprá tu primera bicicleta","text":"Tocá Construir › Catálogo › Máquinas y elegí Colocar en la Kora Inicio."},
	{"id":"place_bike","event":"bike_placed","title":"Colocala en el piso","text":"Tocá el piso donde quepa la bicicleta. Si la cancelaste, volvé a elegirla en el Catálogo."},
	{"id":"watch_visit","event":"visit_done","title":"Mirá una visita","text":"Esperá a que un cliente entrene y se vaya. Con 2× pasa más rápido."},
	{"id":"read_review","event":"review_read","title":"Leé su opinión","text":"Tocá Opiniones, debajo del medidor de felicidad, para volver a leer lo que dijo el cliente."},
	{"id":"complete_goal","event":"goal_done","title":"Cumplí una meta","text":"Cada semana hay tres metas: miralas en Tu semana, bajo Opiniones. Al cumplir una verás un aviso con tu premio."}
]

var step = 0
var done = false

func reset():
	step = 0
	done = false

func current() -> Dictionary:
	return {} if done else STEPS[step]

func skip():
	done = true

# Advances when `event` finishes the current step. Returns true if it did.
func notify(event: String) -> bool:
	if done or STEPS[step].event!=event: return false
	step += 1
	if step>=STEPS.size():
		step = STEPS.size()-1
		done = true
	return true

# Jumps over steps the player has already achieved some other way.
func catch_up(has_bike: bool, goal_done: bool) -> bool:
	if done: return false
	var moved = false
	if has_bike and step<2:
		step = 2
		moved = true
	if goal_done and STEPS[step].id=="complete_goal":
		done = true
		moved = true
	return moved

func to_dict() -> Dictionary:
	return {"step":step,"done":done}

func from_dict(saved, played_before: bool):
	if not saved is Dictionary:
		step = 0
		done = played_before
		return
	step = clampi(int(saved.get("step",0)),0,STEPS.size()-1)
	done = bool(saved.get("done",false))
