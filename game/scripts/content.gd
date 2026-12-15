extends RefCounted

# Prices and scores are prototype balance values, not real-world product claims.
const BIKES = [
	{"id":"kora","name":"Kora Inicio","price":120,"comfort":45,"quality":40,"reliability":55},
	{"id":"nexo","name":"Nexo Urban","price":240,"comfort":62,"quality":58,"reliability":72},
	{"id":"vertice","name":"Vértice Pro","price":420,"comfort":79,"quality":77,"reliability":87},
	{"id":"aster","name":"Aster Élite","price":680,"comfort":94,"quality":92,"reliability":96}
]

# Rowing machine stats; its price lives in FURNITURE like every non-bike item.
const ROWER = {"id":"remo","name":"Remo Aire","comfort":70,"quality":88,"reliability":84}

# Roble strength equipment. Free weights barely wear, so reliability is high;
# the bench press scores higher on routine quality than the dumbbells.
const DUMBBELLS = {"id":"mancuernas","name":"Estación de mancuernas","comfort":64,"quality":72,"reliability":93}
const PRESS = {"id":"press","name":"Press de banca","comfort":60,"quality":84,"reliability":90}

# Placed machines that clients train on and that wear down with use.
# Codex: caminadoras adicionales, con la misma huella que la inicial.
const TREADMILL = {"id":"treadmill","name":"Caminadora Senda","comfort":66,"quality":72,"reliability":80}
# Codex: las familias corresponden al filtro de la tienda.
const FUERZA = {
	"jalon":{"name":"Jalón al pecho","familia":5,"comfort":63,"quality":66,"reliability":73},
	"polea":{"name":"Remo en polea","familia":5,"comfort":65,"quality":71,"reliability":80},
	"pectoral":{"name":"Pec deck","familia":5,"comfort":67,"quality":74,"reliability":78},
	"triceps":{"name":"Polea de tríceps","familia":5,"comfort":60,"quality":68,"reliability":76},
	"peso_muerto":{"name":"Peso muerto","familia":6,"comfort":57,"quality":65,"reliability":88},
	"sumo":{"name":"Peso muerto sumo","familia":6,"comfort":61,"quality":70,"reliability":89},
	"rumano":{"name":"Peso muerto rumano","familia":6,"comfort":59,"quality":67,"reliability":85},
	"sentadilla":{"name":"Sentadilla Smith","familia":7,"comfort":64,"quality":80,"reliability":86},
	"extension":{"name":"Extensión de piernas","familia":7,"comfort":64,"quality":70,"reliability":79},
	"femoral":{"name":"Curl femoral","familia":7,"comfort":66,"quality":72,"reliability":78},
	"prensa":{"name":"Prensa de piernas","familia":7,"comfort":69,"quality":81,"reliability":85},
	"inclinado":{"name":"Press inclinado","familia":8,"comfort":59,"quality":72,"reliability":85},
	"plano":{"name":"Press con mancuernas","familia":8,"comfort":56,"quality":65,"reliability":86},
	"militar":{"name":"Press de hombros","familia":8,"comfort":62,"quality":73,"reliability":86},
}
const GAMAS = ["Inicio","Pro","Élite"]
const MODELOS = ["","pro","elite"]
const MACHINE_KINDS = ["bike","rower","dumbbells","press","treadmill","jalon","polea","pectoral","triceps","peso_muerto","sumo","rumano","sentadilla","extension","femoral","prensa","inclinado","plano","militar"]
# Name used in reviews ("la bicicleta", "la caminadora", "la máquina de remo").
const MACHINE_NAMES = {"jalon":"estación de jalón al pecho","polea":"estación de remo en polea","pectoral":"estación de pec deck","triceps":"estación de polea de tríceps","peso_muerto":"estación de peso muerto","sumo":"estación de peso muerto sumo","rumano":"estación de peso muerto rumano","sentadilla":"estación de sentadilla smith","extension":"estación de extensión de piernas","femoral":"estación de curl femoral","prensa":"estación de prensa de piernas","inclinado":"estación de press inclinado","plano":"estación de press con mancuernas","militar":"estación de press de hombros","bike":"bicicleta","rower":"máquina de remo","treadmill":"caminadora","dumbbells":"estación de mancuernas","press":"banca de press"}
# Clients who switch to the rower whenever a usable one is installed.
const ROWER_FANS = ["mateo","diego","bruno","ines","tomas","rocio"]
# Clients who prefer free weights: they switch to the equipment when a usable
# one is installed and keep their scheduled machine, without complaint, when
# there is none. Checked after the rower.
const STRENGTH_FANS = {"press":["elias","joaquin","ana"],"dumbbells":["camila","valeria","sofia"]}

# Construction units are 0.5 m square. The footprint is the occupied grid
# area; scale keeps each rendered model inside that area.
const FURNITURE = {
	# Codex: espacio de trabajo con el asiento y las piezas móviles.
	"jalon":{"name":FUERZA.jalon.name,"price":310,"size":Vector2i(3,4),"origin":Vector2i(-1,-2),"scale":Vector3.ONE},
	"polea":{"name":FUERZA.polea.name,"price":385,"size":Vector2i(3,4),"origin":Vector2i(-1,-2),"scale":Vector3.ONE},
	"pectoral":{"name":FUERZA.pectoral.name,"price":440,"size":Vector2i(4,4),"origin":Vector2i(-2,-2),"scale":Vector3.ONE},
	"triceps":{"name":FUERZA.triceps.name,"price":265,"size":Vector2i(3,4),"origin":Vector2i(-1,-2),"scale":Vector3.ONE},
	"peso_muerto":{"name":FUERZA.peso_muerto.name,"price":210,"size":Vector2i(5,3),"origin":Vector2i(-2,-1),"scale":Vector3.ONE},
	"sumo":{"name":FUERZA.sumo.name,"price":315,"size":Vector2i(5,3),"origin":Vector2i(-2,-1),"scale":Vector3.ONE},
	"rumano":{"name":FUERZA.rumano.name,"price":275,"size":Vector2i(4,3),"origin":Vector2i(-2,-1),"scale":Vector3.ONE},
	"sentadilla":{"name":FUERZA.sentadilla.name,"price":565,"size":Vector2i(5,4),"origin":Vector2i(-2,-2),"scale":Vector3.ONE},
	"extension":{"name":FUERZA.extension.name,"price":375,"size":Vector2i(3,4),"origin":Vector2i(-1,-2),"scale":Vector3.ONE},
	"femoral":{"name":FUERZA.femoral.name,"price":395,"size":Vector2i(3,4),"origin":Vector2i(-1,-2),"scale":Vector3.ONE},
	"prensa":{"name":FUERZA.prensa.name,"price":595,"size":Vector2i(4,5),"origin":Vector2i(-2,-2),"scale":Vector3.ONE},
	"inclinado":{"name":FUERZA.inclinado.name,"price":350,"size":Vector2i(4,4),"origin":Vector2i(-2,-2),"scale":Vector3.ONE},
	"plano":{"name":FUERZA.plano.name,"price":185,"size":Vector2i(4,4),"origin":Vector2i(-2,-2),"scale":Vector3.ONE},
	"militar":{"name":FUERZA.militar.name,"price":330,"size":Vector2i(3,4),"origin":Vector2i(-1,-2),"scale":Vector3.ONE},
	# Codex: ocupan la pared y comparten el piso con los muebles.
	"reloj":{"name":"Reloj de pared","price":95,"size":Vector2i(1,3),"origin":Vector2i(0,-1),"scale":Vector3.ONE},
	"letrero":{"name":"Letrero del club","price":80,"size":Vector2i(1,4),"origin":Vector2i(0,-2),"scale":Vector3.ONE},
	# Codex: los muebles de serie también se pueden reponer.
	"bench":{"name":"Banca plana","price":150,"size":Vector2i(2,4),"origin":Vector2i(-1,-2),"scale":Vector3.ONE},
	"rack":{"name":"Estante de pesas","price":125,"size":Vector2i(3,1),"origin":Vector2i(-1,0),"scale":Vector3.ONE},
	"water":{"name":"Dispensador de agua","price":85,"size":Vector2i.ONE,"origin":Vector2i.ZERO,"scale":Vector3.ONE},
	# Codex: módulos de medio metro, cada tramo se puede editar por separado.
	"door":{"name":"Puerta automática","price":55,"size":Vector2i(3,1),"origin":Vector2i(-1,0),"bounds":Vector2(1.5,0.18),"scale":Vector3.ONE,"metres":"1,5 × 0,18 m"},
	"partition":{"name":"Pared interior","price":12,"size":Vector2i.ONE,"origin":Vector2i.ZERO,"bounds":Vector2(0.5,0.18),"scale":Vector3.ONE,"metres":"0,5 × 0,18 m"},
	"glass_wall":{"name":"Ventanal","price":20,"size":Vector2i.ONE,"origin":Vector2i.ZERO,"bounds":Vector2(0.5,0.18),"scale":Vector3.ONE,"metres":"0,5 × 0,18 m"},
	# Codex: cabina accesible por la puerta del frente.
	"bathroom":{"name":"Baño individual","price":240,"size":Vector2i(3,3),"origin":Vector2i(-1,-1),"bounds":Vector2(1.49,1.5),"scale":Vector3.ONE,"metres":"1,5 × 1,5 m"},
	# Codex: equipo comprable por unidad.
	"treadmill":{"name":"Caminadora Senda","price":360,"size":Vector2i(3,5),"origin":Vector2i(-1,-2),"bounds":Vector2(1.15,2.25),"scale":Vector3.ONE,"metres":"1,15 × 2,25 m"},
	# Codex: calidad de los espejos para la rutina de los clientes.
	"wall_mirror":{"name":"Espejo de pared","mirror":true,"mirror_quality":6,"price":145,"size":Vector2i(1,3),"origin":Vector2i(0,-1),"bounds":Vector2(0.08,1.46),"scale":Vector3.ONE,"metres":"0,08 × 1,46 m"},
	"mirror":{"mirror":true,"mirror_quality":4,"name":"Espejo de pie","price":90,"size":Vector2i(1,3),"origin":Vector2i(0,-1),"bounds":Vector2(0.42,1.46),"scale":Vector3.ONE,"metres":"0,42 × 1,46 m"},
	"desk":{"name":"Escritorio","price":160,"size":Vector2i(4,2),"origin":Vector2i(-2,-1),"bounds":Vector2(1.96,0.89),"scale":Vector3.ONE,"metres":"1,96 × 0,89 m"},
	"bike":{"name":"Bicicleta","size":Vector2i(2,3),"origin":Vector2i(0,-2),"bounds":Vector2(0.92,1.32),"scale":Vector3.ONE,"metres":"0,9 × 1,3 m"},
	"rower":{"name":"Remo","price":520,"size":Vector2i(2,4),"origin":Vector2i(0,-3),"bounds":Vector2(0.62,1.9),"scale":Vector3.ONE,"metres":"0,6 × 1,9 m"},
	"dumbbells":{"name":"Estación de mancuernas","price":280,"size":Vector2i(4,3),"origin":Vector2i(-2,-1),"bounds":Vector2(1.6,1.45),"scale":Vector3.ONE,"metres":"1,6 × 1,5 m"},
	"press":{"name":"Press de banca","price":380,"size":Vector2i(4,3),"origin":Vector2i(-2,-1),"bounds":Vector2(1.9,1.4),"scale":Vector3.ONE,"metres":"1,9 × 1,4 m"},
	"drink":{"name":"Bebidas","price":100,"size":Vector2i(1,2),"origin":Vector2i(0,-1),"bounds":Vector2(0.48,0.65),"scale":Vector3(0.6,1,1),"metres":"0,5 × 0,7 m"},
	"snack":{"name":"Snacks","price":90,"size":Vector2i(1,2),"origin":Vector2i(0,-1),"bounds":Vector2(0.48,0.65),"scale":Vector3(0.6,1,1),"metres":"0,5 × 0,7 m"},
	"plant":{"name":"Planta","price":35,"size":Vector2i(1,1),"origin":Vector2i.ZERO,"bounds":Vector2(0.45,0.45),"scale":Vector3(0.7,1,0.7),"metres":"0,5 × 0,5 m"},
	"stool":{"name":"Banco","price":25,"size":Vector2i(1,1),"origin":Vector2i.ZERO,"bounds":Vector2(0.46,0.43),"scale":Vector3(0.72,1,0.72),"metres":"0,5 × 0,5 m"}
}

# Starting floor fixtures use the same construction grid as purchased items.
const FIXTURES = {
	"club_mirror":{"name":"Espejo inicial","size":Vector2i(1,3),"origin":Vector2i(0,-1),"center":Vector3(-3.75,0,-1.75),"height":1.8},
	"treadmill":{"name":"Caminadora inicial","size":Vector2i(3,5),"origin":Vector2i(-1,-2),"center":Vector3(-1.65,0,-0.95),"height":0.85},
	"bench":{"name":"Banca inicial","size":Vector2i(2,4),"origin":Vector2i(-1,-2),"center":Vector3(1.0,0,-1.0),"height":0.55},
	"reception":{"name":"Recepción","size":Vector2i(4,2),"origin":Vector2i(-2,-1),"center":Vector3(-2.9,0,1.75),"height":0.85},
	"water":{"name":"Dispensador de agua","size":Vector2i(1,1),"origin":Vector2i.ZERO,"center":Vector3(-3.54,0,-0.17),"height":0.8},
	"rack":{"name":"Pesas","size":Vector2i(3,1),"origin":Vector2i(-1,0),"center":Vector3(2.65,0,-2.3),"height":0.7},
	"plant_left":{"name":"Planta del local","size":Vector2i.ONE,"origin":Vector2i.ZERO,"center":Vector3(-3.48,0,-2.48),"height":0.55},
	"plant_right":{"name":"Planta del local","size":Vector2i.ONE,"origin":Vector2i.ZERO,"center":Vector3(3.47,0,-2.4),"anchor":Vector2i(15,1),"height":0.55}
}

# Pieces that come with a purchase (the stairs with the second floor). They
# are placed and moved like fixtures but only exist once bought.
const STRUCTURES = {
	"stairs":{"name":"Escaleras","size":Vector2i(2,5),"origin":Vector2i(0,-2),"bounds":Vector2(1.0,2.5),"center":Vector3(3.5,0,0.25),"anchor":Vector2i(14,6),"height":3.1}
}

# Coins earned per completed visit (before the score bonus) and per amenity sale.
const VISIT_PAY = {"bike":18,"rower":20,"treadmill":15,"dumbbells":16,"press":19}
const AMENITY_SALE = {"drink":9,"snack":11}

# Gym level requirements: completed visits and current reputation.
# Levels never go down once reached. Prototype balance values.
const LEVELS = [
	{"visits":0,"reputation":0.0},
	{"visits":15,"reputation":52.0},
	{"visits":45,"reputation":58.0},
	{"visits":90,"reputation":64.0},
	{"visits":150,"reputation":70.0},
	# La campaña empieza con tramos cortos y crece hasta 110 visitas por nivel.
	{"visits":188,"reputation":71.0},
	{"visits":229,"reputation":71.0},
	{"visits":273,"reputation":72.0},
	{"visits":320,"reputation":72.0},
	{"visits":370,"reputation":73.0},
	{"visits":423,"reputation":74.0},
	{"visits":479,"reputation":74.0},
	{"visits":538,"reputation":75.0},
	{"visits":600,"reputation":75.0},
	{"visits":665,"reputation":76.0},
	{"visits":733,"reputation":77.0},
	{"visits":804,"reputation":77.0},
	{"visits":878,"reputation":78.0},
	{"visits":955,"reputation":78.0},
	{"visits":1035,"reputation":79.0},
	{"visits":1118,"reputation":80.0},
	{"visits":1204,"reputation":80.0},
	{"visits":1293,"reputation":81.0},
	{"visits":1385,"reputation":81.0},
	{"visits":1480,"reputation":82.0},
	{"visits":1578,"reputation":83.0},
	{"visits":1679,"reputation":83.0},
	{"visits":1783,"reputation":84.0},
	{"visits":1890,"reputation":84.0},
	{"visits":2000,"reputation":85.0}
]
const MAX_LEVEL = 30
const NIVEL_SALON = 15
const NIVEL_ENTRENADOR = 1
const MAX_NIVEL_EQUIPO = 5

# Catalog entries (bike model or furniture kind) and the gym level that unlocks them.

# Codex: caminadora comprable desde el segundo nivel.
const UNLOCK_LEVEL = {"jalon":2,"polea":3,"pectoral":3,"triceps":2,"peso_muerto":1,"sumo":2,"rumano":2,"sentadilla":4,"extension":3,"femoral":3,"prensa":4,"inclinado":2,"plano":1,"militar":2,"treadmill":2,"kora":1,"drink":1,"plant":1,"stool":1,"snack":2,"nexo":2,"dumbbells":2,"vertice":3,"press":3,"aster":4,"rower":5}

static func unlock_level(kind: String, model_id: String = "kora") -> int:
	var base = int(UNLOCK_LEVEL.get(model_id if kind=="bike" else kind,1))
	return mini(MAX_NIVEL_EQUIPO,base+gama(kind,model_id))

# Display names of the catalog entries a level unlocks.
static func unlocks_at(level: int) -> PackedStringArray:
	var names = PackedStringArray()
	if level==NIVEL_ENTRENADOR: names.append("Entrenador personal")
	if level==NIVEL_SALON: names.append("Salón de eventos · Piso 3")
	for key in UNLOCK_LEVEL:
		if int(UNLOCK_LEVEL[key])!=level: continue
		names.append(str(FURNITURE[key].name) if FURNITURE.has(key) else str(bike(key).name))
	return names

# Cosmetics change only looks: they never touch satisfaction, reputation or
# weekly scores. "currency" is "coins" today; any other value is reserved for
# a future on-chain shop and cannot be bought yet.
const COSMETIC_SLOTS = ["upholstery","wall","floor","uniform","sign"]
const COSMETIC_SLOT_NAMES = {"upholstery":"Banca","wall":"Pared","floor":"Piso","uniform":"Vale","sign":"Cartel"}
const COSMETICS = [
	{"id":"tapiz_mostaza","slot":"upholstery","name":"Tapicería mostaza","price":203,"currency":"coins","level":1,"color":"c99a3e"},
	{"id":"tapiz_noche","slot":"upholstery","name":"Tapicería azul noche","price":297,"currency":"coins","level":1,"color":"34476b"},
	{"id":"tapiz_coral","slot":"upholstery","name":"Tapicería coral","price":405,"currency":"coins","level":2,"color":"e0705c"},
	{"id":"tapiz_musgo","slot":"upholstery","name":"Tapicería musgo","price":608,"currency":"coins","level":3,"color":"5e806e"},
	{"id":"tapiz_lila","slot":"upholstery","name":"Tapicería lila","price":1215,"currency":"coins","level":5,"color":"bba6cc"},
	{"id":"pared_salvia","slot":"wall","name":"Pared salvia","price":338,"currency":"coins","level":1,"color":"cfdcc4"},
	{"id":"pared_polvo","slot":"wall","name":"Pared azul polvo","price":473,"currency":"coins","level":2,"color":"cad8e0"},
	{"id":"pared_terracota","slot":"wall","name":"Pared terracota suave","price":540,"currency":"coins","level":3,"color":"e9c3a9"},
	{"id":"pared_marfil","slot":"wall","name":"Pared marfil","price":810,"currency":"coins","level":4,"color":"f2e9d5"},
	{"id":"pared_oliva","slot":"wall","name":"Pared oliva","price":1080,"currency":"coins","level":5,"color":"a0b08b"},
	{"id":"piso_bambu","slot":"floor","name":"Piso de bambú","price":608,"currency":"coins","level":2,"color":"dcc58e","grain":true},
	{"id":"piso_marmol","slot":"floor","name":"Piso de mármol cálido","price":810,"currency":"coins","level":3,"color":"e9e1d3","grain":false},
	{"id":"piso_salvia","slot":"floor","name":"Piso salvia","price":1148,"currency":"coins","level":5,"color":"aebfa9","grain":false},
	{"id":"piso_rosa","slot":"floor","name":"Piso rosa arcilla","price":878,"currency":"coins","level":3,"color":"ebc2bb","grain":false},
	{"id":"piso_pizarra","slot":"floor","name":"Piso pizarra","price":1013,"currency":"coins","level":4,"color":"a0aab6","grain":false},
	{"id":"uniforme_coral","slot":"uniform","name":"Uniforme coral","price":243,"currency":"coins","level":1,"color":"d9806b"},
	{"id":"uniforme_marino","slot":"uniform","name":"Uniforme marino","price":351,"currency":"coins","level":2,"color":"3e5878"},
	{"id":"uniforme_dorado","slot":"uniform","name":"Uniforme dorado","price":945,"currency":"coins","level":4,"color":"c9a24a"},
	{"id":"uniforme_salvia","slot":"uniform","name":"Uniforme salvia","price":594,"currency":"coins","level":3,"color":"86a693"},
	{"id":"uniforme_lila","slot":"uniform","name":"Uniforme lila","price":1148,"currency":"coins","level":5,"color":"b894b4"},
	{"id":"cartel_dorado","slot":"sign","name":"Letrero dorado","price":405,"currency":"coins","level":1,"color":"b8913c"},
	{"id":"cartel_neon","slot":"sign","name":"Letrero neón","price":1215,"currency":"coins","level":5,"color":"ff5f8f","glow":true},
	{"id":"cartel_cobre","slot":"sign","name":"Letrero cobre","price":878,"currency":"coins","level":3,"color":"bc7a56"},
	{"id":"cartel_bosque","slot":"sign","name":"Letrero bosque","price":540,"currency":"coins","level":2,"color":"477666"},
	{"id":"cartel_cielo","slot":"sign","name":"Letrero cielo","price":1013,"currency":"coins","level":4,"color":"6ba6b8"}
]

static func cosmetic(id: String) -> Dictionary:
	for item in COSMETICS:
		if item.id==id: return item
	return {}

static func cosmetics_in(slot: String) -> Array:
	var result = []
	for item in COSMETICS:
		if item.slot==slot: result.append(item)
	result.sort_custom(func(a,b): return int(a.level)<int(b.level) or (int(a.level)==int(b.level) and int(a.price)<int(b.price)))
	return result

# Single source for purchase prices: bikes by model, everything else by kind.
static func gama(kind: String, modelo: String) -> int:
	return maxi(MODELOS.find(modelo),0) if kind!="bike" and kind in MACHINE_KINDS else 0

static func nombre_equipo(kind: String,modelo: String) -> String:
	if kind=="bike": return bike(modelo).name
	return FURNITURE[kind].name+" · "+GAMAS[gama(kind,modelo)]

# Tarifas previas al balance de la tienda. El desgaste y la factura del taller
# no dependen de las ofertas ni de la nueva escala de precios.
const TARIFA_ORIGINAL = {"jalon":370,"polea":420,"pectoral":460,"triceps":320,"peso_muerto":260,"sumo":330,"rumano":290,"sentadilla":580,"extension":410,"femoral":430,"prensa":620,"inclinado":370,"plano":230,"militar":360}

static func base_taller(kind: String, modelo: String) -> int:
	if kind=="bike": return int(bike(modelo).price)
	var valor = TARIFA_ORIGINAL.get(kind,FURNITURE[kind].price)
	return por_gama(valor,gama(kind,modelo),1.65,2.55)

static func por_gama(valor: int,grado: int,pro: float,elite: float) -> int:
	if grado==0: return valor
	return roundi(valor*(pro if grado==1 else elite)/5.0)*5

static func price(kind: String, model_id: String = "kora") -> int:
	if kind=="bike": return roundi(bike(model_id).price*1.35)
	var precio = int(FURNITURE.get(kind,{}).get("price",0))
	var grado = gama(kind,model_id)
	return roundi(por_gama(precio,grado,1.45,2.10)*1.35) if kind in MACHINE_KINDS else precio

# Comfort, quality and reliability of a placed machine.
static func machine_stats(kind: String, model_id: String = "kora") -> Dictionary:
	if kind=="bike": return bike(model_id)
	var base = FUERZA.get(kind,{"rower":ROWER,"press":PRESS,"dumbbells":DUMBBELLS,"treadmill":TREADMILL}.get(kind,{}))
	var grado = gama(kind,model_id)
	if grado==0: return base
	var perfil = base.duplicate()
	perfil.name = nombre_equipo(kind,model_id)
	for campo in ["comfort","quality","reliability"]:
		perfil[campo] = roundi(lerpf(float(base[campo]),100.0,0.45 if grado==1 else 0.85))
	return perfil

static func machine_name(kind: String) -> String:
	return str(MACHINE_NAMES.get(kind,"máquina"))

static func construction_spec(kind: String) -> Dictionary:
	if FIXTURES.has(kind): return FIXTURES[kind]
	if STRUCTURES.has(kind): return STRUCTURES[kind]
	return FURNITURE.get(kind,{})

static func footprint(kind: String, anchor: Vector2i, turns: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var spec: Dictionary = construction_spec(kind)
	if spec.is_empty(): return result
	var size: Vector2i = spec.size
	for y in range(size.y):
		for x in range(size.x):
			var offset = Vector2i(x,y)+spec.origin
			if size.x!=size.y:
				for n in range(posmod(turns,4)): offset = Vector2i(-offset.y,offset.x)
			result.append(anchor+offset)
	return result

static func dimensions(kind: String, turns: int) -> Vector2:
	var spec = construction_spec(kind)
	var bounds: Vector2 = spec.get("bounds",Vector2(spec.size)*0.5)
	return Vector2(bounds.y,bounds.x) if posmod(turns,2)==1 else bounds

static func tile_size(kind: String, turns: int) -> Vector2i:
	var size: Vector2i = construction_spec(kind).size
	return Vector2i(size.y,size.x) if posmod(turns,2)==1 else size

const PEOPLE = [
	{"id":"sofia","name":"Sofía","trait":"Constante","patience":20,"mood":72,"wait":0.23,"comfort":0.27,"quality":0.22,"amenity":0.18,"shirt":"dd957d","pants":"62618a","skin":"bc8767"},
	{"id":"mateo","name":"Mateo","trait":"Competitivo","patience":15,"mood":68,"wait":0.19,"comfort":0.13,"quality":0.38,"amenity":0.20,"shirt":"e9e1d0","pants":"617988","skin":"916247"},
	{"id":"lucia","name":"Lucía","trait":"Impaciente","patience":10,"mood":62,"wait":0.39,"comfort":0.19,"quality":0.18,"amenity":0.14,"shirt":"d67d70","pants":"536d79","skin":"d5a17e"},
	{"id":"diego","name":"Diego","trait":"Metódico","patience":22,"mood":70,"wait":0.25,"comfort":0.17,"quality":0.31,"amenity":0.17,"shirt":"78949b","pants":"4e596d","skin":"a97353"},
	{"id":"camila","name":"Camila","trait":"Sociable","patience":18,"mood":76,"wait":0.18,"comfort":0.27,"quality":0.15,"amenity":0.30,"shirt":"b784ad","pants":"665e79","skin":"c88b67"},
	{"id":"bruno","name":"Bruno","trait":"Exigente","patience":14,"mood":59,"wait":0.24,"comfort":0.27,"quality":0.32,"amenity":0.17,"shirt":"6a8b77","pants":"4c5b50","skin":"80563f"},
	{"id":"valeria","name":"Valeria","trait":"Principiante","patience":24,"mood":67,"wait":0.14,"comfort":0.41,"quality":0.17,"amenity":0.28,"shirt":"e8ad75","pants":"746384","skin":"e0ae8b"},
	{"id":"elias","name":"Elías","trait":"Práctico","patience":19,"mood":64,"wait":0.31,"comfort":0.17,"quality":0.28,"amenity":0.24,"shirt":"7b9bb8","pants":"53596b","skin":"b37c5a"},
	{"id":"ines","name":"Inés","trait":"Perseverante","patience":26,"mood":74,"wait":0.17,"comfort":0.24,"quality":0.34,"amenity":0.25,"shirt":"d98993","pants":"6b6a80","skin":"bb8061"},
	{"id":"noa","name":"Noa","trait":"Curiosa","patience":17,"mood":71,"wait":0.23,"comfort":0.25,"quality":0.20,"amenity":0.32,"shirt":"81a58e","pants":"5b6977","skin":"d4a585"},
	# Clients unlocked by gym level; they fill extra daily slots.
	{"id":"ana","name":"Ana","trait":"Madrugadora","patience":21,"mood":70,"wait":0.26,"comfort":0.22,"quality":0.26,"amenity":0.20,"shirt":"c9a66b","pants":"5d6a73","skin":"c48f6d","unlock":2},
	{"id":"tomas","name":"Tomás","trait":"Fan del cardio","patience":16,"mood":66,"wait":0.22,"comfort":0.16,"quality":0.40,"amenity":0.16,"shirt":"5f8fa3","pants":"464f5c","skin":"9a6a4c","unlock":3},
	{"id":"rocio","name":"Rocío","trait":"Atleta","patience":13,"mood":69,"wait":0.24,"comfort":0.18,"quality":0.42,"amenity":0.12,"shirt":"c26f5c","pants":"4f5a66","skin":"a87256","unlock":4},
	{"id":"joaquin","name":"Joaquín","trait":"Veterano","patience":28,"mood":73,"wait":0.15,"comfort":0.33,"quality":0.27,"amenity":0.22,"shirt":"8c8a6e","pants":"5a5648","skin":"d1a07e","unlock":5},
	# Codex: socios potenciales con planes propios en planes_socios.gd.
	{"id":"irene","name":"Irene","trait":"Madrugadora","patience":21,"mood":70,"wait":0.26,"comfort":0.22,"quality":0.26,"amenity":0.2,"shirt":"466e96","pants":"444351","skin":"ca9163","unlock":2,"femenino":true},
	{"id":"nico","name":"Nico","trait":"Competitivo","patience":15,"mood":68,"wait":0.19,"comfort":0.13,"quality":0.38,"amenity":0.2,"shirt":"2c7570","pants":"343e4c","skin":"d6a282","unlock":2},
	{"id":"abril","name":"Abril","trait":"Sociable","patience":18,"mood":76,"wait":0.18,"comfort":0.27,"quality":0.15,"amenity":0.3,"shirt":"785987","pants":"514962","skin":"c28e6e","unlock":3,"femenino":true},
	{"id":"saul","name":"Saúl","trait":"Metódico","patience":22,"mood":70,"wait":0.25,"comfort":0.17,"quality":0.31,"amenity":0.17,"shirt":"e1b453","pants":"345164","skin":"834d38","unlock":3},
	{"id":"mara","name":"Mara","trait":"Atleta","patience":13,"mood":69,"wait":0.24,"comfort":0.18,"quality":0.42,"amenity":0.12,"shirt":"38535b","pants":"a95156","skin":"dc9c78","unlock":4,"femenino":true},
	{"id":"oscar","name":"Óscar","trait":"Veterano","patience":28,"mood":73,"wait":0.15,"comfort":0.33,"quality":0.27,"amenity":0.22,"shirt":"9f4941","pants":"404956","skin":"c69068","unlock":5},
	# Guests: influencers the player books (influencers.gd). Never in the
	# prospect pool, never members.
	{"id":"luli","name":"Luli Entrena","trait":"Sociable","patience":18,"mood":76,"wait":0.18,"comfort":0.27,"quality":0.15,"amenity":0.30,"shirt":"e39aa6","pants":"4f4a63","skin":"c79473","unlock":GUEST_UNLOCK,"guest":true},
	{"id":"titan","name":"Tomás Titán","trait":"Atleta","patience":13,"mood":69,"wait":0.24,"comfort":0.18,"quality":0.42,"amenity":0.12,"shirt":"2f3d3a","pants":"3c4452","skin":"8e5f43","unlock":GUEST_UNLOCK,"guest":true}
]
# Guests never unlock as regular clients.
const GUEST_UNLOCK = 999

static func is_guest(id: String) -> bool:
	for profile in PEOPLE:
		if profile.id==id: return bool(profile.get("guest",false))
	return false

static func people_for_level(level: int) -> Array:
	var result = []
	for profile in PEOPLE:
		if int(profile.get("unlock",1))<=level: result.append(profile)
	return result

static func people_unlocked_at(level: int) -> PackedStringArray:
	var names = PackedStringArray()
	for profile in PEOPLE:
		if int(profile.get("unlock",1))==level: names.append(str(profile.name))
	return names

# Daily appointments by reputation: 4 base, up to 7 when it is excellent.
const APPOINTMENT_TIERS = [[80.0,7],[70.0,6],[60.0,5],[35.0,4]]
const MIN_APPOINTMENTS = 3
# Extra visits are slotted between the base appointments.
const EXTRA_SLOTS = [20.0,38.0,58.0]

static func appointments_for(reputation: float) -> int:
	for tier in APPOINTMENT_TIERS:
		if reputation>=float(tier[0]): return int(tier[1])
	return MIN_APPOINTMENTS

const DAYS = ["Lunes","Martes","Miércoles","Jueves","Viernes","Sábado","Domingo"]

# `at` is elapsed seconds in a 96-second simulated day (06:00–22:00).
const WEEK = [
	[
		{"id":"sofia","at":12.0,"machine":"treadmill","amenity":"drink"},
		{"id":"mateo","at":28.0,"machine":"bike","amenity":"snack"},
		{"id":"lucia","at":47.0,"machine":"bike","amenity":"drink"},
		{"id":"diego","at":70.0,"machine":"treadmill","amenity":"snack"}
	],
	[
		{"id":"camila","at":12.0,"machine":"bike","amenity":"drink"},
		{"id":"bruno","at":28.0,"machine":"bike","amenity":"snack"},
		{"id":"valeria","at":47.0,"machine":"treadmill","amenity":"drink"},
		{"id":"elias","at":70.0,"machine":"treadmill","amenity":"snack"}
	],
	[
		{"id":"ines","at":12.0,"machine":"bike","amenity":"drink"},
		{"id":"noa","at":28.0,"machine":"bike","amenity":"snack"},
		{"id":"sofia","at":47.0,"machine":"treadmill","amenity":"drink"},
		{"id":"mateo","at":70.0,"machine":"bike","amenity":"snack"}
	],
	[
		{"id":"diego","at":12.0,"machine":"treadmill","amenity":"drink"},
		{"id":"lucia","at":28.0,"machine":"bike","amenity":"snack"},
		{"id":"valeria","at":47.0,"machine":"bike","amenity":"drink"},
		{"id":"bruno","at":70.0,"machine":"treadmill","amenity":"snack"}
	],
	[
		{"id":"camila","at":12.0,"machine":"bike","amenity":"snack"},
		{"id":"elias","at":28.0,"machine":"treadmill","amenity":"drink"},
		{"id":"ines","at":47.0,"machine":"bike","amenity":"drink"},
		{"id":"noa","at":70.0,"machine":"bike","amenity":"snack"}
	],
	[
		{"id":"mateo","at":12.0,"machine":"bike","amenity":"drink"},
		{"id":"sofia","at":28.0,"machine":"treadmill","amenity":"snack"},
		{"id":"camila","at":47.0,"machine":"bike","amenity":"drink"},
		{"id":"valeria","at":70.0,"machine":"treadmill","amenity":"snack"}
	],
	[
		{"id":"bruno","at":12.0,"machine":"bike","amenity":"drink"},
		{"id":"diego","at":28.0,"machine":"treadmill","amenity":"snack"},
		{"id":"elias","at":47.0,"machine":"bike","amenity":"drink"},
		{"id":"ines","at":70.0,"machine":"bike","amenity":"snack"}
	]
]

static func bike(model_id: String) -> Dictionary:
	for item in BIKES:
		if item.id==model_id: return item
	return BIKES[0]

static func person(id: String) -> Dictionary:
	for item in PEOPLE:
		if item.id==id: return item
	return PEOPLE[0]

static func clock(at: float) -> String:
	var total = 360+int(at/96.0*960.0)
	return "%02d:%02d" % [total/60,total%60]
