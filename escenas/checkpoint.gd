extends Area3D
# Checkpoint: una bandera gris que se pone verde al pasar. Si el jugador muere
# después, vuelve a aparecer aquí con los puntos y coleccionables que llevaba
# (de eso se encarga el nivel en activar_checkpoint).
# Colócalo con la base sobre el suelo.

const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

const COLOR_APAGADO := Color(0.62, 0.62, 0.68)
const COLOR_ENCENDIDO := Color(0.3, 0.92, 0.45)

@onready var tela: MeshInstance3D = $Modelo/Tela

var activo := false
var material: StandardMaterial3D
var luz: OmniLight3D
var tiempo := randf() * TAU


func _ready() -> void:
	add_to_group("checkpoints")
	body_entered.connect(_on_body_entered)
	# Material propio para poder cambiarle el color sin tocar las demás banderas
	material = StandardMaterial3D.new()
	material.albedo_color = COLOR_APAGADO
	material.roughness = 0.9
	tela.set_surface_override_material(0, material)


func _process(delta: float) -> void:
	# La tela ondea un poco
	tiempo += delta
	tela.rotation.y = sin(tiempo * 3.0) * 0.12
	tela.scale.z = 1.0 + sin(tiempo * 6.0) * 0.03


func _on_body_entered(body: Node3D) -> void:
	if activo or not body.is_in_group("jugador"):
		return
	activar(true)
	var nivel := get_tree().current_scene
	if nivel and nivel.has_method("activar_checkpoint"):
		nivel.activar_checkpoint(self)


# con_efecto = false cuando el nivel lo restaura al reaparecer (sin sonido ni fiesta)
func activar(con_efecto: bool) -> void:
	activo = true
	material.albedo_color = COLOR_ENCENDIDO
	material.emission_enabled = true
	material.emission = COLOR_ENCENDIDO
	material.emission_energy_multiplier = 0.6
	_encender_luz()
	if not con_efecto:
		return
	Sfx.tocar("checkpoint", -4.0)
	# "Pop" de la bandera
	tela.scale = Vector3(1.5, 1.5, 1.5)
	create_tween().tween_property(tela, "scale", Vector3.ONE, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Efectos.fuente(get_parent(), global_position + Vector3(0, 2.6, 0), Color(0.5, 1.0, 0.6), 20)
	Efectos.confeti(get_parent(), global_position + Vector3(0, 3.0, 0), 30)


func _encender_luz() -> void:
	if luz:
		return
	luz = OmniLight3D.new()
	luz.light_color = Color(0.6, 1.0, 0.7)
	luz.light_energy = 0.0
	luz.omni_range = 5.0
	luz.position = Vector3(0, 2.4, 0)
	luz.shadow_enabled = false
	add_child(luz)
	var tween := create_tween().set_loops()
	tween.tween_property(luz, "light_energy", 1.6, 0.9).set_trans(Tween.TRANS_SINE)
	tween.tween_property(luz, "light_energy", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
