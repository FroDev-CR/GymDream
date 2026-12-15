"""Efectos originales de GymDream. Python 3, sin dependencias. CC0 1.0."""
from math import exp, pi, sin, sqrt, tanh
from pathlib import Path
from random import Random
from shutil import copyfile
from struct import pack
import wave

ROOT = Path(__file__).resolve().parents[1]
ORIGINALES = ROOT / "assets/_packs/sonidos_club"
SALIDA = ROOT / "game/assets/audio/club"
SR = 24000
ORIGINALES.mkdir(parents=True, exist_ok=True)
SALIDA.mkdir(parents=True, exist_ok=True)


def efecto(nombre, *capas):
    # Cada capa: inicio, frecuencia, duración, amplitud, barrido (Hz),
    # ataque y ancho de ruido filtrado en Hz. Las colas terminan en cero.
    rnd = Random(nombre)
    buf = [0.0] * int(SR * (max(c[0]+c[2] for c in capas)+0.004))
    for inicio, hz, duracion, volumen, *extras in capas:
        barrido, ataque, ruido = (extras + [0, .002, 0][len(extras):])
        lento = rapido = 0.0
        a, b = (1-exp(-2*pi*hz/SR), 1-exp(-2*pi*(hz+ruido)/SR))
        for j in range(int(duracion*SR)):
            t = j/SR
            if ruido:
                n = rnd.uniform(-1, 1)
                lento += a*(n-lento)
                rapido += b*(n-rapido)
                v = 2*(rapido-lento)
            else:
                v = sin(2*pi*(hz*t+barrido*.038*(1-exp(-t/.038))))
            amp = min(1,t/ataque)*exp(-5*max(t-ataque,0)/(duracion-ataque))
            buf[int(inicio*SR)+j] += volumen*amp*v*min(1,(duracion-t)*300)
    # Limitar los transitorios sin perder cuerpo en altavoces pequeños.
    buf = [tanh(x) for x in buf]
    ganancia = min(.86/max(map(abs,buf)), .153/sqrt(sum(x*x for x in buf)/len(buf)))
    ruta = ORIGINALES / (nombre+".wav")
    with wave.open(str(ruta),"wb") as wav:
        wav.setparams((1,2,SR,0,"NONE","not compressed"))
        wav.writeframes(b"".join(pack("<h",round(x*ganancia*32767)) for x in buf))
    copyfile(ruta, SALIDA / ruta.name)


def golpe(t, f, v=1.0):
    return [(t,f,.24,v,f*.49), (t,f*2.04,.13,v*.38,f*.23),
            (t,300,.079,v*.42,0,.001,2700)]


def nota(t, f, v=1.0, largo=.27):
    return [(t,f,largo,v,0,.005), (t,f*2.012,largo*.51,v*.18),
            (t,f*3.09,largo*.29,v*.09)]


# Madera, metal, goma y cristal tienen respuestas distintas al apoyar el peso.
efecto("equipo", *golpe(0,103), *golpe(.063,159,.63), *nota(.073,790,.19), (.075,1260,.29,.12))
efecto("pesas", *golpe(0,121), *nota(.018,530,.31,.3), *nota(.076,801,.24,.29), (.077,1881,.18,.09))
efecto("goma", *golpe(0,167), (.014,242,.088,.29,-135))
efecto("madera", *golpe(0,220), *golpe(.044,303,.36))
efecto("cristal", *golpe(0,196), *nota(.03,988,.38,.37), *nota(.07,1479.98,.16,.33))
efecto("giro", (0,450,.111,.64,0,.035,1850), *golpe(.049,368,.39))
efecto("tomar", (0,525,.127,.67,-295), *nota(.015,785,.23,.095))
efecto("guardar", *golpe(0,318,.68), *golpe(.066,182), (.012,500,.135,.36,0,.04,1350))
efecto("reparar", *golpe(0,320,.7), *golpe(.084,362,.58), *nota(.151,659,.44), *nota(.202,988,.32))
efecto("bloqueado", (0,213,.105,.8,19), (.084,159,.153,.75,16), (.084,318,.115,.21))
# Brocha, muestrario y confirmación de estilo. Acordes en mi mayor.
efecto("muestra", *nota(0,659,.58,.129), (0,1190,.1,.38,0,.012,2400))
efecto("pintar", (0,570,.22,.83,0,.056,3700), (.044,240,.135,.4,0,.033,920), *nota(.065,830.6,.107,.14))
efecto("acabado", (0,650,.236,.57,0,.047,3000), *nota(.03,659,.42), *nota(.098,988,.39), *nota(.134,1318,.16))
efecto("comprar", *nota(0,659,.61), *nota(.071,830.6,.5), *nota(.136,1244.5,.38,.39), (.04,680,.13,.35,0,.034,3410))
efecto("subir", *nota(0,370,.54), *nota(.066,554,.55), (0,220,.188,.29,0,.064,1700))
efecto("bajar", *nota(0,554,.5), *nota(.066,370,.54), (0,240,.188,.29,0,.064,1700))
efecto("pagina", (0,380,.173,.7,0,.038,1450), (.035,1000,.153,.36,0,.049,2050), *golpe(.097,286,.18))
efecto("entrada", *nota(0,784,.4,.27), *nota(.092,988,.28,.36))
efecto("bebida", *golpe(0,257,.5), (.061,230,.31,.48,0,.023,5200), (.11,482,.09,.2,-250), (.166,654,.101,.19,-313))
efecto("snack", (0,1470,.184,.46,0,.025,4500), (.04,1190,.136,.43,0,.016,4150), *golpe(.113,175,.69))
