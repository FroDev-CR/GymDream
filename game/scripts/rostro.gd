extends RefCounted

# El rostro de cada persona: ojos, cejas, boca, rubor y barba dibujados en
# vectores y apoyados sobre la piel (que se ve por lo transparente). La cara
# del modelo trae coordenadas de frente en un lienzo de 440 × 560
# (tools/suavizar_persona.gd): el centro es x=220, la frente arriba, los ojos
# cerca de y=186, la boca en 320 y el mentón en 400.

const LIENZO = Vector2i(440,560)
const IRIS = ["5d3f28","3b281d","7a5a34","5f7350","54778c"]
const LABIOS_MUJER = ["b4504c","a9433f","c0605e"]
const LABIOS_HOMBRE = "9c4a3d"
const BARBAS = ["","","sombra","corta"]
static var hechos := {}
static var peatones := {}

# Rasgos de alguien: siempre los mismos para la misma semilla.
static func rasgos(semilla: int, mujer: bool, pelo: Color, piel: Color) -> Dictionary:
	var h = absi(semilla)
	# Los ojos claros quedan para pieles claras.
	var tonos = IRIS.size() if piel.get_luminance()>0.55 else 3
	return {"mujer":mujer,"pelo":pelo.to_html(false),"iris":IRIS[h%tonos],"labios":LABIOS_MUJER[(h/7)%3] if mujer else LABIOS_HOMBRE,"barba":"" if mujer else BARBAS[(h/11)%BARBAS.size()]}

static func textura(r: Dictionary, exterior := false) -> Texture2D:
	# Street walkers never enter the gym. Limit both raster cost and long-session memory.
	var cache = peatones if exterior else hechos
	var clave = str(r)
	if cache.has(clave): return cache[clave]
	var imagen = Image.new()
	if imagen.load_svg_from_string(svg(r),0.25 if exterior else 1.0)!=OK:
		push_error("No se pudo dibujar el rostro.")
		return null
	imagen.fix_alpha_edges()
	imagen.generate_mipmaps()
	if exterior and cache.size()>=24: cache.erase(cache.keys()[0])
	cache[clave] = ImageTexture.create_from_image(imagen)
	return cache[clave]

static func svg(r: Dictionary) -> String:
	var lado = _ojo(r)+_ceja(r)+_mejilla(r)
	return """<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 440 560"><defs>
<radialGradient id="cuenca"><stop offset="0" stop-color="#4a2418" stop-opacity="0.30"/><stop offset="1" stop-color="#4a2418" stop-opacity="0"/></radialGradient>
<radialGradient id="rubor"><stop offset="0" stop-color="#d4574a" stop-opacity="0.24"/><stop offset="1" stop-color="#d4574a" stop-opacity="0"/></radialGradient>
<linearGradient id="vello" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#%s" stop-opacity="0"/><stop offset="0.4" stop-color="#%s" stop-opacity="%s"/><stop offset="0.8" stop-color="#%s" stop-opacity="%s"/><stop offset="1" stop-color="#%s" stop-opacity="0"/></linearGradient>
</defs>%s<g transform="translate(220 0)">%s</g><g transform="translate(220 0) scale(-1 1)">%s</g>%s</svg>""" % [LIENZO.x,LIENZO.y,r.pelo,r.pelo,_fuerza(r),r.pelo,_fuerza(r),r.pelo,_barba(r),lado,lado,_boca(r)]

static func _fuerza(r: Dictionary) -> String:
	return "0.66" if r.barba=="corta" else "0.22"

# Medio rostro, con x desde el centro hacia afuera.
static func _ojo(r: Dictionary) -> String:
	var alto = 25.0 if r.mujer else 20.0
	var sube = 186.0-alto
	var baja = 186.0+alto*0.62
	var forma = "M44 190 C52 %f 94 %f 112 183 C100 %f 60 %f 44 190 Z" % [sube-3,sube-5,baja+3,baja+5]
	var texto = "<ellipse cx='78' cy='180' rx='58' ry='38' fill='url(#cuenca)'/>"
	texto += "<path d='%s' fill='#f7f1e6'/>" % forma
	texto += "<circle cx='77' cy='184' r='15' fill='#%s'/><circle cx='77' cy='184' r='7.5' fill='#1a1210'/><circle cx='82' cy='178' r='4' fill='#ffffff'/>" % r.iris
	texto += "<path d='M42 191 C52 %f 94 %f 114 182' fill='none' stroke='#2c1913' stroke-width='%f' stroke-linecap='round'/>" % [sube-3,sube-5,8.5 if r.mujer else 6.0]
	if r.mujer: texto += "<path d='M110 183 L123 172 M104 177 L114 165' stroke='#2c1913' stroke-width='4.5' stroke-linecap='round'/>"
	texto += "<path d='M50 195 C62 %f 98 %f 111 185' fill='none' stroke='#5a3022' stroke-opacity='0.45' stroke-width='2.5'/>" % [baja+5,baja+3]
	return texto+"<path d='M48 %f C64 %f 96 %f 114 %f' fill='none' stroke='#5a3022' stroke-opacity='0.35' stroke-width='3'/>" % [sube-2,sube-14,sube-14,sube+6]

static func _ceja(r: Dictionary) -> String:
	if r.mujer: return "<path d='M38 143 C62 124 94 118 124 138 C96 127 64 133 40 151 Z' fill='#%s' stroke='#%s' stroke-width='2'/>" % [r.pelo,r.pelo]
	return "<path d='M34 140 C60 126 96 122 128 142 C98 135 62 140 36 156 Z' fill='#%s' stroke='#%s' stroke-width='3'/>" % [r.pelo,r.pelo]

static func _mejilla(r: Dictionary) -> String:
	return "<ellipse cx='98' cy='258' rx='46' ry='34' fill='url(#rubor)'/><ellipse cx='10' cy='%d' rx='5.5' ry='3' fill='#4a2418' fill-opacity='0.4'/>" % (271 if r.mujer else 263)

static func _boca(r: Dictionary) -> String:
	var fuerza = 0.8 if r.mujer else 0.4
	var grueso = 1.0 if r.mujer else 0.7
	var arriba = "M172 314 C190 %f 208 %f 220 %f C232 %f 250 %f 268 314 C250 321 190 321 172 314 Z" % [314-10*grueso,314-16*grueso,314-9*grueso,314-16*grueso,314-10*grueso]
	var abajo = "M176 316 C196 322 244 322 264 316 C250 %f 190 %f 176 316 Z" % [320+22*grueso,320+22*grueso]
	var texto = "<path d='%s' fill='#%s' fill-opacity='%f'/><path d='%s' fill='#%s' fill-opacity='%f'/>" % [arriba,r.labios,fuerza,abajo,r.labios,fuerza*0.8]
	texto += "<path d='M166 310 C186 322 254 322 274 310' fill='none' stroke='#4a1f18' stroke-opacity='0.75' stroke-width='4' stroke-linecap='round'/>"
	return texto+"<path d='M198 346 C210 351 230 351 242 346' fill='none' stroke='#5a3022' stroke-opacity='0.28' stroke-width='5' stroke-linecap='round'/>"

static func _barba(r: Dictionary) -> String:
	if str(r.barba).is_empty(): return ""
	return "<path d='M40 190 C52 250 70 292 130 292 C170 270 270 270 310 292 C370 292 388 250 400 190 L420 430 L20 430 Z' fill='url(#vello)'/>"
