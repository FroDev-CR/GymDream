extends RefCounted

# Memberships, the monthly fee and the income calendar (docs/plan-v2.md, 4).
# Run from smoke.gd, which owns check().

const Simulation = preload("res://scripts/simulation.gd")
const Billing = preload("res://scripts/billing.gd")
const Pricing = preload("res://scripts/pricing.gd")
const Personalities = preload("res://scripts/personalities.gd")
const Content = preload("res://scripts/content.gd")
const SaveFile = preload("res://scripts/save.gd")

func run(t, game):
	_check_calendar_math(t)
	_check_new_club(t)
	_check_monthly_charges(t)
	_check_day_pass_and_joining(t)
	_check_fee_changes(t)
	_check_cancellations(t)
	_check_income_calendar(t)
	_check_saving(t)
	_check_panel(t,game)

func _check_calendar_math(t):
	t.check(Billing.day_index(1,0)==0 and Billing.day_index(2,3)==10 and Billing.month_of(27)==1 and Billing.month_of(28)==2 and Billing.day_of_month(30)==3,"Months are four weeks long")
	t.check(Billing.is_due(-5,23) and Billing.is_due(-5,51) and Billing.is_due(4,4) and not Billing.is_due(4,3) and not Billing.is_due(-5,24),"A member pays on joining and every 28 days after")
	t.check(Billing.clamp_fee(7)==Billing.MIN_FEE and Billing.clamp_fee(999)==Billing.MAX_FEE and Billing.clamp_fee(124)==120,"The fee stays between its limits in steps of 10")
	t.check(Personalities.ALL.size()==15 and Personalities.for_trait("Atleta")=="atleta" and Personalities.for_trait("Coqueta")=="coqueta","There are 15 personalities and every trait has one")
	var names_match = true
	for profile in Content.PEOPLE:
		var p = Personalities.get_personality(Personalities.of_profile(profile))
		if int(p.patience)!=int(profile.patience) or not is_equal_approx(float(p.wait),float(profile.wait)) or not is_equal_approx(float(p.quality),float(profile.quality)): names_match = false
	t.check(names_match,"Each named client keeps the weights of their personality")

func _check_new_club(t):
	var sim = Simulation.new()
	t.check(sim.members.active_count()==0 and sim.coins==Simulation.START_COINS and Billing.month_total(sim.month_calendar())==0,"El club abre sin matrículas ni cuotas inventadas")
	t.check(sim.day_schedule.size()>=4 and sim.day_schedule.all(func(c): return c.get("extra","")=="new"),"Las primeras citas son de prueba")
	sim.members.join("sofia","constante",0)
	sim._charge("sofia",0)
	sim._start_day()
	var copia = Simulation.new()
	copia.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	t.check(copia.members.active_count()==1 and copia.month_calendar()[0].collected==120 and copia.month_calendar(2)[0].due==120,"La matrícula cobra una vez, se guarda y se renueva a los 28 días")
	var anterior = _con_socios()
	anterior._charge("lucia",0)
	copia.from_dict(JSON.parse_string(JSON.stringify(anterior.to_dict())))
	t.check(copia.members.active_count()==1 and copia.members.is_member("lucia") and copia.month_calendar()[0].collected==120,"Se conservan las cuotas ya cobradas al retirar las altas ficticias")

func _con_socios():
	var sim = Simulation.new()
	sim.members.seed_members(87,Content.people_for_level(1),0,Personalities.of_profile)
	return sim

func _check_monthly_charges(t):
	var sim = _con_socios()
	var day = 1
	while sim.members.due_on(day).is_empty(): day += 1
	var due = sim.members.due_on(day)
	_go_to_day(sim,day)
	var before = sim.coins
	sim._start_day()
	var events = sim.pop_events()
	var fees: Array = events.filter(func(e): return e.type=="fees")
	t.check(sim.coins==before+due.size()*sim.billing.fee and sim.billing.collected_on(day)==due.size()*sim.billing.fee,"Members due today pay the monthly fee once: "+str(due))
	t.check(fees.size()==1 and int(fees[0].count)==due.size(),"The charges raise one notice for the day")
	_go_to_day(sim,day+Billing.MONTH_DAYS)
	before = sim.coins
	sim._start_day()
	t.check(sim.coins>=before+(due.size()-1)*sim.billing.fee,"They pay again on the same day next month")
	# Through the real calendar: a day rollover charges whoever is due (day 7
	# may also bring the weekly goal prize).
	var live = _con_socios()
	var next_due = 1
	while live.members.due_on(next_due).is_empty(): next_due += 1
	var expected = live.members.due_on(next_due).size()*live.billing.fee
	_go_to_day(live,next_due-1)
	live.day_clock = Simulation.DAY_LENGTH-0.5
	before = live.coins
	live.advance_calendar(1.0,func(_id): return false)
	t.check(live.today()==next_due and live.billing.collected_on(next_due)==expected and live.coins>=before+expected,"Rolling into a due day charges it")

func _check_day_pass_and_joining(t):
	var sim = _con_socios()
	# No goal rewards mixed into the coin count.
	sim.goals = []
	var member = {"id":"sofia","profile":Content.person("sofia"),"mood":72,"loyalty":50,"preference":"treadmill"}
	var before = sim.coins
	var pay = sim.record_visit(member,true,{"score":70,"wait":80.0,"comfort":68.0,"quality":65.0,"condition":85.0,"amenity":30.0},"Bien.")
	t.check(pay==0 and sim.coins==before and sim.visits==1,"A member's visit is already paid by the month")
	var guest = {"id":"ana","profile":Content.person("ana"),"mood":70,"loyalty":50,"preference":"treadmill"}
	before = sim.coins
	pay = sim.record_visit(guest,true,{"score":95,"wait":95.0,"comfort":90.0,"quality":90.0,"condition":100.0,"amenity":95.0},"Excelente.")
	var day_pass = int(Content.VISIT_PAY.treadmill)+3
	var joined = sim.members.is_member("ana")
	t.check(sim.coins==before+pay and pay==day_pass+(sim.billing.fee if joined else 0),"A visitor pays a day pass, plus the first month when they join")
	t.check(Pricing.join_chance(95.0,0.0)>0.95 and Pricing.join_chance(30.0,0.0)<0.1 and Pricing.join_chance(80.0,0.6)<Pricing.join_chance(80.0,0.0),"A great visit and a fair fee make joining likely")
	if joined: t.check(int(sim.members.member("ana").joined_day)==sim.today() and sim.members.due_on(sim.today()+Billing.MONTH_DAYS).has("ana"),"A new member pays again a month after joining")

func _check_fee_changes(t):
	var sim = _con_socios()
	var reference = sim.reference_price()
	t.check(reference>=100 and reference<=140,"The starting club is worth about 120 a month: "+str(reference))
	sim.offer = {"machine_kinds":4,"avg_quality":80.0,"services":2}
	t.check(sim.reference_price()>reference+60,"Better machines and services raise what the club is worth")
	sim.offer = {"machine_kinds":1,"avg_quality":65.0,"services":0}
	var moods_before = {}
	for id in sim.members.active(): moods_before[id] = sim.mood_of(id)
	var raised = sim.set_fee(300)
	var lower_moods = true
	for id in raised.upset:
		if sim.mood_of(id)>=float(moods_before[id]): lower_moods = false
	t.check(raised.fee==300 and raised.upset.size()==10 and lower_moods,"Raising the fee far above the reference upsets the members")
	t.check(sim.price_pain("lucia")>sim.price_pain("bruno"),"Price-sensitive personalities feel it more")
	var lowered = sim.set_fee(100)
	t.check(lowered.fee==100 and int(lowered.pleased)==10 and lowered.upset.is_empty(),"Lowering it pleases them")
	var same = sim.set_fee(100)
	sim.pop_events()
	t.check(same.upset.is_empty() and int(same.pleased)==0,"Setting the same fee changes nothing")

func _check_cancellations(t):
	var sim = _con_socios()
	var day = 1
	while sim.members.due_on(day).is_empty(): day += 1
	var id = str(sim.members.due_on(day)[0])
	sim._set_mood(id,20)
	_go_to_day(sim,day)
	var before = sim.coins
	sim._start_day()
	var events = sim.pop_events()
	var left: Array = events.filter(func(e): return e.type=="left" and e.id==id)
	t.check(not sim.members.is_member(id) and left.size()==1 and str(left[0].reason).begins_with("Dejo el club"),"An unhappy member cancels on their charge day and says why")
	t.check(sim.billing.collected_on(day)==sim.coins-before,"A member who cancels is not charged")
	sim.build_day_schedule()
	var skipped = true
	for entry in sim.todays_schedule():
		if entry.id==id and not entry.get("skipped",false): skipped = false
	t.check(skipped,"Former members stop coming")
	t.check(Pricing.leave_chance(80.0,0.0)==0.0 and Pricing.leave_chance(70.0,0.8)>0.3 and Pricing.leave_chance(25.0,0.0)==1.0,"Happy members at a fair fee stay")

func _check_income_calendar(t):
	var sim = _con_socios()
	var calendar: Array = sim.month_calendar()
	var expected = 0
	for id in sim.members.active():
		var d = int(sim.members.member(id).joined_day)+Billing.MONTH_DAYS
		if d>=0 and d<Billing.MONTH_DAYS: expected += sim.billing.fee
	var due_total = 0
	for entry in calendar: due_total += int(entry.due)
	t.check(calendar.size()==28 and calendar[0].today and due_total==expected and Billing.month_total(calendar)==expected,"The calendar shows each day's fixed income for the month: "+str(expected))
	# Charged today at one fee, then the fee changes: today keeps what was paid.
	var day = 1
	while sim.members.due_on(day).is_empty(): day += 1
	var payers = sim.members.due_on(day).size()
	_go_to_day(sim,day)
	sim._start_day()
	sim.set_fee(sim.billing.fee+100)
	var today_entry: Dictionary = sim.month_calendar()[day]
	t.check(today_entry.payers.is_empty() and Billing.day_amount(today_entry)==payers*Billing.DEFAULT_FEE,"Fees already paid today keep their amount after a fee change")

func _check_saving(t):
	var sim = _con_socios()
	_go_to_day(sim,28)
	sim.set_fee(180)
	sim.members.leave("lucia",0)
	var copy = Simulation.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	t.check(copy.billing.fee==180 and not copy.members.is_member("lucia") and copy.members.roster.size()==10,"Members and the fee survive saving")
	t.check(SaveFile.VERSION==10,"The save format is 10")
	# A format 9 save: no members yet.
	var old = sim.to_dict()
	old.erase("members")
	old.erase("billing")
	old.erase("fame")
	old.week_number = 5
	old.week_day = 2
	old.reputation = 70.0
	old.customer_progress = {"ana":{"mood":80,"loyalty":60,"last_score":75}}
	var migrated = Simulation.new()
	migrated.from_dict(JSON.parse_string(JSON.stringify(old)))
	t.check(migrated.members.active_count()==0 and Billing.month_total(migrated.month_calendar())==0,"Las partidas sin registro de socios no generan cobros retroactivos")
	t.check(migrated.billing.fee==Billing.DEFAULT_FEE and migrated.fame>10.0,"They start at the default fee with fame from their reputation")

func _check_panel(t, game):
	game.reset_demo()
	var hud = game.ui.business
	game.ui.refresh()
	t.check(hud.button.visible and hud.button.text.is_empty() and hud.button.get_global_rect().end.y<=game.ui.storey_bar.get_global_rect().position.y and not hud.panel.visible,"A calendar icon sits just above the floor arrows")
	hud.toggle()
	t.check(hud.panel.visible and hud.calendar_title.text=="Enero" and hud.members_label.text.begins_with("0 ") and hud.cells.size()==28 and hud.total_label.text.begins_with("Cobrado"),"It opens the month's income, named after its month")
	game.sim.members.seed_members(87,Content.people_for_level(1),0,Personalities.of_profile)
	hud.refresh()
	var due_index = -1
	var calendar: Array = game.sim.month_calendar()
	for i in range(calendar.size()):
		if not calendar[i].payers.is_empty():
			due_index = i
			break
	hud.cells[due_index].pressed.emit()
	t.check(hud.detail_label.text.contains("pagan") and hud.cells[due_index].text.contains("~"),"Tapping a day names who pays: "+hud.detail_label.text)
	game.ui.week_panel.toggle()
	game.ui.refresh()
	t.check(game.ui.week_panel.visible and not hud.panel.visible,"Tu semana and the calendar never overlap")
	game.ui.week_panel.hide()
	hud.toggle()
	t.check(game.ui.close_active_panel() and not hud.panel.visible,"Back closes the calendar first")
	game.reset_demo()

# Puts the calendar at the start of an absolute day.
func _go_to_day(sim, day: int):
	sim.week_number = floori(day/7.0)+1
	sim.week_day = posmod(day,7)
	sim.day_clock = 0.0
