extends RefCounted

# Accounts: save merge, cloud adapter, guest mode and the start screen, with
# a fake GymAuth transport. Run from smoke.gd, which owns check().

const Session = preload("res://scripts/session.gd")
const SaveMerge = preload("res://scripts/save_merge.gd")
const CloudSave = preload("res://scripts/cloud_save.gd")
const WebAuth = preload("res://scripts/web_auth.gd")

class FakeAuth:
	var keys = true
	var status = "signed_out"
	var user = {}
	var cloud_status = "idle"
	var cloud_text = ""
	var sync = {"status":"idle"}
	var calls: Array = []
	var staged = ""
	var written: Array = []
	func configured() -> bool: return keys
	func state() -> Dictionary: return {"configured":keys,"status":status,"user":user,"cloud":{"status":cloud_status},"sync":sync}
	func sign_in(): calls.append("sign_in")
	func sign_up(): calls.append("sign_up")
	func sign_out(): calls.append("sign_out")
	func load_save():
		calls.append("load_save")
		cloud_status = "loading"
	func cloud_data() -> String: return cloud_text
	func stage(text: String): staged = text
	func write_save(text: String): written.append(text)

var t
var stamp = 0
var paths: Array = []

func run(tree):
	t = tree
	stamp = Time.get_ticks_usec()
	Session.decisions_path = "user://smoke-cuentas-%d.cfg" % stamp
	paths.append(Session.decisions_path)
	check_merge()
	check_cloud_adapter()
	check_web_outside_browser()
	check_guest_without_keys()
	check_setup_waits_for_account()
	check_start_screen_guest()
	check_sign_in_flows()
	check_account_game()
	cleanup()

func check(condition: bool, message: String): t.check(condition,message)

func _save_text(visits: int, coins: int, saved_at: int) -> String:
	return JSON.stringify({"version":9,"saved_at":saved_at,"visits":visits,"coins":coins,"level":2 if visits>3 else 1,"decorations":[]})

func _write(path: String, text: String):
	paths.append(path)
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(text)
	file.close()

func check_merge():
	var empty_fresh = _save_text(0,250,100)
	var played = _save_text(5,410,200)
	var older = _save_text(2,300,50)
	check(not SaveMerge.summary("").valid and not SaveMerge.summary("{roto").valid and SaveMerge.summary(played).meaningful and not SaveMerge.summary(empty_fresh).meaningful,"Save summaries spot missing, broken, new and played saves")
	check(SaveMerge.decide(played,older)=="ask" and SaveMerge.decide(empty_fresh,older)=="cloud" and SaveMerge.decide(played,"")=="offer_upload" and SaveMerge.decide(empty_fresh,"")=="fresh","Signing in asks, uses the account, offers an upload or starts fresh")
	check(SaveMerge.newest(played,older)==played and SaveMerge.newest(older,played)==played and SaveMerge.newest("",older)==older and SaveMerge.newest(played,"")==played,"The newer copy of an account save wins")
	var line = SaveMerge.describe(played)
	check("Nivel 2" in line and "410 monedas" in line and "5 visitas" in line and SaveMerge.describe("")=="Sin partida","Save choices show level, coins and visits")

func check_cloud_adapter():
	var off = CloudSave.new()
	off.stage("{}")
	off.flush()
	off.tick(60.0)
	check(not off.enabled and off.status_text().is_empty(),"The cloud adapter is off for guests")
	var fake = FakeAuth.new()
	var cloud = CloudSave.new(fake,true)
	cloud.stage("{\"coins\":1}")
	cloud.stage("{\"coins\":2}")
	cloud.tick(19.0)
	check(fake.staged=="{\"coins\":2}" and fake.written.is_empty() and cloud.status_text()=="Guardando…","Saves reach the page at once but upload after a pause")
	cloud.tick(1.5)
	check(fake.written==["{\"coins\":2}"],"The latest save uploads about every twenty seconds")
	fake.sync = {"status":"offline","pending":true}
	cloud.tick(29.0)
	check(fake.written.size()==1 and cloud.status_text().begins_with("Sin conexión"),"Offline uploads wait and say so")
	cloud.tick(1.5)
	check(fake.written.size()==2,"Offline uploads retry on their own")
	fake.sync = {"status":"saved"}
	check(cloud.status_text()=="Guardado en tu cuenta","A finished upload shows a quiet saved note")

func check_web_outside_browser():
	var web = WebAuth.new()
	web.sign_in()
	web.stage("{}")
	web.write_save("{}")
	check(not web.configured() and web.state().status=="guest" and web.cloud_data().is_empty(),"Outside the browser the account bridge is a silent no-op")

func _game(fake, save_path: String):
	Session.transport_override = fake
	var game = load("res://main.tscn").instantiate()
	game.save_path = save_path
	paths.append(save_path)
	t.root.add_child(game)
	game.set_process(false)
	return game

func check_guest_without_keys():
	Session.reset()
	var fake = FakeAuth.new()
	fake.keys = false
	var game = _game(fake,"user://smoke-guest-%d.json" % stamp)
	var clock = game.day_clock
	game._process(0.5)
	check(game.start_screen==null and not game.cloud.enabled and game.day_clock>clock,"Without account keys the game starts straight away as a guest")
	check(not game.ui.ajustes.cuenta.action.visible and not game.ui.ajustes.cuenta.heading.visible,"Without account keys Ajustes shows no account block")
	game.free()

# Primero la cuenta y después las preguntas del gimnasio nuevo.
func check_setup_waits_for_account():
	Session.reset()
	var previous = t.current_scene
	var game = _game(FakeAuth.new(),"user://smoke-setup-%d.json" % stamp)
	t.current_scene = game
	game.ui.refresh()
	game.ui._process(0.1)
	check(game.start_screen_open() and not game.ui.inicio_abierto(),"The new gym questions wait behind the sign-in card")
	game.start_screen.hide()
	game.ui._process(0.1)
	check(game.ui.inicio_abierto(),"They open once the account is settled")
	t.current_scene = previous
	game.free()

func _buttons(screen) -> Array:
	return screen.body.get_children().filter(func(n): return n is Button)

func check_start_screen_guest():
	Session.reset()
	var fake = FakeAuth.new()
	fake.status = "loading"
	var game = _game(fake,"user://smoke-start-%d.json" % stamp)
	var clock = game.day_clock
	game._process(0.5)
	check(game.start_screen_open() and game.start_screen.view=="loading" and game.day_clock==clock,"With account keys the start card covers the paused gym")
	fake.status = "signed_out"
	game.start_screen.poll()
	var buttons = _buttons(game.start_screen)
	check(buttons.map(func(b): return b.text)==["Iniciar sesión","Crear cuenta"],"The start card offers only sign in and create account: no guest play")
	buttons[0].pressed.emit()
	buttons[1].pressed.emit()
	check(fake.calls.has("sign_in") and fake.calls.has("sign_up"),"The start card opens Clerk sign-in and sign-up")
	game._process(0.5)
	check(game.start_screen_open() and game.day_clock==clock and Session.mode=="","Without an account the gym stays paused behind the card")
	var guest_free = true
	for state in ["loading","cloud_error","error"]:
		fake.status = state if state!="cloud_error" else "signed_in"
		if state=="cloud_error": fake.cloud_status = "error"
		game.start_screen.poll()
		for b in _buttons(game.start_screen):
			if b.text=="Jugar sin cuenta": guest_free = false
	check(guest_free,"No step of the start card lets anyone play without an account")
	game.free()

# One signed-in start, up to the point where the account save has loaded.
func _signed_in(fake, id: String, cloud_status: String, guest_text: String) -> Dictionary:
	Session.reset()
	var path = "user://smoke-signin-%s-%d.json" % [id,stamp]
	if guest_text.is_empty(): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	else: _write(path,guest_text)
	fake.status = "signed_in"
	fake.user = {"id":id,"email":id+"@prueba.test","name":""}
	fake.cloud_status = "idle"
	var game = _game(fake,path)
	game.start_screen.poll()
	var loading = fake.calls.has("load_save") and game.start_screen.view=="cloud_loading"
	fake.cloud_status = cloud_status
	game.start_screen.poll()
	return {"game":game,"loading":loading}

func check_sign_in_flows():
	var played = _save_text(6,520,1000)
	var fake = FakeAuth.new()
	var run = _signed_in(fake,"user_offer","empty",played)
	var screen = run.game.start_screen
	check(run.loading and screen.view=="offer","An empty account offers to keep this browser's progress")
	screen.enter(screen.local_text)
	check(Session.mode=="cloud" and Session.user_id=="user_offer" and Session.adopt_text==played and Session.upload_now and run.game.restarting,"Keeping it moves the browser save into the account and uploads it")
	run.game.free()
	run = _signed_in(fake,"user_offer","empty",played)
	check(run.game.restarting and Session.adopt_text.is_empty(),"The same browser save is not offered twice to one account")
	run.game.free()
	fake.cloud_text = _save_text(9,900,500)
	run = _signed_in(fake,"user_ask","ok",played)
	screen = run.game.start_screen
	var texts = screen.body.get_children().filter(func(n): return n is Panel).map(func(p): return p.get_child(1).text)
	check(screen.view=="ask" and texts.size()==2 and "520 monedas" in texts[0] and "900 monedas" in texts[1],"Two saves with progress ask which to keep, with level, coins and date")
	screen.enter(screen.account_text)
	check(Session.adopt_text==fake.cloud_text and not Session.upload_now,"Keeping the account save does not upload it again")
	run.game.free()
	run = _signed_in(fake,"user_back","ok","")
	check(run.game.restarting and Session.mode=="cloud" and Session.adopt_text==fake.cloud_text and Session.user_label=="user_back@prueba.test","A returning player goes straight into the account save")
	run.game.free()
	run = _signed_in(fake,"user_err","error","")
	check(run.game.start_screen.view=="cloud_error" and not run.game.restarting,"A failed cloud read offers a retry instead of guessing")
	run.game.free()

func check_account_game():
	var fake = FakeAuth.new()
	fake.status = "signed_in"
	var cloud = JSON.parse_string(_save_text(4,777,300))
	cloud["opiniones"] = [{"name":"Sofía","line":"Me encantó la bici.","date":"11:00","day":0}]
	Session.reset()
	Session.start_cloud("user_cloud","Ana",JSON.stringify(cloud),true)
	var game = _game(fake,"user://smoke-unused-%d.json" % stamp)
	check(game.save_path==Session.cache_path("user_cloud") and game.start_screen==null and game.coins==777 and game.comments.size()==1,"Signing in loads the account save, coins and comments")
	check(game.cloud.enabled and fake.written.size()==1 and "\"opiniones\"" in fake.written[0],"A save moved into the account uploads once with its comments")
	game._save()
	check(game.cloud.dirty and "\"coins\":777" in fake.staged,"Every local save is handed to the account sync")
	game.week_day = (game.week_day+1)%7
	game._tick_cloud(0.1)
	check(fake.written.size()==2 and not game.cloud.dirty,"A new day uploads the save right away")
	game.ui.ajustes.cuenta.refresh()
	check(game.ui.ajustes.cuenta.action.text=="Cerrar sesión" and "Ana" in game.ui.ajustes.cuenta.who.text,"Ajustes shows the account and a sign-out button")
	game.sign_out_account()
	check(fake.calls.has("sign_out") and Session.mode=="" and Session.signing_out and game.restarting,"Signing out leaves the account and returns to the start card")
	game.free()
	var after = _game(fake,"user://smoke-after-%d.json" % stamp)
	after.start_screen.poll()
	check(after.start_screen.view=="loading" and not after.restarting,"The old session is ignored while Clerk signs out")
	fake.status = "signed_out"
	after.start_screen.poll()
	check(not Session.signing_out and after.start_screen.view=="signed_out","After signing out the start card offers sign in again")
	after.free()

func cleanup():
	Session.reset()
	Session.signing_out = false
	Session.transport_override = null
	for id in ["user_offer","user_ask","user_back","user_err","user_cloud"]: paths.append(Session.cache_path(id))
	for path in paths:
		for file in [path,path+".opiniones"]:
			if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	Session.decisions_path = "user://cuentas.cfg"
