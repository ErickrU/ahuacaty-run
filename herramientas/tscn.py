"""Mini constructor de escenas de Godot 4 (.tscn, formato 3) para los generadores
de modelos y del nivel. Sin dependencias externas.

    e = Escena("Tomate", "Node3D")
    rojo = e.material((0.9, 0.2, 0.17), rugosidad=0.45)
    e.esfera("Cuerpo", 0.55, rojo, pos=(0, 0.62, 0))
    e.escribir("modelos/tomate.tscn")

Las rotaciones se dan en grados y se guardan en radianes (propiedad `rotation`).
Los sub-recursos iguales (mismo material, misma malla) se comparten.
"""
import math, os

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _f(v):
    """Número con formato estable (sin notación científica)."""
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    s = f"{v:.6f}".rstrip("0")
    if s.endswith("."):
        s += "0"
    if s in ("-0.0",):
        s = "0.0"
    return s


class Raw(str):
    """Texto que se escribe tal cual (SubResource("..."), ExtResource("..."), etc.)."""


def V3(x, y, z):
    return Raw(f"Vector3({_f(float(x))}, {_f(float(y))}, {_f(float(z))})")


def V2(x, y):
    return Raw(f"Vector2({_f(float(x))}, {_f(float(y))})")


def Col(r, g, b, a=1.0):
    return Raw(f"Color({_f(float(r))}, {_f(float(g))}, {_f(float(b))}, {_f(float(a))})")


def rad(grados):
    return math.radians(grados)


def valor(v):
    if isinstance(v, Raw):
        return str(v)
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return _f(v)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
    if isinstance(v, (list, tuple)):
        return "[" + ", ".join(valor(x) for x in v) + "]"
    raise TypeError(f"valor no soportado: {v!r}")


class Escena:
    def __init__(self, nombre_raiz, tipo_raiz="Node3D", script=None, props=None):
        self.ext = []          # (id, tipo, ruta)
        self.subs = []         # (id, tipo, props ordenados)
        self._sub_cache = {}
        self._ext_cache = {}
        self._contador = {}
        self.nodos = []        # dicts: name, type, parent, instance, props
        self.conexiones = []
        props = dict(props or {})
        if script:
            props = {"script": Raw(f'ExtResource("{self.ext_recurso("Script", script)}")'), **props}
        self.nodos.append({"name": nombre_raiz, "type": tipo_raiz, "parent": None, "instance": None, "props": props})

    # ---------- recursos ----------
    def _id(self, prefijo):
        n = self._contador.get(prefijo, 0) + 1
        self._contador[prefijo] = n
        return f"{prefijo}_{n}"

    def ext_recurso(self, tipo, ruta):
        clave = (tipo, ruta)
        if clave not in self._ext_cache:
            ident = self._id(tipo)
            self._ext_cache[clave] = ident
            self.ext.append((ident, tipo, ruta))
        return self._ext_cache[clave]

    def escena(self, ruta):
        return self.ext_recurso("PackedScene", ruta)

    def sub(self, tipo, **props):
        """Sub-recurso; si ya existe uno idéntico devuelve su id."""
        items = tuple(sorted((k, valor(v)) for k, v in props.items()))
        clave = (tipo, items)
        if clave not in self._sub_cache:
            ident = self._id(tipo)
            self._sub_cache[clave] = ident
            self.subs.append((ident, tipo, items))
        return Raw(f'SubResource("{self._sub_cache[clave]}")')

    def material(self, color, rugosidad=0.6, metalico=0.0, emision=None, energia=1.0, alfa=None, sin_sombra=False):
        props = {"albedo_color": Col(*color, 1.0 if alfa is None else alfa), "roughness": rugosidad}
        if metalico:
            props["metallic"] = metalico
        if emision:
            props["emission_enabled"] = True
            props["emission"] = Col(*emision)
            props["emission_energy_multiplier"] = energia
        if alfa is not None:
            props["transparency"] = 1
        if sin_sombra:
            props["shading_mode"] = 0
        return self.sub("StandardMaterial3D", **props)

    # ---------- mallas ----------
    def malla_caja(self, tam, mat):
        return self.sub("BoxMesh", size=V3(*tam), material=mat)

    def malla_esfera(self, radio, mat, segmentos=32, anillos=16):
        return self.sub("SphereMesh", radius=radio, height=radio * 2, radial_segments=segmentos, rings=anillos, material=mat)

    def malla_cilindro(self, r_arriba, r_abajo, alto, mat, segmentos=32):
        return self.sub("CylinderMesh", top_radius=r_arriba, bottom_radius=r_abajo, height=alto, radial_segments=segmentos, material=mat)

    def malla_capsula(self, radio, alto, mat):
        return self.sub("CapsuleMesh", radius=radio, height=alto, material=mat)

    def malla_toro(self, interior, exterior, mat):
        return self.sub("TorusMesh", inner_radius=interior, outer_radius=exterior, rings=48, ring_segments=16, material=mat)

    def malla_prisma(self, tam, mat, izq_der=0.5):
        return self.sub("PrismMesh", left_to_right=izq_der, size=V3(*tam), material=mat)

    # ---------- nodos ----------
    def nodo(self, _nombre, _tipo=None, _padre=".", _instancia=None, **props):
        """Los parámetros llevan guion bajo para no chocar con propiedades como `tipo`."""
        self.nodos.append({"name": _nombre, "type": _tipo, "parent": _padre, "instance": _instancia, "props": props})
        return _nombre if _padre == "." else f"{_padre}/{_nombre}"

    def instancia(self, _nombre, _ruta_escena, _padre=".", **props):
        ident = self.escena(_ruta_escena)
        return self.nodo(_nombre, None, _padre, Raw(f'ExtResource("{ident}")'), **props)

    def transform(self, props, pos=None, rot=None, escala=None):
        if pos is not None:
            props["position"] = V3(*pos)
        if rot is not None:
            props["rotation"] = V3(rad(rot[0]), rad(rot[1]), rad(rot[2]))
        if escala is not None:
            if isinstance(escala, (int, float)):
                escala = (escala, escala, escala)
            props["scale"] = V3(*escala)
        return props

    def nodo3d(self, nombre, padre=".", pos=None, rot=None, escala=None, **props):
        return self.nodo(nombre, "Node3D", padre, **self.transform(props, pos, rot, escala))

    def malla(self, nombre, malla, padre=".", pos=None, rot=None, escala=None, sombra=True, **props):
        props = self.transform(props, pos, rot, escala)
        props["mesh"] = malla
        if not sombra:
            props["cast_shadow"] = 0
        return self.nodo(nombre, "MeshInstance3D", padre, **props)

    # atajos malla + nodo
    def caja(self, nombre, tam, mat, padre=".", pos=None, rot=None, escala=None, **props):
        return self.malla(nombre, self.malla_caja(tam, mat), padre, pos, rot, escala, **props)

    def esfera(self, nombre, radio, mat, padre=".", pos=None, rot=None, escala=None, segmentos=32, **props):
        return self.malla(nombre, self.malla_esfera(radio, mat, segmentos, max(8, segmentos // 2)), padre, pos, rot, escala, **props)

    def cilindro(self, nombre, r_arriba, r_abajo, alto, mat, padre=".", pos=None, rot=None, escala=None, **props):
        return self.malla(nombre, self.malla_cilindro(r_arriba, r_abajo, alto, mat), padre, pos, rot, escala, **props)

    def capsula(self, nombre, radio, alto, mat, padre=".", pos=None, rot=None, escala=None, **props):
        return self.malla(nombre, self.malla_capsula(radio, alto, mat), padre, pos, rot, escala, **props)

    def toro(self, nombre, interior, exterior, mat, padre=".", pos=None, rot=None, escala=None, **props):
        return self.malla(nombre, self.malla_toro(interior, exterior, mat), padre, pos, rot, escala, **props)

    def prisma(self, nombre, tam, mat, padre=".", pos=None, rot=None, escala=None, **props):
        return self.malla(nombre, self.malla_prisma(tam, mat), padre, pos, rot, escala, **props)

    # Malla redondeada construida en el juego por escenas/malla_redondeada.gd.
    # tipo: "CAJA", "CILINDRO", "CONO", "TRIANGULO", "ESTRELLA" o "CORAZON" (ver ese script)
    REDONDEADAS = {"CAJA": 0, "CILINDRO": 1, "CONO": 2, "TRIANGULO": 3, "ESTRELLA": 4, "CORAZON": 5}

    def redondeada(self, nombre, tipo, tam, radio, mat, padre=".", pos=None, rot=None, escala=None, **props):
        props = self.transform(props, pos, rot, escala)
        script = self.ext_recurso("Script", "res://escenas/malla_redondeada.gd")
        props = {"script": Raw(f'ExtResource("{script}")'), "tipo": self.REDONDEADAS[tipo],
                 "tamano": V3(*tam), "radio": radio, "material": mat, **props}
        return self.nodo(nombre, "MeshInstance3D", padre, **props)

    def forma(self, nombre, forma, padre=".", pos=None, rot=None, **props):
        props = self.transform(props, pos, rot)
        props["shape"] = forma
        return self.nodo(nombre, "CollisionShape3D", padre, **props)

    def conectar(self, senal, desde, hasta, metodo):
        self.conexiones.append((senal, desde, hasta, metodo))

    # ---------- caras (ojos enfadados), común a los villanos ----------
    def cara(self, padre, y, z, separacion=0.2, radio=0.11, color_pupila=(0.08, 0.06, 0.08), cejas=True, color_ceja=(0.25, 0.12, 0.08)):
        blanco = self.material((0.97, 0.97, 0.97), rugosidad=0.3)
        negro = self.material(color_pupila, rugosidad=0.2)
        ceja = self.material(color_ceja, rugosidad=0.8)
        for lado, x in (("I", -separacion), ("D", separacion)):
            self.esfera(f"Ojo{lado}", radio, blanco, padre, pos=(x, y, z), segmentos=16)
            self.esfera(f"Pupila{lado}", radio * 0.5, negro, padre, pos=(x, y - radio * 0.05, z + radio * 0.8), segmentos=12)
            if cejas:
                giro = -22 if x < 0 else 22
                self.caja(f"Ceja{lado}", (radio * 2.1, radio * 0.45, radio * 0.45), ceja, padre,
                          pos=(x, y + radio * 1.45, z + radio * 0.3), rot=(0, 0, giro))

    # ---------- salida ----------
    def texto(self):
        pasos = len(self.ext) + len(self.subs) + 1
        lineas = [f"[gd_scene load_steps={pasos} format=3]", ""]
        for ident, tipo, ruta in self.ext:
            lineas.append(f'[ext_resource type="{tipo}" path="{ruta}" id="{ident}"]')
        if self.ext:
            lineas.append("")
        for ident, tipo, items in self.subs:
            lineas.append(f'[sub_resource type="{tipo}" id="{ident}"]')
            for k, v in items:
                lineas.append(f"{k} = {v}")
            lineas.append("")
        for n in self.nodos:
            cab = f'[node name="{n["name"]}"'
            if n["type"]:
                cab += f' type="{n["type"]}"'
            if n["parent"] is not None:
                cab += f' parent="{n["parent"]}"'
            if n["instance"] is not None:
                cab += f' instance={n["instance"]}'
            cab += "]"
            lineas.append(cab)
            for k, v in n["props"].items():
                lineas.append(f"{k} = {valor(v)}")
            lineas.append("")
        for senal, desde, hasta, metodo in self.conexiones:
            lineas.append(f'[connection signal="{senal}" from="{desde}" to="{hasta}" method="{metodo}"]')
        return "\n".join(lineas).rstrip("\n") + "\n"

    def escribir(self, ruta_relativa):
        ruta = os.path.join(RAIZ, ruta_relativa)
        os.makedirs(os.path.dirname(ruta), exist_ok=True)
        with open(ruta, "w", encoding="utf-8") as f:
            f.write(self.texto())
        print(f"{ruta_relativa}: {len(self.nodos)} nodos, {len(self.subs)} sub-recursos")
