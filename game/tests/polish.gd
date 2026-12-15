extends RefCounted

# Player-facing polish from the December walkthrough: the "Tu semana" panel
# with goals, level road and today's agenda. Run from smoke.gd, which owns
# check().

const Goals = preload("res://scripts/goals.gd")

func run(t, game):
	game.reset_demo()
	_check_week_panel(t,game)
	_check_celebrations(t,game)
	game.reset_demo()

func _check_week_panel(t, game):
	var panel = game.ui.week_panel
	game.ui.refresh()
	t.check(game.ui.week_button.visible and game.ui.week_button.text=="Tu semana · 0/3","Under Opiniones a button opens Tu semana and counts the goals done")
	panel.toggle()
	var texts = []
	for row in panel.goal_rows: texts.append(row.text.text)
	var expected = []
	for goal in game.sim.goals: expected.append(Goals.describe(goal))
	t.check(panel.visible and texts==expected,"Tu semana lists this week's three goals "+str(texts))
	t.check(panel.level_title.text=="Nivel 1  ·  Próximo 2" and panel.visit_text.text.begins_with("Visitas 0/") and panel.unlock_text.text.contains("Desbloquea"),"It shows the road to the next level and what it unlocks")
	panel.alternar.pressed.emit()
	t.check(panel.unlock_text.visible and not panel.agenda_card.visible and panel.unlock_text.get_minimum_size().y<=134,"Los desbloqueos completos tienen su propia vista sin pisar la agenda")
	panel.alternar.pressed.emit()
	t.check(not panel.unlock_text.visible and panel.agenda_card.visible,"El botón permite regresar a las visitas")
	t.check(game.ui.day_label.text.begins_with("Lunes 1 ·") and game.ui.storey_bar.get_theme_stylebox("panel") is StyleBoxEmpty,"El reloj incluye el día del mes y la cruz no tiene fondo")
	game.ui.happiness.show_fame(10,1)
	t.check(game.ui.happiness.fame_label.text=="Fama 10" and game.ui.happiness.tendencia==1,"El indicador de tendencia se dibuja sin depender de la fuente")
	# Some seeds bring nobody after the opening hour: then it says when
	# tomorrow starts.
	var agenda = panel.agenda[0].text
	t.check(agenda.contains("·") or agenda.contains("Mañana la primera llega"),"It names who comes next today, or when tomorrow starts: "+agenda)
	game.sim.goals[0].progress = 999
	game.sim.goals[0].done = true
	game.ui.refresh()
	t.check(game.ui.week_button.text=="Tu semana · 1/3" and panel.goal_rows[0].count.text.contains("/"),"A completed goal updates the button and the row")
	game.ui.open_history()
	t.check(not panel.visible and game.ui.history.visible,"Opening Opiniones closes Tu semana")
	game.ui.open_history()
	panel.toggle()
	game.ui.open_drawer(true)
	t.check(not panel.visible and not game.ui.week_button.visible,"The catalog closes the panel and hides its button")
	game.ui.close_drawer()

func _check_celebrations(t, game):
	var Main = game.get_script()
	t.check(Main.placed_message({"kind":"bike","model":"aster"}).contains("Aster Élite") and Main.placed_message({"kind":"drink"}).begins_with("Bebidas listas") and Main.placed_message({"kind":"plant"}).contains("Planta"),"Each purchase names what was placed and what it does")
	var audio = preload("res://scripts/gym_audio.gd")
	var sounds = true
	for sound in ["chime","fanfare","place","clank"]:
		if not audio.BASE_DB.has(sound) or not ResourceLoader.exists("res://assets/audio/"+sound+".wav"): sounds = false
	t.check(sounds and audio.MACHINE.dumbbells=="clank" and audio.MACHINE.press=="clank","Goals, levels, placing and free weights have their own sounds")
	var aviso = game.ui.toast_label.text
	game._announce_level(2)
	t.check(game.ui.toast_label.text==aviso,"El nivel se anuncia una sola vez en la celebración")
	var banner = game.ui.root.find_child("Festejo",false,false)
	game.ui.refresh()
	t.check(banner!=null and game.ui.root.find_child("Confeti",false,false)!=null,"A new level drops a banner and a burst of confetti")
	t.check(not game.ui.tutorial_card.visible,"The level banner hides the tutorial card instead of covering it")
	if banner!=null: banner.free()
	for burst in game.ui.root.find_children("Confeti","",false,false): burst.free()
	game.sim.events.append({"type":"goal","goal":game.sim.goals[0]})
	game._announce_events()
	t.check(game.ui.root.find_child("Confeti",false,false)!=null,"A completed goal throws confetti")
	for burst in game.ui.root.find_children("Confeti","",false,false): burst.free()
