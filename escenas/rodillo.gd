extends Node3D
# Rodillo de donas: de un horno al fondo del pasillo salen donas gigantes que
# ruedan hacia el jugador (en -X local) por varios carriles. Tocar una te manda
# volando hacia atrás. Colócalo al principio del pasillo, con la base sobre el
# suelo; el horno aparece a `largo` unidades.
#
# En el Inspector: largo del pasillo, velocidad, intervalo entre donas, radio
# de la dona y carriles (desplazamientos en Z por los que pueden salir).

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

@export var largo: float = 26.0
@export var velocidad: float = 6.5
@export var intervalo: float = 1.8
@export var radio: float = 1.1
@export var fuerza: float = 14.0
@export var carriles: Array[float] = [-2.2, 0.0, 2.2]
@export var semilla: int = 3

var _rng := RandomNumberGenerator.new()
var _tiempo := 0.0
var _donas: Array[Node3D] = []
var _malla_dona: ArrayMesh


func _ready() -> void:
	_rng.seed = semilla
	_construir_horno()
	_malla_dona = _crear_malla_dona()
	_tiempo = intervalo * 0.5


func _construir_horno() -> void:
	var horno := StaticBody3D.new()
	horno.name = "Horno"
	horno.collision_layer = 1
	horno.collision_mask = 0
	horno.position = Vector3(largo + 1.6, 0, 0)
	add_child(horno)
	var ancho: float = (float(carriles.max()) - float(carriles.min())) + radio * 2.0 + 1.6 if carriles.size() > 0 else 5.0
	var alto := radio * 2.0 + 1.6
	var cuerpo := MeshInstance3D.new()
	cuerpo.mesh = Mallas.caja_redondeada(Vector3(3.0, alto, ancho), 0.35)
	cuerpo.set_surface_override_material(0, Plataforma.material_para(Color(0.55, 0.36, 0.3), Plataforma.Patron.LISO))
	cuerpo.position.y = alto / 2.0
	horno.add_child(cuerpo)
	var boca := MeshInstance3D.new()
	boca.mesh = Mallas.caja_redondeada(Vector3(0.5, radio * 2.0 + 0.5, ancho - 1.2), 0.2)
	boca.set_surface_override_material(0, Plataforma.material_para(Color(0.16, 0.08, 0.08), Plataforma.Patron.LISO))
	boca.position = Vector3(-1.4, radio + 0.25, 0)
	horno.add_child(boca)
	var tejado := MeshInstance3D.new()
	tejado.mesh = Mallas.caja_redondeada(Vector3(3.4, 0.5, ancho + 0.4), 0.2)
	tejado.set_surface_override_material(0, Plataforma.material_para(Color(0.96, 0.25, 0.34), Plataforma.Patron.LISO))
	tejado.position.y = alto + 0.15
	horno.add_child(tejado)
	var chimenea := MeshInstance3D.new()
	chimenea.mesh = Mallas.cilindro_redondeado(0.4, 1.4, 0.15)
	chimenea.set_surface_override_material(0, Plataforma.material_para(Color(0.5, 0.53, 0.62), Plataforma.Patron.LISO))
	chimenea.position = Vector3(0.6, alto + 0.9, ancho * 0.25)
	horno.add_child(chimenea)
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(3.0, alto, ancho)
	forma.shape = caja
	forma.position.y = alto / 2.0
	horno.add_child(forma)
	# Humo
	var humo := CPUParticles3D.new()
	humo.amount = 12
	humo.lifetime = 2.2
	humo.direction = Vector3.UP
	humo.spread = 12.0
	humo.gravity = Vector3(0, 0.6, 0)
	humo.initial_velocity_min = 0.8
	humo.initial_velocity_max = 1.4
	humo.scale_amount_min = 1.0
	humo.scale_amount_max = 2.2
	var esfera := SphereMesh.new()
	esfera.radius = 0.25
	esfera.height = 0.5
	esfera.radial_segments = 8
	esfera.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	esfera.material = mat
	humo.mesh = esfera
	humo.position = chimenea.position + Vector3(0, 0.8, 0)
	humo.emitting = true
	horno.add_child(humo)


# La dona: masa + glaseado rosa + chispitas, todo en una malla
func _crear_malla_dona() -> ArrayMesh:
	var plantilla := Node3D.new()
	add_child(plantilla)
	var masa := MeshInstance3D.new()
	var toro := TorusMesh.new()
	toro.inner_radius = radio * 0.42
	toro.outer_radius = radio
	toro.rings = 36
	toro.ring_segments = 18
	toro.material = Plataforma.material_para(Color(0.9, 0.68, 0.4), Plataforma.Patron.LISO)
	masa.mesh = toro
	plantilla.add_child(masa)
	var glaseado := MeshInstance3D.new()
	var toro2 := TorusMesh.new()
	toro2.inner_radius = radio * 0.5
	toro2.outer_radius = radio * 1.02
	toro2.rings = 36
	toro2.ring_segments = 18
	toro2.material = Plataforma.material_para(Color(1.0, 0.5, 0.72), Plataforma.Patron.LISO)
	glaseado.mesh = toro2
	glaseado.scale = Vector3(1.0, 0.55, 1.0)
	plantilla.add_child(glaseado)
	var colores := [Color(1.0, 0.9, 0.3), Color(0.4, 0.8, 1.0), Color(0.5, 0.95, 0.6), Color(1.0, 1.0, 1.0)]
	for i in 14:
		var chispa := MeshInstance3D.new()
		var caja := BoxMesh.new()
		caja.size = Vector3(0.16, 0.05, 0.05)
		caja.material = Plataforma.material_para(colores[i % colores.size()], Plataforma.Patron.LISO)
		chispa.mesh = caja
		var a := TAU * i / 14.0 + 0.2
		var r := radio * 0.72
		chispa.position = Vector3(cos(a) * r, radio * 0.3, sin(a) * r)
		chispa.rotation = Vector3(0, _rng.randf() * TAU, 0.3)
		plantilla.add_child(chispa)
	Mallas.combinar(plantilla, "dona|%.2f" % radio)
	var malla: ArrayMesh = (plantilla.get_node("Combinada") as MeshInstance3D).mesh
	plantilla.queue_free()
	return malla


func _process(delta: float) -> void:
	_tiempo -= delta
	if _tiempo <= 0.0:
		_tiempo = intervalo
		_lanzar_dona()
	for dona in _donas.duplicate():
		dona.position.x -= velocidad * delta
		dona.get_child(0).rotate_object_local(Vector3(0, 0, 1), velocidad / radio * delta)
		if dona.position.x < -3.0:
			_donas.erase(dona)
			dona.queue_free()


func _lanzar_dona() -> Node3D:
	var dona := Node3D.new()
	dona.name = "Dona"
	var carril: float = carriles[_rng.randi_range(0, carriles.size() - 1)] if carriles.size() > 0 else 0.0
	dona.position = Vector3(largo, radio, carril)
	add_child(dona)
	var visual := MeshInstance3D.new()
	visual.mesh = _malla_dona
	visual.rotation.x = PI / 2.0 # el aro queda vertical, rodando sobre X
	dona.add_child(visual)
	var zona := Area3D.new()
	zona.collision_layer = 0
	zona.collision_mask = 2
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = radio * 0.95
	forma.shape = esfera
	zona.add_child(forma)
	dona.add_child(zona)
	zona.body_entered.connect(_on_dona_body_entered.bind(dona))
	_donas.append(dona)
	return dona


func _on_dona_body_entered(body: Node3D, dona: Node3D) -> void:
	if not body.is_in_group("jugador") or not body.has_method("empujar"):
		return
	var dir := -global_transform.basis.x.normalized()
	body.empujar(dir * fuerza + Vector3.UP * 6.0, 0.45, "rodillo")
	Efectos.polvo(get_parent(), body.global_position, 10, Color(1.0, 0.75, 0.85, 0.9))
