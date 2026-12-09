@tool
extends Node3D
# Llamarada: un quemador en el suelo que suelta una columna de fuego por
# ciclos. Mientras hay fuego, tocarlo cuenta como muerte; el resto del tiempo
# se pasa por encima sin problema. Un segundo antes de encenderse chisporrotea
# y brilla, para avisar. Colócala con la base sobre el suelo.
#
# En el Inspector: periodo del ciclo, duracion del fuego, fase (desfase entre
# quemadores) y altura de la llama.

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const Sfx := preload("res://escenas/sfx.gd")

@export var periodo: float = 3.6
@export var duracion: float = 1.3
@export var fase: float = 0.0
@export var altura: float = 4.0:
	set(v):
		altura = maxf(v, 1.5)
		_construir()
@export var radio: float = 0.8:
	set(v):
		radio = maxf(v, 0.3)
		_construir()

const AVISO := 0.7

@onready var zona: Area3D = $Zona
@onready var cuerpo: StaticBody3D = $Cuerpo

var _fuego: CPUParticles3D
var _brasa: MeshInstance3D
var _material_brasa: StandardMaterial3D
var _luz: OmniLight3D
var _tiempo := 0.0
var _encendida := false
var _avisando := false


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	_tiempo = fase
	zona.monitoring = false


func _construir() -> void:
	if not is_inside_tree() or zona == null or cuerpo == null:
		return
	for hijo in zona.get_children() + cuerpo.get_children():
		hijo.queue_free()
	if _fuego:
		_fuego.queue_free()
	if _luz:
		_luz.queue_free()
	var metal := Plataforma.material_para(Color(0.3, 0.31, 0.38), Plataforma.Patron.LISO)
	var base := MeshInstance3D.new()
	base.mesh = Mallas.cilindro_redondeado(radio + 0.35, 0.5, 0.15)
	base.set_surface_override_material(0, metal)
	base.position.y = 0.25
	cuerpo.add_child(base)
	var aro := MeshInstance3D.new()
	var toro := TorusMesh.new()
	toro.inner_radius = radio * 0.75
	toro.outer_radius = radio + 0.1
	toro.rings = 28
	toro.ring_segments = 10
	toro.material = Plataforma.material_para(Color(0.96, 0.25, 0.34), Plataforma.Patron.LISO)
	aro.mesh = toro
	aro.position.y = 0.5
	cuerpo.add_child(aro)
	_brasa = MeshInstance3D.new()
	_brasa.mesh = Mallas.cilindro_redondeado(radio * 0.8, 0.2, 0.08)
	_material_brasa = StandardMaterial3D.new()
	_material_brasa.albedo_color = Color(0.2, 0.08, 0.05)
	_material_brasa.emission_enabled = true
	_material_brasa.emission = Color(1.0, 0.45, 0.1)
	_material_brasa.emission_energy_multiplier = 0.0
	_brasa.set_surface_override_material(0, _material_brasa)
	_brasa.position.y = 0.45
	cuerpo.add_child(_brasa)
	var forma := CollisionShape3D.new()
	var cil := CylinderShape3D.new()
	cil.radius = radio + 0.35
	cil.height = 0.5
	forma.shape = cil
	forma.position.y = 0.25
	cuerpo.add_child(forma)
	var forma_zona := CollisionShape3D.new()
	var cil_zona := CylinderShape3D.new()
	cil_zona.radius = radio * 0.85
	cil_zona.height = altura
	forma_zona.shape = cil_zona
	forma_zona.position.y = 0.5 + altura / 2.0
	zona.add_child(forma_zona)
	# Fuego
	_fuego = CPUParticles3D.new()
	_fuego.name = "Fuego"
	_fuego.amount = 70
	_fuego.lifetime = altura / 7.0
	_fuego.emitting = false
	_fuego.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_fuego.emission_sphere_radius = radio * 0.6
	_fuego.direction = Vector3.UP
	_fuego.spread = 8.0
	_fuego.gravity = Vector3(0, 2.0, 0)
	_fuego.initial_velocity_min = 6.0
	_fuego.initial_velocity_max = 8.0
	_fuego.scale_amount_min = 1.6
	_fuego.scale_amount_max = 2.8
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.6))
	curva.add_point(Vector2(0.3, 1.0))
	curva.add_point(Vector2(1.0, 0.0))
	_fuego.scale_amount_curve = curva
	var gradiente := Gradient.new()
	gradiente.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	gradiente.colors = PackedColorArray([Color(1.0, 0.95, 0.5), Color(1.0, 0.55, 0.1), Color(0.9, 0.2, 0.05), Color(0.3, 0.3, 0.3, 0.0)])
	_fuego.color_ramp = gradiente
	var esfera := SphereMesh.new()
	esfera.radius = 0.22
	esfera.height = 0.44
	esfera.radial_segments = 8
	esfera.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.1)
	mat.emission_energy_multiplier = 1.5
	esfera.material = mat
	_fuego.mesh = esfera
	_fuego.position.y = 0.5
	add_child(_fuego)
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.55, 0.2)
	_luz.light_energy = 0.0
	_luz.omni_range = altura + 2.0
	_luz.shadow_enabled = false
	_luz.position.y = altura * 0.5
	add_child(_luz)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_tiempo += delta
	var t := fmod(_tiempo, periodo)
	var encendida := t < duracion
	var avisando := t > periodo - AVISO
	if avisando and not _avisando:
		Sfx.tocar("chispa", -12.0)
	_avisando = avisando
	if avisando:
		_material_brasa.emission_energy_multiplier = 1.2 * (0.5 + 0.5 * sin(_tiempo * 30.0))
	elif not encendida:
		_material_brasa.emission_energy_multiplier = 0.0
	if encendida != _encendida:
		_encendida = encendida
		_fuego.emitting = encendida
		zona.monitoring = encendida
		if encendida:
			Sfx.tocar("fuego", -8.0)
			_material_brasa.emission_energy_multiplier = 2.0
	_luz.light_energy = move_toward(_luz.light_energy, 2.2 if encendida else 0.0, 12.0 * delta)
	if encendida:
		for body in zona.get_overlapping_bodies():
			if body.is_in_group("jugador"):
				var nivel := get_tree().current_scene
				if nivel != null and nivel.has_method("perder"):
					nivel.perder("¡Llamarada!")
