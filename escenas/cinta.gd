@tool
extends StaticBody3D
# Cinta transportadora: arrastra a quien esté encima en la dirección de su eje
# X local (negativo = hacia atrás). Las flechas del shader se mueven a la misma
# velocidad, así se ve hacia dónde empuja. Colócala con la cara superior a la
# altura del suelo del tramo.
#
# En el Inspector: tamano (ancho X, grosor Y, profundidad Z), velocidad y color.

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const SHADER := preload("res://escenas/materiales/cinta.gdshader")

@export var tamano: Vector3 = Vector3(8, 0.6, 4):
	set(v):
		tamano = v.max(Vector3(0.5, 0.2, 0.5))
		_construir()
@export var velocidad: float = 3.5:
	set(v):
		velocidad = v
		_construir()
@export var color: Color = Color(0.36, 0.4, 0.5):
	set(v):
		color = v
		_construir()
@export var color_flechas: Color = Color(1.0, 0.85, 0.3):
	set(v):
		color_flechas = v
		_construir()

var _malla: MeshInstance3D
var _forma: CollisionShape3D
var _zona: Area3D
var _material: ShaderMaterial


func _ready() -> void:
	_construir()


func _construir() -> void:
	if not is_inside_tree():
		return
	if _malla == null:
		_malla = MeshInstance3D.new()
		_malla.name = "Malla"
		add_child(_malla)
		_forma = CollisionShape3D.new()
		_forma.name = "Forma"
		add_child(_forma)
		_zona = Area3D.new()
		_zona.name = "Zona"
		_zona.collision_layer = 0
		_zona.collision_mask = 2
		add_child(_zona)
		var forma_zona := CollisionShape3D.new()
		forma_zona.name = "FormaZona"
		_zona.add_child(forma_zona)
		for lado in [-1.0, 1.0]:
			var riel := MeshInstance3D.new()
			riel.name = "RielI" if lado < 0 else "RielD"
			_malla.add_child(riel)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("color_a", color)
	_material.set_shader_parameter("color_b", color_flechas)
	_material.set_shader_parameter("velocidad", velocidad)
	_malla.mesh = Mallas.caja_redondeada(tamano, 0.16)
	_malla.set_surface_override_material(0, _material)
	# Rieles amarillos a los lados
	var amarillo := Plataforma.material_para(color_flechas, Plataforma.Patron.LISO)
	var i := 0
	for riel in _malla.get_children():
		var lado := -1.0 if i == 0 else 1.0
		riel.mesh = Mallas.caja_redondeada(Vector3(tamano.x + 0.2, tamano.y * 0.5, 0.36), 0.12)
		riel.set_surface_override_material(0, amarillo)
		riel.position = Vector3(0, tamano.y * 0.3, lado * (tamano.z / 2.0 + 0.1))
		i += 1
	var caja := BoxShape3D.new()
	caja.size = tamano
	_forma.shape = caja
	var caja_zona := BoxShape3D.new()
	caja_zona.size = Vector3(tamano.x, 1.2, tamano.z)
	(_zona.get_node("FormaZona") as CollisionShape3D).shape = caja_zona
	_zona.position.y = tamano.y / 2.0 + 0.6


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _zona == null:
		return
	for body in _zona.get_overlapping_bodies():
		if body.is_in_group("jugador") and body.is_on_floor():
			body.arrastre += global_transform.basis.x.normalized() * velocidad
