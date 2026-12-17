extends RefCounted

# Passers-by on the sidewalk (docs/plan-v2.md, 3.7 and 6.8). They walk the
# map's street_paths, more of them on busy maps and as the club gets
# famous; some stop in front of the club to look, more when there is music
# outside or an attractive front. Purely visual: they never enter. Rolls
# use the save's seed so the street is the same on every replay.

const Visitor = preload("res://scripts/visitor.gd")
const Personalities = preload("res://scripts/personalities.gd")
const Schedule = preload("res://scripts/schedule.gd")
const Content = preload("res://scripts/content.gd")
# A few at a time: each one costs about a dozen draw calls.
const MAX_WALKERS = 3
# Seconds between passers-by on an average street with no fame.
const BASE_GAP = 11.0
const FAME_SCALE = 60.0
const WALK_SPEED = 0.95
const LOOK_TIME = 3.0
const LOOK_BASE = 0.1
const LOOK_PER_APPEAL = 0.03
const LOOK_MUSIC = 0.4
const LOOK_MAX = 0.85
# The point of each path in front of the club's entrance (before a walker
# turns the path around).
const LOOK_POINT = 1
const TURN_RATE = 9.0

var game
var parent: Node3D
# {"node","path","index","speed","look":bool,"looking":seconds left}
var walkers: Array = []
var timer = 0.0
var spawned = 0

func _init(owner_game, owner_parent: Node3D):
	game = owner_game
	parent = owner_parent

# Seconds until the next passer-by.
static func gap(traffic: float, fame: float) -> float:
	return BASE_GAP/maxf(0.1,traffic*(1.0+fame/FAME_SCALE))

# Chance that a passer-by stops to look at the club.
static func look_chance(street_appeal: float, music: bool) -> float:
	return minf(LOOK_MAX,LOOK_BASE+street_appeal*LOOK_PER_APPEAL+(LOOK_MUSIC if music else 0.0))

func _roll(key: String) -> float:
	return Schedule.roll(int(game.sim.seed),"street:%d:%s" % [spawned,key])

func update(dt: float):
	timer -= dt
	if timer<=0.0:
		var offer: Dictionary = game.sim.offer
		timer = gap(float(offer.get("foot_traffic",1.0)),float(game.sim.fame))*(0.6+0.8*_roll("gap"))
		if walkers.size()<MAX_WALKERS: spawn()
	for walker in walkers.duplicate(): _walk(walker,dt)

# Sends a new passer-by down one of the paths; null if the map has none.
func spawn():
	var paths: Array = game.street_paths()
	if paths.is_empty(): return null
	var path: Array = paths[mini(paths.size()-1,int(_roll("path")*paths.size()))].duplicate()
	if path.size()<2: return null
	var look_at: Vector3 = path[mini(LOOK_POINT,path.size()-1)]
	if _roll("way")<0.5: path.reverse()
	var personality_ids: Array = Personalities.ids()
	personality_ids.sort()
	var personality = str(personality_ids[mini(personality_ids.size()-1,int(_roll("who")*personality_ids.size()))])
	var female = _roll("female")<0.5
	var look = Visitor.outfit_look("street:%d:%d" % [int(game.sim.seed),spawned],personality,female)
	var node = Visitor.new()
	node.skin_color = Color(str(Content.PEOPLE[mini(Content.PEOPLE.size()-1,int(_roll("skin")*Content.PEOPLE.size()))].skin))
	node.shirt_color = look.shirt
	node.pants_color = look.pants
	node.street_extra = true
	node.apply_look(look)
	node.position = path[0]
	parent.add_child(node)
	var chance = look_chance(game.sim.street_appeal(),game.music_outside())
	var walker = {"node":node,"path":path,"index":1,"speed":WALK_SPEED*float(Personalities.get_personality(personality).get("speed",1.0)),"look":_roll("look")<chance,"look_at":look_at,"looking":0.0,"looked":false}
	walkers.append(walker)
	spawned += 1
	return walker

func _walk(walker: Dictionary, dt: float):
	var node: Node3D = walker.node
	# Integrate walking every tick. Only sample the pose when it can be seen.
	var camera = node.get_viewport().get_camera_3d()
	var animated = camera==null or camera.is_position_in_frustum(node.global_position+Vector3.UP)

	if float(walker.looking)>0.0:
		walker.looking = float(walker.looking)-dt
		node.rotation.y = lerp_angle(node.rotation.y,PI,minf(1.0,dt*TURN_RATE))
		if animated: node.animate(dt,"idle")
		return
	var path: Array = walker.path
	var target: Vector3 = path[int(walker.index)]
	var offset = target-node.position
	var step = float(walker.speed)*dt
	if offset.length()<=step:
		node.position = target
		if walker.look and not walker.looked and target.distance_to(walker.look_at)<0.01:
			walker.looked = true
			walker.looking = LOOK_TIME
			node.play_gesture("look_around",LOOK_TIME)
		walker.index = int(walker.index)+1
		if int(walker.index)>=path.size(): _remove(walker)
		return
	var direction = offset.normalized()
	node.position += direction*step
	node.rotation.y = lerp_angle(node.rotation.y,atan2(direction.x,direction.z),minf(1.0,dt*TURN_RATE))
	if animated: node.animate(dt,"walk",node.stride_rate(float(walker.speed)))

func _remove(walker: Dictionary):
	walkers.erase(walker)
	if is_instance_valid(walker.node): walker.node.queue_free()

func clear():
	for walker in walkers.duplicate(): _remove(walker)
	timer = 0.0
