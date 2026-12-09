"""Genera escenas/nivel1.tscn, el circuito «La pista de guacamole».

    python3 herramientas/nivel1.py

Ver nivel_base.py para las piezas (plat, nacho, villano, ...). La escena
resultante se puede abrir y retocar en el editor de Godot; si vuelves a
ejecutar este script se regenera desde cero.
"""
from nivel_base import Nivel

n = Nivel("Nivel1", "nivel1", "Nivel 1 · La pista de guacamole")

# =====================================================================
#  Tramo 0 · Salida (x 0–13, suelo 0)
# =====================================================================
n.plat(6, 0, 14, 12, top=0, grosor=1.5, color="celeste", nom="Salida")
n.franja(2, 0, 2, 12, 0, "rosa")
n.nacho(9.5, 0, -3.2)
n.nacho(9.5, 0, 3.2)

# =====================================================================
#  Tramo 1 · Saltos entre islas (x 16–38, el suelo sube de 0 a 2.4)
# =====================================================================
n.plat(18, 0, 4, 4, top=0.0, color="lila")
n.plat(24, 3, 4, 4, top=0.8, color="amarillo")
n.plat(30, -2, 4, 4, top=1.6, color="menta")
n.plat(36, 2, 4, 4, top=2.4, color="celeste")
# Desvío de la corona: dos islas pequeñas a la derecha
n.plat(30, 6.5, 3, 3, top=0.6, color="naranja")
n.plat(34.5, 6.5, 3, 3, top=1.5, color="naranja")
for (x, z, top) in ((18, 0, 0.0), (24, 3, 0.8), (30, -2, 1.6), (36, 2, 2.4)):
    n.nacho(x, top, z)
n.corona(30, 0.6, 6.5)

# =====================================================================
#  Tramo 2 · Patrulla de tomates y pinchos (x 41–63, suelo 2.4)
# =====================================================================
S = 2.4
n.plat(52, 0, 22, 10, top=S, grosor=1.5, color="amarillo")
n.checkpoint(44, S, -3.6, nom="Checkpoint1")
n.villano(49, S, 0, "PATRULLA", eje=(0, 0, 1), distancia=3.6, speed=2.2)
n.villano(58, S, 0, "PATRULLA", eje=(0, 0, 1), distancia=3.6, speed=2.8, sentido=-1)
n.pinchos(53.5, S, 0, columnas=2, filas=16)
n.nacho(45, S, 2.6)
n.nacho(49, S, -3.4)
n.nacho(56.5, S, 3.2)
n.nacho(61.5, S, -3.0)

# =====================================================================
#  Tramo 3 · Barras giratorias (x 66–90, suelo 2.4)
# =====================================================================
n.plat(78, 0, 24, 10, top=S, grosor=1.5, color="lila")
n.barra(72, S, 0, longitud=9.0, velocidad=80.0)
n.barra(84, S, 0, longitud=9.0, velocidad=-110.0)
n.nacho(68.5, S, -3.2)
n.nacho(78, S, 0)
n.nacho(87.5, S, 3.2)

# =====================================================================
#  Tramo 4 · Plataformas móviles y el ascensor (x 93–126, de 2.4 a 6.4)
# =====================================================================
n.movil(95, S, 0, tamano=(4, 0.6, 4), desplazamiento=(8, 0, 0), duracion=2.6, espera=0.5)
n.plat(108, 0, 6, 6, top=S, grosor=1.5, color="menta")
n.movil(115, S, 0, tamano=(4, 0.6, 4), desplazamiento=(0, 4, 0), duracion=2.4, espera=0.8, color="rosa")
A = 6.4  # altura de la segunda mitad del circuito
n.plat(122, 0, 8, 8, top=A, grosor=1.5, color="celeste")
n.checkpoint(121, A, 3.0, nom="Checkpoint2")
n.nacho(99, S + 0.4, 0)      # en el aire, sobre el recorrido de la plataforma móvil
n.nacho(108, S, 2.2)
n.nacho(108, S, -2.2)
n.nacho(115, S + 2.4, 0)     # a media subida del ascensor

# =====================================================================
#  Tramo 5 · Puente de los martillos (x 126–152, suelo 6.4)
# =====================================================================
n.plat(139, 0, 26, 4.4, top=A, grosor=1.0, color="blanco")
n.martillo(131, A, 0, amplitud=70, periodo=2.4, fase=0)
n.martillo(139, A, 0, amplitud=72, periodo=2.0, fase=120)
n.martillo(147, A, 0, amplitud=68, periodo=2.8, fase=240)
n.nacho(135, A, 1.2)
n.nacho(143, A, -1.2)
n.nacho(150.5, A, 0.8)

# =====================================================================
#  Tramo 6 · Arena de los chiles (x 155–181, suelo 6.4)
# =====================================================================
n.plat(168, 0, 26, 16, top=A, grosor=1.5, color="naranja")
n.checkpoint(158, A, -6.2, nom="Checkpoint3")
n.villano(165, A, 4, "PERSEGUIDOR", eje=(1, 0, 0), distancia=4.0, speed=2.4, rango_persecucion=9.0)
n.villano(173, A, -4, "PERSEGUIDOR", eje=(1, 0, 0), distancia=4.0, speed=2.4, sentido=-1, rango_persecucion=9.0)
n.corona(168, A, 0)
n.pinchos(161, A, 0, columnas=3, filas=3)
n.pinchos(175, A, 0, columnas=3, filas=3)
n.nacho(158, A, 5.5)
n.nacho(168, A, 6.6)
n.nacho(168, A, -6.6)
n.nacho(179, A, -5.5)

# =====================================================================
#  Tramo 7 · Plataformas frágiles con limones (x 184–207, suelo 6.4)
# =====================================================================
for (x, z) in ((185.5, 0), (189.5, 1.5), (193.5, -1.5), (197.5, 1.5), (201.5, -1.5), (205.5, 0)):
    n.fragil(x, A, z)
n.villano(191.5, A, 0, "VOLADOR", eje=(0, 0, 1), distancia=2.6, speed=2.0, amplitud_vuelo=0.8)
n.villano(199.5, A, 0, "VOLADOR", eje=(0, 0, 1), distancia=2.6, speed=2.6, sentido=-1, amplitud_vuelo=0.8)
n.nacho(189.5, A, 1.5)
n.nacho(197.5, A, 1.5)
n.nacho(205.5, A, 0)
n.plat(211, 0, 6, 8, top=A, grosor=1.5, color="menta")
n.checkpoint(211, A, -3.0, nom="Checkpoint4")

# =====================================================================
#  Tramo 8 · Ascenso final (x 216–235, de 6.4 a 11.2)
# =====================================================================
escalones = ((218, 2, 7.6), (223, -2, 8.8), (228, 2, 10.0), (233, -2, 11.2))
for i, (x, z, top) in enumerate(escalones):
    n.plat(x, z, 4, 4, top=top, color=("amarillo", "lila", "celeste", "menta")[i])
n.plat(228, -4.8, 3, 3, top=10.6, color="naranja")   # isla de la corona
n.corona(228, 10.6, -4.8)
n.villano(225.5, 8.8, 0, "VOLADOR", eje=(1, 0, 0), distancia=4.0, speed=1.8, amplitud_vuelo=1.0, altura_vuelo=2.6)
n.nacho(218, 7.6, 2)
n.nacho(223, 8.8, -2)
n.nacho(233, 11.2, -2)

# =====================================================================
#  Tramo 9 · Meta (x 238–250, suelo 12.4)
# =====================================================================
M = 12.4
n.plat(244, 0, 12, 12, top=M, grosor=1.5, color="celeste", nom="Llegada")
n.franja(247.5, 0, 2, 12, M, "rosa")
n.meta(247.5, M, 0)
n.nacho(241, M, -3.2)
n.nacho(241, M, 3.2)

# =====================================================================
#  Jugador y entorno
# =====================================================================
n.jugador(4.5, 0)
n.entorno(tema=0, desde_x=-40, hasta_x=290)

n.escribir("escenas/nivel1.tscn")
