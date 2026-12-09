"""Genera escenas/nivel5.tscn, el circuito «La gran final».

    python3 herramientas/nivel5.py

De noche, con fuegos artificiales. Mezcla de todo lo visto: barras y martillos,
hielo e intermitentes, placas y llamaradas, discos, cintas, bumpers, puertas,
trampolines y ventiladores, con los tres villanos. Es el más largo (unos 300 m)
y sube de 0 a 25 m. Al final, la corona dorada gigante y la meta.
"""
from nivel_base import Nivel

n = Nivel("Nivel5", "nivel5", "Nivel 5 · La gran final")

# =====================================================================
#  Tramo 1 · Salida: barras y bumpers (x 0–40, suelo 0)
# =====================================================================
n.plat(6, 0, 14, 12, top=0, grosor=1.5, color="violeta", nom="Salida")
n.franja(2, 0, 2, 12, 0, "oro")
n.nacho(9.5, 0, -3.2)
n.nacho(9.5, 0, 3.2)
n.plat(25, 0, 24, 12, top=0, grosor=1.5, color="azul_noche")
n.barra(19, 0, 0, longitud=10.0, velocidad=95.0)
n.barra(31, 0, 0, longitud=10.0, velocidad=-120.0)
for (x, z) in ((25, 4.5), (25, -4.5)):
    n.bumper(x, 0, z, radio=0.9, fuerza=13.0, color="fresa")
n.nacho(16, 0, 4.5)
n.nacho(25, 0, 0)
n.nacho(34, 0, -4.5)
n.plat(40, 0, 6, 8, top=0, grosor=1.5, color="violeta")
n.checkpoint(40, 0, -3.2, nom="Checkpoint1")

# =====================================================================
#  Tramo 2 · Hielo e intermitentes (x 45–82, de 0 a 3)
# =====================================================================
n.plat(53, 0, 14, 7, top=0, grosor=1.2, hielo=True)
n.villano(53, 0, 0, "PATRULLA", eje=(0, 0, 1), distancia=2.2, speed=2.4)
n.nacho(48, 0, 2.0)
n.nacho(58, 0, -2.0)
# Puente intermitente. Las plataformas se encienden en orden hacia la meta, cada
# una 0,8 s después de la anterior (fase decreciente): desde una se espera a que
# aparezca la siguiente y se salta, con 2,1 s de margen antes de que la propia se
# apague. Sólidas 2,9 s y fuera 1,3 s. (Antes se apagaban en orden inverso, con
# 0,6 s entre ellas, y había que cruzar a saltos seguidos nada más salir del hielo.)
PERIODO, LAG = 4.2, 0.8
for i, x in enumerate((63, 67, 71, 75, 79)):
    z = 1.0 if i % 2 == 0 else -1.0
    top = 0.6 * (i + 1)
    n.intermitente(x, top, z, tamano=(3.6, 0.6, 3.6), periodo=PERIODO, fase=(PERIODO - i * LAG) % PERIODO,
                   fraccion=0.7, color="violeta")
    if i % 2 == 1:
        n.nacho(x, top, z)
A = 3.0
n.plat(84, 0, 6, 8, top=A, grosor=1.5, color="azul_noche")
n.checkpoint(84, A, 3.2, nom="Checkpoint2")

# =====================================================================
#  Tramo 3 · Placas y llamaradas (x 89–122, suelo 3)
# =====================================================================
n.plat(105, 0, 32, 9, top=A, grosor=1.5, color="carbon")
for i, x in enumerate((93, 99, 105, 111, 117)):
    if i % 2 == 0:
        n.placa(x, A, 0, tamano=(4.4, 0.5, 4.4), periodo=4.4, fase=i * 0.9, impulso=15.0)
    else:
        n.llamarada(x, A, 2.5, periodo=3.4, duracion=1.1, fase=i * 0.7, altura=3.8)
        n.llamarada(x, A, -2.5, periodo=3.4, duracion=1.1, fase=i * 0.7 + 1.7, altura=3.8)
n.villano(105, A, 0, "PERSEGUIDOR", eje=(1, 0, 0), distancia=12.0, speed=2.4, rango_persecucion=9.0)
n.nacho(91, A, 3.5)
n.nacho(99, A, 0)
n.nacho(111, A, 0)
n.nacho(119.5, A, -3.5)
# Corona 1: la placa central lanza a una repisa alta
n.plat(105, -9.0, 3.5, 3.5, top=A + 7.0, color="oro")
n.corona(105, A + 7.0, -9.0)

# =====================================================================
#  Tramo 4 · Discos y cintas sobre la baba (x 126–162, suelo 3)
# =====================================================================
n.disco(130, A, 0, radio=3.0, velocidad=60.0, color_a="violeta", color_b="crema")
n.cinta(139, A, 0, largo=8, ancho=4.5, velocidad=-4.5)
n.disco(148, A, 0, radio=3.0, velocidad=-75.0, color_a="fresa", color_b="crema")
n.cinta(157, A, 0, largo=8, ancho=4.5, velocidad=4.5)
n.villano(135, A, 0, "VOLADOR", eje=(0, 0, 1), distancia=2.5, speed=2.4, amplitud_vuelo=0.8)
n.villano(153, A, 0, "VOLADOR", eje=(0, 0, 1), distancia=2.5, speed=2.8, sentido=-1, amplitud_vuelo=0.8)
n.nacho(130, A, 0)
n.nacho(139, A, 1.5)
n.nacho(148, A, 0)
n.nacho(157, A, -1.5)
n.plat(165, 0, 6, 8, top=A, grosor=1.5, color="violeta")
n.checkpoint(165, A, -3.2, nom="Checkpoint3")

# =====================================================================
#  Tramo 5 · Puertas y martillos (x 170–204, suelo 3)
# =====================================================================
n.plat(187, 0, 34, 12, top=A, grosor=1.5, color="azul_noche")
n.puertas(176, A, 0, puertas=5, falsas=2, ancho_puerta=2.2, alto=4.8)
n.martillo(186, A, 0, amplitud=72, periodo=2.2, fase=0)
n.martillo(194, A, 0, amplitud=72, periodo=2.0, fase=150)
n.puertas(201, A, 0, puertas=5, falsas=2, ancho_puerta=2.2, alto=4.8)
n.villano(190, A, 4.5, "PATRULLA", eje=(1, 0, 0), distancia=6.0, speed=2.8)
n.villano(190, A, -4.5, "PATRULLA", eje=(1, 0, 0), distancia=6.0, speed=2.8, sentido=-1)
n.nacho(180, A, 4.5)
n.nacho(190, A, 0)
n.nacho(198, A, -4.5)
n.plat(207, 0, 6, 8, top=A, grosor=1.5, color="violeta")
n.checkpoint(207, A, 3.2, nom="Checkpoint4")

# =====================================================================
#  Tramo 6 · Bolas de nieve y albóndigas (x 212–244, suelo 3)
# =====================================================================
n.plat(228, 0, 32, 8, top=A, grosor=1.5, color="carbon")
n.lanzador(218, A, 6.5, tipo="NIEVE", giro=0, intervalo=2.2, fase=0.0)
n.lanzador(226, A, -6.5, tipo="ALBONDIGA", giro=180, intervalo=2.2, fase=0.7)
n.lanzador(234, A, 6.5, tipo="NIEVE", giro=0, intervalo=2.2, fase=1.4)
n.lanzador(242, A, -6.5, tipo="ALBONDIGA", giro=180, intervalo=2.2, fase=0.3)
n.carambano(222, A, 0, altura=6.0, ancho=7.0)
n.carambano(238, A, 0, altura=6.0, ancho=7.0)
n.villano(230, A, 0, "PERSEGUIDOR", eje=(1, 0, 0), distancia=10.0, speed=2.6, rango_persecucion=9.0)
n.nacho(215, A, 2.5)
n.nacho(222, A, -2.5)
n.nacho(230, A, 2.5)
n.nacho(238, A, -2.5)
n.nacho(243, A, 2.5)

# =====================================================================
#  Tramo 7 · La torre final: trampolines, ventilador y la corona gigante (x 248–286, de 3 a 25)
# =====================================================================
n.plat(249, 0, 6, 8, top=A, grosor=1.5, color="violeta")
n.checkpoint(249, A, -3.2, nom="Checkpoint5")
n.trampolin(252, A, 0, impulso=15.5, color="oro")
B = 8.0
n.plat(261, 0, 7, 7, top=B, grosor=1.2, color="azul_noche")
n.nacho(256.5, A + 3.5, 0)
n.ventilador(261, B, 0, altura=11.0, velocidad=7.5)
C = 18.0
n.plat(268, 0, 7, 7, top=C, grosor=1.2, color="violeta")
n.nacho(263, B + 5.0, 0)
n.nacho(263, B + 9.0, 0)
# Isla de la corona 2: a un lado del ventilador, se llega planeando desde arriba
n.plat(261, 8.5, 3.5, 3.5, top=C - 2.0, color="oro")
n.corona(261, C - 2.0, 8.5)
n.trampolin(269.5, C, 0, impulso=15.0, color="fresa")
D = 23.0
n.plat(276, 0, 6, 6, top=D, grosor=1.2, color="azul_noche")
n.nacho(273, C + 3.5, 0)
n.plat(281, 0, 4.5, 4.5, top=24.0, color="violeta")
M = 25.0

# =====================================================================
#  Tramo 8 · Meta (x 284–298, suelo 25)
# =====================================================================
n.plat(291, 0, 14, 14, top=M, grosor=1.5, color="oro", nom="Llegada")
n.franja(295.5, 0, 2, 14, M, "violeta")
n.meta(295.5, M, 0)
n.corona(288, M, 0)          # la corona 3: en la propia meta, para celebrarlo
n.nacho(288, M, -4.5)
n.nacho(288, M, 4.5)

# =====================================================================
#  Jugador y entorno (noche con fuegos artificiales)
# =====================================================================
n.jugador(4.5, 0)
n.entorno(tema=0, desde_x=-40, hasta_x=340, noche=True,
          color_baba_a=(0.55, 0.35, 0.85), color_baba_b=(0.25, 0.12, 0.5),
          cielo_arriba=(0.06, 0.07, 0.2), cielo_horizonte=(0.35, 0.25, 0.55),
          suelo_abajo=(0.15, 0.08, 0.3), suelo_horizonte=(0.4, 0.25, 0.55),
          color_niebla=(0.3, 0.22, 0.45))
n.fuegos(-20, 320, intervalo=2.0)

n.escribir("escenas/nivel5.tscn")
