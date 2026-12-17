extends RefCounted

# Lighting, surroundings and the building shell. Pure presentation: nothing
# here touches the construction grid or the simulation.

const Art = preload("res://scripts/art.gd")

const FLOOR_TOP = 0.04
# The room's palette: cream, light wood, graphite, turquoise and coral.
const CREAM = Color("f3ead8")
const WOOD = Color("d2b48a")
const GRAPHITE = Color("4a4e57")
const TURQUOISE = Color("3fa7a0")
const CORAL = Color("e5826b")
const STONE = Color("eadfce")
const PAVEMENT = Color("e9dac3")
const LEAF_DARK = Color("6fa27a")
const LEAF_LIGHT = Color("98c48c")
# One warm light from the upper left of the screen; shadows fall down-right.
const SUN_ROTATION = Vector3(-59,-36,0)

static func lighting(parent: Node3D) -> DirectionalLight3D:
	var env = WorldEnvironment.new()
	var e = Environment.new()
	# The sky gradient is a canvas layer below the 3D view (see backdrop.gd).
	e.background_mode = Environment.BG_CANVAS
	e.background_canvas_max_layer = -1
	# La luz de cielo enfría la sombra sin anular los tonos cálidos del sol.
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("dfecff")
	e.ambient_light_energy = 0.49
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
	e.glow_enabled = false
	e.glow_intensity = 0.35
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.1
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.0
	e.adjustment_contrast = 1.04
	env.environment = e
	parent.add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = SUN_ROTATION
	sun.light_color = Color("ffe2b6")
	sun.light_energy = 0.50
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	sun.shadow_opacity = 0.66
	sun.shadow_bias = 0.04
	sun.directional_shadow_max_distance = 37
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.add_to_group("gym_sun")
	parent.add_child(sun)
	return sun

# Outdoor finishes repeat in world coordinates so the extension keeps the paving aligned.
static var landscape_materials = {}

static func _landscape_material(grass: bool) -> StandardMaterial3D:
	if landscape_materials.has(grass): return landscape_materials[grass]
	var image = Image.create(192,192,false,Image.FORMAT_RGB8)
	var rng = RandomNumberGenerator.new()
	rng.seed = 118 if grass else 47
	var noise = FastNoiseLite.new()
	noise.seed = 113
	noise.frequency = 0.06
	var colors = [Color("c0b49f"),Color("c8bca9"),Color("c7b39d"),Color("cdc1ac")]
	for y in 192:
		for x in 192:
			var color: Color
			if grass:
				var variation = noise.get_noise_2d(x,y)*0.45+0.47
				color = Color("78916c").lerp(Color("a1ad79"),variation)
			else:
				var row = floori(y/32.0)
				var col = posmod(x+32*(row%2),192)
				color = colors[(row+floori(col/64.0))%4]
				if col%64<2 or y%32<2: color = Color("a69986")
				elif col%64==2 or y%32==2: color = color.lightened(0.12)
			image.set_pixel(x,y,color.darkened(rng.randf_range(0.0,0.07)))
	image.generate_mipmaps()
	var mat = Art.matte(StandardMaterial3D.new())
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE/(1.25 if grass else 2.25)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	landscape_materials[grass] = mat
	return mat

static func outdoors(world: Node3D, extra: float = 0.0, mapa := "parque", fondo := 0.0):
	var mapas = preload("res://scripts/mapas.gd")
	var terreno = Art.box(world,Vector3(0,-0.48,0),Vector3(240,0.31,240),mapas.terreno_lejano(mapa))
	terreno.name = "TerrenoContinuo"
	# Las manzanas lejanas quedan agrupadas en grandes lotes. Evitar que
	# un solo detalle del horizonte obligue a proyectar el lote entero.
	mapas.barrio(world,mapa,extra,fondo)
	for pieza in world.get_children():
		if pieza is GeometryInstance3D: _no_shadow(pieza)
	var paving = mapas.camino(mapa,_landscape_material(false))
	Art.box(world,Vector3(0,-0.32,5.12),Vector3(mapas.LARGO_CALLE,0.09,3.50),paving,0.025)
	Art.box(world,Vector3(6.6+extra,-0.32,-6.63),Vector3(4.47,0.09,20.0),paving,0.025)
	var piedra = Art.Acabados.arido(Color("ecddc4"))
	var verde = Art.Acabados.arido(Color("778f84"))
	Art.box(world,Vector3(0,-0.29,6.90),Vector3(mapas.LARGO_CALLE,0.12,0.13),piedra,0.015)
	for z in [3.92,5.04]:
		Art.box(world,Vector3(0,-0.275,z),Vector3(mapas.LARGO_CALLE,0.009,0.085),verde,0)
	for x in [4.94,6.02]:
		Art.box(world,Vector3(x+extra,-0.275,-6.12),Vector3(0.085,0.009,20),verde,0)
	for x in [-5.6,7.85+extra]:
		_tree(world,Vector3(x,-0.27,3.58),int(x))
		_planter(world,Vector3(x,-0.275,3.58),Vector2(1.28,0.64),1)
	for x in [-0.44,1.16]:
		Art.box(world,Vector3(x,-0.273,5.87),Vector3(0.065,0.01,1.62),piedra)
	for x in [-1.34,1.98]:
		var maceta = Art.plant(world,Vector3(x,-0.273,3.63))
		maceta.scale = Vector3.ONE*0.75
	for x in [-10.7,10.1+extra]:
		_tree(world,Vector3(x,-0.275,5.9),int(x))
		_planter(world,Vector3(x,-0.275,5.9),Vector2(2.32,1.31),1)
	if mapa!="parque":
		mapas.paisaje(world,mapa,extra,fondo)
		return
	for i in range(4+floori(extra/1.7)):
		var at = Vector3(-3.1+i*1.75,-0.32,-4.05-fondo)
		_tree(world,at,i)
	for i in range(3):
		_tree(world,Vector3(-5.07,-0.32,-2.6+i*2.4),i+4)
	for i in range(3):
		_planter(world,Vector3(4.46+extra,-0.31,-2.48+i*1.85),Vector2(0.64,1.36),i)

static func _outdoor_bench(parent: Node3D, pos: Vector3, wood: Material):
	var iron = Art.material(Color("425951"))
	for x in [-0.56,0.56]:
		Art.box(parent,pos+Vector3(x,0.19,0),Vector3(0.075,0.38,0.39),iron,0.025)
		Art.box(parent,pos+Vector3(x,0.55,-0.19),Vector3(0.065,0.42,0.06),iron,0.015)
	for i in 3: Art.box(parent,pos+Vector3(0,0.39,-0.14+i*0.14),Vector3(1.55,0.075,0.12),wood,0.02)
	for i in 2: Art.box(parent,pos+Vector3(0,0.58+i*0.15,-0.19),Vector3(1.55,0.12,0.055),wood,0.025)

static func _planter(parent: Node3D, pos: Vector3, size: Vector2, index: int):
	Art.box(parent,pos+Vector3.UP*0.10,Vector3(size.x,0.22,size.y),Art.Acabados.madera(Color("cd9272"),true),0.04)
	Art.box(parent,pos+Vector3.UP*0.214,Vector3(size.x-0.09,0.028,size.y-0.09),Art.material(Color("594e3c")),0.018)
	var foliage = Art.material(Color("608769"))
	for i in range(4):
		var at = pos+Vector3((i-1.5)*(size.x-0.25)/4,0.22,(i-1.5)*(size.y-0.24)/4)
		for j in 3:
			var leaf = Art.sphere(parent,at+Vector3(0,0.15,0),Vector3(0.13,0.41,0.15),foliage)
			leaf.rotation.z = -0.72+j*0.64
			leaf.rotation.y = i
		var flower = Art.material(Color("d78d6f") if (i+index)%2==0 else Color("dbc083"))
		Art.sphere(parent,at+Vector3(0.035,0.35,0),Vector3(0.12,0.08,0.12),flower)

static func _tree(parent: Node3D, at: Vector3, index: int):
	var bark = Art.Acabados.madera(Color("957b64"),true)
	Art.cylinder(parent,at+Vector3.UP*0.74,0.079,1.48,bark)
	for j in range(3):
		var angle = index*0.97+j*TAU/3
		var tip = at+Vector3(0.38*cos(angle),1.38+j*0.16,0.38*sin(angle))
		Art.rod(parent,at+Vector3.UP*(0.75+j*0.11),tip,0.046,bark)
		var leaf = Art.sphere(parent,tip+Vector3.UP*0.28,Vector3(0.98,0.91+j*0.12,1.04),Art.Acabados.superficie(Art.Acabados.PRADO,[Color("7aab8b"),Color("9abe95"),Color("b7c994")][j],Vector3.ONE*0.75))
		leaf.rotation.y = angle

# Plinth, back and side walls with graphite caps, the low street walls and
# the entrance. `cream` is the wall material that cosmetics recolor.
static func shell(world: Node3D, cream: StandardMaterial3D, hybrid: bool = false, extra: float = 0.0, fondo := 0.0):
	var graphite = Art.material(GRAPHITE)
	var trim = Art.material(Color("efe6d6"))
	var teal = Art.material(Color("7fa9a0"))
	Art.box(world,Vector3(extra*0.5,-0.17,-fondo*0.5),Vector3(8.7+extra,0.42,6.7+fondo),Art.Acabados.superficie(Art.Acabados.ESTUCO,STONE,Vector3.ONE),0.06)
	Art.box(world,Vector3(extra*0.5,0.005,-fondo*0.5),Vector3(8.2+extra,0.05,6.2+fondo),Art.material(Color("c5a476")),0.01)
	if not hybrid:
		_no_shadow(Art.box(world,Vector3(0,1.27,-3.17),Vector3(8.5,2.6,0.24),cream))
		_no_shadow(Art.box(world,Vector3(-4.17,1.27,0),Vector3(0.24,2.6,6.58),cream))
		Art.box(world,Vector3(0,0.82,-3.04),Vector3(8.15,0.2,0.02),teal,0.004)
		Art.box(world,Vector3(-4.04,0.82,0),Vector3(0.02,0.2,6.2),teal,0.004)
		Art.box(world,Vector3(0,0.1,-3.02),Vector3(8.2,0.15,0.06),trim)
		Art.box(world,Vector3(-4.02,0.1,0),Vector3(0.06,0.15,6.2),trim)
		_no_shadow(Art.box(world,Vector3(0,2.62,-3.17),Vector3(8.62,0.14,0.34),graphite,0.04))
		_no_shadow(Art.box(world,Vector3(-4.17,2.62,0.05),Vector3(0.34,0.14,6.7),graphite,0.04))
		for corner in [Vector3(-4.17,1.3,-3.17),Vector3(4.2,1.3,-3.17),Vector3(-4.17,1.3,3.25)]:
			_no_shadow(Art.box(world,corner,Vector3(0.36,2.72,0.36),graphite,0.05))
	for i in 2:
		Art.box(world,Vector3(0.38,-0.208+0.125*i,3.66-i*0.18),Vector3(2.39-0.1*i,0.136,0.87-0.28*i),Art.Acabados.arido(Color("ead7b8")),0.025)
		Art.box(world,Vector3(0.38,-0.138+0.125*i,4.02-i*0.32),Vector3(2.28-0.1*i,0.006,0.052),Art.Acabados.madera(Color("e4af74")),0.002)

static func low_wall(world: Node3D, center: Vector3, size: Vector3, cream: StandardMaterial3D):
	var height = 0.5
	var thin = Vector3(size.x if size.x>size.z else WALL_THICKNESS,0,size.z if size.z>size.x else WALL_THICKNESS)
	Art.box(world,center+Vector3(0,height*0.5-0.02,0),Vector3(thin.x,height,thin.z),cream,0.01)
	Art.box(world,center+Vector3(0,height+0.005,0),Vector3(thin.x+0.03,0.03,thin.z+0.03),Art.Acabados.madera(Color(1.12,1.13,1.15)),0.008)

# Interior walls: 15 cm thick, matte plaster, a light-wood skirting board and
# a window on the back wall. No outlines anywhere in the room.
const WALL_THICKNESS = 0.15
const WALL_HEIGHT = 2.5
const TRIM_WOOD = Color("d2b48a")
const BACK_FACE = -3.02
const LEFT_FACE = -4.02
const WINDOW = Rect2(-2.45,0.95,1.5,1.1)

# Cada lado tiene dos representaciones. La vereda y el vano de la puerta
# permanecen siempre en su sitio cuando el jugador cambia de cámara.
const NORMALES = {"Norte":Vector3.FORWARD,"Sur":Vector3.BACK,"Oeste":Vector3.LEFT,"Este":Vector3.RIGHT}
const CAPAS = {"Oeste":1<<11,"Norte":1<<12,"Este":1<<13,"Sur":1<<14}

static func interior_walls(world: Node3D, plaster: StandardMaterial3D, extra: float = 0.0, entrada := true, fondo := 0.0):
	var perimetro = Node3D.new()
	perimetro.name = "Perimetro"
	world.add_child(perimetro)
	for lado in NORMALES:
		var alta = Node3D.new()
		alta.name = lado+"Alta"
		perimetro.add_child(alta)
		var baja = Node3D.new()
		baja.name = lado+"Baja"
		perimetro.add_child(baja)
		var horizontal = lado in ["Norte","Sur"]
		var largo = 8.15+extra if horizontal else 6.15+fondo
		var centro = Vector3(extra*0.5,0,-3.095-fondo if lado=="Norte" else 3.095) if horizontal else Vector3(-4.095 if lado=="Oeste" else 4.095+extra,0,-fondo*0.5)
		var size = Vector3(largo,0,WALL_THICKNESS) if horizontal else Vector3(WALL_THICKNESS,0,largo)
		if lado=="Sur" and entrada:
			for tramo in [[-4.075,-0.93],[1.60,4.075+extra]]:
				var c = Vector3((tramo[0]+tramo[1])*0.5,0,centro.z)
				var medida = Vector3(tramo[1]-tramo[0],0,WALL_THICKNESS)
				low_wall(baja,c,medida,plaster)
				_pared_alta(alta,c,medida,plaster)
			Art.box(alta,Vector3(0.335,2.32,centro.z),Vector3(2.53,0.36,WALL_THICKNESS),plaster)
			for x in [-0.93,1.6]: Art.box(baja,Vector3(x,0.55,centro.z),Vector3(0.16,1.1,0.16),Art.Acabados.madera(Color("e0b581"),true),0.01)
		else:
			low_wall(baja,centro,size,plaster)
			if lado=="Norte": _pared_ventana(alta,plaster,extra,centro.z)
			else: _pared_alta(alta,centro,size,plaster)
		for mesh in alta.get_children()+baja.get_children(): mesh.layers = CAPAS[lado]
	orientar_muros(world,Vector3(1,0,1))

static func _pared_alta(padre,centro: Vector3,medida: Vector3,yeso):
	Art.box(padre,centro+Vector3.UP*WALL_HEIGHT*0.5,medida+Vector3.UP*WALL_HEIGHT,yeso,0.006)
	_revestir(padre,centro,medida)

# Friso bajo continuo que también pasa por debajo de la ventana.
static func _revestir(padre,centro: Vector3,medida: Vector3):
	var vertical := medida.x<medida.z
	var borde := Vector3.RIGHT if vertical else Vector3.BACK
	var fresno := Art.Acabados.madera(Color("809f93"),true)
	var roble := Art.Acabados.madera(Color(1.1,1.15,1.22))
	_no_shadow(Art.box(padre,centro+Vector3.UP*0.34,medida+borde*0.016+Vector3.UP*0.6,fresno,0.002))
	_no_shadow(Art.box(padre,centro+Vector3.UP*0.65,medida+borde*0.033+Vector3.UP*0.04,roble,0.004))
	_no_shadow(Art.box(padre,centro+Vector3.UP*0.095,medida+borde*0.03+Vector3.UP*0.1,Art.material(Color("415f59")),0.004))

static func _pared_ventana(padre,yeso,extra,z):
	var inicio = LEFT_FACE-WALL_THICKNESS
	var fin = 4.0+extra
	for tramo in [[inicio,WINDOW.position.x],[WINDOW.end.x,fin]]:
		_pared_alta(padre,Vector3((tramo[0]+tramo[1])*0.5,0,z),Vector3(tramo[1]-tramo[0],0,WALL_THICKNESS),yeso)
	for tramo in [[0,WINDOW.position.y],[WINDOW.end.y,WALL_HEIGHT]]:
		Art.box(padre,Vector3(WINDOW.get_center().x,(tramo[0]+tramo[1])*0.5,z),Vector3(WINDOW.size.x,tramo[1]-tramo[0],WALL_THICKNESS),yeso,0.006)
	_revestir(padre,Vector3(WINDOW.get_center().x,0,z),Vector3(WINDOW.size.x,0,WALL_THICKNESS))
	var inicio_marco = padre.get_child_count()
	_window(padre,z)
	for i in range(inicio_marco,padre.get_child_count()):
		padre.get_child(i).set_meta("fijo",true)

static func orientar_muros(padre,desde: Vector3,cerrar := false):
	if not is_instance_valid(padre): return
	var muros = padre.get_node_or_null("Perimetro")
	if not muros: return
	for lado in NORMALES:
		var cerca = desde.dot(NORMALES[lado])>0 and not cerrar
		muros.get_node(lado+"Baja").visible = cerca
		muros.get_node(lado+"Alta").visible = not cerca

static func _window(world: Node3D, back: float):
	var wood = Art.Acabados.madera(Color(1.12,1.13,1.15))
	var glass = StandardMaterial3D.new()
	var reflejo = GradientTexture2D.new()
	reflejo.width = 256
	reflejo.height = 128
	reflejo.fill_from = Vector2(0.35,0.0)
	reflejo.fill_to = Vector2(0.65,1.0)
	reflejo.gradient = Gradient.new()
	reflejo.gradient.offsets = PackedFloat32Array([0,0.36,0.37,0.44,0.45,0.48,0.49,0.50,0.51,1])
	reflejo.gradient.colors = PackedColorArray([Color("edf3d9"),Color("cce6db"),Color("ecf6e9"),Color("e4f1ed"),Color("c7e1df"),Color("c6e0df"),Color("e4f0ed"),Color("e4f0ed"),Color("c5dfdf"),Color("91bfc9")])
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture = reflejo
	var center = Vector3(WINDOW.get_center().x,WINDOW.get_center().y,back)
	Art.box(world,center,Vector3(WINDOW.size.x,WINDOW.size.y,0.03),glass,0.002)
	for x in [WINDOW.position.x+0.03,WINDOW.get_center().x,WINDOW.end.x-0.03]:
		Art.box(world,Vector3(x,center.y,back+0.04),Vector3(0.05,WINDOW.size.y,0.06),Art.Acabados.madera(Color("e0bd91"),true),0.006)
	for y in [WINDOW.position.y+0.03,WINDOW.end.y-0.03]:
		Art.box(world,Vector3(center.x,y,back+0.04),Vector3(WINDOW.size.x,0.05,0.06),wood,0.006)
	Art.box(world,Vector3(center.x,WINDOW.position.y-0.02,back+WALL_THICKNESS*0.5+0.06),Vector3(WINDOW.size.x+0.14,0.04,0.14),wood,0.008)

static func _no_shadow(node: GeometryInstance3D):
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# The wall display comes from the same pack as the exercise equipment.
static func pantalla(world: Node3D) -> Label3D:
	var television = Art.imported(world,Vector3(1.35,1.77,-2.99),"Mounted_TV")
	Art.box(television,Vector3(0,0,0.074),Vector3(1.29,0.659,0.012),Art.material(Color("183b39")),0.006)
	var clock = Label3D.new()
	clock.font = load("res://assets/fonts/Fredoka.ttf")
	clock.double_sided = false
	clock.font_size = 80
	clock.pixel_size = 0.004
	clock.outline_size = 0
	clock.modulate = Color("c3e5cf")
	clock.position = Vector3(0,0,0.083)
	television.add_child(clock)
	return clock

static func decor(world: Node3D) -> Label3D:
	var clock = pantalla(world)
	var placa = Art.box(world,Vector3(-4.005,1.88,0.6),Vector3(0.03,0.42,1.62),Art.Acabados.superficie(Art.Acabados.ESTUCO,Color("ffebc6"),Vector3.ONE),0.02)
	placa.name = "PlacaClub"
	return clock

# Solo el decorado fijo de la calle pasa por aquí. Los objetos de la
# tienda, el mobiliario seleccionable y los personajes conservan sus nodos.
static func agrupar_exterior(exterior: Node3D):
	var grupos := {}
	for pieza in exterior.find_children("*","MeshInstance3D",true,false):
		if pieza.material_override==null or pieza.get_child_count()!=0: continue
		var clave = [pieza.mesh,pieza.material_override,pieza.cast_shadow]
		if not grupos.has(clave): grupos[clave] = []
		grupos[clave].append(pieza)
	var inversa = exterior.global_transform.affine_inverse()
	for clave in grupos:
		var piezas = grupos[clave]
		if piezas.size()<2: continue
		var lote = MultiMesh.new()
		lote.transform_format = MultiMesh.TRANSFORM_3D
		lote.mesh = clave[0]
		lote.instance_count = piezas.size()
		for i in piezas.size():
			var pieza = piezas[i]
			lote.set_instance_transform(i,inversa*pieza.global_transform)
			pieza.free()
		var nodo = MultiMeshInstance3D.new()
		nodo.multimesh = lote
		nodo.material_override = clave[1]
		nodo.cast_shadow = clave[2]
		nodo.layers = preload("res://scripts/wall_mirror.gd").EXCLUDED_LAYER
		exterior.add_child(nodo)
