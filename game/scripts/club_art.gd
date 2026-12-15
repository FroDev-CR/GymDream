extends Control

# Resolution-independent artwork for the club shop and scoreboards.
enum Face { SIGN, PODIUM, SAMPLE, CREST, COIN }
var face: Face
var tint: Color
var motif: String

static func place(parent: Control, at: Vector2, extent: Vector2, kind: Face, color: Color, subject := ""):
	var plate = new()
	plate.face = kind
	plate.tint = color
	plate.motif = subject
	plate.position = at
	plate.size = extent
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(plate)
	return plate

func _draw():
	match face:
		Face.SIGN:
			draw_style_box(preload("res://scripts/ui_theme.gd").enamel,Rect2(Vector2.ZERO,size))
			# Inlaid diagonal bands echo the stripes on a vintage sports jersey.
			for i in range(3):
				var x = size.x-90+i*18
				_quad(Vector2(x,4),Vector2(x+10,4),Vector2(x-16,size.y-5),Vector2(x-26,size.y-5),Color("35746a"))
			draw_line(Vector2(12,size.y-4),Vector2(size.x-12,size.y-4),Color("dfb56f"),2,true)
		Face.PODIUM, Face.SAMPLE:
			var tones = [tint.lightened(0.53), tint.lightened(0.34)]
			var bounds = Rect2(Vector2.ZERO,size)
			draw_rect(bounds,tones[0])
			for i in range(5):
				var left = size.x*(0.38+i*0.12)
				_quad(Vector2(left,0),Vector2(left+size.x*0.05,0),size*Vector2(0.42,0.88),size*Vector2(0.40,0.88),Color(1,1,1,0.16))
			draw_rect(Rect2(0,size.y*0.75,size.x,size.y*0.25),tones[1])
			draw_line(Vector2(0,size.y*0.75),Vector2(size.x,size.y*0.75),tint.lightened(0.63),2)
			draw_set_transform(size*Vector2(0.50,0.83),0,Vector2(size.x*0.32,size.y*0.075))
			draw_circle(Vector2.ZERO,1,Color(0.12,0.19,0.17,0.14),true,-1,true)
			draw_set_transform(Vector2.ZERO)
			if face == Face.SAMPLE: _sample()
		Face.CREST, Face.COIN:
			var c = size*0.5
			var r = minf(size.x,size.y)*0.46
			draw_circle(c+Vector2.DOWN*2,r,Color("795236"),true,-1,true)
			draw_circle(c,r,tint,true,-1,true)
			draw_arc(c,r*0.81,0,TAU,48,tint.lightened(0.46),2,true)
			if face == Face.COIN:
				_poly([c+Vector2(0,-r*0.52),c+Vector2(r*0.34,0),c+Vector2(0,r*0.52),c+Vector2(-r*0.34,0)],Color("a06222"))
			else:
				draw_set_transform(c,-0.22)
				draw_line(Vector2(-r*0.59,0),Vector2(r*0.59,0),Color("213e38"),4,true)
				for side in [-1,1]:
					draw_rect(Rect2(side*r*0.40-3,-r*0.38,6,r*0.76),Color("213e38"))
					draw_rect(Rect2(side*r*0.61-2,-r*0.25,4,r*0.50),Color("213e38"))

func _quad(a: Vector2,b: Vector2,c: Vector2,d: Vector2,color: Color):
	draw_colored_polygon(PackedVector2Array([a,b,c,d]),color)

func _poly(points: Array, color: Color):
	draw_colored_polygon(PackedVector2Array(points),color)

func _sample():
	# Each cosmetic illustrates its slot using the exact color of the item.
	var paint = Color(motif.get_slice("|",1))
	var edge = paint.darkened(0.42)
	var hi = paint.lightened(0.24)
	var scale_factor = minf(size.x/155.0,size.y/110.0)
	draw_set_transform(size*Vector2(0.50,0.52),0,Vector2.ONE*scale_factor)
	match motif.get_slice("|",0):
		"upholstery":
			for leg in [Vector2(-34,-7),Vector2(27,9)]:
				draw_line(leg,leg+Vector2(0,23),Color("384e4a"),6,true)
				draw_line(leg+Vector2(-9,27),leg+Vector2(10,18),Color("384e4a"),5,true)
			_quad(Vector2(-53,-7),Vector2(-26,-23),Vector2(53,1),Vector2(26,17),hi)
			_quad(Vector2(-53,-7),Vector2(26,17),Vector2(26,23),Vector2(-53,-1),edge)
			_quad(Vector2(26,17),Vector2(53,1),Vector2(53,7),Vector2(26,23),paint)
			draw_line(Vector2(-44,-6),Vector2(25,14),paint,1.5,true)
		"uniform":
			var outline = [Vector2(-14,-33),Vector2(-38,-23),Vector2(-50,-2),Vector2(-33,8),Vector2(-25,-4),Vector2(-24,34),Vector2(24,34),Vector2(25,-4),Vector2(33,8),Vector2(50,-2),Vector2(38,-23),Vector2(14,-33)]
			_poly(outline,paint)
			draw_polyline(PackedVector2Array(outline+[outline[0]]),edge,2,true)
			draw_arc(Vector2(0,-34),12,0,PI,24,edge,4,true)
			draw_line(Vector2(-20,27),Vector2(20,27),hi,2,true)
			draw_line(Vector2(9,-12),Vector2(18,-14),hi,3,true)
		"floor":
			for y in range(3):
				for x in range(3):
					var p = Vector2((x-y)*19,(x+y)*9-20)
					_quad(p,p+Vector2(18,8),p+Vector2(0,17),p+Vector2(-18,8),paint.darkened((x+y)%3*0.055))
		"wall":
			_quad(Vector2(-44,-19),Vector2(-1,-33),Vector2(-1,17),Vector2(-44,32),hi)
			_quad(Vector2(-1,-33),Vector2(42,-17),Vector2(42,32),Vector2(-1,17),paint)
			draw_polyline(PackedVector2Array([Vector2(-44,28),Vector2(-1,13),Vector2(42,28)]),edge,4,true)
		"sign":
			draw_polyline(PackedVector2Array([Vector2(-35,-12),Vector2(0,-34),Vector2(35,-12)]),Color("685844"),2,true)
			draw_rect(Rect2(-47,-13,94,40),edge)
			draw_rect(Rect2(-44,-11,88,34),Color("29473e"))
			draw_string(get_theme_default_font(),Vector2(-43,13),"GYMDREAM",HORIZONTAL_ALIGNMENT_CENTER,86,14,hi)
