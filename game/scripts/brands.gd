extends RefCounted

# Fictional equipment brands of the GymDream world. Every name and emblem is
# original; none stands for a real manufacturer. `plate` is the badge colour,
# `ink` the wordmark, `accent` the emblem and the trim the brand adds to its
# machines. Logos are rendered by tools/brand_logos.gd into assets/brands.
const BRANDS = {
	"kora":{"name":"kora","line":"Bicicletas de inicio","emblem":"ring","plate":Color("f2ead8"),"ink":Color("2f3d3a"),"accent":Color("48978c"),"machines":["Kora Inicio"]},
	"nexo":{"name":"NEXO","line":"Bicicletas urbanas","emblem":"link","plate":Color("34413f"),"ink":Color("eef0e6"),"accent":Color("7fc0cf"),"machines":["Nexo Urban"]},
	"vertice":{"name":"Vértice","line":"Bicicletas de rendimiento","emblem":"peak","plate":Color("f2ead8"),"ink":Color("33403e"),"accent":Color("d98671"),"machines":["Vértice Pro"]},
	"aster":{"name":"ASTER","line":"Bicicletas de gama alta","emblem":"star","plate":Color("2b3433"),"ink":Color("f3e0ac"),"accent":Color("e0b45f"),"machines":["Aster Élite"]},
	"marea":{"name":"marea","line":"Remo de aire","emblem":"wave","plate":Color("eaf1ec"),"ink":Color("29433f"),"accent":Color("3fa7a0"),"machines":["Remo Aire"]},
	"senda":{"name":"SENDA","line":"Caminadoras","emblem":"path","plate":Color("3a4644"),"ink":Color("f4ece0"),"accent":Color("ec8d72"),"machines":["Caminadora"]},
	"roble":{"name":"Roble","line":"Fuerza y bancas","emblem":"plate","plate":Color("efe3cc"),"ink":Color("394634"),"accent":Color("a5784b"),"machines":["Banca","Estante de mancuernas","Estación de mancuernas","Press de banca"]},
	"sorbo":{"name":"sorbo","line":"Bebidas frías","emblem":"drop","plate":Color("f6f3ea"),"ink":Color("24525a"),"accent":Color("4aa9b4"),"machines":["Expendedora de bebidas"]},
	"crujo":{"name":"crujo","line":"Snacks","emblem":"bite","plate":Color("fbefd9"),"ink":Color("5a3a2a"),"accent":Color("dc9a3a"),"machines":["Expendedora de snacks"]}
}

# Brand of every machine kind that is not a bike (bikes use their model id).
const KIND_BRAND = {"treadmill":"senda","rower":"marea","bench":"roble","rack":"roble","dumbbells":"roble","press":"roble","drink":"sorbo","snack":"crujo"}

const LOGO_DIR = "res://assets/brands/"
# Logo images are 4:1 badges.
const LOGO_ASPECT = 4.0

static var _logos = {}
static var _decals = {}

static func brand_for(kind: String, model_id: String = "") -> String:
	if kind=="bike": return model_id if BRANDS.has(model_id) else "kora"
	return str(KIND_BRAND.get(kind,""))

static func info(brand_id: String) -> Dictionary:
	return BRANDS.get(brand_id,{})

static func logo_path(brand_id: String) -> String:
	return LOGO_DIR+brand_id+".png"

static func logo(brand_id: String) -> Texture2D:
	if _logos.has(brand_id): return _logos[brand_id]
	var path = logo_path(brand_id)
	var texture: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_logos[brand_id] = texture
	return texture

# Matte sticker material shared by every badge of one brand.
static func decal_material(brand_id: String) -> StandardMaterial3D:
	if _decals.has(brand_id): return _decals[brand_id]
	var m = StandardMaterial3D.new()
	m.albedo_texture = logo(brand_id)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	_decals[brand_id] = m
	return m
