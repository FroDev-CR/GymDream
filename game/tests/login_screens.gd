extends SceneTree

# Captures the account screens with a fake GymAuth. Run without --headless:
#   godot --path game --resolution 1440x900 --script res://tests/login_screens.gd -- <out_dir>

const Accounts = preload("res://tests/accounts.gd")
const Session = preload("res://scripts/session.gd")
const GUEST = "user://login-screens-guest.json"

func _initialize():
	call_deferred("run")

func _shot(dir: String, name: String):
	for i in range(4): await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir.path_join(name+".png"))

func _save_text(visits: int, coins: int, level: int, saved_at: int) -> String:
	return JSON.stringify({"version":9,"saved_at":saved_at,"visits":visits,"coins":coins,"level":level,"decorations":[]})

func run():
	var args = OS.get_cmdline_user_args()
	var dir = args[0] if args.size()>0 else ProjectSettings.globalize_path("user://")
	Session.decisions_path = "user://login-screens.cfg"
	var fake = Accounts.FakeAuth.new()
	Session.transport_override = fake
	var file = FileAccess.open(GUEST,FileAccess.WRITE)
	file.store_string(_save_text(14,640,2,int(Time.get_unix_time_from_system())-3600))
	file.close()
	var game = load("res://main.tscn").instantiate()
	game.save_path = GUEST
	root.add_child(game)
	game.start_screen.poll()
	await _shot(dir,"login-inicio")
	fake.status = "signed_in"
	fake.user = {"id":"user_capturas","email":"ana@ejemplo.com","name":"Ana"}
	fake.cloud_status = "ok"
	fake.cloud_text = _save_text(31,1280,3,int(Time.get_unix_time_from_system())-86400)
	game.start_screen.poll()
	await _shot(dir,"login-elegir")
	game.free()
	Session.reset()
	Session.start_cloud("user_capturas","Ana",fake.cloud_text,false)
	fake.sync = {"status":"saved"}
	var account = load("res://main.tscn").instantiate()
	root.add_child(account)
	account._save()
	account.cloud.flush()
	account.ui.refresh()
	await _shot(dir,"login-guardado")
	account.ui.open_settings()
	account.ui.refresh()
	await _shot(dir,"login-ajustes")
	account.free()
	for path in [GUEST,Session.cache_path("user_capturas"),Session.cache_path("user_capturas")+".opiniones","user://login-screens.cfg"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit()
