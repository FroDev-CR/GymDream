extends RefCounted

# Cosmetic inventory: what the player owns and what is equipped in each slot.
# Cosmetics only change looks; the simulation never reads this state.

const Content = preload("res://scripts/content.gd")

const Pieles = preload("res://scripts/pieles.gd")
var disenos := {}
var estilos := {}

func elegir(pieza: String, id: String):
	if id.is_empty(): estilos.erase(pieza)
	elif disenos.has(id): estilos[pieza] = id

func acabado(pieza: String) -> String:
	return estilos.get(pieza,"")

var owned: Dictionary = {}
var equipped: Dictionary = {}

signal partida_reiniciada

func reset():
	partida_reiniciada.emit()
	disenos.clear()
	estilos.clear()
	owned = {}
	equipped = {}

func owns(id: String) -> bool:
	return owned.has(id)

func clave(slot: String, planta: int) -> String:
	return slot+"@1" if planta==1 and slot in ["wall","floor"] else slot

func is_equipped(id: String, planta := 0) -> bool:
	var item = Content.cosmetic(id)
	return not item.is_empty() and equipped.get(clave(item.slot,planta),"")==id

# Empty string when the purchase is allowed, otherwise the reason shown to the player.
func purchase_block(id: String, level: int, coins: int) -> String:
	var item = Content.cosmetic(id)
	if item.is_empty(): return "Ese artículo no existe."
	if owns(id): return "Ya es tuyo."
	if str(item.currency)!="coins": return "Disponible más adelante."
	if int(item.level)>level: return "Se desbloquea en el nivel "+str(item.level)+" del gimnasio."
	if coins<int(item.price): return "Te faltan "+str(int(item.price)-coins)+" monedas."
	return ""

func add(id: String):
	if not Content.cosmetic(id).is_empty(): owned[id] = true

func equip(id: String, planta := 0) -> bool:
	if not owns(id): return false
	equipped[clave(Content.cosmetic(id).slot,planta)] = id
	return true

func unequip(slot: String, planta := 0):
	equipped.erase(clave(slot,planta))

# Color of the cosmetic equipped in `slot`, or `fallback` when none is.
func color_for(slot: String, fallback: Color, planta := 0) -> Color:
	var id = str(equipped.get(clave(slot,planta),""))
	return Color(Content.cosmetic(id).color) if not id.is_empty() else fallback

func to_dict() -> Dictionary:
	return {"owned":owned.keys(),"equipped":equipped,"disenos":disenos.keys(),"estilos":estilos.duplicate()}

func from_dict(saved):
	reset()
	if not saved is Dictionary: return
	if saved.get("disenos") is Array:
		for id in saved.disenos:
			if id is String and id!="" and Pieles.FICHAS.has(id): disenos[id] = true
	if saved.get("estilos") is Dictionary:
		for pieza in saved.estilos:
			var id = saved.estilos[pieza]
			if id is String and pieza is String: elegir(pieza,id)
	var saved_owned = saved.get("owned",[])
	if saved_owned is Array:
		for id in saved_owned: add(str(id))
	var saved_equipped = saved.get("equipped",{})
	if saved_equipped is Dictionary:
		for slot in saved_equipped:
			var id = str(saved_equipped[slot])
			if owns(id) and str(slot) in [Content.cosmetic(id).slot,clave(Content.cosmetic(id).slot,1)]: equipped[str(slot)] = id

func grant(id: String) -> bool:
	if owns(id) or Content.cosmetic(id).is_empty(): return false
	add(id)
	return true
