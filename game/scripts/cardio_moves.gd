extends RefCounted

# Posturas sentadas de la bici y el remo. Todo se mide sobre la máquina (su
# lado del usuario es +z y la consola queda en -z) y se pasa al espacio de la
# persona: las manos cierran sobre los agarres, la planta del pie queda sobre
# el pedal o el apoyo y el cuerpo descansa en el asiento, sea cual sea el
# modelo. Las piezas móviles (asiento y manillar del remo) siguen al cuerpo.

# Asientos: centro de su cara superior.
const ASIENTO = {"bike":Vector3(0,0.86,0.44),"row":Vector3(0,0.43,0.30)}
# Altura de la articulación de la cadera sobre el asiento.
const CADERA = {"bike":0.05,"row":0.07}

# Bici: agarres casi horizontales, uno a cada lado, y el eje de las bielas.
const AGARRE_BICI = Vector3(0.226,1.067,-0.26)
const BIELA = Vector3(0,0.42,0.16)
const LARGO_BIELA = 0.16
const PEDAL = 0.135
const INCLINACION = 0.64
# Punta del pie hacia abajo: abajo del giro menos, arriba más.
const PUNTA = 0.16

# Remo: dónde apoya la parte ancha del pie, hacia dónde mira el apoyo, el
# recorrido de la cadera y el del manillar.
const APOYO = Vector3(0.12,0.335,-0.36)
const APOYO_GIRO = 0.72
const CADERA_ADELANTE = 0.14
const CADERA_ATRAS = 0.54
const AGARRE_REMO = 0.19
const ALTO_MANILLAR = 0.66
const MANILLAR_LEJOS = -0.41
const MANILLAR_REPOSO = Vector3(0,0.55,-0.45)
const BRAZO = 0.375
const VUELTA = 2.5
const TIRON = 0.42

static func sentado(accion: String) -> bool:
	return ASIENTO.has(accion)

# Dónde va la persona, desde el centro de la máquina, para quedar sentada.
static func puesto(v, accion: String) -> Vector3:
	var asiento: Vector3 = ASIENTO[accion]
	return Vector3(asiento.x,asiento.y+CADERA[accion]-v.joint_height(),asiento.z)

static func pose(v, accion: String, fase: float):
	if accion=="bike": _bici(v,fase*6.0)
	elif accion=="row": _remo(v,fase)

# Punto de la máquina en el espacio de la persona, que mira hacia -z.
static func _en_persona(v, accion: String, punto: Vector3) -> Vector3:
	var p = punto-puesto(v,accion)
	return Vector3(-p.x,p.y,-p.z)

static func _bici(v, angulo: float):
	v._bend("Hips",INCLINACION*0.55)
	v._bend("Torso",INCLINACION*0.45)
	v._bend("Head",-0.5)
	for lado in [["L",1.0,0.0],["R",-1.0,PI]]:
		var giro = angulo+lado[2]
		var pedal = BIELA+Vector3(-lado[1]*PEDAL,cos(giro)*LARGO_BIELA,-sin(giro)*LARGO_BIELA)
		v.plant(lado[0],_en_persona(v,"bike",pedal)+Vector3(0,0.012,0),PUNTA+cos(giro)*0.1,Vector3(lado[1]*0.12,0.6,1))
		var agarre = AGARRE_BICI*Vector3(-lado[1],1,1)
		v.hold(lado[0],_en_persona(v,"bike",agarre),Vector3(-lado[1]*0.1,-0.5,0.8),Vector3(-lado[1],-0.45,0),0.9,Vector3(lado[1]*0.7,-1,-0.4))

# Avance de cada parte del cuerpo en la palada: primero empujan las piernas,
# luego abre la espalda y al final tiran los brazos; al volver, al revés.
static func palada(fase: float) -> Dictionary:
	var u = fposmod(fase/VUELTA,1.0)
	var d = u/TIRON if u<TIRON else 1.0-(u-TIRON)/(1.0-TIRON)
	return {"piernas":smoothstep(0.0,0.68,d),"espalda":smoothstep(0.3,0.9,d),"brazos":smoothstep(0.55,1.0,d)}

static func _remo(v, fase: float):
	var p = palada(fase)
	var cadera_z = lerpf(CADERA_ADELANTE,CADERA_ATRAS,p.piernas)
	v.slide(ASIENTO.row.z-cadera_z)
	var inclina = lerpf(0.34,-0.36,p.espalda)
	v._bend("Hips",inclina*0.6)
	v._bend("Torso",inclina*0.4)
	v._bend("Head",-0.2-inclina*0.5)
	for lado in [["L",1.0],["R",-1.0]]:
		v.plant(lado[0],_en_persona(v,"row",APOYO*Vector3(-lado[1],1,1)),-APOYO_GIRO,Vector3(lado[1]*0.14,1,0.4))
	var barra = _barra(v,p,cadera_z)
	for lado in [["L",1.0],["R",-1.0]]:
		var agarre = Vector3(-lado[1]*AGARRE_REMO,barra.y,barra.z)
		v.hold(lado[0],_en_persona(v,"row",agarre),Vector3(0,-0.1,1),Vector3(0,-1,0),1.0,Vector3(lado[1]*0.55,-1,-0.5))

# Centro del manillar: los brazos van estirados hasta que les toca tirar.
static func _barra(v, p: Dictionary, cadera_z: float) -> Vector3:
	var hombro: Vector3 = v.shoulder("L")
	var puesto_remo = puesto(v,"row")
	var alto = ALTO_MANILLAR+0.05*p.brazos
	var dy = hombro.y+puesto_remo.y-alto-v.GRIP_DEPTH
	var dx = absf(hombro.x)-AGARRE_REMO
	var estirado = puesto_remo.z-hombro.z-sqrt(maxf(0.01,BRAZO*BRAZO-dy*dy-dx*dx))-v.GRIP_REACH
	return Vector3(0,alto,lerpf(maxf(estirado,MANILLAR_LEJOS),cadera_z-0.2,p.brazos))

# Quien se sube empieza donde quedó la máquina: los pedales no saltan.
static func empezar(maquina: Node3D, v, accion: String):
	v.phase = 0.0
	if accion!="bike" or maquina==null: return
	var biela: Node3D = maquina.get_node_or_null("Bielas/BielaDer")
	if biela!=null: v.phase = fposmod(-biela.rotation.x,TAU)/6.0

# Mueve las piezas de la máquina con quien la usa; `peso` va de 0 (nadie) a 1.
static func mover(maquina: Node3D, v, accion: String, peso: float = 1.0):
	if maquina==null: return
	if accion=="bike": load("res://scripts/machine_detail.gd").crank_angle(maquina,v.phase*6.0)
	elif accion=="row":
		var p = palada(v.phase)
		var cadera_z = lerpf(CADERA_ADELANTE,CADERA_ATRAS,p.piernas)
		_piezas_remo(maquina,lerpf(ASIENTO.row.z,cadera_z,peso),MANILLAR_REPOSO.lerp(_barra(v,p,cadera_z),peso))

# Sin nadie: el asiento adelante y el manillar en su gancho.
static func soltar(maquina: Node3D, accion: String):
	if maquina!=null and accion=="row": _piezas_remo(maquina,ASIENTO.row.z,MANILLAR_REPOSO)

static func _piezas_remo(maquina: Node3D, asiento_z: float, barra: Vector3):
	var asiento: Node3D = maquina.get_node_or_null("RemoAsiento")
	var manillar: Node3D = maquina.get_node_or_null("Manillar")
	var cadena: Node3D = maquina.get_node_or_null("Cadena")
	if asiento==null or manillar==null or cadena==null: return
	asiento.position.z = asiento_z
	manillar.position = barra
	# La cadena sale de la carcasa y se estira hasta el manillar.
	var salida: Vector3 = cadena.get_meta("salida")
	var tramo = barra-salida
	cadena.position = salida+tramo*0.5
	cadena.basis = Basis(Quaternion(Vector3.UP,tramo.normalized()))*Basis.from_scale(Vector3(1,tramo.length(),1))
