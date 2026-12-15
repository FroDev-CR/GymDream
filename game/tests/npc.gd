extends RefCounted

# Client behaviour: personalities, daily attendance, routines, machine
# choice, queues and annoyance (docs/plan-v2.md, 3). Run from smoke.gd,
# which owns check().

const Simulation = preload("res://scripts/simulation.gd")
const Schedule = preload("res://scripts/schedule.gd")
const Personalities = preload("res://scripts/personalities.gd")
const Routine = preload("res://scripts/routine.gd")
const Mood = preload("res://scripts/mood.gd")
const MachineChoice = preload("res://scripts/machine_choice.gd")
const Content = preload("res://scripts/content.gd")
const Outfits = preload("res://scripts/outfits.gd")
const Gestures = preload("res://scripts/gestures.gd")
const Visitor = preload("res://scripts/visitor.gd")

const FRAME = 1.0/60.0

func run(t, game):
	_check_mood(t)
	_check_routines(t)
	_check_machine_choice(t)
	_check_member_schedule(t)
	_check_routine_scoring(t)
	_check_routine_visit(t,game)
	_check_queue(t,game)
	_check_giving_up(t,game)
	_check_bought_treadmill(t,game)
	_check_outfits(t)
	_check_gesture_rules(t)
	_check_gestures_on_body(t,game)
	_check_mirror(t,game)
	game.reset_demo()

func _check_mood(t):
	var calm = Mood.arrival_mood(70.0,0.5,50.0,false,0.0,50.0)
	t.check(is_equal_approx(calm,70.0) and Mood.arrival_mood(70.0,0.5,90.0,false,0.0,50.0)>calm and Mood.arrival_mood(70.0,0.5,50.0,true,1.0,50.0)>calm and Mood.arrival_mood(99.0,1.0,100.0,true,1.0,100.0)==100.0,"Charm, music and fame lift the mood a client brings, within 0 to 100")
	t.check(Mood.annoyance_rate(28.0,70.0,1)<Mood.annoyance_rate(10.0,70.0,1) and Mood.annoyance_rate(20.0,90.0,1)<Mood.annoyance_rate(20.0,30.0,1) and Mood.annoyance_rate(20.0,70.0,5)>Mood.annoyance_rate(20.0,70.0,1),"Patience and good mood slow annoyance; later weeks speed it up")
	t.check(Mood.routine_length(5,85.0)==6 and Mood.routine_length(3,30.0)==3 and Mood.routine_length(6,90.0)==6 and Mood.routine_length(4,30.0)==3 and Mood.attend_chance(20.0)<Mood.attend_chance(80.0),"Mood stretches or cuts routines within 3 to 6 steps and sets attendance")

func _check_routines(t):
	var athlete = Personalities.get_personality("atleta")
	var options = {"treadmill":true,"bike":true,"rower":true,"dumbbells":false,"press":true,"mirror":true,"water":true,"stretch":true}
	var steps = Routine.build(77,3,"diego",athlete,6,options,"rower")
	var valid = steps.size()==6 and steps[0]=="rower" and steps==Routine.build(77,3,"diego",athlete,6,options,"rower")
	for i in range(steps.size()):
		if not options.get(str(steps[i]),false): valid = false
		if i>0 and steps[i]==steps[i-1]: valid = false
	t.check(valid,"A routine is seeded, uses only what the club has and never repeats a step back to back")
	var fallback = Routine.build(5,1,"lucia",Personalities.get_personality("veterano"),3,{"treadmill":true,"stretch":true,"dumbbells":true},"press")
	t.check(fallback[0]=="dumbbells" and fallback.size()==3,"A missing first machine falls back to the client's next favourite")
	var vain = 0
	for seed in range(40):
		for kind in Routine.build(seed,1,"cata",Personalities.get_personality("coqueta"),3,options,"bike"):
			if kind=="mirror": vain += 1
	t.check(vain>=15,"Vain personalities often include the mirror")

func _check_machine_choice(t):
	var picky = Personalities.get_personality("exigente")
	var good = MachineChoice.value(picky,{"comfort":80,"quality":90},100.0,4.0,0.0)
	var plain = MachineChoice.value(picky,{"comfort":55,"quality":50},100.0,4.0,0.0)
	var far = MachineChoice.value(picky,{"comfort":80,"quality":90},100.0,14.0,0.0)
	var busy = MachineChoice.value(picky,{"comfort":80,"quality":90},100.0,4.0,20.0)
	t.check(good>plain and good>far and good>busy,"Better, closer and freer machines are worth more")
	var choice = MachineChoice.pick([{"key":"a","value":plain,"available":true},{"key":"b","value":good,"available":false}])
	t.check(choice.key=="b" and choice.queue and MachineChoice.pick([]).is_empty(),"A client queues for a busy machine worth the wait")
	var impatient = Personalities.get_personality("impaciente")
	var free_plain = MachineChoice.value(impatient,{"comfort":55,"quality":50},100.0,4.0,0.0)
	var queued_good = MachineChoice.value(impatient,{"comfort":80,"quality":90},100.0,4.0,20.0)
	t.check(free_plain>queued_good,"An impatient client takes a free plain machine over a long queue")

func _check_member_schedule(t):
	var sim = Simulation.new()
	sim.seed = 909
	sim.members.seed_members(909,Content.people_for_level(1),0,Personalities.of_profile)
	var roster = sim.members.roster
	var only_members = true
	var in_slot = true
	var lengths_ok = true
	var visits = {}
	for day in range(7):
		for entry in Schedule.build_members(sim.seed,1,day,1,sim.fame,{},roster):
			var id = str(entry.id)
			if not sim.members.is_member(id): only_members = false
			visits[id] = int(visits.get(id,0))+1
			var personality = Personalities.get_personality(str(roster[id].personality))
			var slot: Array = Personalities.SLOTS[str(personality.slot)]
			if not entry.has("extra") and (float(entry.at)<float(slot[0]) or float(entry.at)>float(slot[1])+1.0): in_slot = false
			if int(entry.routine)<3 or int(entry.routine)>6: lengths_ok = false
	t.check(only_members and not visits.is_empty(),"The day's agenda is made of active members")
	t.check(in_slot and lengths_ok,"Members come in their personality's time slot with 3 to 6 exercises")
	var steady = true
	for id in roster:
		var personality = Personalities.get_personality(str(roster[id].personality))
		var days = Schedule.training_days(sim.seed,1,id,personality)
		if days.size()!=int(personality.days): steady = false
		if personality.fixed and days!=Schedule.training_days(sim.seed,2,id,personality): steady = false
	t.check(steady,"Each member trains their personality's days, fixed ones on the same weekdays")
	var leaver = str(roster.keys()[0])
	sim.members.leave(leaver,0)
	var gone = true
	for day in range(7):
		for entry in Schedule.build_members(sim.seed,1,day,1,sim.fame,{},sim.members.roster):
			if str(entry.id)==leaver: gone = false
	t.check(gone,"Former members stop showing up")

func _check_routine_scoring(t):
	var sim = Simulation.new()
	var base = {"id":"camila","profile":Content.person("camila"),"waited":0.0,"preference":"bike","machine_item":{},"amenity_used":true,"mood":70,"mood_today":70.0,"step_stats":[{"comfort":70.0,"quality":60.0,"condition":90.0},{"comfort":50.0,"quality":40.0,"condition":70.0}]}
	var plain = sim.score_visit(base,true)
	t.check(is_equal_approx(float(plain.comfort),60.0) and is_equal_approx(float(plain.quality),50.0),"A routine is scored on the average of its machines")
	var mirrored = base.duplicate(true)
	mirrored.mirror_used = true
	var skipped = base.duplicate(true)
	skipped.skipped_steps = 2
	t.check(int(sim.score_visit(mirrored,true).score)>int(plain.score) and int(sim.score_visit(skipped,true).score)<int(plain.score),"The mirror pleases vain clients and skipped steps hurt the review")

# A client with a routine checks in and goes through every step.
func _check_routine_visit(t, game):
	_quiet(game)
	var c = game._client("sofia")
	game._begin_client(c,{"id":"sofia","at":0.0,"machine":"treadmill","amenity":"drink","routine":3})
	c.routine = ["treadmill","stretch","water"]
	c.preference = "treadmill"
	var seen = {}
	var estira = 0
	var apoyado = true
	for i in range(int(90.0/FRAME)):
		game._update_client(c,FRAME)
		seen[str(c.stage)] = true
		if c.stage=="activity" and c.preference=="stretch":
			estira += 1
			if c.node.body.transform.origin.distance_to(c.node.body_rest.origin)>0.001: apoyado = false
		if c.stage=="offsite": break
	t.check(estira>10 and apoyado,"Al estirar los brazos, el cuerpo no baja bajo el piso")
	t.check(seen.has("checkin") and seen.has("training") and seen.has("activity"),"A routine client checks in, trains and does activities")
	t.check(c.stage=="offsite" and int(c.done_steps)==3 and c.step_stats.size()==1 and int(c.last_score)>=0,"The routine ends with every step done and a review")

# Two clients want the only treadmill: the second queues beside it, then
# takes it when it frees up.
func _check_queue(t, game):
	_quiet(game)
	var first = game._client("sofia")
	var second = game._client("diego")
	game._begin_client(first,{"id":"sofia","at":0.0,"machine":"treadmill","amenity":"drink","routine":3})
	game._begin_client(second,{"id":"diego","at":0.0,"machine":"treadmill","amenity":"drink","routine":3})
	first.routine = ["treadmill","stretch","water"]
	second.routine = ["treadmill","stretch","water"]
	var queued = false
	var spot_clear = true
	var trained_second = false
	for i in range(int(80.0/FRAME)):
		game._update_client(first,FRAME)
		game._update_client(second,FRAME)
		if second.stage=="waiting" and second.queue_key=="treadmill" and game.machine_queues.get("treadmill",[]).has("diego"):
			queued = true
			if game._ring_of(game._treadmill_item()).has(second.spot_cell): spot_clear = false
		# Keep the second client patient so the hand-over is what is tested.
		second.annoyance = 0.0
		if second.stage=="training" and second.preference=="treadmill":
			trained_second = true
			break
	t.check(queued and spot_clear,"A client queues for a busy machine without blocking its access")
	t.check(trained_second and not game.machine_queues.has("treadmill"),"The queued client takes the machine once it is free")

# Annoyance: a complaint, then the step is skipped; half the routine lost
# sends the client home.
func _check_giving_up(t, game):
	_quiet(game)
	var second = game._client("diego")
	# Someone else holds the only treadmill the whole time.
	game.machine_users["treadmill"] = "vale"
	game._begin_client(second,{"id":"diego","at":0.0,"machine":"treadmill","amenity":"drink","routine":4})
	second.routine = ["treadmill","stretch","treadmill","water"]
	second.mood_today = 10.0
	var complained = false
	for i in range(int(120.0/FRAME)):
		game._update_client(second,FRAME)
		if second.complained: complained = true
		if int(second.skipped_steps)>0: break
	t.check(complained and int(second.skipped_steps)==1 and float(second.mood_today)<10.0,"A client in a bad mood complains in the queue, then skips the step and loses mood")
	for i in range(int(120.0/FRAME)):
		game._update_client(second,FRAME)
		if second.stage in ["leaving","offsite"]: break
	t.check(int(second.skipped_steps)==2 and second.stage in ["leaving","offsite"] and "filas" in str(game.comments.back().line),"Losing half the routine to queues sends the client home with a complaint")
	game.machine_users["treadmill"] = ""

# With the starting treadmill busy, a client takes a bought one.
func _check_bought_treadmill(t, game):
	_quiet(game)
	game.coins = 3000
	game.sim.level = 5
	game.choose_decor("treadmill")
	var cell = Vector2i(-1,-1)
	for y in range(12):
		for x in range(16):
			if cell.x<0 and game._placement_allowed(Vector2i(x,y)): cell = Vector2i(x,y)
	if cell.x>=0: game._place(cell)
	if game.build_mode: game.toggle_build_mode()
	game.machine_users["treadmill"] = "vale"
	var c = game._client("sofia")
	game._begin_client(c,{"id":"sofia","at":0.0,"machine":"treadmill","amenity":"drink","routine":3})
	c.routine = ["treadmill","stretch","water"]
	c.preference = "treadmill"
	var used = ""
	for i in range(int(40.0/FRAME)):
		game._update_client(c,FRAME)
		if c.stage=="training":
			game._update_client(c,FRAME)
			used = str(c.machine_key)
			break
	t.check(cell.x>=0 and used.begins_with("treadmill:") and c.node.activity=="run","A bought treadmill takes clients when the starting one is busy")
	game.machine_users["treadmill"] = ""

func _check_outfits(t):
	var complete = Outfits.ALL.size()==15
	for id in Personalities.ids():
		var outfit = Outfits.for_personality(id)
		if not str(outfit.style) in Visitor.MALE_MODELS: complete = false
		for key in ["shirt","pants","shoes"]:
			if not Color.html_is_valid(str(outfit[key])): complete = false
	t.check(complete,"Each of the 15 personalities has a full outfit in valid colors")
	var mateo = Visitor.look_for("mateo")
	var styled = mateo.model==Outfits.for_personality("competitivo").style and Visitor.look_for("sofia").model=="woman-a"
	var whole = Visitor.outfit_look("paseante-1","atleta",false)
	t.check(styled and whole.model=="punk" and whole.shirt==Color(Outfits.ALL.atleta.shirt),"Named clients take their personality's style; generated people wear the whole outfit")

func _check_gesture_rules(t):
	t.check(Gestures.pick(0.2,0.7,60.0,false)=="hands_on_hips" and Gestures.pick(0.9,0.7,60.0,false)=="check_watch" and Gestures.pick(0.3,0.0,70.0,true)=="talk","Annoyed clients put their hands on their hips or check the time; chatty ones talk")
	var calm_ok = true
	for i in range(10):
		if not Gestures.pick(i/10.0,0.0,70.0,false) in Gestures.IDLE: calm_ok = false
	t.check(calm_ok and Gestures.gap(0.5,0.7)<Gestures.gap(0.5,0.0) and Gestures.gap(0.0,0.0)>=Gestures.MIN_GAP,"Calm clients pick everyday gestures, every 4 to 9 seconds; sooner when annoyed")

func _check_gestures_on_body(t, game):
	_quiet(game)
	var c = game._client("diego")
	var node = c.node
	node.visible = true
	t.check(is_equal_approx(node.stride_rate(Visitor.MALE_WALK_GROUND_SPEED*node.build),1.0) and game._client("sofia").node.stride_rate(1.05)>node.stride_rate(1.05),"The walk clip follows the real walking speed for each body")
	for i in range(30): node.animate(FRAME,"idle")
	var rest = node._hand_from_hips("R")
	node.play_gesture("phone")
	var start_weight = node.gesture_weight()
	for i in range(int(1.5/FRAME)): node.animate(FRAME,"idle")
	var raised = node._hand_from_hips("R")
	var target: Vector3 = Gestures.pose("phone",1.5).arms.R
	t.check(start_weight==0.0 and is_equal_approx(node.gesture_weight(),1.0) and raised.distance_to(target)<0.06 and raised.distance_to(rest)>0.1,"A gesture blends in and brings the hand to its pose")
	for i in range(int(4.0/FRAME)): node.animate(FRAME,"idle")
	var back = node._hand_from_hips("R")
	t.check(node.gesture.is_empty() and back.distance_to(target)>0.1 and absf(back.y-rest.y)<0.1,"The gesture blends out back to the idle clip")
	node.play_gesture("wave")
	node.animate(FRAME,"idle")
	var waving = node.animation_player.current_animation==Gestures.CLIPS.wave
	node.animate(FRAME,"walk")
	t.check(waving and node.gesture.is_empty(),"Greetings play the model's wave clip; walking cancels a gesture")

# The mirror lifts the mood of vain clients; a busy mirror is passed over
# without counting as skipped; very vain clients glance between steps.
func _check_mirror(t, game):
	_quiet(game)
	var c = game._client("camila")
	game._begin_client(c,{"id":"camila","at":0.0,"machine":"bike","amenity":"drink","routine":3})
	c.routine = ["mirror","stretch","water"]
	c.preference = "mirror"
	c.mood_today = 50.0
	var posed = {}
	for i in range(int(40.0/FRAME)):
		game._update_client(c,FRAME)
		if c.stage=="activity" and c.preference=="mirror": posed[c.node.gesture] = true
		if int(c.step)>0: break
	var vanity = float(game.sim.personality_of("camila").vanity)
	t.check(c.mirror_used and posed.has("flex") and posed.has("twist") and is_equal_approx(float(c.mood_today),50.0+vanity*game.CLUB_MIRROR_QUALITY),"At the mirror a client flexes, checks the shirt and gains mood by vanity")
	_quiet(game)
	var other = game._client("sofia")
	other.stage = "activity"
	other.preference = "mirror"
	other.activity_face = game._item_position(game._mirrors()[0])
	var busy = game._client("camila")
	game._begin_client(busy,{"id":"camila","at":0.0,"machine":"bike","amenity":"drink","routine":3})
	busy.routine = ["mirror","stretch","water"]
	busy.step = 0
	game._start_step(busy)
	t.check(int(busy.skipped_steps)==0 and int(busy.step)==1 and busy.preference=="stretch","A busy mirror is passed over without annoyance")
	other.stage = "offsite"
	_quiet(game)
	var vain = game._client("valeria")
	game.sim.members.join("valeria","coqueta",game.sim.today())
	game._begin_client(vain,{"id":"valeria","at":0.0,"machine":"treadmill","amenity":"drink","routine":3})
	vain.routine = ["water","stretch","treadmill"]
	vain.node.position = game._access_point(game._mirrors()[0],vain.node.position)
	vain.step = 1
	game._start_step(vain)
	var glanced = vain.glancing and vain.preference=="mirror"
	for i in range(int(20.0/FRAME)):
		game._update_client(vain,FRAME)
		if not vain.glancing: break
	t.check(glanced and vain.glanced and vain.preference=="stretch" and int(vain.step)==1,"A very vain client glances at a nearby mirror between steps")

func _quiet(game):
	game.reset_demo()
	game.sim.day_schedule = []
	game.sim.next_appointment = 0
	game.machine_queues = {}
	game.machine_users = {"treadmill":""}
	for c in game.clients:
		c.stage = "offsite"
		c.node.visible = false
