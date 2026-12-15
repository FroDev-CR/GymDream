extends RefCounted

const C = preload("res://scripts/content.gd")

# Bloques de entrenamiento por persona, en rotación. El objetivo del día se
# decide antes de consultar el inventario para no esconder equipo faltante.
const PLANES = {
	"sofia":["bike","plano","extension","prensa"],
	"mateo":["peso_muerto","inclinado","press","militar"],
	"lucia":["bike","triceps","polea"],
	"diego":["peso_muerto","rumano","femoral","sentadilla"],
	"camila":["bike","jalon","pectoral","plano"],
	"bruno":["plano","militar","inclinado","pectoral"],
	"valeria":["bike","dumbbells","extension"],
	"elias":["peso_muerto","sumo","prensa"],
	"ines":["plano","rumano","sentadilla","femoral"],
	"noa":["bike","militar","triceps","polea","sumo"],
	"ana":["jalon","dumbbells","polea","rower"],
	"tomas":["bike","rower","treadmill","prensa"],
	"rocio":["sumo","prensa","sentadilla","peso_muerto"],
	"joaquin":["press","polea","plano","rower"],
	"irene":["rumano","extension","femoral","prensa"],
	"nico":["jalon","militar","polea","triceps"],
	"abril":["pectoral","plano","inclinado","triceps"],
	"saul":["sumo","femoral","peso_muerto","rumano"],
	"mara":["sentadilla","prensa","extension","sumo"],
	"oscar":["rower","polea","jalon","press"]
}
# La prioridad afecta tanto a la nota como al motivo de la reseña.
const PRIORIDAD = {
	"equipo":["mateo","bruno","ines","nico","mara"],
	"espacio":["lucia","elias","rocio","oscar"],
	"orden":["diego","joaquin","saul"],
	"ambiente":["camila","noa","abril","valeria"],
	"limpieza":["sofia","ana","irene","tomas"]
}
const FRASES = {
	"equipo":"Vine por %s y no hay.",
	"espacio":"No encontré %s. Tuve que improvisar.",
	"orden":"Me faltó %s para seguir mi plan.",
	"ambiente":"Ojalá agreguen %s.",
	"limpieza":"Hoy me tocaba usar %s y no la encontré."
}

static func prioridad(id: String) -> String:
	for rasgo in PRIORIDAD:
		if id in PRIORIDAD[rasgo]: return rasgo
	return ""

static func objetivo(id: String,dia: int,nivel: int,cinta_inicial := false) -> String:
	var plan = PLANES.get(id,[]).filter(func(k): return C.unlock_level(k)<=nivel)
	# En un club nuevo alternan fuerza y cardio, incluso si solo han
	# desbloqueado una de sus estaciones favoritas.
	if nivel==1 and cinta_inicial: plan.append("treadmill")
	if plan.is_empty(): return ""
	return plan[posmod(dia+absi(hash(id)),plan.size())]

static func falta(g,kind: String) -> String:
	if not g._machines_of(kind).is_empty(): return ""
	var instaladas = g.decorations.filter(func(p): return p.kind==kind)
	if kind=="treadmill" and not g.retirados.has(kind): return "paso"
	if instaladas.is_empty(): return "ausente"
	if instaladas.all(func(p): return p.get("condition",100)<=20): return "averia"
	return "paso"

# Se observa la sala de la máquina utilizada al completar cada serie.
# Compartir borde es estar pegadas. Una casilla de paso ya las separa.
static func sala(g,c: Dictionary) -> Dictionary:
	var inicial = g._on_fixture_treadmill(c)
	var planta = int(c.machine_item.get("level",0))
	var celdas = g._fixture_cells("treadmill") if inicial else g._item_cells(c.machine_item)
	var borde = {}
	for celda in celdas:
		for paso in g.DIRECTIONS: borde[celda+paso] = true
	var decoracion = 0
	var vecinos = 0
	var mezcla = false
	var cardio = ["bike","rower","treadmill"]
	if planta==0:
		for id in ["plant_left","plant_right","club_mirror"]:
			if not g.retirados.has(id): decoracion += 1
		if not inicial and g._fixture_cells("treadmill").any(func(x): return borde.has(x)):
			vecinos += 1
			mezcla = c.preference not in cardio
	for p in g.decorations:
		if int(p.get("level",0))!=planta or p.get("uid",-1)==c.machine_item.get("uid",-2): continue
		if p.kind in ["plant","mirror","wall_mirror","letrero"]: decoracion += 1
		if p.kind not in C.MACHINE_KINDS: continue
		if g._item_cells(p).any(func(x): return borde.has(x)):
			vecinos += 1
			if (p.kind in cardio)!=(c.preference in cardio): mezcla = true
	return {"vecinos":vecinos,"mezcla":mezcla,"decoracion":decoracion}

static func evaluar(c: Dictionary,limpieza: int) -> Dictionary:
	var perfil = prioridad(c.id)
	var ajuste = 0
	var linea = ""
	var salas = c.get("salas",[])
	if not salas.is_empty():
		var juntas = salas.any(func(s): return s.vecinos>0)
		var mezcladas = salas.any(func(s): return s.mezcla)
		var vacia = salas.any(func(s): return s.decoracion==0)
		if vacia:
			ajuste -= 6 if perfil=="ambiente" else 2
			linea = "La sala está muy vacía. Le vendrían bien plantas o espejos."
		elif perfil=="ambiente" and salas.all(func(s): return s.decoracion>=2):
			ajuste += 3
			linea = "¡Qué linda la decoración! Da gusto venir a entrenar."
		if juntas:
			ajuste -= 7 if perfil=="espacio" else 3
			linea = "Las máquinas están pegadas. Dejen un pasillo entre ellas."
			if mezcladas:
				ajuste -= 5 if perfil=="orden" else 1
				if perfil!="espacio": linea = "Separaría las pesas de la zona de cardio."
		elif not vacia and perfil in ["espacio","orden"]:
			ajuste += 2
			linea = "Pude moverme entre equipos sin estorbar a nadie."
	# La simulación ya aplica la suciedad general. Solo se suma sensibilidad personal.
	if limpieza<90:
		if perfil=="limpieza":
			ajuste -= 5
			linea = "Me cuesta entrenar aquí. Hace falta limpiar la sala."
		elif ajuste>=0: linea = ""
	var motivo = c.get("falta","")
	if motivo!="":
		var k = c.objetivo
		var nombre = "la "+C.machine_name(k).replace("estación de ","máquina de ")
		var penalidad = 12 if perfil=="equipo" else 8
		if motivo=="ausente" and c.get("adaptacion",false): penalidad = ceili(penalidad*0.5)
		ajuste -= penalidad
		linea = FRASES[perfil]%nombre
		if motivo=="ausente" and c.get("adaptacion",false): linea = "Para mi próxima rutina me vendría bien "+nombre+"."
		if motivo=="averia": linea = "No pude usar %s. Necesita reparación."%nombre
		if motivo=="paso": linea = "Está bloqueado el acceso a %s."%nombre
	return {"puntos":clampi(ajuste,-20,4),"texto":linea}
