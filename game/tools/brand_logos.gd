extends SceneTree

# Renders every brand of scripts/brands.gd as a 512 × 128 badge with a clear
# background into assets/brands/<id>.png. Needs a window (no --headless):
#   godot --path game --script res://tools/brand_logos.gd
# Re-run it after changing a brand, then import the project again.
const Brands = preload("res://scripts/brands.gd")
const SIZE = Vector2i(512,128)
const FONT = "res://assets/fonts/Fredoka.ttf"

class Badge extends Control:
	var brand: Dictionary
	var font: Font

	func _draw():
		var upper = str(brand.name)==str(brand.name).to_upper()
		var font_size = 62 if upper else 70
		var text_w = font.get_string_size(str(brand.name),HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
		# The badge fills the image; the emblem and the name sit centred on it.
		var left = (SIZE.x-(112+text_w+44))*0.5
		var plate = StyleBoxFlat.new()
		plate.bg_color = brand.plate
		plate.set_corner_radius_all(60 if not upper else 22)
		plate.border_color = brand.accent
		plate.set_border_width_all(5)
		plate.anti_aliasing_size = 1.5
		draw_style_box(plate,Rect2(4,4,SIZE.x-8,SIZE.y-8))
		_emblem(Vector2(left+66,64),str(brand.emblem),brand.accent,brand.plate)
		var baseline = 64+font.get_ascent(font_size)*0.5-font.get_descent(font_size)*0.35
		draw_string(font,Vector2(left+112,baseline),str(brand.name),HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,brand.ink)

	# Original geometric marks, one per brand, drawn around `c` in a 76 px box.
	func _emblem(c: Vector2, kind: String, ink: Color, back: Color):
		match kind:
			"ring":
				draw_arc(c,28,0,TAU,48,ink,13,true)
				draw_circle(c+Vector2(31,-31),9,ink,true,-1,true)
			"link":
				draw_line(c+Vector2(-22,18),c+Vector2(22,-18),ink,10,true)
				draw_circle(c+Vector2(-22,18),15,ink,true,-1,true)
				draw_circle(c+Vector2(22,-18),15,ink,true,-1,true)
				draw_circle(c+Vector2(-22,18),6,back,true,-1,true)
			"peak":
				draw_colored_polygon(PackedVector2Array([c+Vector2(-38,28),c+Vector2(-6,-32),c+Vector2(10,-4),c+Vector2(20,-18),c+Vector2(40,28)]),ink)
				draw_colored_polygon(PackedVector2Array([c+Vector2(-12,28),c+Vector2(-6,14),c+Vector2(0,28)]),back)
			"star":
				var points = PackedVector2Array()
				for i in range(8):
					var angle = -PI/2+i*PI/4
					points.append(c+Vector2(cos(angle),sin(angle))*(38.0 if i%2==0 else 11.0))
				draw_colored_polygon(points,ink)
				draw_circle(c+Vector2(26,-24),5,ink,true,-1,true)
			"wave":
				for row in range(2):
					var line = PackedVector2Array()
					for i in range(25):
						var x = -36+i*3.0
						line.append(c+Vector2(x,-10+row*22+sin(x/36.0*TAU)*8))
					draw_polyline(line,ink,9,true)
			"path":
				for step in range(2):
					var x = -22+step*24
					draw_polyline(PackedVector2Array([c+Vector2(x,-26),c+Vector2(x+20,0),c+Vector2(x,26)]),ink,11,true)
			"plate":
				var hexagon = PackedVector2Array()
				for i in range(6): hexagon.append(c+Vector2(cos(i*PI/3),sin(i*PI/3))*36)
				draw_colored_polygon(hexagon,ink)
				draw_circle(c,11,back,true,-1,true)
				draw_arc(c,24,-2.4,-0.8,16,back,4,true)
			"drop":
				draw_circle(c+Vector2(0,10),24,ink,true,-1,true)
				draw_colored_polygon(PackedVector2Array([c+Vector2(-21,-1),c+Vector2(0,-36),c+Vector2(21,-1)]),ink)
				draw_arc(c+Vector2(0,10),14,2.2,3.4,12,back,5,true)
			"bite":
				draw_circle(c,32,ink,true,-1,true)
				for nip in [Vector2(26,-22),Vector2(34,-4),Vector2(14,-32)]: draw_circle(c+nip,11,back,true,-1,true)
				for dot in [Vector2(-10,-6),Vector2(6,10),Vector2(-14,14)]: draw_circle(c+dot,4,back,true,-1,true)

func _initialize():
	call_deferred("run")

func run():
	var font = FontVariation.new()
	font.base_font = load(FONT)
	font.variation_embolden = 0.35
	var out = ProjectSettings.globalize_path(Brands.LOGO_DIR)
	DirAccess.make_dir_recursive_absolute(out)
	var viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for id in Brands.BRANDS:
		var badge = Badge.new()
		badge.brand = Brands.BRANDS[id]
		badge.font = font
		badge.size = SIZE
		viewport.add_child(badge)
		for i in range(3): await process_frame
		await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png(out.path_join(id+".png"))
		print("logo ",id)
		badge.queue_free()
		await process_frame
	quit()
