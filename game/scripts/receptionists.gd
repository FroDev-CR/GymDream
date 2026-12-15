extends RefCounted

# Equipo de recepción: tres perfiles, de barato a excelente. speed acorta el
# registro en el mostrador, charm mejora el ánimo al llegar y sales suma
# socios. El sueldo es por día. `aspecto` es su cuerpo
# en la escena y en su retrato; la camiseta es el uniforme del club.

const DIAS_MES = 28
const EQUIPO = {
	"vale":{"nombre":"Vale","lema":"Le pone ganas, pero recién empieza.","speed":35,"charm":42,"sales":30,"sueldo":8,"aspecto":{"model":"hoodie","piel":"dda982","hair_color":Color("a8743f"),"shoe_color":Color("f2efe6")}},
	"iris":{"nombre":"Iris","lema":"Cumple bien y con buena onda.","speed":64,"charm":66,"sales":58,"sueldo":20,"aspecto":{"model":"woman-a","piel":"bc8767","hair_color":Color("4a3426"),"shoe_color":Color("f2efe6")}},
	"nico":{"nombre":"Nico","lema":"El mejor: rápido, encantador y vende solo.","speed":90,"charm":86,"sales":92,"sueldo":45,"aspecto":{"model":"casual","piel":"8f5f43","hair_color":Color("1f1b1a"),"shoe_color":Color("3a3d44")}}
}

static func sueldo_mensual(id: String) -> int:
	return int(EQUIPO.get(id,{}).get("sueldo",0))*DIAS_MES
