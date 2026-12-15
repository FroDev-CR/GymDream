extends Node

const SETTINGS = "user://gym-audio.cfg"
const BASE_DB = {"room":-20.0,"motor":-16.0,"pedal":-13.0,"row":-12.0,"clank":-17.0,"step":-13.0,"tap":-15.0,"coin":-13.0,"chime":-11.0,"fanfare":-10.0,"place":-11.0}
# Codex: niveles relativos al golpe de las obras. Los sonidos de interfaz
# y de ambiente dejan espacio para las acciones que confirma el jugador.
const CLUB_DB = {
	"equipo":-10.0,"pesas":-11.0,"madera":-13.0,"goma":-14.0,"cristal":-14.0,
	"giro":-15.0,"tomar":-18.0,"guardar":-14.0,"reparar":-13.0,"bloqueado":-16.0,
	"muestra":-18.0,"pintar":-16.0,"acabado":-13.0,"comprar":-13.0,
	"subir":-17.0,"bajar":-17.0,"pagina":-17.0,"entrada":-21.0,"bebida":-19.0,"snack":-19.0
}
const PAUSA_MS = {"pintar":95,"madera":85,"goma":85,"muestra":65,"bloqueado":260,"tomar":85,"entrada":2400,"bebida":550,"snack":550,"pagina":110}
const AMBIENTE = ["entrada","bebida","snack","step","fanfare","chime"]
var ultimos := {}
var toque_pendiente := false
const MUSIC_DB = -15.0
const MACHINE = {"treadmill":"motor","bike":"pedal","rower":"row","dumbbells":"clank","press":"clank"}
const LOOPS = ["room","motor","pedal","row","clank"]
var settings_path = SETTINGS
var players = {}
var volume = 0.65
var muted = false
var music_volume = 0.4
var music: AudioStreamPlayer
var unlocked = false
var step_clock = 0.0

func _ready():
	var prefs = ConfigFile.new()
	if prefs.load(settings_path)==OK:
		volume = clampf(float(prefs.get_value("sound","volume",volume)),0,1)
		muted = bool(prefs.get_value("sound","muted",false))
		music_volume = clampf(float(prefs.get_value("sound","music",music_volume)),0,1)
	if DisplayServer.get_name()=="headless": return
	for sound in BASE_DB.keys()+CLUB_DB.keys():
		var player = AudioStreamPlayer.new()
		var clip: AudioStreamWAV = load(ruta(sound))
		if sound in LOOPS:
			clip = clip.duplicate()
			clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
			clip.loop_end = roundi(clip.get_length()*clip.mix_rate)
		player.stream = clip
		add_child(player)
		players[sound] = player
	music = AudioStreamPlayer.new()
	var song: AudioStreamWAV = load("res://assets/audio/music.wav").duplicate()
	song.loop_mode = AudioStreamWAV.LOOP_FORWARD
	song.loop_end = roundi(song.get_length()*song.mix_rate)
	music.stream = song
	add_child(music)
	_apply_gain()

func _input(event):
	if event.is_pressed() and not unlocked:
		unlocked = true
		_apply_gain()

func settings_changed(level: float, silent: bool):
	volume = clampf(level,0,1)
	muted = silent
	_apply_gain()
	_save_prefs()

func music_changed(level: float):
	music_volume = clampf(level,0,1)
	_apply_gain()
	_save_prefs()

func _save_prefs():
	var prefs = ConfigFile.new()
	prefs.set_value("sound","volume",volume)
	prefs.set_value("sound","muted",muted)
	prefs.set_value("sound","music",music_volume)
	prefs.save(settings_path)

func _apply_gain():
	for sound in players:
		players[sound].volume_db = float(BASE_DB.get(sound,CLUB_DB.get(sound,0)))+linear_to_db(maxf(0.0001,volume))
		if muted or volume==0: players[sound].stop()
	if music==null: return
	music.volume_db = MUSIC_DB+linear_to_db(maxf(0.0001,music_volume))
	var wanted = unlocked and music_volume>0.0
	if wanted and not music.playing: music.play()
	elif not wanted and music.playing: music.stop()

static func ruta(sound: String) -> String:
	return "res://assets/audio/"+("club/" if CLUB_DB.has(sound) else "")+sound+".wav"

static func apoyo(tipo: String) -> String:
	if preload("res://scripts/content.gd").FUERZA.has(tipo): return "pesas"
	match tipo:
		"bike","treadmill","rower","drink","snack": return "equipo"
		"press","dumbbells","rack": return "pesas"
		"mirror","wall_mirror","club_mirror","glass_wall": return "cristal"
		"desk","stool","bench","reception","partition","door": return "madera"
	return "place"

# El botón envía tap antes de ejecutar su acción. Si la acción produce
# un efecto propio en ese turno, sólo se oye ese efecto.
func cue(sound: String):
	if not unlocked or muted or volume<=0 or not players.has(sound): return
	if sound=="tap":
		if not toque_pendiente: _toque.call_deferred()
		toque_pendiente = true
		return
	if sound not in AMBIENTE: toque_pendiente = false
	if PAUSA_MS.has(sound):
		var ahora = Time.get_ticks_msec()
		if ultimos.has(sound) and ahora-ultimos[sound]<PAUSA_MS[sound]: return
		ultimos[sound] = ahora
	players[sound].play()

func _toque():
	if not toque_pendiente: return
	toque_pendiente = false
	if unlocked and not muted and volume>0 and players.has("tap"): players.tap.play()

func update_visits(dt: float, clients: Array):
	if not unlocked or muted or volume==0 or players.is_empty(): return
	var active = {"room":dt>0,"motor":false,"pedal":false,"row":false,"clank":false}
	var walking = false
	if dt>0:
		for c in clients:
			if c.stage=="training" and preload("res://scripts/content.gd").FUERZA.has(c.preference): active.clank = true
			elif c.stage=="training" and MACHINE.has(c.preference):
				active[MACHINE[c.preference]] = true
			elif c.stage in ["arriving","approaching","leaving","amenity_walk","dismounting"]:
				walking = true
	for sound in active:
		if active[sound] and not players[sound].playing: players[sound].play()
		elif not active[sound] and players[sound].playing: players[sound].stop()
	if walking:
		step_clock -= dt
		if step_clock<=0:
			cue("step")
			step_clock = 0.46
	else: step_clock = 0.0
