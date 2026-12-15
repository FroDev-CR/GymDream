extends SceneTree

# A softer derivative of VNB's 16x16 palette; UVs and model materials stay intact.
func _initialize():
	var source = Image.load_from_file("res://assets/models/vnb/palette1.png")
	if source==null:
		quit(1)
		return
	for y in range(source.get_height()):
		for x in range(source.get_width()):
			var c = source.get_pixel(x,y)
			var luminance = c.r*0.3+c.g*0.59+c.b*0.11
			var soft = c.lerp(Color("a6aa98"),0.32)
			if luminance<0.18: soft = Color("355b59").lerp(c,0.12)
			source.set_pixel(x,y,soft)
	var error = source.save_png("res://assets/models/vnb/palette_soft.png")
	quit(0 if error==OK else 1)
