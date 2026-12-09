"""Genera escenas/nivel4.tscn, el circuito «La parrilla».

    python3 herramientas/nivel4.py

Tema de cocina caliente: placas que se calientan por ciclos y te disparan hacia
arriba, llamaradas que salen del suelo, cañones de albóndigas, cintas rápidas y
muchos chiles. Sube de 0 a 17 m.
"""
from nivel_base import Nivel

n = Nivel("Nivel4", "nivel4", "Nivel 4 · La parrilla")

# =====================================================================
#  Tramo 1 · Salida y las primeras placas (x 0–40, suelo 0)
# =====================================================================
n.plat(6, 0, 14, 12, top=0, grosor=1.5, color="ladrillo", nom="Salida")
n.franja(2, 0, 2, 12, 0, "mostaza")
n.nacho(9.5, 0, -3.2)
n.nacho(9.5, 0, 3.2)
# Fila de placas calientes: hay que cruzar cuando están frías
for i, x in enumerate((16, 21, 26, 31)):
    n.placa(x, 0, 0, tamano=(4.4, 0.5, 6), periodo=4.0, fase=i * 1.0)
    n.nacho(x, 0, 2.0 if i % 2 == 0 else -2.0)
n.plat(37, 0, 6, 8, top=0, grosor=1.5, color="carbon")
n.checkpoint(37, 0, -3.2, nom="Checkpoint1")

# =====================================================================
#  Tramo 2 · El pasillo de llamaradas (x 42–74, suelo 0)
# =====================================================================
n.plat(58, 0, 32, 8, top=0, grosor=1.5, color="gris")
for i, (x, z) in enumerate(((46, -1.5), (50, 1.5), (54, -1.5), (58, 1.5), (62, -1.5), (66, 1.5), (70, -1.5))):
    n.llamarada(x, 0, z, periodo=3.6, duracion=1.2, fase=i * 0.5, altura=4.0)
n.villano(58, 0, 0, "PATRULLA", eje=(1, 0, 0), distancia=12.0, speed=2.6)
n.nacho(44, 0, 2.5)
n.nacho(52, 0, -2.8)
n.nacho(60, 0, 2.8)
n.nacho(68, 0, -2.8)
n.nacho(73, 0, 2.5)

# =====================================================================
#  Tramo 3 · Cintas rápidas con albóndigas (x 78–112, suelo 0)
# =====================================================================
n.cinta(84, 0, 0, largo=10, ancho=5, velocidad=5.0)
n.cinta(96, 0, 0, largo=10, ancho=5, velocidad=-5.5)
n.cinta(108, 0, 0, largo=10, ancho=5, velocidad=5.0)
n.lanzador(90, 0, 6.5, tipo="ALBONDIGA", giro=0, intervalo=2.6)
n.lanzador(102, 0, -6.5, tipo="ALBONDIGA", giro=180, intervalo=2.6, fase=1.3)
n.nacho(81, 0, 1.6)
n.nacho(87, 0, -1.6)
n.nacho(93, 0, 1.6)
n.nacho(99, 0, -1.6)
n.nacho(105, 0, 1.6)
n.nacho(111, 0, -1.6)
n.plat(117, 0, 6, 8, top=0, grosor=1.5, color="carbon")
n.checkpoint(117, 0, 3.2, nom="Checkpoint2")

# =====================================================================
#  Tramo 4 · La sartén: arena redonda con chiles y placas (x 122–150, suelo 0)
# =====================================================================
n.plat(136, 0, 28, 18, top=0, grosor=1.5, color="ladrillo")
for (x, z, f) in ((128, 4.5, 0.0), (128, -4.5, 1.3), (136, 0, 2.6), (144, 4.5, 0.7), (144, -4.5, 2.0)):
    n.placa(x, 0, z, tamano=(4.5, 0.5, 4.5), periodo=5.2, fase=f, impulso=16.0)
n.villano(130, 0, 0, "PERSEGUIDOR", eje=(1, 0, 0), distancia=4.0, speed=2.6, rango_persecucion=10.0)
n.villano(142, 0, 0, "PERSEGUIDOR", eje=(1, 0, 0), distancia=4.0, speed=2.6, sentido=-1, rango_persecucion=10.0)
n.villano(136, 0, 6.5, "PATRULLA", eje=(1, 0, 0), distancia=8.0, speed=2.8)
n.villano(136, 0, -6.5, "PATRULLA", eje=(1, 0, 0), distancia=8.0, speed=2.8, sentido=-1)
n.corona(136, 0, 0)
n.nacho(124, 0, 7.5)
n.nacho(124, 0, -7.5)
n.nacho(148, 0, 7.5)
n.nacho(148, 0, -7.5)
# Corona en lo alto: la placa central lanza hacia arriba a 16 m/s, justo para esta repisa
n.plat(136, -11.5, 3.5, 3.5, top=7.5, color="mostaza")
n.corona(136, 7.5, -11.5)

# =====================================================================
#  Tramo 5 · El trampolín y la subida de llamaradas (x 154–186, de 0 a 8)
# =====================================================================
n.plat(155, 0, 5, 5, top=0, color="carbon")
n.trampolin(155, 0, 0, impulso=15.0, color="ladrillo")
B = 5.0
n.plat(165, 0, 8, 8, top=B, grosor=1.5, color="gris")
n.checkpoint(165, B, -3.2, nom="Checkpoint3")
n.nacho(160, 3.5, 0)
n.nacho(166, B, 2.6)
escalones = ((172, 2, 6.0), (177, -2, 7.0), (182, 2, 8.0))
for i, (x, z, top) in enumerate(escalones):
    n.plat(x, z, 4.4, 4.4, top=top, color=("mostaza", "ladrillo", "gris")[i])
    n.llamarada(x, top, z, periodo=3.2, duracion=1.0, fase=i * 1.1, altura=3.5)
    n.nacho(x, top, z + (1.5 if z < 0 else -1.5))
C = 8.0

# =====================================================================
#  Tramo 6 · El puente de albóndigas (x 188–214, suelo 8)
# =====================================================================
n.plat(201, 0, 26, 4.6, top=C, grosor=1.0, color="gris")
n.lanzador(192, C, 7.5, tipo="ALBONDIGA", giro=0, intervalo=2.2, fase=0.0, fuerza=13.0)
n.lanzador(199, C, -7.5, tipo="ALBONDIGA", giro=180, intervalo=2.2, fase=0.8, fuerza=13.0)
n.lanzador(206, C, 7.5, tipo="ALBONDIGA", giro=0, intervalo=2.2, fase=1.5, fuerza=13.0)
n.martillo(201, C, 0, amplitud=68, periodo=2.4, fase=0)
n.nacho(195, C, 1.2)
n.nacho(201, C, -1.2)
n.nacho(208, C, 1.2)
n.nacho(213, C, -1.2)
n.plat(217, 0, 6, 8, top=C, grosor=1.5, color="carbon")
n.checkpoint(217, C, 3.2, nom="Checkpoint4")

# =====================================================================
#  Tramo 7 · Placas al cielo (x 222–248, de 8 a 17)
# =====================================================================
# Placas en escalera: cada una te dispara a la siguiente (impulso 15 ≈ 6 m de subida)
subida = ((224, 0, 8.0, 0.0), (230, 3, 10.5, 1.3), (236, -3, 13.0, 2.6), (242, 3, 15.5, 3.9))
for i, (x, z, top, f) in enumerate(subida):
    n.plat(x, z, 4.4, 4.4, top=top - 0.5 + n.REALCE if i else top, grosor=1.0, color="carbon")
    n.placa(x, top, z, tamano=(4.0, 0.5, 4.0), periodo=5.2, fase=f, impulso=15.0)
    n.nacho(x, top, z + (1.4 if i % 2 == 0 else -1.4))
n.villano(233, 12.0, 0, "VOLADOR", eje=(1, 0, 0), distancia=5.0, speed=2.0, amplitud_vuelo=1.0, altura_vuelo=2.4)

# =====================================================================
#  Tramo 8 · Meta (x 250–262, suelo 17)
# =====================================================================
M = 17.0
n.plat(256, 0, 12, 12, top=M, grosor=1.5, color="ladrillo", nom="Llegada")
n.franja(259.5, 0, 2, 12, M, "mostaza")
n.meta(259.5, M, 0)
n.nacho(253, M, -3.2)
n.nacho(253, M, 3.2)

# =====================================================================
#  Jugador y entorno (tema parrilla: baba de salsa, cielo atardecer)
# =====================================================================
n.jugador(4.5, 0)
n.entorno(tema=3, desde_x=-40, hasta_x=300,
          color_baba_a=(1.0, 0.55, 0.2), color_baba_b=(0.85, 0.22, 0.08),
          cielo_arriba=(0.95, 0.55, 0.35), cielo_horizonte=(1.0, 0.85, 0.6),
          suelo_abajo=(0.75, 0.3, 0.2), suelo_horizonte=(1.0, 0.7, 0.45),
          color_niebla=(1.0, 0.8, 0.6))

n.escribir("escenas/nivel4.tscn")
