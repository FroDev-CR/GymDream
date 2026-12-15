extends RefCounted

# Fictional brands: logos, badges on every machine, per-tier bike detail and
# the logo on catalog cards. Run from smoke.gd, which owns check().

const Brands = preload("res://scripts/brands.gd")
const Art = preload("res://scripts/art.gd")
const Content = preload("res://scripts/content.gd")
const SCREEN = Color("223231")

func run(t, game):
	_check_logos(t)
	_check_fixtures(t,game)
	_check_bike_tiers(t,game)
	_check_catalog(t,game)

func _badges(node: Node) -> Array:
	var found = []
	for mesh in node.find_children("*","MeshInstance3D",true,false):
		if mesh.has_meta("brand"): found.append(str(mesh.get_meta("brand")))
	return found

func _check_logos(t):
	var missing = []
	for id in Brands.BRANDS:
		var logo = Brands.logo(id)
		if logo==null or logo.get_width()!=4*logo.get_height(): missing.append(id)
	t.check(missing.is_empty(),"Every brand has a 4:1 logo "+str(missing))
	var unbranded = []
	for kind in ["treadmill","bench","rack","rower","drink","snack"]:
		if not Brands.BRANDS.has(Brands.brand_for(kind)): unbranded.append(kind)
	for model in Content.BIKES:
		if Brands.brand_for("bike",str(model.id))!=str(model.id): unbranded.append(model.id)
	t.check(unbranded.is_empty(),"Every machine and vending model has its own brand "+str(unbranded))
	var names = {}
	for id in Brands.BRANDS: names[str(Brands.BRANDS[id].name).to_lower()] = true
	t.check(names.size()==Brands.BRANDS.size(),"Brand names are all different")
	var decal = Brands.decal_material("kora")
	t.check(decal.specular_mode==BaseMaterial3D.SPECULAR_DISABLED and not decal.emission_enabled and decal.metallic==0.0,"Brand badges are matte stickers")

func _check_fixtures(t, game):
	var expected = {"treadmill":"senda","bench":"roble","rack":"roble"}
	var wrong = []
	for id in expected:
		var found = _badges(game.fixture_nodes[id])
		if found.is_empty() or found.any(func(b): return b!=expected[id]): wrong.append(id+str(found))
	t.check(wrong.is_empty(),"The starting treadmill, bench and rack carry their brand badges "+str(wrong))
	var holder = Node3D.new()
	game.add_child(holder)
	var drink = _badges(Art.vending(holder,Vector3.ZERO,"drink"))
	var snack = _badges(Art.vending(holder,Vector3.ZERO,"snack"))
	var rower = _badges(Art.rower(holder,Vector3.ZERO))
	t.check(drink==["sorbo","sorbo"] and snack==["crujo","crujo"],"Vending machines show their brand on the front and the side")
	t.check(rower==["marea"],"The rower carries its brand on the rail")
	holder.free()

func _check_bike_tiers(t, game):
	var holder = Node3D.new()
	game.add_child(holder)
	var parts = []
	var screens = []
	var badges_ok = true
	var soft_glow = true
	for i in Content.BIKES.size():
		var bike = Art.bike(holder,Vector3.ZERO,i)
		var meshes = bike.find_children("*","MeshInstance3D",true,false)
		parts.append(meshes.size())
		var found = _badges(bike)
		badges_ok = badges_ok and found.size()==2 and found.all(func(b): return b==str(Content.BIKES[i].id))
		var widest = 0.0
		for mesh in meshes:
			var m = mesh.material_override
			if m is StandardMaterial3D and m.emission_enabled: soft_glow = soft_glow and m.emission_energy_multiplier<=0.35
			if m==Art.material(SCREEN): widest = maxf(widest,mesh.get_aabb().size.x)
		screens.append(widest)
	t.check(badges_ok,"Each bike wears two badges of its own brand")
	var richer = true
	for i in range(1,parts.size()): richer = richer and parts[i]>parts[i-1]
	t.check(richer,"Higher bike tiers carry more detail "+str(parts))
	t.check(screens[0]>0.0 and screens[3]>screens[0],"Every bike has a console screen and Aster's is the largest "+str(screens))
	t.check(soft_glow,"Bike consoles glow softly")
	holder.free()

func _check_catalog(t, game):
	var logos = {}
	for card in game.ui.machine_list.get_children():
		var logo = card.get_node_or_null("Marca")
		if logo!=null: logos[logo.texture.resource_path.get_file().get_basename()] = true
	var fichas = game.ui.catalog_buttons.filter(func(e): return e.kind=="bike" and e.has("card"))
	t.check(fichas.size()==1,"Bicicletas en una sola tarjeta")
	var ficha = fichas[0]
	game.ui._refresh_catalog_locks()
	for i in Content.BIKES.size():
		ficha.grados[i].pressed.emit()
		var marca = ficha.card.get_node("Marca").texture.resource_path.get_file().get_basename()
		logos[marca] = true
		var modelo = Content.BIKES[i]
		var nivel = Content.unlock_level("bike",modelo.id)
		var partes = ficha.card.get_meta("partes")
		var texto = "Nivel "+str(nivel) if game.sim.level<nivel else "Colocar · "+str(Content.price("bike",modelo.id))
		t.check(marca==modelo.id and partes.boton.text==texto and partes.boton.visible and ficha.compras.filter(func(b): return b.visible).size()==1 and str(modelo.comfort) in partes.detalle.text,"Marca, precio, bloqueo y ficha de "+modelo.name)
	game.ui._cambiar_gama(ficha,0)
	var wanted = ["senda","kora","nexo","vertice","aster","marea","roble"]
	t.check(wanted.all(func(b): return logos.has(b)),"Catalog machine cards show their brand logo "+str(logos.keys()))
