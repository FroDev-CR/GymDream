extends SceneTree
var fallos := 0

func _initialize():
	call_deferred("verificar")

func check(ok, mensaje):
	if ok: print("PASS: ",mensaje)
	else:
		fallos += 1
		push_error("FAIL: "+mensaje)

func verificar():
	var gym = load("res://main.tscn").instantiate()
	var ruta = "user://validar_club_%d.json"%Time.get_ticks_usec()
	gym.save_path = ruta
	root.add_child(gym)
	gym.set_process(false)
	preload("res://tests/codex_ronda3.gd").new().run(self,gym)
	gym.queue_free()
	await process_frame
	for archivo in [ruta,ruta+".opiniones"]:
		if FileAccess.file_exists(archivo): DirAccess.remove_absolute(ProjectSettings.globalize_path(archivo))
	print("RESULTADO: ",fallos)
	quit(fallos)
