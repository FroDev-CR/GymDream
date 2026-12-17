extends Node3D

# Planar reflection of the same World3D. The player camera is orthographic,
# so a reflected camera can crop the view around the glass at any zoom.
const PANEL = Vector2(1.39,1.47)
const PLANO = 0.042
# En resolución alta, 304 × 380 como máximo, frente a 480 × 300
# al dibujar toda la sala en 16:10.
const ENCUADRE = Vector2(1.76,2.20)
const EXCLUDED_LAYER = 1 << 10
const PARED_IZQUIERDA = 1 << 11
const PARED_FONDO = 1 << 12
# Reflection refreshes per second and its widest capture in pixels; the
# graphics quality (quality.gd) lowers them on slow devices.
static var last_capture_frame = -1
static var refresh_rate = 12.0
static var max_width = 480
var soporte := 0
var capture: SubViewport
var reflected: Camera3D
var glass: ShaderMaterial
var observer: Camera3D
var elapsed = 1.0

static func standing(parent: Node3D,pos: Vector3,camera: Camera3D) -> Node3D:
	var art = preload("res://scripts/art.gd")
	var stand = Node3D.new()
	parent.add_child(stand)
	stand.position = pos
	var bronze = art.Acabados.metal(Color("9d805f"))
	for z in [-0.58,0.58]:
		art.box(stand,Vector3(0,0.055,z),Vector3(0.42,0.07,0.09),bronze,0.02)
		art.box(stand,Vector3(0,0.27,z),Vector3(0.055,0.44,0.055),bronze,0.015)
	var mirror = new()
	stand.add_child(mirror)
	mirror.position.y = 1.03
	mirror.setup(camera)
	return stand

static func mounted(parent: Node3D,pos: Vector3,camera: Camera3D) -> Node3D:
	var soporte = Node3D.new()
	parent.add_child(soporte)
	soporte.position = pos
	var espejo = new()
	soporte.add_child(espejo)
	espejo.position = Vector3(-0.16,1.18,0)
	espejo.setup(camera)
	return soporte

func setup(camera: Camera3D):
	observer = camera
	var art = preload("res://scripts/art.gd")
	var frame = art.box(self,Vector3.ZERO,Vector3(0.075,1.54,1.46),art.Acabados.madera(Color("d9b483"),true),0.025)
	frame.layers = EXCLUDED_LAYER
	var pane = MeshInstance3D.new()
	var quad = QuadMesh.new()
	quad.size = PANEL
	pane.mesh = quad
	pane.rotation.y = PI/2
	pane.position.x = PLANO
	pane.layers = EXCLUDED_LAYER
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	pane.material_override = art.material(Color("accaca"))
	if camera==null or DisplayServer.get_name()=="headless": return
	capture = SubViewport.new()
	capture.world_3d = get_world_3d()
	capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	capture.audio_listener_enable_3d = false
	add_child(capture)
	reflected = Camera3D.new()
	reflected.projection = Camera3D.PROJECTION_ORTHOGONAL
	reflected.far = camera.far
	reflected.size = ENCUADRE.y
	reflected.cull_mask = camera.cull_mask & ~EXCLUDED_LAYER
	capture.add_child(reflected)
	reflected.current = true
	var shader = Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform vec4 ejes;
void fragment(){
	vec2 centro = UV - vec2(0.5);
	vec2 muestra = vec2(0.5) + centro.x*ejes.xy + centro.y*ejes.zw;
	vec3 scene = texture(reflection, muestra).rgb;
	float borde = smoothstep(0.46,0.5,max(abs(centro.x),abs(centro.y)));
	ALBEDO = mix(scene, vec3(0.72,0.86,0.88),0.11+0.055*(1.0-UV.y))*(1.0-0.075*borde);
}"""
	glass = ShaderMaterial.new()
	glass.shader = shader
	glass.set_shader_parameter("reflection",capture.get_texture())
	pane.material_override = glass

func _exit_tree():
	if glass: glass.set_shader_parameter("reflection",null)

func _process(delta):
	if not reflected or not is_visible_in_tree(): return
	elapsed += delta
	if elapsed < 1.0/refresh_rate: return
	elapsed = 0
	var extent = observer.get_viewport().get_visible_rect().size
	var normal = global_basis.x.normalized()
	# La cámara reflejada está detrás del muro que sostiene el espejo.
	# Ocultamos solo ese muro para ver el interior desde ambos lados.
	var muro = (PARED_IZQUIERDA if normal.x>0 else 1<<13) if absf(normal.x)>absf(normal.z) else (PARED_FONDO if normal.z>0 else 1<<14)
	reflected.cull_mask = observer.cull_mask & ~(EXCLUDED_LAYER | (soporte if soporte else muro))
	var centro = global_position+normal*PLANO
	if normal.dot(observer.global_position-centro)<=0.0: return
	var pantalla = Rect2(Vector2.ZERO,extent)
	var radio = (PANEL.length()*0.5)*extent.y/observer.size
	if not pantalla.grow(radio).has_point(observer.unproject_position(centro)): return
	# Spread reflected scene draws across frames, even with a wall of mirrors.
	var frame = Engine.get_process_frames()
	if last_capture_frame==frame:
		elapsed = 1.0/refresh_rate
		return
	last_capture_frame = frame
	# Centrar la cámara virtual sobre el vidrio conserva la escala ortográfica.
	# Cuantizar la resolución evita reasignar el viewport en cada paso del zoom.
	var ancho = clampi(ceili(extent.y*ENCUADRE.x/observer.size/32)*32,96,int(max_width*0.64))
	var tamano = Vector2i(ancho,roundi(ancho*ENCUADRE.y/ENCUADRE.x))
	if capture.size!=tamano: capture.size = tamano
	var forward = (-observer.global_basis.z).bounce(normal)
	reflected.global_position = centro-forward*18.0
	reflected.look_at(centro,observer.global_basis.y.bounce(normal))
	# +U y +V del QuadMesh girado corresponden a -Z y -Y del espejo.
	var u = _proyectar(-global_basis.z*PANEL.x)
	var v = _proyectar(-global_basis.y*PANEL.y)
	glass.set_shader_parameter("ejes",Vector4(u.x,u.y,v.x,v.y))
	capture.render_target_update_mode = SubViewport.UPDATE_ONCE

func _proyectar(eje: Vector3) -> Vector2:
	return Vector2(eje.dot(reflected.global_basis.x),-eje.dot(reflected.global_basis.y))/ENCUADRE
