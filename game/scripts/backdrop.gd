extends Control

# Sky behind the diorama: a vertical gradient that follows the time of day
# and a few flat clouds drifting slowly. Drawn on a canvas layer below 3D.

# [day fraction, top color, horizon color, sun tint]
const KEYS = [
	[0.0,Color("7fd4c8"),Color("eef7ee"),Color("ffeccd")],
	[0.45,Color("62c4c4"),Color("e3f4ec"),Color("fff2dc")],
	[0.70,Color("ed937a"),Color("ffe1bd"),Color("ffc379")],
	[0.83,Color("4d548f"),Color("cb91a4"),Color("b7a4d6")],
	[1.0,Color("0a1e3b"),Color("395882"),Color("7b9be9")]
]
const CLOUDS = [[0.12,0.16,1.0],[0.42,0.09,0.75],[0.7,0.2,1.15],[0.9,0.07,0.6]]

var day = 0.0
var drift = 0.0

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

var sky_elapsed := 0.0
func _process(delta):
	sky_elapsed += delta
	if sky_elapsed<0.08: return
	drift += sky_elapsed*0.004
	sky_elapsed = 0.0
	queue_redraw()

func set_day(fraction: float):
	day = clampf(fraction,0.0,1.0)

static func _key_pair(fraction: float) -> Array:
	for i in range(KEYS.size()-1):
		if fraction<=KEYS[i+1][0]:
			var span = KEYS[i+1][0]-KEYS[i][0]
			return [KEYS[i],KEYS[i+1],(fraction-KEYS[i][0])/span]
	return [KEYS[-1],KEYS[-1],0.0]

static func colors_at(fraction: float) -> Dictionary:
	var pair = _key_pair(clampf(fraction,0.0,1.0))
	var t = float(pair[2])
	return {"top":pair[0][1].lerp(pair[1][1],t),"horizon":pair[0][2].lerp(pair[1][2],t),"sun":pair[0][3].lerp(pair[1][3],t)}

func _draw():
	var colors = colors_at(day)
	var extent = size
	var points = PackedVector2Array([Vector2.ZERO,Vector2(extent.x,0),extent,Vector2(0,extent.y)])
	draw_polygon(points,PackedColorArray([colors.top,colors.top,colors.horizon,colors.horizon]))
	for cloud in CLOUDS:
		var x = fposmod(float(cloud[0])+drift*float(cloud[2]),1.2)-0.1
		_cloud(Vector2(x*extent.x,float(cloud[1])*extent.y),float(cloud[2])*minf(extent.x,1600.0)/1440.0)

func _cloud(center: Vector2, scale_f: float):
	var white = Color("fffaf3").lerp(Color("314979"),smoothstep(0.68,0.88,day))
	var r = 34.0*scale_f
	draw_rect(Rect2(center+Vector2(-r*2.2,0),Vector2(r*4.4,r*0.9)),white)
	for blob in [[-1.4,0.2,0.9],[-0.4,-0.35,1.25],[0.8,-0.1,1.0],[1.7,0.25,0.75]]:
		draw_circle(center+Vector2(blob[0]*r,blob[1]*r+r*0.45),r*float(blob[2]),white)
