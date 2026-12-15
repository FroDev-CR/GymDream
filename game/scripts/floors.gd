extends RefCounted

# Floor finishes from ambientCG (CC0): oak planks for the reception side and
# rubber gym flooring under the machines. Every floor material maps its
# texture in world space, so painted cells line up with the floor around them.
const FLOORS = "res://assets/floors/"
const WOOD = "WoodFloor051_1K-JPG"
const RUBBER = "Rubber004_1K-JPG"
# Metres covered by one texture repeat.
const WOOD_TILE = 2.85
const RUBBER_TILE = 1.8
const ROUGHNESS = 0.95
const FLOOR_Y = 0.045
# Brushes: oak, walnut-toned oak, rubber.
const BRUSH_NAMES = ["Roble","Nogal","Goma"]
const OAK = Color(1.10,1.09,1.07)
const WALNUT = Color("b08a68")
# The scanned rubber is near black; lift it to the palette's graphite.
const RUBBER_LIFT = Color(1.7,1.7,1.75)

static func material(kind: String, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	var name = RUBBER if kind=="rubber" else WOOD
	mat.albedo_texture = load(FLOORS+name+"_Color.jpg")
	mat.albedo_color = tint
	mat.normal_enabled = true
	mat.normal_texture = load(FLOORS+name+"_NormalGL.jpg")
	mat.normal_scale = 0.42
	mat.roughness = ROUGHNESS
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var tile = RUBBER_TILE if kind=="rubber" else WOOD_TILE
	mat.uv1_scale = Vector3.ONE/tile
	return mat

static func brush_material(choice: int) -> StandardMaterial3D:
	if choice==2: return material("rubber",RUBBER_LIFT)
	return material("wood",WALNUT if choice==1 else OAK)

static func plane(parent: Node3D, rect: Rect2, height: float, mat: Material) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	# El piso siempre es horizontal. Al fijar las UV en metros del local
	# basta una muestra por mapa, incluso para piezas junto a la escalera.
	var plano = PlaneMesh.new()
	plano.size = rect.size
	var datos = plano.get_mesh_arrays()
	var uv := PackedVector2Array()
	for v in datos[Mesh.ARRAY_VERTEX]:
		uv.append(Vector2(v.x,v.z)+rect.get_center())
	datos[Mesh.ARRAY_TEX_UV] = uv
	var malla = ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,datos)
	node.mesh = malla
	node.material_override = mat
	node.position = Vector3(rect.get_center().x,height,rect.get_center().y)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

# Rubber is applied to individually purchased cells on top of the wood.
static func build(parent: Node3D, extra_width: float = 0.0, fondo := 0.0) -> Array:
	var wood = brush_material(0)
	var rubber = material("rubber",RUBBER_LIFT)
	plane(parent,Rect2(-4.0,-3.0-fondo,8.0+extra_width,6.0+fondo),FLOOR_Y,wood)
	return [wood,rubber]

static func painted_cell(parent: Node3D, center: Vector3) -> MeshInstance3D:
	return plane(parent,Rect2(center.x-0.25,center.z-0.25,0.5,0.5),FLOOR_Y+0.008,null)

# Una superficie para todas las líneas. El material de construcción se
# sigue compartiendo entre ambas plantas y cambia de opacidad al editar.
static func cuadricula(padre: Node3D,celdas: Vector2i,material_lineas: Material):
	var malla = ImmediateMesh.new()
	malla.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var ancho = celdas.x*0.5
	for x in celdas.x+1:
		var pos = -4.0+x*0.5
		_rectangulo(malla,Rect2(pos-0.0045,3.0-celdas.y*0.5,0.009,celdas.y*0.5))
	for z in celdas.y+1:
		var pos = 3.0-(celdas.y-z)*0.5
		_rectangulo(malla,Rect2(-4.0,pos-0.0045,ancho,0.009))
	malla.surface_end()
	var nodo = MeshInstance3D.new()
	nodo.mesh = malla
	nodo.material_override = material_lineas
	nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(nodo)

static func _rectangulo(malla: ImmediateMesh,r: Rect2):
	var a = Vector3(r.position.x,0.067,r.position.y)
	var b = Vector3(r.end.x,0.067,r.position.y)
	var c = Vector3(r.end.x,0.067,r.end.y)
	var d = Vector3(r.position.x,0.067,r.end.y)
	for vertice in [a,b,c,a,c,d]: malla.surface_add_vertex(vertice)
