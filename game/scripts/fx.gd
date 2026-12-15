extends RefCounted

# Small presentation effects: coin pop-ups, a bounce when furniture lands and
# a mood face over clients. They never touch rules or saved state.

const GOLD = Color("e2a93b")
const FACE_SIZE = 64
static var faces = {}

static func coin_popup(parent: Node3D, pos: Vector3, amount: int):
	if amount<=0 or not parent.is_inside_tree(): return
	var text = Label3D.new()
	text.text = "+"+str(amount)
	text.font_size = 64
	text.pixel_size = 0.0045
	text.modulate = GOLD
	text.outline_size = 14
	text.outline_modulate = Color("5a3d12")
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.no_depth_test = true
	text.position = pos
	parent.add_child(text)
	var tween = text.create_tween().set_parallel(true)
	tween.tween_property(text,"position",pos+Vector3(0,0.75,0),1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(text,"modulate:a",0.0,0.45).set_delay(0.7)
	tween.chain().tween_callback(text.queue_free)
	for i in range(3):
		var coin = MeshInstance3D.new()
		var mesh = CylinderMesh.new()
		mesh.top_radius = 0.07
		mesh.bottom_radius = 0.07
		mesh.height = 0.02
		coin.mesh = mesh
		var mat = StandardMaterial3D.new()
		mat.albedo_color = GOLD
		mat.metallic = 0.4
		mat.roughness = 0.35
		mat.emission_enabled = true
		mat.emission = GOLD
		mat.emission_energy_multiplier = 0.3
		coin.material_override = mat
		coin.rotation.x = PI/2
		coin.position = pos+Vector3(-0.18+i*0.18,-0.2,0)
		parent.add_child(coin)
		var hop = coin.create_tween().set_parallel(true)
		hop.tween_property(coin,"position:y",coin.position.y+0.55+i*0.08,0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(i*0.06)
		hop.tween_property(coin,"rotation:y",TAU*2,0.8).set_delay(i*0.06)
		hop.tween_property(coin,"scale",Vector3.ZERO,0.25).set_delay(0.55+i*0.06)
		hop.chain().tween_callback(coin.queue_free)

# Drop-in bounce for freshly placed furniture, keeping its final scale.
static func pop_in(node: Node3D):
	if not node.is_inside_tree(): return
	var final_scale = node.scale
	node.scale = final_scale*0.55
	var tween = node.create_tween()
	tween.tween_property(node,"scale",final_scale*1.08,0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node,"scale",final_scale,0.12)

# Face over a client's head for a few seconds: happy, neutral or upset.
static func mood_bubble(person: Node3D, score: int, seconds: float = 2.6):
	if not person.is_inside_tree(): return
	var old = person.get_node_or_null("MoodBubble")
	if old: old.free()
	var mood = 2 if score>=75 else (1 if score>=50 else 0)
	var sprite = Sprite3D.new()
	sprite.name = "MoodBubble"
	sprite.texture = face_texture(mood)
	sprite.pixel_size = 0.0075
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.no_depth_test = true
	sprite.position = Vector3(0,2.35,0)
	sprite.scale = Vector3.ZERO
	person.add_child(sprite)
	var tween = sprite.create_tween()
	tween.tween_property(sprite,"scale",Vector3.ONE,0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(seconds)
	tween.tween_property(sprite,"scale",Vector3.ZERO,0.18)
	tween.tween_callback(sprite.queue_free)

# Procedural face: colored disc with a white rim, eyes and a mouth whose
# curve follows the mood (0 upset, 1 neutral, 2 happy).
static func face_texture(mood: int) -> ImageTexture:
	if faces.has(mood): return faces[mood]
	var image = Image.create(FACE_SIZE,FACE_SIZE,false,Image.FORMAT_RGBA8)
	var fill = [Color("e0735a"),Color("efc453"),Color("79b47a")][clampi(mood,0,2)]
	var ink = Color("3a2b22")
	var center = Vector2(FACE_SIZE,FACE_SIZE)*0.5
	for y in range(FACE_SIZE):
		for x in range(FACE_SIZE):
			var p = Vector2(x+0.5,y+0.5)
			var d = p.distance_to(center)
			var color = Color(0,0,0,0)
			if d<30.0: color = Color.WHITE
			if d<26.0: color = fill
			for eye in [Vector2(-8,-5),Vector2(8,-5)]:
				if p.distance_to(center+eye)<3.4: color = ink
			var mx = p.x-center.x
			if absf(mx)<10.0:
				var curve = [-1.0,0.0,1.0][clampi(mood,0,2)]
				var my = center.y+8.0+curve*(1.0-(mx*mx)/100.0)*4.0
				if absf(p.y-my)<1.7: color = ink
			image.set_pixel(x,y,color)
	faces[mood] = ImageTexture.create_from_image(image)
	return faces[mood]
