extends RefCounted

# Small believable parts shared by every machine: contact shadows, rubber
# feet, bolts, console buttons, cables, transport wheels and a subtle fabric
# weave for upholstery. All matte, in the club palette, with no outlines.
const Art = preload("res://scripts/art.gd")

const RUBBER = Color("343a3c")
const STEEL = Color("b9c3bf")
const BOLT = Color("8e9894")

static var _shadow_material: StandardMaterial3D

# Soft dark ellipse on the floor under a machine, so it sits on the ground.
static func contact_shadow(parent: Node3D, size: Vector2, center: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	if _shadow_material==null:
		var imagen = Image.create(64,64,false,Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var uv = (Vector2(x,y)-Vector2(31.5,31.5))/31.5
				var d = pow(uv.x,4)+pow(uv.y,4)
				var peso = 1.0-smoothstep(0.16,1.0,pow(d,0.25))
				imagen.set_pixel(x,y,Color(0.09,0.105,0.105,0.29*peso))
		imagen.generate_mipmaps()
		var texture = ImageTexture.create_from_image(imagen)
		_shadow_material = StandardMaterial3D.new()
		_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_material.albedo_texture = texture
		_shadow_material.render_priority = -1
	var quad = PlaneMesh.new()
	quad.size = size*1.25
	var node = MeshInstance3D.new()
	node.name = "Sombra"
	node.mesh = quad
	node.material_override = _shadow_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = center+Vector3(0,0.004,0)
	parent.add_child(node)
	return node

static func foot(parent: Node3D, pos: Vector3, size: Vector3) -> MeshInstance3D:
	return Art.box(parent,pos,size,Art.material(RUBBER),minf(size.y*0.45,0.012))

# Hex-headed bolts on a surface whose outward normal is `normal`.
static func bolts(parent: Node3D, points: Array, normal: Vector3, radius: float = 0.011):
	for point in points:
		var head = Art.cylinder(parent,point+normal.normalized()*0.004,radius,0.008,Art.material(BOLT))
		head.mesh.radial_segments = 6
		_align(head,normal)

static func button_row(parent: Node3D, origin: Vector3, count: int, step: Vector3, colors: Array, size: Vector3 = Vector3(0.022,0.008,0.016)):
	for i in count:
		Art.box(parent,origin+step*i,size,Art.material(Color(colors[i%colors.size()])),0.003)

# A cable through the given points, with a small grommet at each end.
static func cable(parent: Node3D, points: Array, radius: float = 0.006):
	var mat = Art.material(Color("2c3233"))
	for i in range(points.size()-1): Art.rod(parent,points[i],points[i+1],radius,mat)
	for i in range(1,points.size()-1): Art.sphere(parent,points[i],Vector3.ONE*radius*2.0,mat)
	for end in [points[0],points[-1]]: Art.sphere(parent,end,Vector3.ONE*radius*3.0,mat)

# Transport wheel turning about the x axis.
static func wheel(parent: Node3D, pos: Vector3, radius: float = 0.035, width: float = 0.025):
	Art.cylinder(parent,pos,radius,width,Art.material(RUBBER)).rotation.z = PI/2
	Art.cylinder(parent,pos,radius*0.45,width+0.006,Art.material(STEEL)).rotation.z = PI/2

# Fine weave with a stitched border band, almost white so it only shades the
# colour it multiplies. Used triplanar so any mesh can wear it.
static func upholster(mat: StandardMaterial3D):
	mat.albedo_texture = Art.Acabados.SARGA
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE*1.7
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

static func _align(node: Node3D, normal: Vector3):
	var direction = normal.normalized()
	var axis = Vector3.UP.cross(direction)
	if axis.length()>0.001: node.quaternion = Quaternion(axis.normalized(),acos(clampf(Vector3.UP.dot(direction),-1,1)))
	elif direction.y<0: node.rotation.x = PI
