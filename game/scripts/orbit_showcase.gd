extends RefCounted

# Build a live scene with the same catalog, poses, machines and clients as
# career mode. The clock and simulation stay paused to avoid save mutations.
static func prepare(g):
	g.sim.level = 5
	g.coins = 4500
	g.sim.day_clock = 45
	g.clima.forzado = "seco"
	g._update_sky()
	g.wall_clock.text = g.Content.clock(g.day_clock)
	g.toggle_build_mode()
	for pair in [["bike", Vector2i(10,9)], ["drink",Vector2i(14,8)], ["snack",Vector2i(14,10)], ["rower",Vector2i(3,7)]]:
		g.choose_decor(pair[0])
		var cell = pair[1]
		if not g._placement_allowed(cell):
			cell = g.ghost_cell
		g._place(cell)
	if g.build_mode: g.toggle_build_mode()
	g.paused = true
	g.ui.close_drawer()
	g.ui.toast_panel.hide()
	g.ui.notice_queue.clear()
	for sample in [["sofia","bike"],["mateo","rower"]]:
		var c = g._client(sample[0])
		g._begin_client(c,{"id":c.id,"at":0.0,"machine":sample[1],"amenity":"drink"})
		c.preference = sample[1]
		if not g._reserve_machine(c):
			c.node.hide()
			c.stage = "offsite"
			continue
		c.stage = "training"
		c.node.position = g._machine_workout(c)
		c.node.rotation.y = g._training_yaw(c)
	animate(g,0.12)

static func animate(g,delta):
	if g.ui.taller.reto.visible: return
	g.receptionist.animate(delta,"idle")
	for c in g.clients:
		if c.stage!="training": continue
		var action = g.training_action(c.preference)
		c.node.animate(delta,action)
		g.CardioMoves.mover(g.decor_nodes.get(int(c.machine_item.uid)),c.node,action)
