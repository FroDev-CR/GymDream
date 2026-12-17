extends RefCounted

# Graphics quality that adapts to the device (rendimiento). It watches the
# real frame time and, when the game cannot hold about 48 frames per
# second, steps down one level: first antialiasing, then the mirror's
# refresh, the 3D resolution and the shadow map. It never steps back up in
# the same session, so it cannot flicker between levels; the level reached
# is remembered for the next launch on this device. Phones and tablets
# start at light quality, and on dense screens the 3D is drawn at no
# more than 1.5 pixels per point (the interface stays sharp).

const WallMirror = preload("res://scripts/wall_mirror.gd")
const SETTINGS_PATH = "user://calidad.cfg"
const LEVELS = [
	{"name":"Alta","msaa":Viewport.MSAA_2X,"scale":1.0,"mirror_fps":12.0,"mirror_width":480,"shadow":2048},
	{"name":"Media","msaa":Viewport.MSAA_DISABLED,"scale":1.0,"mirror_fps":8.0,"mirror_width":400,"shadow":2048},
	{"name":"Ligera","msaa":Viewport.MSAA_DISABLED,"scale":0.78,"mirror_fps":4.0,"mirror_width":320,"shadow":1024},
	{"name":"Mínima","msaa":Viewport.MSAA_DISABLED,"scale":0.62,"mirror_fps":2.0,"mirror_width":240,"shadow":1024}
]
const MOBILE_START = 2
const MAX_PIXEL_DENSITY = 1.5
# A window of real time judged at once, and the calm time after a start or
# a change (shaders compile, the page loads).
const WINDOW = 2.5
const SETTLE = 4.0
# Slow when both the average and the median frame miss this (48 fps):
# the median ignores a single hitch, the average a lucky streak.
const SLOW_FRAME = 1.0/48.0
# Frames longer than this mean the tab was hidden or the game loading.
const PAUSE_FRAME = 0.25

var viewport: Viewport
var level = 0
var settle = SETTLE
var frames: Array = []
var window_time = 0.0
var enabled = true
var touch := false
var settings_path = SETTINGS_PATH
# False when the player fixed a level in Ajustes: it then never changes.
var automatic = true

func _init(target: Viewport, active: bool = true, path: String = SETTINGS_PATH):
	viewport = target
	enabled = active
	settings_path = path
	level = clampi(_saved_level(path),0,LEVELS.size()-1)
	automatic = _saved_automatic(path)
	touch = touch_device()
	if automatic and touch: level = maxi(level,MOBILE_START)
	apply()

static func touch_device() -> bool:
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"): return true
	if OS.has_feature("web"): return JavaScriptBridge.eval("window.matchMedia('(pointer:coarse)').matches",true)==true
	return "--phone-preview" in OS.get_cmdline_user_args()

static func _saved_level(path: String) -> int:
	var config = ConfigFile.new()
	if config.load(path)!=OK: return 0
	return int(config.get_value("graficos","nivel",0))

static func _saved_automatic(path: String) -> bool:
	var config = ConfigFile.new()
	if config.load(path)!=OK: return true
	return bool(config.get_value("graficos","automatica",true))

# Choice from Ajustes: a level, or -1 to adapt again from the best one.
func choose(value: int):
	automatic = value<0
	level = MOBILE_START if automatic and touch else clampi(value,0,LEVELS.size()-1)
	apply()
	_save_level()
	_restart(SETTLE)

func _save_level():
	var config = ConfigFile.new()
	config.set_value("graficos","automatica",automatic)
	config.set_value("graficos","nivel",level)
	config.save(settings_path)

func current() -> Dictionary:
	return LEVELS[level]

func apply():
	var settings: Dictionary = current()
	WallMirror.refresh_rate = float(settings.mirror_fps)
	WallMirror.max_width = int(settings.mirror_width)
	if viewport==null: return
	viewport.msaa_3d = settings.msaa
	var density = DisplayServer.screen_get_scale()
	if OS.has_feature("web"):
		var ratio = JavaScriptBridge.eval("window.devicePixelRatio || 1",true)
		if ratio!=null: density = float(ratio)
	viewport.scaling_3d_scale = float(settings.scale)*density_factor(density)
	# Keep baked contact shadows. Skip the extra geometry pass on slow GPUs.
	if viewport.is_inside_tree():
		for light in viewport.get_tree().get_nodes_in_group("gym_sun"):
			if light.get_viewport()==viewport:
				light.shadow_enabled = level<2
				light.shadow_blur = 2.5 if level==0 else 1.0
	RenderingServer.directional_shadow_atlas_set_size(int(settings.shadow),true)

# Share of the screen's pixels the 3D needs: 1 up to 1.5 pixels per point.
static func density_factor(screen_scale: float) -> float:
	return clampf(MAX_PIXEL_DENSITY/maxf(1.0,screen_scale),0.5,1.0)

# Feeds one real frame. Returns true when the quality just stepped down.
func update(delta: float) -> bool:
	if not enabled or not automatic or level>=LEVELS.size()-1: return false
	if delta>PAUSE_FRAME:
		_restart(SETTLE*0.5)
		return false
	if settle>0.0:
		settle -= delta
		return false
	frames.append(delta)
	window_time += delta
	if window_time<WINDOW: return false
	var slow = is_slow(frames)
	_restart(0.0)
	if not slow: return false
	level += 1
	apply()
	_save_level()
	_restart(SETTLE)
	return true

static func is_slow(samples: Array) -> bool:
	if samples.is_empty(): return false
	var total = 0.0
	for value in samples: total += float(value)
	var sorted = samples.duplicate()
	sorted.sort()
	return total/samples.size()>SLOW_FRAME and float(sorted[sorted.size()/2])>SLOW_FRAME

func _restart(wait: float):
	frames = []
	window_time = 0.0
	settle = maxf(settle,wait)
