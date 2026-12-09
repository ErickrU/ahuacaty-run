"""Genera los modelos 3D del juego (modelos/*.tscn) a partir de primitivas de
Godot (esferas, cajas y cilindros redondeados, conos, toros) y las escenas de
las entidades que los usan (escenas/nacho.tscn, villano.tscn, checkpoint.tscn...).

    python3 herramientas/modelos.py

Todos los personajes miran hacia +Z y tienen el origen en los pies. Las piezas
redondeadas (cajas, cilindros, conos, triángulos) las construye en el juego
escenas/malla_redondeada.gd; la raíz de cada modelo lleva modelo_estatico.gd,
que junta todas las piezas en una sola malla al cargar.
Se pueden abrir y retocar en el editor de Godot como cualquier escena.
"""
import math
from tscn import Escena, V3, Col, Raw

# ---------- Paleta ----------
ROJO_TOMATE = (0.92, 0.22, 0.20)
ROJO_CHILE = (0.88, 0.14, 0.10)
VERDE_HOJA = (0.30, 0.66, 0.32)
VERDE_LIMON = (0.80, 0.92, 0.32)
CAFE = (0.26, 0.15, 0.11)
ORO = (1.00, 0.80, 0.22)
BLANCO = (0.97, 0.97, 0.99)
GRIS = (0.50, 0.53, 0.62)
GRIS_CLARO = (0.82, 0.85, 0.92)
ROJO_FG = (0.96, 0.25, 0.34)
AMARILLO_FG = (1.00, 0.85, 0.30)
MODELO_ESTATICO = "res://escenas/modelo_estatico.gd"


def modelo(nombre, excluir=()):
    """Escena raíz de un modelo que se combina en una sola malla al cargar."""
    props = {}
    if excluir:
        props["excluir"] = Raw("Array[String](" + "[" + ", ".join(f'"{n}"' for n in excluir) + "])")
    return Escena(nombre, "Node3D", script=MODELO_ESTATICO, props=props)


def pies(e, padre=".", separacion=0.2, z=0.05, tam=(0.26, 0.16, 0.34)):
    mat = e.material(CAFE, rugosidad=0.9)
    e.redondeada("PieI", "CAJA", tam, 0.06, mat, padre, pos=(-separacion, tam[1] / 2, z))
    e.redondeada("PieD", "CAJA", tam, 0.06, mat, padre, pos=(separacion, tam[1] / 2, z))


# =====================================================================
#  Villanos
# =====================================================================

def tomate():
    """Tomate patrullero: esfera roja con hojas, cara enfadada y patitas."""
    e = modelo("Tomate")
    rojo = e.material(ROJO_TOMATE, rugosidad=0.4)
    verde = e.material(VERDE_HOJA, rugosidad=0.7)
    e.esfera("Cuerpo", 0.55, rojo, pos=(0, 0.64, 0), escala=(1.0, 0.92, 1.0))
    e.redondeada("Tallo", "CILINDRO", (0.06, 0.26, 0), 0.05, verde, pos=(0, 1.26, 0), rot=(0, 0, 8))
    for i in range(5):
        ang = i * 72 + 20
        r = 0.2
        e.esfera(f"Hoja{i + 1}", 0.16, verde, pos=(r * math.cos(math.radians(ang)), 1.13, -r * math.sin(math.radians(ang))),
                 rot=(0, ang, 0), escala=(1.7, 0.22, 0.8), segmentos=16)
    e.cara(".", 0.78, 0.47, separacion=0.2, radio=0.11)
    boca = e.material((0.35, 0.05, 0.05), rugosidad=0.9)
    e.redondeada("Boca", "CAJA", (0.26, 0.07, 0.07), 0.03, boca, pos=(0, 0.52, 0.52))
    pies(e)
    e.escribir("modelos/tomate.tscn")


def chile():
    """Chile perseguidor: cuerpo cónico con la punta redonda, tallo, ojos furiosos y fuego."""
    e = modelo("Chile")
    rojo = e.material(ROJO_CHILE, rugosidad=0.3, emision=(0.6, 0.1, 0.0), energia=0.25)
    verde = e.material(VERDE_HOJA, rugosidad=0.7)
    # El cono va con la punta hacia abajo (rotado 180°); arriba lo remata una esfera
    e.redondeada("Cuerpo", "CONO", (0.34, 1.25, 0), 0.13, rojo, pos=(0, 0.72, 0.02), rot=(180, 0, 6))
    e.esfera("Cabeza", 0.34, rojo, pos=(0, 1.30, 0.06))
    e.esfera("Casquete", 0.3, verde, pos=(0, 1.56, 0.06), escala=(1.1, 0.4, 1.1))
    e.redondeada("Tallo", "CILINDRO", (0.065, 0.36, 0), 0.06, verde, pos=(0, 1.76, 0.0), rot=(-28, 0, 0))
    e.cara(".", 1.30, 0.28, separacion=0.14, radio=0.10, color_pupila=(0.15, 0.02, 0.02))
    boca = e.material((0.3, 0.03, 0.03), rugosidad=0.9)
    e.redondeada("Boca", "CAJA", (0.2, 0.09, 0.06), 0.03, boca, pos=(0, 1.10, 0.33))
    pies(e, separacion=0.17, z=0.08, tam=(0.22, 0.14, 0.3))
    # Fuego que sale por detrás cuando persigue (lo enciende villano.gd)
    fuego_mat = e.material((1.0, 0.55, 0.1), rugosidad=0.5, emision=(1.0, 0.45, 0.05), energia=2.0)
    fuego_malla = e.sub("SphereMesh", radius=0.11, height=0.22, radial_segments=8, rings=4, material=fuego_mat)
    e.nodo("Fuego", "CPUParticles3D", ".", position=V3(0, 0.9, -0.3), emitting=False, amount=26, lifetime=0.55,
           mesh=fuego_malla, direction=V3(0, 0.6, -1), spread=22.0, gravity=V3(0, 4.0, 0),
           initial_velocity_min=1.5, initial_velocity_max=3.2, scale_amount_min=0.6, scale_amount_max=1.4,
           color=Col(1.0, 0.6, 0.15))
    e.escribir("modelos/chile.tscn")


def limon():
    """Limón alado (volador): esfera verde-amarilla con alas blancas que aletean."""
    e = modelo("Limon", excluir=("AlaI", "AlaD"))
    verde = e.material(VERDE_LIMON, rugosidad=0.5)
    hoja = e.material(VERDE_HOJA, rugosidad=0.7)
    blanco = e.material((0.97, 0.97, 1.0), rugosidad=0.6)
    e.esfera("Cuerpo", 0.42, verde, pos=(0, 0, 0), escala=(1.25, 0.9, 1.0))
    e.esfera("PuntaI", 0.11, verde, pos=(-0.52, 0, 0), segmentos=16)
    e.esfera("PuntaD", 0.11, verde, pos=(0.52, 0, 0), segmentos=16)
    e.esfera("Hoja", 0.14, hoja, pos=(0.05, 0.4, 0), rot=(0, 30, 0), escala=(1.8, 0.25, 0.9), segmentos=16)
    for lado, x in (("I", -0.3), ("D", 0.3)):
        e.nodo3d(f"Ala{lado}", ".", pos=(x, 0.22, -0.05))
        e.redondeada("Pluma", "CAJA", (0.75, 0.06, 0.42), 0.028, blanco, f"Ala{lado}", pos=(x * 1.45, 0.05, 0))
        e.redondeada("Pluma2", "CAJA", (0.45, 0.05, 0.3), 0.024, blanco, f"Ala{lado}", pos=(x * 2.4, 0.0, -0.08))
    e.cara(".", 0.1, 0.36, separacion=0.17, radio=0.1)
    boca = e.material((0.3, 0.12, 0.05), rugosidad=0.9)
    e.redondeada("Boca", "CAJA", (0.2, 0.05, 0.05), 0.02, boca, pos=(0, -0.15, 0.4))
    e.escribir("modelos/limon.tscn")


# =====================================================================
#  Coleccionables
# =====================================================================

def nacho():
    """Nacho: triángulo dorado redondeado con motitas tostadas. Vale 10 puntos."""
    e = modelo("Nacho")
    dorado = e.material((0.98, 0.78, 0.25), rugosidad=0.55, emision=(0.9, 0.6, 0.1), energia=0.35)
    tostado = e.material((0.72, 0.45, 0.15), rugosidad=0.8)
    e.redondeada("Totopo", "TRIANGULO", (1.0, 0.9, 0.12), 0.1, dorado)
    for i, (x, y) in enumerate(((-0.18, -0.2), (0.15, -0.05), (0.02, 0.2), (0.25, -0.3), (-0.3, -0.33))):
        e.esfera(f"Mota{i + 1}", 0.055, tostado, pos=(x, y, 0.06), escala=(1.0, 1.0, 0.4), segmentos=10)
        e.esfera(f"MotaB{i + 1}", 0.055, tostado, pos=(x, y, -0.06), escala=(1.0, 1.0, 0.4), segmentos=10)
    e.escribir("modelos/nacho.tscn")


def corona():
    """Corona de Fall Guys: aro dorado con puntas redondeadas, cojín rojo y gemas. Vale 50."""
    e = modelo("Corona")
    oro = e.material(ORO, rugosidad=0.25, metalico=0.85, emision=(1.0, 0.7, 0.1), energia=0.25)
    rojo = e.material((0.85, 0.15, 0.25), rugosidad=0.9)
    gema = e.material((0.95, 0.2, 0.3), rugosidad=0.1, emision=(1.0, 0.1, 0.2), energia=1.2)
    e.redondeada("Base", "CILINDRO", (0.44, 0.16, 0), 0.06, oro, pos=(0, 0.08, 0))
    e.toro("Aro", 0.33, 0.46, oro, pos=(0, 0.2, 0))
    e.esfera("Cojin", 0.36, rojo, pos=(0, 0.16, 0), escala=(1.0, 0.65, 1.0))
    for i in range(5):
        ang = math.radians(i * 72)
        x, z = 0.4 * math.cos(ang), 0.4 * math.sin(ang)
        e.redondeada(f"Punta{i + 1}", "CONO", (0.12, 0.36, 0), 0.05, oro, pos=(x, 0.41, z))
        e.esfera(f"Gema{i + 1}", 0.065, gema, pos=(x, 0.62, z), segmentos=12)
    e.escribir("modelos/corona.tscn")


# =====================================================================
#  Decorado funcional: bandera de checkpoint y portería de meta
# =====================================================================

def bandera():
    """Bandera de checkpoint (gris hasta que se activa; checkpoint.gd la pinta de verde)."""
    e = modelo("Bandera", excluir=("Tela",))
    metal = e.material(GRIS_CLARO, rugosidad=0.35, metalico=0.6)
    oscuro = e.material((0.28, 0.29, 0.36), rugosidad=0.8)
    oro = e.material(ORO, rugosidad=0.3, metalico=0.8)
    tela = e.material((0.62, 0.62, 0.68), rugosidad=0.9)
    e.redondeada("BaseBandera", "CILINDRO", (0.42, 0.16, 0), 0.07, oscuro, pos=(0, 0.08, 0))
    e.redondeada("Poste", "CILINDRO", (0.065, 2.7, 0), 0.06, metal, pos=(0, 1.42, 0))
    e.esfera("Remate", 0.12, oro, pos=(0, 2.82, 0), segmentos=16)
    # La tela cruza el camino (eje Z): así se ve de frente al correr hacia +X
    e.redondeada("Tela", "CAJA", (0.06, 0.6, 0.95), 0.028, tela, pos=(0, 2.42, 0.53))
    e.escribir("modelos/bandera.tscn")


def porteria():
    """Portería de la meta: pilares inflables con franjas, travesaño rojo, letrero META y banderines."""
    e = modelo("Porteria")
    blanco = e.material(BLANCO, rugosidad=0.6)
    rojo = e.material(ROJO_FG, rugosidad=0.5)
    oro = e.material(ORO, rugosidad=0.3, metalico=0.7)
    e.nodo("Pilares", "StaticBody3D", ".", collision_layer=1, collision_mask=0)
    for lado, z in (("I", -3.9), ("D", 3.9)):
        e.redondeada(f"Pilar{lado}", "CILINDRO", (0.36, 4.8, 0), 0.3, blanco, "Pilares", pos=(0, 2.4, z))
        for k, y in enumerate((1.0, 2.4, 3.8)):
            e.redondeada(f"Franja{lado}{k}", "CILINDRO", (0.39, 0.5, 0), 0.12, rojo, "Pilares", pos=(0, y, z))
        e.forma(f"FormaPilar{lado}", e.sub("CylinderShape3D", radius=0.36, height=4.8), "Pilares", pos=(0, 2.4, z))
        e.esfera(f"Bola{lado}", 0.46, oro, pos=(0, 5.05, z))
    e.redondeada("Travesano", "CAJA", (0.7, 0.9, 7.8), 0.3, rojo, pos=(0, 5.0, 0))
    fuente = e.ext_recurso("FontVariation", "res://fuentes/fredoka_bold.tres")
    for nombre, x, giro in (("Letrero", -0.37, -90), ("LetreroDetras", 0.37, 90)):
        e.nodo(nombre, "Label3D", ".", position=V3(x, 5.0, 0), rotation=V3(0, math.radians(giro), 0),
               text="META", font=Raw(f'ExtResource("{fuente}")'), font_size=180, pixel_size=0.006, outline_size=28,
               modulate=Col(1, 1, 1), outline_modulate=Col(0.15, 0.05, 0.1))
    colores = [(1.0, 0.3, 0.4), (1.0, 0.85, 0.2), (0.3, 0.8, 1.0), (0.4, 0.95, 0.5), (0.9, 0.4, 1.0), (1.0, 0.6, 0.2)]
    for i, z in enumerate((-3.0, -1.8, -0.6, 0.6, 1.8, 3.0)):
        mat = e.material(colores[i % len(colores)], rugosidad=0.8)
        e.redondeada(f"Banderin{i + 1}", "TRIANGULO", (0.5, 0.6, 0.05), 0.04, mat, pos=(0, 4.25, z), rot=(0, 90, 180))
    e.escribir("modelos/porteria.tscn")


# =====================================================================
#  Escenas de entidades (usan los modelos de arriba)
# =====================================================================

def escena_coleccionable(nombre, modelo_ruta, tipo, valor, sonido, chispas, altura, radio):
    e = Escena(nombre.capitalize(), "Area3D", script="res://escenas/coleccionable.gd",
               props={"collision_layer": 0, "collision_mask": 2, "tipo": tipo, "valor": valor,
                      "sonido": sonido, "color_chispas": Col(*chispas)})
    forma = e.sub("SphereShape3D", radius=radio)
    e.forma("Forma", forma, ".", pos=(0, altura, 0))
    e.nodo3d("Modelo", ".", pos=(0, altura, 0))
    e.instancia("Modelo3D", modelo_ruta, "Modelo")
    e.escribir(f"escenas/{nombre}.tscn")


def escena_villano():
    e = Escena("Villano", "CharacterBody3D", script="res://escenas/villano.gd",
               props={"collision_layer": 4, "collision_mask": 1})
    e.forma("Forma", e.sub("CapsuleShape3D", radius=0.48, height=1.2), ".", pos=(0, 0.6, 0))
    e.nodo("Zona", "Area3D", ".", collision_layer=0, collision_mask=2)
    e.forma("FormaZona", e.sub("CapsuleShape3D", radius=0.62, height=1.45), "Zona", pos=(0, 0.6, 0))
    e.instancia("Modelo", "res://modelos/tomate.tscn", ".")
    e.escribir("escenas/villano.tscn")


def escena_checkpoint():
    e = Escena("Checkpoint", "Area3D", script="res://escenas/checkpoint.gd",
               props={"collision_layer": 0, "collision_mask": 2})
    e.forma("Forma", e.sub("CylinderShape3D", radius=1.7, height=3.2), ".", pos=(0, 1.6, 0))
    e.instancia("Modelo", "res://modelos/bandera.tscn", ".")
    e.escribir("escenas/checkpoint.tscn")


def escena_meta():
    e = Escena("Meta", "Area3D", script="res://escenas/meta.gd",
               props={"collision_layer": 0, "collision_mask": 2})
    e.forma("Forma", e.sub("BoxShape3D", size=V3(1.4, 4.2, 7.2)), ".", pos=(0, 2.1, 0))
    e.instancia("Modelo", "res://modelos/porteria.tscn", ".")
    e.escribir("escenas/meta.tscn")


def escena_martillo():
    """Martillo pendular: marco gris redondeado, brazo y cabeza roja con tapas amarillas.
    El nodo Pivote gira sobre X (martillo.gd); la zona Golpe empuja al jugador."""
    e = Escena("Martillo", "Node3D", script="res://escenas/martillo.gd")
    gris = e.material(GRIS, rugosidad=0.5, metalico=0.4)
    claro = e.material(GRIS_CLARO, rugosidad=0.4, metalico=0.5)
    rojo = e.material(ROJO_FG, rugosidad=0.45)
    amarillo = e.material(AMARILLO_FG, rugosidad=0.5)
    alto = 5.6
    largo = 3.9
    e.nodo("Marco", "StaticBody3D", ".", collision_layer=1, collision_mask=0)
    for lado, x in (("I", -1.3), ("D", 1.3)):
        e.redondeada(f"Poste{lado}", "CILINDRO", (0.22, alto, 0), 0.2, gris, "Marco", pos=(x, alto / 2, 0))
        e.redondeada(f"Pie{lado}", "CILINDRO", (0.5, 0.2, 0), 0.09, gris, "Marco", pos=(x, 0.1, 0))
        e.forma(f"FormaPoste{lado}", e.sub("CylinderShape3D", radius=0.24, height=alto), "Marco", pos=(x, alto / 2, 0))
    e.redondeada("Viga", "CAJA", (3.1, 0.46, 0.46), 0.2, gris, "Marco", pos=(0, alto, 0))
    e.nodo3d("Pivote", ".", pos=(0, alto, 0))
    e.redondeada("Eje", "CILINDRO", (0.17, 2.0, 0), 0.08, claro, "Pivote", rot=(0, 0, 90))
    e.redondeada("Brazo", "CILINDRO", (0.14, largo, 0), 0.1, claro, "Pivote", pos=(0, -largo / 2, 0))
    e.redondeada("Cabeza", "CILINDRO", (0.72, 1.7, 0), 0.3, rojo, "Pivote", pos=(0, -largo, 0), rot=(0, 0, 90))
    e.redondeada("TapaI", "CILINDRO", (0.76, 0.22, 0), 0.1, amarillo, "Pivote", pos=(-0.78, -largo, 0), rot=(0, 0, 90))
    e.redondeada("TapaD", "CILINDRO", (0.76, 0.22, 0), 0.1, amarillo, "Pivote", pos=(0.78, -largo, 0), rot=(0, 0, 90))
    e.nodo("Golpe", "Area3D", "Pivote", collision_layer=0, collision_mask=2)
    e.forma("FormaGolpe", e.sub("CylinderShape3D", radius=0.75, height=1.7), "Pivote/Golpe", pos=(0, -largo, 0), rot=(0, 0, 90))
    e.escribir("escenas/martillo.tscn")


def escena_barra():
    e = Escena("BarraGiratoria", "Node3D", script="res://escenas/barra_giratoria.gd")
    e.nodo("Poste", "StaticBody3D", ".", collision_layer=1, collision_mask=0)
    e.forma("FormaPoste", e.sub("CylinderShape3D", radius=0.3, height=2.2), "Poste", pos=(0, 1.1, 0))
    e.nodo3d("Rotor", ".", pos=(0, 0.9, 0))
    e.nodo("Golpe", "Area3D", "Rotor", collision_layer=0, collision_mask=2)
    e.escribir("escenas/barra_giratoria.tscn")


def escena_pinchos():
    e = Escena("Pinchos", "Node3D", script="res://escenas/pinchos.gd")
    e.nodo("Zona", "Area3D", ".", collision_layer=0, collision_mask=2)
    e.nodo("Base", "StaticBody3D", ".", collision_layer=1, collision_mask=0)
    e.escribir("escenas/pinchos.tscn")


def escena_plataforma_movil():
    e = Escena("PlataformaMovil", "AnimatableBody3D", script="res://escenas/plataforma_movil.gd",
               props={"collision_layer": 1, "collision_mask": 0, "sync_to_physics": True})
    e.escribir("escenas/plataforma_movil.tscn")


def escena_plataforma_fragil():
    e = Escena("PlataformaFragil", "StaticBody3D", script="res://escenas/plataforma_fragil.gd",
               props={"collision_layer": 1, "collision_mask": 0})
    e.nodo("Zona", "Area3D", ".", collision_layer=0, collision_mask=2)
    e.escribir("escenas/plataforma_fragil.tscn")


# ---------- Elementos nuevos del nivel 2 (los construye su propio script) ----------

def escena_simple(nombre_clase, archivo, script, tipo_raiz="Node3D", props=None, zona=True, cuerpo=False):
    e = Escena(nombre_clase, tipo_raiz, script=script, props=props or {})
    if zona:
        e.nodo("Zona", "Area3D", ".", collision_layer=0, collision_mask=2)
    if cuerpo:
        e.nodo("Cuerpo", "StaticBody3D", ".", collision_layer=1, collision_mask=0)
    e.escribir(f"escenas/{archivo}.tscn")


if __name__ == "__main__":
    tomate()
    chile()
    limon()
    nacho()
    corona()
    bandera()
    porteria()
    escena_coleccionable("nacho", "res://modelos/nacho.tscn", 0, 10, "nacho", (1.0, 0.85, 0.3), 1.0, 0.75)
    escena_coleccionable("corona", "res://modelos/corona.tscn", 1, 50, "corona", (1.0, 0.75, 0.15), 1.0, 0.85)
    escena_villano()
    escena_checkpoint()
    escena_meta()
    escena_martillo()
    escena_barra()
    escena_pinchos()
    escena_plataforma_movil()
    escena_plataforma_fragil()
    escena_simple("Trampolin", "trampolin", "res://escenas/trampolin.gd", cuerpo=True)
    escena_simple("Ventilador", "ventilador", "res://escenas/ventilador.gd", cuerpo=True)
    escena_simple("Cinta", "cinta", "res://escenas/cinta.gd", tipo_raiz="StaticBody3D",
                  props={"collision_layer": 1, "collision_mask": 0}, zona=False)
    escena_simple("Bumper", "bumper", "res://escenas/bumper.gd", cuerpo=True)
    escena_simple("Puertas", "puertas", "res://escenas/puertas.gd", zona=False)
    escena_simple("Disco", "disco", "res://escenas/disco.gd", tipo_raiz="StaticBody3D",
                  props={"collision_layer": 1, "collision_mask": 0}, zona=False)
    escena_simple("Rodillo", "rodillo", "res://escenas/rodillo.gd", zona=False)
    # Niveles 3-5
    escena_simple("Carambano", "carambano", "res://escenas/carambano.gd")
    escena_simple("PlacaCaliente", "placa_caliente", "res://escenas/placa_caliente.gd", tipo_raiz="StaticBody3D",
                  props={"collision_layer": 1, "collision_mask": 0}, zona=False)
    escena_simple("Llamarada", "llamarada", "res://escenas/llamarada.gd", cuerpo=True)
    escena_simple("PlataformaIntermitente", "plataforma_intermitente", "res://escenas/plataforma_intermitente.gd",
                  tipo_raiz="StaticBody3D", props={"collision_layer": 1, "collision_mask": 0}, zona=False)
    escena_simple("Lanzador", "lanzador", "res://escenas/lanzador.gd", zona=False)
    escena_simple("FuegosArtificiales", "fuegos_artificiales", "res://escenas/fuegos_artificiales.gd", zona=False)
