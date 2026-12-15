extends RefCounted

# How this visit plays: not chosen yet, as a guest, or with an account. The
# values are static so they survive reload_current_scene(), which is how the
# game switches between the guest save and the account save.

const WebAuth = preload("res://scripts/web_auth.gd")
const GUEST_PATH = "user://gym-lab-v1.json"
static var decisions_path = "user://cuentas.cfg"

static var mode = ""            # "", "guest" or "cloud"
static var user_id = ""
static var user_label = ""
static var adopt_text = ""      # save to start from after the reload
static var upload_now = false   # send it to the account right away
static var signing_out = false  # ignore the old session until Clerk drops it
static var transport_override = null
static var _web = null

static func transport():
	if transport_override!=null: return transport_override
	if _web==null: _web = WebAuth.new()
	return _web

static func cloud() -> bool:
	return mode=="cloud" and not user_id.is_empty()

# Local copy of an account's save, kept apart from the guest save.
static func cache_path(id: String) -> String:
	var safe = ""
	for c in id:
		if c.is_valid_identifier() or c.is_valid_int(): safe += c
	return "user://gym-lab-%s.json" % safe.left(64)

static func start_cloud(id: String, label: String, text: String, upload: bool):
	mode = "cloud"
	user_id = id
	user_label = label
	adopt_text = text
	upload_now = upload

static func play_as_guest():
	mode = "guest"
	user_id = ""
	user_label = ""
	adopt_text = ""
	upload_now = false

static func reset():
	play_as_guest()
	mode = ""

# Once the player chose what to do with this browser's guest save for an
# account, the same guest save is not offered again.
static func guest_decided(id: String, saved_at: int) -> bool:
	var file = ConfigFile.new()
	if file.load(decisions_path)!=OK: return false
	return file.has_section_key("guest_decided",id) and int(file.get_value("guest_decided",id,-1))==saved_at

static func remember_guest_decision(id: String, saved_at: int):
	var file = ConfigFile.new()
	file.load(decisions_path)
	file.set_value("guest_decided",id,saved_at)
	file.save(decisions_path)
