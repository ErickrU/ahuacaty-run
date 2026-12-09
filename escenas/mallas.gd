extends RefCounted
# Generador de mallas redondeadas (el look «inflable» de Fall Guys) y utilidades
# de mallas. Todo se construye en código y se guarda en caché por parámetros,
# así las plataformas del mismo tamaño comparten la misma malla (y el motor
# puede dibujarlas instanciadas).
#
#   const Mallas := preload("res://escenas/mallas.gd")
#   malla.mesh = Mallas.caja_redondeada(Vector3(4, 1, 4), 0.25)
#   malla.mesh = Mallas.cilindro_redondeado(1.0, 2.0, 0.3)
#   malla.mesh = Mallas.extrusion(Mallas.contorno_redondeado(puntos, 0.1), 0.2, 0.06)
#   Mallas.combinar(nodo_modelo, "tomate", ["AlaI", "AlaD"])

static var _cache: Dictionary = {}
static var _combinadas: Dictionary = {}


# ---------- Caja con aristas redondeadas ----------

# tamano: medidas totales; radio: radio de las aristas; segmentos: cuartos de
# arco por arista (3-4 basta, las normales suaves hacen el resto).
static func caja_redondeada(tamano: Vector3, radio: float, segmentos: int = 4) -> ArrayMesh:
	var clave := "caja|%s|%.3f|%d" % [tamano, radio, segmentos]
	if _cache.has(clave):
		return _cache[clave]
	var h := tamano / 2.0
	radio = clampf(radio, 0.001, minf(h.x, minf(h.y, h.z)) - 0.001)
	var hi := h - Vector3(radio, radio, radio) # caja interior
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(segmentos, 1)
	# 8 esquinas: octantes de esfera
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var centro := Vector3(sx * hi.x, sy * hi.y, sz * hi.z)
				for i in n:
					for j in n:
						var d00 := _dir_octante(sx, sy, sz, i, j, n)
						var d10 := _dir_octante(sx, sy, sz, i + 1, j, n)
						var d11 := _dir_octante(sx, sy, sz, i + 1, j + 1, n)
						var d01 := _dir_octante(sx, sy, sz, i, j + 1, n)
						_cuadrado(st, centro + d00 * radio, centro + d10 * radio, centro + d11 * radio, centro + d01 * radio, d00, d10, d11, d01)
	# 12 aristas: cuartos de cilindro
	for eje in 3:
		var b := (eje + 1) % 3
		var c := (eje + 2) % 3
		for sb in [-1.0, 1.0]:
			for sc in [-1.0, 1.0]:
				for i in n:
					var d0 := _dir_arista(b, c, sb, sc, i, n)
					var d1 := _dir_arista(b, c, sb, sc, i + 1, n)
					var centro0 := Vector3.ZERO
					var centro1 := Vector3.ZERO
					centro0[eje] = -hi[eje]
					centro1[eje] = hi[eje]
					centro0[b] = sb * hi[b]
					centro1[b] = sb * hi[b]
					centro0[c] = sc * hi[c]
					centro1[c] = sc * hi[c]
					_cuadrado(st, centro0 + d0 * radio, centro1 + d0 * radio, centro1 + d1 * radio, centro0 + d1 * radio, d0, d0, d1, d1)
	# 6 caras planas
	for eje in 3:
		var b := (eje + 1) % 3
		var c := (eje + 2) % 3
		for s in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[eje] = s
			var p := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			var esquinas := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
			for k in 4:
				var v := Vector3.ZERO
				v[eje] = s * h[eje]
				v[b] = esquinas[k].x * hi[b]
				v[c] = esquinas[k].y * hi[c]
				p[k] = v
			_cuadrado(st, p[0], p[1], p[2], p[3], normal, normal, normal, normal)
	st.index()
	var malla := st.commit()
	_cache[clave] = malla
	return malla


static func _dir_octante(sx: float, sy: float, sz: float, i: int, j: int, n: int) -> Vector3:
	var theta := (PI / 2.0) * i / n   # alrededor de Y
	var phi := (PI / 2.0) * j / n     # elevación
	return Vector3(sx * cos(phi) * cos(theta), sy * sin(phi), sz * cos(phi) * sin(theta))


static func _dir_arista(b: int, c: int, sb: float, sc: float, i: int, n: int) -> Vector3:
	var t := (PI / 2.0) * i / n
	var d := Vector3.ZERO
	d[b] = sb * cos(t)
	d[c] = sc * sin(t)
	return d


# ---------- Sólidos de revolución ----------

# perfil: puntos (radio, altura) de abajo arriba; se gira alrededor de Y.
# Empieza y termina en radio 0 para que quede cerrado.
static func revolucion(perfil: Array, segmentos: int = 32, clave: String = "") -> ArrayMesh:
	if clave != "" and _cache.has(clave):
		return _cache[clave]
	var normales: Array[Vector2] = []
	for i in perfil.size():
		var antes: Vector2 = perfil[maxi(i - 1, 0)]
		var despues: Vector2 = perfil[mini(i + 1, perfil.size() - 1)]
		var t: Vector2 = (despues - antes)
		if t.length() < 1e-6:
			t = Vector2(0, 1)
		t = t.normalized()
		normales.append(Vector2(t.y, -t.x)) # perpendicular hacia fuera
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in segmentos:
		var a0 := TAU * k / segmentos
		var a1 := TAU * (k + 1) / segmentos
		for i in perfil.size() - 1:
			var p0: Vector2 = perfil[i]
			var p1: Vector2 = perfil[i + 1]
			var v00 := Vector3(p0.x * cos(a0), p0.y, p0.x * sin(a0))
			var v01 := Vector3(p0.x * cos(a1), p0.y, p0.x * sin(a1))
			var v10 := Vector3(p1.x * cos(a0), p1.y, p1.x * sin(a0))
			var v11 := Vector3(p1.x * cos(a1), p1.y, p1.x * sin(a1))
			var n00 := _normal_rev(normales[i], a0)
			var n01 := _normal_rev(normales[i], a1)
			var n10 := _normal_rev(normales[i + 1], a0)
			var n11 := _normal_rev(normales[i + 1], a1)
			_cuadrado(st, v00, v01, v11, v10, n00, n01, n11, n10)
	st.index()
	var malla := st.commit()
	if clave != "":
		_cache[clave] = malla
	return malla


static func _normal_rev(n2: Vector2, a: float) -> Vector3:
	return Vector3(n2.x * cos(a), n2.y, n2.x * sin(a)).normalized()


# Cilindro con los bordes de arriba y abajo redondeados (bumpers, discos, pilares)
static func cilindro_redondeado(radio: float, alto: float, radio_borde: float, segmentos: int = 32, arco: int = 5) -> ArrayMesh:
	var clave := "cil|%.3f|%.3f|%.3f|%d|%d" % [radio, alto, radio_borde, segmentos, arco]
	if _cache.has(clave):
		return _cache[clave]
	radio_borde = clampf(radio_borde, 0.001, minf(radio, alto / 2.0) - 0.001)
	var h := alto / 2.0
	var perfil: Array = [Vector2(0, -h)]
	for i in arco + 1:
		var t := (PI / 2.0) * i / arco
		perfil.append(Vector2(radio - radio_borde + radio_borde * sin(t), -h + radio_borde - radio_borde * cos(t)))
	for i in arco + 1:
		var t := (PI / 2.0) * i / arco
		perfil.append(Vector2(radio - radio_borde + radio_borde * cos(t), h - radio_borde + radio_borde * sin(t)))
	perfil.append(Vector2(0, h))
	return revolucion(perfil, segmentos, clave)


# Cono con la punta redondeada (pinchos, puntas de corona, helados)
static func cono_redondeado(radio: float, alto: float, radio_punta: float, segmentos: int = 20, arco: int = 4) -> ArrayMesh:
	var clave := "cono|%.3f|%.3f|%.3f|%d" % [radio, alto, radio_punta, segmentos]
	if _cache.has(clave):
		return _cache[clave]
	var h := alto / 2.0
	radio_punta = clampf(radio_punta, 0.001, radio * 0.9)
	var a := Vector2(radio, -h)          # borde de la base
	var b := Vector2(0.0, h)             # vértice del cono sin redondear
	var lado := b - a
	var largo := lado.length()
	var lateral := Vector2(lado.y, -lado.x) / largo   # normal del lado, hacia fuera
	# Esfera tangente al lado, centrada en el eje: distancia del centro al lado = radio_punta
	var cy := h - radio_punta * largo / radio
	var centro := Vector2(0.0, cy)
	var tangente := centro + lateral * radio_punta
	var perfil: Array = [Vector2(0, -h), a, tangente]
	var a0 := atan2(tangente.y - centro.y, tangente.x - centro.x)
	for i in range(1, arco + 1):
		var ang := lerpf(a0, PI / 2.0, float(i) / arco)
		perfil.append(centro + Vector2(cos(ang), sin(ang)) * radio_punta)
	return revolucion(perfil, segmentos, clave)


# ---------- Extrusión con bisel (nachos, estrellas, corazones) ----------

# Redondea las esquinas de un polígono (puntos en sentido antihorario)
static func contorno_redondeado(puntos: PackedVector2Array, radio: float, segmentos: int = 5) -> PackedVector2Array:
	var salida := PackedVector2Array()
	var n := puntos.size()
	for i in n:
		var p := puntos[i]
		var a := puntos[(i - 1 + n) % n]
		var b := puntos[(i + 1) % n]
		var u := (a - p).normalized()
		var v := (b - p).normalized()
		var medio := acos(clampf(u.dot(v), -1.0, 1.0)) / 2.0
		if medio < 0.01 or medio > PI / 2.0 - 0.01:
			salida.append(p)
			continue
		var r := minf(radio, minf((a - p).length(), (b - p).length()) * 0.5 * tan(medio))
		var dt := r / tan(medio)                 # distancia a los puntos de tangencia
		var bisectriz := (u + v).normalized()
		var centro := p + bisectriz * (r / sin(medio))
		var t1 := p + u * dt
		var t2 := p + v * dt
		var a1 := atan2(t1.y - centro.y, t1.x - centro.x)
		var a2 := atan2(t2.y - centro.y, t2.x - centro.x)
		var diff := wrapf(a2 - a1, -PI, PI)
		for k in segmentos + 1:
			var ang := a1 + diff * k / segmentos
			salida.append(centro + Vector2(cos(ang), sin(ang)) * r)
	return salida


# Extruye un contorno (plano XY, antihorario) a lo largo de Z con los bordes
# biselados. Cada anillo del bisel es el contorno encogido con offset_polygon
# (robusto también en formas cóncavas como estrellas y corazones) y remuestreado
# al mismo número de puntos, así los anillos se pueden coser entre sí.
static func extrusion(contorno: PackedVector2Array, grosor: float, bisel: float, arco: int = 4, clave: String = "") -> ArrayMesh:
	if clave != "" and _cache.has(clave):
		return _cache[clave]
	if Geometry2D.is_polygon_clockwise(contorno):
		contorno = contorno.duplicate()
		contorno.reverse()
	var n := contorno.size()
	bisel = clampf(bisel, 0.0, grosor / 2.0 - 0.001)
	var h := grosor / 2.0
	# Anillos: [encogimiento, z, componente z de la normal, factor xy de la normal]
	var anillos: Array = []
	if bisel > 0.0:
		for k in arco + 1:
			var t := (PI / 2.0) * (1.0 - float(k) / arco)
			anillos.append([bisel - bisel * cos(t), -h + bisel - bisel * sin(t), -sin(t), cos(t)])
		anillos.append([0.0, h - bisel, 0.0, 1.0])
		for k in range(1, arco + 1):
			var t := (PI / 2.0) * float(k) / arco
			anillos.append([bisel - bisel * cos(t), h - bisel + bisel * sin(t), sin(t), cos(t)])
	else:
		anillos.append([0.0, -h, 0.0, 1.0])
		anillos.append([0.0, h, 0.0, 1.0])
	# Polígono y normales 2D de cada anillo
	var polis: Array = []
	var normales: Array = []
	var cache_offset: Dictionary = {}
	for a in anillos:
		var d: float = a[0]
		var poli: PackedVector2Array
		if d <= 1e-4:
			poli = contorno
		elif cache_offset.has(d):
			poli = cache_offset[d]
		else:
			poli = _encoger(contorno, d, n)
			cache_offset[d] = poli
		polis.append(poli)
		normales.append(_normales_2d(poli))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in anillos.size() - 1:
		var a0: Array = anillos[r]
		var a1: Array = anillos[r + 1]
		var p: PackedVector2Array = polis[r]
		var q: PackedVector2Array = polis[r + 1]
		var np: Array = normales[r]
		var nq: Array = normales[r + 1]
		var z0 := float(a0[1])
		var z1 := float(a1[1])
		for i in n:
			var j := (i + 1) % n
			var v00 := Vector3(p[i].x, p[i].y, z0)
			var v01 := Vector3(p[j].x, p[j].y, z0)
			var v10 := Vector3(q[i].x, q[i].y, z1)
			var v11 := Vector3(q[j].x, q[j].y, z1)
			var n00 := Vector3(np[i].x * float(a0[3]), np[i].y * float(a0[3]), float(a0[2])).normalized()
			var n01 := Vector3(np[j].x * float(a0[3]), np[j].y * float(a0[3]), float(a0[2])).normalized()
			var n10 := Vector3(nq[i].x * float(a1[3]), nq[i].y * float(a1[3]), float(a1[2])).normalized()
			var n11 := Vector3(nq[j].x * float(a1[3]), nq[j].y * float(a1[3]), float(a1[2])).normalized()
			_cuadrado(st, v00, v01, v11, v10, n00, n01, n11, n10)
	# Tapas: el anillo más encogido (o el contorno si no hay bisel)
	var tapa: PackedVector2Array = polis[0]
	var indices := Geometry2D.triangulate_polygon(tapa)
	if indices.is_empty():
		indices = Geometry2D.triangulate_polygon(contorno)
		tapa = contorno
	for sgn in [-1.0, 1.0]:
		var normal := Vector3(0, 0, sgn)
		for k in range(0, indices.size(), 3):
			var a := tapa[indices[k]]
			var b := tapa[indices[k + 1]]
			var c := tapa[indices[k + 2]]
			_triangulo(st, Vector3(a.x, a.y, sgn * h), Vector3(b.x, b.y, sgn * h), Vector3(c.x, c.y, sgn * h), normal, normal, normal)
	st.index()
	var malla := st.commit()
	if clave != "":
		_cache[clave] = malla
	return malla


# Contorno encogido `d` hacia dentro y remuestreado a `n` puntos empezando cerca
# del primer punto del original (para coser anillos vecinos punto a punto).
static func _encoger(contorno: PackedVector2Array, d: float, n: int) -> PackedVector2Array:
	var resultado := Geometry2D.offset_polygon(contorno, -d, Geometry2D.JOIN_ROUND)
	if resultado.is_empty():
		return contorno
	var mejor: PackedVector2Array = resultado[0]
	var mejor_area := 0.0
	for poli in resultado:
		var area := absf(_area(poli))
		if area > mejor_area:
			mejor_area = area
			mejor = poli
	if Geometry2D.is_polygon_clockwise(mejor):
		mejor = mejor.duplicate()
		mejor.reverse()
	return _remuestrear(mejor, n, contorno[0])


static func _area(poli: PackedVector2Array) -> float:
	var area := 0.0
	for i in poli.size():
		var a := poli[i]
		var b := poli[(i + 1) % poli.size()]
		area += a.x * b.y - b.x * a.y
	return area / 2.0


static func _remuestrear(poli: PackedVector2Array, n: int, inicio: Vector2) -> PackedVector2Array:
	var m := poli.size()
	# Empezar por el punto más cercano a `inicio`
	var k0 := 0
	var mejor := INF
	for i in m:
		var dist := poli[i].distance_squared_to(inicio)
		if dist < mejor:
			mejor = dist
			k0 = i
	var largos := PackedFloat32Array()
	var total := 0.0
	for i in m:
		var a := poli[(k0 + i) % m]
		var b := poli[(k0 + i + 1) % m]
		largos.append(total)
		total += a.distance_to(b)
	var salida := PackedVector2Array()
	var seg := 0
	for j in n:
		var s := total * j / n
		while seg < m - 1 and largos[seg + 1] <= s:
			seg += 1
		var a := poli[(k0 + seg) % m]
		var b := poli[(k0 + seg + 1) % m]
		var l := largos[seg]
		var l2: float = largos[seg + 1] if seg + 1 < m else total
		var t := 0.0 if l2 - l < 1e-9 else (s - l) / (l2 - l)
		salida.append(a.lerp(b, t))
	return salida


# Normales 2D hacia fuera por vértice (polígono antihorario)
static func _normales_2d(poli: PackedVector2Array) -> Array:
	var n := poli.size()
	var salida: Array = []
	for i in n:
		var a := poli[(i - 1 + n) % n]
		var p := poli[i]
		var b := poli[(i + 1) % n]
		var n1 := Vector2((p - a).y, -(p - a).x).normalized()
		var n2 := Vector2((b - p).y, -(b - p).x).normalized()
		var nn := n1 + n2
		salida.append(nn.normalized() if nn.length() > 1e-5 else n1)
	return salida


# Contornos listos para extruir
static func contorno_triangulo(ancho: float, alto: float, radio: float) -> PackedVector2Array:
	return contorno_redondeado(PackedVector2Array([Vector2(-ancho / 2, -alto / 2), Vector2(ancho / 2, -alto / 2), Vector2(0, alto / 2)]), radio)


static func contorno_estrella(radio_ext: float, radio_int: float, puntas: int = 5, redondeo: float = 0.06) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for i in puntas * 2:
		var a := PI / 2.0 + TAU * i / (puntas * 2)
		var r := radio_ext if i % 2 == 0 else radio_int
		puntos.append(Vector2(cos(a), sin(a)) * r)
	return contorno_redondeado(puntos, redondeo, 3)


static func contorno_corazon(tamano: float, puntos: int = 40) -> PackedVector2Array:
	var salida := PackedVector2Array()
	for i in puntos:
		var t := -TAU * i / puntos # negativo: recorrido antihorario
		# Curva clásica del corazón, escalada a «tamano» de ancho
		var x := 16.0 * pow(sin(t), 3)
		var y := 13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t)
		salida.append(Vector2(x, y) * (tamano / 34.0))
	return salida


# ---------- Combinar mallas de un modelo ----------

# Junta todas las MeshInstance3D que cuelgan de `raiz` (menos las excluidas por
# nombre) en una sola malla con una superficie por material, y las sustituye
# por un único nodo "Combinada". La malla se guarda en caché con `clave`, así
# todos los modelos iguales la comparten y se dibujan instanciados.
static func combinar(raiz: Node3D, clave: String, excluir: Array = []) -> void:
	var instancias: Array[MeshInstance3D] = []
	_recoger(raiz, excluir, instancias)
	if instancias.size() <= 1:
		return
	var malla: ArrayMesh
	if _combinadas.has(clave):
		malla = _combinadas[clave]
	else:
		var por_material: Dictionary = {}
		var orden: Array = []
		var inv := raiz.global_transform.affine_inverse()
		for mi in instancias:
			var xf := inv * mi.global_transform
			for s in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(s)
				if not por_material.has(mat):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					por_material[mat] = st
					orden.append(mat)
				por_material[mat].append_from(mi.mesh, s, xf)
		malla = ArrayMesh.new()
		for mat in orden:
			var st: SurfaceTool = por_material[mat]
			st.index()
			st.commit(malla)
			malla.surface_set_material(malla.get_surface_count() - 1, mat)
		_combinadas[clave] = malla
	for mi in instancias:
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	var nueva := MeshInstance3D.new()
	nueva.name = "Combinada"
	nueva.mesh = malla
	raiz.add_child(nueva)


static func _recoger(nodo: Node, excluir: Array, salida: Array[MeshInstance3D]) -> void:
	for hijo in nodo.get_children():
		if hijo.name in excluir:
			continue
		if hijo is MeshInstance3D and hijo.mesh != null and hijo.visible:
			salida.append(hijo)
		_recoger(hijo, excluir, salida)


# ---------- internos ----------

# Añade un triángulo corrigiendo el sentido para que la cara mire hacia las
# normales. Godot considera frontales los triángulos en sentido HORARIO vistos
# desde fuera, así que el producto vectorial (b-a)×(c-a) debe apuntar al revés
# que la normal.
static func _triangulo(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var geo := (b - a).cross(c - a)
	if geo.length_squared() < 1e-12:
		return # degenerado
	if geo.dot(na + nb + nc) > 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	st.set_normal(na)
	st.add_vertex(a)
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_normal(nc)
	st.add_vertex(c)


static func _cuadrado(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
	_triangulo(st, a, b, c, na, nb, nc)
	_triangulo(st, a, c, d, na, nc, nd)
