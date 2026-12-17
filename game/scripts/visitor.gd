extends Node3D

# Quaternius Ultimate Modular Men/Women: adult low-poly people at their own
# uniform scale. Each client gets a model and sportswear in their colors;
# seated poses for the bike and rower are built on the bones.
const CHARACTERS = "res://assets/models/quaternius/"
const FEMALE_MODELS = ["woman-a"]
const MALE_MODELS = ["casual","beach","hoodie","punk"]
const RECEPTIONIST_MODEL = "hoodie"
const HAIR_COLORS = ["2f2622","4a3426","7a4b2c","1f1b1a","a8743f"]
const SHOE_COLORS = ["f2efe6","3a3d44","e7e2d6"]
# People end up 1.64-1.78 m tall whatever the model's own units.
const BASE_HEIGHT = 1.71
# Every Modular Men/Women model shares this rig, its clips and its units.
const MODULAR = {"height":1.85,"clips":{"idle":"CharacterArmature|Idle","walk":"CharacterArmature|Walk","run":"CharacterArmature|Run"},"hand":"Wrist"}
# Seated and strength actions start from the idle clip.
const SEATED = ["bike","row","dumbbells","bench"]
# Mesh part (name suffix) to clothing role. Skin and hair go by material name.
const PART_ROLES = {"Body":"shirt","Legs":"pants","Feet":"shoes","Head":"head"}
const Gestures = preload("res://scripts/gestures.gd")
const Outfits = preload("res://scripts/outfits.gd")
const Personalities = preload("res://scripts/personalities.gd")
const Content = preload("res://scripts/content.gd")
const Rostro = preload("res://scripts/rostro.gd")
const CardioMoves = preload("res://scripts/cardio_moves.gd")
# Ground speed of each model's walk clip at build 1, in m/s (the feet's
# speed while planted). Walking plays the clip at the real speed over it so
# the feet do not slide.
const WALK_GROUND_SPEED = {"woman-a":0.905}
const MALE_WALK_GROUND_SPEED = 1.271
# Seconds a gesture takes to blend in and out.
const GESTURE_FADE = 0.35
# The clips look at the floor; this brings the face up.
const HEAD_LIFT = -0.24

var body: Node3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var outfit_materials: Array = []
var phase = 0.0
var activity = "idle"
var model = RECEPTIONIST_MODEL
var skin_color = Color("bc8767")
var shirt_color = Color("e7957d")
var pants_color = Color("46546b")
var hair_color = Color(HAIR_COLORS[0])
var shoe_color = Color(SHOE_COLORS[0])
var build = 1.0
# Which face this person has (rostro.gd); 0 takes it from the rest of the look.
var face_seed = 0
var street_extra := false
# The body model's own transform at rest; strength poses lower or lay it down.
var body_rest = Transform3D()
# Gesture being played over the idle clip (see gestures.gd).
var gesture = ""
var gesture_time = 0.0
var gesture_length = 0.0
var flat_feet := {}
# Walking pose a client leaves behind while getting on a machine.
var settle_from: Array = []

const FEMALE_IDS = ["sofia","lucia","camila","valeria","ines","noa","ana","rocio","luli"]
# Look of a named client: build and hair from their id, model style and
# shoes from their personality's outfit (their shirt and pants stay theirs).
static func look_for(id: String) -> Dictionary:
	var h = absi(hash(id))
	var outfit = Outfits.for_personality(Personalities.of_profile(Content.person(id)))
	var female = id in FEMALE_IDS
	var model_id = FEMALE_MODELS[h%FEMALE_MODELS.size()] if female else str(outfit.style)
	return {"model":model_id,"face":h,"build":0.96+float((h/16)%5)*0.02,
		"hair_color":Color(HAIR_COLORS[(h/80)%HAIR_COLORS.size()]),
		"shoe_color":Color(str(outfit.shoes))}

# Full look of a generated person wearing their personality's outfit.
static func outfit_look(seed_id: String, personality_id: String, female: bool) -> Dictionary:
	var h = absi(hash(seed_id))
	var outfit = Outfits.for_personality(personality_id)
	return {"model":FEMALE_MODELS[0] if female else str(outfit.style),"face":h,"build":0.96+float((h/16)%5)*0.02,
		"hair_color":Color(HAIR_COLORS[(h/80)%HAIR_COLORS.size()]),"shoe_color":Color(str(outfit.shoes)),
		"shirt":Color(str(outfit.shirt)),"pants":Color(str(outfit.pants))}

func apply_look(look: Dictionary):
	model = str(look.get("model",model))
	build = float(look.get("build",1.0))
	face_seed = int(look.get("face",0))
	hair_color = look.get("hair_color",hair_color)
	shoe_color = look.get("shoe_color",shoe_color)

func _ready():
	_contact_shadow()
	var scene: PackedScene = load(CHARACTERS+model+".glb")
	if scene==null:
		push_error("Missing character model: "+model)
		return
	body = scene.instantiate()
	add_child(body)
	body.scale = Vector3.ONE*BASE_HEIGHT/float(spec().height)*build
	body_rest = body.transform
	skeleton = _first(body,"Skeleton3D")
	animation_player = _first(body,"AnimationPlayer")
	if animation_player!=null:
		animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for candidate in body.find_children("*","MeshInstance3D",true,false):
		_dress(candidate)
	animate(0.0,"idle")

func spec() -> Dictionary:
	return MODULAR

func clip_for(action: String) -> String:
	var clips: Dictionary = spec().clips
	return clips.idle if action in SEATED else clips.get(action,clips.idle)

func standing_height() -> float:
	return BASE_HEIGHT*build

# Hips above the client's origin while standing.
func hip_height() -> float:
	if skeleton==null: return 0.9*build
	var hips = skeleton.find_bone("Hips")
	return (skeleton.global_transform*skeleton.get_bone_global_rest(hips).origin).y-global_position.y

func _dress(mesh: MeshInstance3D):
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var role = "mixed"
	for part in PART_ROLES:
		if str(mesh.name).ends_with(part): role = PART_ROLES[part]
	for i in mesh.mesh.get_surface_count():
		var original = mesh.get_active_material(i)
		if not original is StandardMaterial3D: continue
		var mat: StandardMaterial3D = original.duplicate()
		mat.roughness = 0.92
		mat.metallic = 0.0
		mat.metallic_specular = 0.2
		var name = str(original.resource_name)
		var color = _clothing_color(role,name)
		if color.a>0.0: mat.albedo_color = color
		if role=="head" and name.begins_with("Skin"): _face(mat)
		if (role=="shirt" and not name.begins_with("Skin")): outfit_materials.append(mat)
		mesh.set_surface_override_material(i,mat)

# Eyes, mouth and shading painted over the skin; the skin tone shows through.
func _face(mat: StandardMaterial3D):
	mat.detail_enabled = true
	mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	var seed = face_seed if face_seed!=0 else hash("%s%s%s" % [model,skin_color.to_html(),hair_color.to_html()])
	mat.detail_albedo = Rostro.textura(Rostro.rasgos(seed,model in FEMALE_MODELS,hair_color,skin_color),street_extra)
	mat.texture_repeat = false

# Color for a surface, or a transparent color to keep the original.
func _clothing_color(role: String, material: String) -> Color:
	if material.begins_with("Skin"): return skin_color
	if material.begins_with("Hair") or (role=="head" and material=="Red"): return hair_color
	if role in ["head","mixed"] or material in ["Eye","Eyebrows","Earrings","Brown"]: return Color(0,0,0,0)
	match role:
		"shirt": return worn_shirt()
		"pants": return Color("f2efe6") if material=="White" else pants_color
		"shoes": return Color("f2efe6") if material=="White" else shoe_color
	return Color(0,0,0,0)

func set_shirt(color: Color):
	shirt_color = color
	for mat in outfit_materials: mat.albedo_color = worn_shirt()

# A shirt close to the skin tone reads as bare skin, so it is worn lighter.
const SHIRT_SKIN_CONTRAST = 0.2
static func shirt_against(shirt: Color, skin: Color) -> Color:
	var gap = Vector3(shirt.r-skin.r,shirt.g-skin.g,shirt.b-skin.b).length()
	return shirt if gap>=SHIRT_SKIN_CONTRAST else shirt.lightened(0.5)

func worn_shirt() -> Color:
	return shirt_against(shirt_color,skin_color)

# `rate` scales the clip only (walking plays at the real ground speed).
func animate(delta: float, action: String, rate: float = 1.0):
	phase += delta
	activity = action
	settle_from = []
	if action!="idle": gesture = ""
	if animation_player==null: return
	var clip = clip_for(action)
	if action=="idle" and Gestures.is_clip(gesture): clip = str(Gestures.CLIPS[gesture])
	if animation_player.current_animation!=clip: animation_player.play(clip,0.25)
	if body!=null: body.transform = body_rest
	# The clips skip bones that never move in them; bends on those would pile up.
	if skeleton!=null: skeleton.reset_bone_poses()
	if action in SEATED:
		# Seated poses start from a fixed idle frame so bends never pile up.
		animation_player.seek(0.0,true)
	else:
		animation_player.advance(delta*rate)
		_bend("Head",HEAD_LIFT)
	if CardioMoves.sentado(action): CardioMoves.pose(self,action,phase)
	elif action=="idle" and not gesture.is_empty(): _gesture_frame(delta)

# Clip speed for walking at `speed` m/s without sliding feet.
func stride_rate(speed: float) -> float:
	var ground = float(WALK_GROUND_SPEED.get(model,MALE_WALK_GROUND_SPEED))*build
	return speed/maxf(0.1,ground)

func play_gesture(name: String, length: float = -1.0):
	gesture = name
	gesture_time = 0.0
	gesture_length = Gestures.length_of(name) if length<=0.0 else length

# 0..1: how much of the gesture shows, easing in and out.
func gesture_weight() -> float:
	if gesture.is_empty(): return 0.0
	var rise = clampf(gesture_time/GESTURE_FADE,0.0,1.0)
	var fall = clampf((gesture_length-gesture_time)/GESTURE_FADE,0.0,1.0)
	return smoothstep(0.0,1.0,minf(rise,fall))

func _gesture_frame(delta: float):
	gesture_time += delta
	if gesture_time>=gesture_length:
		gesture = ""
		return
	if skeleton==null or Gestures.is_clip(gesture): return
	var weight = gesture_weight()
	var pose = Gestures.pose(gesture,gesture_time)
	var bends: Dictionary = pose.get("bends",{})
	for bone in bends: _bend(str(bone),float(bends[bone])*weight)
	var turns: Dictionary = pose.get("turns",{})
	for bone in turns: _turn(str(bone),float(turns[bone])*weight)
	var arms: Dictionary = pose.get("arms",{})
	var poles: Dictionary = pose.get("poles",{})
	for side in arms:
		var target = _hand_from_hips(str(side)).lerp(arms[side],weight)
		reach_arm_at(str(side),_hips_local()+target,poles.get(side,ELBOW_POLE))

# Where a hand is now, from the hips in the client's own space.
func _hand_from_hips(side: String) -> Vector3:
	var wrist = skeleton.find_bone(str(spec().hand)+"."+side)
	return to_local(skeleton.global_transform*_pose_global(wrist).origin)-_hips_local()

# Stairs: the walk clip keeps the arms and body moving while the legs are
# placed on the treads. `along` counts treads travelled from where the
# flight starts; the body steps during the first half of each tread. The
# leading foot waits on the next tread; the other one swings two treads up
# (or down) while the body stands.
const STAIR_STEPS = preload("res://scripts/upper_storey.gd").STEPS
const ANKLE = 0.08
const STAIR_STANCE = 0.1
const SWING_LIFT = 0.1

func climb(delta: float, along: float, rising: bool, rise: float, run: float):
	phase += delta
	activity = "climb"
	if animation_player==null or skeleton==null: return
	var clip = clip_for("walk")
	if animation_player.current_animation!=clip: animation_player.play(clip,0.2)
	skeleton.reset_bone_poses()
	animation_player.advance(delta*0.8)
	_bend("Head",HEAD_LIFT)
	var sense = 1.0 if rising else -1.0
	var shifted = along if rising else along-0.5
	var k = floorf(shifted)
	var f = shifted-k
	var body = k+smoothstep(0.0,1.0,minf(1.0,f*2.0))
	var lead_left = posmod(int(k),2)==0
	var hips = hip_height()
	for side in [["L",1.0],["R",-1.0]]:
		var foot: Vector3
		if (side[0]=="L")==lead_left: foot = _tread_foot(k+1.0,along,body,sense,rise,run)
		elif f<0.5: foot = _tread_foot(k,along,body,sense,rise,run)
		else:
			var swing = (f-0.5)*2.0
			foot = _tread_foot(k,along,body,sense,rise,run).lerp(_tread_foot(k+2.0,along,body,sense,rise,run),smoothstep(0.0,1.0,swing))
			foot.y += SWING_LIFT*sin(PI*swing)
		_reach_leg(side[0],Vector3(side[1]*STAIR_STANCE,foot.y+ANKLE-hips,foot.z))

# A foot on the tread reached after `steps` steps, from the client's origin.
func _tread_foot(steps: float, along: float, body: float, sense: float, rise: float, run: float) -> Vector3:
	var height = clampf(steps,0.0,float(STAIR_STEPS))
	return Vector3(0,sense*(height-body)*rise,(steps-0.5*sense-along)*run)

const KNEE_POLE = Vector3(0,0.5,1)
const ELBOW_POLE = Vector3(0,-1,-0.3)

func _hips_local() -> Vector3:
	return Vector3(0,hip_height(),0)

# Strength helpers. Targets and poles are in the client's own space.
func reach_arm_at(side: String, target: Vector3, pole: Vector3):
	var skeleton_pole = (skeleton.global_transform.basis.inverse()*global_transform.basis*pole).normalized()
	_two_bone("UpperArm."+side,"LowerArm."+side,str(spec().hand)+"."+side,_to_skeleton(target),skeleton_pole)

func reach_leg_at(side: String, target: Vector3, pole: Vector3):
	var skeleton_pole = (skeleton.global_transform.basis.inverse()*global_transform.basis*pole).normalized()
	_two_bone("UpperLeg."+side,"LowerLeg."+side,"Foot."+side,_to_skeleton(target),skeleton_pole)
	_carry_foot(side)

# Lowers the whole body, for a squat; the legs are then bent back to the floor.
func crouch(depth: float):
	if body==null: return
	body.transform = body_rest.translated(Vector3(0,-depth,0))

# Lays the body face up with its head toward -z, the hips bone at `hips`.
# `amount` blends from standing (0) to lying (1).
const LIE_BASIS = Basis(Vector3.RIGHT,-PI/2.0)
func lie(hips: Vector3, amount: float):
	if body==null or skeleton==null: return
	var hips_bone = skeleton.find_bone("Hips")
	var in_body = body_rest.affine_inverse()*to_local(skeleton.global_transform*skeleton.get_bone_global_rest(hips_bone).origin)
	var turned = Basis(Quaternion.IDENTITY.slerp(LIE_BASIS.get_rotation_quaternion(),amount))*body_rest.basis
	var standing = body_rest*in_body
	body.transform = Transform3D(turned,standing.lerp(hips,amount)-turned*in_body)

# Moves the body forward (+) or back, for the rower's sliding seat.
func slide(forward: float):
	if body!=null: body.transform = body_rest.translated(Vector3(0,0,forward))

# Hip joints above the client's origin while standing: the same part of the
# body in every model (their Hips bones sit at different heights).
func joint_height() -> float:
	if skeleton==null: return 0.87*build
	var joint = skeleton.find_bone("UpperLeg.L")
	var now = to_local(skeleton.global_transform*skeleton.get_bone_global_rest(joint).origin)
	return (body_rest*body.transform.affine_inverse()*now).y

# From the shoulder to the centre of the fist with the arm straight.
func arm_length() -> float:
	var joints = ["UpperArm.L","LowerArm.L",str(spec().hand)+".L"].map(func(b): return (skeleton.global_transform*skeleton.get_bone_global_rest(skeleton.find_bone(b))).origin)
	return joints[0].distance_to(joints[1])+joints[1].distance_to(joints[2])+GRIP_REACH

func shoulder(side: String) -> Vector3:
	return to_local(skeleton.global_transform*_pose_global(skeleton.find_bone("UpperArm."+side)).origin)

# Puts the sole under the ball of the foot on `contact` (client's space).
# `pitch` points the toes down (+) or up (-); the knee bends toward `pole`.
const BALL_REACH = 0.13
const SOLE_DEPTH = 0.026
func plant(side: String, contact: Vector3, pitch: float, pole: Vector3):
	if skeleton==null: return
	var turn = Basis(Vector3.RIGHT,pitch)
	var ankle = contact-turn*Vector3(0,0,BALL_REACH)+turn*Vector3(0,SOLE_DEPTH,0)
	var into = skeleton.global_transform.basis.orthonormalized().inverse()*global_transform.basis.orthonormalized()
	_two_bone("UpperLeg."+side,"LowerLeg."+side,"Foot."+side,_to_skeleton(ankle),(into*pole).normalized())
	var foot = skeleton.find_bone("Foot."+side)
	var shin = skeleton.find_bone("LowerLeg."+side)
	var parent = _pose_global(skeleton.get_bone_parent(foot))
	# The end of the shin, so a leg that does not reach never tears.
	skeleton.set_bone_pose_position(foot,parent.affine_inverse()*_shin_end(shin,foot))
	var wanted = into*turn*into.inverse()*_flat_foot(foot)
	skeleton.set_bone_pose_rotation(foot,(parent.basis.orthonormalized().inverse()*wanted).get_rotation_quaternion())

func _shin_end(shin: int, foot: int) -> Vector3:
	return _pose_global(shin)*(skeleton.get_bone_global_rest(shin).affine_inverse()*skeleton.get_bone_global_rest(foot).origin)

# Foot bone orientation with the sole flat, from the pose the mesh was bound in.
func _flat_foot(foot: int) -> Basis:
	if flat_feet.has(foot): return flat_feet[foot]
	var name = skeleton.get_bone_name(foot)
	for mesh in body.find_children("*","MeshInstance3D",true,false):
		if mesh.skin==null: continue
		for i in mesh.skin.get_bind_count():
			if str(mesh.skin.get_bind_name(i))==name or (str(mesh.skin.get_bind_name(i)).is_empty() and mesh.skin.get_bind_bone(i)==foot):
				flat_feet[foot] = mesh.skin.get_bind_pose(i).affine_inverse().basis.orthonormalized()
				return flat_feet[foot]
	return skeleton.get_bone_global_rest(foot).basis.orthonormalized()

# Where the ball of the foot presses, for checks.
func ball(side: String) -> Vector3:
	var foot = skeleton.find_bone("Foot."+side)
	var pose = _pose_global(foot)
	var turn = pose.basis.orthonormalized()*_flat_foot(foot).inverse()
	var front = skeleton.global_transform.basis.orthonormalized().inverse()*global_transform.basis.orthonormalized()
	return skeleton.global_transform*pose.origin+skeleton.global_transform.basis.orthonormalized()*(turn*(front*Vector3(0,-SOLE_DEPTH,BALL_REACH)))

# Closes a hand around a bar whose centre is `point`: the hand comes along
# `forward` with the palm toward `normal` (client's space).
const GRIP_REACH = 0.105
const GRIP_DEPTH = 0.036
func hold(side: String, point: Vector3, forward: Vector3, normal: Vector3, fist: float = 1.0, pole: Vector3 = ELBOW_POLE, weight: float = 1.0):
	if skeleton==null: return
	var before = _snapshot() if weight<1.0 else []
	var f = forward.normalized()
	var n = (normal-f*normal.dot(f)).normalized()
	reach_arm_at(side,point-f*GRIP_REACH-n*GRIP_DEPTH,pole)
	_orient_hand(side,f,n,fist)
	for i in before.size(): skeleton.set_bone_pose_rotation(i,before[i][0].slerp(skeleton.get_bone_pose_rotation(i),weight))

# Closes a hand around a free weight: the hand follows the forearm and the
# palm faces `normal`. The weight's centre ends where palm() was for `target`.
func clasp(side: String, target: Vector3, normal: Vector3, fist: float, pole: Vector3 = ELBOW_POLE):
	if skeleton==null: return
	reach_arm_at(side,target,pole)
	var f = _forearm(side)
	# Moving the wrist turns the forearm: a few half steps settle both.
	for i in 5:
		var n = (normal-f*normal.dot(f)).normalized()
		reach_arm_at(side,target-f*(GRIP_REACH-PALM)-n*GRIP_DEPTH,pole)
		f = (f+_forearm(side)).normalized()
	f = _forearm(side)
	_orient_hand(side,f,(normal-f*normal.dot(f)).normalized(),fist)

func _forearm(side: String) -> Vector3:
	var from = skeleton.global_transform*_pose_global(skeleton.find_bone("LowerArm."+side)).origin
	var to = skeleton.global_transform*_pose_global(skeleton.find_bone(str(spec().hand)+"."+side)).origin
	return (to_local(to)-to_local(from)).normalized()

# Direction of the bar inside the fist (global), from pinky to thumb or back.
func fist_axis(side: String) -> Vector3:
	var wrist = skeleton.find_bone(str(spec().hand)+"."+side)
	var turn = _pose_global(wrist).basis.orthonormalized()*skeleton.get_bone_global_rest(wrist).basis.orthonormalized().inverse()
	return (skeleton.global_transform.basis.orthonormalized()*(turn*_hand_axes(side).z)).normalized()

# Turns a hand so its fingers point along `f` with the palm toward `n`.
func _orient_hand(side: String, f: Vector3, n: Vector3, fist: float):
	var into = skeleton.global_transform.basis.orthonormalized().inverse()*global_transform.basis.orthonormalized()
	var wrist = skeleton.find_bone(str(spec().hand)+"."+side)
	var wanted = into*Basis(f,n,f.cross(n))*_hand_axes(side).inverse()*skeleton.get_bone_global_rest(wrist).basis.orthonormalized()
	_share_twist(skeleton.get_bone_parent(wrist),wrist,wanted)
	var parent = _pose_global(skeleton.get_bone_parent(wrist)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(wrist,(parent.inverse()*wanted).get_rotation_quaternion())
	wrap_fingers(side,fist)

# Hips height in the client's own space, whatever the model.
func hip_point() -> Vector3:
	return _hips_local()

# The forearm turns with the hand, so the wrist does not wring.
const FOREARM_TWIST = 0.6
func _share_twist(forearm: int, wrist: int, wanted: Basis):
	var pose = _pose_global(forearm)
	var now = pose.basis.orthonormalized()
	var along = (_pose_global(wrist).origin-pose.origin).normalized()
	var turn = (wanted*(now*skeleton.get_bone_rest(wrist).basis.orthonormalized()).inverse()).get_rotation_quaternion()
	var twist = wrapf(2.0*atan2(Vector3(turn.x,turn.y,turn.z).dot(along),turn.w),-PI,PI)
	var parent = _pose_global(skeleton.get_bone_parent(forearm)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(forearm,(parent.inverse()*Basis(along,twist*FOREARM_TWIST)*now).get_rotation_quaternion())

# Centre of what the hand is closed around, for checks (global).
func fist(side: String) -> Vector3:
	var wrist = skeleton.find_bone(str(spec().hand)+"."+side)
	var pose = _pose_global(wrist)
	var axes = pose.basis.orthonormalized()*skeleton.get_bone_global_rest(wrist).basis.orthonormalized().inverse()*_hand_axes(side)
	return skeleton.global_transform*pose.origin+skeleton.global_transform.basis.orthonormalized()*(axes.x*GRIP_REACH+axes.y*GRIP_DEPTH)

# Fingers direction, palm normal and their cross product at rest.
func _hand_axes(side: String) -> Basis:
	var wrist = skeleton.get_bone_global_rest(skeleton.find_bone(str(spec().hand)+"."+side)).origin
	var f = (skeleton.get_bone_global_rest(skeleton.find_bone("Middle2."+side)).origin-wrist).normalized()
	var thumb = skeleton.get_bone_global_rest(skeleton.find_bone("Thumb3."+side)).origin-wrist
	var n = f.cross(thumb) if side=="L" else thumb.cross(f)
	n = n.normalized()
	return Basis(f,n,f.cross(n))

# Bends the knuckles only, so the palm stays flat against the bar.
const KNUCKLES = {1:0.06,2:1.3,3:1.35}
func wrap_fingers(side: String, amount: float):
	var across = _hand_axes(side).z
	for finger in FINGERS:
		for joint in KNUCKLES: _curl(finger+str(joint)+"."+side,across,KNUCKLES[joint]*amount)
	# The thumb closes from the other side of the bar.
	var axes = _hand_axes(side)
	for joint in [2,3]: _curl("Thumb"+str(joint)+"."+side,axes.x if side=="L" else -axes.x,0.7*amount)

# Turns one finger bone around an axis given in the rest pose.
func _curl(bone: String, axis: Vector3, angle: float):
	var index = skeleton.find_bone(bone)
	if index<0: return
	var local = (skeleton.get_bone_global_rest(index).basis.orthonormalized().inverse()*axis).normalized()
	skeleton.set_bone_pose_rotation(index,skeleton.get_bone_rest(index).basis.get_rotation_quaternion()*Quaternion(local,angle))

# Getting on or off: `amount` blends from the walking pose (0) to the seated
# one (1), so nobody jumps into the saddle.
const SWING = 0.4
func settle(delta: float, action: String, amount: float, far_leg: String = ""):
	if skeleton==null: return
	if amount<=0.0 or settle_from.is_empty():
		animate(delta,"walk")
		settle_from = _snapshot()
		if amount<=0.0: return
	var from = settle_from
	animate(0.0,action)
	var seated = body.transform
	body.transform = body_rest.interpolate_with(seated,amount)
	for i in skeleton.get_bone_count():
		skeleton.set_bone_pose_rotation(i,from[i][0].slerp(skeleton.get_bone_pose_rotation(i),amount))
		skeleton.set_bone_pose_position(i,from[i][1].lerp(skeleton.get_bone_pose_position(i),amount))
	settle_from = from
	if not far_leg.is_empty(): _swing(far_leg,sin(amount*PI))

# Lifts one leg over the machine; `height` goes 0, 1, 0 along the way.
func _swing(side: String, height: float):
	if height<=0.01: return
	var bones = ["UpperLeg."+side,"LowerLeg."+side,"Foot."+side].map(func(b): return skeleton.find_bone(b))
	var before = bones.map(func(b): return skeleton.get_bone_pose_rotation(b))
	var ankle = to_local(skeleton.global_transform*_pose_global(bones[2]).origin)+Vector3(0,height*SWING,0)
	var into = skeleton.global_transform.basis.orthonormalized().inverse()*global_transform.basis.orthonormalized()
	_two_bone("UpperLeg."+side,"LowerLeg."+side,"Foot."+side,_to_skeleton(ankle),(into*KNEE_POLE).normalized())
	var weight = minf(1.0,height*2.5)
	for i in bones.size(): skeleton.set_bone_pose_rotation(bones[i],before[i].slerp(skeleton.get_bone_pose_rotation(bones[i]),weight))

func _snapshot() -> Array:
	var bones = []
	for i in skeleton.get_bone_count(): bones.append([skeleton.get_bone_pose_rotation(i),skeleton.get_bone_pose_position(i)])
	return bones

# Closes the fingers of one hand around a handle (0 open, 1 fist).
const FINGERS = ["Index","Middle","Ring","Pinky"]
const FIST = 1.25
func grip(side: String, amount: float):
	if skeleton==null: return
	for finger in FINGERS:
		for joint in range(1,4):
			var index = skeleton.find_bone(finger+str(joint)+"."+side)
			if index<0: continue
			skeleton.set_bone_pose_rotation(index,skeleton.get_bone_rest(index).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,FIST*amount))

# Height of the foot bone over the floor when standing at rest.
func foot_height() -> float:
	if skeleton==null: return 0.02
	var foot = skeleton.find_bone("Foot.L")
	var now = to_local(skeleton.global_transform*skeleton.get_bone_global_rest(foot).origin)
	return (body_rest*body.transform.affine_inverse()*now).y

# Centre of the palm: just past the wrist along the forearm.
const PALM = 0.045
func palm(side: String) -> Vector3:
	var wrist = skeleton.find_bone(str(spec().hand)+"."+side)
	var forearm = skeleton.find_bone("LowerArm."+side)
	var a = skeleton.global_transform*_pose_global(forearm).origin
	var b = skeleton.global_transform*_pose_global(wrist).origin
	return b+(b-a).normalized()*PALM

func _to_skeleton(local: Vector3) -> Vector3:
	return skeleton.global_transform.affine_inverse()*(global_transform*local)

func _reach_leg(side: String, target_from_hips: Vector3):
	var pole = (skeleton.global_transform.basis.inverse()*global_transform.basis*KNEE_POLE).normalized()
	_two_bone("UpperLeg."+side,"LowerLeg."+side,"Foot."+side,_to_skeleton(_hips_local()+target_from_hips),pole)
	_carry_foot(side)

func _reach_arm(side: String, target_from_hips: Vector3):
	var pole = (skeleton.global_transform.basis.inverse()*global_transform.basis*ELBOW_POLE).normalized()
	_two_bone("UpperArm."+side,"LowerArm."+side,str(spec().hand)+"."+side,_to_skeleton(_hips_local()+target_from_hips),pole)

# Points upper and lower so the end bone lands on the target, bending toward
# the pole. Segment lengths come from the rest pose.
func _two_bone(upper_name: String, lower_name: String, end_name: String, target: Vector3, pole: Vector3):
	var upper = skeleton.find_bone(upper_name)
	var lower = skeleton.find_bone(lower_name)
	var end = skeleton.find_bone(end_name)
	if upper<0 or lower<0 or end<0: return
	var length_a = skeleton.get_bone_global_rest(upper).origin.distance_to(skeleton.get_bone_global_rest(lower).origin)
	var length_b = skeleton.get_bone_global_rest(lower).origin.distance_to(skeleton.get_bone_global_rest(end).origin)
	var start = _pose_global(upper).origin
	var reach = target-start
	var distance = clampf(reach.length(),absf(length_a-length_b)+0.0001,length_a+length_b-0.0001)
	var direction = reach.normalized()
	var bend = acos(clampf((length_a*length_a+distance*distance-length_b*length_b)/(2.0*length_a*distance),-1.0,1.0))
	var axis = direction.cross(pole)
	if axis.length()<0.0001: axis = direction.cross(Vector3.UP)
	var joint = start+direction.rotated(axis.normalized(),bend)*length_a
	_aim(upper,lower,joint)
	_aim(lower,end,start+direction*distance)

# Rotates a bone so its child sits on the given point.
func _aim(index: int, child: int, point: Vector3):
	var own = _pose_global(index)
	var current = (_child_origin(index,child)-own.origin).normalized()
	var wanted = (point-own.origin).normalized()
	if current.dot(wanted)>0.99999: return
	var turn = Basis(Quaternion(current,wanted))
	var parent_index = skeleton.get_bone_parent(index)
	var parent = _pose_global(parent_index) if parent_index>=0 else Transform3D()
	var basis = parent.basis.orthonormalized().inverse()*(turn*own.basis.orthonormalized())
	skeleton.set_bone_pose_rotation(index,basis.get_rotation_quaternion())

func _child_origin(index: int, child: int) -> Vector3:
	if skeleton.get_bone_parent(child)==index: return _pose_global(child).origin
	return _pose_global(index)*(skeleton.get_bone_global_rest(index).affine_inverse()*skeleton.get_bone_global_rest(child).origin)

# Turns a bone about the vertical (a look aside, a torso twist).
func _turn(bone_name: String, angle: float):
	if skeleton==null: return
	var index = skeleton.find_bone(bone_name)
	if index<0: return
	var up_axis = (skeleton.global_transform.basis.inverse()*global_transform.basis*Vector3.UP).normalized()
	var local_axis = (_pose_basis(index).inverse()*up_axis).normalized()
	skeleton.set_bone_pose_rotation(index,skeleton.get_bone_pose_rotation(index)*Quaternion(local_axis,angle))

func _bend(bone_name: String, angle: float):
	if skeleton==null: return
	var index = skeleton.find_bone(bone_name)
	if index<0: return
	var side_axis = (skeleton.global_transform.basis.inverse()*global_transform.basis*Vector3.RIGHT).normalized()
	var local_axis = (_pose_basis(index).inverse()*side_axis).normalized()
	skeleton.set_bone_pose_rotation(index,skeleton.get_bone_pose_rotation(index)*Quaternion(local_axis,angle))

# Skeleton-space transform of a bone from the current poses (the cached
# global pose is stale right after a parent bone is bent).
func _pose_global(index: int) -> Transform3D:
	var result = skeleton.get_bone_pose(index)
	var parent = skeleton.get_bone_parent(index)
	while parent>=0:
		result = skeleton.get_bone_pose(parent)*result
		parent = skeleton.get_bone_parent(parent)
	return result

func _pose_basis(index: int) -> Basis:
	return _pose_global(index).basis.orthonormalized()

# The rig's feet are IK targets parented to the root: after bending a leg,
# carry its foot along to the end of the shin.
func _carry_foot(side: String):
	var shin = skeleton.find_bone("LowerLeg."+side)
	var foot = skeleton.find_bone("Foot."+side)
	if shin<0 or foot<0: return
	var offset = skeleton.get_bone_global_rest(shin).affine_inverse()*skeleton.get_bone_global_rest(foot)
	var parent = _pose_global(skeleton.get_bone_parent(foot))
	var target = parent.affine_inverse()*_pose_global(shin)*offset
	skeleton.set_bone_pose_position(foot,target.origin)
	skeleton.set_bone_pose_rotation(foot,target.basis.get_rotation_quaternion())

func _first(node: Node, kind: String) -> Node:
	var found = node.find_children("*",kind,true,false)
	return found[0] if not found.is_empty() else null

func _contact_shadow():
	var disc = MeshInstance3D.new()
	var mesh = CylinderMesh.new()
	mesh.top_radius = 0.3
	mesh.bottom_radius = 0.3
	mesh.height = 0.004
	mesh.radial_segments = 20
	disc.mesh = mesh
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.16,0.13,0.1,0.22)
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position.y = -0.012
	add_child(disc)
