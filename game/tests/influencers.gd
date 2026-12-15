extends RefCounted

# Influencers, passers-by and the calm map bonus (docs/plan-v2.md, 5.3,
# 3.7 and 6.8). Run from smoke.gd, which owns check().

const Simulation = preload("res://scripts/simulation.gd")
const Content = preload("res://scripts/content.gd")
const Influencers = preload("res://scripts/influencers.gd")
const StreetLife = preload("res://scripts/street_life.gd")

func run(t, game):
	_check_rules(t)
	_check_booking(t)
	_check_post(t)
	_check_saves(t)
	_check_street(t,game)
	_check_calm_map(t,game)
	_check_panel(t,game)
	game.reset_demo()

func _close_day(sim):
	sim.advance_calendar(Simulation.DAY_LENGTH-sim.day_clock+0.01,func(_id): return true)

func _check_rules(t):
	t.check(Influencers.factor(50)==0.0 and Influencers.factor(100)==1.2 and Influencers.factor(0)==-0.5 and is_equal_approx(Influencers.fame_gain("luli",80),8.0),"How the visit went scales the post, and a bad one costs fame")
	var state = Influencers.empty_state()
	var weak = {"machine_kinds":2,"avg_quality":70.0}
	var strong = {"machine_kinds":3,"avg_quality":80.0}
	t.check(Influencers.blocker("luli",0,500,0.0,1,weak,state)=="" and Influencers.blocker("luli",0,100,0.0,1,weak,state).contains("monedas"),"Luli goes to any gym that can pay her")
	t.check(Influencers.blocker("titan",0,5000,60.0,2,strong,state).contains("nivel") and Influencers.blocker("titan",0,5000,30.0,3,strong,state).contains("fama") and Influencers.blocker("titan",0,5000,60.0,3,weak,state).contains("máquina") and Influencers.blocker("titan",0,5000,60.0,3,strong,state)=="","Tomás Titán asks for fame, level and three kinds of good machines")
	state.last.luli = 3
	t.check(Influencers.blocker("luli",10,500,0.0,1,weak,state).contains("7 días") and Influencers.blocker("luli",17,500,0.0,1,weak,state)=="","Each influencer waits 14 days before accepting again")
	t.check(Content.is_guest("luli") and not Content.people_for_level(Content.MAX_LEVEL).any(func(p): return p.get("guest",false)),"Influencers never join the regular clients")

func _check_booking(t):
	var sim = Simulation.new()
	sim.coins = 500
	var booked = sim.book_influencer("luli")
	t.check(booked.ok and sim.coins==300 and not sim.book_influencer("luli").ok,"Booking Luli pays 200 and holds her visit")
	t.check(not sim.day_schedule.any(func(e): return e.id=="luli"),"She does not come the same day")
	var preview = sim.next_appointment_preview()
	_close_day(sim)
	var entry = sim.day_schedule.filter(func(e): return e.id=="luli")
	t.check(entry.size()==1 and entry[0].get("extra","")=="influencer" and int(entry[0].routine)>=3,"The next day she is on the schedule with a full routine")
	_close_day(sim)
	t.check(not sim.influencers.booked.has("luli") and sim.pop_events().any(func(e): return e.type=="influencer_missed"),"A booking whose day passed without a visit is dropped")

func _visit(sim, id: String, score: int):
	var c = {"id":id,"profile":Content.person(id),"mood":70,"loyalty":50,"preference":"bike"}
	return sim.record_visit(c,true,{"score":score,"wait":90,"comfort":80,"quality":80,"condition":90,"amenity":95},"Muy bueno.")

func _check_post(t):
	var sim = Simulation.new()
	sim.coins = 500
	sim.book_influencer("luli")
	var fame = sim.fame
	var pay = _visit(sim,"luli",86)
	t.check(pay==0 and not sim.members.is_member("luli") and not sim.events.any(func(e): return e.type=="joined"),"Influencers neither pay nor sign up")
	t.check(is_equal_approx(sim.fame,fame+Influencers.fame_gain("luli",86)) and sim.influencers.last.luli==sim.today() and not sim.influencers.booked.has("luli"),"A good visit posts and raises fame right away")
	var titan = Simulation.new()
	titan.influencers.booked.titan = titan.today()
	_visit(titan,"titan",90)
	t.check(titan.marketing.is_active("titan_buzz",titan.today()+1) and titan.visitor_draw(titan.today()+1).prospects==2,"A happy Tomás Titán brings two extra visitors a day for a week")
	var bad = Simulation.new()
	bad.fame = 30.0
	bad.influencers.booked.luli = bad.today()
	_visit(bad,"luli",20)
	t.check(bad.fame<30.0 and bad.pop_events().any(func(e): return e.type=="influencer_post" and float(e.fame)<0.0),"A bad visit is posted too and costs fame")

func _check_saves(t):
	var sim = Simulation.new()
	sim.coins = 500
	sim.book_influencer("luli")
	var copy = Simulation.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	t.check(copy.influencers.booked.has("luli") and int(copy.influencers.booked.luli)==sim.today()+1,"A booking survives a save")
	var old = sim.to_dict()
	old.erase("influencers")
	copy.from_dict(old)
	t.check(copy.influencers==Influencers.empty_state(),"Older saves load with no bookings")

func _check_street(t, game):
	game.reset_demo()
	t.check(StreetLife.gap(2.0,0.0)<StreetLife.gap(1.0,0.0) and StreetLife.gap(1.0,60.0)<StreetLife.gap(1.0,0.0),"Busy maps and fame bring more passers-by")
	t.check(StreetLife.look_chance(0.0,true)>StreetLife.look_chance(0.0,false) and StreetLife.look_chance(10.0,false)>StreetLife.look_chance(0.0,false) and StreetLife.look_chance(100.0,true)<=StreetLife.LOOK_MAX,"Music and an attractive front make more of them stop and look")
	game._update_street(0.1)
	var street = game.street
	for i in range(10): street.spawn()
	street.update(0.0)
	t.check(street.walkers.size()>=StreetLife.MAX_WALKERS and street.walkers.all(func(w): return w.node.get_parent()==game),"Passers-by appear on the sidewalk")
	street.clear()
	var walker = street.spawn()
	walker.look = true
	var looked = false
	var done = false
	# La persona más lenta tarda unos 45 s en cruzar la calle entera.
	for i in range(60*60):
		street._walk(walker,1.0/60)
		if float(walker.looking)>0.0: looked = true
		if not street.walkers.has(walker):
			done = true
			break
	var paths: Array = game.street_paths()
	t.check(looked and done and walker.node.is_queued_for_deletion(),"A curious passer-by stops in front of the club, then walks on and leaves")
	t.check(paths.size()>=1 and paths.all(func(path): return path.size()>=2),"The map gives walking lines for the street")
	game.reset_demo()
	t.check(game.street.walkers.is_empty(),"A new game clears the street")

func _check_calm_map(t, game):
	var traits: Dictionary = game.map_traits()
	var offer = game.membership_offer()
	t.check(float(offer.visit_bonus)==float(game.CALM_MAP_BONUS.get(str(traits.id),0.0)) and game.CALM_MAP_BONUS.monte==3.0,"Monte's calm adds a small bonus to every visit")
	var sim = Simulation.new()
	var c = {"id":"sofia","profile":Content.person("sofia"),"mood":70,"waited":0.0,"preference":"bike","machine_item":{},"amenity_used":true}
	var plain = sim.score_visit(c,true).score
	sim.offer.visit_bonus = 3.0
	t.check(sim.score_visit(c,true).score==mini(100,plain+3),"The bonus lifts the visit score")

func _check_panel(t, game):
	game.reset_demo()
	game.coins = 1000
	var ficha = func(id): return game.ui.fichas_gestion.marketing().filter(func(f): return f.id=="influencer:"+id)[0]
	t.check(ficha.call("luli").activo and not ficha.call("titan").activo and ficha.call("titan").boton.contains("nivel"),"The catalog shows both influencers with what they need")
	ficha.call("luli").accion.call()
	t.check(game.sim.influencers.booked.has("luli") and not ficha.call("luli").activo and ficha.call("luli").boton=="Viene mañana","Booking from the catalog shows she comes tomorrow")
