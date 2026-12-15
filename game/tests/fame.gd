extends RefCounted

# Fame, marketing actions and their panel (docs/plan-v2.md, 5). Run from
# smoke.gd, which owns check().

const Simulation = preload("res://scripts/simulation.gd")
const Schedule = preload("res://scripts/schedule.gd")
const Personalities = preload("res://scripts/personalities.gd")
const Content = preload("res://scripts/content.gd")
const Fame = preload("res://scripts/fame.gd")
const Marketing = preload("res://scripts/marketing.gd")
const MarketingContent = preload("res://scripts/marketing_content.gd")

func run(t, game):
	_check_fame_rules(t)
	_check_marketing_rules(t)
	_check_campaigns_in_simulation(t)
	_check_prospects(t)
	_check_saves(t)
	_check_scene(t,game)
	game.reset_demo()

func _close_day(sim):
	sim.advance_calendar(Simulation.DAY_LENGTH-sim.day_clock+0.01,func(_id): return true)

func _check_fame_rules(t):
	var quiet = Fame.next_value(10.0,50.0,0.0,0.0,Fame.empty_day())
	t.check(is_equal_approx(quiet,9.7),"Without campaigns or word of mouth, fame fades slowly")
	var day = Fame.count_visit(Fame.count_visit(Fame.count_visit(Fame.empty_day(),90),20),60)
	t.check(day.happy==1 and day.bad==1,"Happy and bad visits are counted as word of mouth; middling ones are not")
	var talked = Fame.next_value(10.0,50.0,0.0,0.0,{"happy":4,"bad":0})
	var complained = Fame.next_value(10.0,50.0,0.0,0.0,{"happy":0,"bad":4})
	var campaign = Fame.next_value(10.0,50.0,1.2,10.0,Fame.empty_day())
	t.check(talked>quiet and complained<quiet and campaign>quiet,"Happy clients, campaigns and the street front raise fame; bad visits lower it")
	t.check(Fame.next_value(90.0,0.0,0.0,0.0,Fame.empty_day())<90.0-10.0 and Fame.ceiling(100.0)==100.0,"Above what reputation can hold, fame slides back fast")
	t.check(Fame.next_value(1.0,50.0,0.0,0.0,{"happy":0,"bad":20})==0.0 and Fame.next_value(100.0,100.0,9.0,90.0,{"happy":50})==100.0,"Fame stays within 0 and 100")

func _check_marketing_rules(t):
	var marketing = Marketing.new()
	t.check(marketing.start("social",3)==120 and marketing.is_active("social",9) and not marketing.is_active("social",10) and marketing.days_left("social",3)==7,"A social campaign costs 120 and runs seven days")
	t.check(marketing.expire(10)==["social"] and marketing.active.is_empty(),"Ended campaigns drop out")
	t.check(marketing.blocker("billboard",0,1000,50.0,1).contains("nivel") and marketing.blocker("billboard",0,1000,5.0,2).contains("fama") and marketing.blocker("social",0,50,0.0,1).contains("monedas") and marketing.blocker("social",0,500,0.0,1)=="","Actions ask for their level, fame and coins")
	marketing.start("billboard",0)
	t.check(marketing.blocker("billboard",5,1000,50.0,2)=="" and marketing.start("billboard",5)==300 and marketing.days_left("billboard",5)==51,"A rented sign renews for another month from its end")
	marketing.start("promo",0)
	marketing.start("music",0)
	t.check(is_equal_approx(marketing.first_charge(1),0.5) and is_equal_approx(marketing.join_multiplier(1),1.5) and marketing.music(1) and marketing.daily_cost(1)=={"music":15},"The promo halves the first month and helps sign-ups; music is paid daily")
	t.check(is_equal_approx(marketing.street_appeal(1),3.0) and is_equal_approx(marketing.fame_per_day(1),1.0),"Running actions add up their street appeal and fame")
	var copy = Marketing.new()
	copy.from_dict({"active":{"music":{"started":2,"until":-1},"rumor":{"started":0,"until":5},"social":"bad"}})
	t.check(copy.active.keys()==["music"] and copy.is_active("music",400),"Saved actions are cleaned: unknown or broken ones are dropped")

func _check_campaigns_in_simulation(t):
	var sim = Simulation.new()
	sim.coins = 500
	var started = sim.start_campaign("social")
	t.check(started.ok and sim.coins==380 and not sim.start_campaign("social").ok,"Starting a campaign pays for it; it cannot run twice")
	var plain = Simulation.new()
	plain.seed = sim.seed
	_close_day(sim)
	_close_day(plain)
	t.check(sim.fame>plain.fame and sim.fame_trend>0.0,"A running campaign raises fame when the day closes")
	var events = sim.pop_events().filter(func(event): return event.type=="fame")
	t.check(events.size()==1 and is_equal_approx(float(events[0].value),sim.fame),"Each closed day reports the new fame")
	sim.coins = 20
	t.check(sim.start_campaign("music").ok and sim.coins==5 and sim.music_outside(),"Music outside is switched on and paid for the day")
	_close_day(sim)
	t.check(not sim.music_outside() and sim.pop_events().any(func(event): return event.type=="campaign" and event.get("unpaid",false)),"Music switches off when the coins do not reach the next morning")
	sim.coins = 100
	sim.start_campaign("music")
	t.check(sim.stop_campaign("music") and not sim.music_outside() and not sim.stop_campaign("social"),"Music can be switched off; campaigns with a length keep running")
	var promo = Simulation.new()
	promo.coins = 0
	promo.start_campaign("promo")
	var joined = 0
	for profile in Content.PEOPLE:
		if promo.members.is_member(str(profile.id)): continue
		joined = promo._consider_joining(str(profile.id),100)
		if joined>0: break
	t.check(joined==roundi(promo.billing.fee*0.5),"With the promo the first month costs half")

func _check_prospects(t):
	var roster = {}
	var plain = Schedule.build_members(7,1,0,1,10.0,{},roster)
	var draw = Schedule.build_members(7,1,0,1,10.0,{},roster,{"prospects":2,"traits":["music","novelty"]})
	var busy_street = Schedule.build_members(7,1,0,1,60.0,{},roster,{"traffic":2.0})
	var quiet_street = Schedule.build_members(7,1,0,1,60.0,{},roster,{"traffic":0.0})
	t.check(draw.size()==plain.size()+2 and busy_street.size()>quiet_street.size() and quiet_street.is_empty(),"Campaigns bring extra visitors and foot traffic scales the rest")
	var plain_ids = plain.map(func(entry): return entry.id)
	var leaning = true
	for entry in draw:
		if plain_ids.has(entry.id): continue
		var personality = Personalities.get_personality(Personalities.of_profile(Content.person(str(entry.id))))
		if maxf(float(personality.music),float(personality.novelty))<MarketingContent.PROSPECT_TRAIT_MIN: leaning = false
	t.check(leaning,"Visitors a social campaign brings love music or novelty")

func _check_saves(t):
	var sim = Simulation.new()
	sim.coins = 1000
	sim.start_campaign("social")
	sim.fame_day = {"happy":3,"bad":1}
	sim.fame_trend = 1.5
	var copy = Simulation.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	t.check(copy.marketing.is_active("social",copy.today()) and copy.fame_day=={"happy":3,"bad":1} and is_equal_approx(copy.fame_trend,1.5),"Running campaigns and the day's word of mouth survive a save")
	var old = sim.to_dict()
	old.erase("marketing")
	old.erase("fame_day")
	old.erase("fame_trend")
	var migrated = Simulation.new()
	migrated.from_dict(old)
	t.check(migrated.marketing.active.is_empty() and migrated.fame_day==Fame.empty_day() and is_equal_approx(migrated.fame,sim.fame),"Older saves load with no campaigns and keep their fame")

func _check_scene(t, game):
	game.reset_demo()
	var changes: Array = []
	var listener = func(id, active): changes.append([id,active])
	game.campaign_changed.connect(listener)
	game.sim.coins = 500
	game.coins = 500
	game.start_campaign("music")
	t.check(changes==[["music",true]] and game.music_outside(),"Starting an action from the scene announces it and music plays outside")
	game.stop_campaign("music")
	t.check(changes.back()==["music",false] and not game.music_outside(),"Switching music off is announced too")
	game.campaign_changed.disconnect(listener)
	var ui = game.ui
	ui.open_category("marketing")
	var fichas = ui.fichas_gestion.marketing()
	var por_id = {}
	for ficha in fichas: por_id[ficha.id] = ficha
	t.check(fichas.size()==MarketingContent.listed().size()+2 and fichas.all(func(f): return f.dibujo.is_valid()),"Marketing in the catalog lists every action and influencer with a picture")
	t.check(not por_id["marketing:billboard"].activo and por_id["marketing:billboard"].boton.contains("nivel"),"Locked actions say what they need")
	t.check(ui.close_active_panel() and not ui.drawer.visible,"Escape closes them")
	t.check(game.ui.happiness.fame_label.text.begins_with("Fama"),"The happiness card shows fame under it")
