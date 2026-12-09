@tool
extends Node3D
# Barra giratoria estilo Fall Guys: un poste con una barra que da vueltas a la
# altura de la cintura. Si toca al jugador lo empuja en la dirección del giro
# (y un poco hacia arriba). Se puede saltar por encima con buen timing.
# Colócala con la base del poste sobre el suelo.
#
# En el Inspector:
#   longitud          largo total de la barra
#   velocidad_grados  grados por segundo (negativo = gira al revés)
#   altura            altura del centro de la barra sobre el suelo
#   fuerza            empujón horizontal; fuerza_vertical, el salto que da el golpe

@export var longitud: float = 9.0:
	set(v):
		longitud = maxf(v, 1.0)
		_construir()
@export var velocidad_grados: float = 90.0
@export var altura: float = 0.9:
	set(v):
		altura = v
		_construir()
@export var color: Color = Color(0.95, 0.22, 0.3):
	set(v):
		color = v
		_construir()
@export var fuerza: float = 12.0
@export var fuerza_vertical: float = 6.5

const GROSOR := 0.5
const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")

@onready var rotor: Node3D = $Rotor
@onready var golpe: Area3D = $Rotor/Golpe

var _construida := false


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	golpe.body_entered.connect(_on_golpe_body_entered)
	rotor.rotation.y = randf() * TAU


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	rotor.rotate_y(deg_to_rad(velocidad_grados) * delta)


func _construir() -> void:
	if not is_inside_tree() or rotor == null:
		return
	rotor.position.y = altura
	for hijo in rotor.get_children():
		if hijo.name != "Golpe":
			hijo.queue_free()
	for hijo in golpe.get_children():
		hijo.queue_free()
	var rojo := Plataforma.material_para(color, Plataforma.Patron.LISO)
	var amarillo := Plataforma.material_para(Color(1.0, 0.85, 0.3), Plataforma.Patron.LISO)
	var gris := Plataforma.material_para(Color(0.5, 0.53, 0.62), Plataforma.Patron.LISO)
	# Poste redondeado (la colisión ya está en la escena)
	var poste := get_node_or_null("Poste/MallaPoste") as MeshInstance3D
	if poste == null:
		poste = MeshInstance3D.new()
		poste.name = "MallaPoste"
		$Poste.add_child(poste)
	poste.mesh = Mallas.cilindro_redondeado(0.3, 2.2, 0.12)
	poste.set_surface_override_material(0, gris)
	poste.position.y = 1.1
	# Barra redondeada con bolas amarillas en las puntas
	var barra := MeshInstance3D.new()
	barra.name = "Barra"
	barra.mesh = Mallas.caja_redondeada(Vector3(longitud, GROSOR, GROSOR), GROSOR * 0.45)
	barra.set_surface_override_material(0, rojo)
	rotor.add_child(barra)
	var bola := SphereMesh.new()
	bola.radius = GROSOR * 0.62
	bola.height = GROSOR * 1.24
	bola.material = amarillo
	for lado in [-1.0, 1.0]:
		var tapa := MeshInstance3D.new()
		tapa.name = "TapaI" if lado < 0 else "TapaD"
		tapa.mesh = bola
		tapa.position = Vector3(lado * (longitud / 2.0 - GROSOR * 0.3), 0, 0)
		rotor.add_child(tapa)
	var cubo := MeshInstance3D.new()
	cubo.name = "Cubo"
	cubo.mesh = Mallas.cilindro_redondeado(0.42, GROSOR + 0.3, 0.14)
	cubo.set_surface_override_material(0, amarillo)
	rotor.add_child(cubo)
	var forma := CollisionShape3D.new()
	forma.name = "FormaGolpe"
	var caja_forma := BoxShape3D.new()
	caja_forma.size = Vector3(longitud, GROSOR, GROSOR)
	forma.shape = caja_forma
	golpe.add_child(forma)


func _on_golpe_body_entered(body: Node3D) -> void:
	if not body.is_in_group("jugador") or not body.has_method("empujar"):
		return
	# Velocidad de la barra en el punto donde está el jugador: v = ω × r
	var r := body.global_position - rotor.global_position
	r.y = 0.0
	var omega := Vector3(0, deg_to_rad(velocidad_grados), 0)
	var v := omega.cross(r)
	if v.length() < 0.01:
		v = r if r.length() > 0.01 else Vector3(1, 0, 0)
	body.empujar(v.normalized() * fuerza + Vector3.UP * fuerza_vertical)
