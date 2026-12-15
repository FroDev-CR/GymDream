extends RefCounted

# Un juego de mapas pequeños compartidos por las dos plantas, el catálogo y
# el exterior. La madera sigue los ejes locales de la pieza al girarla.
const MARMOL = preload("res://assets/acabados/marmol.png")
const LAJA = preload("res://assets/acabados/laja.png")
const ESTUCO = preload("res://assets/acabados/estuco.png")
const FRESNO = preload("res://assets/acabados/fresno.png")
const SATINADO = preload("res://assets/acabados/satinado.png")
const BANDA = preload("res://assets/acabados/banda.png")
const SARGA = preload("res://assets/acabados/sarga.png")
const PRADO = preload("res://assets/acabados/prado.png")
const FILTRO = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
const SORBO = preload("res://assets/acabados/sorbo.svg")
const CRUJO = preload("res://assets/acabados/crujo.svg")
const PANEL = preload("res://assets/acabados/panel.svg")
const VOLANTE = preload("res://assets/acabados/volante.svg")
static var materiales := {}

static func superficie(mapa: Texture2D, tono: Color, escala: Vector3) -> StandardMaterial3D:
	var clave := [mapa,tono,escala]
	if materiales.has(clave): return materiales[clave]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = mapa
	mat.albedo_color = tono
	mat.texture_filter = FILTRO
	mat.uv1_triplanar = true
	mat.uv1_scale = escala
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 0.94
	materiales[clave] = mat
	return mat

static func madera(tono: Color, vertical := false) -> StandardMaterial3D:
	if vertical: return superficie(FRESNO,tono,Vector3(1.4,0.62,1.4))
	# El mapa de roble existente ya tiene las fibras en sentido horizontal.
	return superficie(preload("res://assets/floors/WoodFloor051_1K-JPG_Color.jpg"),tono,Vector3.ONE/2.6)

static func arido(tono: Color) -> StandardMaterial3D:
	return superficie(ESTUCO,tono*Color(0.84,0.84,0.84),Vector3.ONE/1.7)

static func metal(tono: Color) -> StandardMaterial3D:
	var mat := superficie(SATINADO,tono,Vector3(1.0,1.65,1.0))
	satinar(mat)
	return mat

static func satinar(mat: StandardMaterial3D):
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.roughness = 0.77
	mat.metallic_specular = 0.28
	mat.metallic = 0.08

# La paleta y los adhesivos originales usan UV1. La microtextura en UV2
# aporta grano sin deformar el color ni pedir otro pase de dibujo.
static func esmalte(mat: StandardMaterial3D):
	satinar(mat)
	mat.detail_enabled = true
	mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_albedo = SATINADO
	mat.uv2_triplanar = true
	mat.uv2_scale = Vector3.ONE*1.1

static func banda() -> StandardMaterial3D:
	# Cada cinta conserva su propio desplazamiento de animación.
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = BANDA
	mat.albedo_color = Color("b9cacc")
	mat.texture_filter = FILTRO
	mat.roughness = 0.96
	return mat

static func adhesivo(mapa: Texture2D) -> StandardMaterial3D:
	if materiales.has(mapa): return materiales[mapa]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = mapa
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = FILTRO
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mat.roughness = 1.0
	materiales[mapa] = mat
	return mat
