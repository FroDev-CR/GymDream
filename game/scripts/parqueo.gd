extends Node3D

const Art = preload("res://scripts/art.gd")
var autos: Array[Node3D] = []
var ocupados := -1
var en_obra := false

const VEHICULOS = [preload("res://assets/models/barrio/compacto.glb"),preload("res://assets/models/barrio/familiar.glb")]
const COLORES = ["378d87","df7451","ecddc2","4b6984","e5a941","8eac9b","b85b46","abbccb"]
const RITMO = 2.15
const FRENTE = 3.72
const CENTRO = -10.4
const EJE = -1.25

static func coche(padre,punto,indice):
	var n = VEHICULOS[indice%2].instantiate()
	padre.add_child(n)
	n.position = punto
	var chapa = Art.Acabados.metal(Color(COLORES[indice%COLORES.size()]))
	var detalles = Art.material(Color.WHITE).duplicate()
	detalles.vertex_color_use_as_albedo = true
	detalles.vertex_color_is_srgb = false
	var piezas = n.find_children("*","MeshInstance3D",true,false)
	if n is MeshInstance3D: piezas.append(n)
	for m in piezas:
		for i in m.mesh.get_surface_count():
			var laca = "Laca" in m.mesh.surface_get_material(i).resource_name
			m.set_surface_override_material(i,chapa if laca else detalles)
	preload("res://scripts/art_detail.gd").contact_shadow(n,Vector2(3.62,1.78))
	return n

func montar(puestos: int,animar: bool):
	var largo = RITMO*puestos
	position = Vector3(CENTRO,-0.30,FRENTE-largo*0.5)
	var asfalto = Art.box(self,Vector3.ZERO,Vector3(7.6,0.08,largo+0.45),Art.Acabados.arido(Color("687378")),0.04)
	var pintura = Node3D.new()
	var equipo = Node3D.new()
	add_child(pintura)
	add_child(equipo)
	var borde = Art.Acabados.arido(Color("e3d5bf"))
	var linea = Art.material(Color("f9efcf"))
	var tope = Art.material(Color("efb958"))
	var hierro = Art.Acabados.metal(Color("305450"))
	for lado in [-1,1]:
		Art.box(equipo,Vector3(lado*3.74,0.06,0),Vector3(0.13,0.16,largo+0.45),borde,0.018)
	Art.box(equipo,Vector3(0,0.06,-largo/2-0.15),Vector3(7.44,0.16,0.14),borde,0.018)
	Art.box(equipo,Vector3(-1.35,0.06,largo/2+0.14),Vector3(4.8,0.16,0.14),borde,0.018)
	for i in puestos+1:
		var z = (i-puestos*0.5)*RITMO
		Art.box(pintura,Vector3(-1.2,0.045,z),Vector3(4.45,0.01,0.064),linea,0.002)
		if i==puestos: break
		z += RITMO*0.5
		Art.box(equipo,Vector3(-2.71,0.10,z),Vector3(0.17,0.13,1.39),tope,0.024)
		for dz in [-0.38,0.38]:
			Art.box(equipo,Vector3(-2.71,0.167,z+dz),Vector3(0.132,0.008,0.2),hierro,0.002)
		var auto = coche(self,Vector3(EJE,0.05,z),i)
		autos.append(auto)
		auto.hide()
	for i in range(0,puestos,2):
		var z = (i+1-puestos*0.5)*RITMO
		Art.box(pintura,Vector3(2.42,0.045,z),Vector3(0.11,0.01,1.04),linea)
		for lado in [-1,1]:
			Art.box(pintura,Vector3(2.42+lado*0.18,0.046,z-0.38),Vector3(0.11,0.01,0.57),linea).rotation.y = lado*0.73
	var pie = Vector3(0.72,0,largo/2+0.13)
	Art.cylinder(equipo,pie+Vector3.UP*0.98,0.053,1.96,hierro)
	Art.cylinder(equipo,pie+Vector3.UP*0.18,0.12,0.36,borde)
	var soporte = Art.box(equipo,pie+Vector3.UP*1.92,Vector3(0.76,0.83,0.09),linea,0.04)
	soporte.rotation.y = PI/5
	Art.box(soporte,Vector3(0,0,0.048),Vector3(0.69,0.76,0.03),Art.material(Color("1c6466")),0.015)
	var cartel = Label3D.new()
	cartel.text = "P"
	cartel.font = preload("res://assets/fonts/Fredoka.ttf")
	cartel.outline_size = 0
	cartel.font_size = 126
	cartel.position.z = 0.071
	soporte.add_child(cartel)
	if animar:
		en_obra = true
		asfalto.position.y = 0.9
		pintura.scale.x = 0.001
		equipo.scale.y = 0.001
		var obra = create_tween()
		obra.tween_property(asfalto,"position:y",0,0.85)
		obra.tween_property(pintura,"scale:x",1,0.85)
		obra.tween_property(equipo,"scale:y",1,0.85)
		autos[0].position.x = 2.38
		obra.tween_callback(autos[0].show)
		obra.tween_property(autos[0],"position:x",EJE,1.1)
		obra.tween_callback(_terminar)

func _terminar():
	en_obra = false
	_refrescar()

# En el catálogo se muestran dos carros de ejemplo. En el club, uno por
# visita activa hasta llenar los puestos. Los demás llegan a pie.
func actualizar(visitas: int = 2):
	var cantidad = clampi(visitas,0,autos.size())
	if ocupados==cantidad: return
	ocupados = cantidad
	if not en_obra: _refrescar()

func _refrescar():
	for i in autos.size(): autos[i].visible = i<ocupados
