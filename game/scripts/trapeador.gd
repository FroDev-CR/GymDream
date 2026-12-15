extends Node3D

# El trapeador y el trapo de quien limpia. El mango manda: se decide dónde va
# y las manos se cierran sobre él, tanto al trapear como al caminar o
# descansar. Las medidas son del cuerpo de la persona: +z al frente, +x a su
# izquierda, desde el piso.

const Art = preload("res://scripts/art.gd")
const LARGO = 1.26
# Mango en cada momento: mano de arriba (derecha), punto de apoyo de la mopa
# y cuánto participa la mano izquierda.
const CAMINAR = {"alta":Vector3(-0.27,0.93,0.17),"pie":Vector3(-0.31,0.10,0.40),"izquierda":0.0}
const DESCANSO = {"alta":Vector3(-0.25,0.98,0.20),"pie":Vector3(-0.30,0.0,0.36),"izquierda":0.0}
const TRAPEAR = {"alta":Vector3(0.03,1.05,0.23),"pie":Vector3(0.0,0.0,0.66),"izquierda":1.0}
const SEPARACION = 0.13
const VAIVEN = 0.24
const RITMO = 2.6
const SUAVE = 7.0

var mopa: Node3D
var trapo: Node3D
var alta: Vector3 = DESCANSO.alta
var pie: Vector3 = DESCANSO.pie
var izquierda = 0.0

func _init():
	mopa = Node3D.new()
	mopa.name = "Mopa"
	add_child(mopa)
	Art.cylinder(mopa,Vector3(0,LARGO/2.0,0),0.013,LARGO,Art.material(Color("c79b62")))
	Art.cylinder(mopa,Vector3(0,LARGO-0.02,0),0.016,0.06,Art.material(Color("518f80")))
	Art.cylinder(mopa,Vector3(0,0.11,0),0.02,0.1,Art.material(Color("518f80")))
	Art.box(mopa,Vector3(0,0.075,0),Vector3(0.2,0.035,0.06),Art.material(Color("518f80")),0.01)
	# Flecos: tiras sueltas en lugar de un bloque.
	for i in 7:
		var tira = Art.box(mopa,Vector3((i-3)*0.034,0.032,0),Vector3(0.03,0.062,0.11 if i%2==0 else 0.09),Art.material(Color("f2efe6") if i%2==0 else Color("e3ddcd")),0.012)
		tira.rotation.z = (3-i)*0.07
	trapo = Node3D.new()
	trapo.name = "Trapo"
	add_child(trapo)
	Art.box(trapo,Vector3.ZERO,Vector3(0.15,0.17,0.016),Art.material(Color("f3d27a")),0.007)
	Art.box(trapo,Vector3(0.012,-0.02,0.008),Vector3(0.13,0.12,0.014),Art.material(Color("e9c263")),0.006)
	trapo.hide()

# Después de animar a la persona: coloca la herramienta y las manos.
func sostener(v, accion: String, t: float, dt: float):
	trapo.visible = accion=="wipe"
	mopa.visible = not trapo.visible
	if trapo.visible: _limpiar(v,t)
	else: _mango(v,accion,t,dt)

func _mango(v, accion: String, t: float, dt: float):
	var meta: Dictionary = {"walk":CAMINAR,"mop":TRAPEAR}.get(accion,DESCANSO)
	var paso = 1.0-exp(-SUAVE*dt)
	alta = alta.lerp(meta.alta,paso)
	pie = pie.lerp(meta.pie,paso)
	izquierda = move_toward(izquierda,meta.izquierda,dt*3.0)
	var arriba = alta
	var abajo = pie
	if accion=="mop":
		arriba += Vector3(sin(t*RITMO)*0.04,0,cos(t*RITMO*2.0)*0.015)
		abajo += Vector3(sin(t*RITMO)*VAIVEN,0,cos(t*RITMO*2.0)*0.05)
	elif accion=="walk":
		arriba += Vector3(0,absf(sin(v.phase*4.0))*0.012,sin(v.phase*4.0)*0.02)
		abajo += Vector3(0,absf(sin(v.phase*4.0))*0.012,sin(v.phase*4.0)*0.03)
	var eje = (arriba-abajo).normalized()
	_tomar(v,"R",arriba,eje,1.0)
	if izquierda>0.0: _tomar(v,"L",arriba-eje*SEPARACION,eje,izquierda)
	# La mopa queda plana y de frente al cuerpo.
	var x = (Vector3.RIGHT-eje*eje.x).normalized()
	mopa.transform = Transform3D(Basis(x,eje,x.cross(eje)),abajo)

# Puño alrededor del mango, pulgar arriba, llegando desde su lado.
func _tomar(v, lado: String, punto: Vector3, eje: Vector3, peso: float):
	var hacia = Vector3.LEFT if lado=="L" else Vector3.RIGHT
	var palma = (hacia-eje*hacia.dot(eje)).normalized()
	var frente = eje.cross(palma) if lado=="L" else palma.cross(eje)
	v.hold(lado,punto,frente,palma,1.0,Vector3(-hacia.x*0.7,-1,-0.6),peso)

# La palma abierta empuja el trapo contra la superficie en círculos.
func _limpiar(v, t: float):
	var punto: Vector3 = v.hip_point()+Vector3(-0.1+sin(t*4.0)*0.12,0.26+cos(t*4.0)*0.08,0.46)
	var palma = Vector3(0,-0.25,1).normalized()
	var dedos = Vector3(0.2,1,0.25)
	v.hold("R",punto,dedos,palma,0.12,Vector3(-0.8,-1,-0.2))
	trapo.transform = Transform3D(Basis(Vector3.RIGHT,0.25),punto)
