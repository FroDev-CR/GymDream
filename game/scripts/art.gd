extends RefCounted

static var meshes = {}
static var materials = {}
static var acabados_importados := {}
const VNB = "res://assets/models/vnb/"
const Acabados = preload("res://scripts/acabados.gd")
const Brands = preload("res://scripts/brands.gd")

# Per imported model: `yaw` turns its own front to the game's convention and
# `scale` brings it to real-world size, the same factor for the whole pack
# where possible so machines stay in proportion. Convention: the user side of
# a machine is local +z and the user faces -z (console, flywheel and
# handlebars at -z).
const MODELS = {
	"Plant_Deco":{"yaw":0.0,"scale":3.5},
	"Treadmill_1_Main":{"yaw":PI,"scale":1.0},
	"Exercise_Bike":{"yaw":0.0,"scale":0.8},
	"Exercise_Bike_Seat":{"yaw":0.0,"scale":0.8},
	"Exercise_Bike_Pedal_A":{"yaw":0.0,"scale":0.64},
	"Exercise_Bike_Pedal_B":{"yaw":0.0,"scale":0.8},
	"Stationary_Rowing_Machine":{"yaw":PI,"scale":0.85},
	"Stationary_Rowing_Machine_Seat":{"yaw":PI,"scale":0.85},
	"Flat_Bench":{"yaw":0.0,"scale":1.45},
	"Weight_Stand_1":{"yaw":0.0,"scale":0.8},
	"Dumbbells_1":{"yaw":0.0,"scale":0.34}
}

# Feet, wheels, bolts, buttons and pedals over each machine. Loaded lazily:
# machine_detail.gd preloads this script.
static func detail() -> GDScript:
	return load("res://scripts/machine_detail.gd")

static func model_spec(model_name: String) -> Dictionary:
	return MODELS.get(model_name,{"yaw":0.0,"scale":1.0})

static func imported(parent: Node3D, pos: Vector3, model_name: String, tint: Color = Color.WHITE) -> Node3D:
	var root_node = Node3D.new()
	parent.add_child(root_node)
	root_node.position = pos
	var packed: PackedScene = load(VNB+model_name+".fbx")
	if packed==null: return root_node
	var model = packed.instantiate()
	root_node.add_child(model)
	var spec = model_spec(model_name)
	model.scale = Vector3.ONE*float(spec.scale)
	model.rotation.y = float(spec.yaw)
	for mesh_node in model.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = mesh_node
		for i in range(mesh.mesh.get_surface_count()):
			var source = mesh.get_active_material(i)
			# El modelo conserva su material original. Las copias del mismo
			# acabado comparten la variante mate y la textura de la paleta.
			var esmaltado = model_name not in ["Plant_Deco","Mounted_TV"]
			if model_name.begins_with("Dumbbells") or "Pedal" in model_name:
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var clave = [source,tint,esmaltado]
			if not acabados_importados.has(clave):
				var mat: StandardMaterial3D = source.duplicate() if source is StandardMaterial3D else StandardMaterial3D.new()
				matte(mat)
				mat.albedo_texture = load(VNB+"palette_soft.png")
				mat.albedo_color *= tint
				if esmaltado:
					Acabados.esmalte(mat)
					mat.albedo_color *= Color(1.14,1.14,1.14)
				acabados_importados[clave] = mat
			mesh.set_surface_override_material(i,acabados_importados[clave])
	return root_node

static func material(color: Color, metallic: float = 0.0) -> StandardMaterial3D:
	var key = str(color) + str(metallic)
	if materials.has(key): return materials[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	matte(m)
	if metallic>0.0: Acabados.satinar(m)
	materials[key] = m
	return m

# Matte, softly shaded surfaces: no specular glints, no cel banding.
static func matte(m: StandardMaterial3D) -> StandardMaterial3D:
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = maxf(m.roughness,0.9)
	m.metallic = 0.0
	return m

# Softly glowing console screens.
static func screen_material(color: Color, energy: float = 0.55) -> StandardMaterial3D:
	var key = "screen"+str(color)+str(energy)
	if materials.has(key): return materials[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	materials[key] = m
	return m

# Brand badge: a flat 4:1 sticker of the brand logo. `facing` is the outward
# normal of the surface it sits on, `up` the badge's upward direction.
static func badge(parent: Node3D, pos: Vector3, width: float, brand_id: String, facing: Vector3 = Vector3.BACK, up: Vector3 = Vector3.UP) -> MeshInstance3D:
	var node = calca(parent,pos,Vector2(width,width/Brands.LOGO_ASPECT),Brands.decal_material(brand_id),facing,up)
	node.name = "Marca"
	node.set_meta("brand",brand_id)
	return node

static func calca(parent: Node3D, pos: Vector3, medida: Vector2, mat: Material, facing: Vector3, up := Vector3.UP) -> MeshInstance3D:
	var key = medida
	if not meshes.has(key):
		var quad = QuadMesh.new()
		quad.size = medida
		meshes[key] = quad
	var node = MeshInstance3D.new()
	node.mesh = meshes[key]
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.basis = Basis.looking_at(-facing,up)
	node.position = pos+facing.normalized()*0.004
	return node

# Console readout: a dim screen with level bars and two lines of figures.
# Built in the screen's own plane (x right, y up, facing +z).
static func readout(parent: Node3D, pos: Vector3, size: Vector2, tilt: float, tint: Color) -> Node3D:
	var screen = box(parent,pos,Vector3(size.x,size.y,0.012),material(Color("223231")),0.004)
	screen.rotation.x = tilt
	var lit = screen_material(tint,0.3)
	var bar_w = size.x*0.055
	for i in range(6):
		var height = size.y*(0.16+i*0.085)
		box(screen,Vector3(-size.x*0.36+i*bar_w*1.45,height/2-size.y*0.32,0.008),Vector3(bar_w,height,0.004),lit,0.001)
	box(screen,Vector3(size.x*0.22,size.y*0.14,0.008),Vector3(size.x*0.26,size.y*0.11,0.004),lit,0.001)
	box(screen,Vector3(size.x*0.18,-size.y*0.14,0.008),Vector3(size.x*0.17,size.y*0.09,0.004),lit,0.001)
	return screen

# Rubber floor mat that travels with its machine.
static func floor_mat(parent: Node3D, size: Vector2, center: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return box(parent,center+Vector3(0,0.012,0),Vector3(size.x,0.024,size.y),Acabados.superficie(Acabados.SARGA,Color("515864"),Vector3.ONE*2),0.012)

static func rounded_mesh(size: Vector3, radius: float) -> ArrayMesh:
	var key = str(size) + str(radius)
	if meshes.has(key): return meshes[key]
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var uvs = PackedVector2Array()
	var indices = PackedInt32Array()
	var half = size * 0.5
	var r = min(radius, min(half.x, min(half.y, half.z)) * 0.95)
	var inner = half - Vector3.ONE * r
	var faces = [[Vector3.RIGHT,Vector3.BACK,Vector3.UP], [Vector3.LEFT,Vector3.FORWARD,Vector3.UP], [Vector3.UP,Vector3.RIGHT,Vector3.BACK], [Vector3.DOWN,Vector3.RIGHT,Vector3.FORWARD], [Vector3.BACK,Vector3.LEFT,Vector3.UP], [Vector3.FORWARD,Vector3.RIGHT,Vector3.UP]]
	for face in faces:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var base = vertices.size()
		var ue = u.abs().dot(half)
		var ve = v.abs().dot(half)
		var xs = [-ue,-ue+r,ue-r,ue]
		var ys = [-ve,-ve+r,ve-r,ve]
		for j in range(4):
			for i in range(4):
				var p = n * n.abs().dot(half) + u * xs[i] + v * ys[j]
				var q = p.clamp(-inner,inner)
				var normal = (p-q).normalized()
				vertices.append(q+normal*r)
				normals.append(normal)
				uvs.append(Vector2(0.5+xs[i]/(2*ue),0.5+ys[j]/(2*ve)))
		for j in range(3):
			for i in range(3):
				var a = base+j*4+i
				indices.append_array(PackedInt32Array([a,a+1,a+4,a+1,a+5,a+4]))
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	meshes[key] = mesh
	return mesh

static func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, bevel: float = 0.035) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = rounded_mesh(size,bevel)
	# Las piezas pequeñas no se distinguen en el mapa de sombras.
	if size.length_squared()<0.035 or size.y<0.016 or size.x>16 or size.z>16:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = mat
	node.position = pos
	parent.add_child(node)
	return node

static func sphere(parent: Node3D, pos: Vector3, scale_v: Vector3, mat: Material) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	if not meshes.has("esfera"):
		var mesh = SphereMesh.new()
		mesh.radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = 16
		mesh.rings = 8
		meshes["esfera"] = mesh
	node.mesh = meshes["esfera"]
	node.position = pos
	node.scale = scale_v
	node.material_override = mat
	parent.add_child(node)
	return node

static func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material, top: float = -1.0) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	var clave = Vector3(radius,height,radius if top<0 else top)
	if not meshes.has(clave):
		var mesh = CylinderMesh.new()
		mesh.top_radius = clave.z
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = 20
		meshes[clave] = mesh
	node.mesh = meshes[clave]
	if radius<0.03: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = pos
	node.material_override = mat
	parent.add_child(node)
	return node

static func rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var node = cylinder(parent,(a+b)*0.5,radius,a.distance_to(b),mat)
	var direction = (b-a).normalized()
	var axis = Vector3.UP.cross(direction)
	if axis.length() > 0.001:
		node.quaternion = Quaternion(axis.normalized(),acos(clamp(Vector3.UP.dot(direction),-1,1)))
	elif direction.y < 0: node.rotation.x = PI
	return node

static func plant(parent: Node3D, pos: Vector3) -> Node3D:
	var maceta = imported(parent,pos,"Plant_Deco")
	load("res://scripts/art_detail.gd").contact_shadow(maceta,Vector2(0.42,0.42))
	return maceta

# Inverted refill bottle. The shoulder, grip ribs and rounded heel share one mesh.
static func water_cooler(parent: Node3D, pos: Vector3):
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	load("res://scripts/art_detail.gd").contact_shadow(root,Vector2(0.4,0.4))
	var ivory = Acabados.metal(Color("f7f2e5"))
	var graphite = material(Color("455552"))
	var steel = Acabados.metal(Color("afc1bb"))
	box(root,Vector3(0,0.075,0),Vector3(0.39,0.09,0.36),graphite)
	box(root,Vector3(0,0.49,-0.045),Vector3(0.42,0.81,0.30),ivory,0.045)
	box(root,Vector3(0,0.29,0.12),Vector3(0.42,0.40,0.15),ivory)
	for x in [-0.185,0.185]:
		box(root,Vector3(x,0.63,0.13),Vector3(0.05,0.30,0.13),ivory,0.018)
	box(root,Vector3(0,0.80,0.11),Vector3(0.42,0.11,0.17),ivory)
	box(root,Vector3(0,0.49,0.143),Vector3(0.32,0.025,0.12),graphite,0.008)
	for x in [-0.075,0.075]:
		cylinder(root,Vector3(x,0.715,0.145),0.019,0.085,steel)
		box(root,Vector3(x,0.755,0.176),Vector3(0.055,0.022,0.07),material(Color("48978c") if x<0 else Color("d98671")),0.008)
	for y in [0.20,0.24,0.28]:
		box(root,Vector3(0.211,y,-0.035),Vector3(0.005,0.013,0.15),graphite,0.002)
	cylinder(root,Vector3(0,0.89,-0.016),0.119,0.06,graphite)
	var profile = PackedVector2Array([Vector2(0.066,0),Vector2(0.066,0.064),Vector2(0.147,0.121),Vector2(0.168,0.151),Vector2(0.168,0.178),Vector2(0.158,0.184),Vector2(0.158,0.245),Vector2(0.169,0.251),Vector2(0.169,0.273),Vector2(0.158,0.279),Vector2(0.158,0.351),Vector2(0.168,0.36),Vector2(0.168,0.39),Vector2(0.153,0.415),Vector2(0.125,0.428),Vector2(0,0.428)])
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in range(profile.size()-1):
		var a = profile[ring]
		var b = profile[ring+1]
		for side in range(24):
			var left = Vector3(cos(TAU*side/24.0),0,sin(TAU*side/24.0))
			var right = left.rotated(Vector3.UP,-TAU/24.0)
			var points = [left*a.x+Vector3.UP*a.y,right*a.x+Vector3.UP*a.y,left*b.x+Vector3.UP*b.y,right*b.x+Vector3.UP*b.y]
			for index in [0,1,2,1,3,2]:
				var radial = left if index in [0,2] else right
				surface.set_normal((radial*(b.y-a.y)+Vector3.UP*(a.x-b.x)).normalized())
				surface.add_vertex(points[index])
	var jug = MeshInstance3D.new()
	jug.mesh = surface.commit()
	jug.material_override = Acabados.metal(Color("85cbd2"))
	jug.set_meta("fijo",true)
	jug.position = Vector3(0,0.91,-0.016)
	root.add_child(jug)

static func dumbbell(parent: Node3D, pos: Vector3) -> Node3D:
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	rod(root,Vector3(-0.16,0,0),Vector3(0.16,0,0),0.035,material(Color("b7bfc0"),0.5))
	for side in [-1,1]:
		box(root,Vector3(side*0.155,0,0),Vector3(0.12,0.18,0.18),material(Color("4a4a64")),0.04)
	return root

static func bench(parent: Node3D, pos: Vector3, upholstery: Material, frame: Material) -> Node3D:
	if ResourceLoader.exists(VNB+"Flat_Bench.fbx"):
		var root_node = imported(parent,pos,"Flat_Bench")
		box(root_node,Vector3(0,0.34,0),Vector3(0.52,0.1,1.38),upholstery,0.035)
		for z in [-0.54,0.54]: box(root_node,Vector3(0,0.19,z),Vector3(0.46,0.035,0.08),frame,0.01)
		for side in [-1,1]: badge(root_node,Vector3(side*0.262,0.34,0.3),0.28,"roble",Vector3.RIGHT*side)
		detail().bench(root_node,upholstery,frame)
		return root_node
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	for z in [-0.59,0.59]:
		box(root,Vector3(0,0.08,z),Vector3(0.9,0.13,0.19),frame)
		rod(root,Vector3(0,0.13,z),Vector3(0,0.49,z*0.6),0.065,frame)
	box(root,Vector3(0,0.43,0),Vector3(0.14,0.15,1.5),frame)
	box(root,Vector3(0,0.57,0),Vector3(0.56,0.19,1.6),upholstery,0.07)
	box(root,Vector3(0,0.497,0),Vector3(0.6,0.035,1.63),material(Color("e8d9c3")),0.018)
	return root

static func treadmill(parent: Node3D, pos: Vector3) -> Node3D:
	if ResourceLoader.exists(VNB+"Treadmill_1_Main.fbx"):
		var machine = imported(parent,pos,"Treadmill_1_Main")
		var display = box(machine,Vector3(0,1.38,-0.635),Vector3(0.42,0.105,0.012),material(Color("273b3b")),0.005)
		display.rotation.x = -0.48
		var lit = screen_material(Color("80cfbc"))
		for i in range(6):
			var height = 0.014+i*0.008
			box(display,Vector3(-0.15+i*0.024,height/2-0.034,0.008),Vector3(0.016,height,0.004),lit,0.001)
		box(display,Vector3(0.10,0.018,0.008),Vector3(0.105,0.012,0.004),lit,0.001)
		box(display,Vector3(0.10,-0.017,0.008),Vector3(0.063,0.01,0.004),lit,0.001)
		for side in [-1,1]: badge(machine,Vector3(side*0.442,0.095,0.3),0.34,"senda",Vector3.RIGHT*side)
		box(machine,Vector3(0,0.2,0.02),Vector3(0.5,0.012,1.15),Acabados.banda(),0.004).name = "Banda"
		detail().treadmill(machine)
		return machine
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	var frame = material(Color("535470"))
	box(root,Vector3(0,0.16,0),Vector3(1.12,0.25,2.15),frame,0.1)
	box(root,Vector3(0,0.3,0.05),Vector3(0.78,0.04,1.77),material(Color("3e3e56")))
	for x in [-0.47,0.47]:
		rod(root,Vector3(x,0.2,-0.8),Vector3(x,1.35,-0.7),0.06,frame)
		rod(root,Vector3(x,1.1,-0.7),Vector3(x,1.1,-0.05),0.04,frame)
	var screen = box(root,Vector3(0,1.38,-0.7),Vector3(0.91,0.41,0.13),frame)
	screen.rotation.x = -0.4
	box(screen,Vector3(0,0,0.074),Vector3(0.57,0.25,0.018),screen_material(Color("6cacaa")))
	for i in range(3): box(screen,Vector3(-0.15+i*0.15,0.04,0.09),Vector3(0.07,0.08,0.01),material(Color("dbeacb")))
	return root

static func bike(parent: Node3D, pos: Vector3, variant: int = 0) -> Node3D:
	if ResourceLoader.exists(VNB+"Exercise_Bike.fbx"):
		var tones = [Color("c8e5da"),Color("b3d5ec"),Color("f0b9ab"),Color("f5e2bf")]
		var root_node = imported(parent,pos,"Exercise_Bike",tones[clampi(variant,0,3)])
		_dress_bike(root_node,clampi(variant,0,3))
		detail().bike(root_node,clampi(variant,0,3))
		return root_node
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	var paint = [Color("47635c"),Color("5b8f9d"),Color("bc765c"),Color("bca46a")][clampi(variant,0,3)]
	var frame = material(paint,0.12 if variant>=2 else 0.0)
	var dark = material(Color("4a4a64"))
	var steel = material(Color("a8b7ad"),0.35)
	box(root,Vector3(0,0.055,0),Vector3(0.92,0.11,1.32),dark,0.06)
	for z in [-0.43,0.43]:
		cylinder(root,Vector3(0,0.39,z),0.3,0.08,dark).rotation.z = PI/2
	rod(root,Vector3(0,0.39,-0.43),Vector3(0,0.72,0.24),0.055,frame)
	rod(root,Vector3(0,0.72,0.24),Vector3(0,0.39,0.43),0.055,frame)
	rod(root,Vector3(0,0.39,-0.43),Vector3(0,0.39,0.43),0.045,frame)
	cylinder(root,Vector3(0,0.43,0.02),0.12,0.18,steel).rotation.z = PI/2
	rod(root,Vector3(0,0.72,0.24),Vector3(0,1.04,0.24),0.048,steel)
	box(root,Vector3(0,1.06,0.25),Vector3(0.48,0.09,0.29),material([Color("d9876c"),Color("91b4bc"),Color("453f43"),Color("efdfbd")][clampi(variant,0,3)]),0.045)
	rod(root,Vector3(0,0.39,-0.43),Vector3(0,1.03,-0.51),0.05,steel)
	rod(root,Vector3(-0.37,1.03,-0.51),Vector3(0.37,1.03,-0.51),0.045,dark)
	box(root,Vector3(0,1.12,-0.57),Vector3(0.42+variant*0.055,0.18+variant*0.025,0.11),dark)
	box(root,Vector3(0,1.13,-0.633),Vector3(0.3+variant*0.045,0.1+variant*0.018,0.012),screen_material(Color("8ab6ad")))
	for side in [-1,1]:
		rod(root,Vector3(0,0.43,0.02),Vector3(side*0.22,0.31,0.02),0.025,steel)
		box(root,Vector3(side*0.27,0.31,0.02),Vector3(0.22,0.045,0.13),dark)
	if variant>=1:
		box(root,Vector3(0,0.54,0.15),Vector3(0.14,0.13,0.6),frame,0.045)
	if variant>=2:
		for side in [-1,1]: box(root,Vector3(side*0.06,0.39,0.43),Vector3(0.035,0.43,0.43),frame,0.017)
		box(root,Vector3(0,0.19,-0.43),Vector3(0.45,0.16,0.55),frame,0.08)
	if variant>=3:
		box(root,Vector3(0,0.83,-0.1),Vector3(0.48,0.13,0.49),frame,0.08)
		for side in [-1,1]: box(root,Vector3(side*0.34,0.54,0.1),Vector3(0.07,0.34,0.63),material(Color("e4d5a8")),0.025)
	return root

const BIKE_BRANDS = ["kora","nexo","vertice","aster"]

# Brand badges, console and per-tier finish of the imported bike. Every tier
# keeps the parts of the one below: Nexo adds a bottle, Vértice an upholstered
# saddle and matte metal flywheel caps, Aster trim lines and a larger screen.
static func _dress_bike(root_node: Node3D, variant: int):
	var id = BIKE_BRANDS[variant]
	var accent: Color = Brands.info(id).accent
	var seat_tint = accent.lightened(0.25) if variant>=2 else Color.WHITE
	imported(root_node,Vector3.ZERO,"Exercise_Bike_Seat",seat_tint)
	for side in [-1,1]: badge(root_node,Vector3(side*0.082,0.43,0.0),0.24,id,Vector3.RIGHT*side)
	var screen = Vector2(0.13,0.08)*(1.0+variant*0.1)
	readout(root_node,Vector3(0,0.9865,-0.3365),screen,-0.995,accent.lerp(Color("9fe0cf"),0.6))
	var steel = Acabados.metal(Color("c3cdc8"))
	if variant>=1:
		var cage = material(Color("4a4e57"))
		cylinder(root_node,Vector3(0.082,0.7,-0.3),0.032,0.15,material(accent))
		cylinder(root_node,Vector3(0.082,0.79,-0.3),0.014,0.03,cage)
		for y in [0.65,0.74]: cylinder(root_node,Vector3(0.082,y,-0.3),0.036,0.012,cage)
	if variant>=2:
		for side in [-1,1]:
			cylinder(root_node,Vector3(side*0.08,0.37,-0.26),0.075,0.012,material(accent)).rotation.z = PI/2
			cylinder(root_node,Vector3(side*0.086,0.37,-0.26),0.04,0.012,steel).rotation.z = PI/2
	if variant>=3:
		var trim = material(accent)
		for side in [-1,1]:
			box(root_node,Vector3(side*0.08,0.375,0.0),Vector3(0.006,0.012,0.3),trim,0.003)
			box(root_node,Vector3(side*0.08,0.485,0.0),Vector3(0.006,0.012,0.3),trim,0.003)

static func desk(parent: Node3D, pos: Vector3) -> Node3D:
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	load("res://scripts/art_detail.gd").contact_shadow(root,Vector2(1.6,0.54),Vector3(0,0,0.17))
	var wood = Acabados.madera(Color("cda071"),true)
	var canto = Acabados.madera(Color(1.28,1.32,1.41))
	box(root,Vector3(0,0.08,0.2),Vector3(1.78,0.13,0.45),material(Color("405956")),0.018)
	box(root,Vector3(0,0.55,0.2),Vector3(1.9,0.86,0.5),wood,0.055)
	box(root,Vector3(0,0.985,0.2),Vector3(1.88,0.05,0.5),material(Color("795b47")),0.012)
	box(root,Vector3(0,1.05,0.2),Vector3(1.96,0.08,0.58),canto,0.024).set_meta("fijo",true)
	for i in 12:
		box(root,Vector3(-0.814+i*0.148,0.55,0.454),Vector3(0.023,0.843,0.019),Acabados.madera(Color("926948"),true),0.004)
	box(root,Vector3(0.3,1.18,0.1),Vector3(0.08,0.22,0.08),material(Color("424a4b")))
	box(root,Vector3(0.3,1.36,0.11),Vector3(0.44,0.3,0.05),material(Color("424a4b")))
	box(root,Vector3(0.3,1.36,0.08),Vector3(0.36,0.23,0.018),material(Color("a4c1af"))).set_meta("fijo",true)
	plant(root,Vector3(-0.66,1.09,0.2)).scale = Vector3.ONE*0.34
	return root

# Dumbbell tree: one pair rests across each of the three front pegs and the
# heaviest pair lies on the floor at both sides of the base.
const RACK_PEGS = [0.415,0.675,0.93]
const RACK_FLOOR = [-0.48,0.48]

static func weight_rack(parent: Node3D, at: Vector3):
	var stand = imported(parent,at,"Weight_Stand_1")
	badge(stand,Vector3(0,0.525,0.03),0.18,"roble",Vector3.BACK,Vector3.LEFT)
	detail().weight_rack(stand)
	for y in RACK_PEGS: imported(parent,at+Vector3(0,y,0.1),"Dumbbells_1")
	for x in RACK_FLOOR: imported(parent,at+Vector3(x,0.085,0.02),"Dumbbells_1").rotation.y = PI/2

# Air rower, 0.6 × 1.9 m: the fan cage at -z and a rail at sitting height with
# the rolling seat. The seat ("RemoAsiento"), the handle ("Manillar") and its
# chain ("Cadena") follow whoever rows (cardio_moves.gd).
const FAN = Vector3(0,0.37,-0.70)
const FAN_RADIUS = 0.245
static func rower(parent: Node3D, pos: Vector3) -> Node3D:
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	var rubber = Acabados.superficie(Acabados.SARGA,Color("3e504d"),Vector3.ONE*1.5)
	var body = Acabados.metal(Color("586c6b"))
	var teal = material(Color("478d84"))
	var steel = Acabados.metal(Color("c5d2d5"))
	# Rail, its steel track and the two feet.
	box(root,Vector3(0,0.31,0.24),Vector3(0.085,0.075,1.32),Acabados.metal(Color("c5ceca")),0.022)
	box(root,Vector3(0,0.351,0.27),Vector3(0.05,0.01,1.18),steel,0.004)
	box(root,Vector3(0,0.325,0.905),Vector3(0.11,0.12,0.03),rubber,0.012)
	rod(root,Vector3(0,0.3,0.8),Vector3(0,0.05,0.87),0.026,body)
	rod(root,Vector3(-0.22,0.045,0.87),Vector3(0.22,0.045,0.87),0.026,body)
	rod(root,Vector3(0,0.29,-0.5),Vector3(0,0.05,-0.6),0.03,body)
	rod(root,Vector3(-0.25,0.045,-0.6),Vector3(0.25,0.045,-0.6),0.028,body)
	# Fan: a drum with a spoked teal face on each side.
	cylinder(root,FAN,FAN_RADIUS,0.2,rubber).rotation.z = PI/2
	for side in [-1,1]:
		var face = FAN+Vector3.RIGHT*side*0.103
		# La rejilla y los radios se leen juntos a escala de juego. Un
		# disco por lado evita dibujar veinticuatro varillas individuales.
		calca(root,face,Vector2.ONE*0.462,Acabados.adhesivo(Acabados.VOLANTE),Vector3.RIGHT*side)
	# Neck between fan and rail, where the chain comes out.
	box(root,Vector3(0,0.4,-0.49),Vector3(0.1,0.24,0.2),body,0.035)
	# Monitor on its arm.
	rod(root,Vector3(0,0.5,-0.55),Vector3(0,0.9,-0.63),0.018,steel)
	var console = box(root,Vector3(0,0.96,-0.62),Vector3(0.24,0.17,0.045),rubber,0.02)
	console.rotation.x = -0.28
	readout(root,Vector3(0,0.975,-0.599),Vector2(0.19,0.095),-0.28,Color("79bcae"))
	# Foot plates, toes up, each with a heel cup.
	for side in [-1,1]:
		var plate = box(root,Vector3(side*0.12,0.297,-0.333),Vector3(0.115,0.022,0.3),rubber,0.01)
		plate.rotation.x = 0.72
		box(plate,Vector3(0,0.02,0.142),Vector3(0.115,0.035,0.018),teal,0.006)
	rod(root,Vector3(-0.16,0.262,-0.33),Vector3(0.16,0.262,-0.33),0.016,steel)
	_rower_moving_parts(root,rubber,teal,steel)
	badge(root,Vector3(0,0.351,0.72),0.26,"marea",Vector3.UP,Vector3.LEFT)
	detail().rower(root)
	return root

static func _rower_moving_parts(root: Node3D, rubber: Material, teal: Material, steel: Material):
	var moves = load("res://scripts/cardio_moves.gd")
	var seat = Node3D.new()
	seat.name = "RemoAsiento"
	root.add_child(seat)
	seat.position = Vector3(0,moves.ASIENTO.row.y,moves.ASIENTO.row.z)
	box(seat,Vector3(0,-0.028,0),Vector3(0.3,0.055,0.24),rubber,0.026)
	box(seat,Vector3(0,-0.064,0),Vector3(0.13,0.03,0.17),steel,0.008)
	var handle = Node3D.new()
	handle.name = "Manillar"
	root.add_child(handle)
	rod(handle,Vector3(-0.07,0,0),Vector3(0.07,0,0),0.012,steel)
	for side in [-1,1]: rod(handle,Vector3(side*0.07,0,0),Vector3(side*0.26,0,0.012),0.017,rubber)
	box(handle,Vector3(0,0,-0.015),Vector3(0.045,0.03,0.04),teal,0.008)
	var chain = cylinder(root,Vector3.ZERO,0.005,1.0,steel)
	chain.name = "Cadena"
	chain.set_meta("salida",Vector3(0,0.46,-0.4))
	moves.soltar(root,"row")

# Vending machine by J-Toastie (CC BY 3.0). Its glass front is turned to
# local +x so the 1 m side of the footprint holds the machine's width; the
# body is repainted turquoise (drinks) or coral (snacks) and the shelves get
# cans or snack packs behind see-through glass.
const VENDING = "res://assets/models/vending/vending_machine.glb"
const VENDING_SCALE = 0.438
const VENDING_YAW = PI/2.0
const VENDING_CENTER = Vector3(0,0,0.09)

static func vending(parent: Node3D, pos: Vector3, kind: String) -> Node3D:
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	var packed: PackedScene = load(VENDING)
	if packed==null: return root
	var model: Node3D = packed.instantiate()
	root.add_child(model)
	model.scale = Vector3.ONE*VENDING_SCALE
	model.rotation.y = VENDING_YAW
	model.position = -(VENDING_CENTER*VENDING_SCALE).rotated(Vector3.UP,VENDING_YAW)
	var drink = kind=="drink"
	var shell = load("res://assets/models/vending/"+("bebidas" if drink else "snacks")+".png")
	for candidate in model.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = candidate
		for i in range(mesh.mesh.get_surface_count()):
			var source = mesh.get_active_material(i)
			var mat: StandardMaterial3D = source.duplicate() if source is StandardMaterial3D else StandardMaterial3D.new()
			matte(mat)
			if source!=null and source.resource_name=="VendingMachine_Albedo":
				Acabados.esmalte(mat)
				mat.albedo_texture = shell
				mat.albedo_color = Color.WHITE
			if mesh.name.to_lower().contains("glass"):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color = Color(0.85,0.95,0.95,0.28)
			mesh.set_surface_override_material(i,mat)
	_vending_stock(model,drink)
	# Los laterales no comparten UV con la paleta del modelo. Una lámina
	# por cara conserva los controles y la puerta originales.
	var lateral = Acabados.adhesivo(Acabados.SORBO if drink else Acabados.CRUJO)
	for lado in [-1,1]:
		calca(root,Vector3(-0.01,0.70,0.465*lado),Vector2(0.40,1.28),lateral,Vector3.BACK*lado)
	calca(root,Vector3(-0.223,0.70,0),Vector2(0.88,1.28),Acabados.adhesivo(Acabados.PANEL),Vector3.LEFT)
	var brand = Brands.brand_for(kind)
	badge(root,Vector3(0.207,1.356,0.07),0.22,brand,Vector3.RIGHT)
	badge(root,Vector3(0,1.0,0.465),0.4,brand,Vector3.BACK)
	detail().vending(root)
	return root

# Native model units: glass spans about x -0.8..0.47, y 1.75..2.9.
static func _vending_stock(model: Node3D, drink: bool):
	var colors = [Color("e5826b"),Color("f3ead8"),Color("d2b48a"),Color("3fa7a0")]
	for row in range(3):
		var shelf_y = 1.82+float(row)*0.38
		box(model,Vector3(-0.17,shelf_y,0.38),Vector3(1.2,0.03,0.4),material(Color("4a4e57")),0.005)
		for col in range(4):
			var at = Vector3(-0.62+float(col)*0.3,shelf_y+0.17,0.4)
			var paint = material(colors[(row+col+(0 if drink else 1))%colors.size()])
			if drink: cylinder(model,at,0.09,0.3,paint)
			else: box(model,at+Vector3(0,-0.02,0),Vector3(0.22,0.27,0.08),paint,0.02)

static func stool(parent: Node3D, pos: Vector3) -> Node3D:
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	var wood = Acabados.madera(Color("c89e73"),true)
	for x in [-0.21,0.21]:
		for z in [-0.21,0.21]: rod(root,Vector3(x,0.05,z),Vector3(x*0.8,0.55,z*0.8),0.045,wood)
	box(root,Vector3(0,0.59,0),Vector3(0.64,0.15,0.6),Acabados.madera(Color(1.17,1.17,1.17)),0.08)
	return root
