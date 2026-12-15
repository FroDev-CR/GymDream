@tool
extends EditorScenePostImport

# Se aplica al importar cada personaje: une los vértices de las caras planas,
# calcula normales suaves (respetando los bordes marcados), redondea el
# cuerpo con una subdivisión y prepara el rostro: coordenadas de frente para
# el dibujo de la cara, en lugar de los bloques que hacían de ojos y cejas.
# Trabaja en las unidades del modelo: x a los lados, -y al frente, z arriba.
const GRADOS_BORDE = {"Hair":74.0,"Skin":85.0,"":58.0}
const REDONDEO = 0.7
# Lo que no gana nada con más triángulos: pelo, aretes, barba y manos.
const SIN_REFINAR = ["Hair","Red","Earrings"]
const HUESOS_MANO = ["Index","Middle","Ring","Pinky","Thumb","Wrist"]
const CAJITAS = ["Eye","Eyebrows","Brown","Hair_Brown"]
# Ventana del rostro que cubre el dibujo de scripts/rostro.gd.
const ROSTRO = Rect2(-0.0011,0.0150,0.0022,0.0028)

func _post_import(escena: Node) -> Object:
	for nodo in escena.find_children("*","MeshInstance3D",true,false): _malla(nodo)
	return escena

func _malla(nodo: MeshInstance3D):
	var cabeza = str(nodo.name).ends_with("Head")
	var partes = []
	for i in nodo.mesh.get_surface_count():
		var material = nodo.mesh.surface_get_material(i)
		partes.append({"material":material,"nombre":str(material.resource_name),"a":nodo.mesh.surface_get_arrays(i)})
	if cabeza: partes = _unir_piel(partes)
	var malla = ImporterMesh.new()
	for parte in partes:
		# Los ojos y las cejas se dibujan después (scripts/rostro.gd).
		if cabeza and parte.nombre in CAJITAS: continue
		malla.add_surface(Mesh.PRIMITIVE_TRIANGLES,_refinar(parte,nodo.skin,cabeza and parte.nombre=="Skin"),[],{},parte.material,parte.nombre)
	malla.generate_lods(60.0,25.0,[])
	nodo.mesh = malla.get_mesh()

# La mandíbula venía como otro material; unida a la cara no deja costura.
func _unir_piel(partes: Array) -> Array:
	var cara = partes.filter(func(p): return p.nombre=="Skin")[0]
	for extra in partes.filter(func(p): return p.nombre=="Skin_Darker"):
		var corrido = cara.a[Mesh.ARRAY_VERTEX].size()
		for tipo in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
			var junto = cara.a[tipo]
			junto.append_array(extra.a[tipo])
			cara.a[tipo] = junto
		var indices: PackedInt32Array = cara.a[Mesh.ARRAY_INDEX]
		for i in extra.a[Mesh.ARRAY_INDEX]: indices.append(i+corrido)
		cara.a[Mesh.ARRAY_INDEX] = indices
	return partes.filter(func(p): return p.nombre!="Skin_Darker")

func _clave(v: Vector3) -> Vector3i:
	return Vector3i((v*2.0e6).round())

func _borde_de(nombre: String) -> float:
	for prefijo in GRADOS_BORDE:
		if not prefijo.is_empty() and nombre.begins_with(prefijo): return cos(deg_to_rad(GRADOS_BORDE[prefijo]))
	return cos(deg_to_rad(GRADOS_BORDE[""]))

func _refinar(parte: Dictionary, piel: Skin, rostro: bool) -> Array:
	var a = parte.a
	var borde = _borde_de(parte.nombre)
	var puntos = []
	var pesos = []
	var indice_de = {}
	var caras = []
	var orden: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var remapa = []
	for i in a[Mesh.ARRAY_VERTEX].size():
		var v: Vector3 = a[Mesh.ARRAY_VERTEX][i]
		var k = _clave(v)
		if not indice_de.has(k):
			indice_de[k] = puntos.size()
			puntos.append(v)
			var p = {}
			for j in 4:
				var w = a[Mesh.ARRAY_WEIGHTS][i*4+j]
				if w>0.0: p[a[Mesh.ARRAY_BONES][i*4+j]] = p.get(a[Mesh.ARRAY_BONES][i*4+j],0.0)+w
			pesos.append(p)
		remapa.append(indice_de[k])
	for i in range(0,orden.size(),3):
		var t = [remapa[orden[i]],remapa[orden[i+1]],remapa[orden[i+2]]]
		if t[0]!=t[1] and t[1]!=t[2] and t[0]!=t[2]: caras.append(t)
	var refina = not SIN_REFINAR.any(func(n): return parte.nombre.begins_with(n))
	if refina: caras = _subdividir(puntos,pesos,caras,borde,piel)
	return _armar(puntos,pesos,caras,borde,rostro)

func _normal_cara(puntos: Array, t: Array) -> Vector3:
	# Godot recorre las caras en sentido horario.
	return ((puntos[t[2]]-puntos[t[0]])*1000.0).cross((puntos[t[1]]-puntos[t[0]])*1000.0)

func _es_mano(p: Dictionary, piel: Skin) -> bool:
	var mejor = -1
	for b in p:
		if mejor<0 or p[b]>p[mejor]: mejor = b
	var nombre = str(piel.get_bind_name(mejor))
	return HUESOS_MANO.any(func(h): return nombre.begins_with(h))

# Parte cada arista en dos y empuja el punto medio hacia la curva que marcan
# las normales de sus extremos (teselado de Phong). Los puntos originales no
# se mueven, así que el cuerpo conserva su volumen.
func _subdividir(puntos: Array, pesos: Array, caras: Array, borde: float, piel: Skin) -> Array:
	var normales = []
	normales.resize(puntos.size())
	normales.fill(Vector3.ZERO)
	var vecinas = {}
	var planas = []
	for t in caras:
		var n = _normal_cara(puntos,t)
		planas.append(n.normalized())
		for k in 3:
			normales[t[k]] += n
			var e = Vector2i(mini(t[k],t[(k+1)%3]),maxi(t[k],t[(k+1)%3]))
			if not vecinas.has(e): vecinas[e] = []
			vecinas[e].append(planas.size()-1)
	var medios = {}
	for t in caras:
		if t.all(func(i): return _es_mano(pesos[i],piel)): continue
		for k in 3:
			var e = Vector2i(mini(t[k],t[(k+1)%3]),maxi(t[k],t[(k+1)%3]))
			if medios.has(e): continue
			var m: Vector3 = (puntos[e.x]+puntos[e.y])*0.5
			var lados = vecinas[e]
			if lados.size()==2 and planas[lados[0]].dot(planas[lados[1]])>borde:
				var nx = normales[e.x].normalized()
				var ny = normales[e.y].normalized()
				var curva = ((m-nx*(m-puntos[e.x]).dot(nx))+(m-ny*(m-puntos[e.y]).dot(ny)))*0.5
				m = m.lerp(curva,REDONDEO)
			medios[e] = puntos.size()
			puntos.append(m)
			var p = {}
			for b in pesos[e.x]: p[b] = p.get(b,0.0)+pesos[e.x][b]*0.5
			for b in pesos[e.y]: p[b] = p.get(b,0.0)+pesos[e.y][b]*0.5
			pesos.append(p)
	var nuevas = []
	for t in caras:
		var m = []
		for k in 3: m.append(medios.get(Vector2i(mini(t[k],t[(k+1)%3]),maxi(t[k],t[(k+1)%3])),-1))
		var partidas = m.filter(func(x): return x>=0).size()
		if partidas==0: nuevas.append(t)
		elif partidas==3: nuevas.append_array([[t[0],m[0],m[2]],[m[0],t[1],m[1]],[m[2],m[1],t[2]],[m[0],m[1],m[2]]])
		else:
			# Junto a una zona sin refinar: abanico con los puntos que haya.
			var anillo = []
			var arranque = 0
			for k in 3:
				anillo.append(t[k])
				if m[k]>=0:
					anillo.append(m[k])
					arranque = anillo.size()-1
			for k in range(1,anillo.size()-1): nuevas.append([anillo[arranque],anillo[(arranque+k)%anillo.size()],anillo[(arranque+k+1)%anillo.size()]])
	return nuevas

func _armar(puntos: Array, pesos: Array, caras: Array, borde: float, rostro: bool) -> Array:
	var planas = []
	var en_punto = {}
	for i in caras.size():
		planas.append(_normal_cara(puntos,caras[i]))
		for k in 3:
			if not en_punto.has(caras[i][k]): en_punto[caras[i][k]] = []
			en_punto[caras[i][k]].append(i)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in caras.size():
		var propia = planas[i].normalized()
		var centro = (puntos[caras[i][0]]+puntos[caras[i][1]]+puntos[caras[i][2]])/3.0
		var de_frente = rostro and propia.y<0.15 and centro.y<-0.0003
		for k in 3:
			var p: int = caras[i][k]
			var suma = Vector3.ZERO
			for otra in en_punto[p]:
				var n = planas[otra].normalized()
				if n.dot(propia)>borde: suma += n*_angulo(puntos,caras[otra],p)
			st.set_normal(suma.normalized() if suma.length()>0.0001 else propia)
			var v: Vector3 = puntos[p]
			st.set_uv(Vector2((v.x-ROSTRO.position.x)/ROSTRO.size.x,1.0-(v.z-ROSTRO.position.y)/ROSTRO.size.y) if de_frente else Vector2.ZERO)
			_huesos(st,pesos[p])
			st.add_vertex(v)
	st.index()
	return st.commit_to_arrays()

func _angulo(puntos: Array, t: Array, p: int) -> float:
	var k = t.find(p)
	return (puntos[t[(k+1)%3]]-puntos[p]).normalized().angle_to((puntos[t[(k+2)%3]]-puntos[p]).normalized())

func _huesos(st: SurfaceTool, p: Dictionary):
	var claves = p.keys()
	claves.sort_custom(func(x,y): return p[x]>p[y])
	var b = PackedInt32Array([0,0,0,0])
	var w = PackedFloat32Array([0,0,0,0])
	var total = 0.0
	for i in mini(4,claves.size()): total += p[claves[i]]
	for i in mini(4,claves.size()):
		b[i] = claves[i]
		w[i] = p[claves[i]]/total
	st.set_bones(b)
	st.set_weights(w)
