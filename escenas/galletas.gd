extends "res://escenas/minijuego.gd"
# El piso de galletas (como «Hex-A-Gone» de Fall Guys): tres pisos de galletas
# hexagonales flotando sobre la baba. Cada galleta que pisas se desmorona
# medio segundo después y no vuelve. Cuando se acaba el suelo de un piso se cae
# al de abajo; al caer del último, a la baba. Gana quien más tiempo aguante.
# Para animar la cosa, cada cierto tiempo caen galletas al azar y hay nachos
# repartidos que suman puntos.

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const NACHO := preload("res://escenas/nacho.tscn")

@export var pisos: int = 3
@export var radio_piso: int = 5          # anillos de hexágonos desde el centro
@export var separacion_pisos: float = 5.0
@export var tamano_hex: float = 1.5      # radio del hexágono (centro a vértice)
@export var retardo_caida: float = 0.55
@export var colores: Array[Color] = [Color(0.95, 0.72, 0.4), Color(0.75, 0.5, 0.32), Color(0.98, 0.85, 0.55)]

var galletas: Array[StaticBody3D] = []
var vivas := 0
var tiempo_azar := 0.0
var piso_actual := 0
var nachos_total := 0
var nachos := 0


func _preparar() -> void:
	limite_caida_y = -separacion_pisos * (pisos - 1) - 8.0
	$Entorno.position.y = -separacion_pisos * (pisos - 1)
	var hex_malla := Mallas.extrusion(_contorno_hex(tamano_hex * 0.96), 0.7, 0.14, 3, "galleta|%.2f" % tamano_hex)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for piso in pisos:
		var y := -separacion_pisos * piso
		var color: Color = colores[piso % colores.size()]
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.85
		for q in range(-radio_piso, radio_piso + 1):
			for r in range(-radio_piso, radio_piso + 1):
				var s := -q - r
				if absi(s) > radio_piso:
					continue
				var centro := _hex_a_mundo(q, r)
				var galleta := _crear_galleta(hex_malla, material, Vector3(centro.x, y - 0.35, centro.y), piso, rng)
				galletas.append(galleta)
	vivas = galletas.size()
	# Nachos: unos cuantos por piso (menos en el de arriba)
	for piso in pisos:
		var cuantos := 4 + piso * 3
		for k in cuantos:
			var q := rng.randi_range(-radio_piso + 1, radio_piso - 1)
			var r := rng.randi_range(-radio_piso + 1, radio_piso - 1)
			if absi(-q - r) > radio_piso - 1:
				continue
			var centro := _hex_a_mundo(q, r)
			var nacho := NACHO.instantiate()
			nacho.position = Vector3(centro.x, -separacion_pisos * piso, centro.y)
			$Coleccionables.add_child(nacho)
			nachos_total += 1
	_actualizar_hud()


func _crear_galleta(malla: Mesh, material: Material, posicion: Vector3, piso: int, rng: RandomNumberGenerator) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	cuerpo.collision_layer = 1
	cuerpo.collision_mask = 0
	cuerpo.position = posicion
	cuerpo.set_meta("piso", piso)
	cuerpo.set_meta("viva", true)
	var visual := MeshInstance3D.new()
	visual.mesh = malla
	visual.set_surface_override_material(0, material)
	visual.rotation.x = PI / 2.0 # la extrusión va en Z: la tumbamos
	cuerpo.add_child(visual)
	# Pepitas de chocolate
	var pepitas := Node3D.new()
	for k in 3:
		var pepita := MeshInstance3D.new()
		var esfera := SphereMesh.new()
		esfera.radius = 0.16
		esfera.height = 0.2
		esfera.radial_segments = 8
		esfera.rings = 4
		esfera.material = Plataforma.material_para(Color(0.3, 0.17, 0.1), Plataforma.Patron.LISO)
		pepita.mesh = esfera
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.2, tamano_hex * 0.55)
		pepita.position = Vector3(cos(a) * d, 0.34, sin(a) * d)
		pepitas.add_child(pepita)
	cuerpo.add_child(pepitas)
	var forma := CollisionShape3D.new()
	var cil := CylinderShape3D.new()
	cil.radius = tamano_hex * 0.9
	cil.height = 0.7
	forma.shape = cil
	cuerpo.add_child(forma)
	var zona := Area3D.new()
	zona.collision_layer = 0
	zona.collision_mask = 2
	var forma_zona := CollisionShape3D.new()
	var cil_zona := CylinderShape3D.new()
	cil_zona.radius = tamano_hex * 0.9
	cil_zona.height = 0.9
	forma_zona.shape = cil_zona
	forma_zona.position.y = 0.8
	zona.add_child(forma_zona)
	cuerpo.add_child(zona)
	zona.body_entered.connect(_on_galleta_pisada.bind(cuerpo))
	$Galletas.add_child(cuerpo)
	return cuerpo


func _contorno_hex(radio: float) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		puntos.append(Vector2(cos(a), sin(a)) * radio)
	return Mallas.contorno_redondeado(puntos, radio * 0.18, 4)


func _hex_a_mundo(q: int, r: int) -> Vector2:
	var paso := tamano_hex * 2.0 * 0.98 # casi pegadas
	return Vector2(paso * (q + r / 2.0), paso * sqrt(3.0) / 2.0 * r)


func _empezar() -> void:
	tiempo_azar = 4.0


func _tic(delta: float) -> void:
	hud.actualizar_tiempo(tiempo)
	# Galletas al azar cada vez más seguido
	tiempo_azar -= delta
	if tiempo_azar <= 0.0:
		tiempo_azar = clampf(2.2 - tiempo * 0.03, 0.5, 2.2)
		var candidatas: Array[StaticBody3D] = []
		for g in galletas:
			if is_instance_valid(g) and g.get_meta("viva") and g.get_meta("piso") == piso_actual:
				candidatas.append(g)
		if candidatas.size() > 0:
			var g: StaticBody3D = candidatas[randi() % candidatas.size()]
			if g.global_position.distance_to(player.global_position) > 2.5:
				_desmoronar(g, false)
	# ¿En qué piso está el jugador? (para las galletas al azar)
	piso_actual = clampi(int(round(-player.global_position.y / separacion_pisos)), 0, pisos - 1)


func _on_galleta_pisada(body: Node3D, galleta: StaticBody3D) -> void:
	if not body.is_in_group("jugador") or not galleta.get_meta("viva") or not empezado:
		return
	_desmoronar(galleta, true)


func _desmoronar(galleta: StaticBody3D, pisada: bool) -> void:
	galleta.set_meta("viva", false)
	vivas -= 1
	var visual := galleta.get_child(0) as MeshInstance3D
	var pepitas := galleta.get_child(1) as Node3D
	# Tiembla y se agrieta, luego cae y desaparece
	var espera := retardo_caida if pisada else retardo_caida * 1.6
	var temblor := create_tween()
	var pasos := int(espera / 0.05)
	var origen := galleta.position
	for i in pasos:
		var f := 0.03 + 0.07 * (float(i) / pasos)
		temblor.tween_property(galleta, "position", origen + Vector3(randf_range(-f, f), 0, randf_range(-f, f)), 0.05)
	await temblor.finished
	if not is_instance_valid(galleta):
		return
	galleta.position = origen
	galleta.collision_layer = 0
	Sfx.tocar("galleta", -10.0, randf_range(0.9, 1.15))
	Efectos.polvo(self, galleta.global_position + Vector3(0, 0.4, 0), 8, Color(0.85, 0.65, 0.4, 0.9))
	var caida := create_tween().set_parallel(true)
	caida.tween_property(galleta, "position:y", origen.y - 4.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	caida.tween_property(galleta, "rotation", Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), 0.7)
	caida.tween_property(visual, "scale", Vector3(0.6, 0.6, 0.6), 0.7)
	caida.tween_property(pepitas, "scale", Vector3(0.6, 0.6, 0.6), 0.7)
	caida.chain().tween_callback(galleta.queue_free)


func recoger_coleccionable(coleccionable: Node) -> void:
	nachos += 1
	super.recoger_coleccionable(coleccionable)


func _actualizar_hud() -> void:
	hud.puntos_label.text = "Puntos: %d" % score
	hud.coleccionables_label.text = "Nachos: %d / %d   Galletas: %d" % [nachos, nachos_total, vivas]


func _caida() -> void:
	terminar("¡A la baba!")


func _resumen(record: Dictionary, nuevos: Dictionary) -> Array:
	return [
		["Tiempo", Registros.formatear_tiempo(tiempo), Registros.formatear_tiempo(record.get("tiempo", 0.0)) + ("  ¡Nuevo!" if nuevos.get("tiempo", false) else "")],
		["Nachos", "%d / %d" % [nachos, nachos_total], ""],
		["Puntos", str(score), str(record.get("puntos", 0)) + ("  ¡Nuevo!" if nuevos.get("puntos", false) else "")],
	]
