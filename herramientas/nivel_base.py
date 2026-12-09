"""Piezas comunes para generar niveles (nivel1.py, nivel2.py).

    from nivel_base import Nivel
    n = Nivel("Nivel1", "nivel1", "Nivel 1 · La pista de guacamole")
    n.plat(6, 0, 14, 12, top=0, color="celeste")
    n.nacho(9.5, 0, -3.2)
    ...
    n.escribir("escenas/nivel1.tscn")

El circuito avanza por +X; Z es el ancho del camino e Y la altura. Cada
plataforma se da por su centro (x, z), su tamaño (ancho X, profundidad Z) y la
altura de su cara superior. Todo lo demás (nachos, coronas, villanos, trampas)
se coloca con la altura del suelo sobre el que va.
"""
import math
from tscn import Escena, V3, Col, Raw

PALETA = {
    "rosa": (1.00, 0.45, 0.70),
    "celeste": (0.40, 0.75, 1.00),
    "amarillo": (1.00, 0.85, 0.30),
    "menta": (0.45, 0.90, 0.65),
    "lila": (0.70, 0.55, 1.00),
    "naranja": (1.00, 0.60, 0.30),
    "blanco": (0.95, 0.95, 0.97),
    "crema": (1.00, 0.93, 0.78),
    "fresa": (1.00, 0.55, 0.62),
    "uva": (0.62, 0.45, 0.95),
    "chocolate": (0.55, 0.36, 0.30),
    "cielo": (0.62, 0.86, 1.00),
    "hielo": (0.72, 0.90, 1.00),
    "nieve": (0.97, 0.98, 1.00),
    "azul_noche": (0.30, 0.34, 0.60),
    "gris": (0.42, 0.44, 0.52),
    "carbon": (0.22, 0.2, 0.24),
    "ladrillo": (0.78, 0.36, 0.28),
    "mostaza": (0.95, 0.72, 0.22),
    "violeta": (0.45, 0.40, 0.90),
    "oro": (1.00, 0.80, 0.22),
}

ESCENAS = {
    "plataforma": "res://escenas/plataforma.tscn",
    "nacho": "res://escenas/nacho.tscn",
    "corona": "res://escenas/corona.tscn",
    "villano": "res://escenas/villano.tscn",
    "checkpoint": "res://escenas/checkpoint.tscn",
    "pinchos": "res://escenas/pinchos.tscn",
    "barra": "res://escenas/barra_giratoria.tscn",
    "martillo": "res://escenas/martillo.tscn",
    "movil": "res://escenas/plataforma_movil.tscn",
    "fragil": "res://escenas/plataforma_fragil.tscn",
    "meta": "res://escenas/meta.tscn",
    "jugador": "res://escenas/jugador.tscn",
    "entorno": "res://escenas/entorno.tscn",
    "trampolin": "res://escenas/trampolin.tscn",
    "ventilador": "res://escenas/ventilador.tscn",
    "cinta": "res://escenas/cinta.tscn",
    "bumper": "res://escenas/bumper.tscn",
    "puertas": "res://escenas/puertas.tscn",
    "disco": "res://escenas/disco.tscn",
    "rodillo": "res://escenas/rodillo.tscn",
    "carambano": "res://escenas/carambano.tscn",
    "placa": "res://escenas/placa_caliente.tscn",
    "llamarada": "res://escenas/llamarada.tscn",
    "intermitente": "res://escenas/plataforma_intermitente.tscn",
    "lanzador": "res://escenas/lanzador.tscn",
    "fuegos": "res://escenas/fuegos_artificiales.tscn",
}

TIPOS_VILLANO = {"PATRULLA": 0, "PERSEGUIDOR": 1, "VOLADOR": 2}


class Nivel:
    def __init__(self, nombre_nodo, nivel_id, nombre_nivel, limite_caida=-8.5, siguiente=None, musica=None):
        props = {"nivel_id": nivel_id, "nombre_nivel": nombre_nivel, "limite_caida_y": limite_caida,
                 "musica": musica or ("musica_" + nivel_id)}
        self.e = Escena(nombre_nodo, "Node3D", script="res://escenas/nivel.gd", props=props)
        if siguiente:
            ident = self.e.escena(siguiente)
            self.e.nodos[0]["props"]["siguiente_nivel"] = Raw(f'ExtResource("{ident}")')
        for grupo in ("Plataformas", "Coleccionables", "Villanos", "Checkpoints", "Trampas", "Mecanismos"):
            self.e.nodo3d(grupo)
        self.contador = {}
        self._caras = []   # (nombre, altura de la cara superior, x0, x1, z0, z1) para avisar de caras coplanares
        self.resumen = {"nachos": 0, "coronas": 0, "villanos": {"PATRULLA": 0, "PERSEGUIDOR": 0, "VOLADOR": 0},
                        "checkpoints": 0, "pinchos": 0, "barras": 0, "martillos": 0, "moviles": 0, "fragiles": 0,
                        "trampolines": 0, "ventiladores": 0, "cintas": 0, "bumpers": 0, "puertas": 0, "discos": 0, "rodillos": 0,
                        "hielo": 0, "carambanos": 0, "placas": 0, "llamaradas": 0, "intermitentes": 0, "lanzadores": 0}

    def nombre(self, prefijo):
        self.contador[prefijo] = self.contador.get(prefijo, 0) + 1
        return f"{prefijo}{self.contador[prefijo]}"

    def _cara(self, nombre, top, x, z, ancho, prof):
        """Apunta una cara superior fija y visible (para detectar z-fighting al escribir)."""
        self._caras.append((nombre, top, x - ancho / 2, x + ancho / 2, z - prof / 2, z + prof / 2))

    def _avisar_coplanares(self):
        avisos = []
        for i, a in enumerate(self._caras):
            for b in self._caras[i + 1:]:
                if abs(a[1] - b[1]) < 0.005 and a[2] < b[3] - 0.05 and b[2] < a[3] - 0.05 and a[4] < b[5] - 0.05 and b[4] < a[5] - 0.05:
                    avisos.append(f"{a[0]} y {b[0]} (y = {a[1]:.2f})")
        for aviso in avisos:
            print(f"AVISO: caras superiores coplanares y solapadas, parpadearán (z-fighting): {aviso}. "
                  f"Súbele REALCE a una o cambia la altura.")
        return avisos

    def color(self, c):
        return Col(*PALETA[c]) if isinstance(c, str) else Col(*c)

    # ---------- plataformas ----------
    def plat(self, x, z, ancho, prof, top=0.0, grosor=1.0, color="rosa", patron=0, nom=None, radio=None, hielo=False):
        props = {"position": V3(x, top - grosor / 2, z), "tamano": V3(ancho, grosor, prof),
                 "color": self.color(color), "patron": patron}
        self._cara(nom or f"{'Hielo' if hielo else 'Plataforma'}{self.contador.get('Hielo' if hielo else 'Plataforma', 0) + 1}", top, x, z, ancho, prof)
        if radio is not None:
            props["radio"] = radio
        if hielo:
            props["resbaladiza"] = True
            self.resumen["hielo"] += 1
        self.e.instancia(nom or self.nombre("Hielo" if hielo else "Plataforma"), ESCENAS["plataforma"], "Plataformas", **props)

    def franja(self, x, z, ancho, prof, top, color="rosa"):
        """Franja de cuadros (salida / meta) ligeramente por encima del suelo."""
        self.plat(x, z, ancho, prof, top + self.REALCE, 0.06, color, patron=1, radio=0.02)

    def movil(self, x, top, z, tamano=(4, 0.6, 4), desplazamiento=(8, 0, 0), duracion=2.6, espera=0.5, color="celeste"):
        self.resumen["moviles"] += 1
        self.e.instancia(self.nombre("Movil"), ESCENAS["movil"], "Plataformas", position=V3(x, top - tamano[1] / 2, z),
                         tamano=V3(*tamano), desplazamiento=V3(*desplazamiento), duracion=duracion, espera=espera,
                         color=self.color(color))

    def fragil(self, x, top, z, tamano=(3, 0.6, 3), color=None):
        self.resumen["fragiles"] += 1
        props = {"position": V3(x, top - tamano[1] / 2, z), "tamano": V3(*tamano)}
        if color:
            props["color"] = self.color(color)
        self.e.instancia(self.nombre("Fragil"), ESCENAS["fragil"], "Plataformas", **props)

    # ---------- coleccionables ----------
    def nacho(self, x, suelo, z):
        self.resumen["nachos"] += 1
        self.e.instancia(self.nombre("Nacho"), ESCENAS["nacho"], "Coleccionables", position=V3(x, suelo, z))

    def corona(self, x, suelo, z):
        self.resumen["coronas"] += 1
        self.e.instancia(self.nombre("Corona"), ESCENAS["corona"], "Coleccionables", position=V3(x, suelo, z))

    # ---------- villanos y checkpoints ----------
    def villano(self, x, suelo, z, tipo, eje=(0, 0, 1), distancia=4.0, speed=2.4, sentido=1, **extra):
        self.resumen["villanos"][tipo] += 1
        props = {"position": V3(x, suelo, z), "tipo": TIPOS_VILLANO[tipo], "eje": V3(*eje), "distancia": distancia,
                 "speed": speed, "sentido_inicial": sentido}
        props.update(extra)
        self.e.instancia(self.nombre(tipo.capitalize()), ESCENAS["villano"], "Villanos", **props)

    def checkpoint(self, x, suelo, z, nom=None):
        self.resumen["checkpoints"] += 1
        self.e.instancia(nom or self.nombre("Checkpoint"), ESCENAS["checkpoint"], "Checkpoints", position=V3(x, suelo, z))

    # ---------- trampas ----------
    def pinchos(self, x, suelo, z, columnas=4, filas=2, giro=0):
        self.resumen["pinchos"] += 1
        props = {"position": V3(x, suelo, z), "columnas": columnas, "filas": filas}
        if giro:
            props["rotation"] = V3(0, math.radians(giro), 0)
        self.e.instancia(self.nombre("Pinchos"), ESCENAS["pinchos"], "Trampas", **props)

    def barra(self, x, suelo, z, longitud=9.0, velocidad=90.0):
        self.resumen["barras"] += 1
        self.e.instancia(self.nombre("Barra"), ESCENAS["barra"], "Trampas", position=V3(x, suelo, z),
                         longitud=longitud, velocidad_grados=velocidad)

    def martillo(self, x, suelo, z, amplitud=70.0, periodo=2.4, fase=0.0):
        self.resumen["martillos"] += 1
        self.e.instancia(self.nombre("Martillo"), ESCENAS["martillo"], "Trampas", position=V3(x, suelo, z),
                         amplitud_grados=amplitud, periodo=periodo, fase=fase)

    # ---------- mecanismos del nivel 2 ----------
    def trampolin(self, x, suelo, z, impulso=15.5, radio=1.4, color="rosa"):
        self.resumen["trampolines"] += 1
        self.e.instancia(self.nombre("Trampolin"), ESCENAS["trampolin"], "Mecanismos", position=V3(x, suelo, z),
                         impulso=impulso, radio=radio, color=self.color(color))

    def ventilador(self, x, suelo, z, altura=8.0, velocidad=7.5, radio=1.7):
        self.resumen["ventiladores"] += 1
        self.e.instancia(self.nombre("Ventilador"), ESCENAS["ventilador"], "Mecanismos", position=V3(x, suelo, z),
                         altura=altura, velocidad_subida=velocidad, radio=radio)

    def cinta(self, x, top, z, largo=8.0, ancho=5.0, velocidad=3.5, grosor=0.6, giro=0):
        self.resumen["cintas"] += 1
        props = {"position": V3(x, top - grosor / 2, z), "tamano": V3(largo, grosor, ancho), "velocidad": velocidad}
        self._cara(f"Cinta{self.contador.get('Cinta', 0) + 1}", top, x, z, largo if giro == 0 else ancho, ancho if giro == 0 else largo)
        if giro:
            props["rotation"] = V3(0, math.radians(giro), 0)
        self.e.instancia(self.nombre("Cinta"), ESCENAS["cinta"], "Mecanismos", **props)

    def bumper(self, x, suelo, z, radio=1.0, fuerza=14.0, color="fresa"):
        self.resumen["bumpers"] += 1
        self.e.instancia(self.nombre("Bumper"), ESCENAS["bumper"], "Mecanismos", position=V3(x, suelo, z),
                         radio=radio, fuerza=fuerza, color=self.color(color))

    def puertas(self, x, suelo, z, puertas=5, falsas=2, ancho_puerta=2.2, alto=4.8, semilla=0):
        self.resumen["puertas"] += 1
        self.e.instancia(self.nombre("Puertas"), ESCENAS["puertas"], "Mecanismos", position=V3(x, suelo, z),
                         puertas=puertas, falsas=falsas, ancho_puerta=ancho_puerta, alto=alto, semilla=semilla)

    def disco(self, x, top, z, radio=3.0, velocidad=45.0, color_a="fresa", color_b="crema", grosor=0.6):
        self.resumen["discos"] += 1
        self._cara(f"Disco{self.contador.get('Disco', 0) + 1}", top, x, z, radio * 2, radio * 2)
        self.e.instancia(self.nombre("Disco"), ESCENAS["disco"], "Mecanismos", position=V3(x, top - grosor / 2, z),
                         radio=radio, velocidad_grados=velocidad, color_a=self.color(color_a), color_b=self.color(color_b))

    def rodillo(self, x, suelo, z, largo=26.0, velocidad=6.5, intervalo=1.8, radio=1.1, carriles=(-2.2, 0.0, 2.2)):
        self.resumen["rodillos"] += 1
        self.e.instancia(self.nombre("Rodillo"), ESCENAS["rodillo"], "Mecanismos", position=V3(x, suelo, z),
                         largo=largo, velocidad=velocidad, intervalo=intervalo, radio=radio,
                         carriles=Raw("Array[float]([" + ", ".join(f"{c:.2f}" for c in carriles) + "])"))

    # ---------- mecanismos de los niveles 3-5 ----------
    def carambano(self, x, suelo, z, altura=6.0, ancho=6.0, retardo=0.35, reaparece=3.5):
        self.resumen["carambanos"] += 1
        self.e.instancia(self.nombre("Carambano"), ESCENAS["carambano"], "Trampas", position=V3(x, suelo, z),
                         altura=altura, ancho=ancho, retardo=retardo, reaparece=reaparece)

    REALCE = 0.03   # las piezas empotradas en el suelo asoman 3 cm: si quedan al ras parpadean (z-fighting)

    def placa(self, x, top, z, tamano=(4, 0.5, 4), periodo=4.0, fase=0.0, impulso=15.0):
        """La cara superior queda REALCE por encima de «top», como las franjas."""
        self.resumen["placas"] += 1
        self._cara(f"Placa{self.contador.get('Placa', 0) + 1}", top + self.REALCE, x, z, tamano[0], tamano[2])
        self.e.instancia(self.nombre("Placa"), ESCENAS["placa"], "Trampas",
                         position=V3(x, top - tamano[1] / 2 + self.REALCE, z),
                         tamano=V3(*tamano), periodo=periodo, fase=fase, impulso=impulso)

    def llamarada(self, x, suelo, z, periodo=3.6, duracion=1.3, fase=0.0, altura=4.0):
        self.resumen["llamaradas"] += 1
        self.e.instancia(self.nombre("Llamarada"), ESCENAS["llamarada"], "Trampas", position=V3(x, suelo, z),
                         periodo=periodo, duracion=duracion, fase=fase, altura=altura)

    def intermitente(self, x, top, z, tamano=(3, 0.6, 3), periodo=4.0, fase=0.0, fraccion=0.6, color="hielo"):
        self.resumen["intermitentes"] += 1
        self._cara(f"Intermitente{self.contador.get('Intermitente', 0) + 1}", top, x, z, tamano[0], tamano[2])
        self.e.instancia(self.nombre("Intermitente"), ESCENAS["intermitente"], "Plataformas",
                         position=V3(x, top - tamano[1] / 2, z), tamano=V3(*tamano), periodo=periodo, fase=fase,
                         fraccion_visible=fraccion, color=self.color(color))

    def lanzador(self, x, suelo, z, tipo="NIEVE", giro=0, intervalo=2.2, fase=0.0, velocidad=11.0, angulo=20.0, fuerza=12.0,
                 alcance=None):
        """Apunta hacia -Z local; giro=180 dispara hacia +Z, giro=90 hacia -X, giro=-90 hacia +X.
        alcance: a qué distancia horizontal cae el primer bote (la velocidad se calcula sola). Si no se da y el
        cañón dispara a través del camino (giro 0/180), es |z|: el bote cae en el centro del camino."""
        self.resumen["lanzadores"] += 1
        if alcance is None:
            alcance = abs(z) if giro in (0, 180) else 0.0
        props = {"position": V3(x, suelo, z), "tipo": 0 if tipo == "NIEVE" else 1, "intervalo": intervalo, "fase": fase,
                 "velocidad": velocidad, "angulo": angulo, "fuerza": fuerza, "alcance": alcance}
        if giro:
            props["rotation"] = V3(0, math.radians(giro), 0)
        self.e.instancia(self.nombre("Lanzador"), ESCENAS["lanzador"], "Trampas", **props)

    def fuegos(self, desde_x, hasta_x, intervalo=2.2):
        self.e.instancia("FuegosArtificiales", ESCENAS["fuegos"], ".", desde_x=desde_x, hasta_x=hasta_x, intervalo=intervalo)

    # ---------- meta, jugador, entorno ----------
    def meta(self, x, suelo, z):
        self.e.instancia("Meta", ESCENAS["meta"], ".", position=V3(x, suelo, z))

    def jugador(self, x, suelo, z=0.0):
        self.e.instancia("Jugador", ESCENAS["jugador"], ".", position=V3(x, suelo + 0.1, z))

    def entorno(self, tema=0, desde_x=-40.0, hasta_x=290.0, noche=False, **colores):
        props = {"tema": tema, "desde_x": desde_x, "hasta_x": hasta_x, "noche": noche}
        for k, v in colores.items():
            props[k] = self.color(v)
        self.e.instancia("Entorno", ESCENAS["entorno"], ".", **props)

    def escribir(self, ruta):
        self.e.escribir(ruta)
        self._avisar_coplanares()
        r = self.resumen
        print("Resumen:", {k: v for k, v in r.items() if v and v != {"PATRULLA": 0, "PERSEGUIDOR": 0, "VOLADOR": 0}},
              "· puntos máximos:", r["nachos"] * 10 + r["coronas"] * 50)
        return r
