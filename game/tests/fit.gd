extends RefCounted

# Measures rendered meshes against construction footprints. Used by the smoke
# test and by tools/fit_report.gd.
const Content = preload("res://scripts/content.gd")
const HALF_CELL = 0.25
# Bevels and thin outlines may poke this far past the footprint edge.
const TOLERANCE = 0.03
const PROBE_ANCHOR = Vector2i(7,5)

static func world_aabb(node: Node3D) -> AABB:
	var result = AABB()
	var first = true
	for candidate in node.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = candidate
		if mesh.mesh==null or not mesh.is_visible_in_tree(): continue
		var box = mesh.global_transform*mesh.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result

static func footprint_rect(game, cells: Array) -> Rect2:
	var low: Vector3 = game._point(cells[0])
	var high: Vector3 = low
	for cell in cells:
		var p: Vector3 = game._point(cell)
		low = Vector3(minf(low.x,p.x),0,minf(low.z,p.z))
		high = Vector3(maxf(high.x,p.x),0,maxf(high.z,p.z))
	return Rect2(Vector2(low.x-HALF_CELL,low.z-HALF_CELL),Vector2(high.x-low.x+HALF_CELL*2,high.z-low.z+HALF_CELL*2))

# Largest distance, in metres, that the meshes reach outside the footprint.
static func overflow(box: AABB, rect: Rect2) -> float:
	return maxf(maxf(rect.position.x-box.position.x,box.end.x-rect.end.x),maxf(rect.position.y-box.position.z,box.end.z-rect.end.y))

# One entry per fixture and per catalog item in each orientation:
# {"name", "overflow", "size"} where size is the mesh extent in metres.
static func measure_fixtures(game) -> Array:
	var result = []
	for id in Content.FIXTURES:
		var box = world_aabb(game.fixture_nodes[id])
		result.append({"name":id,"overflow":overflow(box,footprint_rect(game,game._fixture_cells(id))),"size":box.size})
	return result

static func measure(game) -> Array:
	var result = measure_fixtures(game)
	var probes = [["bike","kora"],["bike","nexo"],["bike","vertice"],["bike","aster"],["rower","remo"],["dumbbells",""],["press",""],["drink",""],["snack",""],["plant",""],["stool",""],["desk",""],["mirror",""]]
	for probe in probes:
		for turns in range(4):
			var item = {"uid":-900-turns,"kind":probe[0],"x":PROBE_ANCHOR.x,"y":PROBE_ANCHOR.y,"turns":turns}
			if probe[0]=="bike": item.model = probe[1]
			game._spawn_decoration(item)
			var node: Node3D = game.decor_nodes[int(item.uid)]
			var box = world_aabb(node)
			result.append({"name":probe[0]+("/"+probe[1] if not str(probe[1]).is_empty() else "")+" giro "+str(turns),"overflow":overflow(box,footprint_rect(game,game._item_cells(item))),"size":box.size})
			game.decor_nodes.erase(int(item.uid))
			# Detach geometry while its imported materials are still alive.
			for mesh in node.find_children("*","MeshInstance3D",true,false):
				mesh.mesh = null
			node.free()
	return result

static func report(game) -> PackedStringArray:
	var lines = PackedStringArray()
	for entry in measure(game):
		var size: Vector3 = entry.size
		lines.append("%-20s sobra %+.2f m   tamaño %.2f × %.2f × %.2f m%s" % [entry.name,entry.overflow,size.x,size.z,size.y,"   ← NO CABE" if entry.overflow>TOLERANCE else ""])
	return lines
