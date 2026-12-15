extends RefCounted

# Limpieza del club (docs/plan-v2.md, 5.4): qué se ensucia y cuándo, quién
# limpia y cuánto pesa en las visitas y en la fama. Reglas puras: la
# simulación cobra y guarda; gym_care.gd elige el lugar de cada mancha y la
# muestra.
#
# El tiempo se mide en días con fracción: 3.5 es el mediodía del día 3.

const Schedule = preload("res://scripts/schedule.gd")

# Cuánto baja la limpieza cada mancha, sobre 100.
const PESO = {"charco":7.0,"pared":5.0,"maquina":6.0,"vomito":18.0}
const MAX_MANCHAS = 12
# El día se parte en tramos; en cada uno puede aparecer una mancha.
const TRAMOS_POR_DIA = 12
const RIESGO_BASE = 0.06
const RIESGO_POR_PERSONA = 0.09
const RIESGO_MAXIMO = 0.5
# Parte del riesgo que evita un servicio mensual con detalle perfecto.
const PREVENCION = 0.35
# El agua se seca sola; lo demás queda hasta que alguien lo limpie.
const DIAS_CHARCO = 2.0
# Un mareo es raro y nunca se repite pronto.
const DIAS_ENTRE_VOMITOS = 4.0
const PROBABILIDAD_VOMITO = 0.035
const MES = 28.0
# Desde aquí la limpieza no molesta a nadie.
const LIMPIO = 90.0
const RELUCIENTE = 95.0
const CASTIGO_VISITA = 0.2
const PREMIO_VISITA = 2.0
const SUCIO_FAMA = 50.0
const CASTIGO_FAMA = 0.03

# rapidez: cuánto tarda en cada mancha y en ir por la siguiente.
# detalle: cuánto de lo que limpia queda limpio a la primera.
const SERVICIOS = [
	{"id":"nelly","nombre":"Nelly","mensual":true,"precio":220,"rapidez":40,"detalle":45},
	{"id":"bruno","nombre":"Bruno","mensual":true,"precio":420,"rapidez":68,"detalle":72},
	{"id":"alma","nombre":"Alma","mensual":true,"precio":760,"rapidez":94,"detalle":96},
	{"id":"rapida","nombre":"Limpieza rápida","mensual":false,"precio":35,"rapidez":62,"detalle":60},
	{"id":"profunda","nombre":"Limpieza profunda","mensual":false,"precio":80,"rapidez":95,"detalle":97}
]

# {"uid","tipo","dia",...lugar}; el lugar lo pone la escena.
var manchas: Array = []
var siguiente_uid = 1
var ultimo_tramo = -1
var ultimo_vomito = -2.0
# Uno por mes y otro por un día: {"id","hasta"} y, el mensual, "renovar".
var mensual: Dictionary = {}
var por_dia: Dictionary = {}

static func servicio(id: String) -> Dictionary:
	for entry in SERVICIOS:
		if entry.id==id: return entry
	return {}

# Segundos que tarda en dejar una mancha y en empezar la siguiente.
static func segundos_por_mancha(rapidez: float) -> float:
	return lerpf(11.0,3.5,rapidez/100.0)

static func segundos_de_pausa(rapidez: float) -> float:
	return lerpf(85.0,6.0,rapidez/100.0)

func nivel() -> int:
	var total = 100.0
	for mancha in manchas: total -= float(PESO.get(str(mancha.tipo),5.0))
	return roundi(clampf(total,0.0,100.0))

func palabra() -> String:
	var n = nivel()
	if n>=RELUCIENTE: return "Impecable"
	if n>=75: return "Limpio"
	if n>=50: return "Descuidado"
	return "Sucio"

# Puntos que suma o resta la limpieza a una visita.
func puntos_visita() -> float:
	var n = float(nivel())
	if n>=LIMPIO: return PREMIO_VISITA if n>=RELUCIENTE and not mensual.is_empty() else 0.0
	return -(LIMPIO-n)*CASTIGO_VISITA

# Fama que cuesta cada día cerrar con el club sucio.
func fama_del_dia() -> float:
	return -maxf(0.0,SUCIO_FAMA-float(nivel()))*CASTIGO_FAMA

# Tipo de mancha que aparece al entrar en un tramo nuevo del día, o "".
func toca_mancha(seed: int, ahora: float, personas: int, hay_maquinas: bool) -> String:
	var tramo = floori(ahora*TRAMOS_POR_DIA)
	if tramo==ultimo_tramo: return ""
	var primero = ultimo_tramo<0
	ultimo_tramo = tramo
	if primero or manchas.size()>=MAX_MANCHAS: return ""
	var riesgo = minf(RIESGO_MAXIMO,RIESGO_BASE+RIESGO_POR_PERSONA*personas)
	if not mensual.is_empty(): riesgo *= 1.0-PREVENCION*float(servicio(str(mensual.id)).detalle)/100.0
	if Schedule.roll(seed,"mancha:%d" % tramo)>=riesgo: return ""
	var dado = Schedule.roll(seed,"tipo:%d" % tramo)
	if dado<0.42: return "charco"
	if dado<0.68 or not hay_maquinas: return "pared"
	return "maquina"

func toca_vomito(seed: int, ahora: float, id: String) -> bool:
	if ahora-ultimo_vomito<DIAS_ENTRE_VOMITOS: return false
	return Schedule.roll(seed,"vomito:%d:%s" % [floori(ahora),id])<PROBABILIDAD_VOMITO

func agregar(tipo: String, ahora: float, lugar: Dictionary) -> Dictionary:
	var mancha = lugar.duplicate()
	mancha.merge({"uid":siguiente_uid,"tipo":tipo,"dia":ahora},true)
	siguiente_uid += 1
	manchas.append(mancha)
	if tipo=="vomito": ultimo_vomito = ahora
	return mancha

func mancha(uid: int) -> Dictionary:
	for entry in manchas:
		if int(entry.uid)==uid: return entry
	return {}

func quitar(uid: int):
	manchas = manchas.filter(func(entry): return int(entry.uid)!=uid)

# Los charcos viejos se secan. Devuelve true si cambió algo.
func secar(ahora: float) -> bool:
	var antes = manchas.size()
	manchas = manchas.filter(func(entry): return entry.tipo!="charco" or ahora-float(entry.dia)<DIAS_CHARCO)
	return manchas.size()!=antes

# La pasada dejó limpia la mancha, o hace falta otra.
func queda_limpia(seed: int, uid: int, pasada: int, detalle: float) -> bool:
	return Schedule.roll(seed,"pasada:%d:%d" % [uid,pasada])<0.2+0.8*detalle/100.0

# --- Contratos ---

func activos() -> Array:
	var result = []
	for contrato in [mensual,por_dia]:
		if not contrato.is_empty(): result.append(str(contrato.id))
	return result

# Lo que cuesta contratarlo ahora: al cambiar de servicio mensual se
# descuentan los días que quedan pagados.
func precio(id: String, ahora: float) -> int:
	var entry = servicio(id)
	if entry.is_empty(): return 0
	if not entry.mensual or mensual.is_empty(): return int(entry.precio)
	var credito = float(servicio(str(mensual.id)).precio)*clampf((float(mensual.hasta)-ahora)/MES,0.0,1.0)
	return maxi(0,int(entry.precio)-floori(credito))

# "" si se puede contratar; si no, el motivo.
func bloqueo(id: String, ahora: float, coins: int) -> String:
	var entry = servicio(id)
	if entry.is_empty(): return "no existe"
	if id in activos(): return "ya está contratado"
	if not entry.mensual and not por_dia.is_empty(): return "ya hay una limpieza en marcha"
	if coins<precio(id,ahora): return "te faltan monedas"
	return ""

# Empieza el servicio y devuelve lo que se cobra.
func contratar(id: String, ahora: float) -> int:
	var costo = precio(id,ahora)
	if servicio(id).mensual: mensual = {"id":id,"hasta":ahora+MES,"renovar":true}
	else: por_dia = {"id":id,"hasta":ahora+1.0}
	return costo

# Cierra lo vencido y renueva el mes si alcanza. Devuelve
# {"cobro":monedas,"renovado":id o "","terminados":[{"id","sin_pago"}]}.
func vencer(ahora: float, coins: int) -> Dictionary:
	var result = {"cobro":0,"renovado":"","terminados":[]}
	if not por_dia.is_empty() and ahora>=float(por_dia.hasta):
		result.terminados.append({"id":por_dia.id,"sin_pago":false})
		por_dia = {}
	if mensual.is_empty() or ahora<float(mensual.hasta): return result
	var costo = int(servicio(str(mensual.id)).precio)
	if mensual.renovar and coins>=costo:
		mensual.hasta = float(mensual.hasta)+MES
		result.cobro = costo
		result.renovado = mensual.id
	else:
		result.terminados.append({"id":mensual.id,"sin_pago":bool(mensual.renovar)})
		mensual = {}
	return result

func gasto_mensual() -> int:
	return 0 if mensual.is_empty() or not mensual.renovar else int(servicio(str(mensual.id)).precio)

# --- Guardado ---

func to_dict() -> Dictionary:
	return {"stains":manchas.duplicate(true),"next_uid":siguiente_uid,"slot":ultimo_tramo,"last_sick":ultimo_vomito,"monthly":mensual.duplicate(),"daily":por_dia.duplicate()}

# Las partidas anteriores empiezan limpias y sin servicio.
func from_dict(data, ahora: float):
	manchas = []
	mensual = {}
	por_dia = {}
	siguiente_uid = 1
	ultimo_tramo = -1
	ultimo_vomito = ahora-2.0
	if not data is Dictionary: return
	ultimo_tramo = int(data.get("slot",-1))
	ultimo_vomito = minf(ahora,float(data.get("last_sick",ahora-2.0)))
	var guardadas = data.get("stains",[])
	if guardadas is Array:
		for entry in guardadas.slice(0,MAX_MANCHAS+3):
			if not entry is Dictionary or not PESO.has(str(entry.get("tipo",""))): continue
			var limpia = {"uid":siguiente_uid,"tipo":str(entry.tipo),"dia":minf(ahora,float(entry.get("dia",ahora))),"nivel":clampi(int(entry.get("nivel",0)),0,1)}
			for campo in ["x","y","z"]: limpia[campo] = float(entry.get(campo,0.0))
			if entry.has("lado"): limpia.lado = "Oeste" if str(entry.lado)=="Oeste" else "Norte"
			if entry.has("item"): limpia.item = int(entry.item)
			if limpia.tipo=="pared" and not limpia.has("lado"): continue
			if limpia.tipo=="maquina" and not limpia.has("item"): continue
			manchas.append(limpia)
			siguiente_uid += 1
	mensual = _contrato(data.get("monthly",{}),true,ahora+MES)
	por_dia = _contrato(data.get("daily",{}),false,ahora+1.0)

func _contrato(saved, es_mensual: bool, tope: float) -> Dictionary:
	if not saved is Dictionary: return {}
	var entry = servicio(str(saved.get("id","")))
	if entry.is_empty() or entry.mensual!=es_mensual: return {}
	var result = {"id":entry.id,"hasta":minf(tope,float(saved.get("hasta",0.0)))}
	if es_mensual: result.renovar = bool(saved.get("renovar",true))
	return result
