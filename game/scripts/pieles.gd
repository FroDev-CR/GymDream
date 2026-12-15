extends RefCounted

const A = preload("res://scripts/acabados.gd")
# El mapa, tinte y precio se comparten. Las asignaciones son por pieza.
const FICHAS = {
	"":{"nombre":"Original","precio":0,"tinte":"e9d9b9"},
	"laguna":{"nombre":"Acero laguna","precio":122,"tinte":"33b6b0","mapa":A.SATINADO},
	"brasa":{"nombre":"Coral tejido","precio":189,"tinte":"ed7752","mapa":A.SARGA},
	"miel":{"nombre":"Fresno miel","precio":257,"tinte":"efbe77","mapa":A.FRESNO},
	"noche":{"nombre":"Pizarra azul","precio":324,"tinte":"5d80ac","mapa":A.LAJA},
	"salvia":{"nombre":"Salvia","precio":135,"tinte":"93bb85","mapa":A.FRESNO},
	"cobre":{"nombre":"Cobre","precio":176,"tinte":"c97d54","mapa":A.SATINADO},
	"marfil":{"nombre":"Marfil","precio":216,"tinte":"fff0d5","mapa":A.MARMOL},
	"lavanda":{"nombre":"Lavanda","precio":189,"tinte":"ae99df","mapa":A.SARGA},
	"arandano":{"nombre":"Arándano","precio":243,"tinte":"81415f","mapa":A.LAJA},
	"carbon":{"nombre":"Carbón","precio":284,"tinte":"454d5b","mapa":A.BANDA},
	"oasis":{"nombre":"Oasis","precio":338,"tinte":"378679","mapa":A.MARMOL},
	"lino":{"nombre":"Lino","precio":128,"tinte":"e8c8a8","mapa":A.SARGA},
	"pino":{"nombre":"Pino","precio":169,"tinte":"68a38a","mapa":A.FRESNO},
	"cereza":{"nombre":"Cereza","precio":203,"tinte":"bb3654","mapa":A.SATINADO},
	"polar":{"nombre":"Polar","precio":223,"tinte":"95dbeb","mapa":A.MARMOL},
	"bosque":{"nombre":"Bosque","precio":243,"tinte":"366355","mapa":A.ESTUCO},
	"canela":{"nombre":"Canela","precio":250,"tinte":"ad6034","mapa":A.FRESNO},
	"rosa":{"nombre":"Rosa","precio":270,"tinte":"ec9ca4","mapa":A.MARMOL},
	"arena":{"nombre":"Arena","precio":277,"tinte":"c1a77a","mapa":A.LAJA},
	"indigo":{"nombre":"Índigo","precio":284,"tinte":"525490","mapa":A.SARGA},
	"oro":{"nombre":"Oro","precio":331,"tinte":"f7bd42","mapa":A.SATINADO},
	"oceano":{"nombre":"Océano","precio":351,"tinte":"2d688b","mapa":A.BANDA},
	"grafito":{"nombre":"Grafito","precio":378,"tinte":"485055","mapa":A.MARMOL}
}

static func aplicar(raiz: Node3D, id: String):
	if not FICHAS.has(id) or raiz.get_meta("piel_actual","")==id: return
	raiz.set_meta("piel_actual",id)
	for nodo in raiz.find_children("*","MeshInstance3D",true,false):
		var m: MeshInstance3D = nodo
		if not m.mesh or m.name in ["Banda","Sombra","Tapete"] or m.has_meta("brand") or m.has_meta("fijo") or "Pedal" in m.name: continue
		if m.material_override!=null:
			var nuevo = _material(m,-1,m.material_override,id)
			if nuevo!=m.material_override: m.material_override = nuevo
		else:
			for i in m.mesh.get_surface_count():
				var original = m.get_surface_override_material(i)
				if not original: continue
				var nuevo = _material(m,i,original,id)
				if nuevo!=original: m.set_surface_override_material(i,nuevo)

static func _material(m: MeshInstance3D,i: int, actual: Material,id: String) -> Material:
	var clave = "base_piel_"+str(i+1)
	var base = m.get_meta(clave,actual)
	if id.is_empty(): return base
	if not base is StandardMaterial3D or base.transparency!=0 or (i<0 and base.emission_enabled): return base
	if base.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED or base.albedo_texture==A.BANDA: return base
	if i<0 and (m.get_aabb().size.length()<0.24 or base.albedo_color.v<0.37): return base
	if not m.has_meta(clave): m.set_meta(clave,base)
	var ficha = FICHAS[id]
	var color = Color(ficha.tinte)
	var escala = Vector3(1.45,0.85,1.45) if ficha.mapa==A.FRESNO else Vector3.ONE*1.65
	if i<0: return A.superficie(ficha.mapa,color,escala)
	# En importados la paleta UV1 dibuja juntas, tornillos, hojas y productos.
	# Conservarla y variar el tejido y el esmalte en UV2.
	var cache = "acabado_"+id
	if m.has_meta(cache+clave): return m.get_meta(cache+clave)
	var mat = base.duplicate()
	mat.emission_enabled = false
	A.esmalte(mat)
	mat.detail_albedo = ficha.mapa
	mat.uv2_scale = escala
	mat.albedo_color = color*Color(1.48,1.48,1.48)
	m.set_meta(cache+clave,mat)
	return mat
