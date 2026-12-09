"""Genera escenas/nivel3.tscn, el circuito «El congelador».

    python3 herramientas/nivel3.py

Tema de hielo: plataformas resbaladizas donde Ahuacaty patina, carámbanos que
caen al pasar por debajo, plataformas intermitentes que aparecen y desaparecen
al ritmo, cañones de bolas de nieve, y los limones sobre el gran lago helado.
Sube de 0 a 14 m.
"""
from nivel_base import Nivel

n = Nivel("Nivel3", "nivel3", "Nivel 3 · El congelador")

# =====================================================================
#  Tramo 1 · Salida y primer hielo (x 0–36, suelo 0)
# =====================================================================
n.plat(6, 0, 14, 12, top=0, grosor=1.5, color="nieve", nom="Salida")
n.franja(2, 0, 2, 12, 0, "cielo")
n.nacho(9.5, 0, -3.2)
n.nacho(9.5, 0, 3.2)
# Primera pista de hielo: ancha, para aprender a patinar
n.plat(23, 0, 18, 7, top=0, grosor=1.2, hielo=True)
n.nacho(17, 0, 2.0)
n.nacho(23, 0, -2.0)
n.nacho(29, 0, 2.0)
n.plat(35, 0, 6, 8, top=0, grosor=1.5, color="cielo")
n.checkpoint(35, 0, -3.2, nom="Checkpoint1")

# =====================================================================
#  Tramo 2 · Los carámbanos (x 40–70, suelo 0)
# =====================================================================
n.plat(55, 0, 30, 6, top=0, grosor=1.5, color="nieve")
for x in (46, 55, 64):
    n.carambano(x, 0, 0, altura=6.0, ancho=6.0)
n.villano(50.5, 0, 0, "PATRULLA", eje=(0, 0, 1), distancia=2.0, speed=2.2)
n.villano(59.5, 0, 0, "PATRULLA", eje=(0, 0, 1), distancia=2.0, speed=2.6, sentido=-1)
n.nacho(43, 0, 2.0)
n.nacho(50.5, 0, -2.2)
n.nacho(59.5, 0, 2.2)
n.nacho(67.5, 0, -2.0)

# =====================================================================
#  Tramo 3 · Islas de hielo en zigzag (x 74–104, de 0 a 3.6)
# =====================================================================
islas = ((76, 3, 0.0), (82, -3, 0.9), (88, 3, 1.8), (94, -3, 2.7), (100, 3, 3.6))
for i, (x, z, top) in enumerate(islas):
    n.plat(x, z, 4.5, 4.5, top=top, hielo=True)
    n.nacho(x, top, z)
# Desvío de la corona: dos islas pequeñas de hielo a la izquierda
n.plat(88, -7.5, 3, 3, top=1.4, hielo=True)
n.plat(93, -8.5, 3, 3, top=2.2, hielo=True)
n.corona(93, 2.2, -8.5)
A = 3.6
n.plat(106, 0, 6, 8, top=A, grosor=1.5, color="cielo")
n.checkpoint(106, A, 3.2, nom="Checkpoint2")

# =====================================================================
#  Tramo 4 · Puente intermitente (x 110–136, suelo 3.6)
# =====================================================================
# Las plataformas se encienden en orden hacia la meta (fase decreciente, 0,8 s entre
# una y la siguiente): desde una se espera a que aparezca la próxima y se salta con
# 2,1 s de margen. Sólidas 2,9 s, fuera 1,3 s. Igual que el puente del nivel 5.
PERIODO, LAG = 4.2, 0.8
for i, x in enumerate((112, 116, 120, 124, 128, 132)):
    z = 1.0 if i % 2 == 0 else -1.0
    n.intermitente(x, A, z, tamano=(3.6, 0.6, 3.6), periodo=PERIODO, fase=(PERIODO - i * LAG) % PERIODO, fraccion=0.7)
    if i % 2 == 1:
        n.nacho(x, A, z)
n.villano(122, A + 0.2, 0, "VOLADOR", eje=(1, 0, 0), distancia=5.0, speed=2.2, amplitud_vuelo=0.8, altura_vuelo=2.4)
n.plat(137, 0, 6, 8, top=A, grosor=1.5, color="nieve")
n.checkpoint(137, A, -3.2, nom="Checkpoint3")
n.nacho(138, A, 2.5)

# =====================================================================
#  Tramo 5 · El pasillo de las bolas de nieve (x 142–174, suelo 3.6)
# =====================================================================
n.plat(158, 0, 32, 8, top=A, grosor=1.5, color="nieve")
# Cañones a ambos lados, disparando cruzado
n.lanzador(148, A, 6.5, tipo="NIEVE", giro=0, intervalo=2.4, fase=0.0)
n.lanzador(156, A, -6.5, tipo="NIEVE", giro=180, intervalo=2.4, fase=1.2)
n.lanzador(164, A, 6.5, tipo="NIEVE", giro=0, intervalo=2.0, fase=0.6)
n.lanzador(170, A, -6.5, tipo="NIEVE", giro=180, intervalo=2.0, fase=1.6)
n.pinchos(159, A, 0, columnas=2, filas=4)
n.nacho(145, A, 2.5)
n.nacho(152, A, -2.5)
n.nacho(159, A, 3.3)
n.nacho(166, A, -2.5)
n.nacho(172.5, A, 2.5)

# =====================================================================
#  Tramo 6 · El lago helado con limones (x 178–214, suelo 3.6)
# =====================================================================
n.plat(196, 0, 36, 16, top=A, grosor=1.5, hielo=True)
n.checkpoint(181, A, -6.5, nom="Checkpoint4")
n.villano(188, A, 4, "VOLADOR", eje=(0, 0, 1), distancia=4.5, speed=2.4, amplitud_vuelo=0.9)
n.villano(196, A, -4, "VOLADOR", eje=(0, 0, 1), distancia=4.5, speed=2.8, sentido=-1, amplitud_vuelo=0.9)
n.villano(204, A, 4, "VOLADOR", eje=(0, 0, 1), distancia=4.5, speed=2.4, amplitud_vuelo=0.9)
n.villano(196, A, 0, "PERSEGUIDOR", eje=(1, 0, 0), distancia=10.0, speed=2.0, rango_persecucion=9.0)
n.corona(196, A, 0)
n.pinchos(188, A, -5.5, columnas=3, filas=3)
n.pinchos(204, A, 5.5, columnas=3, filas=3)
n.nacho(182, A, 5.5)
n.nacho(190, A, 7.0)
n.nacho(202, A, -7.0)
n.nacho(211, A, 5.5)
n.nacho(211, A, -5.5)

# =====================================================================
#  Tramo 7 · La subida: escalones de hielo y carámbanos (x 218–246, de 3.6 a 14)
# =====================================================================
escalones = ((220, 2, 5.0), (225, -2, 6.4), (230, 2, 7.8), (235, -2, 9.2), (240, 2, 10.6), (245, -2, 12.0))
for i, (x, z, top) in enumerate(escalones):
    n.plat(x, z, 4.2, 4.2, top=top, hielo=(i % 2 == 0), color="cielo")
    if i % 2 == 1:
        n.nacho(x, top, z)
n.carambano(230, 7.8, 2, altura=5.5, ancho=4.5)
n.carambano(240, 10.6, 2, altura=5.5, ancho=4.5)
# Isla de la corona: salto largo desde el escalón de 9.2 m
n.plat(230, -7.5, 3.5, 3.5, top=9.6, hielo=True)
n.corona(230, 9.6, -7.5)
n.villano(237.5, 9.0, 0, "VOLADOR", eje=(1, 0, 0), distancia=4.0, speed=1.8, amplitud_vuelo=1.0, altura_vuelo=2.6)

# =====================================================================
#  Tramo 8 · Meta (x 250–262, suelo 14)
# =====================================================================
M = 14.0
n.plat(256, 0, 12, 12, top=M, grosor=1.5, color="nieve", nom="Llegada")
n.franja(259.5, 0, 2, 12, M, "cielo")
n.meta(259.5, M, 0)
n.nacho(253, M, -3.2)
n.nacho(253, M, 3.2)

# =====================================================================
#  Jugador y entorno (tema hielo: lago azul bajo las plataformas de nieve, cielo frío)
# =====================================================================
n.jugador(4.5, 0)
n.entorno(tema=2, desde_x=-40, hasta_x=300,
          color_baba_a=(0.55, 0.80, 1.0), color_baba_b=(0.22, 0.52, 0.90),
          cielo_arriba=(0.35, 0.55, 0.9), cielo_horizonte=(0.86, 0.94, 1.0),
          suelo_abajo=(0.5, 0.7, 0.9), suelo_horizonte=(0.85, 0.93, 1.0),
          color_niebla=(0.86, 0.93, 1.0))

n.escribir("escenas/nivel3.tscn")
