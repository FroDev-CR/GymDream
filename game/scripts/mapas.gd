extends RefCounted

const Art = preload("res://scripts/art.gd")
const ASFALTO = Color("656c6a")
# De un horizonte al otro: la calle no se corta en el terreno.
const LARGO_CALLE = 112.0
const DATOS = {
	"parque":{"nombre":"Parque","transito":0.8,"cielo":"ecffed","luz":"fffae8"},
	"ciudad":{"nombre":"Ciudad","transito":1.3,"cielo":"eff1ff","luz":"fff4ee"},
	"monte":{"nombre":"Monte","transito":0.6,"cielo":"dae9ff","luz":"e6f3ff"}
}

static func suelo(id: String,cesped: StandardMaterial3D) -> Material:
	if id=="parque": return cesped
	var mat = cesped.duplicate()
	mat.albedo_color = Color("969b9e") if id=="ciudad" else Color("96aa8d")
	return mat

static func camino(id: String,adoquin: StandardMaterial3D) -> Material:
	if id=="parque": return adoquin
	if id=="monte": return Art.Acabados.arido(Color("d5bc91"))
	var mat = adoquin.duplicate()
	mat.albedo_color = Color("f6f7fa")
	return mat

static func recorridos(id: String,extra: float) -> Array:
	var z = {"parque":4.35,"ciudad":4.55,"monte":4.17}
	var altura = -0.275
	var frente = [Vector3(-12.0,altura,z[id]),Vector3(0.38,altura,z[id]),Vector3(14.0+extra,altura,z[id])]
	var esquina = Vector3(5.5+extra,altura,z[id])
	return [frente,[frente[0],frente[1],esquina,Vector3(5.5+extra,altura,-12.0)]]

static func paisaje(padre: Node3D,id: String,extra: float,fondo := 0.0):
	if id=="ciudad":
		var aparcar = preload("res://scripts/parqueo.gd")
		var via = Art.Acabados.arido(Color("687378"))
		Art.box(padre,Vector3(0,-0.32,9.36),Vector3(LARGO_CALLE,0.048,4.8),via,0.008)
		var raya = Art.material(Color("f2d99b"))
		for i in range(-18,19):
			Art.box(padre,Vector3(i*3.0,-0.292,9.36),Vector3(1.46,0.006,0.074),raya,0.002)
		for z in [7.10,11.62]:
			Art.box(padre,Vector3(0,-0.292,z),Vector3(LARGO_CALLE,0.006,0.063),raya)
		for i in 10:
			Art.box(padre,Vector3(0.37,-0.286,7.34+i*0.45),Vector3(1.84,0.009,0.23),Art.material(Color("f8f1d8")))
		aparcar.coche(padre,Vector3(-3.25,-0.29,8.22),0)
		aparcar.coche(padre,Vector3(4.56+extra,-0.29,10.46),1).rotation.y = PI
	else:
		for i in range(6+floori(extra)):
			_rocalleda(padre,Vector3(-4.62+i*1.62,-0.32,-4.08-fondo),i)
		for i in 3: _rocalleda(padre,Vector3(-5.06,-0.32,-2+i*2.4),i+3)

static func _rocalleda(padre,pos: Vector3,i: int):
	for j in 3:
		var radio = 0.33+0.14*((i+j)%3)
		var alto = radio*(1.8 if j==0 else 1.1)
		var roca = MeshInstance3D.new()
		var forma = SphereMesh.new()
		forma.radial_segments = 5
		forma.rings = 2
		roca.mesh = forma
		roca.material_override = Art.Acabados.superficie(Art.Acabados.LAJA,[Color("83918a"),Color("a49d88"),Color("787e7a")][(i+j)%3],Vector3.ONE/5.0)
		roca.scale = Vector3(radio*1.9,alto,radio*1.4)
		roca.rotation.y = i*1.43+j
		roca.position = pos+Vector3((j-1)*0.37,alto*0.33,(j%2)*0.29)
		padre.add_child(roca)
	if i%2==0: Art.plant(padre,pos+Vector3(0.55,0,0.38)).scale = Vector3.ONE*0.64

# El área de construcción y el parqueo quedan despejados.
static func barrio(padre: Node3D,id: String,extra: float,fondo := 0.0):
	var camino = Art.Acabados.arido(Color("798488") if id=="ciudad" else Color("dcc499"))
	for i in range(-3,4):
		var eje = 12.0+i*15
		if absf(eje)<8: continue
		if eje==12: eje += 6.0
		elif eje==-18: eje -= 2.0
		Art.box(padre,Vector3(eje,-0.315,0),Vector3(2.4,0.012,112),camino)
		Art.box(padre,Vector3(0,-0.305,eje),Vector3(112,0.012,2.4),camino)
	for x in range(-4,5):
		for z in range(-4,5):
			var lugar = Vector3(0.75+x*7.5,-0.325,0.75+z*7.5)
			if lugar.z<0 and absf(lugar.x-5.49-extra)<3.2: continue
			if Rect2(-17,-maxf(17,10+fondo),34+extra,maxf(17,10+fondo)+12).has_point(Vector2(lugar.x,lugar.z)): continue
			var indice = absi(x*7+z*3)
			match id:
				"parque":
					Art.cylinder(padre,lugar+Vector3.UP*0.65,0.15,1.3,Art.material(Color("89765f")))
					Art.sphere(padre,lugar+Vector3.UP*1.6,Vector3(2.4,1.7,2.4),Art.material(Color("799675")))
				"monte":
					Art.sphere(padre,lugar,Vector3(4.8,1.5,3.6),Art.material(Color("8e9d7d")))
					Art.cylinder(padre,lugar+Vector3.UP*1.2,1.0,2.3,Art.material(Color("617f68")),0.04)
	# Arboleda entre las calles. Deja libre la zona de la ampliación y el parqueo.
	var sala = load("res://scripts/room.gd")
	for i in 8:
		var x = -5.7+i*2.8
		sala._tree(padre,Vector3(x,-0.32,-7.2-fondo-0.45*cos(i*2.3)),i)
		if i%2==0: sala._tree(padre,Vector3(x+1,-0.32,-8.8-fondo),i+1)
	for i in 4:
		sala._tree(padre,Vector3(-16.0,-0.32,-4.6+i*2.6),i+3)
	if id=="parque":
		Art.sphere(padre,Vector3(-13,-0.33,9.4),Vector3(6,0.16,3),Art.material(Color("72adac")))

static var suelos_lejanos := {}

static func terreno_lejano(id: String) -> Material:
	if not suelos_lejanos.has(id):
		var shader = Shader.new()
		shader.code = """shader_type spatial;
		render_mode diffuse_lambert_wrap, specular_disabled;
		uniform vec4 base : source_color;
		uniform vec4 bruma : source_color;
		uniform sampler2D pasto : repeat_enable, filter_linear_mipmap;
		varying vec2 suelo;
		void vertex(){
			suelo = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
		}
		void fragment(){
			float hierba = texture(pasto,suelo*0.37).r;
			float mancha = texture(pasto,mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*suelo*0.019).r;
			vec3 terreno = base.rgb*(0.57 + 0.25*hierba + 0.32*mancha);
			ALBEDO = mix(terreno,bruma.rgb,smoothstep(21.0,57.0,-VERTEX.z)*0.72);
		}"""
		var material = ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("pasto",Art.Acabados.PRADO)
		material.set_shader_parameter("base",{"ciudad":Color("91a489"),"monte":Color("97a283"),"parque":Color("91ab83")}[id])
		material.set_shader_parameter("bruma",Color(DATOS[id].cielo))
		suelos_lejanos[id] = material
	return suelos_lejanos[id]
