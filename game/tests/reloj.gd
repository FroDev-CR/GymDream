extends RefCounted

# El reloj se arrastra por cualquier pared, como los demás objetos, con los
# mismos eventos de mouse que manda el navegador.

func run(t, g):
	g.reset_demo()
	g.toggle_build_mode()
	g.reset_view()
	_arrastrar(t,g)
	_boton_mover(t,g)
	_prohibidos(t,g)
	_guardado(t,g)
	g.reset_demo()

func _en_pantalla(g, pared: String, largo: float, altura: float) -> Vector2:
	return g.camera.unproject_position(g.reloj.punto(pared,largo,altura))

func _mover(g, punto: Vector2):
	var e = InputEventMouseMotion.new()
	e.position = punto
	g._unhandled_input(e)

func _boton(g, punto: Vector2, apretado: bool):
	var e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = apretado
	e.position = punto
	g._unhandled_input(e)

func _llevar(g, desde: Vector2, hasta: Vector2):
	_boton(g,desde,true)
	for i in range(1,9): _mover(g,desde.lerp(hasta,i/8.0))
	_boton(g,hasta,false)

func _arrastrar(t, g):
	var r = g.reloj
	var agarre = g.camera.unproject_position(r.soporte().global_position)
	t.check(g._fixture_at(agarre)=="reloj","El reloj se puede agarrar con el puntero")
	_llevar(g,agarre,_en_pantalla(g,"Norte",2.47,1.52))
	t.check(r.lado=="Norte" and absf(r.a-2.47)<0.02 and absf(r.y-1.52)<0.02 and not r.moviendo,"El reloj queda justo donde se suelta, a cualquier altura (%.2f, %.2f)" % [r.a,r.y])
	_llevar(g,_en_pantalla(g,"Norte",r.a,r.y),_en_pantalla(g,"Oeste",-1.4,1.6))
	t.check(r.lado=="Oeste" and absf(r.a+1.4)<0.02,"Arrastrándolo pasa de una pared a otra")
	_llevar(g,_en_pantalla(g,"Oeste",r.a,r.y),_en_pantalla(g,"Norte",-1.7,1.6))
	t.check(r.lado=="Oeste" and absf(r.a+1.4)<0.02,"Soltado sobre la ventana vuelve a su lugar")

func _boton_mover(t, g):
	var r = g.reloj
	g.select_fixture("reloj")
	t.check(r.elegido and not r.moviendo and g.selected_fixture.is_empty(),"Tocar el reloj lo selecciona sin abrir una lista")
	g.move_selected()
	_mover(g,_en_pantalla(g,"Norte",1.0,1.9))
	_boton(g,_en_pantalla(g,"Norte",1.0,1.9),true)
	_boton(g,_en_pantalla(g,"Norte",1.0,1.9),false)
	t.check(r.lado=="Norte" and absf(r.a-1.0)<0.02 and not r.moviendo,"Con Mover y un toque el reloj va a esa pared")
	g.select_fixture("reloj")
	g.move_selected()
	_mover(g,_en_pantalla(g,"Oeste",-1.4,1.6))
	t.check(r.guardar().lado=="Norte","Mientras se mueve, la partida conserva el sitio anterior")
	g._cancel_placement()
	t.check(r.lado=="Norte" and absf(r.a-1.0)<0.02 and not r.elegido,"Cancelar lo devuelve a su lugar")

func _prohibidos(t, g):
	var r = g.reloj
	t.check(not r.libre("Norte",-1.7,1.5) and not r.libre("Sur",0.3,1.8) and not r.libre("Oeste",0.6,1.8),"El reloj no tapa la ventana, la puerta ni el rótulo")
	t.check(r.libre("Oeste",0.6,1.1) and r.libre("Este",0.0,1.3) and r.libre("Sur",3.0,2.0),"El resto de las cuatro paredes queda disponible")
	var justo = true
	for pared in ["Norte","Sur","Oeste","Este"]:
		for lejos in [-50.0,50.0]:
			var sitio = r._ajustar(pared,lejos,lejos)
			var fin = r.limites(pared)
			justo = justo and sitio[1]>=fin.x and sitio[1]<=fin.y and sitio[2]>=r.ALTURA.x and sitio[2]<=r.ALTURA.y
	t.check(justo,"El reloj nunca se sale de la pared")

func _guardado(t, g):
	var r = g.reloj
	r.colocar("Este",0.37,1.22)
	var copia = r.guardar()
	r.reiniciar()
	r.leer({"reloj":JSON.parse_string(JSON.stringify(copia))})
	t.check(r.lado=="Este" and is_equal_approx(r.a,0.37) and is_equal_approx(r.y,1.22),"La partida guarda el sitio exacto")
	r.leer({"reloj_sitio":2.0})
	t.check(r.lado=="Oeste" and is_equal_approx(r.a,-1.65),"Las partidas anteriores conservan el sitio de su reloj")
	for malo in [{"reloj":{"lado":"Techo","a":1,"y":1}},{"reloj":{"lado":"Norte","a":"x","y":null}},{"reloj":[]},{"reloj_sitio":"hola"},{}]:
		r.leer(malo)
		if r.lado!="Norte" or not is_equal_approx(r.a,1.35): t.check(false,"Datos dañados dejan el reloj en su sitio inicial: "+str(malo))
