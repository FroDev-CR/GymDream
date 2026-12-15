extends RefCounted

# Datos de la cuenta que muestra la interfaz: nombre, correo, desde cuándo
# juega y su foto. Salen del puente web (gym-auth.js); como invitado quedan
# vacíos. La foto tarda en bajar: se consulta cada segundo, pocas veces.

const Session = preload("res://scripts/session.gd")
const INTENTOS = 30
const MESES = ["enero","febrero","marzo","abril","mayo","junio","julio","agosto","septiembre","octubre","noviembre","diciembre"]

var nombre = ""
var correo = ""
var desde = ""
var foto: Texture2D
var intentos = 0
var espera = 0.0

func conectada() -> bool:
	return Session.cloud()

func nombre_visible() -> String:
	return nombre if not nombre.is_empty() else ("Tu cuenta" if conectada() else "Invitado")

func leer():
	if not conectada(): return
	var state: Dictionary = Session.transport().state()
	var user = state.get("user",{})
	if not user is Dictionary: return
	nombre = str(user.get("name",""))
	correo = str(user.get("email",""))
	if nombre.is_empty(): nombre = Session.user_label
	desde = fecha(str(user.get("joined","")))

# Busca la foto hasta encontrarla; true cuando acaba de llegar.
func actualizar(delta: float) -> bool:
	if not conectada() or foto!=null or intentos>=INTENTOS: return false
	espera -= delta
	if espera>0.0: return false
	espera = 1.0
	intentos += 1
	if nombre.is_empty(): leer()
	var link = Session.transport()
	if not link.has_method("avatar"): return false
	foto = textura(str(link.avatar()))
	return foto!=null

# PNG en base64 a textura; null si no es una imagen válida.
static func textura(base64: String) -> Texture2D:
	if base64.is_empty(): return null
	var bytes = Marshalls.base64_to_raw(base64)
	# Firma de PNG: evita que el motor registre un error con otros datos.
	if bytes.size()<8 or bytes[0]!=0x89 or bytes[1]!=0x50 or bytes[2]!=0x4e or bytes[3]!=0x47: return null
	var image = Image.new()
	if image.load_png_from_buffer(bytes)!=OK: return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

# "2026-12-09T…" -> "9 de diciembre de 2026".
static func fecha(iso: String) -> String:
	var parts = iso.left(10).split("-")
	if parts.size()!=3 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int(): return ""
	var month = int(parts[1])
	if month<1 or month>12: return ""
	return "%d de %s de %s" % [int(parts[2]),MESES[month-1],parts[0]]
