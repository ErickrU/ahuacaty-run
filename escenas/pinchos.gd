@tool
extends Node3D
# Trampa de pinchos: una base metálica con una rejilla de conos. Tocarlos
# cuenta como muerte y devuelve al checkpoint. Colócala con la base sobre el
# suelo. La zona mortal es un poco más baja y estrecha que los conos para que
# rozar el borde no sea injusto; saltando por encima se pasa sin problema.
#
# En el Inspector: columnas (a lo ancho, X) y filas (a lo profundo, Z).

@export var columnas: int = 4:
	set(v):
		columnas = maxi(v, 1)
		_construir()
@export var filas: int = 2:
	set(v):
		filas = maxi(v, 1)
		_construir()
@export var separacion: float = 0.6:
	set(v):
		separacion = maxf(v, 0.2)
		_construir()

const ALTO_CONO := 0.75
const ALTO_BASE := 0.2
const Mallas := preload("res://escenas/mallas.gd")

@onready var zona: Area3D = $Zona
@onready var base: StaticBody3D = $Base

static var _metal: StandardMaterial3D
static var _oscuro: StandardMaterial3D


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	zona.body_entered.connect(_on_zona_body_entered)


func ancho() -> float:
	return columnas * separacion


func profundo() -> float:
	return filas * separacion


func _construir() -> void:
	if not is_inside_tree() or zona == null or base == null:
		return
	for hijo in zona.get_children() + base.get_children():
		hijo.queue_free()
	if _metal == null:
		_metal = StandardMaterial3D.new()
		_metal.albedo_color = Color(0.82, 0.84, 0.9)
		_metal.metallic = 0.8
		_metal.roughness = 0.3
		_oscuro = StandardMaterial3D.new()
		_oscuro.albedo_color = Color(0.22, 0.23, 0.3)
		_oscuro.roughness = 0.7
	# Base
	var malla_base := MeshInstance3D.new()
	malla_base.name = "MallaBase"
	malla_base.mesh = Mallas.caja_redondeada(Vector3(ancho(), ALTO_BASE, profundo()), 0.08)
	malla_base.set_surface_override_material(0, _oscuro)
	malla_base.position.y = ALTO_BASE / 2.0
	base.add_child(malla_base)
	var forma_base := CollisionShape3D.new()
	forma_base.name = "FormaBase"
	var caja_forma := BoxShape3D.new()
	caja_forma.size = Vector3(ancho(), ALTO_BASE, profundo())
	forma_base.shape = caja_forma
	forma_base.position.y = ALTO_BASE / 2.0
	base.add_child(forma_base)
	# Conos con la punta suavizada (una sola malla compartida)
	var cono := Mallas.cono_redondeado(separacion * 0.36, ALTO_CONO, 0.05, 16)
	for c in columnas:
		for f in filas:
			var pincho := MeshInstance3D.new()
			pincho.name = "Pincho_%d_%d" % [c, f]
			pincho.mesh = cono
			pincho.set_surface_override_material(0, _metal)
			pincho.position = Vector3((c + 0.5) * separacion - ancho() / 2.0, ALTO_BASE + ALTO_CONO / 2.0,
				(f + 0.5) * separacion - profundo() / 2.0)
			base.add_child(pincho)
	# Zona mortal
	var forma := CollisionShape3D.new()
	forma.name = "FormaZona"
	var caja_zona := BoxShape3D.new()
	caja_zona.size = Vector3(ancho() - 0.25, ALTO_CONO * 0.75, profundo() - 0.25)
	forma.shape = caja_zona
	forma.position.y = ALTO_BASE + ALTO_CONO * 0.4
	zona.add_child(forma)


func _on_zona_body_entered(body: Node3D) -> void:
	if not body.is_in_group("jugador"):
		return
	var nivel := get_tree().current_scene
	if nivel != null and nivel.has_method("perder"):
		nivel.perder("¡Pinchos!")
	else:
		get_tree().reload_current_scene()
