"""Genera escenas/nivel2.tscn, el circuito «La fiesta de postres».

    python3 herramientas/nivel2.py

Más corto en recorrido plano que el nivel 1 pero con más mecanismos: trampolines,
cintas transportadoras, bumpers, el muro de puertas, discos giratorios,
ventiladores, el rodillo de donas y el pasillo del caos. Sube de 0 a 21 m.
"""
from nivel_base import Nivel

n = Nivel("Nivel2", "nivel2", "Nivel 2 · La fiesta de postres")

# =====================================================================
#  Tramo 1 · Salida y trampolín (x 0–32, de 0 a 5)
# =====================================================================
n.plat(6, 0, 14, 12, top=0, grosor=1.5, color="crema", nom="Salida")
n.franja(2, 0, 2, 12, 0, "fresa")
n.nacho(9.5, 0, -3.2)
n.nacho(9.5, 0, 3.2)
n.plat(17, 0, 5, 5, top=0, color="fresa")
n.trampolin(17, 0, 0, impulso=15.5, color="uva")
n.nacho(21, 3.5, 0)           # en el arco del salto
A = 5.0
n.plat(28, 0, 8, 8, top=A, grosor=1.5, color="cielo")
n.checkpoint(29, A, 3.2, nom="Checkpoint1")
n.nacho(27, A, -2.5)

# =====================================================================
#  Tramo 2 · Cintas transportadoras (x 34–64, suelo 5)
# =====================================================================
n.cinta(39, A, 0, largo=8, ancho=5, velocidad=3.5)            # a favor
n.cinta(49, A, 0, largo=8, ancho=5, velocidad=-4.0)           # en contra: hay que correr
n.villano(49, A, 0, "PATRULLA", eje=(0, 0, 1), distancia=1.6, speed=2.0)
n.cinta(59, A, 0, largo=8, ancho=5, velocidad=3.5)
n.nacho(36.5, A, 1.5)
n.nacho(41.5, A, -1.5)
n.nacho(46.5, A, 0)
n.nacho(52.5, A, 1.6)
n.nacho(57, A, -1.5)
n.nacho(62, A, 1.5)

# =====================================================================
#  Tramo 3 · Campo de bumpers (x 66–92, suelo 5)
# =====================================================================
n.plat(79, 0, 26, 16, top=A, grosor=1.5, color="uva")
for (x, z) in ((70, 3), (70, -3), (75, 0), (79, 4.5), (79, -4.5), (83, 0), (88, 3), (88, -3)):
    n.bumper(x, A, z, radio=1.0, fuerza=14.0, color="fresa" if (x + z) % 2 else "amarillo")
n.corona(79, A, 0)
n.nacho(68, A, 6.5)
n.nacho(68, A, -6.5)
n.nacho(79, A, 7.0)
n.nacho(79, A, -7.0)
n.nacho(90.5, A, 6.0)
n.nacho(90.5, A, -6.0)
n.checkpoint(90.5, A, 0, nom="Checkpoint2")

# =====================================================================
#  Tramo 4 · El muro de puertas (x 94–106, suelo 5)
# =====================================================================
n.plat(100, 0, 12, 16, top=A, grosor=1.5, color="menta")
n.puertas(100, A, 0, puertas=5, falsas=2, ancho_puerta=2.2, alto=4.8)
n.nacho(104, A, -3.3)
n.nacho(104, A, 3.3)

# =====================================================================
#  Tramo 5 · Discos giratorios con limones (x 108–142, suelo 5)
# =====================================================================
n.disco(113, A, 0, radio=3.0, velocidad=50.0, color_a="fresa", color_b="crema")
n.disco(121, A, 0, radio=3.0, velocidad=-65.0, color_a="uva", color_b="crema")
n.disco(129, A, 0, radio=3.0, velocidad=80.0, color_a="menta", color_b="crema")
n.villano(117, A, 0, "VOLADOR", eje=(0, 0, 1), distancia=2.4, speed=2.2, amplitud_vuelo=0.7)
n.villano(125, A, 0, "VOLADOR", eje=(0, 0, 1), distancia=2.4, speed=2.6, sentido=-1, amplitud_vuelo=0.7)
n.nacho(113, A, 0)
n.nacho(121, A, 0)
n.nacho(129, A, 0)
n.plat(137, 0, 6, 8, top=A, grosor=1.5, color="cielo")
n.checkpoint(137, A, -3.0, nom="Checkpoint3")
n.nacho(138, A, 2.5)

# =====================================================================
#  Tramo 6 · Ventiladores (x 142–164, de 5 a 11)
# =====================================================================
n.plat(145, 0, 5, 5, top=A, color="chocolate")
n.ventilador(145, A, 0, altura=9.0, velocidad=7.5)
B = 11.0
n.plat(153, 0, 8, 8, top=B, grosor=1.5, color="fresa")
n.nacho(149, A + 6.0, 0)      # flotando en la corriente
n.nacho(153, B, 2.5)
n.nacho(153, B, -2.5)
# Desvío de la corona: segundo ventilador hasta una isla alta
n.plat(157, 6.5, 4, 4, top=B, color="chocolate")
n.ventilador(157, B, 6.5, altura=7.0, velocidad=7.0, radio=1.5)
n.plat(161, 10, 3.5, 3.5, top=B + 5.0, color="amarillo")
n.corona(161, B + 5.0, 10)
n.plat(160, 0, 6, 8, top=B, grosor=1.5, color="menta")
n.checkpoint(160, B, -3.0, nom="Checkpoint4")

# =====================================================================
#  Tramo 7 · El rodillo de donas (x 166–204, suelo 11)
# =====================================================================
n.plat(185, 0, 38, 12, top=B, grosor=1.5, color="crema")
n.rodillo(168, B, 0, largo=28.0, velocidad=6.5, intervalo=1.7, radio=1.1, carriles=(-2.2, 0.0, 2.2))
for x in (172, 178, 184, 190):
    n.nacho(x, B, 4.6 if x % 12 else -4.6)
n.nacho(195, B, 5.2)
n.nacho(195, B, -5.2)
n.checkpoint(202.5, B, 0, nom="Checkpoint5")

# =====================================================================
#  Tramo 8 · El pasillo del caos: chiles, martillo y pinchos (x 206–232, suelo 11)
# =====================================================================
n.plat(219, 0, 26, 10, top=B, grosor=1.5, color="uva")
n.villano(213, B, 3, "PERSEGUIDOR", eje=(1, 0, 0), distancia=3.5, speed=2.4, rango_persecucion=9.0)
n.villano(225, B, -3, "PERSEGUIDOR", eje=(1, 0, 0), distancia=3.5, speed=2.4, sentido=-1, rango_persecucion=9.0)
n.martillo(219, B, 0, amplitud=72, periodo=2.2, fase=0)
n.pinchos(211, B, -2.5, columnas=3, filas=3)
n.pinchos(227, B, 2.5, columnas=3, filas=3)
n.nacho(209, B, 3.5)
n.nacho(219, B, 4.0)
n.nacho(219, B, -4.0)
n.nacho(229.5, B, -3.5)

# =====================================================================
#  Tramo 9 · La torre de trampolines (x 234–256, de 11 a 21)
# =====================================================================
n.plat(236, 0, 5, 5, top=B, color="fresa")
n.trampolin(236, B, 0, impulso=15.5, color="menta")
C = 16.0
n.plat(246, 0, 6, 6, top=C, grosor=1.2, color="cielo")
n.trampolin(247.5, C, 0, impulso=15.5, color="uva")
n.nacho(241, B + 3.5, 0)
n.nacho(246, C, -2.2)
# Isla de la corona: salto largo desde la plataforma de 16 m (doble salto)
n.plat(250, -7.5, 3.5, 3.5, top=C, color="amarillo")
n.corona(250, C, -7.5)
D = 21.0
n.plat(256, 0, 6, 6, top=D, grosor=1.2, color="fresa")
n.nacho(252, C + 3.5, 0)
n.nacho(256, D, 2.2)

# =====================================================================
#  Tramo 10 · Meta (x 260–272, suelo 21)
# =====================================================================
n.plat(266, 0, 12, 12, top=D, grosor=1.5, color="crema", nom="Llegada")
n.franja(269.5, 0, 2, 12, D, "fresa")
n.meta(269.5, D, 0)
n.nacho(263, D, -3.2)
n.nacho(263, D, 3.2)

# =====================================================================
#  Jugador y entorno (tema postres: baba de mora, cielo lavanda)
# =====================================================================
n.jugador(4.5, 0)
n.entorno(tema=1, desde_x=-40, hasta_x=310,
          color_baba_a=(0.78, 0.62, 1.0), color_baba_b=(0.52, 0.32, 0.86),
          cielo_arriba=(0.42, 0.6, 0.98), cielo_horizonte=(0.9, 0.92, 1.0),
          suelo_abajo=(0.6, 0.45, 0.85), suelo_horizonte=(0.86, 0.8, 0.96),
          color_niebla=(0.88, 0.84, 0.96))

n.escribir("escenas/nivel2.tscn")
