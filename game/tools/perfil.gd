extends SceneTree

# Frame cost of a busy day, split by part of the game loop (main.gd
# _process): calendar, clients, street, events, interface and rendering.
# Run with a window: --path . --resolution 1280x800 --disable-vsync
#   --script res://tools/perfil.gd -- <label>
# Prints one PERFIL line per part with the median and 95th percentile in ms.

const WARMUP = 120
const SAMPLES = 900
const DT = 1.0/60.0

var parts = {}
var slow: Array = []

func _initialize():
	call_deferred("run")

func _time(name: String, start: int):
	if not parts.has(name): parts[name] = []
	parts[name].append((Time.get_ticks_usec()-start)/1000.0)

func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var g = load("res://main.tscn").instantiate()
	g.save_path = "user://perfil-%d.json" % Time.get_ticks_usec()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.reset_demo()
	g.skip_tutorial()
	g.ui.toast_panel.hide()
	g.coins = 5000
	g.start_campaign("music")
	# A full house: every named client arrives over the next game minutes.
	var schedule: Array = []
	var at = g.day_clock+0.2
	for profile in g.Content.people_for_level(1):
		schedule.append({"id":profile.id,"at":at,"machine":"treadmill","amenity":"drink","routine":4})
		at += 0.15
	g.sim.day_schedule = schedule
	g.sim.next_appointment = 0
	var args = OS.get_cmdline_user_args()
	if "sin-espejo" in args:
		for node in g.find_children("*","Node3D",true,false):
			if node.get_script()==preload("res://scripts/wall_mirror.gd"): node.set_process(false)
	if "sin-sombra-gente" in args:
		for node in g.customer_nodes.values():
			for mesh in node.find_children("*","GeometryInstance3D",true,false): mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if "sin-sombras" in args: g.sun.shadow_enabled = false
	if "sin-msaa" in args: root.msaa_3d = Viewport.MSAA_DISABLED
	if "escala-75" in args: root.scaling_3d_scale = 0.75
	if "sombra-1024" in args: RenderingServer.directional_shadow_atlas_set_size(1024,true)
	for arg in args:
		if arg.begins_with("nivel-"):
			var Quality = preload("res://scripts/quality.gd")
			var quality = Quality.new(root,false)
			quality.level = int(arg.trim_prefix("nivel-"))
			quality.apply()
	if "catalogo" in args: g.ui.open_drawer(true)
	var ui_timer = 0.0
	var frame_start = Time.get_ticks_usec()
	for frame in range(WARMUP+SAMPLES):
		var keep = frame>=WARMUP
		var t = Time.get_ticks_usec()
		g._advance_calendar(DT*g.calendar_rate)
		if keep: _time("calendario",t)
		t = Time.get_ticks_usec()
		for c in g.clients:
			var stage_before = str(c.stage)
			var tc = Time.get_ticks_usec()
			g._update_client(c,DT)
			var spent = (Time.get_ticks_usec()-tc)/1000.0
			if keep and spent>1.5: slow.append("%s %s→%s %.1f" % [c.id,stage_before,c.stage,spent])
		if keep: _time("clientes",t)
		t = Time.get_ticks_usec()
		g._update_street(DT)
		if keep: _time("vereda",t)
		t = Time.get_ticks_usec()
		g._announce_events()
		g.gym_audio.update_visits(DT,g.clients)
		g.receptionist.animate(DT,"idle")
		g._update_sky()
		if keep: _time("eventos",t)
		t = Time.get_ticks_usec()
		ui_timer += DT
		if ui_timer>0.2:
			ui_timer = 0.0
			g.ui.refresh()
		if keep: _time("interfaz",t)
		t = Time.get_ticks_usec()
		await process_frame
		if keep:
			_time("dibujo y motor",t)
			parts.get_or_add("cuadro",[]).append((Time.get_ticks_usec()-frame_start)/1000.0)
			parts.get_or_add("llamadas",[]).append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		frame_start = Time.get_ticks_usec()
	var on_foot = g.clients.filter(func(c): return c.stage!="offsite").size()
	var label = args[0] if OS.get_cmdline_user_args().size()>0 else "medicion"
	print("PERFIL %s clientes en el club al final: %d" % [label,on_foot])
	for name in ["calendario","clientes","vereda","eventos","interfaz","dibujo y motor","cuadro","llamadas"]:
		var values: Array = parts[name]
		values.sort()
		print("PERFIL %s %s mediana %.3f p95 %.3f max %.3f" % [label,name,values[values.size()/2],values[ceili(values.size()*0.95)-1],values.back()])
	if "lentos" in args:
		for line in slow: print("LENTO ",line)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	quit()
