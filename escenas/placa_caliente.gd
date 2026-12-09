@tool
extends StaticBody3D
# Placa caliente: una plancha metálica que se calienta por ciclos. Está gris
# (fría), pasa a naranja parpadeante (aviso) y luego a rojo al blanco
# (caliente): si Ahuacaty está encima en ese momento sale disparado hacia
# arriba con un chisporroteo. Sirve de plataforma normal el resto del tiempo.
# Colócala con la cara superior a la altura del suelo del tramo.
#
# En el Inspector: tamano, periodo del ciclo, fase (desfase entre placas),
# fraccion_caliente (qué parte del ciclo está caliente) e impulso.

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

@export var tamano: Vector3 = Vector3(4, 0.5, 4):
	set(v):
		tamano = v.max(Vector3(0.5, 0.2, 0.5))
		_construir()
@export var periodo: float = 4.0
@export var fase: float = 0.0
@export var fraccion_caliente: float = 0.3
@export var fraccion_aviso: float = 0.22
@export var impulso: float = 15.0

const FRIO := Color(0.42, 0.44, 0.5)
const AVISO := Color(1.0, 0.55, 0.15)
const CALIENTE := Color(1.0, 0.25, 0.1)

var _malla: MeshInstance3D
var _material: StandardMaterial3D
var _zona: Area3D
var _tiempo := 0.0
var _caliente := false
var _fase_anterior := 0
var _vapor: CPUParticles3D


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	_tiempo = fase


func _construir() -> void:
	if not is_inside_tree():
		return
	if _malla == null:
		_malla = MeshInstance3D.new()
		_malla.name = "Malla"
		add_child(_malla)
		var marco := MeshInstance3D.new()
		marco.name = "Marco"
		_malla.add_child(marco)
		var forma := CollisionShape3D.new()
		forma.name = "Forma"
		add_child(forma)
		_zona = Area3D.new()
		_zona.name = "Zona"
		_zona.collision_layer = 0
		_zona.collision_mask = 2
		add_child(_zona)
		var forma_zona := CollisionShape3D.new()
		forma_zona.name = "FormaZona"
		_zona.add_child(forma_zona)
		_vapor = CPUParticles3D.new()
		_vapor.name = "Vapor"
		add_child(_vapor)
	_material = StandardMaterial3D.new()
	_material.albedo_color = FRIO
	_material.metallic = 0.6
	_material.roughness = 0.35
	_material.emission_enabled = true
	_material.emission = CALIENTE
	_material.emission_energy_multiplier = 0.0
	_malla.mesh = Mallas.caja_redondeada(Vector3(tamano.x - 0.5, tamano.y * 0.5, tamano.z - 0.5), 0.08)
	_malla.set_surface_override_material(0, _material)
	_malla.position.y = tamano.y * 0.3
	var marco := _malla.get_node("Marco") as MeshInstance3D
	marco.mesh = Mallas.caja_redondeada(tamano, 0.16)
	marco.set_surface_override_material(0, Plataforma.material_para(Color(0.26, 0.27, 0.34), Plataforma.Patron.LISO))
	marco.position.y = -tamano.y * 0.3
	($Forma as CollisionShape3D).shape = BoxShape3D.new()
	(($Forma as CollisionShape3D).shape as BoxShape3D).size = tamano
	var caja_zona := BoxShape3D.new()
	caja_zona.size = Vector3(tamano.x - 0.4, 1.2, tamano.z - 0.4)
	(_zona.get_node("FormaZona") as CollisionShape3D).shape = caja_zona
	_zona.position.y = tamano.y / 2.0 + 0.6
	# Vapor que sale al calentarse
	_vapor.amount = 24
	_vapor.lifetime = 0.9
	_vapor.one_shot = false
	_vapor.emitting = false
	_vapor.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_vapor.emission_box_extents = Vector3(tamano.x / 2.0 - 0.4, 0.05, tamano.z / 2.0 - 0.4)
	_vapor.direction = Vector3.UP
	_vapor.spread = 15.0
	_vapor.gravity = Vector3(0, 1.5, 0)
	_vapor.initial_velocity_min = 1.5
	_vapor.initial_velocity_max = 3.0
	_vapor.scale_amount_min = 0.8
	_vapor.scale_amount_max = 1.6
	var esfera := SphereMesh.new()
	esfera.radius = 0.12
	esfera.height = 0.24
	esfera.radial_segments = 8
	esfera.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.7, 0.4, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	esfera.material = mat
	_vapor.mesh = esfera
	_vapor.position.y = tamano.y / 2.0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_tiempo += delta
	var t := fmod(_tiempo, periodo) / periodo
	var fase_actual := 0 # frío
	if t > 1.0 - fraccion_caliente:
		fase_actual = 2 # caliente
	elif t > 1.0 - fraccion_caliente - fraccion_aviso:
		fase_actual = 1 # aviso
	match fase_actual:
		0:
			_material.albedo_color = FRIO
			_material.emission_energy_multiplier = 0.0
		1:
			var parpadeo := 0.5 + 0.5 * sin(_tiempo * 22.0)
			_material.albedo_color = FRIO.lerp(AVISO, parpadeo)
			_material.emission_energy_multiplier = 0.4 * parpadeo
		2:
			_material.albedo_color = CALIENTE
			_material.emission_energy_multiplier = 1.6
	if fase_actual != _fase_anterior:
		_fase_anterior = fase_actual
		_caliente = fase_actual == 2
		_vapor.emitting = _caliente
		if _caliente:
			Sfx.tocar("quemadura", -14.0)
	if _caliente:
		for body in _zona.get_overlapping_bodies():
			if body.is_in_group("jugador") and body.has_method("empujar") and body.sin_control <= 0.0:
				var lateral := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 3.0
				body.empujar(Vector3.UP * impulso + lateral, 0.5, "quemadura")
				Efectos.chispas(get_parent(), body.global_position + Vector3(0, 0.3, 0), Color(1.0, 0.6, 0.2), 14, 5.0, 1.0)
