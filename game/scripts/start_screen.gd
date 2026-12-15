extends CanvasLayer

# Start card over the paused gym: sign in or create an account. When the
# page has account keys an account is required to play. Once signed in it loads the account save, settles it against this
# browser's guest save (asking when both have progress) and reloads the
# scene into the account. Only shown when the page has account keys.

const Session = preload("res://scripts/session.gd")
const SaveMerge = preload("res://scripts/save_merge.gd")
const UITheme = preload("res://scripts/ui_theme.gd")
const POLL = 0.25
const CARD_WIDTH = 470.0

var game
var view = ""
var card: Panel
var body: Control
var poll_wait = 0.0
var user_id = ""
var user_label = ""
var local_text = ""
var account_text = ""
var cloud_text = ""

func _ready():
	layer = 20
	var shade = ColorRect.new()
	shade.color = Color(0.07,0.13,0.11,0.42)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.theme = UITheme.build()
	add_child(shade)
	card = game.ui.panel(shade,Vector2.ZERO,Vector2(CARD_WIDTH,300))
	game.ui.club_sign(card,"GymDream",Vector2(CARD_WIDTH-10,54),"star")
	body = Control.new()
	body.position = Vector2(26,78)
	body.size = Vector2(CARD_WIDTH-52,400)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body)
	poll()

func _process(delta):
	poll_wait += delta
	if poll_wait<POLL: return
	poll_wait = 0.0
	poll()

# Reads the account state and shows the matching step.
func poll():
	var link = Session.transport()
	var state: Dictionary = link.state()
	match str(state.get("status","")):
		"loading": show_view("loading")
		"signed_out":
			Session.signing_out = false
			show_view("signed_out")
		"signed_in": _signed_in(link,state)
		"guest": play_as_guest()
		_: show_view("error")

func _signed_in(link, state: Dictionary):
	if Session.signing_out:
		show_view("loading")
		return
	if view in ["ask","offer"]: return
	var cloud = state.get("cloud",{})
	match str(cloud.get("status","idle") if cloud is Dictionary else "idle"):
		"idle":
			link.load_save()
			show_view("cloud_loading")
		"loading": show_view("cloud_loading")
		"ok","empty": _settle(link,state)
		_: show_view("cloud_error")

# Picks the account save (newest of the local cache and the cloud) and
# decides whether this browser's guest progress has to be offered.
func _settle(link, state: Dictionary):
	var user = state.get("user",{})
	user_id = str(user.get("id",""))
	user_label = str(user.get("name","")) if not str(user.get("name","")).is_empty() else str(user.get("email",""))
	cloud_text = link.cloud_data() if str(state.cloud.status)=="ok" else ""
	account_text = SaveMerge.newest(_read(Session.cache_path(user_id)),cloud_text)
	local_text = _read(game.save_path)
	if Session.guest_decided(user_id,int(SaveMerge.summary(local_text).saved_at)): local_text = ""
	match SaveMerge.decide(local_text,account_text):
		"ask": show_view("ask")
		"offer_upload": show_view("offer")
		"cloud": enter(account_text)
		_: enter("")

# Starts the account with the given save and reloads the scene into it.
func enter(text: String):
	if SaveMerge.summary(local_text).meaningful:
		Session.remember_guest_decision(user_id,int(SaveMerge.summary(local_text).saved_at))
	Session.start_cloud(user_id,user_label,text,not text.is_empty() and text!=cloud_text)
	visible = false
	game.restart_for_account()

func play_as_guest():
	Session.play_as_guest()
	visible = false
	queue_free()

func show_view(next: String):
	if view==next: return
	view = next
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var ui = game.ui
	var width = body.size.x
	var y = 0.0
	match next:
		"signed_out":
			y = _text("Entrá con tu cuenta para jugar: tu gimnasio se guarda y seguís donde lo dejaste.",y)
			ui.button(body,"Iniciar sesión",Vector2(0,y),Vector2(width,46),func(): Session.transport().sign_in(),true)
			ui.button(body,"Crear cuenta",Vector2(0,y+56),Vector2(width,46),func(): Session.transport().sign_up())
			y += 102
		"loading": y = _text("Conectando con las cuentas…",y)
		"cloud_loading": y = _text("Cargando tu partida…",y)
		"cloud_error":
			y = _text("No se pudo leer tu partida. Revisa tu conexión.",y)
			ui.button(body,"Reintentar",Vector2(0,y),Vector2(width,46),_retry,true)
			y += 46
		"offer":
			y = _text("Tienes progreso en este navegador. ¿Lo guardamos en tu cuenta?",y)
			y = _save_card("Este navegador",local_text,y)
			ui.button(body,"Guardar en mi cuenta",Vector2(0,y),Vector2(width,46),func(): enter(local_text),true)
			ui.button(body,"Empezar de cero",Vector2(0,y+56),Vector2(width,46),func(): enter(""))
			y += 102
		"ask":
			y = _text("Hay una partida en este navegador y otra en tu cuenta. ¿Cuál conservas?",y)
			y = _save_card("Este navegador",local_text,y)
			ui.button(body,"Conservar la de este navegador",Vector2(0,y),Vector2(width,44),func(): enter(local_text))
			y = _save_card("Tu cuenta",account_text,y+56)
			ui.button(body,"Conservar la de mi cuenta",Vector2(0,y),Vector2(width,44),func(): enter(account_text),true)
			y += 44
		_:
			y = _text("No se pudo conectar con las cuentas. Revisá tu conexión y volvé a intentar.",y)
			ui.button(body,"Reintentar",Vector2(0,y),Vector2(width,46),_reload_page,true)
			y += 46
	_fit(y)

func _text(message: String, y: float) -> float:
	var line = game.ui.label(body,message,Vector2(0,y),16,UITheme.INK,body.size.x)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.custom_minimum_size.x = body.size.x
	line.size = Vector2(body.size.x,0)
	return y+maxi(line.get_line_count(),1)*line.get_line_height()+16

# Clerk failed to load: reloading the page is the only clean retry.
func _reload_page():
	if OS.has_feature("web"): JavaScriptBridge.eval("location.reload()")
	else: poll()

func _save_card(title: String, text: String, y: float) -> float:
	var box = game.ui.panel(body,Vector2(0,y),Vector2(body.size.x,74),UITheme.CARD)
	game.ui.label(box,title,Vector2(14,8),14,UITheme.ACCENT)
	game.ui.label(box,SaveMerge.describe(text),Vector2(14,28),13,UITheme.MUTED)
	return y+84

func _retry():
	Session.transport().load_save()
	show_view("cloud_loading")

# Centers the card and sizes it to the current step.
func _fit(content_height: float):
	var height = 78+content_height+26
	card.size = Vector2(CARD_WIDTH,height)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -CARD_WIDTH/2
	card.offset_right = CARD_WIDTH/2
	card.offset_top = -height/2
	card.offset_bottom = height/2

func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
