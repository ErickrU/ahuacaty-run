@tool
extends StaticBody3D
# Disco giratorio: una plataforma redonda de caramelo que da vueltas. Quien
# esté encima gira con ella (y si se descuida, sale por el borde). La colisión
# es un cilindro fijo; lo que gira es el dibujo, y el arrastre se aplica al
# jugador directamente, así funciona igual con cualquier motor de físicas.
#
# En el Inspector: radio, velocidad_grados (negativo = al revés) y colores.

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const SHADER := preload("res://escenas/materiales/sectores.gdshader")

@export var radio: float = 3.0:
	set(v):
		radio = maxf(v, 0.8)
		_construir()
@export var velocidad_grados: float = 45.0
@export var color_a: Color = Color(1.0, 0.55, 0.75):
	set(v):
		color_a = v
		_construir()
@export var color_b: Color = Color(0.98, 0.95, 0.9):
	set(v):
		color_b = v
		_construir()

const GROSOR := 0.6

var _rotor: MeshInstance3D
var _forma: CollisionShape3D
var _zona: Area3D


func _ready() -> void:
	_construir()


func _construir() -> void:
	if not is_inside_tree():
		return
	if _rotor == null:
		_rotor = MeshInstance3D.new()
		_rotor.name = "Rotor"
		add_child(_rotor)
		var boton := MeshInstance3D.new()
		boton.name = "Boton"
		_rotor.add_child(boton)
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
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("color_a", color_a)
	material.set_shader_parameter("color_b", color_b)
	material.set_shader_parameter("sectores", 8)
	_rotor.mesh = Mallas.cilindro_redondeado(radio, GROSOR, 0.22)
	_rotor.set_surface_override_material(0, material)
	var boton := _rotor.get_node("Boton") as MeshInstance3D
	boton.mesh = Mallas.cilindro_redondeado(radio * 0.18, 0.3, 0.1)
	boton.set_surface_override_material(0, Plataforma.material_para(Color(1.0, 0.85, 0.3), Plataforma.Patron.LISO))
	boton.position.y = GROSOR / 2.0 + 0.1
	var cil := CylinderShape3D.new()
	cil.radius = radio
	cil.height = GROSOR
	_forma.shape = cil
	var cil_zona := CylinderShape3D.new()
	cil_zona.radius = radio
	cil_zona.height = 1.4
	(_zona.get_node("FormaZona") as CollisionShape3D).shape = cil_zona
	_zona.position.y = GROSOR / 2.0 + 0.7


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _rotor == null:
		return
	var omega := deg_to_rad(velocidad_grados)
	_rotor.rotate_y(omega * delta)
	for body in _zona.get_overlapping_bodies():
		if body.is_in_group("jugador") and body.is_on_floor():
			var r: Vector3 = body.global_position - global_position
			r.y = 0.0
			body.arrastre += Vector3(0, omega, 0).cross(r)
