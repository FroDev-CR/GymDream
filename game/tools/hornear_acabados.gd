extends SceneTree

# Herramienta de autoría. Se corre una sola vez en el editor, nunca en la partida.
# Los mapas en gris se tiñen con los colores de cada artículo del catálogo.
const RUTA = "res://assets/acabados/"
var veta := FastNoiseLite.new()
var grano := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(RUTA))
	rng.seed = 4512
	veta.seed = 925
	veta.frequency = 0.008
	veta.fractal_octaves = 5
	grano.seed = 683
	grano.frequency = 0.09
	grano.fractal_octaves = 4
	piedra(true)
	piedra(false)
	superficies()
	quit()

func guardar(nombre: String, imagen: Image):
	if imagen.save_png(RUTA+nombre+".png") != OK:
		push_error("No se pudo guardar "+nombre)
		quit(1)

# Cada losa tiene otro corte, con vetas interrumpidas en las juntas y cantos biselados.
func piedra(marmol: bool):
	var lado := 192 if marmol else 128
	var imagen := Image.create(4*lado,4*lado,false,Image.FORMAT_L8)
	for fila in 4:
		for col in 4:
			var corte := Vector2(rng.randf_range(-2000,2000),rng.randf_range(-2000,2000))
			var tono := rng.randf_range(0.89,0.95)
			var pendiente := rng.randf_range(-0.55,0.55)
			for y in lado:
				for x in lado:
					var u := corte.x+x
					var v := corte.y+y+pendiente*x
					var nube := veta.get_noise_2d(u,v)
					var poro := grano.get_noise_2d(u,v)
					var valor := tono+0.043*nube+0.026*poro
					if marmol:
						var falla := absf(veta.get_noise_2d(u*0.62,v+52*nube+4*poro))
						var veta_fina := 1.0-smoothstep(0.0,0.037,falla)
						var vena := 1.0-smoothstep(0.0,0.17,falla)
						valor -= (0.098*veta_fina+0.043*vena)*clampf(0.56+nube+poro,0,1)
					else:
						# Laminación de la piedra y pequeños granos de árido.
						valor += 0.074*veta.get_noise_2d(u*0.8,v*5.0+8*nube)
						if absf(poro)>0.53: valor += 0.14*poro
					if x==0 or y==0: valor = 0.63+0.045*poro
					elif x==1 or y==1: valor += 0.065
					elif x==lado-1 or y==lado-1: valor -= 0.075
					imagen.set_pixel(col*lado+x,fila*lado+y,Color(valor,valor,valor))
	guardar("marmol" if marmol else "laja",imagen)

func superficies():
	var base := grano.get_seamless_image(256,256)
	var estuco := Image.create(256,256,false,Image.FORMAT_L8)
	var hilo := Image.create(128,128,false,Image.FORMAT_L8)
	var cinta := Image.create(128,256,false,Image.FORMAT_L8)
	var fresno := Image.create(256,256,false,Image.FORMAT_L8)
	var metal := Image.create(256,256,false,Image.FORMAT_L8)
	var musgo := Image.create(256,256,false,Image.FORMAT_L8)
	for y in 256:
		for x in 256:
			var ruido := base.get_pixel(x,y).r-0.5
			var punto := rng.randf_range(-1,1)
			var fino := 0.946+0.069*ruido+0.04*punto
			estuco.set_pixel(x,y,Color(fino,fino,fino))
			var v := 0.934+0.09*ruido+0.046*punto
			v += 0.029*(base.get_pixel(x/8,y).r-0.5)
			metal.set_pixel(x,y,Color(v,v,v))
			var hoja := 0.77+0.33*ruido+0.093*punto
			musgo.set_pixel(x,y,Color(hoja,hoja,hoja))
			# Estirar la fibra en sentido longitudinal. El mapa cierra en ambos ejes.
			var fibra := base.get_pixel(x,y/8).r-0.5
			var ancho := base.get_pixel(x,(y+128)%256).r-0.5
			var cambio := 0.9+0.15*fibra+0.044*ancho+0.027*punto
			cambio += 0.041*sin(TAU*(x/8.0+fibra*1.4+ruido*0.22))
			fresno.set_pixel(x,y,Color(cambio,cambio,cambio))
			if x>=128: continue
			var goma := 0.32+0.051*ruido+0.037*punto
			if y%8<2: goma -= 0.07
			if y%64==0: goma += 0.09
			if x in [5,6,121,122]: goma += 0.20
			cinta.set_pixel(x,y,Color(goma,goma,goma))
			if y>=128: continue
			var trama := 0.9+0.055*punto+0.04*ruido+0.042*cos(TAU*(x+y)/4)
			if (x-y)%5==0: trama -= 0.036
			hilo.set_pixel(x,y,Color(trama,trama,trama))
	guardar("estuco",estuco)
	guardar("sarga",hilo)
	guardar("banda",cinta)
	guardar("fresno",fresno)
	guardar("satinado",metal)
	guardar("prado",musgo)
