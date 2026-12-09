extends Node3D
# Fuegos artificiales de fondo para el nivel nocturno: cada pocos segundos un
# cohete sube desde la baba a un lado del circuito y explota en una esfera de
# chispas de colores con un destello de luz. Solo decorado.
#
# En el Inspector: desde_x / hasta_x (zona), intervalo y si está activo.

const Efectos := preload("res://escenas/efectos.gd")
const Sfx := preload("res://escenas/sfx.gd")

@export var desde_x: float = -20.0
@export var hasta_x: float = 300.0
@export var intervalo: float = 2.2
@export var activo: bool = true

const COLORES := [Color(1.0, 0.35, 0.45), Color(1.0, 0.85, 0.3), Color(0.4, 0.8, 1.0), Color(0.5, 1.0, 0.6), Color(0.85, 0.5, 1.0), Color(1.0, 0.6, 0.25)]

var _tiempo := 0.0
var _rng := RandomNumberGenerator.new()
var _malla: SphereMesh
var _material: StandardMaterial3D


func _ready() -> void:
	_rng.seed = 21
	_malla = SphereMesh.new()
	_malla.radius = 0.16
	_malla.height = 0.32
	_malla.radial_segments = 8
	_malla.rings = 4
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.emission_enabled = true
	_material.emission = Color(1, 1, 1)
	_material.emission_energy_multiplier = 1.0
	_malla.material = _material
	_tiempo = intervalo * 0.5


func _process(delta: float) -> void:
	if not activo:
		return
	_tiempo += delta
	if _tiempo >= intervalo:
		_tiempo = _rng.randf_range(-0.6, 0.4)
		_lanzar()


func _lanzar() -> void:
	# Cerca de la cámara: alrededor del jugador si lo hay, si no en toda la zona
	var jugador := get_tree().get_first_node_in_group("jugador") as Node3D
	var x: float
	if jugador:
		x = clampf(jugador.global_position.x + _rng.randf_range(-25.0, 45.0), desde_x, hasta_x)
	else:
		x = _rng.randf_range(desde_x, hasta_x)
	var lado := 1.0 if _rng.randf() < 0.5 else -1.0
	var origen := Vector3(x, -8.0, lado * _rng.randf_range(16.0, 34.0))
	var cima := origen + Vector3(_rng.randf_range(-3, 3), _rng.randf_range(24.0, 36.0), 0)
	var color: Color = COLORES[_rng.randi_range(0, COLORES.size() - 1)]
	# Cohete: una chispa que sube
	var cohete := MeshInstance3D.new()
	cohete.mesh = _malla
	cohete.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.9, 0.7)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.5)
	mat.emission_energy_multiplier = 2.0
	cohete.set_surface_override_material(0, mat)
	add_child(cohete)
	cohete.global_position = origen
	var subida := _rng.randf_range(1.1, 1.5)
	var tween := create_tween()
	tween.tween_property(cohete, "global_position", cima, subida).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_explotar.bind(cima, color))
	tween.tween_callback(cohete.queue_free)


func _explotar(donde: Vector3, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 90
	p.lifetime = 1.8
	p.mesh = _malla
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, -2.5, 0)
	p.initial_velocity_min = 9.0
	p.initial_velocity_max = 12.0
	p.damping_min = 3.0
	p.damping_max = 4.0
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.0
	var curva := Curve.new()
	curva.add_point(Vector2(0, 1.0))
	curva.add_point(Vector2(0.6, 0.9))
	curva.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curva
	var gradiente := Gradient.new()
	gradiente.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	gradiente.colors = PackedColorArray([Color(1, 1, 1), color, Color(color.r, color.g, color.b, 0.0)])
	p.color_ramp = gradiente
	p.emitting = true
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = donde
	# Destello
	var luz := OmniLight3D.new()
	luz.light_color = color
	luz.light_energy = 6.0
	luz.omni_range = 40.0
	luz.omni_attenuation = 1.2
	luz.shadow_enabled = false
	add_child(luz)
	luz.global_position = donde
	var tween := create_tween()
	tween.tween_property(luz, "light_energy", 0.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(luz.queue_free)
	var jugador := get_tree().get_first_node_in_group("jugador") as Node3D
	var distancia := donde.distance_to(jugador.global_position) if jugador else 40.0
	Sfx.tocar("fuego_artificial", clampf(-6.0 - distancia * 0.25, -24.0, -6.0), _rng.randf_range(0.85, 1.15))
