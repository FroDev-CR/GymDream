extends Node3D

const GOTAS = 640
var forzado := ""
var actual := ""
var ambiente: Environment
var lampara := OmniLight3D.new()
var lluvia := MultiMeshInstance3D.new()
var area := Vector2.ZERO
var tiempo := 0.0
var acumulado := 0.0
var semillas := PackedVector3Array()

func montar(g):
	g.add_child(self)
	ambiente = g.get_world_3d().environment
	lampara.light_color = Color("ffe3b2")
	lampara.omni_attenuation = 0.72
	lampara.shadow_enabled = false
	add_child(lampara)
	add_child(lluvia)
	lluvia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng = RandomNumberGenerator.new()
	rng.seed = 9407
	for i in GOTAS:
		semillas.append(Vector3(rng.randf_range(-15,15),rng.randf_range(0,14),rng.randf_range(-15,15)))

static func pronostico(dia: int, hora: float) -> String:
	if (floori(dia/28.0)%12)==11: return "nieve"
	var inicio = 0.08+posmod(dia*13,49)*0.01
	return "lluvia" if posmod(dia*3,7)<2 and hora>inicio and hora<inicio+0.27 else "seco"

func actualizar(g,hora):
	var estado = forzado if forzado!="" else pronostico(g.sim.today(),hora)
	var noche = smoothstep(0.68,0.90,hora)
	var tarde = smoothstep(0.52,0.72,hora)*(1.0-noche)
	var nubes = 0.0 if estado=="seco" else 1.0
	g.sun.light_energy = 0.50-0.30*noche-0.09*nubes
	g.sun.light_color = g.sun.light_color.lerp(Color("bad8ff"),0.52*nubes)
	if ambiente:
		ambiente.ambient_light_color = Color("dfecff").lerp(Color("e7c4ac"),tarde).lerp(Color("7692cb"),noche)
		ambiente.ambient_light_energy = 0.49-0.09*noche-0.055*nubes
	area = Vector2(g.grid_size())*0.25
	position = g.centro_local()
	lampara.position = g.floor_offset(g.active_floor)+Vector3.UP*3.45
	lampara.omni_range = 4+area.length()
	lampara.light_energy = (0.12*tarde+0.95*noche+0.18*nubes)
	lampara.visible = lampara.light_energy>0.01
	if actual==estado: return
	actual = estado
	lluvia.visible = actual!="seco"
	set_process(lluvia.visible)
	if lluvia.visible: _precipitacion()

func _precipitacion():
	var nieve = actual=="nieve"
	var gota = QuadMesh.new()
	gota.size = Vector2(0.065,0.065) if nieve else Vector2(0.019,0.31)
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color("fffaffed") if nieve else Color("bde6ffac")
	gota.material = mat
	var lote = MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.mesh = gota
	lote.instance_count = GOTAS
	lluvia.multimesh = lote
	_process(0.05)

func _process(delta):
	acumulado += delta
	if acumulado<0.033 or not lluvia.visible or not lluvia.multimesh: return
	tiempo += acumulado
	acumulado = 0
	var nieve = actual=="nieve"
	var caida = tiempo*(1.25 if nieve else 8.4)
	for i in GOTAS:
		var p = semillas[i]
		p.y = fposmod(p.y-caida,14.0)-0.38
		p.x += sin(tiempo+p.z)*0.48 if nieve else p.y*0.11
		if absf(p.x)<area.x+0.18 and absf(p.z)<area.y+0.18: p.x += 14 if p.x<0 else -14
		lluvia.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
