extends RefCounted

class PermisoPrueba extends RefCounted:
	var activo = true
	func vigente(): return activo
	func actualizar(): return activo

func run(t,g):
	g.reset_demo()
	g.skip_tutorial()
	g.nombre_pendiente = false
	var lab = g.laboratorio
	var real = lab.acceso
	var panel = g.ui.pruebas
	var base = g.coins
	lab.ejecutar("saldo",999999)
	panel.actualizar()
	t.check(g.coins==base and not is_instance_valid(panel.atajo) and lab.enviar(5)==0,"Un invitado no puede abrir Modo Dios ni modificar su partida con el panel")
	lab.acceso = PermisoPrueba.new()
	panel.actualizar()
	panel.abrir()
	t.check(panel.panel.visible and panel.paginas.size()==5,"La sesión de pruebas recibe las cinco secciones")
	var progreso = g.sim.get_script().new()
	var correcto = g.Content.LEVELS.size()==30 and g.Content.MAX_LEVEL==30
	for n in range(2,31):
		var meta = g.Content.LEVELS[n-1]
		progreso.visits = meta.visits-1
		progreso.reputation = meta.reputation
		correcto = correcto and progreso.update_level()==0 and progreso.level_progress().next==n
		progreso.visits += 1
		progreso.reputation -= 1
		correcto = correcto and progreso.update_level()==0
		progreso.reputation += 1
		correcto = correcto and progreso.update_level()==n
	t.check(correcto and progreso.level_progress().next==0,"Los 30 niveles exigen visitas y reputación, sin nivel 31")
	t.check(g.Content.unlock_level("rower","elite")==5 and g.Content.unlock_level("prensa","elite")==5,"El catálogo previo conserva los desbloqueos de nivel 5")
	panel.selector_nivel.item_selected.emit(29)
	var maximo = load("res://main.tscn").instantiate()
	maximo.save_path = g.save_path
	maximo._load_save()
	t.check(maximo.sim.level==30 and panel.selector_nivel.selected==29,"El nivel 30 de Modo Dios persiste al recargar")
	maximo.free()
	panel.saldo.text = "28500"
	panel.fijar_saldo()
	lab.ejecutar("nivel",5)
	lab.ejecutar("fama",85)
	lab.ejecutar("reputacion",89)
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.coins==28500 and copia.sim.level==5 and copia.sim.fame==85 and copia.reputation==89,"Monedas, nivel, fama y reputación se conservan en la misma partida")
	copia.free()
	lab.ejecutar("sumar",-50000)
	t.check(g.coins==0,"El saldo no puede quedar negativo")
	lab.ejecutar("saldo",2000)
	panel.cambiar(1)
	var n = lab.enviar(5)
	t.check(n==5 and g.visitas_presentes()==g.aforo() and g.admision.fila.size()==3 and lab.enviar(1,"sofia")==0,"Las visitas creadas respetan la cola y no duplican clientes")
	lab.ejecutar("aforo")
	g._advance_calendar(0.01)
	t.check(g.visitas_presentes()==5 and g.admision.fila.is_empty(),"El aforo de prueba deja entrar a la fila pendiente")
	lab.ejecutar("demanda")
	lab.actualizar()
	t.check(g.visitas_presentes()>5,"Las llegadas continuas incorporan más clientes")
	lab.ejecutar("fila")
	lab.ejecutar("animo",10)
	t.check(not lab.alta_demanda and g.clients[0].mood==10,"Se pueden detener las llegadas y ajustar el ánimo")
	panel.cambiar(2)
	var ids = panel.Visor.opciones()
	var validas = true
	for i in ids.size():
		panel.animaciones.select(i)
		panel.reproducir()
		panel.visor.paso(0.1)
		validas = validas and panel.visor.modo==ids[i] and is_instance_valid(panel.visor.sujeto.skeleton)
	t.check(validas and ids.size()>=23,"El visor reproduce las %d acciones del personaje y sus equipos"%ids.size())
	panel.cambiar(3)
	lab.ejecutar("inventario")
	lab.ejecutar("estilos")
	t.check(g.inventory.size()>=g.Content.FURNITURE.size() and g.cosmetics.disenos.has("brasa"),"El lote y los acabados se obtienen del catálogo actual")
	lab.ejecutar("mancha","charco")
	var sucio = g.sim.limpieza.nivel()<100
	lab.ejecutar("limpiar")
	t.check(sucio and g.sim.limpieza.nivel()==100,"Se ensucia y limpia el local sin eliminar al personal")
	lab.ejecutar("aforo")
	lab.ejecutar("aforo")
	lab.enviar(100)
	t.check(g.visitas_presentes()==g.clients.size(),"Todos los personajes disponibles se incorporan sin duplicados con aforo libre")
	panel.cambiar(4)
	lab.ejecutar("tiempo",60)
	lab.ejecutar("dia")
	t.check(g.week_day==1 and g.day_clock<0.1,"El avance temporal utiliza el cierre normal de la jornada")
	lab.ejecutar("velocidad",1)
	lab.registrar("Acción nueva",g.reset_view)
	panel.refrescar()
	t.check("Acción nueva" in panel.registro,"Las herramientas registradas se añaden al panel")
	lab.extensiones.erase("Acción nueva")
	lab.acceso.activo = false
	panel.actualizar()
	lab.ejecutar("saldo",900000)
	t.check(not panel.panel.visible and not panel.atajo.visible and g.coins!=900000 and lab.aforo_extra==0,"La revocación cierra el panel y bloquea los cambios")
	lab.acceso = real
	g.reset_demo()
