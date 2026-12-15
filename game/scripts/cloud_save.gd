extends RefCounted

# Sends the save to the player's account. Every local save is handed to the
# page right away (it uploads on hide or close); the upload itself happens at
# most every DEBOUNCE seconds, on flush() (day change, exit) and again every
# RETRY seconds while the connection is down. Disabled for guests.

const DEBOUNCE = 20.0
const RETRY = 30.0

var transport = null
var enabled = false
var dirty = false
var since_change = 0.0
var retry_wait = 0.0
var latest = ""

func _init(link = null, on: bool = false):
	transport = link
	enabled = on and link!=null

func stage(text: String):
	if not enabled or text.is_empty(): return
	latest = text
	if not dirty: since_change = 0.0
	dirty = true
	transport.stage(text)

func flush():
	if not enabled or latest.is_empty(): return
	dirty = false
	since_change = 0.0
	retry_wait = 0.0
	transport.write_save(latest)

func tick(delta: float):
	if not enabled: return
	if dirty:
		since_change += delta
		if since_change>=DEBOUNCE: flush()
		return
	if not _sync().get("status","") in ["offline","error"]:
		retry_wait = 0.0
		return
	retry_wait += delta
	if retry_wait>=RETRY: flush()

func status_text() -> String:
	if not enabled: return ""
	var sync = _sync()
	match str(sync.get("status","idle")):
		"saving": return "Guardando en tu cuenta…"
		"saved": return "Guardando…" if dirty else "Guardado en tu cuenta"
		"offline": return "Sin conexión · se guardará al volver"
		"error": return "No se pudo guardar · reintentando"
	return "Guardando…" if dirty else ""

func _sync() -> Dictionary:
	var sync = transport.state().get("sync",{})
	return sync if sync is Dictionary else {}
