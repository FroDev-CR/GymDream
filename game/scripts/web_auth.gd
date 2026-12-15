extends RefCounted

# Talks to window.GymAuth (game/web/gym-auth.js). Outside the web export, or
# when the page has no account keys, every call is a harmless no-op and the
# game stays in guest mode. Tests replace this with a fake of the same shape.

var api = null

func _init():
	if OS.has_feature("web"): api = JavaScriptBridge.get_interface("GymAuth")

func configured() -> bool:
	return api!=null and bool(api.configured)

# Parsed copy of GymAuth.stateJson(): status, user, cloud and sync.
func state() -> Dictionary:
	if api==null: return {"configured":false,"status":"guest"}
	var parsed = JSON.parse_string(str(api.stateJson()))
	return parsed if parsed is Dictionary else {"configured":false,"status":"error","error":"Estado no válido"}

func sign_in():
	if api!=null: api.signIn()

func sign_up():
	if api!=null: api.signUp()

func sign_out():
	if api!=null: api.signOut()

func load_save():
	if api!=null: api.loadSave()

func cloud_data() -> String:
	return "" if api==null else str(api.cloudData())

# Round account photo as a base64 PNG; "" until it is ready.
func avatar() -> String:
	return "" if api==null else str(api.avatar())

# Keeps the latest save in the page, which uploads it on hide or close.
func stage(text: String):
	if api!=null: api.stage(text)

func write_save(text: String):
	if api!=null: api.writeSave(text)
